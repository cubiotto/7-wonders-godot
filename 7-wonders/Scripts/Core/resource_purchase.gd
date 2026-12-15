class_name ResourcePurchase
extends RefCounted

## One line of a trade: "2 Stone from the left neighbour, 1 coin each".
##
## Kept as a record rather than a bare total so the controller can animate the
## coins moving to the right seat and the log can say what was bought.

var side: Enums.Neighbour = Enums.Neighbour.LEFT
var type: Enums.ResourceType = Enums.ResourceType.CLAY
var units: int = 0
var unit_price: int = 0


func _init(p_side: Enums.Neighbour = Enums.Neighbour.LEFT,
		p_type: Enums.ResourceType = Enums.ResourceType.CLAY,
		p_units: int = 0, p_unit_price: int = 0) -> void:
	side = p_side
	type = p_type
	units = p_units
	unit_price = p_unit_price


func total() -> int:
	return units * unit_price
