class_name CostVariants
extends RefCounted

## Leaders that change how a cost is paid (LD5c, docs/19). All static; used by
## MoveValidator.
##
## A discount (Archimedes, Leonidas, Hammurabi, Imhotep) is "pay 1 fewer
## resource, your choice", and Bilkis buys "any resource from the bank for 1
## coin". Both turn one cost into several: one for each resource that could
## go, Bilkis' with a coin more to the bank. MoveValidator costs each the
## usual way and keeps the cheapest that can be paid (`better()`). With no such
## leader the only variant is the cost itself, so a game without Leaders pays
## exactly as before.
##
## Bilkis is "once per turn": a seat pays for at most one build a turn, so a
## variant per build is once per turn. The recruitment turn counts (L2).


## `cost`, then every way the seat's leaders let it be paid instead.
static func of(player: PlayerState, card: CardData, action: Enums.ActionType,
		cost: CostData) -> Array[CostData]:
	var variants: Array[CostData] = [cost]
	for i in _discounts_for(player, card, action):
		variants = _each_one_fewer(variants, 0, true)
	for effect in player.leader_effects():
		if effect is BankResourceEffect:
			variants.append_array(_each_one_fewer(variants, (effect as BankResourceEffect).price, false))
	return variants


## The better of two plans: one that can be paid, then fewer coins. On a tie
## the first is kept, so the plain cost wins over an equal variant.
static func better(current: CostPlan, other: CostPlan) -> CostPlan:
	if current == null:
		return other
	if other.is_affordable() != current.is_affordable():
		return other if other.is_affordable() else current
	if not current.is_affordable() and other.status != current.status:
		return other if other.status == CostPlan.Status.COINS_SHORT else current
	return other if other.total_coins() < current.total_coins() else current


## Ramses: the seat's leaders build every card of this colour free.
static func builds_colour_free(player: PlayerState, card: CardData) -> bool:
	for effect in player.leader_effects():
		if effect is FreeColourEffect and (effect as FreeColourEffect).color == card.color:
			return true
	return false


## Resources taken off this build by discounts.
static func _discounts_for(player: PlayerState, card: CardData, action: Enums.ActionType) -> int:
	var total := 0
	for effect in player.leader_effects():
		if not (effect is ResourceDiscountEffect):
			continue
		var discount := effect as ResourceDiscountEffect
		if action == Enums.ActionType.BUILD_WONDER_STAGE:
			if discount.target == ResourceDiscountEffect.Target.WONDER_STAGES:
				total += discount.amount
		elif action == Enums.ActionType.BUILD_STRUCTURE and card != null \
				and discount.target == ResourceDiscountEffect.Target.CARDS_OF_COLOUR \
				and discount.color == card.color:
			total += discount.amount
	return total


## Each cost with one unit of one resource taken off -- one result per
## resource type it holds -- and `extra_coins` added to the bank. A cost with
## no resources is kept as it is when `keep_empty`, dropped when not.
static func _each_one_fewer(costs: Array[CostData], extra_coins: int,
		keep_empty: bool) -> Array[CostData]:
	var out: Array[CostData] = []
	for cost in costs:
		if cost.resources.is_empty():
			if keep_empty:
				out.append(cost)
			continue
		for index in cost.resources.size():
			var fewer := CostData.new()
			fewer.coins = cost.coins + extra_coins
			var resources: Array[ResourceAmount] = []
			for other in cost.resources.size():
				var amount := cost.resources[other]
				var count := amount.amount - (1 if other == index else 0)
				if count > 0:
					resources.append(ResourceAmount.new(amount.type, count))
			fewer.resources = resources
			out.append(fewer)
	return out
