class_name SeatViewTest
extends RefCounted

## `SeatView` and `ViewCodec` -- what one seat may know, and the same thing
## as data and back (session ON2).
##
## The claim that matters is a negative one: no message to a seat holds
## another seat's hand, the discard pile or the seed. A negative claim is
## tested where it would show -- in the text itself. Whole games are played,
## and after every decision every seat's view message is searched for every
## card it must not see and for the seed. "Must not see" is worked out from
## the game, not from the view: the others' hands, the pile, and the cards
## the others played face down, less whatever is public anyway (a card in a
## city, the seat's own hand, its own dig) -- two copies of a card can sit in
## a hand and a city at once.

const MEDIUM := AiPlayer.Difficulty.MEDIUM
const FINISHED := Match.Phase.FINISHED
const AWAITING_DIG := Match.Phase.AWAITING_DIG
const AWAITING_SEVENTH := Match.Phase.AWAITING_SEVENTH

## Seeds long enough that finding one in a message cannot be a coincidence.
const LONG_SEEDS: Array[int] = [4242421, 7654321]
## match_table_test's path games: seat 2 digs, seat 1 plays a seventh card.
const DIG_CASE: Array = [4, 3]
const SEVENTH_CASE: Array = [3, 7]


func run(t) -> void:
	_test_what_a_seat_is_shown(t)
	_test_nothing_hidden_reaches_a_message(t)
	_test_the_prompts_reach_only_their_seat(t)
	_test_face_down_cards_are_blanked(t)
	_test_a_view_survives_the_round_trip(t)
	_test_a_bad_view_is_refused(t)


func _test_what_a_seat_is_shown(t) -> void:
	t.section("seat view: a seat's own hand and options, everyone's boards")
	var game := Match.create_table(4, [0, 1, 2], _levels(4), 42)
	var view := SeatView.of(game, 1)
	t.check(view.seat == 1 and view.player_count == 4 and view.humans == [0, 1, 2], "whose view, of what table")
	t.check(view.age == 1 and view.turn == 1 and view.phase == Match.Phase.AWAITING_MOVE, "where the game is")
	t.check(view.waiting_on == [0, 1, 2], "who still owes a decision")
	t.check(view.hand == game.hand_of(1), "its own hand")
	t.check(view.options.size() == game.human_options(1).size() and view.ways.size() == view.options.size(),
		"its options, each with its ways to pay")
	var matched := true
	for index in view.options.size():
		var option := view.options[index]
		var ways: Array = view.ways[index]
		matched = matched and (ways.size() == game.ways_to_pay(option, 1).size() if option.is_legal() else ways.is_empty())
	t.check(matched, "a legal option's every way to pay, a refused one's none")
	t.check(view.seats.size() == 4 and view.seats[3].coins == 3 and view.seats[2].wonder != null,
		"every seat's board")
	t.check(view.seventh_card == null and view.dig.is_empty() and view.standings == null, "no prompt, no result")
	var ai := SeatView.of(game, 3)
	t.check(ai.options.is_empty() and ai.notice == "", "an AI seat's view offers nothing")


func _test_nothing_hidden_reaches_a_message(t) -> void:
	t.section("seat view: no message holds another's hand, the discard pile or the seed")
	var games: Array = []
	for count in range(3, 8):
		games.append([count, LONG_SEEDS[count % 2]])
	games.append(DIG_CASE)
	games.append(SEVENTH_CASE)

	var messages := 0
	var searched := 0
	var leaks := PackedStringArray()
	for entry: Array in games:
		var count: int = entry[0]
		var seed_value: int = entry[1]
		var game := Match.create_table(count, _every(count), _levels(count), seed_value)
		var events: Array[GameEvent] = []
		var steps := 0
		while steps < 400:
			steps += 1
			for seat in count:
				var text := Protocol.view_message(SeatView.of(game, seat), events)
				messages += 1
				if seed_value > 1000 and (text.contains(str(seed_value)) or text.contains("seed")):
					leaks.append("%dp seed %d: the seed reached seat %d" % [count, seed_value, seat])
				for id: String in _hidden_from(game, seat, events):
					searched += 1
					if text.contains("\"%s\"" % id):
						leaks.append("%dp seed %d turn %d: seat %d was sent %s" % [count, seed_value, game.turn(), seat, id])
			if game.phase() == FINISHED:
				break
			var owed := game.waiting_on()
			events = game.act_for(owed[owed.size() - 1], Match.Proxy.STAND_IN).events
	t.check(leaks.is_empty(), "%d messages, %d hidden cards searched for, none found: %s"
		% [messages, searched, "; ".join(leaks.slice(0, 5))])
	t.check(searched > 1000, "and the search had something to look for (%d)" % searched)


