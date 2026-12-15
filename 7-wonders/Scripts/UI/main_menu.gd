extends Control

## The first screen a player sees: the cover artwork, a title and its buttons.
##
## Nothing here sets a colour, a font or a texture for a control -- the look
## comes from the theme (session W). The values that are set are layout: the
## margins a MarginContainer can only take as theme constants, and a minimum
## button size big enough to hit with a thumb.
##
## ## A game in progress (PL2)
##
## While a save exists, *Continue* heads the menu and *New Game* asks first.
## A save that cannot be continued -- damaged, or from an older version whose
## replay no longer fits (docs/16, *PL1*) -- is removed, and the menu says so
## once: it could never be continued, and leaving it would offer *Continue*
## forever.

## The Logger is reached through its script rather than through its autoload
## name, so that this compiles under `--script` too. See Scripts/Autoload/logger.gd.
const Log := preload("res://Scripts/Autoload/logger.gd")
const NEW_GAME_SCENE := preload("res://Scenes/Main/new_game.tscn")
const ONLINE_SCENE_PATH := "res://Scenes/Main/online.tscn"
const GAME_SCENE := preload("res://Scenes/Game/game.tscn")

const CANNOT_CONTINUE := ("The saved game could not be continued: it is damaged, "
	+ "or from an older version of the game. Start a new game instead.")

## Where the one save lives. The tests point it at a scratch folder, so they
## never read or remove the player's game.
var save_dir := SaveStore.DEFAULT_DIR

@onready var _continue_button: Button = %ContinueButton
@onready var _new_game_button: Button = %NewGameButton
@onready var _settings_button: Button = %SettingsButton
@onready var _rules_button: Button = %RulesButton
@onready var _online_button: Button = %OnlineButton
@onready var _quit_button: Button = %QuitButton
@onready var _settings: SettingsView = %Settings
@onready var _rules: RulesBookView = %RulesBook
@onready var _message: Label = %Message
@onready var _confirm: Control = %Confirm
@onready var _confirm_new_game: Button = %ConfirmNewGame
@onready var _keep_game: Button = %KeepGame


func _ready() -> void:
	_continue_button.pressed.connect(_on_continue_pressed)
	_new_game_button.pressed.connect(_on_new_game_pressed)
	_settings_button.pressed.connect(_settings.open)
	_rules_button.pressed.connect(_rules.open)
	_online_button.pressed.connect(_on_online_pressed)
	_quit_button.pressed.connect(_on_quit_pressed)
	_confirm_new_game.pressed.connect(_open_new_game)
	_keep_game.pressed.connect(_show_menu)
	_show_menu()
	Log.info("main menu: ready, %s" % ("a game in progress" if SaveStore.exists(save_dir) else "no saved game"))


## The buttons, with *Continue* only while there is something to continue.
func _show_menu() -> void:
	var has_save := SaveStore.exists(save_dir)
	_continue_button.visible = has_save
	# One primary button at a time: Continue when it is there, else New Game.
	_new_game_button.theme_type_variation = &"" if has_save else &"PrimaryButton"
	_new_game_button.visible = true
	_settings_button.visible = true
	_rules_button.visible = true
	_online_button.visible = true
	_quit_button.visible = true
	_confirm.visible = false


func _on_continue_pressed() -> void:
	var saved := SaveStore.read(save_dir)
	var game_in_progress := saved.restore() if saved != null else null
	if game_in_progress == null:
		Log.warn("main menu: the save could not be continued: %s"
			% (saved.error if saved != null else "not a save"))
		SaveStore.delete(save_dir)
		_message.text = CANNOT_CONTINUE
		_message.visible = true
		_show_menu()
		return
	Log.info("main menu: continue")
	var game: GameController = GAME_SCENE.instantiate()
	game.save_dir = save_dir
	game.resume(game_in_progress)
	_switch_to.call_deferred(game)


## Straight to the new-game screen, or first the question when a game is in
## progress. The save is not touched here: it is replaced when the new game
## starts, so backing out of the new-game screen still leaves *Continue*.
func _on_new_game_pressed() -> void:
	if not SaveStore.exists(save_dir):
		_open_new_game()
		return
	for button: Button in [_continue_button, _new_game_button, _online_button, _settings_button, _rules_button, _quit_button]:
		button.visible = false
	_message.visible = false
	_confirm.visible = true


func _open_new_game() -> void:
	Log.info("main menu: new game")
	# Deferred, as boot.gd's is: not in the middle of a callback.
	get_tree().change_scene_to_packed.call_deferred(NEW_GAME_SCENE)


## *Play Online* (ON5). By path, not preloaded: the online screen loads this
## menu back by path, and a preload each way would be a cycle.
func _on_online_pressed() -> void:
	get_tree().change_scene_to_packed.call_deferred(load(ONLINE_SCENE_PATH))


func _on_quit_pressed() -> void:
	Log.info("main menu: quit requested")
	get_tree().quit()


## A hand-made scene change, as the new-game screen makes one: the game has to
## be handed its match before it enters the tree.
func _switch_to(next: Node) -> void:
	var tree := get_tree()
	tree.root.add_child(next)
	tree.current_scene = next
	queue_free()
