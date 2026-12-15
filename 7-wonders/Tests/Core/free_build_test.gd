class_name FreeBuildTest
extends RefCounted

## Halicarnassus digging a card out of the discard pile.
##
## The rule this suite exists for is the timing, which the rulebook spells out
## and which is easy to get subtly wrong:
##
##   "this special ability takes place at the end of the turn in which this
##    stage is built. If players discard cards this turn (as in the case of
##    the 6th turn of an age), the player can also choose from among them."
##
## So the offer must come after the sixth turn's leftovers have been thrown
## away, not before. Offering it earlier still works, still returns a
## plausible list, and silently excludes exactly the cards the clarification
## goes out of its way to include.
##
## Olympia's free builds are a different shape — standing cost waivers
## applied as a card is built, not an offer at the end of a turn — and are
## covered by `olympia_waiver_test.gd`.

const WONDER_IDS := ["halikarnassos_a", "rhodos_a", "alexandria_a"]

const BUILD := Enums.ActionType.BUILD_STRUCTURE
const WONDER := Enums.ActionType.BUILD_WONDER_STAGE
const DISCARD := Enums.ActionType.DISCARD_FOR_COINS

## Halicarnassus A: stage 1 is 3 VP, stage 2 is the dig, stage 3 is 7 VP.
const DIG_STAGE := 2


func run(t) -> void:
	_test_the_offer(t)
	_test_options_are_legal_builds(t)
	_test_same_turn_discards_are_eligible(t)
	_test_completing_the_build(t)
	_test_declining_and_refusing(t)
	_test_nothing_offered_without_the_wonder(t)


func _test_the_offer(t) -> void:
	t.section("free build: reaching the stage offers a choice")
	var state := _ready_to_dig(t)
	if state == null:
		return
	state.discard_pile.append(_card("age1/altar"))
	state.discard_pile.append(_card("age1/baths"))

	var result := _dig_turn(state)
	t.check(result.ok, "the turn resolves")
	t.check(result.pending_free_builds.size() == 1,
		"one free build is pending, got %d" % result.pending_free_builds.size())
	if result.pending_free_builds.is_empty():
		return

	var pending: PendingFreeBuild = result.pending_free_builds[0]
	t.check(pending.seat == 0, "it belongs to seat 0")
	t.check(pending.source == FreeBuildEffect.Source.DISCARD_PILE,
		"and comes from the discard pile")
	t.check(pending.options.size() == 2,
		"both discarded cards are on offer, got %d" % pending.options.size())
	t.check(not pending.is_empty(), "so the offer is not empty")

	# Nothing has been built yet — the offer is an offer.
	t.check(state.discard_pile.size() == 2, "the pile is untouched until chosen")


func _test_options_are_legal_builds(t) -> void:
	t.section("free build: the cost is waived, the duplicate rule is not")
	var state := _ready_to_dig(t)
	if state == null:
		return
	# Seat 0 already owns an Altar, so the one in the pile is not an option.
	state.seat_at(0).city.add(_card("age1/altar"))
	state.discard_pile.append(_card("age1/altar"))
	state.discard_pile.append(_card("age1/baths"))
	# Two copies of one card collapse — picking either is the same choice.
	state.discard_pile.append(_card("age1/theater"))
	state.discard_pile.append(_card("age1/theater"))

	var result := _dig_turn(state)
	t.check(result.ok, "the turn resolves")
	if result.pending_free_builds.is_empty():
		t.check(false, "a free build is pending")
		return
	var options: Array[CardData] = result.pending_free_builds[0].options
	var ids: Array[String] = []
	for card in options:
		ids.append(String(card.id))
	ids.sort()
	t.check(",".join(ids) == "baths,theater",
		"the Altar it owns and the duplicate Theater are gone, got %s"
			% ",".join(ids))

	t.section("free build: an expensive card is still free")
	state = _ready_to_dig(t)
	if state == null:
		return
	# The Palace costs three resources seat 0 cannot make and cannot buy.
	state.discard_pile.append(_card("age3/palace"))
	result = _dig_turn(state)
	if result.pending_free_builds.is_empty():
		t.check(false, "a free build is pending")
		return
	t.check(result.pending_free_builds[0].options.size() == 1,
		"the Palace is offered despite costing far more than seat 0 has")


