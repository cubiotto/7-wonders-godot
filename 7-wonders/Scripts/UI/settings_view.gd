class_name SettingsView
extends Control

## The settings screen (PL3), over the main menu or over the game.
##
## Every change is applied and written the moment it is made -- a volume as
## the slider moves, fullscreen as it is ticked -- so there is no *Apply* and
## nothing to lose by closing. It edits `Settings.current()`, which is what the
## rest of the game reads.
##
## Modal like the prompts: what is under it cannot be touched until *Close*.

signal closed

## The animation speed: hidden in PL3, when it did nothing yet -- a control that
## changes nothing looks broken, the owner said -- and shown since PL4, whose
## animations it sets.
const SHOWS_ANIMATION_SPEED := true

const SPEED_NAMES: PackedStringArray = ["Off", "Normal", "Fast"]

@onready var _player_name: LineEdit = %PlayerName
@onready var _server: LineEdit = %Server
@onready var _music: HSlider = %Music
@onready var _music_value: Label = %MusicValue
@onready var _sound: HSlider = %Sound
@onready var _sound_value: Label = %SoundValue
@onready var _animation_row: Control = %AnimationRow
@onready var _animation: OptionButton = %Animation
@onready var _fullscreen: CheckButton = %Fullscreen
@onready var _version: Label = %Version
@onready var _close: Button = %Close


func _ready() -> void:
	# Indexed by Settings.AnimationSpeed, so the item id *is* the speed.
	for speed: int in Settings.AnimationSpeed.values():
		_animation.add_item(SPEED_NAMES[speed], speed)
	_animation_row.visible = SHOWS_ANIMATION_SPEED
	_fullscreen.visible = Settings.offers_fullscreen()
	_player_name.text_changed.connect(_on_name_changed)
	_server.placeholder_text = "The game's own server" if not ServerAddress.built_in.is_empty() \
		else "192.168.1.5 or host:port"
	_server.text_changed.connect(_on_server_changed)
	_music.value_changed.connect(_on_music_changed)
	_sound.value_changed.connect(_on_sound_changed)
	_animation.item_selected.connect(_on_animation_selected)
	_fullscreen.toggled.connect(_on_fullscreen_toggled)
	# The game's version, at the foot of the screen (2026-09-28).
	_version.text = "7 Wonders -- " + GameVersion.text()
	_close.pressed.connect(close)
	_refresh()


## Shows the settings as they are now. Safe before the node is ready.
func open() -> void:
	visible = true
	_refresh()


func close() -> void:
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


## The name, saved as it is typed -- but only while it is one: an empty box
## or a control character keeps the name that was, and the box shows it
## again next time the screen opens.
func _on_name_changed(text: String) -> void:
	if TableProtocol.name_problem(text) != "":
		return
	var settings := Settings.current()
	settings.player_name = text.strip_edges()
	settings.save()


## The server *Play Online* goes to, saved as it is typed while it is an
## address -- or empty, which means the game's own server (ON7b).
func _on_server_changed(text: String) -> void:
	if not text.strip_edges().is_empty() and ServerAddress.url_for(text).is_empty():
		return
	var settings := Settings.current()
	settings.online_address = text.strip_edges()
	settings.save()


func _on_music_changed(value: float) -> void:
	var settings := Settings.current()
	settings.music_volume = value / 100.0
	settings.apply_audio()
	settings.save()
	_music_value.text = _percent(value)


func _on_sound_changed(value: float) -> void:
	var settings := Settings.current()
	settings.sound_volume = value / 100.0
	settings.apply_audio()
	settings.save()
	_sound_value.text = _percent(value)


func _on_animation_selected(index: int) -> void:
	var settings := Settings.current()
	settings.animation_speed = _animation.get_item_id(index) as Settings.AnimationSpeed
	settings.save()


func _on_fullscreen_toggled(on: bool) -> void:
	var settings := Settings.current()
	settings.fullscreen = on
	settings.save()
	# Out of a tree -- in a test -- there is no window to change.
	if is_inside_tree():
		settings.apply_window(get_window())


## The controls set without their signals: opening the screen is not a change.
func _refresh() -> void:
	# The @onready reference is the guard, not `is_node_ready()`. docs/15.
	if _music == null:
		return
	var settings := Settings.current()
	_player_name.text = settings.player_name
	_server.text = settings.online_address
	_music.set_value_no_signal(roundf(settings.music_volume * 100.0))
	_sound.set_value_no_signal(roundf(settings.sound_volume * 100.0))
	_music_value.text = _percent(_music.value)
	_sound_value.text = _percent(_sound.value)
	_animation.select(_animation.get_item_index(settings.animation_speed))
	_fullscreen.set_pressed_no_signal(settings.fullscreen)


static func _percent(value: float) -> String:
	return "%d%%" % roundi(value)
