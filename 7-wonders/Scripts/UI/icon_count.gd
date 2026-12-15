class_name IconCount
extends HBoxContainer

## An icon and a value beside it -- a coin and "3", a shield and "2" -- where
## session S-V4 wrote "3 coins". The words are kept as the tooltip, a desktop
## extra: the number is always on screen and the icon is its unit.
##
## The icon is a `ThemeIcon`, so it comes from the theme. Its children are
## made here rather than in a scene, so a scene only needs this node with
## `icon_name` set, and it can be filled before it is ready.

@export var icon_name: StringName = &"":
	set(value):
		icon_name = value
		_icon.icon_name = value

var _icon := ThemeIcon.new()
var _label := Label.new()


func _init() -> void:
	add_theme_constant_override(&"separation", 6)
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_icon)
	add_child(_label)


## `words` is the old wording ("3 coins"), shown on hover.
func show_value(value: String, words: String) -> void:
	_label.text = value
	tooltip_text = words


func value() -> String:
	return _label.text


func words() -> String:
	return tooltip_text


func icon() -> ThemeIcon:
	return _icon
