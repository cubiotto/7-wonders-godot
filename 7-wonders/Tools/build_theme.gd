extends SceneTree

## Builds Resources/Themes/parchment_gold.tres, the game's one theme. Run
## headless:
##
##   godot --headless --path <project> --script res://Tools/build_theme.gd
##
## Every value is here, in code, rather than hand-written into the .tres:
## ~40 sub-resources is where a typo hides. **Edit this file, not the .tres** --
## the next run overwrites the .tres. Contract: docs/14, *W -- dress it*.
##
## The theme is set for the whole project by `gui/theme/custom`. Scenes pick a
## look by `theme_type_variation` (a name, never a style), and
## `Tests/UI/theme_test.gd` checks every name they use is defined here.

const OUT := "res://Resources/Themes/parchment_gold.tres"

const RPG := "res://Assets/UI/kenney_ui-pack-rpg-expansion/PNG/"
const BORDERS := "res://Assets/UI/kenney_fantasy-ui-borders/PNG/"
const ICONS := "res://Assets/Icons/kenney_board-game-icons/PNG/Default (64px)/"
const GARAMOND := "res://Assets/Fonts/EB_Garamond/EBGaramond-VariableFont_wght.ttf"
const GARAMOND_ITALIC := "res://Assets/Fonts/EB_Garamond/EBGaramond-Italic-VariableFont_wght.ttf"
const CINZEL := "res://Assets/Fonts/Cinzel/Cinzel-VariableFont_wght.ttf"

## The frame design, chosen by the owner from a preview (2026-09-23): the
## stepped "Greek key" corner. The same design exists in both sets.
const FRAME := "panel-border-027.png"

const INK := Color("#2B1D12")
const INK_MUTED := Color("#5C4631")
const BRONZE := Color("#7A4E1D")
const GOLD := Color("#D4A849")
const GOLD_BRIGHT := Color("#E9C46A")
const TABLE := Color("#2A1F17")
const CREAM := Color("#F1E6CC")
const SCRIM := Color(0, 0, 0, 0.45)
## The frame round card art, city tiles and boards (2026-10-12, in place of
## the drop shadow, which the owner found horrible): a thin dark line against
## the art, then a gold band outside it, like a print in a gilt frame. The two
## tones are what give it depth. FRAME_WIDTH is the whole frame, FRAME_GOLD
## the gold band's share; the dark line is what is left.
const FRAME_WIDTH := 3
const FRAME_GOLD := 2
const FRAME_RADIUS := 3
## The picked card's frame (2026-10-25): wider, all but its dark line gold.
const PICKED_WIDTH := 5
const PICKED_GOLD := 4
## V2's dim for an unplayable card, moved here from CardView.
const DIM := Color(0.45, 0.45, 0.45, 1.0)
## PL4: an opponent's new card, lit up for a moment and fading back to
## normal. A modulate above 1 brightens; warm, so it reads as gold, not white.
const GLOW := Color(1.5, 1.35, 0.9, 1.0)

## Close to Godot's own 16 -- the owner's choice over the proposed 22.
const BODY_SIZE := 18
const CAPTION_SIZE := 16
const HEADING_SIZE := 26
const COLUMN_HEADER_SIZE := 15
const TITLE_SIZE := 72
const ICON_SIZE := 24

var _theme := Theme.new()


func _initialize() -> void:
	_fonts_and_labels()
	_panels()
	_buttons()
	_the_rest()
	_icons()
	var err := ResourceSaver.save(_theme, OUT)
	print("build_theme: saved %s (%s)" % [OUT, error_string(err)])
	quit(0 if err == OK else 1)


func _fonts_and_labels() -> void:
	var body := _weight(GARAMOND, 450)
	var cinzel := _weight(CINZEL, 600)
	_theme.default_font = body
	_theme.default_font_size = BODY_SIZE

	_theme.set_color(&"font_color", &"Label", INK)

	_label(&"Heading", cinzel, HEADING_SIZE, BRONZE)
	_label(&"TitleDisplay", _weight(CINZEL, 700), TITLE_SIZE, BRONZE)
	_theme.set_color(&"font_outline_color", &"TitleDisplay", GOLD)
	_theme.set_constant(&"outline_size", &"TitleDisplay", 3)
	_label(&"SeatName", cinzel, BODY_SIZE, INK)
	_label(&"Caption", _weight(GARAMOND_ITALIC, 400), CAPTION_SIZE, INK_MUTED)
	_label(&"ColumnHeader", cinzel, COLUMN_HEADER_SIZE, BRONZE)
	_label(&"TableLabel", null, BODY_SIZE, CREAM)


