class_name Settings
extends RefCounted

## The player's settings, kept in `user://settings.cfg` between runs (PL3).
##
## Not an autoload: nothing here needs a node. The values are read where they
## are needed -- `current()` loads the file once and keeps it -- and applied
## where they live: the volumes on the audio buses, fullscreen on the window.
## A screen that changes a value calls `save()` and the matching `apply_*()`
## at once, so every change takes effect as it is made and survives a restart.
##
## **Nothing in the file is trusted.** A value that is missing, of the wrong
## type or out of range falls back to its default, one value at a time; a file
## that is not a settings file at all gives every default. The file is the
## player's to break -- it is plain text in their user folder.
##
## **The tests never touch the player's file.** `Tests/run_tests.gd` calls
## `use_file()` with a scratch path before any suite runs, and a suite checks
## that it did.

const DEFAULT_PATH := "user://settings.cfg"

## The two buses the volumes act on, defined in `res://default_bus_layout.tres`
## (built by `Tools/build_bus_layout.gd` from these names). Both send to Master.
const MUSIC_BUS := &"Music"
const SOUND_BUS := &"Sound"

## Stored by name in the file, so reordering this cannot change a setting.
enum AnimationSpeed { OFF, NORMAL, FAST }

const DEFAULT_MUSIC_VOLUME := 0.6
const DEFAULT_SOUND_VOLUME := 0.8
const DEFAULT_ANIMATION_SPEED := AnimationSpeed.NORMAL
const DEFAULT_PLAYERS := 4
const DEFAULT_DIFFICULTY := AiPlayer.Difficulty.MEDIUM

static var _file := DEFAULT_PATH
static var _current: Settings = null

## 0 (silent) to 1 (full), as the slider shows it.
var music_volume := DEFAULT_MUSIC_VOLUME
var sound_volume := DEFAULT_SOUND_VOLUME
## Stored now, used from PL4; the settings screen shows it from then.
var animation_speed: AnimationSpeed = DEFAULT_ANIMATION_SPEED
var fullscreen := false
## The new-game screen's last choices, remembered when a game starts.
var players := DEFAULT_PLAYERS
var difficulty: AiPlayer.Difficulty = DEFAULT_DIFFICULTY
## The new-game screen's Leaders switch, last chosen (LD8a).
var leaders := false
## The player's name, asked for at first launch and shown to others online;
## changeable in Settings. "" until chosen, which sends `Boot` to the name screen.
var player_name := ""
## The online screen's last server address (ON5), remembered on connecting.
var online_address := ""
## The last online table this device played at (ON6), filled into the
## join box so rejoining after the app was closed is one tap. "" after the
## game ends.
var online_table := ""

## This device's key (ON6): made once, sent with every create and join, and
## how the server knows a seat is this device's. Read it by `device_key()`.
var _device_key := ""


## Where `current()` and `save()` read and write. The test runner points this
## at a scratch file; the game never calls it. Forgets the loaded settings.
static func use_file(path: String) -> void:
	_file = path
	_current = null


static func file() -> String:
	return _file


## The settings in use, loaded from `file()` the first time they are asked for.
static func current() -> Settings:
	if _current == null:
		_current = load_from(_file)
	return _current


## Reads a file, with a default for anything missing or bad. Never null.
static func load_from(path: String) -> Settings:
	var settings := Settings.new()
	var config := ConfigFile.new()
	if not FileAccess.file_exists(path) or config.load(path) != OK:
		return settings
	settings.music_volume = _volume(config, "audio", "music", DEFAULT_MUSIC_VOLUME)
	settings.sound_volume = _volume(config, "audio", "sound", DEFAULT_SOUND_VOLUME)
	settings.animation_speed = _named(config, "display", "animation_speed",
		AnimationSpeed, DEFAULT_ANIMATION_SPEED) as AnimationSpeed
	var full: Variant = _value(config, "display", "fullscreen")
	settings.fullscreen = full if full is bool else false
	var count: Variant = _value(config, "new_game", "players")
	settings.players = count if count is int and count >= Enums.MIN_PLAYERS \
		and count <= Enums.MAX_PLAYERS else DEFAULT_PLAYERS
	settings.difficulty = _named(config, "new_game", "opponents",
		AiPlayer.Difficulty, DEFAULT_DIFFICULTY) as AiPlayer.Difficulty
	var with_leaders: Variant = _value(config, "new_game", "leaders")
	settings.leaders = with_leaders if with_leaders is bool else false
	settings.online_address = _text(config, "online", "address")
	settings.player_name = _text(config, "player", "name")
	var table := _text(config, "online", "table")
	settings.online_table = table if TableProtocol.is_code(table) else ""
	var key := _text(config, "player", "key")
	settings._device_key = key if TableProtocol.is_key(key) else ""
	return settings


