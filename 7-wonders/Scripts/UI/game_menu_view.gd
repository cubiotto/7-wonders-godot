class_name GameMenuView
extends Control

## The small menu under the game's *Menu* button (PL3): *Settings*, *Rules*
## (the rules book, 2026-10-11), *Main menu*, and *Back to the game*.
##
## Unlike the prompts it is not a question, so a tap anywhere outside it closes
## it, as a menu does -- the root covers the screen, invisible, to catch that
## tap. It dims nothing: it is a menu, not a screen of its own.
##
## *Main menu* asks nothing first: the game was saved after the last decision.

signal settings_requested
signal rules_requested
signal main_menu_requested

@onready var _resume: Button = %Resume
@onready var _settings: Button = %SettingsButton
@onready var _rules: Button = %RulesButton
@onready var _main_menu: Button = %MainMenuButton


func _ready() -> void:
	_resume.pressed.connect(close)
	_settings.pressed.connect(_on_settings_pressed)
	_rules.pressed.connect(_on_rules_pressed)
	_main_menu.pressed.connect(_on_main_menu_pressed)


func open() -> void:
	visible = true


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


## A press anywhere the menu is not. Presses on the menu are taken by its panel
## and buttons before they reach here.
func _gui_input(event: InputEvent) -> void:
	var press := event as InputEventMouseButton
	if press != null and press.pressed:
		close()
		accept_event()


func _on_settings_pressed() -> void:
	close()
	settings_requested.emit()


func _on_rules_pressed() -> void:
	close()
	rules_requested.emit()


func _on_main_menu_pressed() -> void:
	close()
	main_menu_requested.emit()
