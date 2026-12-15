class_name MatchTableTest
extends RefCounted

## `Match` with several human seats -- the game an online table plays
## (session ON1).
##
## ## The oracle, again
##
## match_test holds a one-human Match to `AiArena`, move for move. The same
## holds here with every seat human: each driven by the AI the arena would
## seat there, the game must be the arena's. The picks are made in reverse
## seat order, so a Match that depended on the order they arrive in would
## part from the arena at once. It is run a second time through `act_for()`'s
## stand-in, which must be that same AI, at tables that mix humans and AI.

const MEDIUM := AiPlayer.Difficulty.MEDIUM
const FINISHED := Match.Phase.FINISHED
const AWAITING_MOVE := Match.Phase.AWAITING_MOVE
const AWAITING_DIG := Match.Phase.AWAITING_DIG
const AWAITING_SEVENTH := Match.Phase.AWAITING_SEVENTH
const DISCARD := Enums.ActionType.DISCARD_FOR_COINS

## Every table size, every seat human, for each of these -- match_test's.
const PARITY_SEEDS: Array[int] = [8, 31]

## [count, seed] games in which the Halicarnassus seat really digs (the first
## two) and the Babylon Night seat really plays its seventh card (the last
## two), with that seat driven at Medium -- match_test's PATH_CASES.
const PATH_CASES: Array = [[4, 3], [6, 3], [7, 2], [3, 7]]
const DIG_CASE: Array = [4, 3]
const SEVENTH_CASE: Array = [3, 7]

## How often a human seat really dug and really played a seventh card, in
## the games driven here -- counted, as match_test counts them.
var _digs := 0
var _sevenths := 0


func run(t) -> void:
	_test_creation_is_checked(t)
	_test_picks_are_collected(t)
	_test_a_bad_pick_changes_nothing(t)
	_test_every_seat_human_is_the_arena(t)
	_test_the_stand_in_is_the_arena(t)
	_test_a_timeout_sells_the_leftmost_card(t)
	_test_a_timeout_in_the_prompts(t)
	_test_the_prompts_belong_to_their_seat(t)


func _test_creation_is_checked(t) -> void:
	t.section("match table: any set of human seats, checked")
	var levels := _levels(4)
	t.check(Match.create_table(4, [], levels, 1) == null, "no human seat is refused")
	t.check(Match.create_table(4, [1, 1], levels, 1) == null, "nor a seat named twice")
	t.check(Match.create_table(4, [4], levels, 1) == null and Match.create_table(4, [-1], levels, 1) == null,
		"nor a seat off the table")
	t.check(Match.create_table(4, ["1"], levels, 1) == null, "nor a seat that is not a number")

	var game := Match.create_table(5, [3, 1], _levels(5), 1)
	t.check(game != null and game.human_seats() == [1, 3], "the seats, lowest first")
	t.check(game.human_seat() == -1, "and no one 'only human seat'")
	t.check(game.waiting_on() == [1, 3], "both owe the first move")
	t.check(Match.create(5, 2, _levels(5), 1).human_seats() == [2],
		"a single-player game is a table of one human")

	# A call without a seat is refused on a table of several, so a forgotten
	# argument can never show one player another's hand.
	var move := _first_legal(game, 1)
	t.check(game.human_options().is_empty(), "options without a seat: none")
	t.check(game.ways_to_pay(move).is_empty(), "nor ways to pay")
	t.check(not game.submit(move).ok, "and a move without a seat is refused")
	t.check(game.human_options(0).is_empty() and game.human_options(2).is_empty(),
		"an AI seat is offered nothing")
	t.check(not game.submit(move, 0).ok, "and cannot pick")
	t.check(game.waiting_on() == [1, 3], "none of that picked anything")


