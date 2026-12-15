class_name ScienceEffect
extends CardEffect

## A scientific symbol.
##
## When `wildcard` is true the symbol is chosen AT THE END OF THE GAME to
## maximise the score, not when the card is played. Babylon's wonder stages and
## the Scientists' Guild are the base-game wildcards. Scoring must brute-force
## every combination — see docs/04.

@export var symbol: Enums.ScienceSymbol = Enums.ScienceSymbol.TABLET
@export var wildcard: bool = false
