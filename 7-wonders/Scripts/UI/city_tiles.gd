class_name CityTiles
extends Container

## Part of a seat's city as rows of `CardTile`s on the table (PL3b, PL3c).
##
## Since PL3c a seat has two: the **resources** (brown and grey) in a row above
## its board, and **the rest** in rows over the board's art, below its own
## resource badge and above its stage slots -- Board Game Arena's layout, the
## owner's choice. `colours` says which a row holds.
##
## **By colour**, in `Enums.CardColor` order, and in build order within a
## colour. Each tile is as wide as its card's effect (`CardTile.aspect()`), so
## the tiles **flow**: left to right, wrapping to the next row when the next one
## does not fit.
##
## **The size comes from the room.** Tiles are drawn as tall as lets every one
## fit, up to `max_height`; as the city grows they shrink, down to `MIN_HEIGHT`,
## below which the icons stop being readable. Past that, what does not fit is
## **folded**: the last slot becomes a "+N ▸" button, and hovering it (a PC) or
## tapping it (a touchscreen) asks for the whole city, `fold_opened`.
##
## The arithmetic is pure static functions, `fit()` and `slot_rects()`, tested
## without a tree; laying the children out is only applying their answer.
##
## The container itself never takes the pointer: on the board, a tap between
## tiles reaches the board under it, which opens the seat.

signal card_opened(card: CardData)
## The fold was hovered (`by_hover`) or pressed. `from` is the fold button, so
## what opens can sit beside it.
signal fold_opened(from: Control, by_hover: bool)

const MAX_HEIGHT := 48.0
const MIN_HEIGHT := 32.0
const GAP := 4.0
## The fold button's width over its height.
const FOLD_ASPECT := 1.5
## Brown and grey: the resources, which sit above the board.
const RESOURCE_COLOURS: Array[int] = [Enums.CardColor.BROWN, Enums.CardColor.GREY]
const OTHER_COLOURS: Array[int] = [Enums.CardColor.BLUE, Enums.CardColor.YELLOW,
	Enums.CardColor.RED, Enums.CardColor.GREEN, Enums.CardColor.PURPLE]

## The tallest a tile is drawn, however much room there is.
@export var max_height := MAX_HEIGHT
## The colours this row holds, by `Enums.CardColor`; empty holds every colour.
@export var colours: Array[int] = []

var _cards: Array[CardData] = []
var _tiles: Array[CardTile] = []
var _fold := Button.new()
## The fold's words, in a label rather than the button's own text: a button
## asks for its font's height and padding, 42px, and a slot may be 32.
var _fold_label := Label.new()
var _shown := 0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fold_label.theme_type_variation = &"Caption"
	_fold_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fold_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fold_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fold_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fold.add_child(_fold_label)
	_fold.visible = false
	_fold.mouse_entered.connect(_on_fold_wanted.bind(true))
	_fold.pressed.connect(_on_fold_wanted.bind(false))
	add_child(_fold)


## The city to draw: the cards of this row's colours, sorted here. Safe at any
## time.
func show_cards(cards: Array[CardData]) -> void:
	_cards = in_colour_order(cards, colours)
	for tile: CardTile in _tiles:
		remove_child(tile)
		tile.queue_free()
	_tiles.clear()
	for card: CardData in _cards:
		var tile := CardTile.new()
		tile.show_card(card)
		tile.card_chosen.connect(_on_card_chosen)
		add_child(tile)
		_tiles.append(tile)
	move_child(_fold, -1)
	_shown = _cards.size()
	queue_sort()
	update_minimum_size()


func cards() -> Array[CardData]:
	return _cards


func tiles() -> Array[CardTile]:
	return _tiles


## How many tiles are showing; the rest are folded.
func shown_count() -> int:
	return _shown


func is_folded() -> bool:
	return _shown < _cards.size()


func fold_label() -> Label:
	return _fold_label


func fold_button() -> Button:
	return _fold


static func fold_text(hidden: int) -> String:
	return "+%d ▸" % hidden


