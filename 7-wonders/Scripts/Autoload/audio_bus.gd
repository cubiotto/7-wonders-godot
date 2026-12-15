extends Node

## The game's sound: the music, and the short sounds played on events (PL5).
##
## An **autoload** -- a node Godot creates once at startup, beside the first
## scene, and keeps for as long as the game runs. That is why it exists: a
## music player inside a screen would stop and restart at every scene change.
## Registered as `AudioBus` in Project Settings -> Globals (the owner did,
## 2026-09-25).
##
## What it does, all from `Resources/Audio/sound_set.tres` (`SoundSet`):
##   * **the music** starts when the game does and loops, on the Music bus;
##   * **a cue** -- `play(SoundPlan.COINS)` -- is one of that cue's sounds at
##     random, on the Sound bus, now or after a delay (the controller times
##     a turn's cues to its animations, `SoundPlan`);
##   * **every button clicks**: each `BaseButton` that enters the tree has its
##     `pressed` joined to the click cue, so no screen has to remember to.
##
## Two shapes, both borrowed from the Logger for the same reasons:
##
## There is no `class_name`: a global class and an autoload of the same name
## is a parse error in 4.7 ("hides an autoload singleton").
##
## The calls are static and reached by `preload()`, not by the autoload name,
## which a `--script` run -- the test suite -- never registers. The node keeps
## a static reference to itself once it is ready; until then every call does
## nothing, which is what the suite's game screens get.
##
## Volumes are not set here: the players play into the Music and Sound buses
## (`Settings.MUSIC_BUS`, `SOUND_BUS`), whose volumes `Settings` sets.

const Log := preload("res://Scripts/Autoload/logger.gd")
const SOUND_SET := preload("res://Resources/Audio/sound_set.tres")

## How many short sounds can overlap -- a card landing while coins tick.
const SOUND_VOICES := 6

static var _instance: Node = null

var _music := AudioStreamPlayer.new()
var _sounds: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	# Plays on through a paused tree and every scene change.
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	_music.bus = Settings.MUSIC_BUS
	add_child(_music)
	for voice in SOUND_VOICES:
		var player := AudioStreamPlayer.new()
		player.bus = Settings.SOUND_BUS
		add_child(player)
		_sounds.append(player)
	_instance = self
	get_tree().node_added.connect(click_on_press)
	play_music(SOUND_SET.music)
	Log.info("audio: ready, %d cues, music %s" % [SOUND_SET.cues.size(), SOUND_SET.music.resource_path.get_file()])


func _exit_tree() -> void:
	# Let go of the music as the game quits: a stream still playing is still
	# held, and 4.7.2 reports it leaked at exit.
	_music.stop()
	_music.stream = null
	if _instance == self:
		_instance = null


## Whether the autoload is running -- false in the test suite.
static func is_active() -> bool:
	return _instance != null


## One of `cue`'s sounds, `delay` seconds from now, `volume_db` louder or
## quieter than it was recorded. Whether one was started or set to start:
## false without the autoload, or for a cue with no sounds.
static func play(cue: StringName, delay: float = 0.0, volume_db: float = 0.0) -> bool:
	if _instance == null:
		return false
	var stream: AudioStream = SOUND_SET.pick(cue, _instance._rng)
	if stream == null:
		return false
	if delay <= 0.0:
		play_sound(stream, volume_db)
		return true
	var timer: SceneTreeTimer = _instance.get_tree().create_timer(delay)
	timer.timeout.connect(play_sound.bind(stream, volume_db))
	return true


## A turn's cues, each at its time.
static func play_cues(cues: Array[SoundPlan.Cue]) -> void:
	for cue: SoundPlan.Cue in cues:
		play(cue.sound, cue.delay, cue.volume_db)


## Starts `stream` as the music, looping, unless it is already what plays.
static func play_music(stream: AudioStream) -> void:
	if _instance == null or stream == null:
		return
	var music: AudioStreamPlayer = _instance._music
	if music.stream == stream and music.playing:
		return
	# The file is imported as it was downloaded, not looping; the music loops.
	if "loop" in stream:
		stream.set("loop", true)
	music.stream = stream
	music.play()


static func stop_music() -> void:
	if _instance != null:
		(_instance._music as AudioStreamPlayer).stop()


## Plays one short sound on the next free voice, the oldest if none is free.
static func play_sound(stream: AudioStream, volume_db: float = 0.0) -> void:
	if _instance == null or stream == null:
		return
	var voices: Array[AudioStreamPlayer] = _instance._sounds
	var voice: AudioStreamPlayer = null
	for player: AudioStreamPlayer in voices:
		if not player.playing:
			voice = player
			break
	if voice == null:
		voice = voices[_instance._next_voice]
		_instance._next_voice = (_instance._next_voice + 1) % voices.size()
	voice.stream = stream
	voice.volume_db = volume_db
	voice.play()


## Joins a button's press to the click. Called for every node entering the
## tree; anything but a button is left alone. Public so the suite can hand it
## a button without a tree.
static func click_on_press(node: Node) -> void:
	var button := node as BaseButton
	if button == null or button.pressed.is_connected(_click):
		return
	button.pressed.connect(_click)


static func _click() -> void:
	play(SoundPlan.CLICK)
