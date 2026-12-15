class_name PerCardScoreEffect
extends CardEffect

## Coins and/or victory points counted per card of given colours.
##
## Carries most of the conditional scoring in the base game:
##   Vineyard      1 coin per brown, self + neighbours, paid on build
##   Bazar         2 coins per grey,  self + neighbours, paid on build
##   Haven         1 coin + 1 VP per brown, self
##   Lighthouse    1 coin + 1 VP per yellow, self
##   Chamber of C. 2 coins + 2 VP per grey, self
##   Workers Guild       1 VP per brown,  neighbours
##   Craftsmens Guild    1 VP per grey,   neighbours
##   Magistrates Guild   1 VP per blue,   neighbours
##   Philosophers Guild  1 VP per green,  neighbours
##   Spies Guild         1 VP per red,    neighbours
##   Traders Guild       1 VP per yellow, neighbours
##   Shipowners Guild    1 VP per brown/grey/purple, self
##
## Coins are taken the moment the card is played; victory points are counted at
## the end of the game. A card may do both, with different rates.

@export var colors: Array[Enums.CardColor] = []
@export var scope: Enums.Scope = Enums.Scope.SELF

@export var coins_per_card: int = 0
@export var points_per_card: int = 0