func _panels() -> void:
	var parchment := _texture_box(RPG + "panel_beigeLight.png", 12)

	var seat := _framed(parchment, BORDERS + "Default/Border/" + FRAME, 16, 4, 16)
	_theme.set_stylebox(&"panel", &"PanelContainer", seat)

	_theme.set_type_variation(&"ModalPanel", &"PanelContainer")
	var modal := _framed(parchment, BORDERS + "Double/Border/" + FRAME, 32, 6, 28)
	_theme.set_stylebox(&"panel", &"ModalPanel", modal)

	_theme.set_type_variation(&"InsetPanel", &"PanelContainer")
	var inset := _texture_box(RPG + "panelInset_beige.png", 12)
	inset.set_content_margin_all(16)
	_theme.set_stylebox(&"panel", &"InsetPanel", inset)

	_theme.set_type_variation(&"TableBackdrop", &"Panel")
	_theme.set_stylebox(&"panel", &"TableBackdrop", _flat(TABLE))
	_theme.set_type_variation(&"Scrim", &"Panel")
	_theme.set_stylebox(&"panel", &"Scrim", _flat(SCRIM))


func _buttons() -> void:
	var focus := _outline(GOLD_BRIGHT, 2)

	_button_look(&"Button", "buttonLong_beige", INK, BRONZE, focus)
	_theme.set_font(&"font", &"Button", _weight(GARAMOND, 600))
	_theme.set_font_size(&"font_size", &"Button", BODY_SIZE)

	_theme.set_type_variation(&"PrimaryButton", &"Button")
	_button_look(&"PrimaryButton", "buttonLong_brown", CREAM, GOLD_BRIGHT, focus)

	_theme.set_type_variation(&"CloseButton", &"Button")
	_theme.set_icon(&"icon", &"CloseButton", load(RPG + "iconCross_brown.png"))
	_theme.set_constant(&"h_separation", &"CloseButton", 8)

	# Card art, the city tiles and the wonder board are buttons. Nothing draws
	# over them; round each is a gilt frame (2026-10-12), so they sit on the
	# table rather than being printed on it -- the owner found them "just a
	# plain image", then found the drop shadow tried first horrible. The frame
	# is outside the button's rectangle and has no content margin, so no
	# layout moves. Hover brightens the gold, a desktop extra that says
	# nothing a tap does not; an unplayable card's frame is a dull bronze.
	_theme.set_type_variation(&"ArtButton", &"Button")
	for state: StringName in [&"normal", &"pressed"]:
		_theme.set_stylebox(state, &"ArtButton", _frame(GOLD))
	_theme.set_stylebox(&"disabled", &"ArtButton", _frame(BRONZE))
	_theme.set_stylebox(&"focus", &"ArtButton", StyleBoxEmpty.new())
	_theme.set_stylebox(&"hover", &"ArtButton", _frame(GOLD_BRIGHT))
	_theme.set_stylebox(&"hover_pressed", &"ArtButton", _frame(GOLD_BRIGHT))
	_theme.set_color(&"dim", &"ArtButton", DIM)
	_theme.set_color(&"glow", &"ArtButton", GLOW)

	# The card picked this turn, while it may still be changed (2026-10-25):
	# the same frame, wider and in the bright gold, so the pick reads at a
	# glance across the hand. A variation of ArtButton, so it keeps its dim.
	_theme.set_type_variation(&"PickedArtButton", &"ArtButton")
	for state: StringName in [&"normal", &"pressed", &"hover", &"hover_pressed", &"disabled"]:
		_theme.set_stylebox(state, &"PickedArtButton", _frame(GOLD_BRIGHT, PICKED_WIDTH, PICKED_GOLD))

	_theme.set_type_variation(&"SeatStrip", &"Button")
	var strip := _texture_box(RPG + "panel_beige.png", 12)
	var strip_lit := _texture_box(RPG + "panel_beigeLight.png", 12)
	_theme.set_stylebox(&"normal", &"SeatStrip", strip)
	_theme.set_stylebox(&"pressed", &"SeatStrip", strip)
	_theme.set_stylebox(&"hover", &"SeatStrip", strip_lit)
	_theme.set_stylebox(&"hover_pressed", &"SeatStrip", strip_lit)
	_theme.set_stylebox(&"focus", &"SeatStrip", focus)


func _the_rest() -> void:
	var list := _texture_box(RPG + "panel_beigeLight.png", 12)
	list.set_content_margin_all(8)
	_theme.set_stylebox(&"panel", &"PopupMenu", list)
	_theme.set_stylebox(&"hover", &"PopupMenu", _flat(Color(GOLD, 0.35)))
	_theme.set_color(&"font_color", &"PopupMenu", INK)
	_theme.set_color(&"font_hover_color", &"PopupMenu", INK)

	for bar: StringName in [&"VScrollBar", &"HScrollBar"]:
		var track := _flat(Color(INK, 0.15))
		track.set_content_margin_all(6)
		_theme.set_stylebox(&"scroll", bar, track)
		_theme.set_stylebox(&"grabber", bar, _flat(BRONZE))
		_theme.set_stylebox(&"grabber_highlight", bar, _flat(GOLD))
		_theme.set_stylebox(&"grabber_pressed", bar, _flat(GOLD_BRIGHT))

	var tip := _flat(Color("#EDE2C8"))
	tip.border_color = GOLD
	tip.set_border_width_all(1)
	tip.set_content_margin_all(8)
	_theme.set_stylebox(&"panel", &"TooltipPanel", tip)
	_theme.set_color(&"font_color", &"TooltipLabel", INK)


