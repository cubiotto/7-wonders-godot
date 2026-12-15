class_name ThemeTest
extends RefCounted

## The one theme, `Resources/Themes/parchment_gold.tres` (session W), and the
## rule that makes one theme enough: **no scene or script sets a look on a
## node**. docs/14, *W -- dress it*.
##
## Three kinds of check. The guard reads the scene and script files, because
## an override is invisible to a test that only asks a node what it draws --
## the node answers with the override. The theme checks read the resource,
## including every variation name a scene or script uses: a misspelt one
## falls back to the base look without a word. The wiring checks ask real
## scenes for their icons under the project theme.
##
## Only the wiring checks need the project setting `gui/theme/custom`, which
## is how the game applies the theme. Until the setting is made, that section
## is one failed check that says so. Variations cannot be checked on nodes
## here at all: out of a live tree they do not resolve (verified on 4.7.2).

const THEME_PATH := "res://Resources/Themes/parchment_gold.tres"
const THEME := preload("res://Resources/Themes/parchment_gold.tres")

const SCENE_ROOT := "res://Scenes"
const SCRIPT_ROOTS := ["res://Scripts/UI", "res://Scripts/Game"]

const GARAMOND := "res://Assets/Fonts/EB_Garamond/EBGaramond-VariableFont_wght.ttf"
const GARAMOND_ITALIC := "res://Assets/Fonts/EB_Garamond/EBGaramond-Italic-VariableFont_wght.ttf"
const CINZEL := "res://Assets/Fonts/Cinzel/Cinzel-VariableFont_wght.ttf"
const FRAME := "panel-border-027.png"

## What a scene file may not contain, and what it would mean.
const SCENE_FORBIDDEN := {
	"theme_override_colors/": "sets a colour",
	"theme_override_fonts/": "sets a font",
	"theme_override_font_sizes/": "sets a font size",
	"theme_override_styles/": "sets a style box",
	"theme_override_icons/": "sets an icon",
	"label_settings": "sets label settings",
	"modulate = ": "tints a node",
	"\ntheme = ": "carries a theme of its own",
	"type=\"FontFile\"": "loads a font",
}

## What a UI or Game script may not contain, comments stripped. Constants
## overrides are allowed: separations and margins are layout, as in S.
const SCRIPT_FORBIDDEN := {
	"add_theme_color_override": "sets a colour",
	"add_theme_font_override": "sets a font",
	"add_theme_font_size_override": "sets a font size",
	"add_theme_stylebox_override": "sets a style box",
	"add_theme_icon_override": "sets an icon",
	"label_settings": "sets label settings",
	"Color(": "writes a colour literal",
	".ttf": "loads a font by path",
	".otf": "loads a font by path",
	"StyleBoxFlat.new": "builds a style box",
	"StyleBoxTexture.new": "builds a style box",
	".theme = ": "sets a theme on a node",
}


func run(t) -> void:
	_test_scenes_leave_the_look_to_the_theme(t)
	_test_scripts_leave_the_look_to_the_theme(t)
	_test_every_variation_named_exists(t)
	_test_the_audit_s_fixes_are_in_place(t)
	_test_fonts(t)
	_test_panels(t)
	_test_art_draws_nothing_behind_it(t)
	_test_everything_comes_from_the_packs(t)
	_test_icons(t)
	_test_layered_style_box(t)
	_test_it_is_the_project_theme(t)
	_test_scenes_resolve_the_theme(t)


func _test_scenes_leave_the_look_to_the_theme(t) -> void:
	t.section("theme: no scene sets a look of its own")

	var scenes := _files_under(SCENE_ROOT, ".tscn")
	t.check(scenes.size() >= 19, "every scene was read (%d)" % scenes.size())
	for token: String in SCENE_FORBIDDEN:
		var offenders := PackedStringArray()
		for path in scenes:
			if FileAccess.get_file_as_string(path).contains(token):
				offenders.append(path.get_file())
		t.check(offenders.is_empty(),
			"no scene %s -- found in %s" % [SCENE_FORBIDDEN[token], ", ".join(offenders)])


func _test_scripts_leave_the_look_to_the_theme(t) -> void:
	t.section("theme: no UI or Game script sets a look of its own")

	var scripts := PackedStringArray()
	for root: String in SCRIPT_ROOTS:
		scripts.append_array(_files_under(root, ".gd"))
	t.check(scripts.size() >= 25, "every script was read (%d)" % scripts.size())
	for token: String in SCRIPT_FORBIDDEN:
		var offenders := PackedStringArray()
		for path in scripts:
			if _code_of(path).contains(token):
				offenders.append(path.get_file())
		t.check(offenders.is_empty(),
			"no script %s -- found in %s" % [SCRIPT_FORBIDDEN[token], ", ".join(offenders)])


