class_name MoveValidatorTest
extends RefCounted

## The integration point: this is where the cost resolver, the city, the
## wonder and the coin-timing rule all have to agree. Costs asserted below
## are the real printed ones — Forum 2 Clay, Walls 3 Stone, Apothecary
## 1 Textile, Giza A stage 1 is 2 Wood — so a data change breaks a test
## rather than passing silently.

const WONDER_IDS := ["gizah_a", "rhodos_a", "alexandria_a", "babylon_a",
	"ephesos_a", "olympia_a", "halikarnassos_a"]

const BUILD := Enums.ActionType.BUILD_STRUCTURE
const WONDER := Enums.ActionType.BUILD_WONDER_STAGE
const DISCARD := Enums.ActionType.DISCARD_FOR_COINS


func run(t) -> void:
	_test_discard(t)
	_test_not_in_hand(t)
	_test_duplicates(t)
	_test_chains(t)
	_test_wonder_stages(t)
	_test_affordability(t)
	_test_coin_timing(t)
	_test_neighbours(t)
	_test_ways_to_pay(t)
	_test_legal_moves(t)


func _test_discard(t) -> void:
	t.section("moves: discarding is always available")
	var state := _state(3)
	var palace := _card("age3/palace")
	if state == null or palace == null:
		t.check(false, "fixtures load")
		return

	# Broke, empty city, and holding the single most expensive card there is.
	state.seat_at(0).coins = 0
	state.seat_at(0).begin_turn()
	state.seat_at(0).hand = [palace] as Array[CardData]

	var validator := MoveValidator.new(state, 0)
	var discard := validator.check(palace, DISCARD)
	t.check(discard.is_legal(), "a discard is legal with nothing at all")
	t.check(discard.is_free(), "and costs nothing to make")
	t.check(not validator.check(palace, BUILD).is_legal(), "while the build is not")
	t.check(validator.must_discard(), "so the player is forced to discard")


func _test_not_in_hand(t) -> void:
	t.section("moves: only cards in hand")
	var state := _state(3)
	var altar := _card("age1/altar")
	var stockade := _card("age1/stockade")
	if state == null or altar == null or stockade == null:
		return
	state.seat_at(0).hand = [altar] as Array[CardData]
	var validator := MoveValidator.new(state, 0)

	t.check(validator.check(altar, BUILD).is_legal(), "a held card can be played")
	t.check(validator.check(stockade, BUILD).status == Move.Status.NOT_IN_HAND,
		"a card the seat does not hold cannot")
	t.check(validator.check(null, DISCARD).status == Move.Status.NOT_IN_HAND,
		"and neither can nothing")


func _test_duplicates(t) -> void:
	t.section("moves: never two structures with the same name")
	var state := _state(3)
	var altar := _card("age1/altar")
	if state == null or altar == null:
		return

	state.seat_at(0).hand = [altar] as Array[CardData]
	t.check(MoveValidator.new(state, 0).check(altar, BUILD).is_legal(),
		"the Altar is free and buildable")

	state.seat_at(0).build_structure(altar)
	var after := MoveValidator.new(state, 0)
	t.check(after.check(altar, BUILD).status == Move.Status.DUPLICATE_STRUCTURE,
		"but not a second time")
	t.check(after.check(altar, DISCARD).is_legal(),
		"though it can still be discarded")

	# The duplicate rule is about structures, and a wonder marker is not a
	# structure — the card goes face down under the board and does nothing.
	# So a card already in the city is still a perfectly good marker.
	t.check(after.check(altar, WONDER).status != Move.Status.DUPLICATE_STRUCTURE,
		"and is never refused as a duplicate when used as a wonder marker")
	var sawmill := _card("age2/sawmill")
	if sawmill != null:
		state.seat_at(0).build_structure(sawmill)  # Giza stage 1 wants 2 Wood
		t.check(MoveValidator.new(state, 0).check(altar, WONDER).is_legal(),
			"and is accepted as one once the stage is affordable")


