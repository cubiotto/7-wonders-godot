class_name CostResolverTest
extends RefCounted

## Exercises CostResolver against the commerce rules in
## docs/04-game-rules-reference.md. The cases that matter most are the ones a
## naive "subtract what I produce, buy the rest" implementation gets wrong:
## joint assignment of several choice cards, discounts that apply to only one
## family or one side, and the coin-timing rule.

const CLAY := Enums.ResourceType.CLAY
const ORE := Enums.ResourceType.ORE
const STONE := Enums.ResourceType.STONE
const WOOD := Enums.ResourceType.WOOD
const GLASS := Enums.ResourceType.GLASS
const PAPYRUS := Enums.ResourceType.PAPYRUS
const TEXTILE := Enums.ResourceType.TEXTILE
const LEFT := Enums.Neighbour.LEFT
const RIGHT := Enums.Neighbour.RIGHT


func run(t) -> void:
	_test_free_and_bank_coins(t)
	_test_own_production(t)
	_test_basic_trade(t)
	_test_choice_cards(t)
	_test_discounts(t)
	_test_cheapest_plan(t)
	_test_shortfalls(t)
	_test_pool_building(t)
	_test_against_real_data(t)
	_test_every_way_to_pay(t)


# --- free, and coins paid to the bank ------------------------------------

func _test_free_and_bank_coins(t) -> void:
	t.section("cost: free and bank-only costs")
	var r := _resolver(_pool(), _pool(), _pool(), TradeRates.standard(), 0)

	var free_plan := r.resolve(CostData.new())
	t.check(free_plan.is_affordable(), "an empty cost is affordable with 0 coins")
	t.check(free_plan.total_coins() == 0, "an empty cost costs nothing")
	t.check(free_plan.describe() == "free", "an empty cost describes itself as free")

	t.check(r.resolve(null).is_affordable(), "a null cost is treated as free")

	# Timber Yard: 1 coin to the bank, no resources.
	var rich := _resolver(_pool(), _pool(), _pool(), TradeRates.standard(), 1)
	var paid := rich.resolve(_cost(1, []))
	t.check(paid.is_affordable(), "1 coin to the bank with 1 coin in hand")
	t.check(paid.coins_to_bank == 1, "the coin goes to the bank")
	t.check(paid.coins_to(LEFT) == 0 and paid.coins_to(RIGHT) == 0,
		"a bank cost pays no neighbour")

	var broke := _resolver(_pool(), _pool(), _pool(), TradeRates.standard(), 0)
	t.check(broke.resolve(_cost(1, [])).status == CostPlan.Status.COINS_SHORT,
		"1 coin to the bank with 0 coins is COINS_SHORT")


# --- covered entirely from home -------------------------------------------

func _test_own_production(t) -> void:
	t.section("cost: own production")
	var own := _pool({STONE: 2, WOOD: 1})
	var r := _resolver(own, _pool(), _pool(), TradeRates.standard(), 0)

	var plan := r.resolve(_cost(0, [[STONE, 2], [WOOD, 1]]))
	t.check(plan.is_affordable(), "own production covers the whole cost")
	t.check(plan.total_coins() == 0, "own production is free")
	t.check(plan.is_trade_free(), "own production buys nothing")

	t.check(r.resolve(_cost(0, [[STONE, 3]])).status == CostPlan.Status.RESOURCES_SHORT,
		"2 stone cannot pay for 3 stone")

	# Production is checked, never deducted -- the same stone pays twice.
	t.check(r.resolve(_cost(0, [[STONE, 2]])).is_affordable(),
		"production is not consumed between resolves")


# --- buying from neighbours -----------------------------------------------

