class_name WonderBoardView
extends VBoxContainer

## A seat's wonder board: its art, as large as its slot allows, and a marker
## for each stage showing how far the wonder has been built.
##
## **The art is the information.** The board prints the city's name, the
## resource it produces, and each stage's cost and effect in slots along its
## bottom edge, so the words that used to sit around it -- the name, the side,
## "Produces" -- have moved to `WonderDetailView`, one tap away. The whole
## board is the tap target: `wonder_chosen`, which the seat passes up.
##
## The built markers sit in a row under the art, not over each printed slot.
## Tucking a marker under its slot, as the physical game tucks a card, would
## need the slots evenly spread on every board, and they are not: Rhodes B's
## two slots take the left two-thirds, Giza B's four the whole width, the
## three-stage boards even thirds. Checked on the art, 2026-09-23.
##
## Told a `WonderData` and a count, never a `WonderProgress`. The count is what
## it needs, and taking the plain number keeps a live piece of Core state out
## of a scene script's hands.
##
## **Stage count is 2, 3 or 4 and must never be assumed.** Rhodes B has two,
## Giza B has four, the other eleven have three. The markers are built from
## `stage_count()` at display time for exactly that reason.

signal wonder_chosen(wonder: WonderData)

## Stage marks are theme icons (session W): a check for built, a ring for
## not yet. The words are each mark's tooltip.
const BUILT_ICON := &"stage_built"
const UNBUILT_ICON := &"stage_open"

## The boards are 1000 wide and 480-485 tall. Used until a board is shown;
## after that the board's own texture sets the shape.
const DEFAULT_RATIO := 1000.0 / 482.0

## The touch floor, at a board's shape: 48 tall.
const MIN_SIZE := Vector2(100, 48)

## The part of the art things may be laid over (PL3c: the city's tiles), as
## shares of it: **right of the board's own resource badge**, which hangs
## from the top left to about a quarter of the way down, and under the name
## plate at the top right; above the stage slots along the bottom. Measured on
## all 14 boards (1000x480-485): the badge ends at 0.16 across, the plate at
## 0.075 down, the slots start at 0.77. Below the badge was tried first and
## crowded it (the owner, 2026-09-25).
const OVERLAY_LEFT := 0.19
const OVERLAY_TOP := 0.09
const OVERLAY_RIGHT := 0.02
const OVERLAY_BOTTOM := 0.26

@onready var _frame: AspectRatioContainer = %Frame
@onready var _tap: Button = %Tap
@onready var _art: TextureRect = %Art
@onready var _stages: HBoxContainer = %Stages
@onready var _overlay: MarginContainer = %Overlay

var _wonder: WonderData = null
var _built := 0


func _ready() -> void:
	_tap.pressed.connect(_on_tap_pressed)
	_refresh()


## A `built_count` past either end is harmless: the row is always exactly
## `stage_count()` long, so the worst it can do is mark every stage or none.
func show_wonder(wonder: WonderData, built_count: int) -> void:
	_wonder = wonder
	_built = built_count
	_refresh()


func wonder() -> WonderData:
	return _wonder


func built_count() -> int:
	return _built


static func side_text(side: Enums.WonderSide) -> String:
	return "A" if side == Enums.WonderSide.A else "B"


static func stage_icon(built: bool) -> StringName:
	return BUILT_ICON if built else UNBUILT_ICON


static func stage_text(built: bool) -> String:
	return "Built" if built else "Not built"


## Width over height of a board's art, or the usual shape when there is none.
static func ratio_of(wonder: WonderData) -> float:
	if wonder == null or wonder.art == null or wonder.art.get_height() == 0:
		return DEFAULT_RATIO
	return float(wonder.art.get_width()) / float(wonder.art.get_height())


func _refresh() -> void:
	# See CardView._refresh(): `is_node_ready()` is set by the tree, not by a
	# hand-sent NOTIFICATION_READY, so the @onready reference is the test.
	if _stages == null:
		return
	# Removed and freed outright, not queued -- `queue_free()` needs a running
	# SceneTree to drain the queue, and this board is redrawn in tests that
	# never add it to one.
	for marker: Node in _stages.get_children():
		_stages.remove_child(marker)
		marker.free()

	_frame.ratio = ratio_of(_wonder)
	_art.texture = _wonder.art if _wonder != null else null
	if _wonder == null:
		return

	# The row is always exactly `stage_count()` long, so a count past either
	# end cannot add or remove a marker -- it can only mark every one, or
	# none. No clamp is needed and one was removed as dead code.
	for index in _wonder.stage_count():
		var marker := ThemeIcon.new(stage_icon(index < _built))
		marker.tooltip_text = stage_text(index < _built)
		marker.mouse_filter = Control.MOUSE_FILTER_PASS
		_stages.add_child(marker)


func _on_tap_pressed() -> void:
	if _wonder != null:
		wonder_chosen.emit(_wonder)


## The marker of stage `stage` (1-based), or null past either end. PL4 flies a
## card to it.
func stage_marker(stage: int) -> Control:
	if _stages == null or stage < 1 or stage > _stages.get_child_count():
		return null
	return _stages.get_child(stage - 1) as Control


## What is laid over the art sits here: a container the art's own size, with
## margins that keep the badge and the stage slots clear. It takes no taps of
## its own, so a tap between what it holds still opens the seat.
func overlay() -> MarginContainer:
	return _overlay


## The overlay's margins for art drawn at `art_size`, [left, top, right, bottom].
static func overlay_margins(art_size: Vector2) -> Array[int]:
	return [roundi(art_size.x * OVERLAY_LEFT), roundi(art_size.y * OVERLAY_TOP),
		roundi(art_size.x * OVERLAY_RIGHT), roundi(art_size.y * OVERLAY_BOTTOM)]


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_fit_overlay.call_deferred()


func _fit_overlay() -> void:
	if _overlay == null or _tap == null:
		return
	var margins := overlay_margins(_tap.size)
	for index in 4:
		var name: StringName = [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"][index]
		if _overlay.get_theme_constant(name) != margins[index]:
			_overlay.add_theme_constant_override(name, margins[index])
