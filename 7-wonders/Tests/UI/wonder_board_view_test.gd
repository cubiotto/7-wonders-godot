class_name WonderBoardViewTest
extends RefCounted

## `WonderBoardView` -- a seat's wonder board and how far it is built.
##
## The stage markers are the part worth testing hard. Eleven of the fourteen
## boards have three stages, so anything that assumes three is right most of
## the time and wrong exactly where it matters: Rhodes B has two and Giza B
## has four. Every assertion here that counts markers runs against all three.

const BOARD_SCENE := preload("res://Scenes/Components/wonder_board.tscn")

## One of each stage count in the base game.
const TWO_STAGE := "rhodos_b"
const THREE_STAGE := "gizah_a"
const FOUR_STAGE := "gizah_b"


func run(t) -> void:
	_test_it_shows_what_it_is_told(t)
	_test_a_tap_asks_to_open(t)
	_test_stage_count_is_never_assumed(t)
	_test_progress_marks_the_right_stages(t)
	_test_a_count_past_the_end_is_clamped(t)
	_test_redrawing_replaces_the_markers(t)
	_test_sides(t)
	_test_it_can_be_filled_before_it_is_ready(t)


func _test_it_shows_what_it_is_told(t) -> void:
	t.section("wonder board: it shows what it is told, as art")

	var wonder := _wonder(THREE_STAGE)
	var view := _view()
	view.show_wonder(wonder, 0)

	t.check(view.wonder() == wonder, "it remembers the board it was given")
	t.check(view.built_count() == 0, "and the progress")
	t.check(view.get_node("%Art").texture == wonder.art, "the art is the board's art")
	# The name, the side and "Produces" are printed on the board already, and
	# in words they are in the large view -- wonder_detail_view_test.
	var words := view.find_children("*", "Label", true, false)
	t.check(words.is_empty(), "no words are left on the board -- the stage marks are icons (W)")
	var frame: AspectRatioContainer = view.get_node("%Frame")
	t.check(is_equal_approx(frame.ratio, float(wonder.art.get_width()) / wonder.art.get_height()),
		"the board keeps its own shape (%.3f)" % frame.ratio)
	t.check(frame.stretch_mode == AspectRatioContainer.STRETCH_FIT, "as large as fits, never cropped")
	t.check(frame.ratio > 2.0 and frame.ratio < 2.1, "about 2.07:1, as measured on the files")

	view.free()


