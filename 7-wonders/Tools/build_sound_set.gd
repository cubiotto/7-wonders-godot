extends SceneTree

## Builds res://Resources/Audio/sound_set.tres: which sound files play for
## each cue, and the music (PL5). Run headless:
##
##   godot --headless --path <project> --script res://Tools/build_sound_set.gd
##
## **Edit this file, not the .tres** -- the next run overwrites it. To change a
## sound, change its file name below and run this again.
##
## Every file is from the owner's downloads in Assets/Audio/: the three Kenney
## packs are CC0 (their License.txt beside them); the music is from Pixabay,
## free for commercial use (the owner confirmed, 2026-09-25).

const OUT := "res://Resources/Audio/sound_set.tres"
const CASINO := "res://Assets/Audio/kenney_casino-audio/Audio/"
const RPG := "res://Assets/Audio/kenney_rpg-audio/Audio/"
const UI := "res://Assets/Audio/kenney_ui-audio/Audio/"
const MUSIC := "res://Assets/Audio/Music/backgroundmusicmaster-ancient-histroy-445402.mp3"

## Cue -> files. The names are `SoundPlan`'s.
const FILES := {
	&"card_slide": [CASINO + "card-slide-1.ogg", CASINO + "card-slide-2.ogg", CASINO + "card-slide-3.ogg",
		CASINO + "card-slide-4.ogg", CASINO + "card-slide-5.ogg", CASINO + "card-slide-6.ogg",
		CASINO + "card-slide-7.ogg", CASINO + "card-slide-8.ogg"],
	&"card_place": [CASINO + "card-place-1.ogg", CASINO + "card-place-2.ogg", CASINO + "card-place-3.ogg",
		CASINO + "card-place-4.ogg"],
	&"stage": [RPG + "doorClose_1.ogg", RPG + "doorClose_2.ogg", RPG + "doorClose_3.ogg", RPG + "doorClose_4.ogg"],
	&"sell": [CASINO + "card-shove-1.ogg", CASINO + "card-shove-2.ogg", CASINO + "card-shove-3.ogg",
		CASINO + "card-shove-4.ogg"],
	&"coins": [RPG + "handleCoins.ogg", RPG + "handleCoins2.ogg"],
	&"age_end": [RPG + "drawKnife1.ogg", RPG + "drawKnife2.ogg", RPG + "drawKnife3.ogg"],
	&"click": [UI + "click1.ogg", UI + "click2.ogg", UI + "click3.ogg"],
}


func _initialize() -> void:
	var sounds := SoundSet.new()
	var missing: Array[String] = []
	for cue: StringName in FILES:
		var streams: Array = []
		for path: String in FILES[cue]:
			var stream := load(path) as AudioStream
			if stream == null:
				missing.append(path)
			else:
				streams.append(stream)
		sounds.cues[cue] = streams
	sounds.music = load(MUSIC) as AudioStream
	if sounds.music == null:
		missing.append(MUSIC)
	if not missing.is_empty():
		print("build_sound_set: not found: " + ", ".join(missing))
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT.get_base_dir()))
	var err := ResourceSaver.save(sounds, OUT)
	print("build_sound_set: %d cues, saved %s (%s)" % [sounds.cues.size(), OUT, error_string(err)])
	quit(0 if err == OK else 1)
