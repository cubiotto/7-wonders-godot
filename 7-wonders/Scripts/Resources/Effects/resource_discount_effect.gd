class_name ResourceDiscountEffect
extends CardEffect

## Pay fewer resources (the player's choice of which) to build something.
##
##   Archimedes  1 fewer for green cards
##   Leonidas    1 fewer for red cards
##   Hammurabi   1 fewer for blue cards
##   Imhotep     1 fewer for each wonder stage
##
## Resources only: a coin cost is untouched.

enum Target { CARDS_OF_COLOUR, WONDER_STAGES }

@export var target: Target = Target.CARDS_OF_COLOUR
## Read only when `target` is CARDS_OF_COLOUR.
@export var color: Enums.CardColor = Enums.CardColor.BROWN
@export var amount: int = 1
