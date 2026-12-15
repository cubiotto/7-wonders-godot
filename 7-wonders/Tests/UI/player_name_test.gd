class_name PlayerNameTest
extends RefCounted

## The player's name (ON5, the owner's decisions 2026-09-26): asked for at
## first launch by `NameScreen`, kept in `Settings`, changed in the settings
## screen, and how the table shows it -- the player's name with the city
## after it online, the city alone in single-player, "Easy AI" for an AI.
##
## `Settings` is on the runner's scratch file; the round trip writes under
## `user://test_scratch/`.

const NAME_SCENE := preload("res://Scenes/Main/name_screen.tscn")
const SETTINGS_SCENE := preload("res://Scenes/UI/settings.tscn")
const RHODES := preload("res://Data/Wonders/rhodos_a.tres")
const PATH := "user://test_scratch/player_name.cfg"
const AREA_SCENE := preload("res://Scenes/Game/player_area.tscn")
const STRIP_SCENE := preload("res://Scenes/Game/player_strip.tscn")

var _readier := UiReady.new()


func run(t) -> void:
	_test_the_setting(t)
	_test_when_a_name_is_asked_for(t)
	_test_the_name_screen(t)
	_test_the_settings_field(t)
	_test_how_a_seat_is_named(t)
	_test_the_caption(t)
	_test_the_seat_labels(t)
	_test_the_name_on_screen(t)
	UiFixtures.fresh_settings()


func _test_the_setting(t) -> void:
	t.section("player name: kept in the settings file")
	t.check(Settings.new().player_name == "", "none until one is chosen")
	DirAccess.remove_absolute(PATH)
	var written := Settings.new()
	written.player_name = "Lan"
	written.save_to(PATH)
	t.check(Settings.load_from(PATH).player_name == "Lan", "read back after a restart")
	_write("[player]\nname=42\n")
	t.check(Settings.load_from(PATH).player_name == "", "a number in its place reads as no name")
	_write("[player]\nname=\"%s\"\n" % "x".repeat(101))
	t.check(Settings.load_from(PATH).player_name == "", "and so does a runaway length")


func _test_when_a_name_is_asked_for(t) -> void:
	t.section("player name: the first launch asks, later ones do not")
	var settings := Settings.new()
	t.check(NameScreen.needs_name(settings), "asked for when there is none")
	settings.player_name = "   "
	t.check(NameScreen.needs_name(settings), "and when it is only spaces")
	settings.player_name = "x".repeat(21)
	t.check(NameScreen.needs_name(settings), "and when it is longer than a table allows")
	settings.player_name = "Lan"
	t.check(not NameScreen.needs_name(settings), "not asked once there is one")


func _test_the_name_screen(t) -> void:
	t.section("name screen: no way past it without a name")
	UiFixtures.fresh_settings()
	var screen: NameScreen = NAME_SCENE.instantiate()
	_readier.make_ready(screen)
	var box: LineEdit = screen.get_node("%PlayerName")
	var go: Button = screen.get_node("%Continue")
	var message: Label = screen.get_node("%Message")
	t.check(box.max_length == TableProtocol.MAX_NAME_LENGTH, "the box holds no more than a table allows")
	t.check(go.disabled and message.text == "", "Continue is off at first, with nothing said")
	_type(box, "   ")
	t.check(go.disabled and message.text == "", "spaces are not a name, and nothing is said about them")
	t.check(not screen.accept(), "accepting spaces does nothing")
	t.check(message.text != "" and Settings.current().player_name == "", "but says why, and saves nothing")
	_type(box, "Li\u0007n")
	t.check(go.disabled and message.text.contains("control"), "a control character is refused, saying so")
	_type(box, "  Hieu ")
	t.check(not go.disabled and message.text == "", "a name turns Continue on")
	t.check(screen.accept(), "and is accepted")
	t.check(Settings.current().player_name == "Hieu", "trimmed and in use")
	t.check(Settings.load_from(Settings.file()).player_name == "Hieu", "and saved")
	screen.free()