func _test_basic_trade(t) -> void:
	t.section("cost: buying at the base price of 2")
	var r := _resolver(_pool(), _pool({STONE: 2}), _pool({WOOD: 1}),
		TradeRates.standard(), 10)

	var one := r.resolve(_cost(0, [[STONE, 1]]))
	t.check(one.is_affordable() and one.total_coins() == 2, "1 stone costs 2 coins")
	t.check(one.coins_to(LEFT) == 2, "the left neighbour is paid")

	var two := r.resolve(_cost(0, [[STONE, 2]]))
	t.check(two.total_coins() == 4, "2 stone costs 4 coins")

	var both := r.resolve(_cost(0, [[STONE, 1], [WOOD, 1]]))
	t.check(both.is_affordable(), "a player may buy from both neighbours in one turn")
	t.check(both.coins_to(LEFT) == 2 and both.coins_to(RIGHT) == 2,
		"2 coins go each way")

	# Selling does not deprive the seller, so a neighbour's stone is available
	# to us regardless of what they are building.
	var mixed := _resolver(_pool({ORE: 1}), _pool({STONE: 1}), _pool(),
		TradeRates.standard(), 10)
	var partial := mixed.resolve(_cost(2, [[ORE, 1], [STONE, 1]]))
	t.check(partial.coins_to_bank == 2, "bank coins survive a mixed cost")
	t.check(partial.coins_to(LEFT) == 2, "only the missing resource is bought")
	t.check(partial.total_coins() == 4, "bank and trade coins add up")


# --- "one of these" producers ---------------------------------------------

func _test_choice_cards(t) -> void:
	t.section("cost: choice producers")

	# Excavation produces stone OR clay -- one of them, not both.
	var excavation := _pool({}, [_choice([STONE, CLAY])])
	var r := _resolver(excavation, _pool(), _pool(), TradeRates.standard(), 0)
	t.check(r.resolve(_cost(0, [[STONE, 1]])).is_affordable(), "a choice card can be stone")
	t.check(r.resolve(_cost(0, [[CLAY, 1]])).is_affordable(), "the same card can be clay")
	t.check(r.resolve(_cost(0, [[STONE, 1], [CLAY, 1]])).status
			== CostPlan.Status.RESOURCES_SHORT,
		"a choice card cannot be both at once")

	# Two choice cards whose only workable assignment is the non-obvious one.
	# Timber Yard is stone|wood, Excavation is stone|clay. Needing wood and
	# clay forces Timber Yard to wood and Excavation to clay. A resolver that
	# assigns greedily in order gets this wrong.
	var pair := _pool({}, [_choice([STONE, WOOD]), _choice([STONE, CLAY])])
	var joint := _resolver(pair, _pool(), _pool(), TradeRates.standard(), 0)
	t.check(joint.resolve(_cost(0, [[WOOD, 1], [CLAY, 1]])).is_affordable(),
		"two choice cards are assigned jointly, not greedily")
	t.check(joint.resolve(_cost(0, [[STONE, 2]])).is_affordable(),
		"both choice cards can land on the same resource")
	t.check(joint.resolve(_cost(0, [[STONE, 3]])).status == CostPlan.Status.RESOURCES_SHORT,
		"two choice cards cannot make three units")

	# The case that forces real backtracking. Needing stone and wood, a
	# resolver that takes the first usable option assigns stone|wood to STONE,
	# leaving stone|clay with nothing to give and the wood uncovered. The only
	# solution is to walk the first card back to wood.
	t.check(joint.resolve(_cost(0, [[STONE, 1], [WOOD, 1]])).is_affordable(),
		"a first-fit assignment is undone when it strands the rest of the cost")
	var three := _pool({}, [_choice([STONE, WOOD]), _choice([STONE, CLAY]),
		_choice([STONE, ORE])])
	var deep := _resolver(three, _pool(), _pool(), TradeRates.standard(), 0)
	t.check(deep.resolve(_cost(0, [[STONE, 1], [WOOD, 1], [ORE, 1]])).is_affordable(),
		"backtracking still works with a third choice card in the way")

	# A neighbour's choice card is bought from the same way.
	var seller := _resolver(_pool(), _pool({}, [_choice([STONE, CLAY])]), _pool(),
		TradeRates.standard(), 10)
	t.check(seller.resolve(_cost(0, [[CLAY, 1]])).total_coins() == 2,
		"a neighbour's choice card sells for 2")
	t.check(seller.resolve(_cost(0, [[STONE, 1], [CLAY, 1]])).status
			== CostPlan.Status.RESOURCES_SHORT,
		"a neighbour's choice card is still only one resource")


