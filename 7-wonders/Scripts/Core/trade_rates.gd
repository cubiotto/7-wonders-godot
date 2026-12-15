class_name TradeRates
extends RefCounted

## What one player pays a neighbour, per resource unit.
##
## Base price is 2 coins per unit, paid to that neighbour rather than the bank.
## Trading Posts, the Marketplace and Olympia B stage 1 cut it to 1.
##
## Discounts do NOT stack. Olympia B stage 1 and a Trading Post covering the
## same side and family give 1 coin, not 0 — so this takes the best single
## price rather than summing reductions.

const BASE_PRICE := 2
const TYPE_COUNT := 7

var _price_left: PackedInt32Array
var _price_right: PackedInt32Array


func _init() -> void:
	_price_left.resize(TYPE_COUNT)
	_price_left.fill(BASE_PRICE)
	_price_right.resize(TYPE_COUNT)
	_price_right.fill(BASE_PRICE)


## Nobody has bought a discount yet: everything costs 2.
static func standard() -> TradeRates:
	return TradeRates.new()


## Reads every TradeDiscountEffect out of a city's built cards and wonder
## stages. Anything that is not a discount is ignored.
static func from_effects(effects: Array[CardEffect]) -> TradeRates:
	var rates := TradeRates.new()
	for effect in effects:
		if effect is TradeDiscountEffect:
			rates.apply(effect as TradeDiscountEffect)
	return rates


func apply(discount: TradeDiscountEffect) -> void:
	var family: Array[Enums.ResourceType] = Enums.RAW_MATERIALS
	if discount.family == TradeDiscountEffect.Family.MANUFACTURED_GOODS:
		family = Enums.MANUFACTURED_GOODS
	for type in family:
		if discount.affects_left:
			_price_left[type] = mini(_price_left[type], discount.discounted_price)
		if discount.affects_right:
			_price_right[type] = mini(_price_right[type], discount.discounted_price)


func price(side: Enums.Neighbour, type: Enums.ResourceType) -> int:
	if side == Enums.Neighbour.LEFT:
		return _price_left[type]
	return _price_right[type]


func has_any_discount() -> bool:
	for type in range(TYPE_COUNT):
		if _price_left[type] != BASE_PRICE or _price_right[type] != BASE_PRICE:
			return true
	return false
