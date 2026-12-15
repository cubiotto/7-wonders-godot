class_name TradeDiscountEffect
extends CardEffect

## Cuts the price of buying resources from a neighbour from 2 coins to 1.
##
##   East Trading Post   raw materials, right neighbour
##   West Trading Post   raw materials, left neighbour
##   Marketplace         manufactured goods, both neighbours
##   Olympia B stage 1   raw materials, both neighbours
##
## Olympia B does NOT stack with the Trading Posts (rulebook clarification).
## The cost resolver applies the best single discount, never a sum.

enum Family { RAW_MATERIALS, MANUFACTURED_GOODS }

@export var family: Family = Family.RAW_MATERIALS
@export var affects_left: bool = true
@export var affects_right: bool = true

## Price per unit once this discount applies.
@export var discounted_price: int = 1
