class_name TurnResolverTest
extends RefCounted

## The turn loop, where the coin-timing rule finally has teeth.
##
## Table used throughout: seat 0 Giza A (Stone), seat 1 Rhodes A (Ore),
## seat 2 Alexandria A (Glass). Seat 1 is seat 0's LEFT neighbour, because
## seats run clockwise and the rulebook makes clockwise mean left.

const WONDER_IDS := ["gizah_a", "rhodos_a", "alexandria_a", "babylon_b",
	"ephesos_a", "olympia_a", "halikarnassos_a"]

const BUILD := Enums.ActionType.BUILD_STRUCTURE
const WONDER := Enums.ActionType.BUILD_WONDER_STAGE
const DISCARD := Enums.ActionType.DISCARD_FOR_COINS


func run(t) -> void:
	_test_rejection_is_total(t)
	_test_builds(t)
	_test_discarding(t)
	_test_commerce(t)
	_test_coin_timing(t)
	_test_immediate_coins(t)
	_test_conditional_coins(t)
	_test_same_turn_builds_are_counted(t)
	_test_passing(t)
	_test_sixth_turn(t)
	_test_seventh_card(t)


func _test_rejection_is_total(t) -> void:
	t.section("turn: a rejected turn changes nothing")
	var state := _table()
	var altar := _card("age1/altar")
	var palace := _card("age3/palace")
	if state == null or altar == null or palace == null:
		t.check(false, "fixtures load")
		return
	for seat in range(3):
		_give(state, seat, [altar])
	state.begin_turn()

	# A seat left out entirely.
	var partial := {0: _move(state, 0, altar, BUILD), 1: _move(state, 1, altar, BUILD)}
	var missing := TurnResolver.resolve(state, partial)
	t.check(not missing.ok, "a turn with a seat missing is rejected")
	t.check(missing.errors.size() == 1 and missing.errors[0].find("seat 2") >= 0,
		"and says which seat")
	t.check(missing.events.is_empty(), "with no events")
	t.check(state.seat_at(0).city.size() == 0,
		"and — the point — seat 0 did not build either")
	t.check(state.seat_at(0).hand.size() == 1, "nobody's hand was touched")

	# One illegal choice poisons the whole turn rather than being dropped.
	_give(state, 0, [palace])
	state.begin_turn()
	var bad := {0: _raw(palace, BUILD), 1: _move(state, 1, altar, BUILD),
		2: _move(state, 2, altar, BUILD)}
	var refused := TurnResolver.resolve(state, bad)
	t.check(not refused.ok, "an unaffordable choice is rejected")
	t.check(state.seat_at(1).city.size() == 0,
		"and the legal choices beside it are not applied")

	var nonsense := {0: _move(state, 0, palace, DISCARD), 1: _move(state, 1, altar, BUILD),
		2: _move(state, 2, altar, BUILD), 9: _move(state, 1, altar, BUILD)}
	t.check(not TurnResolver.resolve(state, nonsense).ok, "a seat that does not exist is rejected")


func _test_builds(t) -> void:
	t.section("turn: applying the three actions")
	var state := _table()
	var altar := _card("age1/altar")
	var sawmill := _card("age2/sawmill")
	if state == null or altar == null or sawmill == null:
		return
	# Giza A stage 1 wants 2 Wood; the board makes Stone, so the Sawmill pays.
	state.seat_at(0).build_structure(sawmill)
	for seat in range(3):
		_give(state, seat, [altar])
	state.begin_turn()

	var result := TurnResolver.resolve(state, {
		0: _move(state, 0, altar, WONDER),
		1: _move(state, 1, altar, BUILD),
		2: _move(state, 2, altar, DISCARD),
	})
	t.check(result.ok, "the turn resolves")

	t.check(state.seat_at(0).wonder.built_count == 1, "seat 0 raised a wonder stage")
	t.check(not state.seat_at(0).city.has_structure(&"altar"),
		"and the marker card is NOT a structure")
	t.check(state.seat_at(0).hand.is_empty(), "though it did leave the hand")

	t.check(state.seat_at(1).city.has_structure(&"altar"), "seat 1 built the Altar")
	t.check(state.seat_at(1).hand.is_empty(), "and played it out of hand")

	t.check(state.discard_pile.size() == 1, "seat 2's card reached the discard pile")
	t.check(state.seat_at(2).coins == 6, "and earned 3 coins, making 6")


