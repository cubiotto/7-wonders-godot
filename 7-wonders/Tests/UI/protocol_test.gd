class_name ProtocolTest
extends RefCounted

## `Protocol` -- the messages of an online game, and the checks on everything
## received (session ON2).
##
## ## A game played by text alone
##
## The strongest test of a message format is to play through it. Every
## decision here makes the whole round trip a real one will: the server
## sends the seat its view as text; the device reads it back; the move is
## chosen from the options *in that view*, as a device would; the device
## sends it as text; the server reads it and applies it. Driven by the
## arena's AI, the game must still be `AiArena`'s, move for move -- so
## nothing a decision needs is lost on the way, whom it paid included.

const MEDIUM := AiPlayer.Difficulty.MEDIUM
const FINISHED := Match.Phase.FINISHED
const AWAITING_DIG := Match.Phase.AWAITING_DIG
const AWAITING_SEVENTH := Match.Phase.AWAITING_SEVENTH

## Path games in which a human seat digs and plays a seventh card.
const PATH_CASES: Array = [[4, 3], [3, 7]]

var _digs := 0
var _sevenths := 0
var _bought := 0


func run(t) -> void:
	_test_a_game_by_messages_is_the_arena(t)
	_test_a_bad_pick_is_refused_with_its_reason(t)
	_test_the_game_refuses_what_the_protocol_passes(t)
	_test_the_server_s_messages_read_back(t)


func _test_a_game_by_messages_is_the_arena(t) -> void:
	t.section("protocol: a whole game played by text alone is the arena's")
	var cases: Array = []
	for count in range(3, 8):
		cases.append([count, 8])
	cases.append_array(PATH_CASES)
	_digs = 0
	_sevenths = 0
	_bought = 0
	var games := 0
	var different := PackedStringArray()
	for entry: Array in cases:
		var count: int = entry[0]
		var seed_value: int = entry[1]
		var where := "%dp seed %d" % [count, seed_value]
		var game := Match.create_table(count, _every(count), _levels(count), seed_value)
		var drivers := {}
		for seat in count:
			drivers[seat] = AiPlayer.new(AiWeights.default(), MEDIUM, SeededRng.new(seed_value * 1000 + seat))
		var why := _play_by_text(game, drivers)
		if why != "":
			different.append("%s: %s" % [where, why])
			continue
		games += 1
		var difference := AiArena.difference(AiArena.play(count, seed_value, _levels(count)), game.state())
		if not difference.is_empty():
			different.append("%s: %s" % [where, difference])
	t.check(games == cases.size(), "all %d games played through (%d)" % [cases.size(), games])
	t.check(different.is_empty(), "every one matched the arena: " + "; ".join(different))
	t.check(_digs > 0 and _sevenths > 0 and _bought > 0,
		"through a dig (%d), a seventh card (%d) and moves that bought from a neighbour (%d)"
		% [_digs, _sevenths, _bought])


