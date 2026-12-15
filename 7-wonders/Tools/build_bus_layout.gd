extends SceneTree

## Builds res://default_bus_layout.tres, the game's audio buses. Run headless:
##
##   godot --headless --path <project> --script res://Tools/build_bus_layout.gd
##
## **Edit this file, not the .tres** -- the next run overwrites it.
##
## A bus is a channel sounds are played into, with its own volume; every bus
## ends in Master, the speakers. Two, so the player can turn the music down
## without losing the card sounds: Music and Sound, both sending to Master.
## Their names come from `Settings`, whose volume sliders act on them.
##
## The file sits at the project's root, not in Resources/, because that is
## where Godot looks for it by default (`audio/buses/default_bus_layout`):
## anywhere else would mean changing project.godot. Loaded at every start.

const OUT := "res://default_bus_layout.tres"


func _initialize() -> void:
	# From Master alone: a run after the first starts with this file's buses.
	AudioServer.bus_count = 1
	for bus: StringName in [Settings.MUSIC_BUS, Settings.SOUND_BUS]:
		AudioServer.add_bus()
		var index := AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, bus)
		AudioServer.set_bus_send(index, &"Master")
	var err := ResourceSaver.save(AudioServer.generate_bus_layout(), OUT)
	print("build_bus_layout: saved %s (%s)" % [OUT, error_string(err)])
	quit(0 if err == OK else 1)
