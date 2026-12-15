class_name FreeBuildEffect
extends CardEffect

## Lets the player build a card without paying its cost.
##
##   Halicarnassus A stage 2  from the discard pile, once
##   Halicarnassus B stages   from the discard pile, once per stage built
##
## Timing matters: the discard-pile versions resolve AT THE END OF THE TURN in
## which the stage is built, so cards discarded that same turn — including the
## 6th-turn discard — are eligible. See docs/04.

enum Source { HAND, DISCARD_PILE }

@export var source: Source = Source.HAND

## Halicarnassus fires once per stage built. `Source.HAND` and `once_per_age`
## served the 1st edition's Olympia A and are unused in the 2nd, whose
## Olympia waivers are their own effects.
@export var once_per_age: bool = false
@export var uses: int = 1