func _test_a_bad_pick_is_refused_with_its_reason(t) -> void:
	t.section("protocol: every malformed pick is refused, and says why")
	var long_card := "a".repeat(Protocol.MAX_ID_LENGTH + 1)
	# The start of a message of this version, and of the next: the version
	# changes, and a literal would turn these cases into other ones.
	var now := "{\"v\": %d" % Protocol.VERSION
	var ahead := "{\"v\": %d" % (Protocol.VERSION + 1)
	# [the text, a word the reason must contain]
	var cases: Array = [
		["x".repeat(Protocol.MAX_PICK_BYTES + 1), "longer"],
		[now + ", \"type\": \"move\"", "JSON"],
		["[1, 2]", "object"],
		["{\"type\": \"move\"}", "version"],
		[ahead + ", \"type\": \"move\"}", "update"],
		["{\"v\": -1, \"type\": \"move\"}", "version"],
		[now + "}", "type"],
		[now + ", \"type\": 7}", "type"],
		[now + ", \"type\": \"view\"}", "not a pick"],
		[now + ", \"type\": \"cheat\"}", "not a pick"],
		[_text({"type": "move", "action": "BUILD_STRUCTURE", "free": false}), "needs card"],
		[_text({"type": "move", "card": "altar", "free": false}), "needs action"],
		[_text({"type": "move", "card": "altar", "action": "BUILD_STRUCTURE"}), "needs free"],
		[_text({"type": "move", "card": "altar", "action": "BUILD_STRUCTURE", "free": false, "seat": 3}), "no field seat"],
		[_text({"type": "dig", "card": "altar", "pay": [0, 0]}), "no field pay"],
		[_text({"type": "move", "card": 5, "action": "BUILD_STRUCTURE", "free": false}), "card id"],
		[_text({"type": "move", "card": "../../x", "action": "BUILD_STRUCTURE", "free": false}), "card id"],
		[_text({"type": "move", "card": "Altar", "action": "BUILD_STRUCTURE", "free": false}), "card id"],
		[_text({"type": "move", "card": long_card, "action": "BUILD_STRUCTURE", "free": false}), "card id"],
		[_text({"type": "move", "card": "", "action": "BUILD_STRUCTURE", "free": false}), "card id"],
		[_text({"type": "seventh", "card": "", "action": ""}), "card id"],
		[_text({"type": "move", "card": "altar", "action": "FLY", "free": false}), "action"],
		[_text({"type": "move", "card": "altar", "action": "", "free": false}), "action"],
		[_text({"type": "move", "card": "altar", "action": "BUILD_STRUCTURE", "free": "yes"}), "free"],
		[_text({"type": "move", "age": null, "card": "altar", "action": "BUILD_STRUCTURE", "free": false}), "needs age"],
		[_text({"type": "dig", "turn": null, "card": ""}), "needs turn"],
		[_text({"type": "move", "turn": 7, "card": "altar", "action": "BUILD_STRUCTURE", "free": false}), "age and turn"],
		[_text({"type": "move", "age": "1", "card": "altar", "action": "BUILD_STRUCTURE", "free": false}), "age and turn"],
		[_text({"type": "move", "card": "altar", "action": "BUILD_STRUCTURE", "free": false, "pay": [1]}), "pay"],
		[_text({"type": "move", "card": "altar", "action": "BUILD_STRUCTURE", "free": false, "pay": [-1, 0]}), "pay"],
		[_text({"type": "move", "card": "altar", "action": "BUILD_STRUCTURE", "free": false, "pay": ["a", 0]}), "pay"],
		[_text({"type": "move", "card": "altar", "action": "BUILD_STRUCTURE", "free": false, "pay": [0.5, 0]}), "pay"],
	]
	var wrong := PackedStringArray()
	for case: Array in cases:
		var received := Protocol.read_pick(case[0], 0)
		if received.is_ok():
			wrong.append("accepted: %s" % str(case[0]).left(80))
		elif not received.reason.contains(case[1]):
			wrong.append("%s -- refused, but '%s' does not say '%s'" % [str(case[0]).left(60), received.reason, case[1]])
	t.check(wrong.is_empty(), "%d malformed picks, each refused with its reason: %s" % [cases.size(), "; ".join(wrong)])

	# And the well-formed ones pass, with the sender's seat written in.
	var fine := Protocol.read_pick(_text({"type": "move", "card": "altar", "action": "BUILD_STRUCTURE",
		"free": false, "pay": [1.0, 0]}), 4)
	t.check(fine.is_ok() and fine.decision == {"kind": "move", "seat": 4, "age": 1, "turn": 1, "card": "altar",
		"action": "BUILD_STRUCTURE", "free": false, "pay": [1, 0]},
		"a good move becomes a decision for the seat that sent it: %s" % [fine.decision])
	var leave := Protocol.read_pick(_text({"type": "seventh", "card": "altar", "action": ""}), 1)
	var decline := Protocol.read_pick(_text({"type": "dig", "card": ""}), 2)
	t.check(leave.is_ok() and decline.is_ok() and decline.decision["seat"] == 2,
		"leaving the seventh card and declining a dig are well formed")


