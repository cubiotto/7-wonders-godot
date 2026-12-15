class_name ProduceEffect
extends CardEffect

## Resource production. Covers every shape the base game uses.
##
##   FIXED   "Produces 1 wood."          resources = [WOOD x1]
##           "Produces 2 stones."        resources = [STONE x2]
##   CHOICE  "Produces 1 stone or 1 wood."  one of them, chosen each turn
##   ALL     produces every listed entry, every turn

enum Mode { FIXED, CHOICE, ALL }

@export var mode: Mode = Mode.FIXED
@export var resources: Array[ResourceAmount] = []

## Yellow cards and some wonder stages produce resources that neighbours may
## NOT buy. The rulebook reserves those to their owner.
@export var sellable: bool = true
