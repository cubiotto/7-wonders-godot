class_name SaveFlowTest
extends RefCounted

## PL2: the save on disk, the game saving itself, and the menu that continues.
##
## Every folder here is a scratch one under `user://test_scratch/`, cleared
## before use. None of these tests may read, write or remove the player's own
## save in `user://saves/`.

const GAME_SCENE := preload("res://Scenes/Game/game.tscn")
const MENU_SCENE := preload("res://Scenes/Main/main_menu.tscn")
const NEW_GAME_SCENE := preload("res://Scenes/Main/new_game.tscn")
const SCRATCH := "user://test_scratch"
const MEDIUM := AiPlayer.Difficulty.MEDIUM

## From match_test: a Medium human is offered a dig in this game.
const DIG_CASE: Array = [4, 3, 2]

var _readier := UiReady.new()


func run(t) -> void:
	_test_the_file(t)
	_test_the_game_saves_itself(t)
	_test_a_game_resumes(t)
	_test_a_resumed_dig_is_asked(t)
	_test_the_menu(t)


func _test_the_file(t) -> void:
	t.section("save flow: one save on disk, never half written")
	var dir := _fresh("store")
	t.check(not SaveStore.exists(dir) and SaveStore.read(dir) == null, "no save to begin with")
	SaveStore.delete(dir)
	t.check(not SaveStore.exists(dir), "and removing none is harmless")

	var game := Match.create(3, 0, [MEDIUM, MEDIUM, MEDIUM], 11)
	var first := SavedGame.of(game)
	t.check(SaveStore.write(first, dir), "a save is written")
	t.check(SaveStore.exists(dir), "and is there")
	t.check(not FileAccess.file_exists(SaveStore.path(dir) + SaveStore.TEMP_SUFFIX),
		"with no temporary file left behind")
	var back := SaveStore.read(dir)
	t.check(back != null and back.to_dict() == first.to_dict(), "and reads back as it was written")

	game.submit(_first_legal(game))
	var second := SavedGame.of(game)
	SaveStore.write(second, dir)
	var reread := SaveStore.read(dir)
	t.check(reread != null and reread.decisions.size() == 1, "a later save replaces the earlier one")

	_write_text(SaveStore.path(dir), "{ this is not a save")
	t.check(SaveStore.read(dir) == null, "a damaged file is not read as a save")
	SaveStore.delete(dir)
	t.check(not SaveStore.exists(dir), "and a save can be removed")


func _test_the_game_saves_itself(t) -> void:
	t.section("save flow: the game screen saves after every decision")
	var untold: GameController = GAME_SCENE.instantiate()
	t.check(untold.save_dir == "",
		"a game screen saves nothing unless told where -- so no test can touch the real save")
	untold.free()
	var new_game: Node = NEW_GAME_SCENE.instantiate()
	var started: GameController = new_game.game_for(MatchSetup.new())
	t.check(started.save_dir == SaveStore.DEFAULT_DIR, "while a game started from the new-game screen saves for real")
	started.free()
	new_game.free()
	var dir := _fresh("autosave")
	var screen := _screen([3, 5, 0], dir)
	t.check(SaveStore.exists(dir) and SaveStore.read(dir).decisions.is_empty(),
		"a new game is saved before its first move")
	var game := screen.game()
	_table(screen).hand().move_chosen.emit(_first_legal(game))
	t.check(SaveStore.read(dir) != null and SaveStore.read(dir).decisions.size() == 1,
		"and again after the move")

	# Played to the end: a finished game has nothing to continue.
	var presses := 0
	while game.phase() != Match.Phase.FINISHED and presses < 80:
		presses += 1
		_answer(screen)
	t.check(game.phase() == Match.Phase.FINISHED, "the game was played to its end")
	t.check(not SaveStore.exists(dir), "and its save is gone")
	screen.free()


func _test_a_game_resumes(t) -> void:
	t.section("save flow: a saved game resumes where it stood")
	var dir := _fresh("resume")
	var screen := _screen([4, 8, 1], dir)
	for step in 5:
		_answer(screen)
	var before := SavedGame.of(screen.game()).to_dict()
	screen.free()

	var saved := SaveStore.read(dir)
	var restored := saved.restore() if saved != null else null
	t.check(restored != null, "the save on disk restores")
	if restored == null:
		return
	var resumed: GameController = GAME_SCENE.instantiate()
	resumed.save_dir = dir
	resumed.resume(restored)
	_readier.make_ready(resumed)
	t.check(resumed.game() == restored, "the screen plays the game it was handed, not a new one")
	t.check(SavedGame.of(resumed.game()).to_dict() == before, "at the very decision it was left at")
	t.check(not _table(resumed).hand().options().is_empty(), "with the hand offered again")
	resumed.free()


