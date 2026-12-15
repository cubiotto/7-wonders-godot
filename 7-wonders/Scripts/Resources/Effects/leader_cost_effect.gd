class_name LeaderCostEffect
extends CardEffect

## Changes what recruiting a leader costs.
##
##   Maecenas         every later leader is free
##   Roma Day (board) every leader is free
##   Roma Night       own leaders 2 coins less, neighbours' 1 coin less
##
## A cost never goes below 0 (owner's ruling, 2026-10-31, docs/04).

@export var is_free: bool = false
@export var own_discount: int = 0
## Taken off what each NEIGHBOUR of this seat pays for their leaders.
@export var neighbour_discount: int = 0