func _test_chains(t) -> void:
	t.section("moves: chains waive the cost, not the legality")
	var state := _state(3)
	var forum := _card("age2/forum")
	var east := _card("age1/east_trading_post")
	if state == null or forum == null or east == null:
		t.check(false, "chain fixtures load")
		return

	# The Forum costs 2 Clay. A seat with no clay, no coins and no producing
	# neighbours cannot build it...
	var seat := state.seat_at(0)
	seat.coins = 0
	seat.begin_turn()
	seat.hand = [forum] as Array[CardData]
	t.check(MoveValidator.new(state, 0).check(forum, BUILD).status
			== Move.Status.RESOURCES_SHORT,
		"the Forum is out of reach without clay")

	# ...but owning either Trading Post makes it free outright.
	seat.build_structure(east)
	var chained := MoveValidator.new(state, 0).check(forum, BUILD)
	t.check(chained.is_legal(), "the East Trading Post unlocks it")
	t.check(chained.is_free(), "for nothing, whatever the printed cost")
	t.check(chained.plan.total_coins() == 0, "no coins move at all")

	# A chain does not override the duplicate rule.
	seat.build_structure(forum)
	t.check(MoveValidator.new(state, 0).check(forum, BUILD).status
			== Move.Status.DUPLICATE_STRUCTURE,
		"a chained card already built is still a duplicate")


func _test_wonder_stages(t) -> void:
	t.section("moves: a wonder stage costs what the BOARD says")
	var state := _state(3)
	var palace := _card("age3/palace")
	var altar := _card("age1/altar")
	var clay_pool := _card("age1/clay_pool")
	if state == null or palace == null or altar == null or clay_pool == null:
		t.check(false, "wonder fixtures load")
		return

	# Giza A stage 1 is 2 Wood. Giza's board produces Stone, and neither
	# neighbour here makes Wood, so the Wood has to come from the seat's own
	# city; give it a producer of two.
	var seat := state.seat_at(0)
	seat.hand = [palace] as Array[CardData]
	t.check(seat.wonder.data.id == &"gizah_a", "seat 0 is on Giza A")
	t.check(MoveValidator.new(state, 0).check(palace, WONDER).status
			== Move.Status.RESOURCES_SHORT,
		"the board's Stone is no Wood")

	var sawmill := _card("age2/sawmill")
	if sawmill != null:
		seat.build_structure(sawmill)
		var move := MoveValidator.new(state, 0).check(palace, WONDER)
		t.check(move.is_legal(),
			"with a Sawmill the stage is affordable, whatever card is spent")
		t.check(move.is_free(), "and produced entirely from home")

		# Any card in hand works as the marker; it is only slid under the
		# board and has no further effect.
		seat.hand = [palace, altar] as Array[CardData]
		t.check(MoveValidator.new(state, 0).check(altar, WONDER).is_legal(),
			"a cheap card is as good a marker as an expensive one")

		# Build all three stages, then the option disappears.
		seat.build_wonder_stage()
		seat.build_wonder_stage()
		seat.build_wonder_stage()
		t.check(seat.wonder.is_complete(), "Giza A is finished after 3 stages")
		t.check(MoveValidator.new(state, 0).check(altar, WONDER).status
				== Move.Status.WONDER_COMPLETE,
			"and offers nothing more")


func _test_affordability(t) -> void:
	t.section("moves: short of resources versus short of coins")
	var state := _state(3)
	var apothecary := _card("age1/apothecary")
	var timber := _card("age1/timber_yard")
	if state == null or apothecary == null or timber == null:
		t.check(false, "affordability fixtures load")
		return

	# The Apothecary costs 1 Textile. Nobody at this table produces textile.
	var seat := state.seat_at(0)
	seat.coins = 99
	seat.begin_turn()
	seat.hand = [apothecary, timber] as Array[CardData]
	var rich := MoveValidator.new(state, 0)
	t.check(rich.check(apothecary, BUILD).status == Move.Status.RESOURCES_SHORT,
		"all the money in the world will not buy a resource nobody makes")

	# The Timber Yard costs 1 coin to the bank.
	t.check(rich.check(timber, BUILD).is_legal(), "1 coin is affordable with 99")
	t.check(rich.check(timber, BUILD).plan.coins_to_bank == 1,
		"and the coin goes to the bank")

	seat.coins = 0
	seat.begin_turn()
	var broke := MoveValidator.new(state, 0)
	var move := broke.check(timber, BUILD)
	t.check(move.status == Move.Status.COINS_SHORT, "with nothing, it is not")
	t.check(move.plan != null and move.plan.total_coins() == 1,
		"and the refused move still reports the price, so the UI can explain it")


