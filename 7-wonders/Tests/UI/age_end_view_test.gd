class_name AgeEndViewTest
extends RefCounted

## `AgeEndView` -- the war at the end of an age, seat by seat.

const VIEW_SCENE := preload("res://Scenes/UI/age_end.tscn")


func run(t) -> void:
	_test_outcome_words(t)
	_test_each_seat_against_each_neighbour(t)
	_test_it_reads_real_conflicts(t)
	_test_continue(t)


func _test_outcome_words(t) -> void:
	t.section("age end: a result in words")

	t.check(AgeEndView.outcome_text(3) == "Won +3", "a win says what it earned")
	t.check(AgeEndView.outcome_text(-1) == "Lost -1", "a defeat keeps its minus")
	t.check(AgeEndView.outcome_text(0) == "Draw", "a draw is a draw")
	t.check(AgeEndView.outcome_text(null) == "?", "a missing result does not pose as a draw")


func _test_each_seat_against_each_neighbour(t) -> void:
	t.section("age end: every seat, against the left and against the right")

	# Three seats: 0 beats its left (1) and loses to its right (2) -- the
	# rulebook's own point that one seat can do both in one age.
	var seats := SeatSnapshot.of_all(UiFixtures.fresh_state(3))
	var zero := seats[0]
	var events: Array[GameEvent] = [
		GameEvent.coins_to_bank(0, 2),   # not a conflict: must be ignored
		GameEvent.conflict_resolved(0, zero.left_seat, 3),
		GameEvent.conflict_resolved(0, zero.right_seat, -1),
		GameEvent.conflict_resolved(1, seats[1].left_seat, 0),
		GameEvent.conflict_resolved(1, seats[1].right_seat, -1),
		GameEvent.conflict_resolved(2, seats[2].left_seat, 3),
		GameEvent.conflict_resolved(2, seats[2].right_seat, 0),
	]
	var view := _view()
	view.open(2, events, seats, 0)
	t.check(view.is_open(), "it opens")
	t.check(view.get_node("%Title").text == "End of Age II", "titled with its age")

	var rows := _rows(view)
	t.check(rows.size() == 3, "a row per seat")
	t.check(rows[0][0].ends_with("(you)"), "the human's row is marked")
	t.check(rows[0][1] == "Won +3" and rows[0][2] == "Lost -1",
		"seat 0 won on its left and lost on its right")
	t.check(rows[1][1] == "Draw" and rows[1][2] == "Lost -1", "seat 1's two results")
	t.check(rows[2][1] == "Won +3" and rows[2][2] == "Draw", "seat 2's two results")
	t.check(AgeEndView.conflicts_of(events).size() == 6, "the coin event was left out")
	t.check(ScoreViewTest._header_is_marked(view.get_node("%Grid").get_children(),
			AgeEndView.COLUMN_TITLES.size()),
		"the header row, and only it, is drawn as column headers (W)")
	view.free()


func _test_it_reads_real_conflicts(t) -> void:
	t.section("age end: it reads what ConflictResolver really reports")

	# A fresh table has no shields anywhere, so every fight is a draw -- which
	# makes the expected table obvious while the events are Core's own.
	var state := UiFixtures.fresh_state(4)
	var events := ConflictResolver.resolve_age(state, 1)
	var seats := SeatSnapshot.of_all(state)
	var view := _view()
	view.open(1, events, seats, 2)
	var rows := _rows(view)
	var all_draws := true
	for row: PackedStringArray in rows:
		all_draws = all_draws and row[1] == "Draw" and row[2] == "Draw"
	t.check(rows.size() == 4, "a row per seat")
	t.check(all_draws, "every seat drew both fights, and nothing reads as missing")
	t.check(rows[2][0].ends_with("(you)") and not rows[0][0].ends_with("(you)"),
		"the human is marked wherever they sit")
	view.free()


func _test_continue(t) -> void:
	t.section("age end: Continue dismisses it")

	var view := _view()
	view.open(1, [] as Array[GameEvent], SeatSnapshot.of_all(UiFixtures.fresh_state(3)), 0)
	var dismissed := [0]
	view.dismissed.connect(func() -> void: dismissed[0] += 1)
	var button: Button = view.get_node("%Continue")
	t.check(button.custom_minimum_size.y >= 48.0, "Continue is big enough to hit")
	button.pressed.emit()
	t.check(dismissed[0] == 1, "and pressing it says so")
	t.check(view.mouse_filter == Control.MOUSE_FILTER_STOP, "modal while it is up")
	view.free()


# --- helpers ------------------------------------------------------------------

func _view() -> AgeEndView:
	var view: AgeEndView = VIEW_SCENE.instantiate()
	UiReady.new().make_ready(view)
	return view


## The grid's cells as rows, header dropped.
func _rows(view: AgeEndView) -> Array:
	var cells := PackedStringArray()
	for cell: Node in view.get_node("%Grid").get_children():
		cells.append((cell as Label).text)
	var width := AgeEndView.COLUMN_TITLES.size()
	var rows := []
	for start in range(width, cells.size(), width):
		rows.append(cells.slice(start, start + width))
	return rows
