class_name SettingsTest
extends RefCounted

## PL3: the settings file, the settings screen, the in-game menu, and the
## new-game screen remembering its choices.
##
## `Settings` is on the scratch file `Tests/run_tests.gd` sets before any
## suite runs; the first section fails if it is not. Every other file here is
## under `user://test_scratch/settings/`. None may touch the player's own
## `user://settings.cfg`.

const SCRATCH := "user://test_scratch/settings"
const SETTINGS_SCENE := preload("res://Scenes/UI/settings.tscn")
const GAME_MENU_SCENE := preload("res://Scenes/UI/game_menu.tscn")
const GAME_SCENE := preload("res://Scenes/Game/game.tscn")
const MENU_SCENE := preload("res://Scenes/Main/main_menu.tscn")
const NEW_GAME_SCENE := preload("res://Scenes/Main/new_game.tscn")

const EASY := AiPlayer.Difficulty.EASY
const MEDIUM := AiPlayer.Difficulty.MEDIUM
const HARD := AiPlayer.Difficulty.HARD
const Speed := Settings.AnimationSpeed

var _readier := UiReady.new()


func run(t) -> void:
	_test_the_suite_is_on_scratch(t)
	_test_the_defaults(t)
	_test_a_round_trip(t)
	_test_bad_values(t)
	_test_the_settings_in_use(t)
	_test_the_buses(t)
	_test_the_window(t)
	_test_the_screen(t)
	_test_the_screen_applies_at_once(t)
	_test_the_game_menu(t)
	_test_the_game_screen(t)
	_test_the_main_menu(t)
	_test_the_new_game_remembers(t)
	UiFixtures.fresh_settings()


func _test_the_suite_is_on_scratch(t) -> void:
	t.section("settings: the suite never touches the player's own file")
	t.check(Settings.file() != Settings.DEFAULT_PATH and Settings.file().begins_with("user://test_scratch/"),
		"Settings reads and writes a scratch file, not %s" % Settings.DEFAULT_PATH)


func _test_the_defaults(t) -> void:
	t.section("settings: no file gives every default")
	var none := Settings.load_from(_path("none"))
	t.check(none != null, "a missing file still gives settings")
	t.check(none.music_volume == 0.6 and none.sound_volume == 0.8, "music at 60%, sounds at 80%")
	t.check(none.animation_speed == Speed.NORMAL, "animations at normal speed")
	t.check(not none.fullscreen, "in a window")
	t.check(none.players == 4 and none.difficulty == MEDIUM, "a new game of four against Medium")
	t.check(not none.leaders, "without the Leaders expansion")


func _test_a_round_trip(t) -> void:
	t.section("settings: every value survives a restart")
	# Two sets, each value away from its default and from the other set's,
	# so a value written or read as another one shows.
	var cases: Array = [
		[0.0, 1.0, Speed.FAST, true, 7, HARD],
		[1.0, 0.25, Speed.OFF, false, 3, EASY],
	]
	for case: Array in cases:
		var path := _path("round_trip")
		var written := Settings.new()
		written.music_volume = case[0]
		written.sound_volume = case[1]
		written.animation_speed = case[2]
		written.fullscreen = case[3]
		written.players = case[4]
		written.difficulty = case[5]
		t.check(written.save_to(path), "written")
		var read := Settings.load_from(path)
		t.check(read.music_volume == case[0], "music %s read back" % case[0])
		t.check(read.sound_volume == case[1], "sounds %s read back" % case[1])
		t.check(read.animation_speed == case[2], "animation speed %s read back" % Speed.find_key(case[2]))
		t.check(read.fullscreen == case[3], "fullscreen %s read back" % case[3])
		t.check(read.players == case[4], "%d players read back" % case[4])
		t.check(read.difficulty == case[5], "%s read back" % AiPlayer.Difficulty.find_key(case[5]))
	var text := FileAccess.get_file_as_string(SCRATCH.path_join("round_trip.cfg"))
	t.check(text.contains("\"OFF\"") and text.contains("\"EASY\""),
		"the speed and the level are stored by name, so reordering an enum changes nothing")


