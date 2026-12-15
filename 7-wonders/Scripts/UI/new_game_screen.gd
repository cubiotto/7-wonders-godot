extends Control

## Before a game: how many players, and how strong the opponents are.
##
## Grey-box and deliberately small. docs/14 also asks for a difficulty per AI
## seat and an optional seed; `MatchSetup` and `Match` support both already,
## and this screen can grow into them without anything below it changing.
##
## It opens on the choices of the last game started (PL3, the owner asked),
## kept in `Settings`, and remembers them again when a game starts.
##
## No `class_name`: nothing refers to this script by type.

const Log := preload("res://Scripts/Autoload/logger.gd")
const GAME_SCENE := preload("res://Scenes/Game/game.tscn")

## Loaded when needed, not preloaded: the menu preloads this screen, and
## preloading the menu back would be a cycle.
const MAIN_MENU_PATH := "res://Scenes/Main/main_menu.tscn"

const DIFFICULTY_NAMES: PackedStringArray = ["Easy", "Medium", "Hard"]

@onready var _players: OptionButton = %Players
@onready var _difficulty: OptionButton = %Difficulty
@onready var _leaders: CheckButton = %Leaders
@onready var _start: Button = %Start
@onready var _back: Button = %Back


func _ready() -> void:
	for count in range(Enums.MIN_PLAYERS, Enums.MAX_PLAYERS + 1):
		_players.add_item("%d players" % count, count)
	var last := Settings.current()
	_players.select(_players.get_item_index(last.players))
	# Indexed by AiPlayer.Difficulty, so the item id *is* the difficulty.
	for level: int in AiPlayer.Difficulty.values():
		_difficulty.add_item(DIFFICULTY_NAMES[level], level)
	_difficulty.select(_difficulty.get_item_index(last.difficulty))
	_leaders.button_pressed = last.leaders
	_start.pressed.connect(_on_start_pressed)
	_back.pressed.connect(_on_back_pressed)


## What is currently chosen, as the game will receive it.
func setup() -> MatchSetup:
	var chosen := MatchSetup.new()
	chosen.player_count = _players.get_selected_id()
	chosen.difficulty = _difficulty.get_selected_id() as AiPlayer.Difficulty
	chosen.leaders = _leaders.button_pressed
	return chosen


func _on_start_pressed() -> void:
	var chosen := setup()
	Log.info("new game: %d players, %s%s" % [chosen.player_count,
		DIFFICULTY_NAMES[chosen.difficulty], ", Leaders" if chosen.leaders else ""])
	var game := game_for(chosen)
	# A hand-made scene change, because the game has to be configured before
	# it enters the tree and change_scene_to_packed() gives no chance to.
	# Deferred for the reason boot.gd defers its change: not mid-callback.
	_switch_to.call_deferred(game)


## The game screen this setup starts: configured, and saving itself to the
## real save (PL2) -- a new game replaces the one in progress. Its choices
## are remembered for the next time the screen opens (PL3).
func game_for(chosen: MatchSetup) -> GameController:
	var game: GameController = GAME_SCENE.instantiate()
	game.configure(chosen)
	game.save_dir = SaveStore.DEFAULT_DIR
	var remembered := Settings.current()
	remembered.players = chosen.player_count
	remembered.difficulty = chosen.difficulty
	remembered.leaders = chosen.leaders
	remembered.save()
	return game


func _switch_to(next: Node) -> void:
	var tree := get_tree()
	tree.root.add_child(next)
	tree.current_scene = next
	queue_free()


func _on_back_pressed() -> void:
	get_tree().change_scene_to_packed.call_deferred(load(MAIN_MENU_PATH))