# --- trading posts, marketplace, Olympia B --------------------------------

func _test_discounts(t) -> void:
	t.section("cost: trade discounts")

	# East Trading Post: raw materials, right neighbour only.
	var east := _east_trading_post_rates()
	t.check(east.price(RIGHT, STONE) == 1, "East Trading Post halves raw goods on the right")
	t.check(east.price(LEFT, STONE) == 2, "it does not touch the left neighbour")
	t.check(east.price(RIGHT, GLASS) == 2, "it does not touch manufactured goods")

	# Marketplace: manufactured goods, both sides.
	var market := TradeRates.from_effects(_effects([_discount(
		TradeDiscountEffect.Family.MANUFACTURED_GOODS, true, true)]))
	t.check(market.price(LEFT, GLASS) == 1 and market.price(RIGHT, TEXTILE) == 1,
		"the Marketplace halves manufactured goods both ways")
	t.check(market.price(LEFT, WOOD) == 2, "the Marketplace does not touch raw materials")

	# Olympia B stage 1 plus a Trading Post must not stack down to 0.
	var stacked := TradeRates.from_effects(_effects([
		_discount(TradeDiscountEffect.Family.RAW_MATERIALS, false, true),
		_discount(TradeDiscountEffect.Family.RAW_MATERIALS, true, true),
	]))
	t.check(stacked.price(RIGHT, ORE) == 1, "two raw-material discounts still cost 1, not 0")
	t.check(stacked.price(LEFT, ORE) == 1, "Olympia B covers the left side too")

	t.check(not TradeRates.standard().has_any_discount(), "a fresh rate table has no discount")
	t.check(east.has_any_discount(), "a discounted rate table reports it")

	var r := _resolver(_pool(), _pool({STONE: 2}), _pool(), east, 10)
	t.check(r.resolve(_cost(0, [[STONE, 2]])).total_coins() == 4,
		"a right-side discount does not apply to a left-side purchase")


func _east_trading_post_rates() -> TradeRates:
	return TradeRates.from_effects(_effects([_discount(
		TradeDiscountEffect.Family.RAW_MATERIALS, false, true)]))


# --- the plan has to be the CHEAPEST one ----------------------------------

func _test_cheapest_plan(t) -> void:
	t.section("cost: the plan returned is the cheapest one")

	# Same resource on both sides, discounted on the left only.
	var west := TradeRates.from_effects(_effects([_discount(
		TradeDiscountEffect.Family.RAW_MATERIALS, true, false)]))
	var r := _resolver(_pool(), _pool({STONE: 1}), _pool({STONE: 2}), west, 10)
	t.check(r.resolve(_cost(0, [[STONE, 1]])).coins_to(LEFT) == 1,
		"the cheaper neighbour is used first")

	# The mirror image: with the discount on the right, the right neighbour
	# must be preferred. Nothing may hardcode a side.
	var east := _east_trading_post_rates()
	var mirrored := _resolver(_pool(), _pool({STONE: 1}), _pool({STONE: 1}), east, 10)
	var cheap := mirrored.resolve(_cost(0, [[STONE, 1]]))
	t.check(cheap.total_coins() == 1, "the discounted side is used, whichever side it is")
	t.check(cheap.coins_to(RIGHT) == 1 and cheap.coins_to(LEFT) == 0,
		"the coin goes to the right neighbour")
	t.check(mirrored.resolve(_cost(0, [[STONE, 2]])).total_coins() == 3,
		"one cheap stone on the right, one full-price on the left")

	# Only one cheap stone exists, so the second unit costs full price.
	var two := r.resolve(_cost(0, [[STONE, 2]]))
	t.check(two.total_coins() == 3, "1 cheap + 1 full price = 3 coins, not 2 or 4")
	t.check(two.coins_to(LEFT) == 1 and two.coins_to(RIGHT) == 2,
		"the split names the right seats")

	# A choice card should be spent on the expensive resource, not the cheap
	# one. The neighbour's wood is discounted to 1 but their glass is not, and
	# their wood|glass card can only be one of them, so it must become glass.
	var raw_discount := TradeRates.from_effects(_effects([_discount(
		TradeDiscountEffect.Family.RAW_MATERIALS, true, true)]))
	var supplier := _pool({WOOD: 1}, [_choice([WOOD, GLASS])])
	var m := _resolver(_pool(), supplier, _pool(), raw_discount, 10)
	var plan := m.resolve(_cost(0, [[WOOD, 1], [GLASS, 1]]))
	t.check(plan.is_affordable(), "the mixed purchase is possible")
	t.check(plan.total_coins() == 3, "wood at 1 plus glass at 2, not the other split")

	# A neighbour's choice card must be left alone when the same resource is
	# cheaper elsewhere. Both of its options work here, so nothing rules them
	# out -- only comparing the totals does.
	var right_discount := _east_trading_post_rates()
	var ignore := _resolver(_pool(), _pool({}, [_choice([WOOD, ORE])]),
		_pool({WOOD: 1, ORE: 1}), right_discount, 10)
	var skipped := ignore.resolve(_cost(0, [[WOOD, 1], [ORE, 1]]))
	t.check(skipped.total_coins() == 2, "two discounted units beat one at full price")
	t.check(skipped.coins_to(LEFT) == 0,
		"a usable but overpriced neighbour card is passed over")

	# Committing a free choice card to the wrong resource costs money later.
	# Glass is discounted to 1 and stone is not, so the card must become
	# stone -- but glass is the option listed first.
	var market := TradeRates.from_effects(_effects([_discount(
		TradeDiscountEffect.Family.MANUFACTURED_GOODS, true, true)]))
	var lookahead := _resolver(_pool({}, [_choice([GLASS, STONE])]),
		_pool({STONE: 1, GLASS: 1}), _pool(), market, 10)
	t.check(lookahead.resolve(_cost(0, [[STONE, 1], [GLASS, 1]])).total_coins() == 1,
		"a free choice card is spent on the resource that is dearest to buy")