func _test_the_settings_field(t) -> void:
	t.section("settings screen: the name is changed there")
	UiFixtures.fresh_settings()
	Settings.current().player_name = "Hieu"
	var view: SettingsView = SETTINGS_SCENE.instantiate()
	_readier.make_ready(view)
	view.open()
	var box: LineEdit = view.get_node("%PlayerName")
	t.check(box.text == "Hieu", "shows the name in use")
	_type(box, "Lan ")
	t.check(Settings.current().player_name == "Lan", "a new name is taken as it is typed, trimmed")
	t.check(Settings.load_from(Settings.file()).player_name == "Lan", "and saved")
	_type(box, "")
	t.check(Settings.current().player_name == "Lan", "emptying the box keeps the name that was")
	view.open()
	t.check(box.text == "Lan", "which the box shows again when reopened")
	view.free()


func _test_how_a_seat_is_named(t) -> void:
	t.section("seat snapshot: online by the player's name, else by the city")
	var seat := SeatSnapshot.new()
	seat.wonder = RHODES
	t.check(seat.display_name() == "The Colossus of Rhodes", "single-player: the city")
	t.check(seat.name_and_city() == "The Colossus of Rhodes", "with nothing after it")
	seat.player_name = "Lan"
	t.check(seat.display_name() == "Lan", "online: the player's name")
	t.check(seat.name_and_city() == "Lan (The Colossus of Rhodes)", "with the city after it")


func _test_the_caption(t) -> void:
	t.section("board caption: the city goes under an online player's name")
	var seat := SeatSnapshot.new()
	seat.wonder = RHODES
	t.check(PlayerAreaView.caption_line("Left neighbour", seat) == "Left neighbour",
		"single-player: the caption alone, the city being the heading")
	t.check(PlayerAreaView.caption_line("", null) == "", "no seat, no caption")
	seat.player_name = "Lan"
	t.check(PlayerAreaView.caption_line("Left neighbour", seat) == "Left neighbour -- The Colossus of Rhodes",
		"online: the caption, then the city")
	t.check(PlayerAreaView.caption_line("", seat) == "The Colossus of Rhodes", "or the city alone")


func _test_the_seat_labels(t) -> void:
	t.section("online table: a seat is its player's name, or its AI's level")
	t.check(RemoteMatch.seat_label({"kind": TableProtocol.KIND_HUMAN, "name": "Lan"}) == "Lan", "a person")
	t.check(RemoteMatch.seat_label({"kind": TableProtocol.KIND_AI, "level": "EASY"}) == "Easy AI", "Easy AI")
	t.check(RemoteMatch.seat_label({"kind": TableProtocol.KIND_AI, "level": "HARD"}) == "Hard AI", "Hard AI")
	t.check(RemoteMatch.seat_label({"kind": TableProtocol.KIND_OPEN}) == "", "an open seat, nothing")


func _test_the_name_on_screen(t) -> void:
	t.section("player name: drawn on the board and the strip")
	var easy := AiPlayer.Difficulty.EASY
	var seat: SeatSnapshot = Match.create(3, 0, [easy, easy, easy], 2).snapshots()[1]
	seat.player_name = "Lan"
	var area: PlayerAreaView = AREA_SCENE.instantiate()
	_readier.make_ready(area)
	area.show_seat(seat, "Left neighbour")
	t.check((area.get_node("%Name") as Label).text == "Lan", "the board is headed by the name: %s" % (area.get_node("%Name") as Label).text)
	area.free()
	var strip: PlayerStripView = STRIP_SCENE.instantiate()
	_readier.make_ready(strip)
	strip.show_seat(seat)
	var strip_text := (strip.get_node("%Name") as Label).text
	t.check(strip_text == "Lan (%s)" % seat.city_name(), "the strip, by name and city: %s" % strip_text)
	strip.free()


## Typed as a player types: out of a tree a LineEdit takes `text` without
## emitting `text_changed`, so it is emitted here.
func _type(box: LineEdit, text: String) -> void:
	box.text = text
	box.text_changed.emit(box.text)


func _write(text: String) -> void:
	DirAccess.make_dir_recursive_absolute(PATH.get_base_dir())
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()
