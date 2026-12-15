class_name TileRegions
extends Resource

## Where each card's tile is cut from its face (PL3c): the effect's icons, as
## measured from the art by `Tools/build_tile_regions.gd`. Generated -- edit the
## tool, not `Data/Cards/tile_regions.tres`.
##
## Data only, like everything in `Scripts/Resources/`: it knows nothing of how a
## tile is drawn, so a card it never measured is an empty rect, and the UI
## (`CardTile.region_of()`) decides what to show instead.

## card id (StringName) -> Rect2 inside the card's 300x465 face.
@export var regions: Dictionary = {}


## The region for `card`, or an empty `Rect2` if it was never measured.
func region_of(card: CardData) -> Rect2:
	if card == null:
		return Rect2()
	return regions.get(card.id, Rect2())