# --- the two ways to fail -------------------------------------------------

func _test_shortfalls(t) -> void:
	t.section("cost: shortfalls")

	var nobody := _resolver(_pool(), _pool(), _pool(), TradeRates.standard(), 99)
	t.check(nobody.resolve(_cost(0, [[PAPYRUS, 1]])).status
			== CostPlan.Status.RESOURCES_SHORT,
		"a resource nobody produces is RESOURCES_SHORT, however rich you are")

	var poor := _resolver(_pool(), _pool({STONE: 1}), _pool(), TradeRates.standard(), 1)
	var plan := poor.resolve(_cost(0, [[STONE, 1]]))
	t.check(plan.status == CostPlan.Status.COINS_SHORT,
		"buyable but unpayable is COINS_SHORT")
	t.check(plan.total_coins() == 2,
		"a failed plan still reports the price, so the UI can explain it")

	# The coin-timing rule, as in the rulebook's own worked example: the
	# treasury handed in is the one from the START of the turn. Income
	# arriving this turn cannot help, and the resolver never sees it.
	var exact := _resolver(_pool(), _pool({CLAY: 1}), _pool(), TradeRates.standard(), 2)
	t.check(exact.resolve(_cost(0, [[CLAY, 1]])).is_affordable(),
		"exactly enough coins is enough")
	var one_short := _resolver(_pool(), _pool({CLAY: 1}), _pool(), TradeRates.standard(), 2)
	t.check(one_short.resolve(_cost(1, [[CLAY, 1]])).status == CostPlan.Status.COINS_SHORT,
		"bank coins and trade coins are checked against one treasury")
	_test_what_is_short(t)


