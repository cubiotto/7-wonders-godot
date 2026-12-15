class_name CompleteWonderScoreEffect
extends CardEffect

## Victory points only if every stage of the owner's wonder is built.
## Base game uses this once: the Decorators Guild, 7 VP.
##
## "Every stage" is `WonderData.stage_count()`, so it means 2, 3 or 4 stages
## depending on the board. Data only until migration session E4 (docs/12, R4).

@export var points: int = 7