func _test_the_prompts_reach_only_their_seat(t) -> void:
	t.section("seat view: the dig and the seventh card reach only their own seat")
	var dig := _to_phase(DIG_CASE, AWAITING_DIG)
	t.check(dig != null, "a game reaches a dig")
	if dig != null:
		var digger := dig.pending_dig().seat
		t.check(SeatView.of(dig, digger).dig == dig.pending_dig().options, "the digging seat sees what is on offer")
		var others_see := false
		for seat in dig.player_count():
			if seat != digger:
				others_see = others_see or not SeatView.of(dig, seat).dig.is_empty()
		t.check(not others_see, "no other seat does")
	var seventh := _to_phase(SEVENTH_CASE, AWAITING_SEVENTH)
	t.check(seventh != null, "a game reaches a seventh card")
	if seventh != null:
		var holder := seventh.seventh_seat()
		var view := SeatView.of(seventh, holder)
		t.check(view.seventh_card == seventh.seventh_card() and view.seventh_options.size() == 3
			and view.seventh_ways.size() == 3, "the Babylon seat sees its card, its options and their ways")
		var other := SeatView.of(seventh, (holder + 1) % seventh.player_count())
		t.check(other.seventh_card == null and other.seventh_options.is_empty(), "no other seat does")


func _test_face_down_cards_are_blanked(t) -> void:
	t.section("seat view: a card sold or put under a board is face down to the others")
	var card: CardData = load("res://Data/Cards/age1/lumber_yard.tres")
	var events: Array[GameEvent] = [GameEvent.card_discarded(1, card, 3), GameEvent.wonder_stage_built(1, card, 2),
		GameEvent.card_discarded(1, card, 0), GameEvent.card_built(1, card), GameEvent.coins_paid(1, 0, 2)]
	var theirs := SeatView.events_for(0, events)
	t.check(theirs.size() == events.size(), "another seat gets every event")
	t.check(theirs[0].card == null and theirs[0].amount == 3, "a sale, without the card")
	t.check(theirs[1].card == null and theirs[1].amount == 2, "a wonder stage, without its card")
	t.check(theirs[2].card == null, "the sixth turn's leftover, without the card")
	t.check(theirs[3].card == card, "a card built is public")
	t.check(theirs[4] == events[4], "and the rest unchanged")
	var own := SeatView.events_for(1, events)
	t.check(own[0].card == card and own[1].card == card, "the seat itself still sees its own")
	t.check(events[0].card == card, "and the events themselves are not changed")


func _test_a_view_survives_the_round_trip(t) -> void:
	t.section("seat view: a view as JSON and back is the same view")
	var views: Array[SeatView] = []
	var game := Match.create_table(4, [0, 1, 2, 3], _levels(4), 3)
	views.append(SeatView.of(game, 2))
	var dig := _to_phase(DIG_CASE, AWAITING_DIG)
	if dig != null:
		views.append(SeatView.of(dig, dig.pending_dig().seat))
	var seventh := _to_phase(SEVENTH_CASE, AWAITING_SEVENTH)
	if seventh != null:
		views.append(SeatView.of(seventh, seventh.seventh_seat()))
	var done := _to_phase(SEVENTH_CASE, FINISHED)
	if done != null:
		views.append(SeatView.of(done, 0))
	t.check(views.size() == 4, "a view at the start, at a dig, at a seventh card and at the end")

	var different := PackedStringArray()
	for view in views:
		var before := JSON.stringify(ViewCodec.view_to_dict(view))
		var back := ViewCodec.view_from_dict(JSON.parse_string(before))
		if back == null:
			different.append("refused: " + ViewCodec.error)
		elif JSON.stringify(ViewCodec.view_to_dict(back)) != before:
			different.append("changed at phase %s" % Match.Phase.find_key(view.phase))
	t.check(different.is_empty(), "each comes back the same: %s" % "; ".join(different))

	# The objects, not only the data: what the screens will read.
	var start := ViewCodec.view_from_dict(JSON.parse_string(JSON.stringify(ViewCodec.view_to_dict(views[0]))))
	var same := start != null
	if same:
		for index in start.options.size():
			var a := views[0].options[index]
			var b := start.options[index]
			same = same and a.card == b.card and a.action == b.action and a.status == b.status \
				and a.uses_free_build == b.uses_free_build and a.is_legal() == b.is_legal()
		same = same and start.seats[1].wonder == views[0].seats[1].wonder \
			and start.seats[1].left_seat == views[0].seats[1].left_seat
	t.check(same, "real moves and boards come back, the same cards and boards as the game's")
	if done != null and views.size() == 4:
		var result := ViewCodec.view_from_dict(JSON.parse_string(JSON.stringify(ViewCodec.view_to_dict(views[3]))))
		t.check(result != null and result.standings != null
			and result.standings.winners == views[3].standings.winners
			and result.standings.first().total() == views[3].standings.first().total(),
			"and the standings, with their totals")
		var points_kept := result != null and result.seats.size() == views[3].seats.size()
		if points_kept:
			for index in result.seats.size():
				var sent_score := views[3].seats[index].score
				var read_score := result.seats[index].score
				points_kept = points_kept and sent_score != null and read_score != null \
					and read_score.describe() == sent_score.describe()
		t.check(points_kept, "and every seat's points so far, column by column")
	var sent: Variant = ViewCodec.events_from_list(JSON.parse_string(JSON.stringify(ViewCodec.events_to_list(
		[GameEvent.card_built(2, views[0].hand[0]), GameEvent.age_ended(1)] as Array[GameEvent]))))
	t.check(sent != null and sent[0].card == views[0].hand[0] and sent[0].seat == 2
		and sent[1].kind == GameEvent.Kind.AGE_ENDED and sent[1].amount == 1, "events come back too")


