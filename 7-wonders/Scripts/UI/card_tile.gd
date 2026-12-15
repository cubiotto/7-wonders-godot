class_name CardTile
extends Button

## One built card on the table, as a tile of its effect (PL3b, the owner's
## idea from Board Game Arena).
##
## **The tile is cut from the card's own face.** Every 2nd edition card prints
## its effect in one band under its name -- the resources it makes, its points,
## its shields, its science symbol, its coins -- with its chain symbols at the
## right. `BAND` is that band on the 300x465 faces, checked on a sheet of all
## 80. No new art: an `AtlasTexture` shows that part of the face.
##
## **Since PL3c a tile is only the effect**, cut tight around its icons as
## Board Game Arena's are -- one icon a small square, a Caravansery a long
## strip, the chain symbols left out. Each card's cut is measured from its
## art by `Tools/build_tile_regions.gd` into `Data/Cards/tile_regions.tres`,
## and a tile is as wide as its cut: `aspect()`.
##
## **Hover previews, a tap opens.** Hovering (a PC) shows the whole card with
## its effect in words, as the tooltip; a tap asks for the large card view,
## `card_chosen`. A touchscreen has no hover, so the tap is the path that
## always works (decided with the owner 2026-09-22).
##
## Built in code, not from a scene: it is a button and one picture.

signal card_chosen(card: CardData)

## The effect band on the card faces: under the name banner, above the Greek
## key border that separates it from the picture.
const BAND := Rect2(0, 31, 300, 79)
## How tall every tile's cut is, in the face's pixels -- one height for all, so
## every tile shows its icons at one scale. The tallest effect is 76.
const CUT_HEIGHT := 78.0

## The preview: the card at 40% of its file, beside its words -- small, for a
## glance (the owner found 60% too big for three lines, 2026-09-25).
const PREVIEW_ART_SIZE := Vector2(120, 186)
const PREVIEW_TEXT_WIDTH := 240.0

const REGIONS_PATH := "res://Data/Cards/tile_regions.tres"
## Loaded on first use rather than preloaded: its script names `CardTile`.
static var _regions: TileRegions = null

var _card: CardData = null
var _art := TextureRect.new()


func _init() -> void:
	theme_type_variation = &"ArtButton"
	_art.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(_art)
	pressed.connect(_on_pressed)


func show_card(card: CardData) -> void:
	_card = card
	_art.texture = tile_texture(card)
	# A tooltip shows only when there is text; the words are the preview's.
	tooltip_text = card.title if card != null else ""


func card() -> CardData:
	return _card


## Width over height of `card`'s tile: its measured cut.
static func aspect_of(card: CardData) -> float:
	var region := region_of(card)
	return region.size.x / region.size.y


func aspect() -> float:
	return aspect_of(_card)


## Where `card`'s tile is cut from its face; the whole band if unmeasured.
static func region_of(card: CardData) -> Rect2:
	if _regions == null:
		_regions = load(REGIONS_PATH) as TileRegions
	var region := _regions.region_of(card) if _regions != null else Rect2()
	return region if region.has_area() else BAND


## `card`'s tile, as a texture of its own -- that part of its face, not a copy.
static func tile_texture(card: CardData) -> AtlasTexture:
	if card == null or card.art == null:
		return null
	var tile := AtlasTexture.new()
	tile.atlas = card.art
	tile.region = region_of(card)
	tile.filter_clip = true
	return tile


## The preview's words: the name, what it does, what it cost.
static func preview_lines(card: CardData) -> PackedStringArray:
	var lines := PackedStringArray([card.title])
	lines.append_array(DisplayNames.effect_lines(card.effects))
	lines.append("Cost: " + CardView.cost_text(card.cost))
	return lines


## The hover preview (a PC): the card, and its words beside it.
func _make_custom_tooltip(_for_text: String) -> Object:
	if _card == null:
		return null
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 12)
	var art := TextureRect.new()
	art.texture = _card.art
	art.custom_minimum_size = PREVIEW_ART_SIZE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(art)
	var words := VBoxContainer.new()
	words.custom_minimum_size = Vector2(PREVIEW_TEXT_WIDTH, 0)
	var lines := preview_lines(_card)
	for index in lines.size():
		var label := Label.new()
		label.text = lines[index]
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		# Its width given, not left to the popup: a wrapping label is first laid out
		# 1px wide, a letter a line, and the tooltip grew to that -- 528x1290 for
		# the Barracks, measured on 4.7.2. Given its width it wraps where it should.
		label.custom_minimum_size = Vector2(PREVIEW_TEXT_WIDTH, 0)
		label.theme_type_variation = &"Heading" if index == 0 else &""
		words.add_child(label)
	row.add_child(words)
	return row


func _on_pressed() -> void:
	card_chosen.emit(_card)