func _test_picks_are_collected(t) -> void:
	t.section("match table: each seat picks, and the last pick resolves the turn")
	var game := Match.create_table(3, [0, 1, 2], _levels(3), 42)
	var legal := _legal(game, 0)
	var first := legal[0]
	var second: Move = null
	for move in legal:
		if move.card != first.card:
			second = move
			break
	t.check(second != null, "seat 0 has two cards it can play")

	var report := game.submit(first, 0)
	t.check(report.ok and report.events.is_empty(), "a pick is taken, and nothing happens yet")
	t.check(game.turn() == 1 and game.waiting_on() == [1, 2],
		"the turn waits for the other two")
	t.check(game.decisions().is_empty(), "and records nothing until it resolves")
	t.check(not game.human_options(0).is_empty(), "the seat that picked may still look")
	t.check(game.submit(second, 0).ok and game.waiting_on() == [1, 2],
		"and pick again")

	var for_two := _first_legal(game, 2)
	var for_one := _first_legal(game, 1)
	t.check(game.submit(for_two, 2).ok and game.waiting_on() == [1], "seat 2 picks")
	report = game.submit(for_one, 1)
	t.check(report.ok and not report.events.is_empty(), "the last pick resolves the turn")
	t.check(game.turn() == 2 and game.waiting_on() == [0, 1, 2],
		"and the next turn waits for everyone")
	t.check(_played(report, 0, second.card) and not _played(report, 0, first.card),
		"the pick that counted is the last one")

	var recorded := game.decisions()
	var seats := []
	for decision in recorded:
		seats.append(decision["seat"])
	t.check(seats == [0, 1, 2], "recorded in seat order, not the order picked: %s" % [seats])
	t.check(recorded.size() == 3 and recorded[0]["card"] == String(second.card.id)
		and recorded[1]["card"] == String(for_one.card.id)
		and recorded[2]["card"] == String(for_two.card.id), "each seat's own pick")


func _test_a_bad_pick_changes_nothing(t) -> void:
	t.section("match table: a bad pick is refused and undoes nobody's")
	var game := Match.create_table(3, [0, 1, 2], _levels(3), 42)
	var kept := _first_legal(game, 1)
	game.submit(kept, 1)

	var refused: Move = null
	for move in game.human_options(0):
		if not move.is_legal():
			refused = move
			break
	if refused != null:
		t.check(not game.submit(refused, 0).ok, "a refused option is refused")
	# The next two claim to be legal, so only the check on arrival stops them:
	# a card another seat holds, and another seat's own legal move.
	var theirs := _first_legal(game, 2)
	var forged := Move.legal(theirs.card, DISCARD, CostPlan.no_cost())
	t.check(not game.submit(forged, 0).ok, "a card from another seat's hand is refused")
	t.check(not game.submit(theirs, 0).ok, "so is another seat's move")
	t.check(game.waiting_on() == [0, 2] and game.turn() == 1,
		"the turn still waits for the same two")

	game.submit(_first_legal(game, 0), 0)
	game.submit(theirs, 2)
	var recorded := game.decisions()
	t.check(recorded.size() == 3 and recorded[1]["card"] == String(kept.card.id),
		"and seat 1's pick from before them stood")


func _test_every_seat_human_is_the_arena(t) -> void:
	t.section("match table: every seat human, each driven by the AI, IS the arena")
	var cases: Array = []
	for count in range(3, 8):
		for seed_value: int in PARITY_SEEDS:
			cases.append([count, seed_value])
	cases.append_array(PATH_CASES)

	_digs = 0
	_sevenths = 0
	var games := 0
	var different := PackedStringArray()
	for entry: Array in cases:
		var count: int = entry[0]
		var seed_value: int = entry[1]
		var where := "%dp seed %d" % [count, seed_value]
		var game := Match.create_table(count, _every(count), _levels(count), seed_value)
		# Each seat's driver on the generator the arena gives that seat.
		var drivers := {}
		for seat in count:
			drivers[seat] = AiPlayer.new(AiWeights.default(), MEDIUM, SeededRng.new(seed_value * 1000 + seat))
		if not _drive(game, drivers):
			different.append(where + ": a decision was refused")
			continue
		games += 1
		var difference := AiArena.difference(AiArena.play(count, seed_value, _levels(count)), game.state())
		if not difference.is_empty():
			different.append("%s: %s" % [where, difference])
	t.check(games == cases.size(), "all %d games played through (%d)" % [cases.size(), games])
	t.check(different.is_empty(), "every one matched the arena: " + "; ".join(different))
	t.check(_digs > 0, "a human seat was offered a dig and took it (%d times)" % _digs)
	t.check(_sevenths > 0, "a human seat played Babylon Night's seventh card (%d times)" % _sevenths)