func _test_discarding(t) -> void:
	t.section("turn: a chosen discard is worth 3 coins")
	var state := _table()
	var palace := _card("age3/palace")
	if state == null or palace == null:
		return
	for seat in range(3):
		_give(state, seat, [palace])
	state.begin_turn()

	var result := TurnResolver.resolve(state, {
		0: _move(state, 0, palace, DISCARD),
		1: _move(state, 1, palace, DISCARD),
		2: _move(state, 2, palace, DISCARD),
	})
	t.check(result.ok, "everyone may discard")
	for seat in range(3):
		t.check(state.seat_at(seat).coins == 6, "seat %d went 3 to 6 coins" % seat)
	t.check(state.discard_pile.size() == 3, "all three cards are in the pile")


func _test_commerce(t) -> void:
	t.section("turn: money moves to the neighbour, not the bank")
	var state := _table()
	var lumber := _card("age1/lumber_yard")
	var stockade := _card("age1/stockade")
	var altar := _card("age1/altar")
	if state == null or lumber == null or stockade == null or altar == null:
		t.check(false, "commerce fixtures load")
		return

	# Seat 1 is seat 0's left neighbour and the only source of wood.
	state.seat_at(1).build_structure(lumber)
	_give(state, 0, [stockade])
	_give(state, 1, [altar])
	_give(state, 2, [altar])
	state.begin_turn()

	var result := TurnResolver.resolve(state, {
		0: _move(state, 0, stockade, BUILD),
		1: _move(state, 1, altar, BUILD),
		2: _move(state, 2, altar, BUILD),
	})
	t.check(result.ok, "the turn resolves")
	t.check(state.seat_at(0).coins == 1, "seat 0 paid 2 of its 3 coins")
	t.check(state.seat_at(1).coins == 5, "seat 1 received them, going 3 to 5")
	t.check(state.seat_at(2).coins == 3, "the far seat is untouched")

	var paid := _events_of(result, GameEvent.Kind.COINS_PAID)
	t.check(paid.size() == 1, "one commerce event")
	t.check(paid[0].seat == 0 and paid[0].other_seat == 1 and paid[0].amount == 2,
		"naming payer, payee and amount")
	t.check(_events_of(result, GameEvent.Kind.COINS_TO_BANK).is_empty(),
		"and nothing went to the bank")


func _test_coin_timing(t) -> void:
	t.section("turn: income this turn cannot pay for this turn")
	var state := _table()
	var lumber := _card("age1/lumber_yard")
	var stockade := _card("age1/stockade")
	var timber := _card("age1/timber_yard")
	var altar := _card("age1/altar")
	if state == null or lumber == null or stockade == null or timber == null:
		t.check(false, "coin-timing fixtures load")
		return

	# Seat 1 produces the only wood, so seat 0 will pay it 2 coins this turn.
	# Seat 1 wants the Timber Yard, which costs 1 coin to the bank — and has
	# nothing to pay it with until that 2 arrives. This is the rulebook's own
	# worked example, and the answer is that it cannot be done this turn.
	state.seat_at(1).build_structure(lumber)
	state.seat_at(1).coins = 0
	_give(state, 0, [stockade])
	_give(state, 1, [timber])
	_give(state, 2, [altar])
	state.begin_turn()

	var refused := TurnResolver.resolve(state, {
		0: _move(state, 0, stockade, BUILD),
		1: _raw(timber, BUILD),
		2: _move(state, 2, altar, BUILD),
	})
	t.check(not refused.ok,
		"a seat cannot spend the coins a neighbour is about to hand it")
	t.check(refused.errors.size() == 1 and refused.errors[0].find("seat 1") >= 0,
		"and it is seat 1 that is named")

	# With one coin of its own it works, and the balances show the rule:
	# seat 1 ends on 2 — it spent its 1, then received 2.
	state.seat_at(1).coins = 1
	state.begin_turn()
	var result := TurnResolver.resolve(state, {
		0: _move(state, 0, stockade, BUILD),
		1: _move(state, 1, timber, BUILD),
		2: _move(state, 2, altar, BUILD),
	})
	t.check(result.ok, "with a coin of its own, the same turn resolves")
	t.check(state.seat_at(0).coins == 1, "seat 0 paid 2 of 3")
	t.check(state.seat_at(1).coins == 2, "seat 1 spent 1 and received 2")
	t.check(state.seat_at(1).spendable_coins == 0,
		"and its budget for this turn is spent, whatever arrived")