func _test_bad_values(t) -> void:
	t.section("settings: a bad value falls back to its default, one value at a time")
	var path := _path("bad")
	_write(path, "[audio]\nmusic=1.5\nsound=\"loud\"\n[display]\nanimation_speed=\"WARP\"\nfullscreen=1\n"
		+ "[new_game]\nplayers=9\nopponents=2\n")
	var bad := Settings.load_from(path)
	t.check(bad.music_volume == 0.6, "a volume over 100% is not kept")
	t.check(bad.sound_volume == 0.8, "nor a volume that is not a number")
	t.check(bad.animation_speed == Speed.NORMAL, "nor a speed with no such name")
	t.check(not bad.fullscreen, "nor a fullscreen that is not true or false")
	t.check(bad.players == 4, "nor nine players")
	t.check(bad.difficulty == MEDIUM, "nor a level given as a number, not a name")

	_write(path, "[audio]\nmusic=-0.1\nsound=nan\n[new_game]\nplayers=2\nopponents=\"HARD\"\n")
	var more := Settings.load_from(path)
	t.check(more.music_volume == 0.6, "a volume under 0 is not kept")
	t.check(more.sound_volume == 0.8, "nor a volume that is nan")
	t.check(more.players == 4, "nor two players")
	t.check(more.difficulty == HARD, "while a good value beside the bad ones is kept")

	_write(path, "[audio]\nmusic=0\nsound=1\n[new_game]\nplayers=\"5\"\n")
	var whole := Settings.load_from(path)
	t.check(whole.music_volume == 0.0 and whole.sound_volume == 1.0,
		"a volume written as a whole number is read as one")
	t.check(whole.players == 4, "but a number of players written as text is not")

	_write(path, "this is [[[ not a settings file")
	var junk := Settings.load_from(path)
	t.check(junk.music_volume == 0.6 and junk.players == 4 and not junk.fullscreen,
		"a file that is not settings gives every default")


func _test_the_settings_in_use(t) -> void:
	t.section("settings: the settings in use are loaded once and saved where they came from")
	var path := _path("in_use")
	var six := Settings.new()
	six.players = 6
	six.save_to(path)
	var previous := Settings.file()
	Settings.use_file(path)
	var first := Settings.current()
	t.check(first.players == 6, "read from the file in use")
	t.check(Settings.current() == first, "and kept, not read again")
	first.players = 5
	t.check(first.save(), "saved")
	t.check(Settings.load_from(path).players == 5, "to that same file")
	Settings.use_file(previous)
	t.check(Settings.current() != first, "a new file forgets the old settings")


func _test_the_buses(t) -> void:
	t.section("settings: the volumes act on the Music and Sound buses")
	var music := AudioServer.get_bus_index(Settings.MUSIC_BUS)
	var sound := AudioServer.get_bus_index(Settings.SOUND_BUS)
	t.check(music > 0 and sound > 0 and music != sound,
		"both buses exist -- default_bus_layout.tres is loaded at start")
	t.check(AudioServer.get_bus_send(music) == &"Master" and AudioServer.get_bus_send(sound) == &"Master",
		"and both play through Master")
	var settings := Settings.new()
	settings.music_volume = 0.3
	settings.sound_volume = 0.7
	settings.apply_audio()
	t.check(is_equal_approx(AudioServer.get_bus_volume_linear(music), 0.3), "music on the Music bus")
	t.check(is_equal_approx(AudioServer.get_bus_volume_linear(sound), 0.7), "sounds on the Sound bus")
	t.check(is_equal_approx(AudioServer.get_bus_volume_linear(0), 1.0), "and Master left alone")
	settings.music_volume = 0.0
	settings.apply_audio()
	t.check(AudioServer.get_bus_volume_linear(music) == 0.0, "0% is silent")
	Settings.new().apply_audio()