## A refusal the player can act on names what is missing -- found in the
## owner's playtest, where Ephesus A's last stage wanted 2 Papyrus and
## neither neighbour made any, and the screen said only "not enough".
func _test_what_is_short(t) -> void:
	t.section("cost: a shortfall names what is missing")

	var nobody := _resolver(_pool(), _pool(), _pool(), TradeRates.standard(), 99)
	t.check(_short(nobody.resolve(_cost(0, [[PAPYRUS, 2]]))) == "2 PAPYRUS",
		"nobody makes Papyrus: all 2 are short")

	# Own production and both neighbours' count, and only the rest is short.
	var some := _resolver(_pool({PAPYRUS: 1}), _pool(), _pool({STONE: 1}), TradeRates.standard(), 99)
	t.check(_short(some.resolve(_cost(0, [[PAPYRUS, 2], [STONE, 3]]))) == "2 STONE, 1 PAPYRUS",
		"what you and next door make is subtracted, per resource, in enum order")

	# An either-or card on any board counts as the resource asked about.
	var choice := _resolver(_pool({}, [_choice([GLASS, PAPYRUS])]), _pool({PAPYRUS: 1}),
		_pool({}, [_choice([PAPYRUS, TEXTILE])]), TradeRates.standard(), 99)
	t.check(_short(choice.resolve(_cost(0, [[PAPYRUS, 4]]))) == "1 PAPYRUS",
		"three either-or and fixed sources of Papyrus leave one of four short")

	# An either-or card gives ONE of its options, so it counts for its largest
	# offer of a resource, never the sum. No printed card lists one resource
	# twice; the rule holds anyway, and a sum would under-report the gap.
	var either := ProduceEffect.new()
	either.mode = ProduceEffect.Mode.CHOICE
	either.resources = _amounts([[PAPYRUS, 1], [PAPYRUS, 2]])
	var one_card := _resolver(_pool({}, [either]), _pool(), _pool(), TradeRates.standard(), 99)
	t.check(_short(one_card.resolve(_cost(0, [[PAPYRUS, 4]]))) == "2 PAPYRUS",
		"a card offering 1 or 2 Papyrus counts as 2, not 3")

	# Two needs competing for one either-or card: each is reachable alone, so
	# no single resource is to blame, and none is named.
	var torn := _resolver(_pool({}, [_choice([WOOD, CLAY])]), _pool(), _pool(), TradeRates.standard(), 99)
	var plan := torn.resolve(_cost(0, [[WOOD, 1], [CLAY, 1]]))
	t.check(plan.status == CostPlan.Status.RESOURCES_SHORT, "one Wood-or-Clay cannot be both")
	t.check(plan.shortfall.is_empty(), "and names nothing, rather than something untrue")

	var rich := _resolver(_pool(), _pool({CLAY: 1}), _pool(), TradeRates.standard(), 99)
	t.check(rich.resolve(_cost(0, [[CLAY, 1]])).shortfall.is_empty(), "an affordable plan is short of nothing")
	var poor := _resolver(_pool(), _pool({CLAY: 1}), _pool(), TradeRates.standard(), 0)
	var coins_short := poor.resolve(_cost(0, [[CLAY, 1]]))
	t.check(coins_short.status == CostPlan.Status.COINS_SHORT and coins_short.shortfall.is_empty(),
		"nor is one short only of coins")


# --- what neighbours are allowed to buy -----------------------------------

func _test_pool_building(t) -> void:
	t.section("cost: sellable vs own-use production")

	var private_good := _fixed(GLASS, 1)
	private_good.sellable = false
	var effects := _effects([_fixed(WOOD, 1), private_good])

	var mine := ProductionPool.for_own_use(STONE, effects)
	t.check(mine.fixed[STONE] == 1, "the wonder board's resource is produced")
	t.check(mine.fixed[WOOD] == 1 and mine.fixed[GLASS] == 1,
		"the owner may use everything they produce")

	var theirs := ProductionPool.for_sale(STONE, effects)
	t.check(theirs.fixed[STONE] == 1, "the board resource is always for sale")
	t.check(theirs.fixed[WOOD] == 1, "brown and grey production is for sale")
	t.check(theirs.fixed[GLASS] == 0,
		"production marked unsellable is withheld from neighbours")

	# The same rule applies to a choice card, e.g. Caravansary or Alexandria.
	var private_choice := _choice([WOOD, ORE])
	private_choice.sellable = false
	var both := _effects([private_choice])
	t.check(ProductionPool.for_own_use(CLAY, both).choices.size() == 1,
		"an unsellable choice card still serves its owner")
	t.check(ProductionPool.for_sale(CLAY, both).choices.is_empty(),
		"an unsellable choice card is not offered to neighbours")

	# An ALL-mode producer contributes every entry, not one of them.
	var all := ProduceEffect.new()
	all.mode = ProduceEffect.Mode.ALL
	all.resources = _amounts([[GLASS, 1], [PAPYRUS, 1]])
	var pool := ProductionPool.for_own_use(CLAY, _effects([all]))
	t.check(pool.fixed[GLASS] == 1 and pool.fixed[PAPYRUS] == 1,
		"an ALL producer gives both resources")
	t.check(pool.fixed_total() == 3, "board resource plus both goods")


