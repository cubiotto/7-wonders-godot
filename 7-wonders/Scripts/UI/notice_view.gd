class_name NoticeView
extends Control

## A message the player must read before choosing, dismissed with OK.
##
## Modal like the other screens that go on top: the hand under it cannot be
## touched until it is dismissed, and a tap outside does not close it. Used
## for Olympia Night's free first and sixth turn (docs/04, the owner's ruling),
## which nothing else on the table would show.

signal dismissed

@onready var _title: Label = %Title
@onready var _body: Label = %Body
@onready var _ok: Button = %Ok

var _heading := ""
var _text := ""


func _ready() -> void:
	_ok.pressed.connect(_on_ok_pressed)
	_refresh()


## Safe before the node is ready.
func open(heading: String, text: String) -> void:
	_heading = heading
	_text = text
	visible = true
	_refresh()


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


func text() -> String:
	return _text


func _on_ok_pressed() -> void:
	close()
	dismissed.emit()


func _refresh() -> void:
	# The @onready reference is the guard, not `is_node_ready()`. docs/15.
	if _title == null:
		return
	_title.text = _heading
	_body.text = _text
