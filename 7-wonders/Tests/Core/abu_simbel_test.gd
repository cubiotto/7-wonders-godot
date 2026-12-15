class_name AbuSimbelTest
extends RefCounted

## LD5e (docs/19): Abu Simbel's burial. Night stage 1 costs 2 Clay and a Cloth
## and buries a recruited leader; Day's stages 1 and 2 are plain points.
## Seat 0 is Abu Simbel, seat 1 Giza Day, seat 2 Babylon Day.

var _catalogue: Array[LeaderData] = []


func run(t) -> void:
	_catalogue = LeaderDeal.load_standard()
	_test_refused_without_a_leader(t)
	_test_burial_is_owed(t)
	_test_complete_burial(t)
	_test_age_cost(t)


func _test_refused_without_a_leader(t) -> void:
	t.section("abu simbel: a bury stage needs a recruited leader")
	var state := _state("abusimbel_b")
	t.check(MoveValidator.new(state, 0).check_stage().status == Move.Status.NO_LEADER_TO_BURY,
		"Night stage 1 is refused with no leader recruited")
	state.seat_at(0).leader_hand.append(_leader(&"pericles"))
	t.check(MoveValidator.new(state, 0).check_stage().status == Move.Status.NO_LEADER_TO_BURY,
		"one in hand is not recruited")
	state.seat_at(0).leaders.append(_leader(&"caesar"))
	t.check(MoveValidator.new(state, 0).check_stage().is_legal(), "one recruited makes it legal")
	var day := _state("abusimbel_a")
	t.check(MoveValidator.new(day, 0).check_stage().status != Move.Status.NO_LEADER_TO_BURY,
		"Day's stage 1 is plain points: no leader needed")


func _test_burial_is_owed(t) -> void:
	t.section("abu simbel: building the stage owes a burial")
	var state := _state("abusimbel_b")
	state.seat_at(0).leaders.append(_leader(&"caesar"))
	for seat in range(3):
		state.seat_at(seat).hand.assign([_card(["age1/tavern", "age1/altar", "age1/baths"][seat])])
	state.begin_turn()
	var choices := {}
	choices[0] = MoveValidator.new(state, 0).check(state.seat_at(0).hand[0], Enums.ActionType.BUILD_WONDER_STAGE)
	for seat in [1, 2]:
		choices[seat] = MoveValidator.new(state, seat).check(state.seat_at(seat).hand[0], Enums.ActionType.DISCARD_FOR_COINS)
	var result := TurnResolver.resolve(state, choices)
	t.check(result.ok and result.pending_burials == [0], "seat 0 owes a burial: %s" % [result.errors])


func _test_complete_burial(t) -> void:
	t.section("abu simbel: the burial")
	var state := _state("abusimbel_b")
	var seat := state.seat_at(0)
	seat.build_wonder_stage()
	seat.leaders.append(_leader(&"pericles"))
	seat.leaders.append(_leader(&"cleopatra"))
	for path in ["age1/stockade", "age1/barracks"]:
		seat.build_structure(_card(path))
	var before := Scorer.score_seat(state, 0)
	t.check(before.leaders == 9, "before: Pericles 4 (two red) and Cleopatra 5")
	t.check(not LeaderStages.complete_burial(state, 0, null).ok, "a burial cannot be declined")
	t.check(not LeaderStages.complete_burial(state, 0, _leader(&"sappho")).ok,
		"only a leader the seat has recruited")
	t.check(LeaderStages.complete_burial(state, 0, _leader(&"pericles")).ok, "Pericles is buried")
	t.check(seat.buried == [_leader(&"pericles")] and seat.leaders == [_leader(&"cleopatra")],
		"he leaves the recruited leaders, face down")
	var after := Scorer.score_seat(state, 0)
	t.check(after.leaders == 5, "his effect ends: only Cleopatra's 5 left")
	t.check(after.wonders == before.wonders + 12, "he scores twice his printed 6 on the wonders line")


func _test_age_cost(t) -> void:
	t.section("abu simbel: an A leader scores 6")
	var state := _state("abusimbel_b")
	var seat := state.seat_at(0)
	seat.build_wonder_stage()
	var a_leader := LeaderData.new()
	a_leader.id = &"stand_in"
	a_leader.cost_by_age = true
	seat.buried.append(a_leader)
	var maecenas_state := _state("abusimbel_b")
	maecenas_state.seat_at(0).build_wonder_stage()
	maecenas_state.seat_at(0).buried.append(_leader(&"maecenas"))
	t.check(Scorer.score_seat(state, 0).wonders - Scorer.score_seat(maecenas_state, 0).wonders == 4,
		"6 for an A leader, against 2 for Maecenas' printed 1")


# --- helpers ---------------------------------------------------------------

func _state(abu: String) -> GameState:
	var wonders: Array[WonderData] = []
	for id in [abu, "gizah_a", "babylon_a"]:
		wonders.append(load("res://Data/Wonders/%s.tres" % id))
	var state := GameState.create(wonders, SeededRng.new(31), true)
	for path in ["age2/brickyard", "age1/loom_1"]:   # 2 Clay and a Cloth: Night stage 1
		state.seat_at(0).build_structure(_card(path))
	state.begin_turn()
	return state


func _leader(id: StringName) -> LeaderData:
	for leader in _catalogue:
		if leader.id == id:
			return leader
	return null


func _card(path: String) -> CardData:
	return load("res://Data/Cards/%s.tres" % path)