func _test_immediate_coins(t) -> void:
	t.section("turn: coins printed on what was built")
	var state := _table()
	var tavern := _card("age1/tavern")
	var altar := _card("age1/altar")
	if state == null or tavern == null or altar == null:
		t.check(false, "the Tavern loads")
		return
	_give(state, 0, [tavern])
	_give(state, 1, [altar])
	_give(state, 2, [altar])
	state.begin_turn()

	var result := TurnResolver.resolve(state, {
		0: _move(state, 0, tavern, BUILD),
		1: _move(state, 1, altar, BUILD),
		2: _move(state, 2, altar, BUILD),
	})
	t.check(result.ok, "the turn resolves")
	t.check(state.seat_at(0).coins == 8, "the Tavern pays its owner 5, making 8")
	t.check(state.seat_at(0).spendable_coins == 3,
		"but not until next turn — the budget is untouched")
	var from_bank := _events_of(result, GameEvent.Kind.COINS_FROM_BANK)
	t.check(from_bank.size() == 1 and from_bank[0].amount == 5,
		"and the bank income is logged")


## The Age III commercial cards, which pay on the turn they are played against
## the city as it stands at that moment. Backlog O10 — the turn loop used to
## ignore all of them.
##
## Each case is chosen so that a plausible wrong implementation gives a
## different number, not merely a differently-justified right one.
func _test_conditional_coins(t) -> void:
	t.section("turn: the Lighthouse counts itself")
	var state := _table()
	var lighthouse := _card("age3/lighthouse")
	if state == null or lighthouse == null:
		t.check(false, "the Lighthouse loads")
		return
	# Giza's board supplies the Stone, the Glassworks the Glass, so nothing is
	# spent and the whole change in the treasury is the card's own income.
	_stock(state, 0, ["age1/glassworks_1", "age1/tavern", "age1/marketplace"])
	var result := _turn_where(state, 0, lighthouse, BUILD)
	t.check(result.ok, "the Lighthouse is built")
	t.check(state.seat_at(0).coins == 6,
		"3 coins — Tavern, Marketplace and ITSELF — not 2 (got %d)"
			% state.seat_at(0).coins)
	t.check(state.seat_at(0).spendable_coins == 3,
		"and the budget is untouched until next turn")

	t.section("turn: the Chamber of Commerce pays 2 a grey card")
	state = _table()
	var chamber := _card("age3/chamber_of_commerce")
	if state == null or chamber == null:
		t.check(false, "the Chamber of Commerce loads")
		return
	# The Brickyard covers the 2 Clay and the Press the Papyrus. It is brown,
	# so it does not disturb the grey count the card is about.
	_stock(state, 0, ["age2/brickyard", "age1/press_1", "age1/loom_1",
		"age1/glassworks_1"])
	result = _turn_where(state, 0, chamber, BUILD)
	t.check(result.ok, "the Chamber of Commerce is built")
	# 3 grey at 2 coins each. A rate of 1 would give 3, and counting the
	# Chamber itself would not change anything — it is yellow.
	t.check(state.seat_at(0).coins == 9,
		"6 coins for three grey cards (got %d)" % state.seat_at(0).coins)

	t.section("turn: the Arena pays 3 a wonder stage")
	state = _table()
	var arena := _card("age3/arena")
	if state == null or arena == null:
		t.check(false, "the Arena loads")
		return
	_stock(state, 0, ["age2/quarry", "age1/ore_vein"])
	state.seat_at(0).wonder.build_next()
	state.seat_at(0).wonder.build_next()
	result = _turn_where(state, 0, arena, BUILD)
	t.check(result.ok, "the Arena is built")
	# The Arena is the one card whose coin rate (3) and point rate (1) differ,
	# so this is what catches a scorer reading the wrong field: 2 stages pay
	# 6 coins, and reading points_per_stage would pay 2.
	t.check(state.seat_at(0).coins == 9,
		"two stages pay 6 coins, not 2 (got %d)" % state.seat_at(0).coins)

	t.section("turn: a guild pays no coins at all")
	state = _table()
	var craftsmens := _card("age3/craftsmens_guild")
	if state == null or craftsmens == null:
		t.check(false, "the Craftsmens Guild loads")
		return
	_stock(state, 0, ["age2/foundry", "age2/quarry"])
	_stock(state, 1, ["age1/loom_1", "age1/press_1"])
	_stock(state, 2, ["age1/glassworks_1"])
	result = _turn_where(state, 0, craftsmens, BUILD)
	t.check(result.ok, "the Craftsmens Guild is built")
	# Three grey cards next door, and the guild scores 2 victory points for
	# each of them at the end of the game. None of that is money. If points
	# leaked into the coin column this would read 9.
	t.check(state.seat_at(0).coins == 3,
		"victory points are not coins (got %d)" % state.seat_at(0).coins)
	var paid_to_builder := 0
	for event in _events_of(result, GameEvent.Kind.COINS_FROM_BANK):
		if event.seat == 0:
			paid_to_builder += 1
	t.check(paid_to_builder == 0, "and no income is logged for it")


