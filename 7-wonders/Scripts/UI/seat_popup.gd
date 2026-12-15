class_name SeatPopup
extends Control

## The seat view: one seat, large, over about 80% of the screen. Opened by a
## tap on any wonder board and by a tap on a compact strip -- one way to look
## at any seat.
##
## It holds everything the table leaves out: the board at size, each stage's
## cost and effect and whether it is built, what the board produces
## (`WonderDetailView`); the seat's coins, shields and conflict tokens; and
## the city as stacks of card art (`CityView`). A card in the city opens the
## card view on top of this one -- `card_opened`, passed up to the table.
## Session V3, asked for by the owner: the city moved in here from the table,
## and the board's large view grew into this one.
##
## **Since V4 it is a page that scrolls** under a fixed header (who, coins,
## shields, tokens, Close): the board at its file's own size, the effects
## zone under it, the city under that -- its stacks as tall as it takes for
## their cards to be as wide as their column. A different seat opens at the
## top, and so does one reopened; only a refresh while open keeps its place.
##
## Its size comes from anchors, not constants: the panel runs from 10% to 90%
## of the screen each way, whatever the screen is.
##
## It closes three ways and never a fourth: a tap outside the panel, the Close
## button, or `ui_cancel` -- Escape, and the Android back button when that
## arrives. It never closes by the pointer moving away, because on a
## touchscreen there is no pointer to move. See docs/14.
##
## The tap-outside rule is built from mouse filters rather than from
## geometry. The root fills the screen and STOPs, so a tap that reaches it has
## missed the panel; the panel STOPs, so taps on it never get that far.
##
## Touch arrives as emulated mouse events, which is Godot's default
## (`input_devices/pointing/emulate_mouse_from_touch`). Session X confirms it on
## a device.

signal closed

## A card in the seat on show was tapped. Passed up for the table to open.
signal card_opened(card: CardData)

## A recruited leader in the seat on show was tapped (LD8b).
signal leader_opened(leader: LeaderData)

## The share of the screen the panel covers, each way. Set in the scene as
## anchors 0.1 to 0.9; stated here so the tests can hold the scene to it.
const SCREEN_SHARE := 0.8

## On a phone: the board's height as a share of the screen's, so it shows whole
## in the page's first view; the panel's side margins; the stage effect column.
## How much smaller everything in the seat view is drawn on a phone.
const PHONE_SCALE := 0.65
const PHONE_BOARD_HEIGHT_SHARE := 0.42
const PHONE_PANEL_MARGINS := 64.0
const PHONE_EFFECT_WIDTH := 360.0

## A recruited leader's face in the seat view: two thirds of its file, so a
## row of them fits beside each other (LD8b).
const LEADER_SIZE := Vector2(200, 310)

@onready var _close: Button = %Close
@onready var _title: Label = %Title
@onready var _coins: IconCount = %Coins
@onready var _shields: IconCount = %Shields
@onready var _points: IconCount = %Points
@onready var _tokens: TokenRowView = %Tokens
@onready var _wonder: WonderDetailView = %Wonder
@onready var _score: Label = %Score
@onready var _production: Label = %Production
@onready var _science: Label = %Science
@onready var _city: CityView = %City
@onready var _leaders: HFlowContainer = %Leaders
@onready var _buried: Label = %Buried
@onready var _scroll: ScrollContainer = %Scroll
@onready var _panel: Control = %Panel

var _snapshot: SeatSnapshot = null
var _caption_text := ""


func _ready() -> void:
	_close.pressed.connect(close)
	_city.card_opened.connect(card_opened.emit)
	# Again whenever the popup's area changes size: a resize, a rotation.
	resized.connect(_fit_to_screen)
	_refresh()


## Shows `snapshot` and opens. Opening while already open replaces what is
## shown, so the table can refresh an open popup after a turn resolves.
func open(snapshot: SeatSnapshot, caption: String = "") -> void:
	var refreshing := visible and _snapshot != null and snapshot != null and _snapshot.seat == snapshot.seat
	if not refreshing and _scroll != null:
		_scroll.scroll_vertical = 0
	_snapshot = snapshot
	_caption_text = caption
	visible = true
	_refresh()


## Idempotent: closing a closed popup does nothing, and `closed` is emitted
## once per close, however many ways a close was asked for at once.
func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


## On a phone the whole page is drawn smaller (the owner, 2026-09-28:
## "everything in the page is too big ... I can accept smaller"): the panel
## covers the same 80% of the screen, but is laid out `1 / PHONE_SCALE`
## times larger and drawn at `PHONE_SCALE`. Inside it the board still fits
## the first view and the effects are narrower. A tablet and a desktop keep
## the scene's anchors, at full size. `scale` is safe here: the panel sits
## in a plain control, not a container, which would reset it.
func _fit_to_screen() -> void:
	if not is_inside_tree():
		return
	var screen := get_viewport_rect().size
	if ScreenFit.density_for(screen.x) != TableView.Density.PHONE:
		_panel.scale = Vector2.ONE
		_panel.anchor_left = (1.0 - SCREEN_SHARE) / 2.0
		_panel.anchor_top = (1.0 - SCREEN_SHARE) / 2.0
		_panel.anchor_right = 1.0 - (1.0 - SCREEN_SHARE) / 2.0
		_panel.anchor_bottom = 1.0 - (1.0 - SCREEN_SHARE) / 2.0
		_wonder.set_limits(Vector2.ZERO, WonderDetailView.EFFECT_WIDTH)
		return
	var drawn := phone_panel_rect(size)
	_panel.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_panel.pivot_offset = Vector2.ZERO
	_panel.scale = Vector2(PHONE_SCALE, PHONE_SCALE)
	# Size before position: the panel grows from its centre, so a size set
	# after the position would move it.
	_panel.size = drawn.size / PHONE_SCALE
	_panel.position = drawn.position
	_wonder.set_limits(phone_board_limit(size / PHONE_SCALE), PHONE_EFFECT_WIDTH)