func _test_coin_timing(t) -> void:
	t.section("moves: affordability uses the START of turn treasury")
	var state := _state(3)
	var timber := _card("age1/timber_yard")
	if state == null or timber == null:
		return

	var seat := state.seat_at(0)
	seat.coins = 0
	seat.begin_turn()
	seat.hand = [timber] as Array[CardData]

	# Income arriving during the turn -- a neighbour buying a resource --
	# must not fund a build in the same turn. The rulebook is explicit.
	seat.receive(50)
	t.check(seat.coins == 50, "the coins really are in the treasury")
	t.check(MoveValidator.new(state, 0).check(timber, BUILD).status
			== Move.Status.COINS_SHORT,
		"but they cannot be spent until the next turn begins")

	seat.begin_turn()
	t.check(MoveValidator.new(state, 0).check(timber, BUILD).is_legal(),
		"once it does, they can")


func _test_ways_to_pay(t) -> void:
	t.section("moves: whom to buy from (PL2b)")
	var state := _state(3)
	var stockade := _card("age1/stockade")
	var lumber := _card("age1/lumber_yard")
	var altar := _card("age1/altar")
	if state == null or stockade == null or lumber == null or altar == null:
		t.check(false, "ways-to-pay fixtures load")
		return

	# The Stockade costs 1 Wood, and both neighbours have a Lumber Yard.
	var seat := state.seat_at(0)
	seat.coins = 10
	seat.begin_turn()
	seat.hand = [stockade, altar] as Array[CardData]
	state.seat_at(state.left_of(0)).build_structure(lumber)
	state.seat_at(state.right_of(0)).build_structure(lumber)
	var validator := MoveValidator.new(state, 0)
	var ways := validator.ways_to_pay(stockade, BUILD)
	t.check(ways.size() == 2 and ways[0].plan.coins_to(Enums.Neighbour.LEFT) == 2
		and ways[1].plan.coins_to(Enums.Neighbour.RIGHT) == 2,
		"two sellers: two ways, the left first")
	t.check(ways[0].is_legal() and ways[1].is_legal() and ways[1].card == stockade
		and ways[1].action == BUILD, "each a legal move of the same card and action")

	var right := validator.check(stockade, BUILD, ways[1].plan)
	t.check(right.is_legal() and right.plan.coins_to(Enums.Neighbour.RIGHT) == 2
		and right.plan.coins_to(Enums.Neighbour.LEFT) == 0, "a way on offer is honoured")
	t.check(right.plan != ways[1].plan, "with a plan of the validator's own, not the one handed in")
	t.check(validator.check(stockade, BUILD).plan.coins_to(Enums.Neighbour.LEFT) == 2,
		"none named: the cheapest, the left on a tie, as the AI plays it")
	var greedy := CostPlan.new()
	var both: Array[ResourcePurchase] = [ResourcePurchase.new(Enums.Neighbour.LEFT, Enums.ResourceType.WOOD, 1, 2),
		ResourcePurchase.new(Enums.Neighbour.RIGHT, Enums.ResourceType.WOOD, 1, 2)]
	greedy.purchases = both
	t.check(validator.check(stockade, BUILD, greedy).status == Move.Status.PAYMENT_NOT_OFFERED,
		"a way not on offer is refused")

	var altar_ways := validator.ways_to_pay(altar, BUILD)
	t.check(altar_ways.size() == 1 and altar_ways[0].plan.is_trade_free(),
		"a card that buys nothing: one way")
	t.check(validator.check(altar, BUILD, greedy).is_legal(),
		"and a plan handed in for it is ignored, since nothing is bought")
	t.check(validator.ways_to_pay(altar, DISCARD).size() == 1, "a sale: one way")
	seat.build_structure(stockade)
	t.check(validator.ways_to_pay(stockade, BUILD).is_empty(), "a refused move: none")


