class_name ColourSetScoreEffect
extends CardEffect

## Victory points at game end per complete set of Age cards of these colours.
##
##   Justinian  3 VP per set of blue + red + green
##   Plato      7 VP per set of all seven colours
##
## Leaders are not coloured cards and never complete a set (ruling L1, docs/04).

@export var colors: Array[Enums.CardColor] = []
@export var points_per_set: int = 0