## A misspelt variation is the failure nobody sees: Godot draws the base look
## and says nothing. So every name a scene or script uses must be one the
## theme defines -- and, in a scene, a variation of that node's own type.
func _test_every_variation_named_exists(t) -> void:
	t.section("theme: every variation a scene or script names exists")

	var names := {}
	var wrong := PackedStringArray()
	var in_scene := RegEx.create_from_string("theme_type_variation = &\"(\\w+)\"")
	var node_type := RegEx.create_from_string("^\\[node name=\"[^\"]*\" type=\"(\\w+)\"")
	for path in _files_under(SCENE_ROOT, ".tscn"):
		var type := &""
		for line in FileAccess.get_file_as_string(path).split("\n"):
			var header := node_type.search(line)
			if line.begins_with("[node "):
				type = StringName(header.get_string(1)) if header != null else &""
			var found := in_scene.search(line)
			if found == null:
				continue
			var name := StringName(found.get_string(1))
			names[name] = true
			var base := THEME.get_type_variation_base(name)
			if base == &"" or (type != &"" and base != type):
				wrong.append("%s: %s on a %s (theme base: %s)" % [path.get_file(), name, type, base])

	var in_code := RegEx.create_from_string("(?:theme_type_variation = |_VARIATION := )&\"(\\w+)\"")
	for root: String in SCRIPT_ROOTS:
		for path in _files_under(root, ".gd"):
			for found in in_code.search_all(_code_of(path)):
				var name := StringName(found.get_string(1))
				names[name] = true
				if THEME.get_type_variation_base(name) == &"":
					wrong.append("%s: %s" % [path.get_file(), name])

	t.check(names.size() >= 13, "the names were found (%d)" % names.size())
	t.check(wrong.is_empty(), "each is the theme's, on the right base: %s" % "; ".join(wrong))


## The nodes the audit found would look wrong under a theme (docs/14, *W*),
## each carrying the one variation that fixes it. A name that exists but is
## the wrong one -- a card as a plain button, the status line in ink on the
## dark table -- passes the check above, so these are pinned one by one.
func _test_the_audit_s_fixes_are_in_place(t) -> void:
	t.section("theme: the nodes the audit found carry their fix")

	var pinned := [
		["Components/card.tscn", "Card", "ArtButton", "a card draws only a frame round its art"],
		["Components/wonder_board.tscn", "Tap", "ArtButton", "and so does a board"],
		["Game/game.tscn", "Game", "TableBackdrop", "the game draws the table"],
		["Main/new_game.tscn", "NewGame", "TableBackdrop", "so does the new-game screen"],
		["Game/game.tscn", "Status", "TableLabel", "the status line is light on the table"],
		["Game/hand.tscn", "Prompt", "TableLabel", "so is the hand's prompt"],
		["UI/seat_popup.tscn", "SeatPopup", "Scrim", "the seat view dims the table"],
		["UI/detail_popup.tscn", "DetailPopup", "Scrim", "so does a card's large view"],
		["UI/age_end.tscn", "AgeEnd", "Scrim", "and the age end"],
		["UI/score.tscn", "Score", "Scrim", "and the score"],
		["UI/dig_prompt.tscn", "DigPrompt", "Scrim", "and the dig"],
		["UI/seventh_prompt.tscn", "SeventhPrompt", "Scrim", "and the seventh card"],
	]
	for entry: Array in pinned:
		var found := _variation_of(SCENE_ROOT.path_join(entry[0]), entry[1])
		t.check(found == entry[2], "%s (%s: %s)" % [entry[3], entry[1], found])


