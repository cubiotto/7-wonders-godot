class_name UiFixtures
extends RefCounted

## Game states for UI tests, built by Core itself rather than by hand, so a
## view is always tested against the shapes the rules engine really produces.

## One board per city, side A, in a fixed order, so a table of any size has
## seven distinct cities to draw from.
const CITIES: Array[String] = [
	"alexandria_a", "babylon_a", "ephesos_a", "gizah_a",
	"halikarnassos_a", "olympia_a", "rhodos_a",
]


## A table at the start of the game: nothing built, starting coins.
static func fresh_state(count: int) -> GameState:
	var wonders: Array[WonderData] = []
	for index in count:
		wonders.append(load("res://Data/Wonders/%s.tres" % CITIES[index]))
	return GameState.create(wonders, SeededRng.new(1))


## A table at the end of the game, played through by random seats. Random
## because it is fast and makes a varied city -- this is for drawing, not for
## measuring anyone. Null if a turn was refused, which `AiArena` treats as a
## failure in its own right.
static func finished_state(count: int, seed_value: int) -> GameState:
	var levels: Array = []
	for index in count:
		levels.append(AiArena.RANDOM)
	return AiArena.play(count, seed_value, levels)


## Settings as a player who has never changed one: the scratch file the test
## runner points `Settings` at is removed, and nothing is loaded. Null, and
## touching nothing, if `Settings` is somehow on the player's own file.
static func fresh_settings() -> Settings:
	var path := Settings.file()
	if path == Settings.DEFAULT_PATH:
		return null
	DirAccess.remove_absolute(path)
	Settings.use_file(path)
	return Settings.current()
