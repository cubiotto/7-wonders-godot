class_name PaymentFrontier
extends RefCounted

## Every way worth offering to pay for one cost, for the player who chooses
## whom to buy from (session PL2b). `CostResolver.every_plan()` is the way in;
## this is its search, in a file of its own to keep that one short.
##
## ## What counts as a different way
##
## A purchase moves only coins: the resources are used, not handed over. So
## two ways that pay each neighbour the same are the same way, whatever they
## buy, and a way is a split of coins -- so much to the left, so much to the
## right. Of those, a way is offered unless another pays **no more to either
## neighbour and less to one**: paying more for nothing is never a choice
## worth a button. What is left runs from "as much as possible from the left"
## to "as much as possible from the right", every split between included --
## the owner's choice, 2026-09-24. The cheapest way is always among them, since
## nothing pays less to both.
##
## A way is `{left: coins, right: coins, buys: {"side:type": units}, sig}`,
## `sig` a fixed spelling of `buys` so that two ways of one split always keep
## the same one of them, whatever order the search met them in.

const TYPE_COUNT := 7
## As in `CostResolver`: the player's own production, which is free.
const OWN := -1

var _left: ProductionPool
var _right: ProductionPool
var _rates: TradeRates
var _bundles: Array[ProduceEffect]
var _bundle_sides: Array[int]
var _memo: Dictionary = {}


func _init(left: ProductionPool, right: ProductionPool, rates: TradeRates,
		bundles: Array[ProduceEffect], bundle_sides: Array[int]) -> void:
	_left = left
	_right = right
	_rates = rates
	_bundles = bundles
	_bundle_sides = bundle_sides


## Every way to cover `need` -- what is left after own fixed production --
## none beaten on both sides by another, **most to the left first**. Empty
## when nobody in reach makes enough.
func ways(need: PackedInt32Array) -> Array[Dictionary]:
	var found := _from(0, need).duplicate()
	found.reverse()
	return found


## The ways to cover `need` with the either-or cards from `index` on, then
## neighbours' fixed production. Pruned, least to the left first.
func _from(index: int, need: PackedInt32Array) -> Array[Dictionary]:
	if _is_satisfied(need):
		var none_left: Array[Dictionary] = [_way(0, 0, {})]
		return none_left
	if index >= _bundles.size():
		return _leaf(need)
	var key := "%d:%s" % [index, need]
	if _memo.has(key):
		return _memo[key]

	# The card's output left unused, then each of its options that helps.
	var found: Array[Dictionary] = []
	found.append_array(_from(index + 1, need))
	var effect := _bundles[index]
	var side := _bundle_sides[index]
	for entry in effect.resources:
		if need[entry.type] <= 0:
			continue
		var take := mini(entry.amount, need[entry.type])
		var reduced := need.duplicate()
		reduced[entry.type] -= take
		for rest in _from(index + 1, reduced):
			found.append(rest if side == OWN else _plus(rest, side, entry.type, take))
	var frontier := _prune(found)
	_memo[key] = frontier
	return frontier


## What is still needed, bought from the neighbours' fixed production. Unlike
## `CostResolver._leaf()`, every split of each resource between the two
## sides, not only the cheaper side first.
func _leaf(need: PackedInt32Array) -> Array[Dictionary]:
	var found: Array[Dictionary] = [_way(0, 0, {})]
	for type in range(TYPE_COUNT):
		var units := need[type]
		if units <= 0:
			continue
		var most_left := mini(units, _left.fixed[type])
		var least_left := maxi(0, units - _right.fixed[type])
		if least_left > most_left:
			var unreachable: Array[Dictionary] = []
			return unreachable
		var next: Array[Dictionary] = []
		for way in found:
			for from_left in range(least_left, most_left + 1):
				var split := way
				if from_left > 0:
					split = _plus(split, Enums.Neighbour.LEFT, type, from_left)
				if units - from_left > 0:
					split = _plus(split, Enums.Neighbour.RIGHT, type, units - from_left)
				next.append(split)
		found = _prune(next)
	return found


## `way` with `units` of `type` more bought from `side`. A new way: ways are
## shared between memo entries, so none is ever changed.
func _plus(way: Dictionary, side: int, type: int, units: int) -> Dictionary:
	var buys: Dictionary = (way["buys"] as Dictionary).duplicate()
	var key := "%d:%d" % [side, type]
	buys[key] = int(buys.get(key, 0)) + units
	var cost := units * _rates.price(side, type)
	if side == Enums.Neighbour.LEFT:
		return _way(int(way["left"]) + cost, int(way["right"]), buys)
	return _way(int(way["left"]), int(way["right"]) + cost, buys)


func _way(left: int, right: int, buys: Dictionary) -> Dictionary:
	var keys := buys.keys()
	keys.sort()
	var parts := PackedStringArray()
	for key: String in keys:
		parts.append("%s=%d" % [key, int(buys[key])])
	return {"left": left, "right": right, "buys": buys, "sig": ",".join(parts)}


## Drops every way another beats on both sides, and all but one way of each
## split. Least to the left first.
func _prune(list: Array[Dictionary]) -> Array[Dictionary]:
	var sorted := list.duplicate()
	sorted.sort_custom(_before)
	var kept: Array[Dictionary] = []
	for way: Dictionary in sorted:
		# Sorted by left, then right: a way is beaten exactly when an earlier
		# one already pays the right no more than it does.
		if kept.is_empty() or int(way["right"]) < int(kept.back()["right"]):
			kept.append(way)
	return kept


static func _before(a: Dictionary, b: Dictionary) -> bool:
	if int(a["left"]) != int(b["left"]):
		return int(a["left"]) < int(b["left"])
	if int(a["right"]) != int(b["right"]):
		return int(a["right"]) < int(b["right"])
	return String(a["sig"]) < String(b["sig"])


func _is_satisfied(need: PackedInt32Array) -> bool:
	for units in need:
		if units > 0:
			return false
	return true
