class_name OlympiaWaiverTest
extends RefCounted

## Olympia's free builds, 2nd edition.
##
## Day, stage 2: "you can construct the first Age card in each color for
## free." A standing cost waiver, like a chain, checked against the city as
## it stands BEFORE the card goes in: a colour the city holds none of yet.
## `MoveValidator` applies it by itself -- there is never a reason to pay
## instead -- and marks the move `uses_free_build` so the UI can say why.
##
## Night, stages 1 and 2: the card built on the first turn of each age, and
## on the sixth, is free -- a building only, and a turn spent otherwise gives
## that turn's free build up (the owner's ruling, docs/04). Tied to the
## turn, so nothing is stored.
##
## Tables: seat 0 Olympia (Clay), seat 1 Rhodes Day (Ore) on its left, seat 2
## Alexandria Day (Glass) on its right. Nobody makes Wood.

const DAY_IDS := ["olympia_a", "rhodos_a", "alexandria_a"]
const NIGHT_IDS := ["olympia_b", "rhodos_a", "alexandria_a"]

const BUILD := Enums.ActionType.BUILD_STRUCTURE
const WONDER := Enums.ActionType.BUILD_WONDER_STAGE
const DISCARD := Enums.ActionType.DISCARD_FOR_COINS


func run(t) -> void:
	_test_day_needs_its_stage(t)
	_test_day_frees_the_first_of_a_colour(t)
	_test_day_frees_only_the_first(t)
	_test_day_is_a_waiver_not_a_chain(t)
	_test_day_through_a_turn(t)
	_test_night_first_turn(t)
	_test_night_sixth_turn(t)
	_test_night_needs_its_stages(t)
	_test_night_through_a_turn(t)


func _test_day_needs_its_stage(t) -> void:
	t.section("olympia day: nothing is free before stage 2")
	var state := _table(DAY_IDS)
	if state == null:
		t.check(false, "the Olympia table loads")
		return
	var stockade := _card("age1/stockade")
	_give(state, 0, [stockade])
	state.begin_turn()
	# The Stockade costs 1 Wood, and nobody at this table makes Wood.
	t.check(_check(state, stockade, BUILD).status == Move.Status.RESOURCES_SHORT,
		"with no stage built, the Stockade is out of reach")
	state.seat_at(0).wonder.build_next()
	t.check(_check(state, stockade, BUILD).status == Move.Status.RESOURCES_SHORT,
		"and stage 1 alone is only points")


func _test_day_frees_the_first_of_a_colour(t) -> void:
	t.section("olympia day: the first card of a colour costs nothing")
	var state := _day_ready(t)
	if state == null:
		return
	var stockade := _card("age1/stockade")
	var timber := _card("age1/timber_yard")
	var magistrates := _card("age3/magistrates_guild")
	_give(state, 0, [stockade, timber, magistrates])
	state.begin_turn()

	var red := _check(state, stockade, BUILD)
	t.check(red.is_legal(), "the Stockade is buildable though nobody makes Wood")
	t.check(red.is_free() and red.uses_free_build, "for nothing, and the move says why")
	# A coin cost is a cost too. The board's Clay is not a brown CARD, so the
	# city holds no brown yet.
	var brown := _check(state, timber, BUILD)
	t.check(brown.is_legal() and brown.plan.coins_to_bank == 0 and brown.uses_free_build,
		"the Timber Yard's coin is waived as well")
	var purple := _check(state, magistrates, BUILD)
	t.check(purple.is_legal() and purple.uses_free_build,
		"and a guild, 3 Wood and all, is free as the first purple card")
	# A wonder stage has no card cost to waive: stage 3 is 3 Clay, and the
	# board alone makes one.
	t.check(_check(state, stockade, WONDER).status == Move.Status.RESOURCES_SHORT,
		"a wonder stage is paid for as printed")
	t.check(not _check(state, stockade, DISCARD).uses_free_build,
		"and a discard is never flagged")
	# One build per card in the list, not a paid one and a free one.
	var builds := 0
	for move in MoveValidator.new(state, 0).legal_moves():
		if move.card == stockade and move.action == BUILD:
			builds += 1
	t.check(builds == 1, "the move list offers the Stockade's build once, got %d" % builds)