func _test_fonts(t) -> void:
	t.section("theme: EB Garamond for the words, Cinzel for the headings")

	t.check(_font_file(THEME.default_font) == GARAMOND, "the default font is EB Garamond")
	t.check(THEME.default_font_size == 18, "at 18, near Godot's own 16 -- the owner's choice")
	t.check(_font_file(THEME.get_font(&"font", &"Button")) == GARAMOND, "buttons are Garamond")
	t.check(_weight(THEME.get_font(&"font", &"Button")) > _weight(THEME.default_font),
		"a heavier Garamond than the body")
	for heading: StringName in [&"Heading", &"TitleDisplay", &"SeatName", &"ColumnHeader"]:
		t.check(_font_file(THEME.get_font(&"font", heading)) == CINZEL, "%s is Cinzel" % heading)
	t.check(_font_file(THEME.get_font(&"font", &"Caption")) == GARAMOND_ITALIC,
		"captions are Garamond italic")
	t.check(THEME.get_font_size(&"font_size", &"Heading") > THEME.default_font_size
			and THEME.get_font_size(&"font_size", &"TitleDisplay") > THEME.get_font_size(&"font_size", &"Heading"),
		"headings are larger than body text, and the title larger still")
	t.check(THEME.get_color(&"font_color", &"TableLabel").get_luminance()
			> THEME.get_color(&"font_color", &"Label").get_luminance() + 0.5,
		"text on the dark table is light; text on parchment is dark")


func _test_panels(t) -> void:
	t.section("theme: parchment panels with a gold frame")

	var seat := THEME.get_stylebox(&"panel", &"PanelContainer") as LayeredStyleBox
	var modal := THEME.get_stylebox(&"panel", &"ModalPanel") as LayeredStyleBox
	t.check(seat != null and modal != null, "a seat panel and a modal panel are both layered")
	if seat == null or modal == null:
		return
	t.check(_texture_path(seat.layers[0]).ends_with("panel_beigeLight.png")
			and _texture_path(modal.layers[0]).ends_with("panel_beigeLight.png"),
		"parchment at the back of both")
	t.check(_texture_path(seat.layers[1]).ends_with("Default/Border/" + FRAME),
		"a seat has the fine gold frame")
	t.check(_texture_path(modal.layers[1]).ends_with("Double/Border/" + FRAME),
		"a modal panel the heavy one")
	var frame := seat.layers[1] as StyleBoxTexture
	t.check(frame.modulate_color.r > frame.modulate_color.b + 0.3, "the white line art is tinted gold")
	t.check(not frame.draw_center, "and the frame leaves the parchment showing")
	t.check(seat.inset_of(1) > 0.0 and modal.inset_of(1) > 0.0, "the frame sits inside the edge")
	t.check(seat.get_margin(SIDE_LEFT) >= 16 and modal.get_margin(SIDE_LEFT) >= 28,
		"content keeps clear of the frame")
	var scrim := THEME.get_stylebox(&"panel", &"Scrim") as StyleBoxFlat
	t.check(scrim.bg_color.a > 0.2 and scrim.bg_color.a < 0.8,
		"a popup dims the table without hiding it")
	t.check((THEME.get_stylebox(&"panel", &"TableBackdrop") as StyleBoxFlat).bg_color.a == 1.0,
		"the table is opaque")


## Cards, city tiles and wonder boards are buttons. A themed button background
## under the art would frame every card in a parchment button -- the trap the
## audit found. The owner asked for depth: a drop shadow (2026-09-28) was
## found horrible, so since 2026-10-12 each state draws a gilt frame wholly
## outside the art -- a dark line against it, a gold band round that -- with
## no content margin, so no layout moves and nothing covers the picture.
func _test_art_draws_nothing_behind_it(t) -> void:
	t.section("theme: round card and board art, a gilt frame and nothing else")

	t.check(THEME.get_type_variation_base(&"ArtButton") == &"Button", "ArtButton is a button look")
	for state: StringName in [&"normal", &"pressed", &"disabled", &"hover", &"hover_pressed"]:
		var box := THEME.get_stylebox(state, &"ArtButton") as StyleBoxFlat
		t.check(box != null and box.shadow_size == 0, "%s casts no shadow" % state)
		t.check(box != null and box.border_width_left > 0 and box.border_width_top > 0
				and box.border_width_right > 0 and box.border_width_bottom > 0
				and box.border_color.a == 1.0,
			"%s draws a solid band all round" % state)
		t.check(box != null and box.expand_margin_left > box.border_width_left
				and box.expand_margin_top > box.border_width_top
				and box.expand_margin_right > box.border_width_right
				and box.expand_margin_bottom > box.border_width_bottom
				and box.draw_center and box.bg_color.a == 1.0
				and box.bg_color.get_luminance() < box.border_color.get_luminance(),
			"outside the art, with a darker line between band and art: the depth")
		t.check(box != null and box.get_minimum_size() == Vector2.ZERO, "which moves no layout")
	var normal := THEME.get_stylebox(&"normal", &"ArtButton") as StyleBoxFlat
	var hover := THEME.get_stylebox(&"hover", &"ArtButton") as StyleBoxFlat
	var disabled := THEME.get_stylebox(&"disabled", &"ArtButton") as StyleBoxFlat
	t.check(normal != null and hover != null
			and hover.border_color.get_luminance() > normal.border_color.get_luminance(),
		"hover brightens the gold")
	t.check(normal != null and disabled != null
			and disabled.border_color.get_luminance() < normal.border_color.get_luminance(),
		"and an unplayable card's frame is duller")
	t.check(THEME.get_stylebox(&"focus", &"ArtButton") is StyleBoxEmpty, "focus draws nothing")
	t.check(THEME.has_color(&"dim", &"ArtButton"), "and the unplayable dim lives here")


