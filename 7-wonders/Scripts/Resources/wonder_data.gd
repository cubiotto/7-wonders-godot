class_name WonderData
extends Resource

## One side of one wonder board.
##
## `stages` has 2, 3 or 4 entries — Rhodes B has 2, Giza B has 4, the rest have
## 3. Anything that assumes 3 is a bug.

@export_group("Identity")
@export var id: StringName = &""
## Asset spelling, e.g. "Rhodos". Keeps art paths and ids from drifting apart.
@export var asset_name: String = ""
## English rulebook name, e.g. "Colossus of Rhodes". This is what players see.
@export var city_name: String = ""
@export var side: Enums.WonderSide = Enums.WonderSide.A
@export var art: Texture2D

@export_group("Production")
## Printed on the board. The rulebook is explicit that board production is NOT
## card production — guild and commercial scoring depend on the distinction.
@export var starting_resource: Enums.ResourceType = Enums.ResourceType.CLAY
## False for a board that produces nothing (Roma, Leaders expansion), when
## `starting_resource` is to be ignored. Not read by Core yet: LD4 (docs/19).
@export var produces_resource: bool = true

@export_group("Board effects")
## What the board itself does from the start, before any stage is built:
## Roma's leader costs. Empty on every base-game board. Not read by Core yet.
@export var board_effects: Array[CardEffect] = []

@export_group("Stages")
@export var stages: Array[WonderStage] = []


func stage_count() -> int:
	return stages.size()
