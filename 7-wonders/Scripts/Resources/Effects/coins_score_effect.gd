class_name CoinsScoreEffect
extends CardEffect

## Victory points at game end per so many coins held.
##
##   Midas  1 VP per 3 coins (on top of the usual 1 per 3)

@export var coins_per_step: int = 3
@export var points_per_step: int = 1