## The rulebook's clarification, which decides the order of operations inside
## a turn: "The brown cards built in the neighboring cities on the same turn
## as the Vineyard are counted."
##
## Since all seats build simultaneously, no seat may be paid until every seat
## has built. Paying inside the build loop instead would make the Vineyard
## worth less to seat 0 than to seat 2 in the same position.
func _test_same_turn_builds_are_counted(t) -> void:
	t.section("turn: the Vineyard counts cards played this very turn")
	var state := _table()
	var vineyard := _card("age2/vineyard")
	var lumber := _card("age1/lumber_yard")
	var ore := _card("age1/ore_vein")
	if state == null or vineyard == null or lumber == null or ore == null:
		t.check(false, "fixtures load")
		return

	_stock(state, 0, ["age1/stone_pit"])
	_give(state, 0, [vineyard])
	_give(state, 1, [lumber])
	_give(state, 2, [ore])
	state.begin_turn()
	t.check(state.seat_at(1).city.count_of_color(Enums.CardColor.BROWN) == 0,
		"neither neighbour holds a brown card when the turn begins")

	var result := TurnResolver.resolve(state, {
		0: _move(state, 0, vineyard, BUILD),
		1: _move(state, 1, lumber, BUILD),
		2: _move(state, 2, ore, BUILD),
	})
	t.check(result.ok, "the turn resolves")
	# One brown of its own plus one in each neighbouring city, all three of
	# which are only there because of this turn. Counting the board state as
	# it was would pay 1.
	t.check(state.seat_at(0).coins == 6,
		"the Vineyard pays 3, counting both neighbours' new cards (got %d)"
			% state.seat_at(0).coins)

	t.section("turn: and pays the same wherever you sit")
	state = _table()
	if state == null:
		t.check(false, "the table loads")
		return
	_give(state, 0, [vineyard])
	_give(state, 1, [lumber])
	_give(state, 2, [vineyard])
	state.begin_turn()
	result = TurnResolver.resolve(state, {
		0: _move(state, 0, vineyard, BUILD),
		1: _move(state, 1, lumber, BUILD),
		2: _move(state, 2, vineyard, BUILD),
	})
	t.check(result.ok, "the turn resolves")
	# Seat 1's single brown card is a neighbour of both Vineyards, so both
	# must pay exactly 1. Settling seat by seat would pay the earlier seat
	# nothing and the later seat 1 — the asymmetry this ordering exists to
	# prevent.
	t.check(state.seat_at(0).coins == 4 and state.seat_at(2).coins == 4,
		"both Vineyards pay 1 (got %d and %d)"
			% [state.seat_at(0).coins, state.seat_at(2).coins])