func _test_the_stand_in_is_the_arena(t) -> void:
	t.section("match table: the stand-in is the AI the arena seats there")
	# Every table size with the even seats human and the odd ones AI, then
	# the four path games with every seat human -- all played by act_for().
	var cases: Array = []
	for count in range(3, 8):
		var even: Array[int] = []
		for seat in range(0, count, 2):
			even.append(seat)
		cases.append([count, 8, even])
	for entry: Array in PATH_CASES:
		cases.append([entry[0], entry[1], _every(entry[0])])

	_digs = 0
	_sevenths = 0
	var games := 0
	var different := PackedStringArray()
	for entry: Array in cases:
		var count: int = entry[0]
		var seed_value: int = entry[1]
		var where := "%dp seed %d humans %s" % [count, seed_value, entry[2]]
		var game := Match.create_table(count, entry[2], _levels(count), seed_value)
		if not _stand_in_until(game, FINISHED):
			different.append(where + ": a decision was refused")
			continue
		games += 1
		var difference := AiArena.difference(AiArena.play(count, seed_value, _levels(count)), game.state())
		if not difference.is_empty():
			different.append("%s: %s" % [where, difference])
	t.check(games == cases.size(), "all %d games played through (%d)" % [cases.size(), games])
	t.check(different.is_empty(), "every one matched the arena: " + "; ".join(different))
	t.check(_digs > 0 and _sevenths > 0,
		"through a dig (%d) and a seventh card (%d)" % [_digs, _sevenths])


func _test_a_timeout_sells_the_leftmost_card(t) -> void:
	t.section("match table: a timeout sells the leftmost card in the hand")
	var game := Match.create_table(4, [0, 1, 2], _levels(4), 42)
	var leftmost: Array[CardData] = []
	for seat in 3:
		leftmost.append(game.state().seat_at(seat).hand[0])

	t.check(game.act_for(0, Match.Proxy.TIMEOUT).ok, "seat 0's time runs out")
	t.check(game.waiting_on() == [1, 2], "and it has picked")
	t.check(not game.act_for(0, Match.Proxy.TIMEOUT).ok, "a seat that owes nothing is refused")
	t.check(not game.act_for(3, Match.Proxy.TIMEOUT).ok, "so is an AI seat")
	t.check(not game.act_for(Match.THE_HUMAN, Match.Proxy.TIMEOUT).ok, "and no seat at all")

	game.act_for(2, Match.Proxy.TIMEOUT)
	var report := game.act_for(1, Match.Proxy.TIMEOUT)
	t.check(report.ok and game.turn() == 2, "the last timeout resolves the turn")
	var sold := 0
	for seat in 3:
		for event: GameEvent in report.events:
			if event.kind == GameEvent.Kind.CARD_DISCARDED and event.seat == seat \
					and event.card == leftmost[seat] and event.amount == Enums.DISCARD_COIN_REWARD:
				sold += 1
	t.check(sold == 3, "each seat's leftmost card was sold for 3 coins (%d of 3)" % sold)
	var actions := []
	for decision in game.decisions():
		actions.append(decision["action"])
	t.check(actions == ["DISCARD_FOR_COINS", "DISCARD_FOR_COINS", "DISCARD_FOR_COINS"],
		"recorded as the seats' own sales: %s" % [actions])


func _test_a_timeout_in_the_prompts(t) -> void:
	t.section("match table: a timed-out dig is declined, a timed-out seventh card sold")
	var dig := _to_phase(DIG_CASE, AWAITING_DIG)
	t.check(dig != null, "a game reaches a human seat's dig")
	if dig != null:
		var seat := dig.pending_dig().seat
		var city := dig.state().seat_at(seat).city.size()
		t.check(dig.act_for(seat, Match.Proxy.TIMEOUT).ok, "the digging seat's time runs out")
		t.check(dig.state().seat_at(seat).city.size() == city, "nothing is dug")
		t.check(dig.phase() != AWAITING_DIG, "and the game moves on")
		t.check(dig.decisions().back() == {"kind": "dig", "seat": seat, "card": ""},
			"recorded as declined: %s" % [dig.decisions().back()])

	var seventh := _to_phase(SEVENTH_CASE, AWAITING_SEVENTH)
	t.check(seventh != null, "a game reaches a human seat's seventh card")
	if seventh != null:
		var seat := seventh.seventh_seat()
		var card := seventh.seventh_card()
		var report := seventh.act_for(seat, Match.Proxy.TIMEOUT)
		var was_sold := false
		for event: GameEvent in report.events:
			if event.kind == GameEvent.Kind.CARD_DISCARDED and event.seat == seat \
					and event.card == card and event.amount == Enums.DISCARD_COIN_REWARD:
				was_sold = true
		t.check(report.ok and was_sold, "the seventh card is sold for 3 coins")
		var last: Dictionary = seventh.decisions().back()
		t.check(last["kind"] == "seventh" and last["seat"] == seat and last["action"] == "DISCARD_FOR_COINS",
			"and recorded as that seat's sale: %s" % [last])


