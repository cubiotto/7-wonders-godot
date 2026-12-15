class_name LeaderData
extends Resource

## One leader card (Leaders expansion, docs/19). Immutable at runtime, like
## CardData: shared by every game and every position the AI tries.
##
## A leader is not an Age card. It has no age, no colour, no chains and no
## player counts, and it is never dealt into an age deck: it lives in its own
## folder, `Data/Leaders/`, which DeckBuilder never reads. Its cost is always
## paid in coins.

enum Deck { STANDARD, EXPERT, CITIES }

@export_group("Identity")
@export var id: StringName = &""
@export var title: String = ""
@export var deck: Deck = Deck.STANDARD
@export var art: Texture2D

@export_group("Cost")
## The printed cost in coins. Ignored when `cost_by_age` is set.
@export var cost: int = 0
## The card shows "A": it costs 1 coin in Age I, 2 in Age II, 3 in Age III.
## Only Expert and Cities leaders have it.
@export var cost_by_age: bool = false

@export_group("Effects")
@export var effects: Array[CardEffect] = []


## The cost printed on the card, read for the given age. What a seat pays can
## be lower (Roma, Maecenas) but never below 0; that is Core's to work out.
func printed_cost(age: int) -> int:
	return age if cost_by_age else cost