func _test_passing(t) -> void:
	t.section("turn: hands travel I left, II right")
	var state := _table()
	var altar := _card("age1/altar")
	var stockade := _card("age1/stockade")
	var palace := _card("age3/palace")
	if state == null or altar == null or stockade == null or palace == null:
		return

	var apothecary := _card("age1/apothecary")
	var tavern := _card("age1/tavern")
	var timber := _card("age1/timber_yard")
	var walls := _card("age2/walls")
	if apothecary == null or tavern == null or timber == null or walls == null:
		t.check(false, "passing fixtures load")
		return

	# Every seat holds two spares that nobody else holds, so a hand can be
	# identified by what is in it after it has moved.
	_give(state, 0, [altar, palace, apothecary])
	_give(state, 1, [altar, walls, stockade])
	_give(state, 2, [altar, tavern, timber])
	state.age = 1
	state.begin_turn()

	var first := TurnResolver.resolve(state, {
		0: _move(state, 0, altar, DISCARD),
		1: _move(state, 1, altar, DISCARD),
		2: _move(state, 2, altar, DISCARD),
	})
	t.check(first.ok, "the Age I turn resolves")
	t.check(state.seat_at(1).hand.size() == 2, "every hand still holds its spares")
	t.check(state.seat_at(1).hand[0] == palace,
		"and seat 0's hand went LEFT, to seat 1")
	t.check(state.seat_at(0).hand[0] == tavern, "seat 2's went left to seat 0")

	# Age II reverses it. Two cards still in hand, so the direction is
	# actually observable — with one card each it would not be.
	state.age = 2
	state.turn = 2
	state.begin_turn()
	var second := TurnResolver.resolve(state, {
		0: _move(state, 0, tavern, DISCARD),
		1: _move(state, 1, palace, DISCARD),
		2: _move(state, 2, walls, DISCARD),
	})
	t.check(second.ok, "the Age II turn resolves")
	t.check(state.seat_at(0).hand.size() == 1, "one spare each is left")
	t.check(state.seat_at(0).hand[0] == apothecary,
		"and seat 1's hand went RIGHT, to seat 0")
	t.check(state.seat_at(2).hand[0] == timber, "seat 0's went right to seat 2")
	t.check(state.seat_at(1).hand[0] == stockade, "seat 2's went right to seat 1")


func _test_sixth_turn(t) -> void:
	t.section("turn: the sixth turn's leftover earns nothing")
	var state := _table()
	var altar := _card("age1/altar")
	var palace := _card("age3/palace")
	if state == null or altar == null or palace == null:
		return

	state.turn = Enums.TURNS_PER_AGE
	for seat in range(3):
		_give(state, seat, [altar, palace])
	state.begin_turn()

	var before := state.seat_at(0).coins
	var result := TurnResolver.resolve(state, {
		0: _move(state, 0, altar, BUILD),
		1: _move(state, 1, altar, BUILD),
		2: _move(state, 2, altar, BUILD),
	})
	t.check(result.ok, "the sixth turn resolves")
	t.check(state.seat_at(0).coins == before,
		"the leftover card earns its owner nothing at all")
	t.check(state.seat_at(0).hand.is_empty(), "hands end the age empty")
	t.check(state.discard_pile.size() == 3, "all three leftovers are discarded")

	var zero_discards := 0
	for event in _events_of(result, GameEvent.Kind.CARD_DISCARDED):
		if event.amount == 0:
			zero_discards += 1
	t.check(zero_discards == 3, "logged as discards worth nothing, not as 3-coin ones")


