class_name ThemeIcon
extends TextureRect

## An icon the theme supplies by name -- `coin`, `shield`, `laurel`, `points`, `chain`,
## `stage_built`, `stage_open` -- so no scene or script holds a texture path
## or a colour, and swapping the theme swaps the icons (docs/14, *W*).
##
## Icon, tint and size all come from the theme's `GameIcons` type: the texture
## by `icon_name`, the tint from the colour of the same name if the theme has
## one (the board-game icons are white line art; the RPG stage marks carry
## their own colours and have none), the size from `icon_size`. Re-read
## whenever the theme changes, including on entering a themed tree.

const THEME_TYPE := &"GameIcons"

var icon_name: StringName = &"":
	set(value):
		icon_name = value
		_refresh()


func _init(name_in_theme: StringName = &"") -> void:
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_name = name_in_theme


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_refresh()


func _refresh() -> void:
	var known := not icon_name.is_empty() and has_theme_icon(icon_name, THEME_TYPE)
	texture = get_theme_icon(icon_name, THEME_TYPE) if known else null
	self_modulate = get_theme_color(icon_name, THEME_TYPE) \
			if known and has_theme_color(icon_name, THEME_TYPE) else Color.WHITE
	var side := get_theme_constant(&"icon_size", THEME_TYPE)
	custom_minimum_size = Vector2(side, side)
