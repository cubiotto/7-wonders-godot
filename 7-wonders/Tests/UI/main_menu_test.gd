class_name MainMenuTest
extends RefCounted

## The boot scene and the main menu.
##
## Most of this is about the background crop. The artwork is a photograph of
## the retail box, so it carries the box's black border, the gold-leaf title
## and the Repos Production logo, and the menu shows only the painting between
## them. Nothing is edited on disk: an AtlasTexture region picks the band out,
## and a TextureRect in KEEP_ASPECT_COVERED fills whatever window it is given.
##
## The two landmark rows below were measured off the image, not estimated, and
## they are checked against the image here as well as used. If the artwork is
## ever replaced, this suite says so rather than quietly cropping the new one
## in the wrong place.

const BOOT_SCENE := preload("res://Scenes/Main/boot.tscn")
const MENU_SCENE := preload("res://Scenes/Main/main_menu.tscn")
const BOOT_SCRIPT := preload("res://Scripts/UI/boot.gd")
const Log := preload("res://Scripts/Autoload/logger.gd")

const MENU_SCENE_PATH := "res://Scenes/Main/main_menu.tscn"
const BACKGROUND_PATH := "res://Assets/UI/Background/7wonders_main_menu_background.webp"

## The last image row carrying gold from the baked title's "7" descender. The
## crop has to start below it.
const TITLE_LAST_ROW := 310

## The first image row carrying the Repos Production logo. The crop has to end
## above it.
const LOGO_FIRST_ROW := 868

## The painting's own edges inside the box border.
const ART_LEFT := 34
const ART_RIGHT := 994

## Widths the layout is built for: desktop, a 4:3 tablet, a landscape phone.
const TEST_WINDOWS: Array[Vector2i] = [
	Vector2i(1920, 1080), Vector2i(1280, 960), Vector2i(2400, 1080), Vector2i(960, 540),
]

## Smallest thing a thumb can reliably hit, from the milestone plan.
const MIN_TOUCH_TARGET := 48.0


func run(t) -> void:
	var echo_before: bool = Log.is_echoing()
	Log.set_echo(false)

	_test_boot_scene(t)
	_test_menu_scene_structure(t)
	_test_background_region(t)
	_test_landmarks_are_where_the_region_assumes(t)
	_test_every_window_shape_crops_clean(t)
	_test_touch_targets(t)
	_test_stays_grey_box(t)
	_test_menu_wires_itself_up(t)

	Log.set_echo(echo_before)


func _test_boot_scene(t) -> void:
	t.section("boot: the first scene")

	t.check(BOOT_SCENE.can_instantiate(), "the boot scene instantiates")
	var boot: Node = BOOT_SCENE.instantiate()
	t.check(boot is Control, "its root is a Control")
	t.check(boot.get_script() == BOOT_SCRIPT, "it carries the boot script")
	t.check(boot.get_child_count() == 0, "it holds nothing to draw -- it only routes")
	boot.free()

	# 4.7 has no project setting for a minimum window size, so boot assigns it.
	var minimum: Vector2i = BOOT_SCRIPT.MIN_WINDOW_SIZE
	t.check(minimum == Vector2i(960, 540), "the minimum window is half the 1920x1080 base viewport")
	t.check(minimum.x > 0 and minimum.y > 0, "and is a real size")


func _test_menu_scene_structure(t) -> void:
	t.section("main menu: structure")

	t.check(MENU_SCENE.can_instantiate(), "the menu scene instantiates")
	var menu: Node = MENU_SCENE.instantiate()

	t.check(menu is Control, "its root is a Control")
	t.check(menu.get_node_or_null("%Background") is TextureRect, "there is a Background TextureRect")
	t.check(menu.get_node_or_null("%NewGameButton") is Button, "New Game resolves by unique name")
	t.check(menu.get_node_or_null("%QuitButton") is Button, "Quit resolves by unique name")
	t.check(menu.get_node_or_null("%Title") is Label, "the menu draws its own title")

	var title: Label = menu.get_node("%Title")
	t.check(not title.text.strip_edges().is_empty(), "the title says something")

	menu.free()


