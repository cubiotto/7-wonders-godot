class_name WonderDetailView
extends VBoxContainer

## One wonder board, large, with every word about it: the city and side, what
## the board itself produces, and each stage -- its cost, what it does, and
## whether it is built.
##
## The words the board on the table no longer carries live here. Information
## only: a stage is built by playing a card from the hand, never from here.
##
## Since V4 it is a column, for the seat view's scrolling page: the board at
## its file's own size, centred -- never stretched, which the owner chose over
## filling the row, because past its size the art goes soft -- then the
## effects zone, a panel holding every word about the board.
##
## Every row is built from `stage_count()`, never from three -- Rhodes B has
## two stages and Giza B four -- and every row is replaced on each redraw.


## Stage, cost, what it does, built or not.
const STAGE_COLUMNS := 4

## The effect column's width: a sentence on one or two lines, since the page
## is as wide as the seat view.
const EFFECT_WIDTH := 640.0

@onready var _art: TextureRect = %Art
@onready var _title: Label = %Title
@onready var _produces: Label = %Produces
@onready var _stages: GridContainer = %Stages

var _wonder: WonderData = null
var _built := 0
## The largest the board may be drawn; zero is no limit: the file's own size.
var _art_limit := Vector2.ZERO
var _effect_width := EFFECT_WIDTH


func _ready() -> void:
	_refresh()


## Safe before the node is ready. A count past either end marks every stage
## or none, as on the board.
func show_wonder(wonder: WonderData, built_count: int) -> void:
	_wonder = wonder
	_built = built_count
	_refresh()


## On a phone (2026-09-27, the owner's S25 Ultra) the board at its file's
## own size, 1000x485, was wider than the screen: the seat view sets a
## limit the board is drawn within, keeping its shape, and a narrower
## effect column. Zero limit: the file's own size, as on a desktop.
func set_limits(art_limit: Vector2, effect_width: float) -> void:
	_art_limit = art_limit
	_effect_width = effect_width
	_refresh()


## The size the board is drawn at within `limit`: its own size, shrunk to
## fit both ways, never enlarged. Zero limit: its own size.
static func art_size(texture_size: Vector2, limit: Vector2) -> Vector2:
	if limit == Vector2.ZERO or texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return texture_size
	return texture_size * minf(1.0, minf(limit.x / texture_size.x, limit.y / texture_size.y))


func wonder() -> WonderData:
	return _wonder


func built_count() -> int:
	return _built


## "The Pyramids of Giza, side B".
static func title_text(wonder: WonderData) -> String:
	return "%s, side %s" % [wonder.city_name, WonderBoardView.side_text(wonder.side)]


## "The board produces 1 Stone each turn." -- the resource printed in its
## corner, which neighbours may buy like any brown or grey card's. Then what
## the board itself does, for Roma (LD8b), whose words already say it produces
## nothing.
static func produces_text(wonder: WonderData) -> String:
	var parts := PackedStringArray()
	if wonder.produces_resource:
		parts.append("The board produces 1 %s each turn." % CardView.resource_name(wonder.starting_resource))
	parts.append_array(DisplayNames.effect_lines(wonder.board_effects))
	return " ".join(parts)


## One stage as the table shows it: "Stage 2", "3 Stone",
## "Grants 5 VP.", "Built".
static func stage_row(wonder: WonderData, index: int, built_count: int) -> PackedStringArray:
	var stage: WonderStage = wonder.stages[index]
	return PackedStringArray([
		"Stage %d" % (index + 1),
		CardView.cost_text(stage.cost),
		" ".join(DisplayNames.effect_lines(stage.effects)),
		"Built" if index < built_count else "Not built",
	])


func _refresh() -> void:
	# The @onready reference is the guard, not `is_node_ready()`. docs/15.
	if _stages == null:
		return
	# Freed outright: nothing in this view emits, so nothing is mid-signal.
	for cell: Node in _stages.get_children():
		_stages.remove_child(cell)
		cell.free()
	_art.texture = _wonder.art if _wonder != null else null
	var limited := _art_limit != Vector2.ZERO and _art.texture != null
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE if limited else TextureRect.EXPAND_KEEP_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED if limited else TextureRect.STRETCH_KEEP_CENTERED
	_art.custom_minimum_size = art_size(_art.texture.get_size(), _art_limit) if limited else Vector2.ZERO
	_title.text = title_text(_wonder) if _wonder != null else ""
	_produces.text = produces_text(_wonder) if _wonder != null else ""
	if _wonder == null:
		return
	for index in _wonder.stage_count():
		var row := stage_row(_wonder, index, _built)
		for column in row.size():
			var cell := Label.new()
			cell.text = row[column]
			if column == 0:
				cell.theme_type_variation = &"ColumnHeader"
			if column == 2:
				cell.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				cell.custom_minimum_size = Vector2(_effect_width, 0)
			_stages.add_child(cell)