func _test_seventh_card(t) -> void:
	t.section("turn: Babylon Night keeps its sixth-turn leftover")
	var altar := _card("age1/altar")
	var guard := _card("age1/guard_tower")
	var clay_pool := _card("age1/clay_pool")
	var four := _table(4)
	if four == null or altar == null or guard == null or clay_pool == null:
		t.check(false, "seventh-card fixtures load")
		return

	# Seat 3 is on Babylon Night. Its left neighbour is seat 0 (Giza, Stone),
	# its right seat 2 (Alexandria, Glass): nobody makes Clay yet.
	var babylon := four.seat_at(3)
	t.check(babylon.wonder.data.id == &"babylon_b", "seat 3 is on Babylon Night")
	t.check(not TurnResolver.can_play_seventh_card(babylon),
		"which grants nothing until stage 1 is up")
	babylon.build_wonder_stage()
	t.check(TurnResolver.can_play_seventh_card(babylon),
		"stage 1 is what allows the seventh card")

	# The sixth turn. Babylon starts it broke and sells its card for 3; seat 0
	# builds a Clay Pool.
	four.turn = Enums.TURNS_PER_AGE
	for seat in range(4):
		_give(four, seat, [altar, guard])
	_give(four, 0, [clay_pool, guard])
	babylon.coins = 0
	four.begin_turn()
	var result := TurnResolver.resolve(four, {
		0: _move(four, 0, clay_pool, BUILD),
		1: _move(four, 1, altar, BUILD),
		2: _move(four, 2, altar, BUILD),
		3: _move(four, 3, altar, DISCARD),
	})
	t.check(result.ok, "the sixth turn resolves")
	t.check(babylon.hand.size() == 1 and babylon.hand[0] == guard,
		"Babylon keeps its other card for a turn of its own")
	t.check(four.seat_at(0).hand.is_empty() and four.seat_at(1).hand.is_empty(),
		"while everyone else's leftover is gone")
	# Three Guard Towers were left over, one each by seats 0 to 2; the fourth
	# is in Babylon's hand.
	t.check(four.discard_pile.count(guard) == 3,
		"and Babylon's is not in the pile any dig this turn looks through")
	t.check(TurnResolver.seventh_card_seat(four) == 3, "the holder is seat 3")

	# Played with the sixth turn's budget, it would be refused: no coin was
	# held at the start of that turn.
	var stale := four.clone()
	t.check(not TurnResolver.resolve_seventh(stale, 3,
			_move(stale, 3, stale.seat_at(3).hand[0], BUILD)).ok,
		"without a turn of its own, the sixth turn's income cannot pay for it")

	t.section("turn: the seventh card is a new turn")
	# A new turn: the 3 coins earned on the sixth are spendable, and the Clay
	# Pool built next door on the sixth is for sale.
	four.begin_turn()
	var tower := _move(four, 3, guard, BUILD)
	t.check(tower.is_legal() and tower.plan.coins_to(Enums.Neighbour.LEFT) == 2,
		"the Guard Tower buys seat 0's new Clay for 2")
	var extra := TurnResolver.resolve_seventh(four, 3, tower)
	t.check(extra.ok, "the extra turn resolves")
	t.check(babylon.city.has_structure(&"guard_tower"), "the seventh card is built")
	t.check(babylon.hand.is_empty(), "leaving nothing over")
	t.check(babylon.coins == 1 and four.seat_at(0).coins == 5,
		"and the 2 coins went next door (Babylon %d, seat 0 %d)"
			% [babylon.coins, four.seat_at(0).coins])
	t.check(TurnResolver.seventh_card_seat(four) == TurnResolver.NO_SEAT,
		"after which nobody holds a card")

	t.section("turn: the seventh card may be sold, or left")
	var selling := _babylon_holding(altar)
	if selling != null:
		var coins := selling.seat_at(3).coins
		selling.begin_turn()
		var sold := TurnResolver.resolve_seventh(selling, 3,
			_move(selling, 3, altar, DISCARD))
		t.check(sold.ok and selling.seat_at(3).coins == coins + Enums.DISCARD_COIN_REWARD,
			"sold, it pays 3 like any sale")
	var leaving := _babylon_holding(altar)
	if leaving != null:
		var pile := leaving.discard_pile.size()
		leaving.begin_turn()
		var left := TurnResolver.resolve_seventh(leaving, 3, null)
		t.check(left.ok and leaving.discard_pile.size() == pile + 1
				and leaving.seat_at(3).hand.is_empty(),
			"left, it goes to the pile")
		var worthless := 0
		for event in _events_of(left, GameEvent.Kind.CARD_DISCARDED):
			if event.amount == 0:
				worthless += 1
		t.check(worthless == 1, "for nothing, as without the stage")

	t.section("turn: the seventh card only when earned")
	var nobody := _babylon_holding(altar)
	if nobody != null:
		nobody.begin_turn()
		t.check(not TurnResolver.resolve_seventh(nobody, 0,
				_raw(altar, BUILD)).ok, "a seat holding nothing plays nothing")
	var plain := _table(4)
	plain.turn = Enums.TURNS_PER_AGE
	for seat in range(4):
		_give(plain, seat, [altar, altar])
	plain.begin_turn()
	var plain_choices := {}
	for seat in range(4):
		plain_choices[seat] = _move(plain, seat, altar, BUILD)
	TurnResolver.resolve(plain, plain_choices)
	t.check(plain.seat_at(3).hand.is_empty()
			and TurnResolver.seventh_card_seat(plain) == TurnResolver.NO_SEAT,
		"without the stage, Babylon's leftover is discarded like anyone's")
	var early := _table(4)
	early.turn = 3
	early.seat_at(3).build_wonder_stage()
	_give(early, 3, [altar])
	t.check(TurnResolver.seventh_card_seat(early) == TurnResolver.NO_SEAT,
		"and before the sixth turn there is no seventh card")