func _test_background_region(t) -> void:
	t.section("main menu: the background is an atlas region, not an edited file")

	var menu: Node = MENU_SCENE.instantiate()
	var rect: TextureRect = menu.get_node("%Background")

	t.check(rect.texture is AtlasTexture, "the background is an AtlasTexture")
	var atlas: AtlasTexture = rect.texture
	t.check(atlas.atlas != null and atlas.atlas.resource_path == BACKGROUND_PATH,
		"it points at the untouched source image")
	t.check(atlas.filter_clip, "filter_clip is on, so sampling cannot bleed in the border outside")

	t.check(rect.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_COVERED,
		"the TextureRect covers rather than stretching or letterboxing")
	t.check(rect.expand_mode == TextureRect.EXPAND_IGNORE_SIZE,
		"and may shrink below the texture's own size, so it fills a small window too")

	var region := atlas.region
	t.check(region.position.y > TITLE_LAST_ROW,
		"the region starts below the baked gold title")
	t.check(region.end.y <= LOGO_FIRST_ROW,
		"the region ends above the Repos Production logo and the credit strip")
	t.check(region.position.x >= ART_LEFT and region.end.x <= ART_RIGHT,
		"the region stays inside the box's black border")
	t.check(region.size.x > 0 and region.size.y > 0, "the region is not empty")

	menu.free()


func _test_landmarks_are_where_the_region_assumes(t) -> void:
	t.section("main menu: the crop landmarks still match the artwork")

	var image: Image = (load(BACKGROUND_PATH) as Texture2D).get_image()

	# The title's "7" descends further than any other glyph, between x 80 and
	# x 320. Gold is warm and clearly redder than the pink-blue sky behind it.
	t.check(_gold_count(image, 80, 320, TITLE_LAST_ROW) > 0,
		"row %d still carries the title's gold" % TITLE_LAST_ROW)
	t.check(_gold_count(image, 80, 320, TITLE_LAST_ROW + 1) == 0,
		"row %d is the first clear of it" % (TITLE_LAST_ROW + 1))

	# The logo is a white frame around a saturated green square, over grey sea.
	t.check(_logo_count(image, 40, 200, LOGO_FIRST_ROW) > 0,
		"row %d is where the Repos logo starts" % LOGO_FIRST_ROW)
	t.check(_logo_count(image, 40, 200, LOGO_FIRST_ROW - 1) == 0,
		"row %d is the last row clear of it" % (LOGO_FIRST_ROW - 1))


func _test_every_window_shape_crops_clean(t) -> void:
	t.section("main menu: the crop survives every window shape")

	var menu: Node = MENU_SCENE.instantiate()
	var region: Rect2 = (menu.get_node("%Background") as TextureRect).texture.region
	menu.free()

	for window: Vector2i in TEST_WINDOWS:
		var visible := _covered(region, window)
		t.check(visible.position.y > TITLE_LAST_ROW,
			"at %dx%d no part of the baked title is on screen" % [window.x, window.y])
		t.check(visible.end.y <= LOGO_FIRST_ROW,
			"at %dx%d neither the logo nor the credit strip is on screen" % [window.x, window.y])
		t.check(visible.position.x >= ART_LEFT and visible.end.x <= ART_RIGHT,
			"at %dx%d the black border is off screen" % [window.x, window.y])
		t.check(region.encloses(visible),
			"at %dx%d the visible part stays inside the region" % [window.x, window.y])


