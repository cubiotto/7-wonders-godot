class_name ProductionPool
extends RefCounted

## Everything one city can put on the table during a single turn.
##
## Two flavours, because they are not the same set:
##
##   for_own_use()  everything the owner may use
##   for_sale()     only what a neighbour is allowed to buy
##
## The difference is real. Yellow commercial cards and the Alexandria wonder
## stages produce resources reserved to their owner (ProduceEffect.sellable).
##
## Production is never consumed. A pool describes what is *available*, and
## selling a resource does not stop the owner using it the same turn, so the
## buyer and the seller each build their own pool from the same cards.

const TYPE_COUNT := 7
## A board that produces nothing (Roma). Passed where a board resource goes.
const NO_RESOURCE := -1

## Units available per Enums.ResourceType. Always TYPE_COUNT long.
var fixed: PackedInt32Array

## Cards that produce ONE of several resources, chosen fresh each turn.
## Each entry contributes exactly one of its `resources` options.
var choices: Array[ProduceEffect] = []


func _init() -> void:
	fixed.resize(TYPE_COUNT)


static func empty() -> ProductionPool:
	return ProductionPool.new()


## Everything the owner of this city may use, including the board resource.
static func for_own_use(board_resource: int,
		effects: Array[CardEffect]) -> ProductionPool:
	return _build(board_resource, effects, false)


## Only the part a neighbour may buy. The wonder board's printed resource is
## always for sale; some card and wonder-stage production is not.
static func for_sale(board_resource: int,
		effects: Array[CardEffect]) -> ProductionPool:
	return _build(board_resource, effects, true)


static func _build(board_resource: int, effects: Array[CardEffect],
		sellable_only: bool) -> ProductionPool:
	var pool := ProductionPool.new()
	if board_resource != NO_RESOURCE:   # Roma produces nothing (Leaders, LD5d)
		pool.fixed[board_resource] += 1
	for effect in effects:
		if not (effect is ProduceEffect):
			continue
		var produce := effect as ProduceEffect
		if sellable_only and not produce.sellable:
			continue
		if produce.mode == ProduceEffect.Mode.CHOICE:
			pool.choices.append(produce)
		else:
			# FIXED and ALL both mean "every listed entry, every turn".
			for entry in produce.resources:
				pool.fixed[entry.type] += entry.amount
	return pool


## Total units of everything, ignoring choices. Diagnostics only — never use
## this to decide affordability, that is CostResolver's job.
func fixed_total() -> int:
	var total := 0
	for units in fixed:
		total += units
	return total