## A 4-seat table after its sixth turn, Babylon Night (seat 3) holding `card`.
func _babylon_holding(card: CardData) -> GameState:
	var state := _table(4)
	if state == null:
		return null
	state.seat_at(3).build_wonder_stage()
	state.turn = Enums.TURNS_PER_AGE
	var hand: Array[CardData] = [card]
	state.seat_at(3).hand = hand
	return state


# --- helpers ---------------------------------------------------------------

func _table(count: int = 3) -> GameState:
	var wonders: Array[WonderData] = []
	for index in range(count):
		var data: WonderData = load("res://Data/Wonders/%s.tres" % WONDER_IDS[index])
		if data == null:
			return null
		wonders.append(data)
	return GameState.create(wonders, SeededRng.new(7))


func _card(path: String) -> CardData:
	return load("res://Data/Cards/%s.tres" % path)


func _give(state: GameState, seat: int, cards: Array) -> void:
	var hand: Array[CardData] = []
	for card: CardData in cards:
		hand.append(card)
	state.seat_at(seat).hand = hand


func _move(state: GameState, seat: int, card: CardData,
		action: Enums.ActionType) -> Move:
	return MoveValidator.new(state, seat).check(card, action)


## Cards placed straight into a city, free and without a turn passing. Used to
## set up a position worth counting; how the cards got there is the move
## validator's suite, not this one.
func _stock(state: GameState, seat: int, paths: Array) -> void:
	for path: String in paths:
		var card := _card(path)
		if card != null:
			state.seat_at(seat).city.add(card)


## One turn in which a single seat does something interesting and everyone
## else discards. Discarding is always legal, so the turn always resolves.
func _turn_where(state: GameState, seat: int, card: CardData,
		action: Enums.ActionType) -> TurnResult:
	var filler := _card("age1/altar")
	_give(state, seat, [card])
	for other in range(state.player_count()):
		if other != seat:
			_give(state, other, [filler])
	state.begin_turn()
	var choices := {}
	for other in range(state.player_count()):
		if other == seat:
			choices[other] = _move(state, other, card, action)
		else:
			choices[other] = _move(state, other, filler, DISCARD)
	return TurnResolver.resolve(state, choices)


## A choice the caller believes in but the resolver has not blessed — which
## is exactly what an untrusted submission looks like.
func _raw(card: CardData, action: Enums.ActionType) -> Move:
	return Move.legal(card, action, CostPlan.no_cost())


func _events_of(result: TurnResult, kind: GameEvent.Kind) -> Array[GameEvent]:
	var found: Array[GameEvent] = []
	for event in result.events:
		if event.kind == kind:
			found.append(event)
	return found
