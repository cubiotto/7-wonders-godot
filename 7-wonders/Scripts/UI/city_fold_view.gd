class_name CityFoldView
extends Control

## A whole city's tiles, opened from a seat's "+N ▸" when they do not all fit
## under its board (PL3b).
##
## It opens **beside the fold button**, so the pointer can move straight into
## it, and closes the way a hover panel should on either kind of screen:
##
##   * opened by hovering (a PC), it closes when the pointer leaves both the
##     panel and the button;
##   * any press outside the panel closes it -- the only way on a touchscreen,
##     where nothing hovers. A press on the button itself is not "outside".
##
## The root covers the screen and draws nothing, to see those presses and
## movements; the panel takes its own. Each tile in it previews on hover and
## opens on a tap, as on the table.

signal card_opened(card: CardData)

## The tiles in here are full size and every one shows: no fold in a fold.
const TILE_HEIGHT := CityTiles.MAX_HEIGHT
## How wide the panel's rows are; the tiles flow into as many rows as they need.
const WIDTH := 640.0
## How far the pointer may stray from the button before a hover-opened panel
## closes -- the gap between the button and the panel, and a little.
const HOVER_SLACK := 12.0
const EDGE := 8.0

@onready var _panel: PanelContainer = %Panel
@onready var _title: Label = %Title
@onready var _tiles: CityTiles = %Tiles

var _anchor := Rect2()
var _hovering := false


func _ready() -> void:
	_tiles.card_opened.connect(_on_card_opened)


## Opens beside `from` -- the fold button, whose rect is kept -- on the city of
## `snapshot`. `by_hover`: opened by the pointer arriving, so it closes when
## the pointer leaves. Safe before the node is ready.
func open(snapshot: SeatSnapshot, from: Control, by_hover: bool = false) -> void:
	_anchor = from.get_global_rect() if from != null else Rect2()
	_hovering = by_hover
	visible = true
	if _tiles == null:
		return
	_title.text = "%s -- %s" % [snapshot.display_name(),
		DisplayNames.count_text(snapshot.card_count(), "card", "cards")]
	_tiles.show_cards(snapshot.structures)
	_tiles.custom_minimum_size = size_for(CityTiles.aspects_of(_tiles.cards()))
	_place.call_deferred()


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


func tiles() -> CityTiles:
	return _tiles


## Room for every tile at full size, flowed across `WIDTH`: as wide as the
## widest row, as tall as the rows. The fit then never folds in here.
static func size_for(aspects: PackedFloat32Array) -> Vector2:
	var rects := CityTiles.slot_rects(aspects, aspects.size(), TILE_HEIGHT, WIDTH)
	var extent := Vector2(0, TILE_HEIGHT)
	for rect: Rect2 in rects:
		extent = extent.max(rect.end)
	return extent


## Where the panel goes for a button at `anchor` on a screen of `screen`:
## below the button, its left edge at the button's, pushed back inside the
## screen; above the button when there is no room below.
static func place_beside(anchor: Rect2, panel_size: Vector2, screen: Vector2) -> Vector2:
	var at := Vector2(anchor.position.x, anchor.end.y)
	if at.y + panel_size.y > screen.y - EDGE:
		at.y = anchor.position.y - panel_size.y
	at.x = clampf(at.x, EDGE, maxf(EDGE, screen.x - panel_size.x - EDGE))
	at.y = clampf(at.y, EDGE, maxf(EDGE, screen.y - panel_size.y - EDGE))
	return at


## Whether a pointer at `point` keeps a hover-opened panel open.
func is_near(point: Vector2) -> bool:
	return _panel.get_global_rect().has_point(point) \
		or _anchor.grow(HOVER_SLACK).has_point(point)


func _place() -> void:
	_panel.reset_size()
	_panel.global_position = place_beside(_anchor, _panel.get_combined_minimum_size(), size)


## Reaches the root only where the panel is not: the panel stops its own.
func _gui_input(event: InputEvent) -> void:
	var press := event as InputEventMouseButton
	if press != null and press.pressed:
		if not _anchor.has_point(press.global_position):
			close()
		accept_event()
		return
	var motion := event as InputEventMouseMotion
	if motion != null and _hovering and not is_near(motion.global_position):
		close()


func _on_card_opened(card: CardData) -> void:
	card_opened.emit(card)
