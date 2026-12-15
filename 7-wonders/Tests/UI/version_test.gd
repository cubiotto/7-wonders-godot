class_name VersionTest
extends RefCounted

## The game's version (2026-09-28): its shape, the number Android is given,
## the line on the settings screen, and that the changelog's newest entry is
## this version -- so the two cannot drift apart.

const SETTINGS_SCENE := preload("res://Scenes/UI/settings.tscn")

var _readier := UiReady.new()


func run(t) -> void:
	_test_the_version(t)
	_test_the_settings_screen_shows_it(t)
	_test_the_changelog_has_it(t)


func _test_the_version(t) -> void:
	t.section("version: MAJOR.MINOR.PATCH, each part a number under 100")
	var parts := GameVersion.VERSION.split(".")
	var whole := parts.size() == 3
	for part in parts:
		whole = whole and part.is_valid_int() and int(part) >= 0 and int(part) < 100
	t.check(whole, "%s is three numbers under 100" % GameVersion.VERSION)
	t.check(GameVersion.code_of("1.2.3") == 10203 and GameVersion.code_of("2.0.0") == 20000,
		"Android's number: 1.2.3 is 10203, 2.0.0 is 20000")
	t.check(GameVersion.code_of("1.10.0") > GameVersion.code_of("1.9.9") and GameVersion.code_of("1.0.1") > GameVersion.code_of("1.0.0"),
		"a later version always gets a larger number")
	t.check(GameVersion.code() == GameVersion.code_of(GameVersion.VERSION), "this version's: %d" % GameVersion.code())
	t.check(GameVersion.code() > 0, "above 0, so Android installs it over nothing older")
	t.check(GameVersion.RELEASED.length() == 10 and GameVersion.RELEASED[4] == "-" and GameVersion.RELEASED[7] == "-",
		"a release date, year first: %s" % GameVersion.RELEASED)
	t.check(GameVersion.text() == "Version %s (%s)" % [GameVersion.VERSION, GameVersion.RELEASED],
		"said as: %s" % GameVersion.text())


func _test_the_settings_screen_shows_it(t) -> void:
	t.section("version: shown at the foot of the settings screen")
	var view: SettingsView = SETTINGS_SCENE.instantiate()
	_readier.make_ready(view)
	var label: Label = view.get_node("%Version")
	t.check(label.text.contains(GameVersion.VERSION) and label.text.contains(GameVersion.RELEASED),
		"it reads: %s" % label.text)
	var rows := label.get_parent()
	t.check(label.get_index() == rows.get_child_count() - 2 and rows.get_child(rows.get_child_count() - 1).name == &"Close",
		"just above Close")
	view.free()


func _test_the_changelog_has_it(t) -> void:
	t.section("version: the changelog's newest entry is this version")
	var path := ProjectSettings.globalize_path("res://").path_join("../CHANGELOG.md").simplify_path()
	t.check(FileAccess.file_exists(path), "CHANGELOG.md at the repository root")
	var newest := ""
	for line in FileAccess.get_file_as_string(path).split("\n"):
		if line.begins_with("## "):
			newest = line
			break
	t.check(newest.begins_with("## %s " % GameVersion.VERSION) and newest.contains(GameVersion.RELEASED),
		"its first entry is %s of %s: '%s'" % [GameVersion.VERSION, GameVersion.RELEASED, newest])
