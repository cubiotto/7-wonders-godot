class_name TradePromptView
extends Control

## Whom to buy from, when both neighbours sell what a move needs (PL2b).
##
## Opened by the game screen when an action with more than one way to pay is
## pressed -- `TradeChoices.has_choice()`. A button per way, most to the left
## first, each saying whom it pays, how much and for what; *Back* plays
## nothing, and the card can be opened again. Modal like the other prompts:
## a tap outside does not answer it.

signal way_chosen(move: Move)
signal cancelled

const WAY_MIN_SIZE := Vector2(560, 64)

@onready var _body: Label = %Body
@onready var _ways_box: VBoxContainer = %Ways
@onready var _back: Button = %Back

var _ways: Array[Move] = []
var _trade: TradeChoices = null


func _ready() -> void:
	_back.pressed.connect(_on_back_pressed)
	_refresh()


## Offers `ways` -- `TradeChoices.ways()` for one move -- worded by `trade`.
## Safe before the node is ready.
func open(ways: Array[Move], trade: TradeChoices) -> void:
	_ways = ways.duplicate()
	_trade = trade
	visible = true
	_refresh()


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


func ways() -> Array[Move]:
	return _ways.duplicate()


## "For Marketplace: both neighbours sell what it needs. ..."
static func body_text(move: Move) -> String:
	var what := "your next Wonder stage"
	if move != null and move.action == Enums.ActionType.BUILD_STRUCTURE:
		what = move.card.title
	return "For %s, both neighbours sell what you need. Choose whom to pay: the resources are the same either way." % what


func _refresh() -> void:
	# The @onready reference is the guard, not `is_node_ready()`. docs/15.
	if _ways_box == null:
		return
	# Removed at once, freed at the end of the frame: a press redraws this
	# while its button is still emitting. The `HandView` defect in docs/15.
	for child: Node in _ways_box.get_children():
		_ways_box.remove_child(child)
		child.queue_free()
	_body.text = body_text(_ways[0] if not _ways.is_empty() else null)
	for way: Move in _ways:
		var button := Button.new()
		button.text = _trade.way_text(way) if _trade != null else way.describe()
		button.custom_minimum_size = WAY_MIN_SIZE
		button.pressed.connect(_on_way_pressed.bind(way))
		_ways_box.add_child(button)


func _on_way_pressed(way: Move) -> void:
	way_chosen.emit(way)


func _on_back_pressed() -> void:
	cancelled.emit()