func _test_a_tap_asks_to_open(t) -> void:
	t.section("wonder board: the whole board is a tap target")

	var wonder := _wonder(TWO_STAGE)
	var view := _view()
	var tap: Button = view.get_node("%Tap")
	var asked: Array[WonderData] = []
	view.wonder_chosen.connect(func(chosen: WonderData) -> void: asked.append(chosen))
	tap.pressed.emit()
	t.check(asked.is_empty(), "an empty board asks for nothing")
	view.show_wonder(wonder, 1)
	tap.pressed.emit()
	t.check(asked.size() == 1 and asked[0] == wonder, "a tap asks for the board shown")
	t.check(not tap.disabled, "and is live")
	t.check(tap.custom_minimum_size.x >= 48.0 and tap.custom_minimum_size.y >= 48.0,
		"and never smaller than 48x48")
	t.check(tap.custom_minimum_size == WonderBoardView.MIN_SIZE, "the size the script declares")
	t.check((view.get_node("%Art") as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"the art lets the tap through to the button")
	t.check(is_equal_approx(WonderBoardView.ratio_of(null), WonderBoardView.DEFAULT_RATIO),
		"with nothing shown, the usual shape")
	view.free()


func _test_stage_count_is_never_assumed(t) -> void:
	t.section("wonder board: two, three and four stage boards all draw right")

	for id: String in [TWO_STAGE, THREE_STAGE, FOUR_STAGE]:
		var wonder := _wonder(id)
		var view := _view()
		view.show_wonder(wonder, 0)
		t.check(_markers(view).size() == wonder.stage_count(),
			"%s draws its %d stages" % [id, wonder.stage_count()])
		view.free()

	# And the fixtures really are different, or the loop above proves nothing.
	t.check(_wonder(TWO_STAGE).stage_count() == 2, "Rhodes B has two stages")
	t.check(_wonder(THREE_STAGE).stage_count() == 3, "Giza A has three")
	t.check(_wonder(FOUR_STAGE).stage_count() == 4, "Giza B has four")


func _test_progress_marks_the_right_stages(t) -> void:
	t.section("wonder board: progress marks the stages already built")

	var view := _view()
	view.show_wonder(_wonder(FOUR_STAGE), 2)
	var marks := _markers(view)

	t.check(marks.size() == 4, "all four stages are drawn")
	t.check(marks[0] == WonderBoardView.BUILT_ICON, "the first is built")
	t.check(marks[1] == WonderBoardView.BUILT_ICON, "the second is built")
	t.check(marks[2] == WonderBoardView.UNBUILT_ICON, "the third is not")
	t.check(marks[3] == WonderBoardView.UNBUILT_ICON, "nor the fourth")
	t.check(WonderBoardView.BUILT_ICON != WonderBoardView.UNBUILT_ICON,
		"and the two marks differ, so the check above can fail")
	var icons := view.get_node("%Stages").get_children()
	t.check((icons[1] as Control).tooltip_text == "Built"
			and (icons[2] as Control).tooltip_text == "Not built",
		"each mark says in words what it shows, on hover")

	view.show_wonder(_wonder(FOUR_STAGE), 4)
	for mark: StringName in _markers(view):
		t.check(mark == WonderBoardView.BUILT_ICON, "a finished wonder is all built")

	view.show_wonder(_wonder(FOUR_STAGE), 0)
	for mark: StringName in _markers(view):
		t.check(mark == WonderBoardView.UNBUILT_ICON, "an untouched wonder is none built")

	view.free()


func _test_a_count_past_the_end_is_clamped(t) -> void:
	t.section("wonder board: a count past the end does not grow the board")

	var view := _view()
	view.show_wonder(_wonder(TWO_STAGE), 9)
	t.check(_markers(view).size() == 2, "a two-stage board still draws two markers")
	for mark: StringName in _markers(view):
		t.check(mark == WonderBoardView.BUILT_ICON, "all of them built")

	view.show_wonder(_wonder(TWO_STAGE), -3)
	t.check(_markers(view).size() == 2, "a negative count still draws two")
	for mark: StringName in _markers(view):
		t.check(mark == WonderBoardView.UNBUILT_ICON, "none of them built")

	view.free()


func _test_redrawing_replaces_the_markers(t) -> void:
	t.section("wonder board: redrawing replaces rather than appends")

	# A board is redrawn every time a stage goes up. Appending would leave a
	# four-stage wonder showing sixteen markers by the end of the game.
	var view := _view()
	for built in 5:
		view.show_wonder(_wonder(FOUR_STAGE), built)
	t.check(_markers(view).size() == 4, "five redraws still leave four markers")

	view.show_wonder(_wonder(TWO_STAGE), 1)
	t.check(_markers(view).size() == 2, "and switching to a smaller board shrinks it")

	view.free()


func _test_sides(t) -> void:
	t.section("wonder board: the side has a name")

	t.check(WonderBoardView.side_text(Enums.WonderSide.A) == "A", "side A")
	t.check(WonderBoardView.side_text(Enums.WonderSide.B) == "B", "side B")


func _test_it_can_be_filled_before_it_is_ready(t) -> void:
	t.section("wonder board: it survives being filled before it is ready")

	var view: WonderBoardView = BOARD_SCENE.instantiate()
	view.show_wonder(_wonder(FOUR_STAGE), 3)
	view.notification(Node.NOTIFICATION_READY)

	t.check(_markers(view).size() == 4, "the markers arrive once ready")
	t.check(view.get_node("%Art").texture == _wonder(FOUR_STAGE).art, "and so does the art")

	view.free()


# --- helpers ------------------------------------------------------------------

func _view() -> WonderBoardView:
	var view: WonderBoardView = BOARD_SCENE.instantiate()
	view.notification(Node.NOTIFICATION_READY)
	return view


func _markers(view: WonderBoardView) -> Array[StringName]:
	var found: Array[StringName] = []
	for mark: Node in view.get_node("%Stages").get_children():
		found.append((mark as ThemeIcon).icon_name)
	return found


func _wonder(id: String) -> WonderData:
	return load("res://Data/Wonders/%s.tres" % id)
