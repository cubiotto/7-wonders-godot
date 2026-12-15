class_name IconCountTest
extends RefCounted

## `ThemeIcon` -- an icon the theme supplies by name -- and `IconCount`, an
## icon beside a value (session W). Each test gives the node a theme of its
## own, built here, so what it shows can only have come from that theme: the
## project's theme would supply the same names, and a test that passed on it
## could not tell the node's lookup from a coincidence.
##
## Out of a live tree, setting `theme` does not send
## `NOTIFICATION_THEME_CHANGED` (verified on 4.7.2) -- a tree sends it as a
## node enters. So the tests send it by hand, as the suite sends
## `NOTIFICATION_READY`: what is tested is that the node answers it.


func run(t) -> void:
	_test_icon_comes_from_the_theme(t)
	_test_icon_follows_the_theme(t)
	_test_unknown_icon_is_blank(t)
	_test_icon_count(t)


func _test_icon_comes_from_the_theme(t) -> void:
	t.section("theme icon: texture, tint and size all come from the theme")

	var theme := _theme(Color(0.2, 0.4, 0.6), 30)
	var icon := ThemeIcon.new(&"coin")
	icon.theme = theme
	icon.notification(Control.NOTIFICATION_THEME_CHANGED)
	t.check(icon.texture == theme.get_icon(&"coin", ThemeIcon.THEME_TYPE), "the theme's texture")
	t.check(icon.self_modulate == Color(0.2, 0.4, 0.6), "tinted by the colour of the same name")
	t.check(icon.custom_minimum_size == Vector2(30, 30), "at the theme's icon size")
	t.check(icon.mouse_filter == Control.MOUSE_FILTER_IGNORE, "it never takes a tap from what it sits on")

	icon.icon_name = &"plain"
	t.check(icon.texture == theme.get_icon(&"plain", ThemeIcon.THEME_TYPE), "a new name, a new texture")
	t.check(icon.self_modulate == Color.WHITE, "and an icon with no colour of its own is drawn as it is")
	icon.free()


## A node only fully sees its theme once it is in a themed tree, so an icon
## made before then must re-read when the theme reaches it.
func _test_icon_follows_the_theme(t) -> void:
	t.section("theme icon: it re-reads when the theme changes")

	var first := _theme(Color.RED, 20)
	var second := _theme(Color.GREEN, 40)
	var icon := ThemeIcon.new(&"coin")
	icon.theme = first
	icon.notification(Control.NOTIFICATION_THEME_CHANGED)
	t.check(icon.self_modulate == Color.RED, "it starts with the first theme")
	icon.theme = second
	icon.notification(Control.NOTIFICATION_THEME_CHANGED)
	t.check(icon.texture == second.get_icon(&"coin", ThemeIcon.THEME_TYPE), "the new theme's texture")
	t.check(icon.self_modulate == Color.GREEN and icon.custom_minimum_size == Vector2(40, 40),
		"its tint and its size")
	icon.free()


func _test_unknown_icon_is_blank(t) -> void:
	t.section("theme icon: a name the theme lacks draws nothing")

	var icon := ThemeIcon.new(&"no_such_icon")
	icon.theme = _theme(Color.RED, 20)
	icon.notification(Control.NOTIFICATION_THEME_CHANGED)
	t.check(icon.texture == null, "no texture -- not Godot's placeholder")
	t.check(icon.self_modulate == Color.WHITE, "and no tint")
	icon.free()


func _test_icon_count(t) -> void:
	t.section("icon count: an icon, a value, and the words on hover")

	var count := IconCount.new()
	count.icon_name = &"coin"
	count.show_value("3", "3 coins")
	t.check(count.value() == "3" and count.words() == "3 coins", "it keeps the value and the words")
	t.check(count.tooltip_text == "3 coins", "the words are its tooltip")
	t.check(count.icon().icon_name == &"coin", "its icon is the one it was named")
	var labels := count.find_children("*", "Label", false, false)
	t.check(count.get_child_count() == 2 and count.get_child(0) == count.icon() and labels.size() == 1
			and (labels[0] as Label).text == "3",
		"the icon, then the value -- and that is all it holds")
	count.show_value("", "")
	t.check(count.value() == "" and count.words() == "", "it can be emptied")
	count.free()


## A theme with a tinted `coin` and an untinted `plain`, at `size`.
func _theme(tint: Color, size: int) -> Theme:
	var theme := Theme.new()
	for name: StringName in [&"coin", &"plain"]:
		var image := Image.create(4, 4, false, Image.FORMAT_RGBA8)
		theme.set_icon(name, ThemeIcon.THEME_TYPE, ImageTexture.create_from_image(image))
	theme.set_color(&"coin", ThemeIcon.THEME_TYPE, tint)
	theme.set_constant(&"icon_size", ThemeIcon.THEME_TYPE, size)
	return theme
