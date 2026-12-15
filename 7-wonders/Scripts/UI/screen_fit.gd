class_name ScreenFit
extends RefCounted

## How large the UI is drawn on a small screen, and which density that gives.
##
## ## The problem
##
## Under `canvas_items` + `expand` the canvas is never narrower than the
## 1920-wide base, so on a 150 mm phone one canvas pixel is ~0.06 mm: the 48 px
## touch floor comes out at 3 mm and 18 px text at 1 mm. Nothing in the layout
## is wrong; all of it is drawn too small.
##
## ## The rule
##
## On a handheld, the window's `content_scale_factor` is set so that one
## canvas pixel is `MM_PER_PX` on the glass. The canvas then comes out about as
## wide as the screen is in millimetres over `MM_PER_PX` -- ~1000 on a phone,
## ~1450 on a 10-inch tablet -- and **its width is the density**. That is why
## `density_for()` may read the canvas at all: before the scaling it could not
## tell a phone from a desktop (docs/14, *Three densities*).
##
## **A desktop never scales.** Windows reports DPI unreliably, and a desktop
## window's canvas never drops below 1920, so a PC is desktop density unless
## the simulation below says otherwise.
##
## ## The simulation
##
## `-- --screen=2400x1080@400` on the command line makes a PC window stand in
## for that screen: same shape, and the same canvas the device would get. Not
## the same physical size -- a PC monitor is not a phone -- so it checks
## layout, not legibility. docs/14, session X.
##
## Verified on 4.7.2 by probe (docs/14, *X*): the canvas is the window's size,
## divided by the stretch that fits the base into it, divided by
## `content_scale_factor`. At 2400x1080 and a factor of 2.4 it is 1000x450.

## One canvas pixel on a handheld's glass, in millimetres. 18 px text is then
## ~2.7 mm and the 48 px touch floor ~7 mm. Tuned by eye in session X4.
const MM_PER_PX := 0.15

const MM_PER_INCH := 25.4

## Canvas widths where the densities change: the bands docs/14 set in the
## first plan, meaningful now that the canvas is scaled by physical size.
const TABLET_MIN_WIDTH := 1100.0
const DESKTOP_MIN_WIDTH := 1600.0

## The largest window a simulation opens on a PC, so it fits a 1080p monitor.
const SIMULATION_MAX_WINDOW := Vector2i(1600, 900)

const SCREEN_ARG_PREFIX := "--screen="


## A screen: its size in pixels, and its dots per inch.
class Screen:
	var size: Vector2i
	var dpi: float

	func _init(p_size: Vector2i, p_dpi: float) -> void:
		size = p_size
		dpi = p_dpi


## The `--screen=WxH@DPI` user argument, or null when there is none or it
## does not parse. A malformed one is null rather than a guess, so a typo
## runs the game as a desktop instead of as some other screen.
static func parse_screen(args: PackedStringArray) -> Screen:
	for arg in args:
		if not arg.begins_with(SCREEN_ARG_PREFIX):
			continue
		var spec := arg.substr(SCREEN_ARG_PREFIX.length())
		var at := spec.split("@")
		if at.size() != 2 or not at[1].is_valid_float():
			return null
		var wh := at[0].split("x")
		if wh.size() != 2 or not wh[0].is_valid_int() or not wh[1].is_valid_int():
			return null
		var size := Vector2i(wh[0].to_int(), wh[1].to_int())
		var dpi := at[1].to_float()
		if size.x <= 0 or size.y <= 0 or dpi <= 0.0:
			return null
		return Screen.new(size, dpi)
	return null


## The canvas width a screen should get: its width in millimetres over
## `MM_PER_PX`.
static func canvas_width_for(screen: Screen) -> float:
	return float(screen.size.x) / screen.dpi * MM_PER_INCH / MM_PER_PX


## The `content_scale_factor` that gives a window of `window_size` a canvas
## `canvas_width` wide, for a project whose base size is `base_size`.
##
## Never below 1: a screen large enough to want a canvas wider than the
## desktop's is drawn as a desktop, never smaller than one.
static func scale_for(window_size: Vector2i, base_size: Vector2i, canvas_width: float) -> float:
	if window_size.x <= 0 or window_size.y <= 0 or canvas_width <= 0.0:
		return 1.0
	var fit := minf(float(window_size.x) / float(base_size.x),
		float(window_size.y) / float(base_size.y))
	return maxf(float(window_size.x) / (fit * canvas_width), 1.0)


## The density a canvas this wide gets.
static func density_for(canvas_width: float) -> TableView.Density:
	if canvas_width < TABLET_MIN_WIDTH:
		return TableView.Density.PHONE
	if canvas_width < DESKTOP_MIN_WIDTH:
		return TableView.Density.TABLET
	return TableView.Density.DESKTOP


## The window a simulation opens: the screen's shape, as large as fits in
## `limit`.
static func simulation_window(screen: Screen, limit: Vector2i) -> Vector2i:
	var shrink := minf(1.0, minf(float(limit.x) / float(screen.size.x),
		float(limit.y) / float(screen.size.y)))
	return Vector2i(roundi(screen.size.x * shrink), roundi(screen.size.y * shrink))


## Sets `window`'s scale for a canvas `canvas_width` wide. Connected to the
## window's `size_changed` by `Boot`, so a resized window keeps its canvas.
static func apply(window: Window, canvas_width: float) -> void:
	window.content_scale_factor = scale_for(window.size, window.content_scale_size, canvas_width)