## Icons a scene asks for by name (`ThemeIcon`). The board-game icons are
## white line art and are tinted by the colour of the same name; the RPG
## stage marks carry their own colours and have none.
func _icons() -> void:
	var type := &"GameIcons"
	_theme.set_icon(&"coin", type, load(ICONS + "token.png"))
	_theme.set_icon(&"shield", type, load(ICONS + "shield.png"))
	_theme.set_icon(&"laurel", type, load(ICONS + "award.png"))
	# A seat's points so far: a crown, since the laurel is already the
	# conflict tokens' total, and the seat view shows both side by side.
	_theme.set_icon(&"points", type, load(ICONS + "crown_a.png"))
	# The rules book's chain list: this card makes that one free.
	_theme.set_icon(&"chain", type, load(ICONS + "arrow_right.png"))
	# Beside a person's name while a turn's cards are picked (2026-10-25): an
	# hourglass while they choose, the stage check once they have picked.
	_theme.set_icon(&"choosing", type, load(ICONS + "hourglass.png"))
	_theme.set_icon(&"picked", type, load(RPG + "iconCheck_bronze.png"))
	_theme.set_icon(&"stage_built", type, load(RPG + "iconCheck_bronze.png"))
	_theme.set_icon(&"stage_open", type, load(RPG + "iconCircle_brown.png"))
	for tinted: StringName in [&"coin", &"shield", &"laurel", &"points", &"chain", &"choosing"]:
		_theme.set_color(tinted, type, INK)
	_theme.set_constant(&"icon_size", type, ICON_SIZE)


func _label(variation: StringName, font: Font, size: int, color: Color) -> void:
	_theme.set_type_variation(variation, &"Label")
	if font != null:
		_theme.set_font(&"font", variation, font)
	_theme.set_font_size(&"font_size", variation, size)
	_theme.set_color(&"font_color", variation, color)


## A texture button look: the sprite, its pressed sprite, and a faded one for
## disabled. Content margins are explicit so the text does not jump when the
## shorter pressed sprite is drawn.
func _button_look(type: StringName, sprite: String, text: Color, hover_text: Color, focus: StyleBox) -> void:
	var normal := _button_box(RPG + sprite + ".png", 14)
	var pressed := _button_box(RPG + sprite + "_pressed.png", 10)
	var disabled := _button_box(RPG + sprite + ".png", 14)
	disabled.modulate_color = Color(1, 1, 1, 0.55)
	_theme.set_stylebox(&"normal", type, normal)
	_theme.set_stylebox(&"hover", type, normal)
	_theme.set_stylebox(&"pressed", type, pressed)
	_theme.set_stylebox(&"hover_pressed", type, pressed)
	_theme.set_stylebox(&"disabled", type, disabled)
	_theme.set_stylebox(&"focus", type, focus)
	for item: StringName in [&"font_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
		_theme.set_color(item, type, text)
	_theme.set_color(&"font_hover_color", type, hover_text)
	_theme.set_color(&"font_disabled_color", type, Color(text, 0.5))


func _button_box(path: String, bottom: int) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = load(path)
	box.texture_margin_left = 12
	box.texture_margin_right = 12
	box.texture_margin_top = 10
	box.texture_margin_bottom = bottom
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	return box


## Parchment with a gold frame drawn `inset` in from its edge.
func _framed(parchment: StyleBox, frame_path: String, frame_margin: int, inset: float, content: float) -> LayeredStyleBox:
	var frame := _texture_box(frame_path, frame_margin)
	frame.modulate_color = GOLD
	frame.draw_center = false
	var box := LayeredStyleBox.new()
	box.layers = [parchment, frame]
	box.insets = PackedFloat32Array([0.0, inset])
	box.set_content_margin_all(content)
	return box


func _texture_box(path: String, margin: int) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = load(path)
	box.texture_margin_left = margin
	box.texture_margin_top = margin
	box.texture_margin_right = margin
	box.texture_margin_bottom = margin
	return box


func _flat(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	return box


## The gilt frame: drawn wholly outside the art (the expand margins), its
## outer FRAME_GOLD pixels `gold` and the rest -- the line against the art --
## dark ink, which is the box's fill showing between the band and the art.
## Content margins are pinned to 0: left unset, a StyleBoxFlat's border
## would count as one and push the art inwards.
func _frame(gold: Color, width := FRAME_WIDTH, band := FRAME_GOLD) -> StyleBoxFlat:
	var box := _flat(INK)
	box.border_color = gold
	box.set_border_width_all(band)
	box.set_expand_margin_all(width)
	box.set_content_margin_all(0)
	box.set_corner_radius_all(FRAME_RADIUS)
	return box


func _outline(color: Color, width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.draw_center = false
	box.border_color = color
	box.set_border_width_all(width)
	box.set_corner_radius_all(4)
	box.set_expand_margin_all(width)
	return box


func _weight(path: String, weight: int) -> FontVariation:
	var font := FontVariation.new()
	font.base_font = load(path)
	font.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): weight}
	return font
