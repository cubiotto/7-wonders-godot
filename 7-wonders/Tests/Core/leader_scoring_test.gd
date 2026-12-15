class_name LeaderScoringTest
extends RefCounted

## LD5b (docs/19): leaders that score at game end with an effect the base game
## lacks -- Alexander, Midas, Justinian, Plato, Aristotle.

var _catalogue: Array[LeaderData] = []


func run(t) -> void:
	_catalogue = LeaderDeal.load_standard()
	_test_alexander(t)
	_test_midas(t)
	_test_justinian(t)
	_test_plato(t)
	_test_aristotle(t)


func _test_alexander(t) -> void:
	t.section("leader scoring: Alexander")
	var state := _state()
	var seat := state.seat_at(0)
	for token in [1, 3, -1, 5, 0]:
		seat.add_conflict_token(token)
	seat.leaders.append(_leader(&"alexander"))
	t.check(Scorer.score_seat(state, 0).leaders == 3, "three victory tokens, 3 VP; a defeat counts none")
	t.check(Scorer.score_seat(state, 0).military == 8, "and the tokens still score their own 8")


func _test_midas(t) -> void:
	t.section("leader scoring: Midas")
	var state := _state()
	var seat := state.seat_at(0)
	seat.coins = 11
	seat.leaders.append(_leader(&"midas"))
	var score := Scorer.score_seat(state, 0)
	t.check(score.leaders == 3 and score.treasury == 3, "11 coins: 3 on the treasury line and 3 more from Midas")


func _test_justinian(t) -> void:
	t.section("leader scoring: Justinian")
	var state := _state()
	var seat := state.seat_at(0)
	seat.leaders.append(_leader(&"justinian"))
	for path in ["age1/altar", "age1/stockade", "age1/barracks"]:
		seat.build_structure(_card(path))
	t.check(Scorer.score_seat(state, 0).leaders == 0, "blue and red without green: no set")
	seat.build_structure(_card("age1/apothecary"))
	t.check(Scorer.score_seat(state, 0).leaders == 3, "one blue, red and green: 3 VP")
	seat.build_structure(_card("age1/workshop"))
	t.check(Scorer.score_seat(state, 0).leaders == 3,
		"1 blue, 2 red, 2 green: still one set, the scarcest colour decides")
	seat.build_structure(_card("age1/baths"))
	t.check(Scorer.score_seat(state, 0).leaders == 6, "two of each: 6 VP")
	seat.leaders.append(_leader(&"caesar"))
	t.check(Scorer.score_seat(state, 0).leaders == 6, "Caesar completes no set (L1)")


func _test_plato(t) -> void:
	t.section("leader scoring: Plato")
	var state := _state()
	var seat := state.seat_at(0)
	seat.leaders.append(_leader(&"plato"))
	for path in ["age1/lumber_yard", "age1/glassworks_1", "age1/altar", "age1/tavern",
			"age1/stockade", "age1/apothecary"]:
		seat.build_structure(_card(path))
	t.check(Scorer.score_seat(state, 0).leaders == 0, "six colours, no purple: no set")
	seat.build_structure(_card("age3/builders_guild"))
	t.check(Scorer.score_seat(state, 0).leaders == 7, "all seven: 7 VP")


func _test_aristotle(t) -> void:
	t.section("leader scoring: Aristotle")
	# 4 tablets, 1 compass, a symbol of choice. Alone, the tablet is best
	# (5x5 + 1 = 26, against 16 + 1 + 1 + 7 = 25). With Aristotle a set is
	# worth 10, so the gear is: 25 + 3 = 28, against 26.
	var state := _state()
	var seat := state.seat_at(0)
	for path in ["age1/scriptorium", "age2/library", "age2/school", "age3/university",
			"age1/apothecary", "age3/scientists_guild"]:
		seat.build_structure(_card(path))
	var plain := Scorer.score_seat(state, 0)
	t.check(plain.science == 26 and plain.science_choices == PackedInt32Array([1, 0, 0]),
		"without Aristotle the choice is a tablet, 26")
	seat.leaders.append(_leader(&"aristotle"))
	var score := Scorer.score_seat(state, 0)
	t.check(score.science_choices == PackedInt32Array([0, 0, 1]), "with him, a gear")
	t.check(score.science == 25 and score.leaders == 3,
		"25 on the science line, his 3 on the leaders line: %d, %d" % [score.science, score.leaders])
	t.check(score.total() == plain.total() + 2, "2 more in all")


# --- helpers ---------------------------------------------------------------

func _state() -> GameState:
	var wonders: Array[WonderData] = []
	for id in ["gizah_a", "rhodos_a", "babylon_a"]:
		wonders.append(load("res://Data/Wonders/%s.tres" % id))
	return GameState.create(wonders, SeededRng.new(8), true)


func _leader(id: StringName) -> LeaderData:
	for leader in _catalogue:
		if leader.id == id:
			return leader
	return null


func _card(path: String) -> CardData:
	return load("res://Data/Cards/%s.tres" % path)