func _test_day_frees_only_the_first(t) -> void:
	t.section("olympia day: only the first of each colour")
	var state := _day_ready(t)
	if state == null:
		return
	_stock(state, 0, ["age1/stockade"])
	var barracks := _card("age1/barracks")
	_give(state, 0, [barracks])
	state.begin_turn()
	# A red card is already built. The Barracks' Ore comes from Rhodes at 2.
	var second := _check(state, barracks, BUILD)
	t.check(second.is_legal() and not second.uses_free_build,
		"the second red card is not waived")
	t.check(second.plan.total_coins() == 2, "and pays 2 for Rhodes' Ore, got %d"
		% second.plan.total_coins())


func _test_day_is_a_waiver_not_a_chain(t) -> void:
	t.section("olympia day: a chain comes first, a duplicate is still refused")
	var state := _day_ready(t)
	if state == null:
		return
	# The Scriptorium chains to the Courthouse; the city holds no blue card.
	_stock(state, 0, ["age1/scriptorium"])
	var courthouse := _card("age2/courthouse")
	var scriptorium := _card("age1/scriptorium")
	_give(state, 0, [courthouse, scriptorium])
	state.begin_turn()
	var chained := _check(state, courthouse, BUILD)
	t.check(chained.is_legal() and chained.is_free() and not chained.uses_free_build,
		"free by the chain, so not flagged as the wonder's")
	t.check(_check(state, scriptorium, BUILD).status == Move.Status.DUPLICATE_STRUCTURE,
		"and a card already built is refused whatever waives its cost")


func _test_day_through_a_turn(t) -> void:
	t.section("olympia day: a waived build through a real turn")
	var state := _day_ready(t)
	if state == null:
		return
	var stockade := _card("age1/stockade")
	var altar := _card("age1/altar")
	_give(state, 0, [stockade])
	_give(state, 1, [altar])
	_give(state, 2, [altar])
	state.begin_turn()
	var result := TurnResolver.resolve(state, {
		0: _check(state, stockade, BUILD),
		1: MoveValidator.new(state, 1).check(altar, DISCARD),
		2: MoveValidator.new(state, 2).check(altar, DISCARD),
	})
	t.check(result.ok, "the turn resolves")
	t.check(state.seat_at(0).city.has_structure(&"stockade"), "the Stockade is up")
	t.check(state.seat_at(0).coins == Enums.STARTING_COINS, "and no coin moved")
	# Next turn the same colour is no longer free.
	var barracks := _card("age1/barracks")
	_give(state, 0, [barracks])
	state.begin_turn()
	t.check(not _check(state, barracks, BUILD).uses_free_build,
		"and next turn red is no longer the first")


func _test_night_first_turn(t) -> void:
	t.section("olympia night: stage 1 frees the first turn's card, and only it")
	var state := _night_ready(t, 1)
	if state == null:
		return
	# Age II, turn 1: stage 1 was built last age.
	state.age = 2
	state.turn = 1
	var stockade := _card("age1/stockade")
	_give(state, 0, [stockade])
	state.begin_turn()
	var first := _check(state, stockade, BUILD)
	t.check(first.is_legal() and first.is_free() and first.uses_free_build,
		"the Stockade builds free on the first turn though nobody makes Wood")
	t.check(MoveValidator.new(state, 0).waives_this_turn(), "and the validator says so")
	# The ruling: a building only. A wonder stage costs what it costs, and a
	# discard is a discard -- either one gives up the turn's free build.
	t.check(_check(state, stockade, WONDER).status == Move.Status.RESOURCES_SHORT,
		"the next stage (3 Clay) is not waived")
	t.check(not _check(state, stockade, DISCARD).uses_free_build, "nor is a discard")
	var free_later := 0
	for turn in range(2, Enums.TURNS_PER_AGE + 1):
		state.turn = turn
		if _check(state, stockade, BUILD).is_legal():
			free_later += 1
	t.check(free_later == 0, "turns 2 to 6 are paid for as printed, %d were free" % free_later)


