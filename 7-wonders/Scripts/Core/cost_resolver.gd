class_name CostResolver
extends RefCounted

## Answers "can this seat pay for that, and how cheaply?"
##
## This is the hardest small problem in 7 Wonders. A player covers a cost from
## their own production first, then buys whatever is missing from either
## neighbour, at prices their own discount cards may have changed, while some
## of the cards on all three boards produce *a choice* of resource rather than
## a fixed one. That is a small combinatorial search, not a subtraction.
##
## What this class does NOT do, on purpose:
##   * chains -- owning the named earlier card makes this one free, so the
##     caller skips the resolver entirely
##   * free builds -- Olympia A and Halicarnassus, likewise
##   * legality -- duplicate structures, wonder stage order
## Those are the move validator's job. This only ever answers about money.
##
## The coin-timing rule lives with the caller too: `spendable_coins` is this
## turn's budget -- the treasury as the turn opened, less anything already
## paid this turn. Income arriving during a turn is not part of it.
##
## Build a fresh resolver whenever a city's production or discounts change --
## it caches search results that assume they are fixed. Reusing one across an
## entire hand in a single turn is exactly what it is for.

const UNREACHABLE := 1 << 30
const TYPE_COUNT := 7
## Marker in `_bundle_sides` for the player's own production, which is free.
const OWN := -1

var _own: ProductionPool
var _left: ProductionPool
var _right: ProductionPool
var _rates: TradeRates
var _coins: int

## Every "one of these" producer on all three boards, flattened. The search
## branches over exactly these and nothing else.
var _bundles: Array[ProduceEffect] = []
var _bundle_sides: Array[int] = []

var _memo: Dictionary = {}
var _scratch: Array[ResourcePurchase] = []


func _init(own: ProductionPool, left: ProductionPool, right: ProductionPool,
		rates: TradeRates, spendable_coins: int) -> void:
	_own = own
	_left = left
	_right = right
	_rates = rates
	_coins = spendable_coins
	_collect(_own, OWN)
	_collect(_left, Enums.Neighbour.LEFT)
	_collect(_right, Enums.Neighbour.RIGHT)


func _collect(pool: ProductionPool, side: int) -> void:
	for effect in pool.choices:
		_bundles.append(effect)
		_bundle_sides.append(side)


## The cheapest legal way to pay, or a plan saying why there is none.
func resolve(cost: CostData) -> CostPlan:
	var plan := CostPlan.new()
	if cost == null:
		return plan
	plan.coins_to_bank = cost.coins

	var need := _need(cost)
	var trade_cost := _search(0, need)
	if trade_cost >= UNREACHABLE:
		plan.status = CostPlan.Status.RESOURCES_SHORT
		plan.shortfall = _shortfall(cost)
		return plan

	plan.purchases = _reconstruct(need)
	assert(plan.total_coins() - plan.coins_to_bank == trade_cost,
		"reconstructed plan disagrees with the search")
	if plan.total_coins() > _coins:
		plan.status = CostPlan.Status.COINS_SHORT
	return plan


## Every way worth offering to pay `cost`, for a player choosing whom to buy
## from (PL2b): one plan per split of the coins between the neighbours that no
## other way beats on both sides, **most to the left first**, and only those
## this turn's coins can pay. `resolve()`'s plan pays the same as one of them.
## Empty when `resolve()` is not affordable; that one plan alone when nothing
## has to be bought. The AI never asks: it takes `resolve()`'s (backlog O5).
func every_plan(cost: CostData) -> Array[CostPlan]:
	var plans: Array[CostPlan] = []
	var cheapest := resolve(cost)
	if not cheapest.is_affordable():
		return plans
	if cheapest.is_trade_free():
		plans.append(cheapest)
		return plans
	var frontier := PaymentFrontier.new(_left, _right, _rates, _bundles, _bundle_sides)
	for way: Dictionary in frontier.ways(_need(cost)):
		var plan := CostPlan.new()
		plan.coins_to_bank = cost.coins
		plan.purchases = _to_purchases(way["buys"])
		if plan.total_coins() <= _coins:
			plans.append(plan)
	return plans


## What `cost` wants that own fixed production does not already cover. That
## production is free and locked to a single type, so spending it can never be
## worse than holding it back: it is taken before any search.
func _need(cost: CostData) -> PackedInt32Array:
	var need := PackedInt32Array()
	need.resize(TYPE_COUNT)
	for entry in cost.resources:
		need[entry.type] += entry.amount
	for type in range(TYPE_COUNT):
		need[type] = maxi(0, need[type] - _own.fixed[type])
	return need


