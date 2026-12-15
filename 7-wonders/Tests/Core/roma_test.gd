class_name RomaTest
extends RefCounted

## LD5d (docs/19): Roma. Day: no resource, every leader free. Night: no
## resource; stage 1 takes 5 coins and draws 4 leaders; stages 2 and 3
## recruit an extra leader (+3 VP); Age III's unplayed leader is kept.
## Seat 0 is Roma, seat 1 Giza Day, seat 2 Babylon Day.

var _catalogue: Array[LeaderData] = []


func run(t) -> void:
	_catalogue = LeaderDeal.load_standard()
	_test_no_resource(t)
	_test_draw_on_card_stage(t)
	_test_draw_on_leader_stage(t)
	_test_extra_recruit(t)
	_test_keeps_leaders(t)


func _test_no_resource(t) -> void:
	t.section("roma: the board produces nothing")
	for id in ["roma_a", "roma_b"]:
		var state := _state(id)
		t.check(state.seat_at(0).production_own().fixed_total() == 0, "%s makes nothing for itself" % id)
		t.check(state.seat_at(0).production_for_sale().fixed_total() == 0, "%s sells nothing" % id)
	t.check(_state("roma_a").seat_at(1).production_own().fixed_total() == 1, "Giza still makes its Stone")


func _test_draw_on_card_stage(t) -> void:
	t.section("roma: stage 1, built with a card")
	var state := _state("roma_b")
	_stage_one_resources(state)
	for seat in range(3):
		state.seat_at(seat).hand.assign([_card(["age1/tavern", "age1/altar", "age1/baths"][seat])])
	state.begin_turn()
	var choices := {}
	choices[0] = MoveValidator.new(state, 0).check(state.seat_at(0).hand[0], Enums.ActionType.BUILD_WONDER_STAGE)
	for seat in [1, 2]:
		choices[seat] = MoveValidator.new(state, seat).check(state.seat_at(seat).hand[0], Enums.ActionType.DISCARD_FOR_COINS)
	var box := state.leader_box.size()
	var result := TurnResolver.resolve(state, choices)
	t.check(result.ok and state.seat_at(0).wonder.built_count == 1, "the stage is built: %s" % [result.errors])
	t.check(state.seat_at(0).leader_hand.size() == 4 and state.leader_box.size() == box - 4,
		"4 leaders drawn from the box into the hand")
	t.check(state.seat_at(0).coins == 11, "and 5 coins: 6 + 5 = %d" % state.seat_at(0).coins)


func _test_draw_on_leader_stage(t) -> void:
	t.section("roma: stage 1, built with a leader")
	var state := _state("roma_b")
	_stage_one_resources(state)
	_give(state, 0, &"zenobia")
	_give(state, 1, &"sappho")
	_give(state, 2, &"nero")
	state.begin_turn()
	var choices := _sell_all(state)
	choices[0] = RecruitResolver.check(state, 0, _leader(&"zenobia"), LeaderMove.Action.BUILD_WONDER_STAGE)
	var result := RecruitResolver.resolve(state, choices)
	t.check(result.ok and state.seat_at(0).leader_hand.size() == 4, "the draw works in a recruitment turn too")
	var seeded := _state("roma_b")
	_stage_one_resources(seeded)
	for seat in range(3):
		_give(seeded, seat, [&"zenobia", &"sappho", &"nero"][seat])
	seeded.begin_turn()
	var again := _sell_all(seeded)
	again[0] = RecruitResolver.check(seeded, 0, _leader(&"zenobia"), LeaderMove.Action.BUILD_WONDER_STAGE)
	RecruitResolver.resolve(seeded, again)
	t.check(seeded.seat_at(0).leader_hand == state.seat_at(0).leader_hand, "drawn on the game's seed")