# --- against the real generated data --------------------------------------

func _test_against_real_data(t) -> void:
	t.section("cost: real cards and a real wonder")

	var palace: CardData = load("res://Data/Cards/age3/palace.tres")
	t.check(palace != null, "palace.tres loads")
	if palace == null:
		return
	t.check(palace.cost.resource_count() == 7, "Palace costs 7 resource units")

	# A city producing one of everything can build it outright.
	var everything := _pool({CLAY: 1, ORE: 1, STONE: 1, WOOD: 1,
		GLASS: 1, PAPYRUS: 1, TEXTILE: 1})
	var rich := _resolver(everything, _pool(), _pool(), TradeRates.standard(), 0)
	t.check(rich.resolve(palace.cost).is_affordable(),
		"a city producing everything builds the Palace for free")

	# Produce none of it; buy all seven units across two neighbours at 2 each.
	var half := _pool({CLAY: 1, ORE: 1, STONE: 1, WOOD: 1})
	var other := _pool({GLASS: 1, PAPYRUS: 1, TEXTILE: 1})
	var trader := _resolver(_pool(), half, other, TradeRates.standard(), 20)
	var bought := trader.resolve(palace.cost)
	t.check(bought.is_affordable(), "the Palace can be built entirely on trade")
	t.check(bought.total_coins() == 14, "7 units at 2 coins each is 14 coins")
	t.check(bought.coins_to(LEFT) == 8 and bought.coins_to(RIGHT) == 6,
		"the bill is split by who actually sold")

	var broke := _resolver(_pool(), half, other, TradeRates.standard(), 13)
	t.check(broke.resolve(palace.cost).status == CostPlan.Status.COINS_SHORT,
		"13 coins is one short of the Palace")

	# Alexandria A stage 2 hands its owner a raw material of their choice and
	# the rulebook forbids selling it. The generated data must reflect that.
	var alexandria: WonderData = load("res://Data/Wonders/alexandria_a.tres")
	t.check(alexandria != null, "alexandria_a.tres loads")
	if alexandria == null:
		return
	var stage_effects: Array[CardEffect] = alexandria.stages[1].effects
	var own_pool := ProductionPool.for_own_use(alexandria.starting_resource, stage_effects)
	var sale_pool := ProductionPool.for_sale(alexandria.starting_resource, stage_effects)
	t.check(own_pool.choices.size() == 1, "Alexandria A stage 2 produces a choice")
	t.check(sale_pool.choices.is_empty(), "and neighbours may not buy it")

	var alex := _resolver(own_pool, _pool(), _pool(), TradeRates.standard(), 0)
	t.check(alex.resolve(_cost(0, [[ORE, 1]])).is_affordable(),
		"Alexandria A can turn its stage 2 into ore")
	t.check(alex.resolve(_cost(0, [[TEXTILE, 1]])).status == CostPlan.Status.RESOURCES_SHORT,
		"but only into a raw material")


# --- helpers ---------------------------------------------------------------

# --- every way to pay, for the player choosing a seller (PL2b) --------------