## Colour by colour, keeping build order within each; only `only`'s colours,
## or every colour when it is empty.
static func in_colour_order(cards: Array[CardData], only: Array[int] = []) -> Array[CardData]:
	var sorted: Array[CardData] = []
	for color: int in Enums.CardColor.values():
		if not only.is_empty() and not only.has(color):
			continue
		for card: CardData in cards:
			if card.color == color:
				sorted.append(card)
	return sorted


## Every card's width over height, in the order drawn.
static func aspects_of(cards: Array[CardData]) -> PackedFloat32Array:
	var aspects := PackedFloat32Array()
	for card: CardData in cards:
		aspects.append(CardTile.aspect_of(card))
	return aspects


## A width at `height` for `aspect`, in whole pixels -- the one measure the
## layout, the fit and the fold's panel all use.
static func width_at(aspect: float, height: float) -> float:
	return floorf(height * aspect)


## Slots of these `widths` at `height`, flowed into rows across `width`: from
## the top left, a gap between, a new row when the next does not fit. A slot
## wider than the row still gets a row of its own.
static func flow(widths: PackedFloat32Array, height: float, width: float) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	var at := Vector2.ZERO
	for slot_width: float in widths:
		if at.x > 0.0 and at.x + slot_width > width:
			at = Vector2(0.0, at.y + height + GAP)
		rects.append(Rect2(at, Vector2(slot_width, height)))
		at.x += slot_width + GAP
	return rects


## Whether `rects` all end inside `space`.
static func fits(rects: Array[Rect2], space: Vector2) -> bool:
	for rect: Rect2 in rects:
		if rect.end.x > space.x + 0.01 or rect.end.y > space.y + 0.01:
			return false
	return true


## Where each slot goes: the first `shown` tiles, then the fold if some are
## hidden. Out of a tree `fit_child_in_rect()` does not take, so this is what
## the tests check (as `CardStack` does).
static func slot_rects(aspects: PackedFloat32Array, shown: int, height: float,
		width: float) -> Array[Rect2]:
	var widths := PackedFloat32Array()
	for index in shown:
		widths.append(width_at(aspects[index], height))
	if shown < aspects.size():
		widths.append(width_at(FOLD_ASPECT, height))
	return flow(widths, height, width)


## The answer for tiles of `aspects` in `space`: [tile height, tiles shown]. The
## largest whole-pixel height from `top` down to `MIN_HEIGHT` at which all fit;
## failing that, `MIN_HEIGHT`, with as many as fit beside the fold.
static func fit(aspects: PackedFloat32Array, space: Vector2, top: float = MAX_HEIGHT) -> Array:
	var count := aspects.size()
	var height := floorf(top)
	while height >= MIN_HEIGHT:
		if fits(slot_rects(aspects, count, height, space.x), space):
			return [height, count]
		height -= 1.0
	var shown := count - 1
	while shown > 0 and not fits(slot_rects(aspects, shown, MIN_HEIGHT, space.x), space):
		shown -= 1
	return [MIN_HEIGHT, maxi(shown, 0)]


## One row at the floor: the fold always has somewhere to be.
func _get_minimum_size() -> Vector2:
	return Vector2(0, MIN_HEIGHT) if not _cards.is_empty() else Vector2.ZERO


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_lay_out()


func _lay_out() -> void:
	var aspects := aspects_of(_cards)
	var answer := fit(aspects, size, max_height)
	_shown = answer[1]
	var rects := slot_rects(aspects, _shown, answer[0], size.x)
	for index in _tiles.size():
		_tiles[index].visible = index < _shown
		if index < _shown:
			fit_child_in_rect(_tiles[index], rects[index])
	_fold.visible = is_folded()
	if _fold.visible:
		_fold_label.text = fold_text(_cards.size() - _shown)
		_fold.tooltip_text = "%d more -- the whole city" % (_cards.size() - _shown)
		fit_child_in_rect(_fold, rects[_shown])


func _on_card_chosen(card: CardData) -> void:
	card_opened.emit(card)


func _on_fold_wanted(by_hover: bool) -> void:
	fold_opened.emit(_fold, by_hover)


## Where `card` is to be seen: its tile, or the fold when it is folded away;
## null when it is not in this row. PL4 flies a card to it.
func tile_for(card: CardData) -> Control:
	for index in _tiles.size():
		if _tiles[index].card() == card:
			return _tiles[index] if index < _shown else _fold
	return null
