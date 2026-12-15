class_name BuryLeaderEffect
extends CardEffect

## Turn one of your recruited leaders face down on the board. Its effect ends,
## and at game end it scores its printed cost times `cost_multiplier`. A leader
## whose cost depends on the age scores `points_for_age_cost` instead.
##
##   Abu Simbel Day stage 3, Night stages 1 and 2
##
## The stage cannot be built with no recruited leader to bury; the printed
## cost counts, not what was paid (owner's rulings, 2026-10-31, docs/04).

@export var cost_multiplier: int = 2
@export var points_for_age_cost: int = 6