func _test_every_way_to_pay(t) -> void:
	t.section("cost: every way to pay, for a player choosing whom to buy from")
	var standard := TradeRates.standard()
	var wood_both := _resolver(_pool(), _pool({WOOD: 2}), _pool({WOOD: 2}), standard, 10)

	t.check(_splits(wood_both.every_plan(_cost(0, [[WOOD, 1]]))) == "2/0 0/2",
		"one Wood, both sell it: from the left or from the right, left first")
	t.check(_splits(wood_both.every_plan(_cost(0, [[WOOD, 2]]))) == "4/0 2/2 0/4",
		"two Wood: all left, one each, all right -- the split is a way of its own")
	t.check(_splits(wood_both.every_plan(_cost(1, [[WOOD, 1]]))) == "2/0 0/2"
		and wood_both.every_plan(_cost(1, [[WOOD, 1]]))[0].coins_to_bank == 1,
		"coins printed on the card go to the bank in every way")

	var left_only := _resolver(_pool(), _pool({WOOD: 2}), _pool(), standard, 10)
	t.check(_splits(left_only.every_plan(_cost(0, [[WOOD, 1]]))) == "2/0", "one seller: one way")
	var one_each := _resolver(_pool(), _pool({WOOD: 1}), _pool({WOOD: 1}), standard, 10)
	t.check(_splits(one_each.every_plan(_cost(0, [[WOOD, 2]]))) == "2/2",
		"each sells one of the two: the one split is the one way")

	var own := _resolver(_pool({WOOD: 1}), _pool({WOOD: 2}), _pool({WOOD: 2}), standard, 10)
	var home := own.every_plan(_cost(0, [[WOOD, 1]]))
	t.check(home.size() == 1 and home[0].is_trade_free(), "own production: one way, buying nothing")

	# East Trading Post: raw materials from the right at 1.
	var discounted := _resolver(_pool(), _pool({WOOD: 2}), _pool({WOOD: 2}), _east_trading_post_rates(), 10)
	t.check(_splits(discounted.every_plan(_cost(0, [[WOOD, 2]]))) == "4/0 2/1 0/2",
		"a discount changes the prices, not which ways there are")
	var cheap := discounted.resolve(_cost(0, [[WOOD, 2]]))
	var matching := 0
	for plan: CostPlan in discounted.every_plan(_cost(0, [[WOOD, 2]])):
		if plan.same_payment(cheap):
			matching += 1
	t.check(matching == 1, "the cheapest plan is one of the ways, once")

	# Own Wood-or-Clay card, both needed, the left selling both: the card makes
	# one, the left sells the other. Buying both while the card sits idle would
	# pay the left more for nothing, and is not offered.
	var idle := _resolver(_pool({}, [_choice([WOOD, CLAY])]), _pool({WOOD: 1, CLAY: 1}), _pool(), standard, 10)
	t.check(_splits(idle.every_plan(_cost(0, [[WOOD, 1], [CLAY, 1]]))) == "2/0",
		"a way beaten on both sides by another is not offered")
	# The same card, the left selling Wood and the right Clay: whichever the
	# card makes, the other is bought -- two ways, one to each side.
	var either := _resolver(_pool({}, [_choice([WOOD, CLAY])]), _pool({WOOD: 1}), _pool({CLAY: 1}), standard, 10)
	t.check(_splits(either.every_plan(_cost(0, [[WOOD, 1], [CLAY, 1]]))) == "2/0 0/2",
		"own either-or card: the ways follow what it is set to make")
	# Own Glass-or-Stone card, both needed, the left selling both but one at
	# a discount: the card makes the dear one and the cheap one is bought.
	# At a flat price the two ways would look the same, and either could be
	# kept -- so both discounts are tried, one per side of the tie.
	var dual := _pool({}, [_choice([GLASS, STONE])])
	var seller := _pool({GLASS: 1, STONE: 1})
	var market := _resolver(dual, seller, _pool(),
		TradeRates.from_effects(_effects([_discount(TradeDiscountEffect.Family.MANUFACTURED_GOODS, true, true)])), 10)
	var west := _resolver(dual, seller, _pool(),
		TradeRates.from_effects(_effects([_discount(TradeDiscountEffect.Family.RAW_MATERIALS, true, false)])), 10)
	t.check(_splits(market.every_plan(_cost(0, [[GLASS, 1], [STONE, 1]]))) == "1/0",
		"a Marketplace: the Glass is bought, for 1, and the card makes the Stone")
	t.check(_splits(west.every_plan(_cost(0, [[GLASS, 1], [STONE, 1]]))) == "1/0",
		"a West Trading Post: the Stone is bought, for 1, and the card makes the Glass")
	# A neighbour's either-or card is bought from like fixed production.
	var their_choice := _resolver(_pool(), _pool({}, [_choice([WOOD, ORE])]), _pool({WOOD: 1}), standard, 10)
	t.check(_splits(their_choice.every_plan(_cost(0, [[WOOD, 1]]))) == "2/0 0/2",
		"a neighbour's either-or card sells as their fixed production does")
	var ways := their_choice.every_plan(_cost(0, [[WOOD, 1]]))
	t.check(ways[0].purchases.size() == 1 and ways[0].purchases[0].side == LEFT
		and ways[0].purchases[0].type == WOOD and ways[0].purchases[0].units == 1,
		"and a way lists what it buys, from whom")

	var poor := _resolver(_pool(), _pool({WOOD: 2}), _pool({WOOD: 2}), _east_trading_post_rates(), 3)
	t.check(_splits(poor.every_plan(_cost(0, [[WOOD, 2]]))) == "2/1 0/2",
		"only the ways this turn's coins can pay")
	t.check(one_each.every_plan(_cost(0, [[STONE, 1]])).is_empty(), "none when nobody makes it")
	var broke := _resolver(_pool(), _pool({WOOD: 2}), _pool({WOOD: 2}), standard, 1)
	t.check(broke.every_plan(_cost(0, [[WOOD, 1]])).is_empty(), "none when no way is affordable")


