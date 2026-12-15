class_name CoinEffect
extends CardEffect

## Coins taken from the bank the moment the card or wonder stage is built.
##
## Remember the coin-timing rule: money gained during a turn cannot be spent
## until the next turn. The turn resolver enforces that, not this resource.

@export var coins: int = 1