func _test_touch_targets(t) -> void:
	t.section("main menu: everything tappable is big enough")

	var menu: Node = MENU_SCENE.instantiate()
	for name: String in ["%NewGameButton", "%SettingsButton", "%QuitButton"]:
		var button: Button = menu.get_node(name)
		t.check(button.custom_minimum_size.y >= MIN_TOUCH_TARGET,
			"%s is at least %dpx tall" % [name, MIN_TOUCH_TARGET])
		t.check(button.custom_minimum_size.x >= MIN_TOUCH_TARGET,
			"%s is at least %dpx wide" % [name, MIN_TOUCH_TARGET])
	menu.free()


func _test_stays_grey_box(t) -> void:
	t.section("main menu: nothing pre-empts the theme")

	# Session W swaps the whole look from one theme resource. That only works
	# if no scene has set a colour, a font or a style box of its own. Constants
	# are exempt: a MarginContainer's margins and a VBoxContainer's separation
	# are layout, and there is no other way to set them.
	var source := FileAccess.get_file_as_string(MENU_SCENE_PATH)
	t.check(not source.is_empty(), "the scene file was readable")
	t.check(not source.contains("theme_override_colors/"), "no node sets a colour")
	t.check(not source.contains("theme_override_fonts/"), "no node sets a font")
	t.check(not source.contains("theme_override_styles/"), "no node sets a style box")
	t.check(not source.contains("position = Vector2("),
		"nothing is placed by hand -- the layout is containers all the way down")


func _test_menu_wires_itself_up(t) -> void:
	t.section("main menu: the buttons are connected")

	var menu: Node = MENU_SCENE.instantiate()

	# `_ready()` cannot be reached by adding the scene to the root here: a
	# `--script` run is still inside `_initialize()`, the SceneTree's own root
	# window has not entered the tree yet, and readiness is not propagated
	# until the first iteration. Verified against 4.7.2. Notifying the node
	# directly runs `_ready()` and resolves its `@onready` references, which is
	# what this is checking.
	# Never the player's real save: the menu reads it at once (PL2).
	menu.save_dir = "user://test_scratch/menu_wiring"
	menu.notification(Node.NOTIFICATION_READY)

	var new_game: Button = menu.get_node("%NewGameButton")
	var quit_button: Button = menu.get_node("%QuitButton")
	t.check(new_game.pressed.get_connections().size() == 1, "New Game has one handler")
	t.check(quit_button.pressed.get_connections().size() == 1, "Quit has one handler")

	# Neither button is pressed here. Both change or end the running scene
	# through get_tree(), which a node outside a tree does not have, and Quit
	# would end the test run. Where New Game leads is checked instead; that it
	# really gets there is checked by a headless launch in a real tree.
	t.check((menu.get_script() as GDScript).get_script_constant_map()["NEW_GAME_SCENE"]
			.resource_path == "res://Scenes/Main/new_game.tscn",
		"New Game leads to the new-game screen")

	menu.free()


# --- helpers ------------------------------------------------------------------

## What a TextureRect in STRETCH_KEEP_ASPECT_COVERED actually shows: the
## texture is scaled by whichever axis needs the larger factor to fill the box,
## and the overflow is cut off either side of centre.
func _covered(region: Rect2, window: Vector2i) -> Rect2:
	var scale := maxf(window.x / region.size.x, window.y / region.size.y)
	var visible := Vector2(window.x / scale, window.y / scale)
	return Rect2(region.position + (region.size - visible) * 0.5, visible)


func _gold_count(image: Image, x0: int, x1: int, y: int) -> int:
	var n := 0
	for x in range(x0, x1):
		var c := image.get_pixel(x, y)
		if c.r > 0.45 and c.g > 0.33 and c.b < 0.42 and c.r - c.b > 0.18:
			n += 1
	return n


func _logo_count(image: Image, x0: int, x1: int, y: int) -> int:
	var n := 0
	for x in range(x0, x1):
		var c := image.get_pixel(x, y)
		var is_green := c.g - c.r > 0.10 and c.g - c.b > 0.15
		var is_white := c.r > 0.82 and c.g > 0.82 and c.b > 0.78
		if is_green or is_white:
			n += 1
	return n