func _test_everything_comes_from_the_packs(t) -> void:
	t.section("theme: every texture is one of the downloaded packs")

	var paths := PackedStringArray()
	for type: String in THEME.get_stylebox_type_list():
		for name: String in THEME.get_stylebox_list(type):
			_collect_textures(THEME.get_stylebox(name, type), paths)
	for type: String in THEME.get_icon_type_list():
		for name: String in THEME.get_icon_list(type):
			paths.append(THEME.get_icon(name, type).resource_path)
	t.check(paths.size() >= 15, "the textures were found (%d)" % paths.size())
	var stray := PackedStringArray()
	for path in paths:
		if not (path.begins_with("res://Assets/UI/kenney_") or path.begins_with("res://Assets/Icons/kenney_")):
			stray.append(path)
	t.check(stray.is_empty(), "all from Kenney's packs, none from elsewhere: %s" % ", ".join(stray))


func _test_icons(t) -> void:
	t.section("theme: the icons a scene asks for by name")

	for name: StringName in [&"coin", &"shield", &"laurel", &"stage_built", &"stage_open"]:
		t.check(THEME.has_icon(name, ThemeIcon.THEME_TYPE), "%s is defined" % name)
	for tinted: StringName in [&"coin", &"shield", &"laurel"]:
		t.check(THEME.has_color(tinted, ThemeIcon.THEME_TYPE), "%s is tinted: it is white line art" % tinted)
	t.check(not THEME.has_color(&"stage_built", ThemeIcon.THEME_TYPE),
		"the stage marks keep their own colours")
	t.check(THEME.get_constant(&"icon_size", ThemeIcon.THEME_TYPE) >= 16, "icons have a size")
	t.check(THEME.get_icon(&"icon", &"CloseButton") != null, "Close carries its cross from the theme")


func _test_layered_style_box(t) -> void:
	t.section("layered style box: layers and insets")

	var box := LayeredStyleBox.new()
	box.layers = [StyleBoxFlat.new(), StyleBoxFlat.new()]
	box.insets = PackedFloat32Array([0.0, 6.0])
	t.check(box.inset_of(0) == 0.0 and box.inset_of(1) == 6.0, "each layer has its inset")
	t.check(box.inset_of(2) == 0.0, "a layer with no inset listed sits at the edge")
	box.set_content_margin_all(28)
	t.check(box.get_minimum_size() == Vector2(56, 56), "its own content margins set its size")

	# Drawing, watched by two spy layers that record the rect they are given:
	# headless Godot draws no pixels, but it does call every `_draw()`.
	var drawn: Array = []
	box.layers = [_Spy.new(&"back", drawn), _Spy.new(&"front", drawn)]
	var canvas := RenderingServer.canvas_item_create()
	box.draw(canvas, Rect2(0, 0, 100, 60))
	RenderingServer.free_rid(canvas)
	t.check(drawn.size() == 2 and drawn[0][0] == &"back" and drawn[1][0] == &"front",
		"every layer is drawn, the first at the back")
	t.check(drawn.size() == 2 and drawn[0][1] == Rect2(0, 0, 100, 60)
			and drawn[1][1] == Rect2(6, 6, 88, 48),
		"each at its own inset from the edge")


## A style box that draws nothing and records where it was asked to.
class _Spy extends StyleBox:
	var _name: StringName
	var _log: Array

	func _init(name: StringName, log: Array) -> void:
		_name = name
		_log = log

	func _draw(_to_canvas_item: RID, rect: Rect2) -> void:
		_log.append([_name, rect])