func _test_the_prompts_belong_to_their_seat(t) -> void:
	t.section("match table: the dig and the seventh card are asked of their own seat")
	var dig := _to_phase(DIG_CASE, AWAITING_DIG)
	if dig != null:
		var seat := dig.pending_dig().seat
		var other := (seat + 1) % dig.player_count()
		t.check(dig.waiting_on() == [seat], "only the digging seat owes anything")
		t.check(not dig.complete_dig(null, other).ok, "another seat cannot settle it")
		t.check(not dig.complete_dig(null).ok, "nor can a call without a seat")
		t.check(not dig.act_for(other, Match.Proxy.TIMEOUT).ok, "nor a timeout for another seat")
		t.check(dig.human_options(other).is_empty(), "no one is asked for a move meanwhile")
		t.check(dig.phase() == AWAITING_DIG, "the dig still waits")
		t.check(dig.complete_dig(null, seat).ok, "and its own seat settles it")

	var seventh := _to_phase(SEVENTH_CASE, AWAITING_SEVENTH)
	if seventh != null:
		var seat := seventh.seventh_seat()
		var other := (seat + 1) % seventh.player_count()
		t.check(seventh.waiting_on() == [seat], "only the Babylon seat owes the seventh card")
		t.check(not seventh.complete_seventh(null, other).ok, "another seat cannot play it")
		t.check(not seventh.complete_seventh(null).ok, "nor can a call without a seat")
		var legal: Move = null
		for move in seventh.seventh_options():
			if move.is_legal():
				legal = move
				break
		t.check(legal != null and seventh.ways_to_pay(legal, other).is_empty()
			and not seventh.ways_to_pay(legal, seat).is_empty(), "its ways to pay are its seat's alone")
		t.check(seventh.complete_seventh(null, seat).ok and seventh.seventh_seat() == -1,
			"its own seat settles it")


# --- helpers ---------------------------------------------------------------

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


func _legal(game: Match, seat: int) -> Array[Move]:
	var legal: Array[Move] = []
	for move in game.human_options(seat):
		if move.is_legal():
			legal.append(move)
	return legal


func _first_legal(game: Match, seat: int) -> Move:
	var legal := _legal(game, seat)
	return legal[0] if not legal.is_empty() else null


## Whether `report` shows `seat` playing `card` -- built, under the wonder or sold.
func _played(report: TurnReport, seat: int, card: CardData) -> bool:
	for event: GameEvent in report.events:
		if event.seat == seat and event.card == card:
			return true
	return false


## Plays every owed decision with each seat's driver until the game ends,
## last seat first.
func _drive(game: Match, drivers: Dictionary) -> bool:
	var steps := 0
	while game.phase() != FINISHED and steps < 100:
		steps += 1
		var owed := game.waiting_on()
		owed.reverse()
		for seat in owed:
			if not _decide(game, seat, drivers[seat]).ok:
				return false
	return game.phase() == FINISHED


## One seat's decision, whichever it owes, as the arena's seat makes it.
## Every seat chooses before the last pick resolves the turn, so each sees
## the position the turn began with.
func _decide(game: Match, seat: int, driver: AiPlayer) -> TurnReport:
	var state := game.state()
	match game.phase():
		AWAITING_DIG:
			_digs += 1
			return game.complete_dig(driver.choose_free_build(state, seat, game.pending_dig()), seat)
		AWAITING_SEVENTH:
			_sevenths += 1
			return game.complete_seventh(driver.choose(state, seat), seat)
	return game.submit(driver.choose(state, seat), seat)


## Plays every owed decision through the stand-in, last seat first, until the
## game reaches `phase`. False if a decision was refused or it never does.
func _stand_in_until(game: Match, phase: Match.Phase) -> bool:
	var steps := 0
	while game.phase() != phase and game.phase() != FINISHED and steps < 400:
		steps += 1
		var owed := game.waiting_on()
		owed.reverse()
		var seat := owed[0]
		if game.phase() == AWAITING_DIG:
			_digs += 1
		elif game.phase() == AWAITING_SEVENTH:
			_sevenths += 1
		if not game.act_for(seat, Match.Proxy.STAND_IN).ok:
			return false
	return game.phase() == phase


## [count, seed] with every seat human, played by the stand-in until `phase`.
func _to_phase(case: Array, phase: Match.Phase) -> Match:
	var game := Match.create_table(case[0], _every(case[0]), _levels(case[0]), case[1])
	return game if _stand_in_until(game, phase) else null
