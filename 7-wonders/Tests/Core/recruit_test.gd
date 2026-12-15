class_name RecruitTest
extends RefCounted

## LD4c (docs/19): the Leaders recruitment turn -- LeaderMove and RecruitResolver.
##
## Seats: 0 Ephesos Night (stage 1 costs 2 Stone, pays 4 coins at once),
## 1 Giza Day (makes Stone), 2 Babylon Day. Seat 1 is seat 0's left neighbour.

var _catalogue: Array[LeaderData] = []


func run(t) -> void:
	_catalogue = LeaderDeal.load_standard()
	_test_recruit(t)
	_test_sell(t)
	_test_stage(t)
	_test_coin_timing(t)
	_test_age_three(t)
	_test_cost_by_age(t)
	_test_refusals(t)


func _test_recruit(t) -> void:
	t.section("recruit: pay the printed cost")
	var state := _state(1)
	_give(state, 0, [&"pericles"])
	_give(state, 1, [&"nero"])
	_give(state, 2, [&"sappho"])
	state.begin_turn()
	var result := RecruitResolver.resolve(state, _all(state, LeaderMove.Action.RECRUIT))
	t.check(result.ok, "every seat recruits: %s" % [result.errors])
	var seat := state.seat_at(0)
	t.check(seat.leaders.size() == 1 and seat.leaders[0].id == &"pericles", "Pericles joins seat 0's leaders")
	t.check(seat.leader_hand.is_empty(), "and leaves its hand")
	t.check(seat.coins == 0, "Pericles cost all 6 coins, %d left" % seat.coins)
	t.check(state.seat_at(1).coins == 5 and state.seat_at(2).coins == 5, "a 1-coin leader costs 1")
	t.check(_has(result, GameEvent.Kind.LEADER_RECRUITED, 0, 6), "the recruit is an event, with its cost")


func _test_sell(t) -> void:
	t.section("recruit: sell a leader for 3 coins")
	var state := _state(1)
	_give(state, 0, [&"caesar", &"plato"])
	_give(state, 1, [&"nero"])
	_give(state, 2, [&"sappho"])
	state.begin_turn()
	var choices := _all(state, LeaderMove.Action.SELL)
	var result := RecruitResolver.resolve(state, choices)
	var seat := state.seat_at(0)
	t.check(result.ok and seat.coins == 9, "a sale pays 3, 6 + 3 = %d" % seat.coins)
	t.check(seat.leaders.is_empty() and not choices[0].leader in state.leader_box,
		"a sold leader is not recruited, nor boxed")
	t.check(seat.leader_hand.size() == 1, "in Age I the other leader stays in hand")
	t.check(_has(result, GameEvent.Kind.LEADER_SOLD, 0, 3), "the sale is an event")


func _test_stage(t) -> void:
	t.section("recruit: a wonder stage built with a leader")
	var state := _state(1)
	state.seat_at(0).build_structure(_card("age2/quarry"))   # 2 Stone: the stage is covered
	_give(state, 0, [&"zenobia"])
	_give(state, 1, [&"nero"])
	_give(state, 2, [&"sappho"])
	state.begin_turn()
	var choices := _all(state, LeaderMove.Action.SELL)
	choices[0] = RecruitResolver.check(state, 0, choices[0].leader, LeaderMove.Action.BUILD_WONDER_STAGE)
	var result := RecruitResolver.resolve(state, choices)
	var seat := state.seat_at(0)
	t.check(result.ok and seat.wonder.built_count == 1, "the stage is built: %s" % [result.errors])
	t.check(seat.leaders.is_empty() and seat.leader_hand.is_empty(), "the leader is spent on it")
	t.check(seat.coins == 10, "its 4 coins arrive at once (ruling L3): 6 + 4 = %d" % seat.coins)
	var stage_event := _find(result, GameEvent.Kind.WONDER_STAGE_BUILT, 0)
	t.check(stage_event != null and stage_event.amount == 1 and stage_event.leader != null
		and stage_event.card == null, "the stage event names the leader, not a card")

	var done := _state(1)
	for i in done.seat_at(0).wonder.stage_count():
		done.seat_at(0).build_wonder_stage()
	_give(done, 0, [&"zenobia"])
	done.begin_turn()
	t.check(RecruitResolver.check(done, 0, done.seat_at(0).leader_hand[0],
		LeaderMove.Action.BUILD_WONDER_STAGE).status == Move.Status.WONDER_COMPLETE,
		"no stage with a finished wonder")


