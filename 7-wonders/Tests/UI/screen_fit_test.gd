class_name ScreenFitTest
extends RefCounted

## `ScreenFit` -- how large the UI is drawn on a small screen, and which
## density that gives (session X1).
##
## Every function is static and takes numbers, so all of it is tested here
## without a window. The scale arithmetic is pinned to what a probe measured
## on 4.7.2 (docs/14, *X*): a 2400x1080 window at factor 2.4 has a canvas 1000
## wide, and a 2048x1536 one at 1.5 has a canvas 1280 wide.

const BASE := Vector2i(1920, 1080)
const PHONE := TableView.Density.PHONE
const TABLET := TableView.Density.TABLET
const DESKTOP := TableView.Density.DESKTOP


func run(t) -> void:
	_test_parse_screen(t)
	_test_canvas_width(t)
	_test_scale(t)
	_test_density(t)
	_test_simulation_window(t)
	_test_apply(t)


func _test_parse_screen(t) -> void:
	t.section("screen fit: the --screen=WxH@DPI argument")
	var screen := ScreenFit.parse_screen(["--foo", "--screen=2400x1080@400"])
	t.check(screen != null and screen.size == Vector2i(2400, 1080) and is_equal_approx(screen.dpi, 400.0),
		"read from among other arguments: 2400x1080 at 400 dpi")
	t.check(ScreenFit.parse_screen(["--screen=2560x1600@300.5"]).dpi == 300.5, "a fractional dpi is kept")
	t.check(ScreenFit.parse_screen([]) == null, "no argument, no screen")
	for bad: String in ["--screen=2400x1080", "--screen=2400@400", "--screen=axb@400",
			"--screen=2400x1080@0", "--screen=0x1080@400", "--screen=2400x1080@x"]:
		t.check(ScreenFit.parse_screen([bad]) == null, "%s is refused, not guessed at" % bad)


func _test_canvas_width(t) -> void:
	t.section("screen fit: the canvas a screen should get")
	# 2400 px at 400 dpi is 152.4 mm; over 0.15 mm a pixel, 1016.
	t.check(is_equal_approx(ScreenFit.canvas_width_for(ScreenFit.Screen.new(Vector2i(2400, 1080), 400.0)), 1016.0),
		"a 6-inch phone: 1016 px, got %f"
			% ScreenFit.canvas_width_for(ScreenFit.Screen.new(Vector2i(2400, 1080), 400.0)))
	# 2560 px at 300 dpi is 216.75 mm: a 10-inch tablet, 1444.98 px.
	var tablet := ScreenFit.canvas_width_for(ScreenFit.Screen.new(Vector2i(2560, 1600), 300.0))
	t.check(absf(tablet - 1444.98) < 0.01, "a 10-inch tablet: 1444.98 px, got %f" % tablet)


func _test_scale(t) -> void:
	t.section("screen fit: the scale factor that gives that canvas")
	t.check(is_equal_approx(ScreenFit.scale_for(Vector2i(2400, 1080), BASE, 1000.0), 2.4),
		"2400x1080 to a 1000-wide canvas is 2.4, as measured")
	t.check(is_equal_approx(ScreenFit.scale_for(Vector2i(2048, 1536), BASE, 1280.0), 1.5),
		"2048x1536 to 1280 is 1.5, as measured -- the base is fitted by height there")
	t.check(is_equal_approx(ScreenFit.scale_for(Vector2i(1600, 720), BASE, 1016.0),
			ScreenFit.scale_for(Vector2i(2400, 1080), BASE, 1016.0)),
		"a window of the same shape at any size gets the same canvas")
	t.check(ScreenFit.scale_for(BASE, BASE, 2000.0) == 1.0,
		"a canvas wider than the base never shrinks the UI below the desktop's")
	t.check(ScreenFit.scale_for(Vector2i.ZERO, BASE, 1000.0) == 1.0, "no window yet, no scale")


func _test_density(t) -> void:
	t.section("screen fit: the canvas width is the density")
	t.check(ScreenFit.density_for(1016.0) == PHONE, "a phone's canvas is phone density")
	t.check(ScreenFit.density_for(1099.9) == PHONE, "up to 1100")
	t.check(ScreenFit.density_for(1100.0) == TABLET, "1100 is a tablet")
	t.check(ScreenFit.density_for(1599.9) == TABLET, "up to 1600")
	t.check(ScreenFit.density_for(1600.0) == DESKTOP, "1600 is a desktop")
	t.check(ScreenFit.density_for(1920.0) == DESKTOP, "and the unscaled base is always a desktop")


func _test_simulation_window(t) -> void:
	t.section("screen fit: a simulation's window fits a 1080p monitor")
	var phone := ScreenFit.Screen.new(Vector2i(2400, 1080), 400.0)
	t.check(ScreenFit.simulation_window(phone, ScreenFit.SIMULATION_MAX_WINDOW) == Vector2i(1600, 720),
		"a 20:9 phone opens 1600x720")
	var tablet := ScreenFit.Screen.new(Vector2i(2048, 1536), 264.0)
	t.check(ScreenFit.simulation_window(tablet, ScreenFit.SIMULATION_MAX_WINDOW) == Vector2i(1200, 900),
		"a 4:3 tablet opens 1200x900, held by the height")
	var small := ScreenFit.Screen.new(Vector2i(800, 480), 160.0)
	t.check(ScreenFit.simulation_window(small, ScreenFit.SIMULATION_MAX_WINDOW) == Vector2i(800, 480),
		"a screen that already fits is never enlarged")


func _test_apply(t) -> void:
	t.section("screen fit: applied to a window")
	var window := Window.new()
	window.size = Vector2i(2400, 1080)
	window.content_scale_size = BASE
	ScreenFit.apply(window, 1000.0)
	t.check(is_equal_approx(window.content_scale_factor, 2.4),
		"the window's content scale is set, got %f" % window.content_scale_factor)
	window.free()