## The clarification the whole design is arranged around.
func _test_same_turn_discards_are_eligible(t) -> void:
	t.section("free build: the sixth turn's leftovers are eligible")
	var state := _ready_to_dig(t)
	if state == null:
		return
	state.turn = Enums.TURNS_PER_AGE

	# Two-card hands, as the sixth turn always has. Seat 0 spends one on the
	# wonder; the other is discarded when the age ends, moments before the
	# offer is made.
	var spare := _card("age2/temple")
	_give(state, 0, [_card("age1/altar"), spare])
	_give(state, 1, [_card("age1/baths"), _card("age1/theater")])
	_give(state, 2, [_card("age1/baths"), _card("age1/theater")])
	state.begin_turn()

	var result := TurnResolver.resolve(state, {
		0: _move(state, 0, _card("age1/altar"), WONDER),
		1: _move(state, 1, _card("age1/baths"), DISCARD),
		2: _move(state, 2, _card("age1/baths"), DISCARD),
	})
	t.check(result.ok, "the sixth turn resolves")
	if result.pending_free_builds.is_empty():
		t.check(false, "a free build is pending")
		return

	var offered: Array[String] = []
	for card in result.pending_free_builds[0].options:
		offered.append(String(card.id))
	t.check(offered.has(String(spare.id)),
		"seat 0's own leftover Temple is on offer, got %s" % str(offered))
	t.check(offered.has("theater"),
		"and so are the leftovers from the other seats, got %s" % str(offered))
	# Offering before the leftovers were thrown would have found only the two
	# cards seats 1 and 2 discarded for coins.
	t.check(offered.size() > 2,
		"more than just the cards discarded for coins, got %d" % offered.size())


func _test_completing_the_build(t) -> void:
	t.section("free build: taking the card")
	var state := _ready_to_dig(t)
	if state == null:
		return
	state.discard_pile.append(_card("age1/altar"))
	state.discard_pile.append(_card("age1/baths"))
	var result := _dig_turn(state)
	if result.pending_free_builds.is_empty():
		t.check(false, "a free build is pending")
		return

	var before_city := state.seat_at(0).city.size()
	var before_pile := state.discard_pile.size()
	var before_coins := state.seat_at(0).coins

	var taken := TurnResolver.complete_free_build(state, 0, _card("age1/baths"))
	t.check(taken.ok, "the build is accepted")
	t.check(state.seat_at(0).city.has_structure(&"baths"),
		"the Baths are in the city")
	t.check(state.seat_at(0).city.size() == before_city + 1,
		"the city grew by one")
	t.check(state.discard_pile.size() == before_pile - 1,
		"and the pile shrank by one — the card moved, it was not copied")
	t.check(state.seat_at(0).coins == before_coins,
		"the Baths cost nothing and paid nothing")
	var built := _events_of(taken, GameEvent.Kind.CARD_BUILT)
	t.check(built.size() == 1 and built[0].seat == 0,
		"and the build is logged")

	t.section("free build: a card dug out still pays its own coins")
	state = _ready_to_dig(t)
	if state == null:
		return
	state.discard_pile.append(_card("age1/tavern"))
	result = _dig_turn(state)
	if result.pending_free_builds.is_empty():
		t.check(false, "a free build is pending")
		return
	var coins_before := state.seat_at(0).coins
	var paid := TurnResolver.complete_free_build(state, 0, _card("age1/tavern"))
	t.check(paid.ok, "the Tavern is built")
	t.check(state.seat_at(0).coins == coins_before + 5,
		"and pays its 5 coins, because it has been built, got %d"
			% (state.seat_at(0).coins - coins_before))


func _test_declining_and_refusing(t) -> void:
	t.section("free build: declining, and being refused")
	var state := _ready_to_dig(t)
	if state == null:
		return
	state.discard_pile.append(_card("age1/altar"))
	var _result := _dig_turn(state)

	# The rulebook says the player MAY build one. Lapsing is legal.
	var declined := TurnResolver.complete_free_build(state, 0, null)
	t.check(declined.ok, "declining is not an error")
	t.check(declined.events.is_empty(), "and changes nothing")
	t.check(state.discard_pile.size() == 1, "the pile is untouched")

	# A card that is not in the pile.
	var absent := TurnResolver.complete_free_build(state, 0, _card("age3/palace"))
	t.check(not absent.ok, "a card that is not in the pile is refused")
	t.check(state.seat_at(0).city.size() > 0 and
			not state.seat_at(0).city.has_structure(&"palace"),
		"and is not built anyway")

	# A card the seat already owns.
	state.seat_at(0).city.add(_card("age1/altar"))
	var duplicate := TurnResolver.complete_free_build(state, 0, _card("age1/altar"))
	t.check(not duplicate.ok, "a structure the seat already has is refused")
	t.check(state.discard_pile.size() == 1, "and stays in the pile")

	var nobody := TurnResolver.complete_free_build(state, 99, _card("age1/altar"))
	t.check(not nobody.ok, "an impossible seat is refused")


