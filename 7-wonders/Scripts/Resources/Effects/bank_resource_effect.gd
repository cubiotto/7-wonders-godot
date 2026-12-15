class_name BankResourceEffect
extends CardEffect

## Buy any one resource from the bank instead of a neighbour.
##
##   Bilkis  once per turn, any resource, 1 coin
##
## The recruitment phase counts as a turn (ruling L2, docs/04).

@export var price: int = 1
@export var uses_per_turn: int = 1
