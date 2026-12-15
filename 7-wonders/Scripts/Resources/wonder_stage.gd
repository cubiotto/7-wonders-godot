class_name WonderStage
extends Resource

## One stage of a wonder board. Stages are built strictly in order, left to
## right, and each only once per game.

@export var cost: CostData
@export var effects: Array[CardEffect] = []