func _test_nothing_offered_without_the_wonder(t) -> void:
	t.section("free build: only Halicarnassus digs")
	# Seat 1 is Rhodes. Building its stages offers nothing.
	var state := _table()
	if state == null:
		t.check(false, "the table loads")
		return
	state.discard_pile.append(_card("age1/altar"))
	state.discard_pile.append(_card("age1/baths"))
	_stock(state, 1, ["age1/ore_vein", "age1/clay_pit", "age1/lumber_yard",
		"age2/sawmill"])
	var card := _card("age1/theater")
	_give(state, 0, [card])
	_give(state, 1, [card])
	_give(state, 2, [card])
	state.begin_turn()
	var result := TurnResolver.resolve(state, {
		0: _move(state, 0, card, DISCARD),
		1: _move(state, 1, card, WONDER),
		2: _move(state, 2, card, DISCARD),
	})
	t.check(result.ok, "the turn resolves")
	t.check(result.pending_free_builds.is_empty(),
		"Rhodes' stage offers nothing, got %d"
			% result.pending_free_builds.size())

	t.section("free build: an empty pile offers nothing")
	state = _ready_to_dig(t)
	if state == null:
		return
	# Nothing put in the pile, and no seat discards this turn.
	result = _dig_turn(state, BUILD)
	t.check(result.ok, "the turn resolves")
	t.check(result.pending_free_builds.is_empty(),
		"with nothing to dig for, no choice is offered")


# --- fixtures --------------------------------------------------------------

## A table where seat 0 is one turn away from Halicarnassus' dig: stage 1 is
## already up, and the city makes the Glass and Papyrus stage 2 costs.
func _ready_to_dig(t) -> GameState:
	var state := _table()
	if state == null:
		t.check(false, "the Halicarnassus table loads")
		return null
	state.seat_at(0).wonder.build_next()
	_stock(state, 0, ["age1/glassworks_1", "age1/press_1"])
	return state


## Resolves the turn in which seat 0 builds the dig stage.
##
## The other seats **build** their card rather than discarding it. That is not
## cosmetic: a discard would land in the pile, and every test here asserts on
## exactly what the pile holds. The Theatre is free, so building it always
## succeeds.
func _dig_turn(state: GameState,
		seat_zero_action: Enums.ActionType = WONDER) -> TurnResult:
	var card := _card("age1/theater")
	for seat in range(state.player_count()):
		_give(state, seat, [card])
	state.begin_turn()
	var choices := {}
	for seat in range(state.player_count()):
		choices[seat] = _move(state, seat, card,
			seat_zero_action if seat == 0 else BUILD)
	var result := TurnResolver.resolve(state, choices)
	# The stage number is only meaningful if the build really happened.
	if seat_zero_action == WONDER and state.seat_at(0).wonder.built_count != DIG_STAGE:
		return TurnResult.rejected(["the dig stage was not reached"])
	return result



func _table() -> GameState:
	return _table_of(WONDER_IDS)


func _table_of(ids: Array) -> GameState:
	var wonders: Array[WonderData] = []
	for id: String in ids:
		var data: WonderData = load("res://Data/Wonders/%s.tres" % id)
		if data == null:
			return null
		wonders.append(data)
	return GameState.create(wonders, SeededRng.new(7))


func _card(path: String) -> CardData:
	return load("res://Data/Cards/%s.tres" % path)


func _stock(state: GameState, seat: int, paths: Array) -> void:
	for path: String in paths:
		var card := _card(path)
		if card != null:
			state.seat_at(seat).city.add(card)


func _give(state: GameState, seat: int, cards: Array) -> void:
	var hand: Array[CardData] = []
	for card: CardData in cards:
		hand.append(card)
	state.seat_at(seat).hand = hand


func _move(state: GameState, seat: int, card: CardData,
		action: Enums.ActionType) -> Move:
	return MoveValidator.new(state, seat).check(card, action)



func _events_of(result: TurnResult, kind: GameEvent.Kind) -> Array[GameEvent]:
	var found: Array[GameEvent] = []
	for event in result.events:
		if event.kind == kind:
			found.append(event)
	return found