func _test_the_window(t) -> void:
	t.section("settings: fullscreen on the window, borderless, desktop only")
	t.check(Settings.offers_fullscreen(), "offered on a desktop that is not simulating a handheld")
	var window := Window.new()
	var settings := Settings.new()
	settings.fullscreen = true
	settings.apply_window(window)
	t.check(window.mode == Window.MODE_FULLSCREEN, "fullscreen is borderless fullscreen, not exclusive")
	settings.fullscreen = false
	settings.apply_window(window)
	t.check(window.mode == Window.MODE_WINDOWED, "and back to a window")
	window.free()


func _test_the_screen(t) -> void:
	t.section("settings screen: shows the settings in use, and opening changes nothing")
	UiFixtures.fresh_settings()
	var view := _view()
	t.check(not view.is_open(), "closed until asked for")
	view.open()
	t.check(view.is_open(), "open when asked")
	t.check(_slider(view, "%Music").value == 60.0 and _label(view, "%MusicValue").text == "60%",
		"music at 60%")
	t.check(_slider(view, "%Sound").value == 80.0 and _label(view, "%SoundValue").text == "80%",
		"sounds at 80%")
	t.check((view.get_node("%AnimationRow") as Control).visible,
		"the animation speed shown, now there are animations (PL4)")
	t.check((view.get_node("%Fullscreen") as CheckButton).visible, "fullscreen offered on a desktop")
	t.check(not (view.get_node("%Fullscreen") as CheckButton).button_pressed, "and off")
	t.check(not FileAccess.file_exists(Settings.file()), "opening the screen writes nothing")

	var settings := Settings.current()
	settings.music_volume = 0.4
	settings.animation_speed = Speed.FAST
	settings.fullscreen = true
	view.open()
	t.check(_slider(view, "%Music").value == 40.0 and _label(view, "%MusicValue").text == "40%",
		"reopened, it shows the settings as they are now")
	var speed: OptionButton = view.get_node("%Animation")
	t.check(speed.get_selected_id() == Speed.FAST, "the speed too")
	t.check((view.get_node("%Fullscreen") as CheckButton).button_pressed, "and fullscreen")
	t.check(not FileAccess.file_exists(Settings.file()), "still without writing anything")

	var closed := [false]
	view.closed.connect(func() -> void: closed[0] = true)
	(view.get_node("%Close") as Button).pressed.emit()
	t.check(not view.is_open() and closed[0], "Close closes it, and says so")
	view.free()


func _test_the_screen_applies_at_once(t) -> void:
	t.section("settings screen: every change is applied and saved as it is made")
	UiFixtures.fresh_settings()
	var view := _view()
	view.open()
	_drag(view, "%Music", 25.0)
	t.check(Settings.current().music_volume == 0.25, "the music slider sets the music volume")
	t.check(is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(Settings.MUSIC_BUS)), 0.25),
		"on the Music bus at once")
	t.check(Settings.load_from(Settings.file()).music_volume == 0.25, "and in the file at once")
	t.check(_label(view, "%MusicValue").text == "25%", "and says so")

	_drag(view, "%Sound", 55.0)
	t.check(Settings.current().sound_volume == 0.55, "the sound slider sets the sound volume")
	t.check(is_equal_approx(AudioServer.get_bus_volume_linear(AudioServer.get_bus_index(Settings.SOUND_BUS)), 0.55),
		"on the Sound bus at once")
	t.check(Settings.load_from(Settings.file()).sound_volume == 0.55, "and in the file at once")
	t.check(Settings.current().music_volume == 0.25, "leaving the music alone")

	(view.get_node("%Fullscreen") as CheckButton).button_pressed = true
	t.check(Settings.current().fullscreen and Settings.load_from(Settings.file()).fullscreen,
		"fullscreen ticked is kept and saved")
	(view.get_node("%Fullscreen") as CheckButton).button_pressed = false
	t.check(not Settings.load_from(Settings.file()).fullscreen, "and unticked")

	var speed: OptionButton = view.get_node("%Animation")
	speed.select(speed.get_item_index(Speed.OFF))
	speed.item_selected.emit(speed.get_item_index(Speed.OFF))
	t.check(Settings.current().animation_speed == Speed.OFF
			and Settings.load_from(Settings.file()).animation_speed == Speed.OFF,
		"a speed chosen is kept and saved")
	view.free()
	Settings.new().apply_audio()


