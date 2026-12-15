class_name NewGameScreenTest
extends RefCounted

## The new-game screen: what it offers, and what it hands the game.
##
## Start and Back change the running scene through get_tree(), which a node
## outside a tree does not have, so they are not pressed here. That they get
## where they should was checked by a headless run in a real tree -- menu,
## New Game, seven players, Start, a whole game -- and is in docs/15.

const SCREEN_SCENE := preload("res://Scenes/Main/new_game.tscn")


func run(t) -> void:
	# From the defaults: the screen opens on the last game's choices (PL3).
	UiFixtures.fresh_settings()
	_test_the_choices(t)
	_test_the_setup_follows_the_choices(t)
	_test_the_buttons(t)


func _test_the_choices(t) -> void:
	t.section("new game: every table size and every difficulty is offered")

	var screen := _screen()
	var players: OptionButton = screen.get_node("%Players")
	var difficulty: OptionButton = screen.get_node("%Difficulty")

	t.check(players.item_count == 5, "five table sizes")
	var ids := []
	for index in players.item_count:
		ids.append(players.get_item_id(index))
	t.check(ids == [3, 4, 5, 6, 7], "three to seven players")
	t.check(players.get_selected_id() == 4, "four by default")

	t.check(difficulty.item_count == AiPlayer.Difficulty.size(), "every difficulty")
	t.check(difficulty.get_item_text(AiPlayer.Difficulty.EASY) == "Easy"
			and difficulty.get_item_text(AiPlayer.Difficulty.HARD) == "Hard",
		"named in order")
	t.check(difficulty.get_selected_id() == AiPlayer.Difficulty.MEDIUM, "Medium by default")
	screen.free()


func _test_the_setup_follows_the_choices(t) -> void:
	t.section("new game: the game gets what was chosen")

	var screen := _screen()
	var start := screen.call("setup") as MatchSetup
	t.check(start.player_count == 4 and start.difficulty == AiPlayer.Difficulty.MEDIUM,
		"untouched, it is four players against Medium")
	t.check(start.seed_value == -1, "with a seed picked when the game starts")

	(screen.get_node("%Players") as OptionButton).select(4)
	(screen.get_node("%Difficulty") as OptionButton).select(AiPlayer.Difficulty.HARD)
	var changed := screen.call("setup") as MatchSetup
	t.check(changed.player_count == 7, "seven players when seven is picked")
	t.check(changed.difficulty == AiPlayer.Difficulty.HARD, "and Hard when Hard is")
	t.check(changed.levels().size() == 7, "a level for every seat")
	t.check(changed.create() != null, "and it makes a game the rules allow")
	screen.free()


func _test_the_buttons(t) -> void:
	t.section("new game: Start and Back are wired and big enough")

	var screen := _screen()
	for name: String in ["%Start", "%Back", "%Players", "%Difficulty"]:
		var control := screen.get_node(name) as Control
		t.check(control.custom_minimum_size.x >= 48.0 and control.custom_minimum_size.y >= 48.0,
			"%s is at least 48x48" % name)
	t.check((screen.get_node("%Start") as Button).pressed.get_connections().size() == 1,
		"Start has its handler")
	t.check((screen.get_node("%Back") as Button).pressed.get_connections().size() == 1,
		"Back has its handler")
	screen.free()


func _screen() -> Control:
	var screen: Control = SCREEN_SCENE.instantiate()
	UiReady.new().make_ready(screen)
	return screen