func _test_the_game_refuses_what_the_protocol_passes(t) -> void:
	t.section("protocol: a well-formed pick the game does not allow is refused by the game")
	var game := Match.create_table(3, [0, 1, 2], _levels(3), 42)
	var view := SeatView.of(game, 0)
	var not_held := _card_not_in(game.hand_of(0))
	var sale := Protocol.read_pick(Protocol.move_message(Move.legal(not_held,
		Enums.ActionType.DISCARD_FOR_COINS, CostPlan.no_cost()), view), 0)
	t.check(sale.is_ok(), "selling a card the seat does not hold is well formed")
	var why := SavedGame.apply(game, sale.decision)
	t.check(why != "" and game.waiting_on() == [0, 1, 2], "and the game refuses it, saying why: %s" % why)
	var dig := Protocol.read_pick(Protocol.dig_message(null, view), 0)
	why = SavedGame.apply(game, dig.decision)
	t.check(why.contains("dig"), "a dig when none is waiting is refused: %s" % why)
	var held := game.hand_of(1)[0]
	var theirs := Protocol.read_pick(Protocol.move_message(Move.legal(held,
		Enums.ActionType.DISCARD_FOR_COINS, CostPlan.no_cost()), view), 0)
	why = SavedGame.apply(game, theirs.decision)
	t.check(why != "", "another seat's card, sent from seat 0, is refused: %s" % why)

	# A pick that crossed a turn in flight (found by the loopback probe,
	# ON4): answered to turn 1, arriving at turn 2. It must be refused even
	# when its card is still in the hand and legal there.
	var later := Match.create_table(3, [0, 1, 2], _levels(3), 42)
	var turn_one := SeatView.of(later, 0)
	for seat in 3:
		later.act_for(seat, Match.Proxy.TIMEOUT)
	var still_legal: Move = null
	for option in later.human_options(0):
		if option.is_legal() and option.action == Enums.ActionType.DISCARD_FOR_COINS:
			still_legal = option
			break
	var stale := Protocol.read_pick(Protocol.move_message(still_legal, turn_one), 0)
	why = SavedGame.apply(later, stale.decision)
	t.check(later.turn() == 2 and why.contains("earlier turn") and later.waiting_on() == [0, 1, 2],
		"a pick for an earlier turn is refused, though its card is playable now: %s" % why)
	var fresh := Protocol.read_pick(Protocol.move_message(still_legal, SeatView.of(later, 0)), 0)
	t.check(SavedGame.apply(later, fresh.decision) == "", "the same pick for this turn is played")


func _test_the_server_s_messages_read_back(t) -> void:
	t.section("protocol: the server's messages read back on the device")
	var now := "{\"v\": %d" % Protocol.VERSION
	var refusal := Protocol.read_server(Protocol.refusal_message("that is not your card"))
	t.check(refusal.is_ok() and refusal.type == Protocol.TYPE_REFUSED and refusal.refusal == "that is not your card",
		"a refusal, with its reason")
	var game := Match.create_table(3, [0, 1, 2], _levels(3), 42)
	var view := Protocol.read_server(Protocol.view_message(SeatView.of(game, 1), [] as Array[GameEvent], 1))
	t.check(view.is_ok() and view.view != null and view.view.seat == 1 and view.age_ended == 1,
		"a view, with the age it closed")
	var bad: Array = [
		[now + ", \"type\": \"move\"}", "not the server's"],
		[now + ", \"type\": \"refused\"}", "reason"],
		[now + ", \"type\": \"view\", \"view\": {}, \"events\": [], \"age_ended\": 0}", "view"],
		[now + ", \"type\": \"view\", \"view\": %s, \"events\": 3, \"age_ended\": 0}"
			% JSON.stringify(ViewCodec.view_to_dict(SeatView.of(game, 0))), "events"],
	]
	var wrong := PackedStringArray()
	for case: Array in bad:
		var received := Protocol.read_server(case[0])
		if received.is_ok() or not received.reason.contains(case[1]):
			wrong.append("%s: %s" % [str(case[0]).left(50), received.reason])
	t.check(wrong.is_empty(), "a server message that cannot be read is refused with its reason: %s" % "; ".join(wrong))