## Where a phone draws the panel, in this popup's own area (the table's,
## not the whole screen): the same 80% as the scene's anchors.
static func phone_panel_rect(area: Vector2) -> Rect2:
	return Rect2(area * (1.0 - SCREEN_SHARE) / 2.0, area * SCREEN_SHARE)


## The box a phone draws the board within, in the panel's own (unscaled)
## units: its width less its margins, and `PHONE_BOARD_HEIGHT_SHARE` of the
## height.
static func phone_board_limit(screen: Vector2) -> Vector2:
	return Vector2(screen.x * SCREEN_SHARE - PHONE_PANEL_MARGINS, screen.y * PHONE_BOARD_HEIGHT_SHARE)


## The seat on show, or -1 when nothing has been opened.
func seat() -> int:
	return _snapshot.seat if _snapshot != null else -1


func snapshot() -> SeatSnapshot:
	return _snapshot


## "Left neighbour: The Pyramids of Giza", or the city alone; online, the
## player's name with the city after it (ON5).
static func title_text(snapshot: SeatSnapshot, caption: String) -> String:
	var city := snapshot.name_and_city()
	return city if caption.is_empty() else "%s: %s" % [caption, city]


## "Points if the game ended now: 23 (Military 3, Treasury 2, ...)" -- the
## crown's total in the score screen's seven columns. "" without a score.
static func score_text(score: ScoreBreakdown) -> String:
	if score == null:
		return ""
	return "Points if the game ended now: %d (%s)" % [score.total(), DisplayNames.score_columns_text(score)]


## A press that reached the root missed the panel: close. Only a real press
## -- a tap, a click -- counts. A mouse-wheel turn is a button press to Godot,
## and a page scrolled to its end passes the wheel on up to here; treating
## that as a tap closed the seat view under the player's scrolling. Found by
## the owner, 2026-09-23.
func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and is_tap(button):
		close()
		accept_event()


## Whether a mouse button is a tap or a click rather than a wheel or other
## scroll button. Touch arrives as the left button.
static func is_tap(button: InputEventMouseButton) -> bool:
	return button.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		var viewport := get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()


func _refresh() -> void:
	# The @onready reference is the guard, not `is_node_ready()`. docs/15.
	if _city == null:
		return
	if _snapshot == null:
		return
	_title.text = title_text(_snapshot, _caption_text)
	_coins.show_value(str(_snapshot.coins), DisplayNames.count_text(_snapshot.coins, "coin", "coins"))
	_shields.show_value(str(_snapshot.shields), DisplayNames.count_text(_snapshot.shields, "shield", "shields"))
	_tokens.show_tokens(_snapshot.conflict_tokens)
	PlayerAreaView.show_points(_points, _snapshot)
	_fit_to_screen()
	_wonder.show_wonder(_snapshot.wonder, _snapshot.stages_built)
	_score.text = score_text(_snapshot.score)
	_score.visible = _snapshot.score != null
	# The totals the table showed until PL3b, when its tiles took their room.
	_production.text = "Makes each turn: " + PlayerAreaView.production_text(
		_snapshot.production, _snapshot.production_choices)
	_science.text = "Science: " + PlayerStripView.science_text(_snapshot.science, _snapshot.science_wildcards)
	_city.show_city(_snapshot)
	_show_leaders()


## "1 leader buried under Abu Simbel", face down; "" for none.
static func buried_text(count: int) -> String:
	if count <= 0:
		return ""
	return "%s buried under Abu Simbel, face down" % DisplayNames.count_text(count, "leader", "leaders")


## The recruited leaders' faces, in the order recruited (LD8b).
func leader_faces() -> Array[Button]:
	var out: Array[Button] = []
	for child in _leaders.get_children():
		if child is Button and not child.is_queued_for_deletion():
			out.append(child)
	return out


func _show_leaders() -> void:
	for child: Node in _leaders.get_children():
		_leaders.remove_child(child)
		child.queue_free()
	for leader in _snapshot.leaders:
		var face := Button.new()
		face.theme_type_variation = &"ArtButton"
		face.custom_minimum_size = LEADER_SIZE
		face.expand_icon = true
		face.icon = leader.art
		face.tooltip_text = LeaderTile.tooltip_for(leader)
		face.pressed.connect(leader_opened.emit.bind(leader))
		_leaders.add_child(face)
	_leaders.visible = not _snapshot.leaders.is_empty()
	_buried.text = buried_text(_snapshot.buried_count)
	_buried.visible = not _buried.text.is_empty()
