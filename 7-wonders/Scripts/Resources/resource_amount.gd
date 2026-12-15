class_name ResourceAmount
extends Resource

## A quantity of one resource, e.g. 3 Stone.

@export var type: Enums.ResourceType = Enums.ResourceType.CLAY
@export var amount: int = 1


func _init(p_type: Enums.ResourceType = Enums.ResourceType.CLAY, p_amount: int = 1) -> void:
	type = p_type
	amount = p_amount
