class_name PlayerStateTest
extends RefCounted

## A seat combines a City and a WonderProgress, so most of what is tested
## here is that the combination is right where the two differ -- shields and
## production come from both, and getting either from only one is a bug that
## looks correct in isolation.


func run(t) -> void:
	_test_setup(t)
	_test_coin_timing(t)
	_test_effects_and_production(t)
	_test_shields(t)
	_test_military(t)
	_test_clone(t)


func _test_setup(t) -> void:
	t.section("seat: setup")
	var seat := _seat(0, "gizah_a")
	if seat == null:
		t.check(false, "gizah_a loads")
		return

	# "Each player begins the game with 3 value 1 coins" -- rulebook set-up.
	t.check(seat.coins == 3, "a seat starts with 3 coins, has %d" % seat.coins)
	t.check(seat.spendable_coins == 3, "and the snapshot starts in step")
	t.check(seat.seat == 0, "the seat index is kept")
	t.check(seat.city.size() == 0, "the city starts empty")
	t.check(seat.wonder.built_count == 0, "the wonder starts unbuilt")
	t.check(seat.hand.is_empty(), "the hand starts empty")
	t.check(seat.conflict_tokens.is_empty(), "with no war record")
	t.check(seat.board_resource() == Enums.ResourceType.STONE,
		"Giza's board produces stone")


func _test_coin_timing(t) -> void:
	t.section("seat: the coin-timing rule")
	var seat := _seat(0, "gizah_a")
	if seat == null:
		return

	seat.receive(6)
	t.check(seat.coins == 9, "income arrives immediately")
	t.check(seat.spendable_coins == 3,
		"but the spendable snapshot does not move until the next turn")

	seat.begin_turn()
	t.check(seat.spendable_coins == 9, "the new turn picks the income up")

	seat.pay(4)
	t.check(seat.coins == 5, "paying reduces the treasury")
	t.check(seat.spendable_coins == 5,
		"and this turn's remaining budget with it")

	# Only Babylon B stage 2 pays twice in one turn, and it must be held to
	# what it started the turn with rather than getting a fresh allowance.
	seat.receive(100)
	t.check(seat.spendable_coins == 5,
		"income during the turn does not top the budget back up")
	seat.pay(5)
	t.check(seat.spendable_coins == 0, "a second payment spends the rest of it")
	t.check(seat.coins == 100, "while the treasury keeps what arrived")

	# This is the rulebook's own worked example: a seat short of coins at the
	# start of the turn cannot spend what a neighbour pays it during that turn.
	var poor := _seat(1, "babylon_a")
	if poor != null:
		poor.begin_turn()
		poor.receive(8)
		t.check(poor.coins == 11 and poor.spendable_coins == 3,
			"selling this turn does not fund a build this turn")


func _test_effects_and_production(t) -> void:
	t.section("seat: effects and production come from card and board")
	var seat := _seat(0, "alexandria_a")
	if seat == null:
		t.check(false, "alexandria_a loads")
		return

	t.check(seat.all_effects().is_empty(), "a bare seat has no effects yet")

	var ore := _card("age1/ore_vein")
	if ore == null:
		t.check(false, "ore_vein loads")
		return
	seat.build_structure(ore)
	t.check(seat.all_effects().size() == ore.effects.size(), "a built card contributes")

	var own := seat.production_own()
	t.check(own.fixed[Enums.ResourceType.GLASS] == 1, "Alexandria's board produces glass")
	t.check(own.fixed[Enums.ResourceType.ORE] == 1, "and the Ore Vein produces ore")

	# Alexandria A stage 2 gives its owner a raw material of choice that
	# neighbours may not buy. The two pools must disagree about it.
	seat.build_wonder_stage()
	seat.build_wonder_stage()
	t.check(seat.wonder.built_count == 2, "two stages are up")
	t.check(seat.all_effects().size() > ore.effects.size(),
		"built wonder stages contribute effects too")

	t.check(seat.production_own().choices.size() == 1,
		"the owner may use the stage-2 resource")
	t.check(seat.production_for_sale().choices.is_empty(),
		"neighbours may not buy it")
	t.check(seat.production_for_sale().fixed[Enums.ResourceType.GLASS] == 1,
		"but the board resource is still for sale")

	# Trade rates come from the same combined effect list.
	var trader := _seat(0, "gizah_a")
	var east := _card("age1/east_trading_post")
	if trader != null and east != null:
		trader.build_structure(east)
		t.check(trader.trade_rates().price(Enums.Neighbour.RIGHT,
				Enums.ResourceType.ORE) == 1,
			"a built Trading Post reaches the seat's trade rates")


