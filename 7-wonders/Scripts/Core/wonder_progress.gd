class_name WonderProgress
extends RefCounted

## How far one seat has got through its wonder board.
##
## Stages are built strictly left to right and each only once per game.
## Stage count is 2, 3 or 4 depending on the board -- Rhodes B has 2, Giza B
## has 4. Anything that assumes 3 is a bug.
##
## Building the wonder is optional and is not tied to an age: a player may
## build several stages in one age, or their first in Age III.

var data: WonderData
var built_count: int = 0


func _init(p_data: WonderData = null) -> void:
	data = p_data


func stage_count() -> int:
	return data.stages.size() if data != null else 0


func is_complete() -> bool:
	return built_count >= stage_count()


## The stage that would be built next, or null if the wonder is finished.
func next_stage() -> WonderStage:
	if is_complete():
		return null
	return data.stages[built_count]


## Advances one stage and returns what was built, or null if there was
## nothing left. Legality is the caller's job; this just refuses to overrun.
func build_next() -> WonderStage:
	var stage := next_stage()
	if stage == null:
		return null
	built_count += 1
	return stage


func built_stages() -> Array[WonderStage]:
	var stages: Array[WonderStage] = []
	for index in range(built_count):
		stages.append(data.stages[index])
	return stages


## Effects of the stages built so far. Unbuilt stages do nothing.
func built_effects() -> Array[CardEffect]:
	var effects: Array[CardEffect] = []
	for index in range(built_count):
		effects.append_array(data.stages[index].effects)
	return effects


func clone() -> WonderProgress:
	var copy := WonderProgress.new(data)
	copy.built_count = built_count
	return copy