func _test_the_game_menu(t) -> void:
	t.section("game menu: Settings, Rules, Main menu, and a tap outside closes it")
	var menu: GameMenuView = GAME_MENU_SCENE.instantiate()
	_readier.make_ready(menu)
	t.check(not menu.is_open(), "closed until the Menu button")
	var heard: Array[String] = []
	menu.settings_requested.connect(func() -> void: heard.append("settings"))
	menu.main_menu_requested.connect(func() -> void: heard.append("main menu"))
	menu.rules_requested.connect(func() -> void: heard.append("rules"))

	menu.open()
	(menu.get_node("%SettingsButton") as Button).pressed.emit()
	t.check(heard == ["settings"] and not menu.is_open(), "Settings asks for the settings, and closes the menu")
	menu.open()
	(menu.get_node("%RulesButton") as Button).pressed.emit()
	t.check(heard == ["settings", "rules"] and not menu.is_open(), "Rules asks for the rules book, and closes it")
	menu.open()
	(menu.get_node("%MainMenuButton") as Button).pressed.emit()
	t.check(heard == ["settings", "rules", "main menu"] and not menu.is_open(),
		"Main menu asks for the main menu, and closes it")
	menu.open()
	(menu.get_node("%Resume") as Button).pressed.emit()
	t.check(not menu.is_open() and heard.size() == 3, "Back to the game only closes it")

	menu.open()
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	menu._gui_input(tap)
	t.check(not menu.is_open() and heard.size() == 3, "a tap outside closes it, asking for nothing")
	t.check(menu.mouse_filter == Control.MOUSE_FILTER_STOP, "the menu's root catches that tap")
	t.check((menu.get_node("Margins") as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"and nothing over it takes it first")
	for name: String in ["%Resume", "%SettingsButton", "%RulesButton", "%MainMenuButton"]:
		var button: Button = menu.get_node(name)
		t.check(button.custom_minimum_size.y >= 48.0, "%s is big enough to tap" % name)
	menu.free()


func _test_the_game_screen(t) -> void:
	t.section("game screen: the Menu button opens the menu, and Settings the settings")
	UiFixtures.fresh_settings()
	var setup := MatchSetup.new()
	setup.player_count = 3
	setup.seed_value = 5
	var screen: GameController = GAME_SCENE.instantiate()
	screen.configure(setup)
	_readier.make_ready(screen)
	var button: Button = screen.get_node("%MenuButton")
	var menu: GameMenuView = screen.get_node("%GameMenu")
	var settings: SettingsView = screen.get_node("%Settings")
	t.check(button.text == "Menu", "the button is Menu, not Main menu")
	button.pressed.emit()
	t.check(menu.is_open() and not settings.is_open(), "it opens the small menu")
	(menu.get_node("%SettingsButton") as Button).pressed.emit()
	t.check(settings.is_open() and not menu.is_open(), "whose Settings opens the settings")
	t.check(menu.main_menu_requested.is_connected(Callable(screen, "_on_menu_requested")),
		"and whose Main menu goes back to the main menu")
	var rules: RulesBookView = screen.get_node("%RulesBook")
	button.pressed.emit()
	(menu.get_node("%RulesButton") as Button).pressed.emit()
	t.check(rules.is_open() and not menu.is_open(), "and whose Rules opens the rules book")
	t.check(rules.get_index() == settings.get_index() - 1,
		"just under the settings, over the table and every prompt")
	rules.close()
	var chains: Button = screen.get_node("%ChainsButton")
	t.check(chains.visible and chains.custom_minimum_size.y >= 48.0, "a Chains button on the table")
	chains.pressed.emit()
	t.check(rules.is_open() and rules.page() == RulesBookView.Page.CHAINS,
		"which opens the rules book straight on its Chains page")
	t.check(not (screen.get_node("%ScoresButton") as Button).visible, "and no Scores button mid-game")
	t.check(screen.get_child(screen.get_child_count() - 1) == settings,
		"the settings go over everything, the menu included")
	screen.free()


func _test_the_main_menu(t) -> void:
	t.section("main menu: Settings opens the settings")
	var menu: Control = MENU_SCENE.instantiate()
	menu.save_dir = SCRATCH.path_join("no_save")
	SaveStore.delete(menu.save_dir)
	_readier.make_ready(menu)
	var button: Button = menu.get_node("%SettingsButton")
	var settings: SettingsView = menu.get_node("%Settings")
	t.check(button.visible and not settings.is_open(), "a Settings button, the settings closed")
	button.pressed.emit()
	t.check(settings.is_open(), "which opens them")
	var rules_button: Button = menu.get_node("%RulesButton")
	var rules: RulesBookView = menu.get_node("%RulesBook")
	t.check(rules_button.visible and not rules.is_open()
			and rules_button.custom_minimum_size.y >= 48.0, "a Rules button, the book closed")
	rules_button.pressed.emit()
	t.check(rules.is_open() and rules.page() == RulesBookView.Page.GUIDE,
		"which opens the book, at How to play")
	menu.free()


func _test_the_new_game_remembers(t) -> void:
	t.section("new game: the last game's choices are offered again")
	var remembered := UiFixtures.fresh_settings()
	remembered.players = 6
	remembered.difficulty = HARD
	remembered.leaders = true
	var screen: Node = NEW_GAME_SCENE.instantiate()
	_readier.make_ready(screen)
	var chosen := screen.call("setup") as MatchSetup
	t.check(chosen.player_count == 6 and chosen.difficulty == HARD and chosen.leaders, "the screen opens on them")
	screen.free()

	UiFixtures.fresh_settings()
	var starting: Node = NEW_GAME_SCENE.instantiate()
	_readier.make_ready(starting)
	var setup := MatchSetup.new()
	setup.player_count = 5
	setup.difficulty = EASY
	setup.leaders = true
	var game: GameController = starting.call("game_for", setup)
	t.check(Settings.current().players == 5 and Settings.current().difficulty == EASY,
		"a game started remembers its choices")
	var on_disk := Settings.load_from(Settings.file())
	t.check(on_disk.players == 5 and on_disk.difficulty == EASY, "in the file, for the next run")
	t.check(on_disk.leaders and Settings.current().leaders, "Leaders too")
	game.free()
	starting.free()


func _view() -> SettingsView:
	var view: SettingsView = SETTINGS_SCENE.instantiate()
	_readier.make_ready(view)
	return view


## A slider moved as a player moves it. Out of a tree a Range takes the value
## but does not emit `value_changed` (verified on 4.7.2), so it is emitted
## here by hand; that a real drag reaches the handler is checked in a real tree.
func _drag(view: Node, name: String, value: float) -> void:
	var slider := _slider(view, name)
	slider.value = value
	slider.value_changed.emit(slider.value)


func _slider(view: Node, name: String) -> HSlider:
	return view.get_node(name)


func _label(view: Node, name: String) -> Label:
	return view.get_node(name)


func _path(name: String) -> String:
	var path := SCRATCH.path_join(name + ".cfg")
	DirAccess.remove_absolute(path)
	return path


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