func _test_extra_recruit(t) -> void:
	t.section("roma: stages 2 and 3 recruit one more")
	var state := _state("roma_b")
	state.seat_at(0).build_wonder_stage()   # stage 1 already up
	for path in ["age1/stone_pit", "age1/clay_pool", "age1/glassworks_1"]:
		state.seat_at(0).build_structure(_card(path))
	_give(state, 0, &"zenobia")
	_give(state, 0, &"pericles")
	_give(state, 1, &"sappho")
	_give(state, 2, &"nero")
	state.begin_turn()
	var choices := _sell_all(state)
	choices[0] = RecruitResolver.check(state, 0, _leader(&"zenobia"), LeaderMove.Action.BUILD_WONDER_STAGE)
	var result := RecruitResolver.resolve(state, choices)
	t.check(result.ok and result.pending_recruits == [0], "stage 2 owes seat 0 a recruit")

	t.check(not LeaderStages.complete_extra_recruit(state, 0, _leader(&"sappho")).ok,
		"only a leader in its own hand")
	var extra := LeaderStages.complete_extra_recruit(state, 0, _leader(&"pericles"))
	var seat := state.seat_at(0)
	t.check(extra.ok and seat.leaders.size() == 1 and seat.leaders[0].id == &"pericles",
		"Pericles is recruited")
	t.check(seat.coins == 2, "for 6 - 2 = 4 coins, Roma Night's own discount: 6 - 4 = %d" % seat.coins)
	t.check(Scorer.score_seat(state, 0).wonders == 3, "and the stage's 3 VP")

	var poor := _state("roma_b")
	poor.seat_at(0).leader_hand.append(_leader(&"pericles"))
	poor.seat_at(0).coins = 3
	poor.begin_turn()
	t.check(not LeaderStages.complete_extra_recruit(poor, 0, _leader(&"pericles")).ok,
		"not with 3 coins for a 4-coin leader")
	t.check(LeaderStages.complete_extra_recruit(poor, 0, null).ok and poor.seat_at(0).leaders.is_empty(),
		"declining is allowed and recruits nobody")

	var empty := _state("roma_b")
	empty.seat_at(0).build_wonder_stage()
	for path in ["age1/stone_pit", "age1/clay_pool", "age1/glassworks_1"]:
		empty.seat_at(0).build_structure(_card(path))
	_give(empty, 0, &"zenobia")
	_give(empty, 1, &"sappho")
	_give(empty, 2, &"nero")
	empty.begin_turn()
	var spent := _sell_all(empty)
	spent[0] = RecruitResolver.check(empty, 0, _leader(&"zenobia"), LeaderMove.Action.BUILD_WONDER_STAGE)
	t.check(RecruitResolver.resolve(empty, spent).pending_recruits.is_empty(),
		"no recruit is owed with no leader left in hand")


func _test_keeps_leaders(t) -> void:
	t.section("roma: Night keeps Age III's leader")
	var state := _state("roma_b")
	state.age = 3
	_give(state, 0, &"zenobia")
	_give(state, 0, &"pericles")
	_give(state, 1, &"sappho")
	_give(state, 1, &"hiram")
	state.begin_turn()
	var result := RecruitResolver.resolve(state, _sell_all(state))
	t.check(result.ok and state.seat_at(0).leader_hand.size() == 1, "Roma Night keeps its unplayed leader")
	t.check(state.seat_at(1).leader_hand.is_empty(), "Giza returns its own")
	var day := _state("roma_a")
	day.age = 3
	_give(day, 0, &"zenobia")
	_give(day, 0, &"pericles")
	day.begin_turn()
	RecruitResolver.resolve(day, _sell_all(day))
	t.check(day.seat_at(0).leader_hand.is_empty(), "Roma Day does not keep")


# --- helpers ---------------------------------------------------------------

func _state(roma: String) -> GameState:
	var wonders: Array[WonderData] = []
	for id in [roma, "gizah_a", "babylon_a"]:
		wonders.append(load("res://Data/Wonders/%s.tres" % id))
	var state := GameState.create(wonders, SeededRng.new(21), true)
	state.leader_box.assign(_catalogue.slice(20))
	return state


func _stage_one_resources(state: GameState) -> void:
	state.seat_at(0).build_structure(_card("age1/lumber_yard"))
	state.seat_at(0).build_structure(_card("age1/clay_pool"))


func _leader(id: StringName) -> LeaderData:
	for leader in _catalogue:
		if leader.id == id:
			return leader
	return null


func _give(state: GameState, seat: int, id: StringName) -> void:
	state.seat_at(seat).leader_hand.append(_leader(id))


func _card(path: String) -> CardData:
	return load("res://Data/Cards/%s.tres" % path)


func _sell_all(state: GameState) -> Dictionary:
	var choices := {}
	for seat in range(state.player_count()):
		var hand := state.seat_at(seat).leader_hand
		if not hand.is_empty():
			choices[seat] = RecruitResolver.check(state, seat, hand[0], LeaderMove.Action.SELL)
	return choices