func _test_coin_timing(t) -> void:
	t.section("recruit: everyone pays before anyone receives")
	# Seat 0 buys a Stone from each neighbour for its stage: 2 coins to each.
	# Seat 1 holds 1 coin. Those 2 arrive this turn, too late to spend.
	var state := _state(1)
	state.seat_at(2).build_structure(_card("age1/stone_pit"))
	state.seat_at(1).coins = 1
	_give(state, 0, [&"zenobia"])
	_give(state, 1, [&"nefertiti", &"nero"])
	_give(state, 2, [&"sappho"])
	state.begin_turn()
	var choices := _all(state, LeaderMove.Action.SELL)
	choices[0] = RecruitResolver.check(state, 0, choices[0].leader, LeaderMove.Action.BUILD_WONDER_STAGE)
	t.check(choices[0].is_legal() and choices[0].plan.total_coins() == 4,
		"seat 0's stage buys 2 Stone for 4 coins")
	var greedy := choices.duplicate()
	greedy[1] = RecruitResolver.check(state, 1, _leader(&"nefertiti"), LeaderMove.Action.RECRUIT)
	t.check(greedy[1].status == Move.Status.COINS_SHORT, "seat 1 cannot recruit a 3-coin leader with 1")
	t.check(not RecruitResolver.resolve(state, greedy).ok, "even though 2 coins are on their way to it")
	t.check(state.seat_at(1).coins == 1 and state.seat_at(0).wonder.built_count == 0,
		"and a refused turn moves nothing")

	choices[1] = RecruitResolver.check(state, 1, _leader(&"nero"), LeaderMove.Action.RECRUIT)
	var result := RecruitResolver.resolve(state, choices)
	t.check(result.ok, "a 1-coin recruit is fine: %s" % [result.errors])
	t.check(state.seat_at(1).coins == 2, "seat 1: 1 - 1 + 2 from seat 0 = %d" % state.seat_at(1).coins)
	t.check(state.seat_at(0).coins == 6, "seat 0: 6 - 4 + 4 from the stage = %d" % state.seat_at(0).coins)


func _test_age_three(t) -> void:
	t.section("recruit: Age III returns the unplayed leader")
	var state := _state(3)
	_give(state, 0, [&"caesar", &"plato"])
	_give(state, 1, [&"nero", &"hiram"])
	_give(state, 2, [&"sappho", &"zenobia"])
	state.begin_turn()
	var boxed := state.leader_box.size()
	var result := RecruitResolver.resolve(state, _all(state, LeaderMove.Action.SELL))
	var empty := true
	for seat in state.seats:
		empty = empty and seat.leader_hand.is_empty()
	t.check(result.ok and empty, "no leader is left in any hand")
	t.check(state.leader_box.size() == boxed + 3, "the three unplayed go back in the box")
	t.check(_has(result, GameEvent.Kind.LEADER_RETURNED, 0, 0), "each return is an event")


func _test_cost_by_age(t) -> void:
	t.section("recruit: an A cost is the age")
	var state := _state(2)
	var a_leader := LeaderData.new()
	a_leader.id = &"stand_in"
	a_leader.cost_by_age = true
	state.seat_at(0).leader_hand.append(a_leader)
	state.begin_turn()
	t.check(RecruitResolver.check(state, 0, a_leader, LeaderMove.Action.RECRUIT).coins == 2,
		"in Age II it costs 2")


func _test_refusals(t) -> void:
	t.section("recruit: refusals")
	var state := _state(1)
	_give(state, 0, [&"caesar"])
	_give(state, 1, [&"nero"])
	_give(state, 2, [&"sappho"])
	state.begin_turn()
	var stolen := _all(state, LeaderMove.Action.SELL)
	stolen[0] = LeaderMove.legal(_leader(&"nero"), LeaderMove.Action.SELL)
	t.check(not RecruitResolver.resolve(state, stolen).ok, "a leader from another seat's hand is refused")
	var missing := _all(state, LeaderMove.Action.SELL)
	missing.erase(1)
	t.check(not RecruitResolver.resolve(state, missing).ok, "a seat holding a leader must choose")
	t.check(state.seat_at(0).coins == 6 and state.seat_at(0).leader_hand.size() == 1,
		"and refused turns move nothing")

	state.seat_at(2).leader_hand.clear()
	var two := _all(state, LeaderMove.Action.SELL)
	t.check(not two.has(2) and RecruitResolver.resolve(state, two).ok,
		"a seat holding no leader sits the turn out")

	var plain := GameState.create(_wonders(), SeededRng.new(1))
	plain.seat_at(0).leader_hand.append(_leader(&"caesar"))
	t.check(not RecruitResolver.check(plain, 0, _leader(&"caesar"), LeaderMove.Action.SELL).is_legal(),
		"no recruiting in a game without Leaders")


# --- helpers ---------------------------------------------------------------

func _wonders() -> Array[WonderData]:
	var wonders: Array[WonderData] = []
	for id in ["ephesos_b", "gizah_a", "babylon_a"]:
		wonders.append(load("res://Data/Wonders/%s.tres" % id))
	return wonders


func _state(age: int) -> GameState:
	var state := GameState.create(_wonders(), SeededRng.new(5), true)
	state.age = age
	return state


func _leader(id: StringName) -> LeaderData:
	for leader in _catalogue:
		if leader.id == id:
			return leader
	return null


func _give(state: GameState, seat: int, ids: Array) -> void:
	for id in ids:
		state.seat_at(seat).leader_hand.append(_leader(id))


func _card(path: String) -> CardData:
	return load("res://Data/Cards/%s.tres" % path)


## Each seat that holds a leader plays its first one with `action`, checked.
func _all(state: GameState, action: LeaderMove.Action) -> Dictionary:
	var choices := {}
	for seat in range(state.player_count()):
		var hand := state.seat_at(seat).leader_hand
		if not hand.is_empty():
			choices[seat] = RecruitResolver.check(state, seat, hand[0], action)
	return choices


func _find(result: TurnResult, kind: GameEvent.Kind, seat: int) -> GameEvent:
	for event in result.events:
		if event.kind == kind and event.seat == seat:
			return event
	return null


func _has(result: TurnResult, kind: GameEvent.Kind, seat: int, amount: int) -> bool:
	var event := _find(result, kind, seat)
	return event != null and event.amount == amount
