class_name PerWonderStageScoreEffect
extends CardEffect

## Coins and/or victory points per built wonder stage.
##
##   Arena           3 coins + 1 VP per stage, own city only
##   Builders Guild  1 VP per stage, own city and both neighbours
##
## Arena's coins are paid when it is played, counting stages built so far.
## Stages built after it score victory points but pay no further coins.

@export var scope: Enums.Scope = Enums.Scope.SELF
@export var coins_per_stage: int = 0
@export var points_per_stage: int = 0
