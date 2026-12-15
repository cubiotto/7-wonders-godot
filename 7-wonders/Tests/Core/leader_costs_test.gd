class_name LeaderCostsTest
extends RefCounted

## LD5c (docs/19): leaders that change a cost, and the coin triggers.
##
## Seats: 0 Giza Day (makes Stone), 1 Ephesos Day (Papyrus), 2 Rhodes Day
## (Ore). Nobody makes Wood, Clay, Glass or Textile.

var _catalogue: Array[LeaderData] = []


func run(t) -> void:
	_catalogue = LeaderDeal.load_standard()
	_test_colour_discounts(t)
	_test_wonder_discount(t)
	_test_ramses(t)
	_test_bilkis(t)
	_test_leader_costs(t)
	_test_triggers(t)


func _test_colour_discounts(t) -> void:
	t.section("leader costs: one resource fewer by colour")
	var state := _state()
	t.check(_check(state, 0, "age1/apothecary").status == Move.Status.RESOURCES_SHORT,
		"nobody makes Textile: the Apothecary cannot be built")
	_recruit(state, 0, &"archimedes")
	var move := _check(state, 0, "age1/apothecary")
	t.check(move.is_legal() and move.plan.total_coins() == 0, "Archimedes takes the Textile off: free")
	t.check(_check(state, 0, "age1/stockade").status == Move.Status.RESOURCES_SHORT,
		"a red card is not green")
	_recruit(state, 0, &"leonidas")
	t.check(_check(state, 0, "age1/stockade").is_legal(), "Leonidas: the Stockade's Wood off")
	# Seat 1 buys its Baths' Stone from seat 0 for 2 coins, until Hammurabi.
	t.check(_check(state, 1, "age1/baths").plan.total_coins() == 2, "the Baths cost seat 1 a Stone, 2 coins")
	_recruit(state, 1, &"hammurabi")
	t.check(_check(state, 1, "age1/baths").plan.total_coins() == 0, "Hammurabi: nothing to buy")

	state.seat_at(0).build_structure(_card("age1/apothecary"))
	var chained := _check(state, 0, "age2/dispensary")
	t.check(chained.is_legal() and chained.by_chain and chained.plan.total_coins() == 0,
		"a chain still frees the Dispensary, and says it was the chain")


func _test_wonder_discount(t) -> void:
	t.section("leader costs: Imhotep")
	var state := _state()
	state.seat_at(0).build_structure(_card("age1/lumber_yard"))
	var validator := MoveValidator.new(state, 0)
	t.check(validator.check_stage().status == Move.Status.RESOURCES_SHORT, "1 Wood of the stage's 2: short")
	_recruit(state, 0, &"imhotep")
	t.check(MoveValidator.new(state, 0).check_stage().is_legal(), "Imhotep takes the other off")


func _test_ramses(t) -> void:
	t.section("leader costs: Ramses")
	var state := _state()
	t.check(not _check(state, 0, "age3/builders_guild").is_legal(), "the Builders Guild is out of reach")
	_recruit(state, 0, &"ramses")
	var move := _check(state, 0, "age3/builders_guild")
	t.check(move.is_legal() and move.plan.total_coins() == 0 and not move.by_chain,
		"Ramses builds it free, and not by a chain")
	t.check(not _check(state, 0, "age1/apothecary").is_legal(), "only purple cards")


func _test_bilkis(t) -> void:
	t.section("leader costs: Bilkis")
	var state := _state()
	_recruit(state, 0, &"bilkis")
	var move := _check(state, 0, "age1/apothecary")
	t.check(move.is_legal() and move.plan.coins_to_bank == 1 and move.plan.is_trade_free(),
		"the Textile nobody makes, bought from the bank for 1 coin")
	t.check(_check(state, 0, "age1/baths").plan.total_coins() == 0, "and nothing bought when nothing is needed")
	t.check(not _check(state, 0, "age2/library").is_legal(),
		"once a turn: the Library lacks a Stone and a Textile, one too many")
	_recruit(state, 0, &"archimedes")
	var both := _check(state, 0, "age2/library")
	t.check(both.is_legal() and both.plan.total_coins() == 1,
		"with Archimedes too: one off, one bought, 1 coin")

	# Seat 1 can buy the Baths' Stone from seat 0 for 2, or from the bank for 1.
	_recruit(state, 1, &"bilkis")
	var cheaper := _check(state, 1, "age1/baths")
	t.check(cheaper.plan.total_coins() == 1 and cheaper.plan.coins_to_bank == 1,
		"the cheaper way wins: the bank's 1 coin, not a neighbour's 2")

	var broke := _state()
	_recruit(broke, 0, &"bilkis")
	broke.seat_at(0).coins = 0
	broke.begin_turn()
	t.check(_check(broke, 0, "age1/apothecary").status == Move.Status.COINS_SHORT,
		"the bank's resource is paid for: no coins, no Textile")