# --- helpers ---------------------------------------------------------------

## Plays the game to its end by text alone. "" when it finished, else why not.
func _play_by_text(game: Match, drivers: Dictionary) -> String:
	var steps := 0
	while game.phase() != FINISHED and steps < 400:
		steps += 1
		var owed := game.waiting_on()
		var seat := owed[owed.size() - 1]
		var driver: AiPlayer = drivers[seat]
		# The device's side: its view, from text.
		var seen := Protocol.read_server(Protocol.view_message(SeatView.of(game, seat), [] as Array[GameEvent]))
		if not seen.is_ok():
			return "seat %d could not read its view: %s" % [seat, seen.reason]
		var view := seen.view
		var text := ""
		match game.phase():
			AWAITING_DIG:
				_digs += 1
				var wanted := driver.choose_free_build(game.state(), seat, game.pending_dig())
				text = Protocol.dig_message(_same_card(view.dig, wanted), view)
			AWAITING_SEVENTH:
				_sevenths += 1
				var chosen := driver.choose(game.state(), seat)
				var sent: Move = null
				if chosen != null:
					sent = _same_way(view.seventh_options, view.seventh_ways, chosen)
					if sent == null:
						return "the seventh card's choice was not in seat %d's view" % seat
				text = Protocol.seventh_message(view.seventh_card, sent, view)
			_:
				var chosen := driver.choose(game.state(), seat)
				var sent := _same_way(view.options, view.ways, chosen)
				if sent == null:
					return "turn %d: seat %d's choice was not in its view" % [game.turn(), seat]
				if not sent.plan.is_trade_free():
					_bought += 1
				text = Protocol.move_message(sent, view)
		# The server's side: read the text and apply it.
		var received := Protocol.read_pick(text, seat)
		if not received.is_ok():
			return "seat %d's message was refused: %s" % [seat, received.reason]
		var why := SavedGame.apply(game, received.decision)
		if why != "":
			return "seat %d's decision was refused: %s" % [seat, why]
	return "" if game.phase() == FINISHED else "the game did not finish"


## The view's own way to pay for the move `chosen` stands for: the same card,
## action and free flag, paying each neighbour the same.
func _same_way(options: Array[Move], ways: Array, chosen: Move) -> Move:
	for index in options.size():
		var option := options[index]
		if option.card.id != chosen.card.id or option.action != chosen.action \
				or option.uses_free_build != chosen.uses_free_build:
			continue
		for way: Move in ways[index]:
			if chosen.plan == null or chosen.plan.is_trade_free() and way.plan.is_trade_free() \
					or way.plan.coins_to(Enums.Neighbour.LEFT) == chosen.plan.coins_to(Enums.Neighbour.LEFT) \
					and way.plan.coins_to(Enums.Neighbour.RIGHT) == chosen.plan.coins_to(Enums.Neighbour.RIGHT):
				return way
	return null


func _same_card(cards: Array[CardData], wanted: CardData) -> CardData:
	if wanted == null:
		return null
	for card in cards:
		if card.id == wanted.id:
			return card
	return null


func _card_not_in(hand: Array) -> CardData:
	for path: String in ["age1/lumber_yard", "age3/palace", "age2/aqueduct"]:
		var card: CardData = load("res://Data/Cards/%s.tres" % path)
		if not hand.has(card):
			return card
	return null


## A pick's text: `fields` over a version and the age and turn it answers
## (1 and 1); a field given as null is left out.
func _text(fields: Dictionary) -> String:
	var message := {"v": Protocol.VERSION, "age": 1, "turn": 1}
	message.merge(fields, true)
	for key: String in message.keys():
		if message[key] == null:
			message.erase(key)
	return JSON.stringify(message)


func _levels(count: int) -> Array:
	var levels := []
	for seat in count:
		levels.append(MEDIUM)
	return levels


func _every(count: int) -> Array[int]:
	var seats: Array[int] = []
	for seat in count:
		seats.append(seat)
	return seats
