class_name NameScreen
extends Control

## The player's name, asked for the first time the game opens (the owner's
## decision, 2026-09-26): other players see it at online tables. `Boot`
## opens this instead of the main menu while `Settings.player_name` is empty;
## there is no way past it without a name. It is changed later in Settings.
##
## A name is 1 to 20 characters once trimmed, with no control characters --
## the same rule the server checks (`TableProtocol.name_problem()`), so a
## name accepted here is never refused at a table.

const Log := preload("res://Scripts/Autoload/logger.gd")
const MAIN_MENU_PATH := "res://Scenes/Main/main_menu.tscn"

@onready var _name: LineEdit = %PlayerName
@onready var _message: Label = %Message
@onready var _continue: Button = %Continue


func _ready() -> void:
	_name.text_changed.connect(_on_text_changed)
	_name.text_submitted.connect(func(_text: String) -> void: accept())
	_continue.pressed.connect(accept)
	_on_text_changed(_name.text)


## Whether the game must ask for a name before the menu: none saved yet,
## or one the server would refuse (a settings file edited by hand).
static func needs_name(settings: Settings) -> bool:
	return TableProtocol.name_problem(settings.player_name) != ""


## Saves the name and opens the main menu; nothing, with the reason shown,
## when it is not a name. True when it was accepted.
func accept() -> bool:
	var problem := TableProtocol.name_problem(_name.text)
	if problem != "":
		_message.text = GameController.sentence(problem) + "."
		return false
	var settings := Settings.current()
	settings.player_name = _name.text.strip_edges()
	settings.save()
	Log.info("name: the player is %s" % settings.player_name)
	if is_inside_tree():
		get_tree().change_scene_to_packed.call_deferred(load(MAIN_MENU_PATH))
	return true


func _on_text_changed(text: String) -> void:
	var problem := TableProtocol.name_problem(text)
	_continue.disabled = problem != ""
	# Nothing is said about an empty box: that is where everyone starts.
	_message.text = "" if text.strip_edges().is_empty() or problem == "" \
		else GameController.sentence(problem) + "."