func _test_shields(t) -> void:
	t.section("seat: shields come from cards AND wonder stages")

	# Rhodes A stage 2 is +2 shields. A seat total that only counted cards
	# would be wrong for exactly this board, and quietly.
	var rhodes := _seat(0, "rhodos_a")
	var stockade := _card("age1/stockade")
	if rhodes == null or stockade == null:
		t.check(false, "Rhodes and the Stockade load")
		return

	t.check(rhodes.shields() == 0, "an empty seat has no shields")
	rhodes.build_structure(stockade)
	t.check(rhodes.shields() == 1, "the Stockade is 1")
	t.check(rhodes.city.card_shields() == 1, "which the city agrees with")

	rhodes.build_wonder_stage()
	t.check(rhodes.shields() == 1, "Rhodes stage 1 grants no shields")
	rhodes.build_wonder_stage()
	t.check(rhodes.shields() == 3, "stage 2 adds 2, making 3")
	t.check(rhodes.city.card_shields() == 1,
		"and the city still only knows about its own card")


func _test_military(t) -> void:
	t.section("seat: conflict tokens")
	var seat := _seat(0, "gizah_a")
	if seat == null:
		return

	t.check(seat.military_score() == 0, "no tokens, no score")
	seat.add_conflict_token(1)
	seat.add_conflict_token(3)
	t.check(seat.military_score() == 4, "victories add up")
	seat.add_conflict_token(-1)
	seat.add_conflict_token(-1)
	t.check(seat.military_score() == 2, "defeats subtract")

	# Totals may be negative, and the tokens are kept individually because
	# the Strategists Guild scores per defeat token rather than on the total.
	var loser := _seat(1, "gizah_a")
	if loser != null:
		for i in range(4):
			loser.add_conflict_token(-1)
		t.check(loser.military_score() == -4, "a military score can be negative")
		t.check(loser.conflict_tokens.size() == 4, "and the tokens stay countable")


func _test_clone(t) -> void:
	t.section("seat: cloning is total")
	var original := _seat(2, "gizah_a")
	var lumber := _card("age1/lumber_yard")
	var stockade := _card("age1/stockade")
	if original == null or lumber == null or stockade == null:
		t.check(false, "clone fixtures load")
		return

	original.build_structure(lumber)
	original.build_wonder_stage()
	original.receive(5)
	original.begin_turn()
	original.hand.append(stockade)
	original.add_conflict_token(3)

	var copy := original.clone()
	t.check(copy.seat == 2, "the seat index carries over")
	t.check(copy.coins == 8 and copy.spendable_coins == 8, "both coin figures do")
	t.check(copy.city.size() == 1, "the city does")
	t.check(copy.wonder.built_count == 1, "the wonder progress does")
	t.check(copy.hand.size() == 1, "the hand does")
	t.check(copy.military_score() == 3, "the war record does")
	t.check(copy.wonder.data == original.wonder.data,
		"and the immutable board is shared, not copied")

	# Every mutable field, one at a time. A single one shared by reference
	# would let an AI simulation rewrite the real game.
	copy.build_structure(stockade)
	t.check(original.city.size() == 1, "building on the clone leaves the city alone")

	copy.build_wonder_stage()
	t.check(original.wonder.built_count == 1, "and the wonder alone")

	copy.pay(8)
	t.check(original.coins == 8, "spending on the clone leaves the coins alone")

	copy.begin_turn()
	t.check(original.spendable_coins == 8, "and the snapshot alone")

	copy.hand.append(lumber)
	t.check(original.hand.size() == 1, "and the hand alone")

	copy.add_conflict_token(-1)
	t.check(original.conflict_tokens.size() == 1, "and the war record alone")
	t.check(original.military_score() == 3, "which still scores the same")

	# And the other direction, because sharing is symmetrical.
	original.build_structure(stockade)
	original.receive(100)
	t.check(copy.city.size() == 2, "the clone is unaffected in return")
	t.check(copy.coins == 0, "in coins too")


# --- helpers ---------------------------------------------------------------

func _seat(index: int, wonder_id: String) -> PlayerState:
	var data: WonderData = load("res://Data/Wonders/%s.tres" % wonder_id)
	if data == null:
		return null
	return PlayerState.new(index, data)


func _card(path: String) -> CardData:
	return load("res://Data/Cards/%s.tres" % path)