func _test_neighbours(t) -> void:
	t.section("moves: buying from the neighbours")
	var state := _state(3)
	var stockade := _card("age1/stockade")
	var lumber := _card("age1/lumber_yard")
	var caravansary := _card("age2/caravansary")
	if state == null or stockade == null or lumber == null:
		t.check(false, "neighbour fixtures load")
		return

	# The Stockade costs 1 Wood. Seat 0 is on Giza (Stone) and produces none.
	var seat := state.seat_at(0)
	seat.coins = 10
	seat.begin_turn()
	seat.hand = [stockade] as Array[CardData]
	t.check(MoveValidator.new(state, 0).check(stockade, BUILD).status
			== Move.Status.RESOURCES_SHORT,
		"no wood anywhere at the table")

	# Give the left neighbour a Lumber Yard and it becomes a purchase.
	state.seat_at(state.left_of(0)).build_structure(lumber)
	var move := MoveValidator.new(state, 0).check(stockade, BUILD)
	t.check(move.is_legal(), "the neighbour's wood is buyable")
	t.check(move.plan.coins_to(Enums.Neighbour.LEFT) == 2,
		"at 2 coins, paid to that neighbour rather than the bank")
	t.check(move.plan.coins_to_bank == 0, "the bank gets nothing")

	# Yellow commercial production is reserved to its owner. The Caravansary
	# gives its owner a raw material of choice that neighbours may not buy.
	if caravansary != null:
		var other := _state(3)
		other.seat_at(0).coins = 10
		other.seat_at(0).begin_turn()
		other.seat_at(0).hand = [stockade] as Array[CardData]
		other.seat_at(other.left_of(0)).build_structure(caravansary)
		t.check(MoveValidator.new(other, 0).check(stockade, BUILD).status
				== Move.Status.RESOURCES_SHORT,
			"but a neighbour's Caravansary is not for sale")


func _test_legal_moves(t) -> void:
	t.section("moves: the list handed to the AI")
	var state := _state(3)
	var altar := _card("age1/altar")
	var palace := _card("age3/palace")
	if state == null or altar == null or palace == null:
		return

	var seat := state.seat_at(0)
	seat.coins = 0
	seat.begin_turn()
	seat.hand = [altar, palace] as Array[CardData]

	var moves := MoveValidator.new(state, 0).legal_moves()
	# Altar: build (free), wonder (Giza needs 2 Stone, has 1 -- no), discard.
	# Palace: build (no), wonder (no), discard.
	t.check(moves.size() == 3, "three legal options, got %d" % moves.size())
	t.check(_has(moves, altar, BUILD), "the free Altar can be built")
	t.check(_has(moves, altar, DISCARD), "and discarded")
	t.check(_has(moves, palace, DISCARD), "the Palace can only be discarded")
	t.check(not _has(moves, palace, BUILD), "certainly not built")
	t.check(not _has(moves, altar, WONDER), "and the wonder stage is unaffordable")
	t.check(not MoveValidator.new(state, 0).must_discard(),
		"so a discard is available but not forced")

	# Stable order: hand order, then action order. The AI and the replay log
	# both depend on this not shifting between runs.
	var first := _signature(MoveValidator.new(state, 0).legal_moves())
	var second := _signature(MoveValidator.new(state, 0).legal_moves())
	t.check(first == second, "the list comes back in the same order every time")
	t.check(first[0].begins_with("altar"), "hand order is preserved")

	# Every legal move must really be legal when rechecked.
	var rechecked := true
	var validator := MoveValidator.new(state, 0)
	for move in validator.legal_moves():
		if not validator.check(move.card, move.action).is_legal():
			rechecked = false
	t.check(rechecked, "every listed move survives being checked again")


# --- helpers ---------------------------------------------------------------

func _state(count: int) -> GameState:
	var wonders: Array[WonderData] = []
	for index in range(count):
		var data: WonderData = load("res://Data/Wonders/%s.tres" % WONDER_IDS[index])
		if data == null:
			return null
		wonders.append(data)
	return GameState.create(wonders, SeededRng.new(99))


func _card(path: String) -> CardData:
	return load("res://Data/Cards/%s.tres" % path)


func _has(moves: Array[Move], card: CardData, action: Enums.ActionType) -> bool:
	for move in moves:
		if move.card == card and move.action == action:
			return true
	return false


func _signature(moves: Array[Move]) -> Array[String]:
	var parts: Array[String] = []
	for move in moves:
		parts.append("%s:%d" % [move.card.id, move.action])
	return parts
