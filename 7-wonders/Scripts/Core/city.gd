class_name City
extends RefCounted

## The structures one seat has built. Cards only.
##
## The wonder board is not a structure and its stages are not cards -- the
## rulebook is explicit that board production "is not considered to be cards",
## and guild and commercial scoring depend on the distinction. `PlayerState`
## owns both this and the `WonderProgress`, and combines them.
##
## Cards are never removed from a city, so the derived values below are
## maintained as cards arrive rather than invalidated and recomputed.

const COLOR_COUNT := 7

## Build order. Shared CardData -- never mutate the cards themselves.
var structures: Array[CardData] = []

var _ids: Dictionary = {}
var _effects: Array[CardEffect] = []
var _color_counts: PackedInt32Array


func _init() -> void:
	_color_counts.resize(COLOR_COUNT)


func add(card: CardData) -> void:
	structures.append(card)
	_ids[card.id] = true
	_effects.append_array(card.effects)
	_color_counts[card.color] += 1


func size() -> int:
	return structures.size()


## The no-duplicates rule: never two structures with the same name in one city.
func has_structure(id: StringName) -> bool:
	return _ids.has(id)


func count_of_color(color: Enums.CardColor) -> int:
	return _color_counts[color]


## Every effect of every built card, flattened.
##
## Returns the live cache, not a copy, because this is read once per seat per
## turn to build production pools and trade rates. **Read it, never mutate it.**
func card_effects() -> Array[CardEffect]:
	return _effects


## Does this city already hold a card that makes `card` free to build?
##
## A chain waives the cost, not the legality -- a chained card that would
## duplicate an existing structure is still illegal, and that is checked
## separately.
func has_chain_to(card: CardData) -> bool:
	for id in card.chain_from:
		if _ids.has(id):
			return true
	return false


## Shields printed on built cards. Wonder stages grant shields too (Rhodes),
## so this is deliberately not the seat's total -- `PlayerState` adds those.
func card_shields() -> int:
	var total := 0
	for effect in _effects:
		if effect is ShieldEffect:
			total += (effect as ShieldEffect).shields
	return total


## A copy that can be played forward without touching this one. The CardData
## references are shared on purpose: they are immutable and shared by every
## game already, so copying them would be waste.
func clone() -> City:
	var copy := City.new()
	copy.structures = structures.duplicate()
	copy._ids = _ids.duplicate()
	copy._effects = _effects.duplicate()
	copy._color_counts = _color_counts.duplicate()
	return copy
