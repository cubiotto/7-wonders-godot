class_name FreeColourEffect
extends CardEffect

## Build every card of one colour without paying its cost.
##
##   Ramses  every purple card
##
## Unlike Olympia Day's FirstOfColourFreeEffect, this has no "first" limit.

@export var color: Enums.CardColor = Enums.CardColor.PURPLE