func _test_leader_costs(t) -> void:
	t.section("leader costs: Maecenas and Roma")
	var plain := _state()
	var pericles := _leader(&"pericles")
	t.check(RecruitResolver.recruit_cost(plain, 0, pericles) == 6, "Pericles costs 6")
	plain.seat_at(0).leaders.append(_leader(&"maecenas"))
	t.check(RecruitResolver.recruit_cost(plain, 0, pericles) == 0, "after Maecenas, every leader is free")
	t.check(RecruitResolver.recruit_cost(plain, 1, pericles) == 6, "for his seat alone")

	var day := _state(["roma_a", "gizah_a", "ephesos_a"])
	t.check(RecruitResolver.recruit_cost(day, 0, pericles) == 0, "Roma Day recruits free")
	t.check(RecruitResolver.recruit_cost(day, 1, pericles) == 6, "its neighbours pay in full")

	var night := _state(["roma_b", "gizah_a", "ephesos_a"])
	t.check(RecruitResolver.recruit_cost(night, 0, pericles) == 4, "Roma Night pays 2 less: 4")
	t.check(RecruitResolver.recruit_cost(night, 1, pericles) == 5
		and RecruitResolver.recruit_cost(night, 2, pericles) == 5, "both neighbours pay 1 less: 5")
	var sappho := _leader(&"sappho")
	t.check(RecruitResolver.recruit_cost(night, 0, sappho) == 0, "a cost never goes below 0")


func _test_triggers(t) -> void:
	t.section("leader costs: coin triggers")
	var state := _state()
	_recruit(state, 0, &"xenophon")
	var tavern := _check(state, 0, "age1/tavern")
	t.check(TurnResolver.immediate_coins(tavern, state, 0) == 7, "Xenophon: the Tavern's 5, and 2 for a yellow card")
	t.check(TurnResolver.immediate_coins(_check(state, 0, "age1/baths"), state, 0) == 0, "not for a blue one")

	_recruit(state, 0, &"vitruvius")
	state.seat_at(0).build_structure(_card("age1/apothecary"))
	t.check(TurnResolver.immediate_coins(_check(state, 0, "age2/dispensary"), state, 0) == 2,
		"Vitruvius: 2 for a card built through a chain")
	_recruit(state, 1, &"vitruvius")
	t.check(TurnResolver.immediate_coins(_check(state, 1, "age1/baths"), state, 1) == 0,
		"nothing for one paid for")

	var war := _state()
	_recruit(war, 0, &"nero")
	_recruit(war, 1, &"nero")   # seat 1 loses to seat 0, draws with seat 2
	war.seat_at(0).build_structure(_card("age1/stockade"))
	var coins := war.seat_at(0).coins
	ConflictResolver.resolve_age(war, 1)
	t.check(war.seat_at(0).coins == coins + 4, "Nero: two victories, 2 coins each")
	t.check(war.seat_at(1).coins == 6, "Nero with a defeat and a draw: nothing")


# --- helpers ---------------------------------------------------------------

func _state(ids: Array = ["gizah_a", "ephesos_a", "rhodos_a"]) -> GameState:
	var wonders: Array[WonderData] = []
	for id in ids:
		wonders.append(load("res://Data/Wonders/%s.tres" % id))
	var state := GameState.create(wonders, SeededRng.new(9), true)
	state.begin_turn()
	return state


func _leader(id: StringName) -> LeaderData:
	for leader in _catalogue:
		if leader.id == id:
			return leader
	return null


func _recruit(state: GameState, seat: int, id: StringName) -> void:
	state.seat_at(seat).leaders.append(_leader(id))


func _card(path: String) -> CardData:
	return load("res://Data/Cards/%s.tres" % path)


## The card, put in the seat's hand and checked as a build.
func _check(state: GameState, seat: int, path: String) -> Move:
	var card := _card(path)
	if not card in state.seat_at(seat).hand:
		state.seat_at(seat).hand.append(card)
	return MoveValidator.new(state, seat).check(card, Enums.ActionType.BUILD_STRUCTURE)
