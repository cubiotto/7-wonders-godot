class_name CoinTriggerEffect
extends CardEffect

## Take coins from the bank each time something happens, from recruitment on.
##
##   Xenophon   2 coins each time you build a yellow card
##   Vitruvius  2 coins each time you build a card free through a chain
##   Nero       2 coins each time you take a military victory token

enum Trigger { BUILD_COLOUR, CHAIN_BUILD, VICTORY_TOKEN }

@export var trigger: Trigger = Trigger.BUILD_COLOUR
## Read only when `trigger` is BUILD_COLOUR.
@export var color: Enums.CardColor = Enums.CardColor.YELLOW
@export var coins: int = 0
