class_name LeaderAiTest
extends RefCounted

## LD6a (docs/19): LeaderAi's four choices, and PositionValue's standing-leader
## term. Seats: 0 Giza Day, 1 Ephesos Day, 2 Rhodes Day; Abu Simbel Night
## where a burial is tested.

var _catalogue: Array[LeaderData] = []


func run(t) -> void:
	_catalogue = LeaderDeal.load_standard()
	_test_standing_term(t)
	_test_draft(t)
	_test_recruit(t)
	_test_extra_recruit(t)
	_test_burial(t)
	_test_untouched_and_slips(t)


func _test_standing_term(t) -> void:
	t.section("leader ai: standing leaders are worth something")
	var state := _state()
	var weights := AiWeights.default()
	var before := PositionValue.of(state, 0, weights)
	state.seat_at(0).leaders.append(_leader(&"archimedes"))
	var early := PositionValue.of(state, 0, weights) - before
	t.check(early > 2.5, "Archimedes in Age I is worth most of a standing leader: %.2f" % early)
	state.age = 3
	state.turn = 6
	var late := PositionValue.of(state, 0, weights)
	state.seat_at(0).leaders.clear()
	t.check(is_equal_approx(late, PositionValue.of(state, 0, weights)), "and nothing on the last turn")
	var zero := AiWeights.default()
	zero.standing_leader = 0.0
	state.age = 1
	state.turn = 1
	state.seat_at(0).leaders.append(_leader(&"archimedes"))
	t.check(is_equal_approx(PositionValue.of(state, 0, zero), before), "the term goes through its weight")


func _test_draft(t) -> void:
	t.section("leader ai: the draft pick")
	var state := _state()
	state.seat_at(0).draft_hand.assign([_leader(&"sappho"), _leader(&"cleopatra")])
	t.check(_ai().choose_draft_pick(state, 0).id == &"cleopatra", "5 VP for 4 coins beats 2 VP for 1")
	state.seat_at(0).draft_hand.assign([_leader(&"sappho"), _leader(&"hammurabi")])
	t.check(_ai().choose_draft_pick(state, 0).id == &"hammurabi", "a whole game's discount beats 2 VP")
	# With 6 coins: Cleopatra 5 VP but -2 treasury points, Nefertiti 4 VP but -1.
	state.seat_at(0).draft_hand.assign([_leader(&"cleopatra"), _leader(&"nefertiti")])
	t.check(_ai().choose_draft_pick(state, 0).id == &"nefertiti", "the price counts: Nefertiti over Cleopatra")


func _test_recruit(t) -> void:
	t.section("leader ai: the recruitment move")
	var state := _state()
	state.seat_at(0).leader_hand.append(_leader(&"cleopatra"))
	var move := _ai().choose_recruit(state, 0)
	t.check(move.action == LeaderMove.Action.RECRUIT and move.leader.id == &"cleopatra",
		"Cleopatra is recruited, not sold")
	var both := _state()
	both.seat_at(0).leader_hand.assign([_leader(&"cleopatra"), _leader(&"nefertiti")])
	var priced := _ai().choose_recruit(both, 0)
	t.check(priced.action == LeaderMove.Action.RECRUIT and priced.leader.id == &"nefertiti",
		"recruiting pays: Nefertiti over Cleopatra, as in the draft")
	var poor := _state()
	poor.seat_at(0).coins = 2
	poor.begin_turn()
	poor.seat_at(0).leader_hand.append(_leader(&"pericles"))
	t.check(_ai().choose_recruit(poor, 0).action != LeaderMove.Action.RECRUIT, "not a leader it cannot pay for")


func _test_extra_recruit(t) -> void:
	t.section("leader ai: Roma Night's extra recruit")
	var state := _state()
	state.seat_at(0).leader_hand.append(_leader(&"cleopatra"))
	t.check(_ai().choose_extra_recruit(state, 0) == _leader(&"cleopatra"), "an affordable 5 VP is taken")
	state.seat_at(0).spendable_coins = 0
	t.check(_ai().choose_extra_recruit(state, 0) == null, "with no budget, declined")
	var late := _state()
	late.age = 3
	late.turn = 6
	late.seat_at(0).leader_hand.append(_leader(&"archimedes"))
	t.check(_ai().choose_extra_recruit(late, 0) == null,
		"declined when worth less than its price: a discount on the last turn")


func _test_burial(t) -> void:
	t.section("leader ai: Abu Simbel's burial")
	var state := _state(["abusimbel_b", "ephesos_a", "rhodos_a"])
	state.seat_at(0).leaders.assign([_leader(&"cleopatra"), _leader(&"pericles")])
	t.check(_ai().choose_burial(state, 0) == _leader(&"pericles"),
		"bury Pericles (12 VP buried, 0 red cards) rather than Cleopatra (10 buried, 5 lost)")


func _test_untouched_and_slips(t) -> void:
	t.section("leader ai: the state is untouched; slips are seeded")
	var state := _state()
	state.seat_at(0).leader_hand.append(_leader(&"cleopatra"))
	state.seat_at(0).draft_hand.assign([_leader(&"sappho"), _leader(&"zenobia")])
	var coins := state.seat_at(0).coins
	_ai().choose_recruit(state, 0)
	_ai().choose_draft_pick(state, 0)
	t.check(state.seat_at(0).coins == coins and state.seat_at(0).leader_hand.size() == 1
		and state.seat_at(0).leaders.is_empty() and state.seat_at(0).draft_hand.size() == 2,
		"choosing changes nothing")
	var picks_a := []
	var picks_b := []
	var other := false
	var easy_a := LeaderAi.new(AiWeights.default(), AiPlayer.Difficulty.EASY, SeededRng.new(5))
	var easy_b := LeaderAi.new(AiWeights.default(), AiPlayer.Difficulty.EASY, SeededRng.new(5))
	for i in 40:
		picks_a.append(easy_a.choose_draft_pick(state, 0))
		picks_b.append(easy_b.choose_draft_pick(state, 0))
		other = other or picks_a.back() != _ai().choose_draft_pick(state, 0)
	t.check(picks_a == picks_b, "an Easy seat's slips replay from its seed")
	t.check(other, "and it does slip")


# --- helpers ---------------------------------------------------------------

func _ai() -> LeaderAi:
	return LeaderAi.new(AiWeights.default())


func _state(ids: Array = ["gizah_a", "ephesos_a", "rhodos_a"]) -> GameState:
	var wonders: Array[WonderData] = []
	for id in ids:
		wonders.append(load("res://Data/Wonders/%s.tres" % id))
	var state := GameState.create(wonders, SeededRng.new(13), true)
	state.begin_turn()
	return state


func _leader(id: StringName) -> LeaderData:
	for leader in _catalogue:
		if leader.id == id:
			return leader
	return null