## Real scenes under the project theme -- the one the game runs with. Only
## the icons are checked here: they name their theme type (`GameIcons`), and
## that lookup works out of a tree. A `theme_type_variation` does not resolve
## out of a live tree at all -- not from the project theme, not from a
## parent's (verified on 4.7.2) -- and a `--script` run never has a live tree.
## So the variations are checked by name above, and in a real tree by the
## probe docs/15 describes.
func _test_scenes_resolve_the_theme(t) -> void:
	t.section("theme: real scenes draw the theme's icons")

	var live := ThemeDB.get_project_theme()
	if live == null or live.resource_path != THEME_PATH:
		t.check(false, "the scenes cannot be checked until gui/theme/custom is set")
		return

	# Not readied: an IconCount builds its icon on creation, and readying the
	# seat view's scrolling page outside a tree is what prints backlog V1.
	var popup: Control = (load("res://Scenes/UI/seat_popup.tscn") as PackedScene).instantiate()
	var coins: IconCount = popup.get_node("%Coins")
	t.check(coins.icon().texture == live.get_icon(&"coin", ThemeIcon.THEME_TYPE),
		"the seat view's coins show the theme's coin")
	t.check(coins.icon().self_modulate == live.get_color(&"coin", ThemeIcon.THEME_TYPE),
		"tinted as the theme says")
	t.check((popup.get_node("%Shields") as IconCount).icon().texture
			== live.get_icon(&"shield", ThemeIcon.THEME_TYPE), "and its shields the theme's shield")
	popup.free()

	var board: WonderBoardView = (load("res://Scenes/Components/wonder_board.tscn") as PackedScene).instantiate()
	board.notification(Node.NOTIFICATION_READY)
	board.show_wonder(load("res://Data/Wonders/gizah_b.tres"), 1)
	var marks := board.get_node("%Stages").get_children()
	t.check((marks[0] as ThemeIcon).texture == live.get_icon(&"stage_built", ThemeIcon.THEME_TYPE)
			and (marks[1] as ThemeIcon).texture == live.get_icon(&"stage_open", ThemeIcon.THEME_TYPE),
		"a board's stage marks are the theme's check and ring")
	board.free()


func _test_it_is_the_project_theme(t) -> void:
	t.section("theme: it is set for the whole project")

	# Set by the owner in the editor (Project Settings -> GUI -> Theme ->
	# Custom): a project.godot change is theirs to make. Until it is, this
	# fails, and says so.
	t.check(ProjectSettings.get_setting("gui/theme/custom", "") == THEME_PATH,
		"gui/theme/custom names %s -- set it in Project Settings -> GUI -> Theme" % THEME_PATH)
	var live := ThemeDB.get_project_theme()
	t.check(live != null and live.resource_path == THEME_PATH, "and the engine loaded it")


## The variation a scene file gives one node, read from the text: the
## `theme_type_variation` line between that node's header and the next.
func _variation_of(path: String, node_name: String) -> String:
	var inside := false
	for line in FileAccess.get_file_as_string(path).split("\n"):
		if line.begins_with("["):
			inside = line.begins_with("[node name=\"%s\"" % node_name)
		elif inside and line.begins_with("theme_type_variation = &\""):
			return line.trim_prefix("theme_type_variation = &\"").trim_suffix("\"")
	return ""


func _collect_textures(box: StyleBox, into: PackedStringArray) -> void:
	if box is StyleBoxTexture and (box as StyleBoxTexture).texture != null:
		into.append((box as StyleBoxTexture).texture.resource_path)
	elif box is LayeredStyleBox:
		for layer: StyleBox in (box as LayeredStyleBox).layers:
			_collect_textures(layer, into)


func _texture_path(box: StyleBox) -> String:
	var texture := (box as StyleBoxTexture).texture if box is StyleBoxTexture else null
	return texture.resource_path if texture != null else ""


func _font_file(font: Font) -> String:
	var variation := font as FontVariation
	return variation.base_font.resource_path if variation != null and variation.base_font != null else ""


func _weight(font: Font) -> int:
	var variation := font as FontVariation
	if variation == null:
		return 0
	return int(variation.variation_opentype.get(TextServerManager.get_primary_interface().name_to_tag("wght"), 0))


## A script's code with comments removed, so a doc comment may name what the
## code must not do.
func _code_of(path: String) -> String:
	var lines := PackedStringArray()
	for line in FileAccess.get_file_as_string(path).split("\n"):
		var hash := line.find("#")
		lines.append(line if hash < 0 else line.substr(0, hash))
	return "\n".join(lines)


func _files_under(root: String, extension: String) -> PackedStringArray:
	var found := PackedStringArray()
	for name in DirAccess.get_files_at(root):
		if name.ends_with(extension):
			found.append(root.path_join(name))
	for dir in DirAccess.get_directories_at(root):
		found.append_array(_files_under(root.path_join(dir), extension))
	return found