func _test_a_bad_view_is_refused(t) -> void:
	t.section("seat view: data that is not a view is not read as one")
	var good := ViewCodec.view_to_dict(SeatView.of(Match.create_table(3, [0, 1], _levels(3), 5), 0))
	t.check(ViewCodec.view_from_dict(JSON.parse_string(JSON.stringify(good))) != null, "a real view is read")
	t.check(ViewCodec.view_from_dict(null) == null and ViewCodec.view_from_dict([]) == null, "nothing, or a list, is not")
	var unknown := good.duplicate(true)
	unknown["hand"][0] = "philosophers_stone"
	t.check(ViewCodec.view_from_dict(unknown) == null and ViewCodec.error.contains("philosophers_stone"),
		"a card that does not exist is refused: %s" % ViewCodec.error)
	var path := good.duplicate(true)
	path["seats"][0]["wonder"] = "../Wonders/gizah_a"
	t.check(ViewCodec.view_from_dict(path) == null and ViewCodec.error.contains("board"),
		"a board id that is a path is refused, never loaded: %s" % ViewCodec.error)
	var missing := good.duplicate(true)
	missing.erase("turn")
	t.check(ViewCodec.view_from_dict(missing) == null, "so is a view with a field missing")
	var wrong := good.duplicate(true)
	wrong["options"][0]["status"] = "LEGALISH"
	t.check(ViewCodec.view_from_dict(wrong) == null, "or with a name that is not one of its enum's")
	t.check(ViewCodec.events_from_list([{"kind": "EARTHQUAKE", "seat": 0, "other_seat": -1, "amount": 0,
		"card": ""}]) == null, "and an event of no kind is refused")


# --- helpers ---------------------------------------------------------------

## The card ids `seat` must not be sent, as the game stands after `events`.
func _hidden_from(game: Match, seat: int, events: Array[GameEvent]) -> Array[String]:
	var hidden := {}
	var state := game.state()
	for other in game.player_count():
		if other != seat:
			for card: CardData in game.hand_of(other):
				hidden[String(card.id)] = true
	for card: CardData in state.discard_pile:
		hidden[String(card.id)] = true
	for event: GameEvent in events:
		if event.seat != seat and event.card != null and event.kind in [GameEvent.Kind.CARD_DISCARDED,
				GameEvent.Kind.WONDER_STAGE_BUILT]:
			hidden[String(event.card.id)] = true
	# Less what is public anyway.
	for other in game.player_count():
		for card: CardData in state.seat_at(other).city.structures:
			hidden.erase(String(card.id))
	for card: CardData in game.hand_of(seat):
		hidden.erase(String(card.id))
	# A seat knows what it sold itself, though the card now lies in the pile.
	for event: GameEvent in events:
		if event.seat == seat and event.card != null:
			hidden.erase(String(event.card.id))
	if game.phase() == AWAITING_DIG and game.pending_dig().seat == seat:
		for card: CardData in game.pending_dig().options:
			hidden.erase(String(card.id))
	var ids: Array[String] = []
	ids.assign(hidden.keys())
	return ids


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


## [count, seed] with every seat human, played by the stand-in until `phase`.
func _to_phase(case: Array, phase: Match.Phase) -> Match:
	var game := Match.create_table(case[0], _every(case[0]), _levels(case[0]), case[1])
	var steps := 0
	while game.phase() != phase and game.phase() != FINISHED and steps < 400:
		steps += 1
		var owed := game.waiting_on()
		game.act_for(owed[owed.size() - 1], Match.Proxy.STAND_IN)
	return game if game.phase() == phase else null
