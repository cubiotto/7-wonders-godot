class_name LeaderEffectsTest
extends RefCounted

## LD5a (docs/19): recruited leaders whose effects the base game already has.
## Seats: 0 Halicarnassus Night (stage 1: 2 Clay, a dig), 1 Giza Day,
## 2 Babylon Day.

var _catalogue: Array[LeaderData] = []


func run(t) -> void:
	_catalogue = LeaderDeal.load_standard()
	_test_science(t)
	_test_shields(t)
	_test_flat_points(t)
	_test_per_card(t)
	_test_per_stage(t)
	_test_croesus(t)
	_test_solomon(t)


func _test_science(t) -> void:
	t.section("leader effects: science symbols")
	var state := _state()
	var seat := state.seat_at(0)
	t.check(Scorer.score_seat(state, 0).science == 0, "no symbol, no science")
	seat.leaders.append(_leader(&"ptolemy"))
	t.check(Scorer.score_seat(state, 0).science == 1, "Ptolemy's tablet scores 1")
	seat.leaders.append(_leader(&"pythagoras"))
	seat.leaders.append(_leader(&"euclid"))
	t.check(Scorer.score_seat(state, 0).science == 10, "tablet, gear, compass: 3 + a set of 7 = 10")
	seat.build_structure(_card("age1/scriptorium"))
	t.check(Scorer.score_seat(state, 0).science == 13,
		"a card's tablet joins a leader's: 4 + 1 + 1 + 7 = 13")


func _test_shields(t) -> void:
	t.section("leader effects: shields")
	var state := _state()
	var seat := state.seat_at(0)
	seat.leaders.append(_leader(&"caesar"))
	t.check(seat.shields() == 2, "Caesar is 2 shields")
	seat.leaders.append(_leader(&"hannibal"))
	seat.build_structure(_card("age1/stockade"))
	t.check(seat.shields() == 4, "plus Hannibal's 1 and a Stockade's 1")
	ConflictResolver.resolve_age(state, 1)
	t.check(seat.military_score() == 2, "and they win the age's conflicts: +1 +1")


func _test_flat_points(t) -> void:
	t.section("leader effects: flat victory points")
	var state := _state()
	var seat := state.seat_at(0)
	var before := Scorer.score_seat(state, 0).total()
	for id in [&"cleopatra", &"nefertiti", &"sappho", &"zenobia"]:
		seat.leaders.append(_leader(id))
	var score := Scorer.score_seat(state, 0)
	t.check(score.leaders == 14, "5 + 4 + 2 + 3 = 14 on the leaders line, found %d" % score.leaders)
	t.check(score.total() == before + 14, "and in the total")
	t.check(score.civilian == 0, "not on the civilian line")


func _test_per_card(t) -> void:
	t.section("leader effects: per card (ruling L1)")
	var state := _state()
	var seat := state.seat_at(0)
	seat.build_structure(_card("age1/stockade"))
	seat.build_structure(_card("age1/barracks"))
	seat.build_structure(_card("age1/lumber_yard"))
	seat.leaders.append(_leader(&"pericles"))
	t.check(Scorer.score_seat(state, 0).leaders == 4, "Pericles: 2 red cards, 4 VP")
	seat.leaders.append(_leader(&"caesar"))
	t.check(Scorer.score_seat(state, 0).leaders == 4, "Caesar is not a red card: still 4")
	state.seat_at(1).build_structure(_card("age1/guard_tower"))
	t.check(Scorer.score_seat(state, 0).leaders == 4, "a neighbour's red card does not count")
	seat.leaders.append(_leader(&"phidias"))
	t.check(Scorer.score_seat(state, 0).leaders == 5, "Phidias: 1 brown card, 1 VP more")


func _test_per_stage(t) -> void:
	t.section("leader effects: per stage")
	var state := _state()
	var seat := state.seat_at(0)
	seat.leaders.append(_leader(&"amytis"))
	t.check(Scorer.score_seat(state, 0).leaders == 0, "Amytis with no stage: 0")
	seat.build_wonder_stage()
	seat.build_wonder_stage()
	state.seat_at(1).build_wonder_stage()
	t.check(Scorer.score_seat(state, 0).leaders == 4, "2 stages, 4 VP; a neighbour's do not count")


func _test_croesus(t) -> void:
	t.section("leader effects: Croesus pays on recruiting")
	var state := _state()
	_give(state, 0, &"croesus")
	_give(state, 1, &"sappho")
	_give(state, 2, &"zenobia")
	state.begin_turn()
	var result := RecruitResolver.resolve(state, _recruit_all(state))
	t.check(result.ok and state.seat_at(0).coins == 11, "6 - 1 + 6 = %d" % state.seat_at(0).coins)
	var from_bank := false
	for event in result.events:
		from_bank = from_bank or (event.kind == GameEvent.Kind.COINS_FROM_BANK and event.seat == 0 and event.amount == 6)
	t.check(from_bank, "the 6 come from the bank")


func _test_solomon(t) -> void:
	t.section("leader effects: Solomon digs, after Halicarnassus (L4)")
	var empty := _state()
	_give(empty, 1, &"solomon")
	empty.begin_turn()
	var none := RecruitResolver.resolve(empty, _recruit_all(empty))
	t.check(none.ok and none.pending_free_builds.is_empty(), "Age I's empty pile offers nothing")

	var state := _state()
	state.age = 2
	state.discard_pile.append(_card("age1/altar"))
	state.seat_at(0).build_structure(_card("age2/brickyard"))   # 2 Clay for the stage
	_give(state, 0, &"zenobia")
	_give(state, 1, &"solomon")
	state.begin_turn()
	var choices := _recruit_all(state)
	choices[0] = RecruitResolver.check(state, 0, _leader(&"zenobia"), LeaderMove.Action.BUILD_WONDER_STAGE)
	var result := RecruitResolver.resolve(state, choices)
	var pending := result.pending_free_builds
	t.check(result.ok and pending.size() == 2, "two digs are owed: %s" % [result.errors])
	if pending.size() == 2:
		t.check(pending[0].seat == 0 and pending[1].seat == 1, "Halicarnassus first, then Solomon")
		t.check(pending[1].options.size() == 1 and pending[1].options[0].id == &"altar",
			"Solomon is offered the pile")


# --- helpers ---------------------------------------------------------------

func _state() -> GameState:
	var wonders: Array[WonderData] = []
	for id in ["halikarnassos_b", "gizah_a", "babylon_a"]:
		wonders.append(load("res://Data/Wonders/%s.tres" % id))
	return GameState.create(wonders, SeededRng.new(3), true)


func _leader(id: StringName) -> LeaderData:
	for leader in _catalogue:
		if leader.id == id:
			return leader
	return null


func _card(path: String) -> CardData:
	return load("res://Data/Cards/%s.tres" % path)


func _give(state: GameState, seat: int, id: StringName) -> void:
	state.seat_at(seat).leader_hand.append(_leader(id))


func _recruit_all(state: GameState) -> Dictionary:
	var choices := {}
	for seat in range(state.player_count()):
		var hand := state.seat_at(seat).leader_hand
		if not hand.is_empty():
			choices[seat] = RecruitResolver.check(state, seat, hand[0], LeaderMove.Action.RECRUIT)
	return choices
