extends Control

## The first scene the game runs. Makes true the few things that have to be
## true before any screen exists, then hands over to the menu.
##
## Why a boot scene at all, rather than starting at the menu: the window's
## minimum size cannot be set in Project Settings. 4.7 has no such entry --
## `display/window/size/` carries the viewport size, the mode and the resize
## flags, and nothing else -- so `Window.min_size` has to be assigned by
## running code, before the player can drag anything. This is also where
## preloading belongs once there is something worth preloading.

## The Logger is reached through its script rather than through its autoload
## name. Both work in a running game, but only this one compiles under
## `--script`, which is how the test suite runs. See Scripts/Autoload/logger.gd.
const Log := preload("res://Scripts/Autoload/logger.gd")

const MAIN_MENU := preload("res://Scenes/Main/main_menu.tscn")
const NAME_SCREEN := preload("res://Scenes/Main/name_screen.tscn")

## By its script, as the Logger is, so this compiles under `--script` too.
const AudioBusScript := preload("res://Scripts/Autoload/audio_bus.gd")

## Half the 1920x1080 base viewport. Below this the layout stops surviving, so
## the window cannot be dragged smaller.
const MIN_WINDOW_SIZE := Vector2i(960, 540)


func _ready() -> void:
	# `-- --server` (ON4): no screens and no sound, only the server.
	if ServerMain.wants_server(OS.get_cmdline_user_args()):
		Log.info("boot: server mode")
		AudioBusScript.stop_music()
		get_tree().change_scene_to_node.call_deferred(ServerMain.new())
		return
	# Not inside the editor's Game view, which sizes the window to its own
	# panel: a minimum larger than the panel put the pointer's clicks a little
	# above what they touched (found by the owner, 2026-09-26).
	if OS.has_feature("embedded_in_editor"):
		Log.info("boot: running in the editor's Game view; no minimum window size")
	else:
		get_window().min_size = MIN_WINDOW_SIZE
		Log.info("boot: minimum window size set to %dx%d" % [MIN_WINDOW_SIZE.x, MIN_WINDOW_SIZE.y])
	_fit_screen()
	_apply_settings()
	# The first launch asks for the player's name before anything else (the
	# owner's decision, 2026-09-26); every later one opens the menu.
	if NameScreen.needs_name(Settings.current()):
		Log.info("boot: no name chosen yet; asking for one")
		get_tree().change_scene_to_packed.call_deferred(NAME_SCREEN)
		return
	Log.info("boot: opening the main menu")
	# Deferred, not direct. Changing scene from `_ready()` makes the tree drop
	# the current scene while it is still in the middle of adding this node,
	# and 4.7.2 refuses: "Parent node is busy adding/removing children". The
	# switch happens anyway, with an engine error printed each launch.
	get_tree().change_scene_to_packed.call_deferred(MAIN_MENU)


## The saved settings, in force before the first screen: the volumes on
## their buses and, on a desktop, fullscreen. After `_fit_screen()`, so a
## simulated handheld keeps the window size it was given.
func _apply_settings() -> void:
	var settings := Settings.current()
	settings.apply_audio()
	settings.apply_window(get_window())
	Log.info("boot: settings from %s, music %d%%, sounds %d%%, %s" % [Settings.file(),
		roundi(settings.music_volume * 100.0), roundi(settings.sound_volume * 100.0),
		"fullscreen" if settings.fullscreen and Settings.offers_fullscreen() else "windowed"])


## Draws the UI at a size a hand can use: on a handheld, or a PC simulating
## one with `-- --screen=WxH@DPI`, the canvas is scaled by the screen's
## physical width. A desktop is left exactly as designed. See `ScreenFit`.
func _fit_screen() -> void:
	var window := get_window()
	var screen := ScreenFit.parse_screen(OS.get_cmdline_user_args())
	if screen != null:
		window.size = ScreenFit.simulation_window(screen, ScreenFit.SIMULATION_MAX_WINDOW)
		Log.info("boot: simulating a %dx%d screen at %.0f dpi in a %dx%d window" % [
			screen.size.x, screen.size.y, screen.dpi, window.size.x, window.size.y])
	elif OS.has_feature("mobile"):
		screen = ScreenFit.Screen.new(DisplayServer.screen_get_size(), DisplayServer.screen_get_dpi())
	else:
		return
	var canvas_width := ScreenFit.canvas_width_for(screen)
	ScreenFit.apply(window, canvas_width)
	# Static and bound, not a method of this node: the boot scene is gone a
	# frame from now, and the window outlives it.
	window.size_changed.connect(ScreenFit.apply.bind(window, canvas_width))
	Log.info("boot: canvas %.0f wide, %s density" % [canvas_width,
		TableView.Density.find_key(ScreenFit.density_for(canvas_width))])