func _test_a_resumed_dig_is_asked(t) -> void:
	t.section("save flow: a game saved on a dig opens on the dig")
	var game := Match.create(DIG_CASE[0], DIG_CASE[2], [MEDIUM, MEDIUM, MEDIUM, MEDIUM], DIG_CASE[1])
	var driver := AiPlayer.new(AiWeights.default(), MEDIUM, SeededRng.new(DIG_CASE[1] * 1000 + DIG_CASE[2]))
	var steps := 0
	while game.phase() == Match.Phase.AWAITING_MOVE and steps < 40:
		steps += 1
		game.submit(driver.choose(game.state(), game.human_seat()))
	t.check(game.phase() == Match.Phase.AWAITING_DIG, "the human was owed a dig")
	var screen: GameController = GAME_SCENE.instantiate()
	screen.resume(SavedGame.of(game).restore())
	_readier.make_ready(screen)
	var dig: DigPromptView = screen.get_node("%DigPrompt")
	t.check(dig.visible and dig.options() == screen.game().pending_dig().options,
		"the dig prompt is open on arrival, offering what Core offers")
	screen.free()


func _test_the_menu(t) -> void:
	t.section("save flow: the menu offers Continue while there is a game")
	var dir := _fresh("menu")
	var empty := _menu(dir)
	t.check(not (empty.get_node("%ContinueButton") as Control).visible, "no save, no Continue")
	t.check(empty.get_node("%NewGameButton").theme_type_variation == &"PrimaryButton",
		"and New Game is the primary button")
	empty.free()

	SaveStore.write(SavedGame.of(Match.create(3, 0, [MEDIUM, MEDIUM, MEDIUM], 2)), dir)
	var menu := _menu(dir)
	t.check((menu.get_node("%ContinueButton") as Control).visible, "a save, and Continue heads the menu")
	t.check(menu.get_node("%NewGameButton").theme_type_variation == &"", "as the one primary button")
	t.check((menu.get_node("%ContinueButton") as Button).custom_minimum_size.y >= 48.0,
		"big enough to tap")

	(menu.get_node("%NewGameButton") as Button).pressed.emit()
	t.check((menu.get_node("%Confirm") as Control).visible, "New Game asks first while a game is in progress")
	t.check(not (menu.get_node("%NewGameButton") as Control).visible, "with the menu's buttons out of the way")
	t.check(SaveStore.exists(dir), "and asking removes nothing")
	(menu.get_node("%KeepGame") as Button).pressed.emit()
	t.check(not (menu.get_node("%Confirm") as Control).visible
			and (menu.get_node("%ContinueButton") as Control).visible, "keeping the game goes back")
	menu.free()

	_write_text(SaveStore.path(dir), "{ damaged")
	var damaged := _menu(dir)
	(damaged.get_node("%ContinueButton") as Button).pressed.emit()
	t.check((damaged.get_node("%Message") as Control).visible, "a save that cannot continue says so")
	t.check(not SaveStore.exists(dir), "and is removed, since it never could")
	t.check(not (damaged.get_node("%ContinueButton") as Control).visible, "so Continue goes too")
	damaged.free()


# --- helpers ---------------------------------------------------------------

## A scratch folder, emptied.
func _fresh(name: String) -> String:
	var dir := SCRATCH.path_join(name)
	SaveStore.delete(dir)
	return dir


func _write_text(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _screen(case: Array, dir: String) -> GameController:
	var setup := MatchSetup.new()
	setup.player_count = case[0]
	setup.seed_value = case[1]
	setup.human_seat = case[2]
	setup.difficulty = MEDIUM
	var screen: GameController = GAME_SCENE.instantiate()
	screen.configure(setup)
	screen.save_dir = dir
	_readier.make_ready(screen)
	return screen


func _menu(dir: String) -> Control:
	var menu: Control = MENU_SCENE.instantiate()
	menu.save_dir = dir
	menu.notification(Node.NOTIFICATION_READY)
	return menu


func _table(screen: GameController) -> TableView:
	return screen.get_node("%Table")


func _first_legal(game: Match) -> Move:
	for move: Move in game.human_options():
		if move.is_legal():
			return move
	return null


## Whatever the screen waits on, answered the quickest way.
func _answer(screen: GameController) -> void:
	for name: String in ["%AgeEnd", "%Notice"]:
		var view: Control = screen.get_node(name)
		if view.visible:
			(view.get_node("%Continue" if name == "%AgeEnd" else "%Ok") as Button).pressed.emit()
			return
	var trade: TradePromptView = screen.get_node("%TradePrompt")
	if trade.visible:
		trade.way_chosen.emit(trade.ways()[0])
		return
	var game := screen.game()
	match game.phase():
		Match.Phase.AWAITING_DIG:
			(screen.get_node("%DigPrompt") as DigPromptView).dig_chosen.emit(null)
		Match.Phase.AWAITING_SEVENTH:
			(screen.get_node("%SeventhPrompt") as SeventhPromptView).seventh_chosen.emit(null)
		Match.Phase.AWAITING_MOVE:
			_table(screen).hand().move_chosen.emit(_first_legal(game))