## Plans as "left/right" coin splits, in the order given.
func _splits(plans: Array[CostPlan]) -> String:
	var parts := PackedStringArray()
	for plan: CostPlan in plans:
		parts.append("%d/%d" % [plan.coins_to(LEFT), plan.coins_to(RIGHT)])
	return " ".join(parts)


func _resolver(own: ProductionPool, left: ProductionPool, right: ProductionPool,
		rates: TradeRates, coins: int) -> CostResolver:
	return CostResolver.new(own, left, right, rates, coins)


## A pool built directly, bypassing cards. `fixed` maps resource type to units.
func _pool(fixed: Dictionary = {}, choices: Array = []) -> ProductionPool:
	var pool := ProductionPool.empty()
	for type: int in fixed:
		pool.fixed[type] = int(fixed[type])
	for effect: ProduceEffect in choices:
		pool.choices.append(effect)
	return pool


func _cost(coins: int, pairs: Array) -> CostData:
	var cost := CostData.new()
	cost.coins = coins
	cost.resources = _amounts(pairs)
	return cost


## A plan's shortfall as "1 STONE, 2 PAPYRUS" -- enum names, so the check
## does not lean on the UI's words.
func _short(plan: CostPlan) -> String:
	var parts := PackedStringArray()
	for entry: ResourceAmount in plan.shortfall:
		parts.append("%d %s" % [entry.amount, Enums.ResourceType.find_key(entry.type)])
	return ", ".join(parts)


func _amounts(pairs: Array) -> Array[ResourceAmount]:
	var list: Array[ResourceAmount] = []
	for pair: Array in pairs:
		list.append(ResourceAmount.new(pair[0], pair[1]))
	return list


func _fixed(type: Enums.ResourceType, amount: int) -> ProduceEffect:
	var effect := ProduceEffect.new()
	effect.mode = ProduceEffect.Mode.FIXED
	effect.resources = _amounts([[type, amount]])
	return effect


func _choice(types: Array) -> ProduceEffect:
	var effect := ProduceEffect.new()
	effect.mode = ProduceEffect.Mode.CHOICE
	var pairs: Array = []
	for type: int in types:
		pairs.append([type, 1])
	effect.resources = _amounts(pairs)
	return effect


func _discount(family: TradeDiscountEffect.Family, left: bool,
		right: bool) -> TradeDiscountEffect:
	var effect := TradeDiscountEffect.new()
	effect.family = family
	effect.affects_left = left
	effect.affects_right = right
	effect.discounted_price = 1
	return effect


func _effects(list: Array) -> Array[CardEffect]:
	var typed: Array[CardEffect] = []
	for effect: CardEffect in list:
		typed.append(effect)
	return typed