## Per resource, the units `cost` wants beyond the most that could be had of
## that resource alone: own fixed production, both neighbours' fixed
## production for sale, and every either-or card on all three boards that
## offers it, as if each chose it. A deficit here is a certain one -- no
## assignment of the choices can cover it -- which is why it can be named.
func _shortfall(cost: CostData) -> Array[ResourceAmount]:
	var wanted := PackedInt32Array()
	wanted.resize(TYPE_COUNT)
	for entry in cost.resources:
		wanted[entry.type] += entry.amount
	var short: Array[ResourceAmount] = []
	for type in range(TYPE_COUNT):
		if wanted[type] <= 0:
			continue
		var reachable := _own.fixed[type] + _left.fixed[type] + _right.fixed[type]
		for effect in _bundles:
			var best := 0
			for entry in effect.resources:
				if entry.type == type:
					best = maxi(best, entry.amount)
			reachable += best
		if wanted[type] > reachable:
			short.append(ResourceAmount.new(type, wanted[type] - reachable))
	return short


## Cheapest way to cover `need` using bundles `index` and later, plus whatever
## is left over bought from fixed neighbour production.
func _search(index: int, need: PackedInt32Array) -> int:
	if _is_satisfied(need):
		return 0
	if index >= _bundles.size():
		return _leaf(need, _scratch)

	var key := "%d:%s" % [index, need]
	if _memo.has(key):
		return int(_memo[key]["cost"])

	# Option -1: this card produces something we do not need this turn.
	var best := _search(index + 1, need)
	var best_option := -1

	var effect := _bundles[index]
	var side := _bundle_sides[index]
	for option in range(effect.resources.size()):
		var entry := effect.resources[option]
		if need[entry.type] <= 0:
			continue
		var take := mini(entry.amount, need[entry.type])
		var reduced := need.duplicate()
		reduced[entry.type] -= take
		var rest := _search(index + 1, reduced)
		if rest >= UNREACHABLE:
			continue
		var unit_price := 0 if side == OWN else _rates.price(side, entry.type)
		var candidate := take * unit_price + rest
		if candidate < best:
			best = candidate
			best_option = option
	_memo[key] = {"cost": best, "option": best_option}
	return best


## Buy the remainder from fixed neighbour production. Each unit is independent
## here, so taking the cheaper side first is optimal.
func _leaf(need: PackedInt32Array, into: Array[ResourcePurchase]) -> int:
	into.clear()
	var total := 0
	for type in range(TYPE_COUNT):
		var remaining := need[type]
		if remaining <= 0:
			continue
		# A price tie resolves to the left neighbour, so the plan is
		# deterministic. Which neighbour to enrich is a strategic call for the
		# AI, not a cost one -- docs/07-backlog.md O5.
		var order: Array[int] = [Enums.Neighbour.LEFT, Enums.Neighbour.RIGHT]
		if _rates.price(Enums.Neighbour.RIGHT, type) < _rates.price(Enums.Neighbour.LEFT, type):
			order = [Enums.Neighbour.RIGHT, Enums.Neighbour.LEFT]
		for side in order:
			if remaining <= 0:
				break
			var pool := _left if side == Enums.Neighbour.LEFT else _right
			var take := mini(remaining, pool.fixed[type])
			if take <= 0:
				continue
			var unit_price := _rates.price(side, type)
			total += take * unit_price
			remaining -= take
			into.append(ResourcePurchase.new(side, type, take, unit_price))
		if remaining > 0:
			return UNREACHABLE
	return total


## Walk the decisions the search recorded and turn them into purchase lines.
func _reconstruct(start_need: PackedInt32Array) -> Array[ResourcePurchase]:
	var units_by_source: Dictionary = {}
	var need := start_need.duplicate()
	var index := 0
	while index < _bundles.size() and not _is_satisfied(need):
		var key := "%d:%s" % [index, need]
		var option := -1
		if _memo.has(key):
			option = int(_memo[key]["option"])
		if option >= 0:
			var entry := _bundles[index].resources[option]
			var take := mini(entry.amount, need[entry.type])
			need[entry.type] -= take
			var side := _bundle_sides[index]
			if side != OWN:
				_add_units(units_by_source, side, entry.type, take)
		index += 1

	var leaf_purchases: Array[ResourcePurchase] = []
	_leaf(need, leaf_purchases)
	for purchase in leaf_purchases:
		_add_units(units_by_source, purchase.side, purchase.type, purchase.units)

	return _to_purchases(units_by_source)


func _add_units(totals: Dictionary, side: int, type: int, units: int) -> void:
	var key := "%d:%d" % [side, type]
	totals[key] = int(totals.get(key, 0)) + units


func _to_purchases(totals: Dictionary) -> Array[ResourcePurchase]:
	var purchases: Array[ResourcePurchase] = []
	var keys := totals.keys()
	keys.sort()  # stable output order; Core must never depend on hash order
	for key: String in keys:
		var parts := key.split(":")
		var side := int(parts[0])
		var type := int(parts[1])
		purchases.append(
			ResourcePurchase.new(side, type, int(totals[key]), _rates.price(side, type)))
	return purchases


func _is_satisfied(need: PackedInt32Array) -> bool:
	for units in need:
		if units > 0:
			return false
	return true