## Writes every value. False if the file could not be written.
func save_to(path: String) -> bool:
	var config := ConfigFile.new()
	config.set_value("audio", "music", music_volume)
	config.set_value("audio", "sound", sound_volume)
	config.set_value("display", "animation_speed", AnimationSpeed.find_key(animation_speed))
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("new_game", "players", players)
	config.set_value("new_game", "opponents", AiPlayer.Difficulty.find_key(difficulty))
	config.set_value("new_game", "leaders", leaders)
	config.set_value("online", "address", online_address)
	config.set_value("online", "table", online_table)
	config.set_value("player", "name", player_name)
	config.set_value("player", "key", _device_key)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	return config.save(path) == OK


## This device's key, made the first time it is asked for: 16 random bytes
## as 32 hex digits, from the system's secure generator. Saved at once when
## these are the settings in use, so it never changes between launches.
func device_key() -> String:
	if not TableProtocol.is_key(_device_key):
		_device_key = Crypto.new().generate_random_bytes(TableProtocol.KEY_LENGTH / 2).hex_encode()
		if self == _current:
			save()
	return _device_key


## `save_to(file())`.
func save() -> bool:
	return save_to(_file)


## Both volumes onto their buses. A bus that does not exist is skipped.
func apply_audio() -> void:
	for bus: StringName in [MUSIC_BUS, SOUND_BUS]:
		var index := AudioServer.get_bus_index(bus)
		if index >= 0:
			AudioServer.set_bus_volume_linear(index, music_volume if bus == MUSIC_BUS else sound_volume)


## Fullscreen or windowed, where fullscreen is offered at all. Borderless
## fullscreen (`MODE_FULLSCREEN`), the owner's choice over exclusive: the
## monitor's resolution never changes and switching away is instant.
func apply_window(window: Window) -> void:
	if not offers_fullscreen():
		return
	var mode := Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
	if window.mode != mode:
		window.mode = mode


## Desktop only: a handheld is always full screen, and a PC simulating one
## (`-- --screen=`, docs/15 *ScreenFit*) needs its window the simulated size,
## and the editor's Game view refuses anything but windowed.
static func offers_fullscreen() -> bool:
	return not OS.has_feature("mobile") and not OS.has_feature("embedded_in_editor") \
		and ScreenFit.parse_screen(OS.get_cmdline_user_args()) == null


## The value, or null when the file does not have it. Asked first, because
## `get_value()` with a null default prints an engine error for a missing key.
static func _value(config: ConfigFile, section: String, key: String) -> Variant:
	return config.get_value(section, key) if config.has_section_key(section, key) else null


## A number from 0 to 1. The file may hold a whole number, or a `nan`, which
## ConfigFile reads as a float -- and which the range check turns away by
## itself, as it does an `inf`: every comparison with `nan` is false.
static func _volume(config: ConfigFile, section: String, key: String, fallback: float) -> float:
	var value: Variant = _value(config, section, key)
	if not (value is float or value is int):
		return fallback
	var volume := float(value)
	return volume if volume >= 0.0 and volume <= 1.0 else fallback


## An enum value stored by its name.
static func _named(config: ConfigFile, section: String, key: String,
		names: Dictionary, fallback: int) -> int:
	var value: Variant = _value(config, section, key)
	return names[value] if value is String and names.has(value) else fallback


## Short text, or "" for anything else: an address or a name typed once.
static func _text(config: ConfigFile, section: String, key: String) -> String:
	var value: Variant = _value(config, section, key)
	return value if value is String and (value as String).length() <= 100 else ""
