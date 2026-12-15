class_name AgeTurnFreeBuildEffect
extends CardEffect

## The card a player builds on one particular turn of every age costs nothing.
## Base game uses this twice, on Olympia Night (side B):
##
##   stage 1  the first turn of each age
##   stage 2  the sixth turn — the card kept from the last two
##
## Turns fixed by the owner's ruling, 2026-09-24 (docs/04). Data only until
## migration session E4 (docs/12, R2).

enum Turn { FIRST, LAST }

@export var turn: Turn = Turn.FIRST