func _test_night_sixth_turn(t) -> void:
	t.section("olympia night: stage 2 frees the sixth turn's card")
	var state := _night_ready(t, 2)
	if state == null:
		return
	var stockade := _card("age1/stockade")
	_give(state, 0, [stockade])
	state.turn = Enums.TURNS_PER_AGE
	state.begin_turn()
	t.check(_check(state, stockade, BUILD).uses_free_build,
		"the card played on the sixth turn is free")
	state.turn = Enums.TURNS_PER_AGE - 1
	t.check(_check(state, stockade, BUILD).status == Move.Status.RESOURCES_SHORT,
		"the fifth turn's is not")
	# Stage 1 is built too, so turn 1 is free as well: both stages stand.
	state.turn = 1
	t.check(_check(state, stockade, BUILD).uses_free_build, "and turn 1 still is")


func _test_night_needs_its_stages(t) -> void:
	t.section("olympia night: nothing is free without the stage")
	var state := _table(NIGHT_IDS)
	if state == null:
		t.check(false, "the Olympia Night table loads")
		return
	var stockade := _card("age1/stockade")
	_give(state, 0, [stockade])
	state.begin_turn()
	for turn in [1, Enums.TURNS_PER_AGE]:
		state.turn = turn
		t.check(_check(state, stockade, BUILD).status == Move.Status.RESOURCES_SHORT,
			"turn %d is not free with no stage built" % turn)
	# Stage 1 alone frees turn 1, not turn 6.
	state.seat_at(0).wonder.build_next()
	state.turn = Enums.TURNS_PER_AGE
	t.check(not MoveValidator.new(state, 0).waives_this_turn(),
		"stage 1 does nothing for the sixth turn")


func _test_night_through_a_turn(t) -> void:
	t.section("olympia night: a free first card through a real turn")
	var state := _night_ready(t, 1)
	if state == null:
		return
	state.age = 2
	state.turn = 1
	var stockade := _card("age1/stockade")
	var altar := _card("age1/altar")
	_give(state, 0, [stockade])
	_give(state, 1, [altar])
	_give(state, 2, [altar])
	state.begin_turn()
	var result := TurnResolver.resolve(state, {
		0: _check(state, stockade, BUILD),
		1: MoveValidator.new(state, 1).check(altar, DISCARD),
		2: MoveValidator.new(state, 2).check(altar, DISCARD),
	})
	t.check(result.ok and state.seat_at(0).city.has_structure(&"stockade"),
		"the Stockade is up")
	t.check(state.seat_at(0).coins == Enums.STARTING_COINS, "and no coin moved")


# --- fixtures --------------------------------------------------------------

## Seat 0 on Olympia Day with stage 2 up. Stages are put up directly: what is
## under test is what the ability does once it exists.
func _day_ready(t) -> GameState:
	var state := _table(DAY_IDS)
	if state == null:
		t.check(false, "the Olympia table loads")
		return null
	state.seat_at(0).wonder.build_next()
	state.seat_at(0).wonder.build_next()
	return state


func _check(state: GameState, card: CardData, action: Enums.ActionType) -> Move:
	return MoveValidator.new(state, 0).check(card, action)


func _table(ids: Array) -> GameState:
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


## Seat 0 on Olympia Night with its first `stages` stages up, directly.
func _night_ready(t, stages: int) -> GameState:
	var state := _table(NIGHT_IDS)
	if state == null:
		t.check(false, "the Olympia Night table loads")
		return null
	for _i in range(stages):
		state.seat_at(0).wonder.build_next()
	return state
