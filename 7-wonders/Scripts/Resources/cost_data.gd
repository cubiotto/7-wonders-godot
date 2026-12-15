class_name CostData
extends Resource

## What it takes to build a card or a wonder stage.
## Coins here are paid to the BANK. Coins paid to a neighbour for resources are
## worked out at build time by the cost resolver, not stored here.

@export var coins: int = 0
@export var resources: Array[ResourceAmount] = []


func is_free() -> bool:
	return coins == 0 and resources.is_empty()


## Total resource units, ignoring which ones. Useful for sorting and for AI
## heuristics; never use it to decide affordability.
func resource_count() -> int:
	var total := 0
	for entry in resources:
		total += entry.amount
	return total
