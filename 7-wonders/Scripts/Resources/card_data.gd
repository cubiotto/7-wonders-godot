class_name CardData
extends Resource

## One card definition. Immutable at runtime — never mutate a CardData, it is
## shared by every game. Per-game state lives in Scripts/Core/.

@export_group("Identity")
@export var id: StringName = &""
@export var title: String = ""
@export var age: int = 1
@export var color: Enums.CardColor = Enums.CardColor.BROWN
@export var art: Texture2D

@export_group("Cost")
@export var cost: CostData

@export_group("Chains")
## Cards that make this one free to build. Usually one; Forum accepts either
## Trading Post, which is why this is an array.
@export var chain_from: Array[StringName] = []
## Cards this one unlocks. Derived from chain_from across the set; kept for
## UI hinting so the hand can show "this unlocks X".
@export var chains_to: Array[StringName] = []

@export_group("Deck building")
## Player counts at which one more copy enters the deck. [3, 5] means one copy
## from 3 players and a second from 5 players on.
@export var copies_at_player_counts: Array[int] = []

@export_group("Effects")
@export var effects: Array[CardEffect] = []


## How many copies of this card belong in a deck for the given player count.
func copies_for(player_count: int) -> int:
	var copies := 0
	for threshold in copies_at_player_counts:
		if player_count >= threshold:
			copies += 1
	return copies
