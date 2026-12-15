class_name ScoreViewTest
extends RefCounted

## `ScoreView` -- the seven columns, ranked, and who won.

const VIEW_SCENE := preload("res://Scenes/UI/score.tscn")


func run(t) -> void:
	_test_the_columns_are_the_rulebook_s(t)
	_test_it_shows_the_ranking(t)
	_test_headlines(t)
	_test_the_menu_button(t)
	_test_the_science_choices(t)


func _test_the_columns_are_the_rulebook_s(t) -> void:
	t.section("score: the columns, in the rulebook's order")

	# docs/04: military, treasury, wonders, civilian, science, commercial, guilds.
	var titles := ScoreView.COLUMN_TITLES
	t.check(titles.slice(2, 9) == PackedStringArray(["Military", "Treasury", "Wonder",
		"Civilian", "Science", "Commercial", "Guilds"]), "the seven scoring columns in order")
	t.check(titles[titles.size() - 1] == "Total", "then the total")

	var score := ScoreBreakdown.new(0)
	score.military = -2
	score.treasury = 3
	score.wonders = 5
	score.civilian = 7
	score.science = 11
	score.commercial = 13
	score.guilds = 17
	var values := ScoreView.row_values(score)
	var expected: Array[int] = [-2, 3, 5, 7, 11, 13, 17]
	t.check(values.slice(0, 7) == expected, "each value lands in its own column")
	t.check(values[7] == score.total(), "and the total is ScoreBreakdown's own")


func _test_it_shows_the_ranking(t) -> void:
	t.section("score: every seat, best first")

	var state := UiFixtures.finished_state(4, 11)
	var standings := Standings.of(state)
	var seats := SeatSnapshot.of_all(state)
	var view := _view()
	view.open(standings, seats, 1)
	var rows := _rows(view)

	t.check(view.is_open(), "it opens")
	t.check(rows.size() == 4, "a row per seat")
	var order_right := true
	var values_right := true
	for place in 4:
		var score: ScoreBreakdown = standings.ranked[place]
		var name := seats[score.seat].city_name()
		order_right = order_right and rows[place][1].begins_with(name)
		var values := ScoreView.row_values(score)
		for column in values.size():
			values_right = values_right and rows[place][2 + column] == str(values[column])
	t.check(order_right, "in Standings' order")
	t.check(values_right, "each row's numbers are that seat's breakdown")
	var marked := 0
	for row: PackedStringArray in rows:
		if row[1].ends_with("(you)"):
			marked += 1
	t.check(marked == 1, "the human is marked, once")
	t.check(rows[0][0].ends_with("*"), "the winner is starred")
	t.check(_header_is_marked(view.get_node("%Grid").get_children(), ScoreView.COLUMN_TITLES.size()),
		"the header row, and only it, is drawn as column headers (W)")
	view.free()


## The first `width` cells carry the header variation, the next one none.
static func _header_is_marked(cells: Array[Node], width: int) -> bool:
	for index in width:
		if (cells[index] as Control).theme_type_variation != &"ColumnHeader":
			return false
	return (cells[width] as Control).theme_type_variation == &""


func _test_headlines(t) -> void:
	t.section("score: the headline says who won")

	var state := UiFixtures.finished_state(4, 11)
	var seats := SeatSnapshot.of_all(state)
	var standings := Standings.of(state)
	var winner: int = standings.winners[0]
	var loser := (winner + 1) % 4

	t.check(ScoreView.headline(standings, seats, winner) == "You win!", "the human won")
	t.check(ScoreView.headline(standings, seats, loser)
			== "%s wins" % seats[winner].city_name(), "someone else won, and is named")

	var shared: Array[int] = [winner, loser]
	standings.winners = shared
	t.check(ScoreView.headline(standings, seats, loser) == "You share the win!",
		"a tie on points and coins is a shared win, not a made-up tie-break")
	var third := (winner + 2) % 4
	t.check(ScoreView.headline(standings, seats, third).ends_with("share the win"),
		"and says so to the others")


func _test_the_menu_button(t) -> void:
	t.section("score: back to the menu")

	var view := _view()
	var asked := [0]
	view.menu_requested.connect(func() -> void: asked[0] += 1)
	var menu: Button = view.get_node("%Menu")
	t.check(menu.custom_minimum_size.y >= 48.0, "the button is big enough to hit")
	menu.pressed.emit()
	t.check(asked[0] == 1, "and asks for the menu")

	var looked := [0]
	view.table_requested.connect(func() -> void: looked[0] += 1)
	view.open(Standings.new(), [] as Array[SeatSnapshot], 0)
	var look: Button = view.get_node("%ViewTable")
	t.check(look.custom_minimum_size.y >= 48.0 and look.text == "Look at the table",
		"a button to look at the finished table, big enough to hit")
	look.pressed.emit()
	t.check(not view.is_open() and looked[0] == 1 and asked[0] == 1,
		"which puts the score away and asks for the table, not the menu")
	view.free()


func _test_the_science_choices(t) -> void:
	t.section("score: what each science symbol of choice counted as")
	t.check(ScoreView.symbol_count_text(1, Enums.ScienceSymbol.GEAR) == "a Gear"
			and ScoreView.symbol_count_text(2, Enums.ScienceSymbol.COMPASS) == "2 Compasses"
			and ScoreView.symbol_count_text(3, Enums.ScienceSymbol.TABLET) == "3 Tablets",
		"a Gear, 2 Compasses, 3 Tablets")
	var seats := SeatSnapshot.of_all(UiFixtures.fresh_state(3))
	var standings := Standings.new()
	for seat in 3:
		standings.ranked.append(ScoreBreakdown.new(seat))
	t.check(ScoreView.choices_text(standings, seats, 0).is_empty(), "nobody chose: nothing said")
	standings.ranked[2].science_choices = PackedInt32Array([0, 0, 1])
	standings.ranked[0].science_choices = PackedInt32Array([1, 0, 1])
	var text := ScoreView.choices_text(standings, seats, 0)
	t.check(text == "Your 2 symbols of choice counted as a Tablet and a Gear.
"
			+ seats[2].city_name() + "'s symbol of choice counted as a Gear.",
		"yours and a neighbour's, in the table's order, each in words: " + text)
	var view := _view()
	var choices: Label = view.get_node("%Choices")
	view.open(standings, seats, 0)
	t.check(choices.visible and choices.text == text, "shown under the table")
	standings.ranked[0].science_choices = PackedInt32Array([0, 0, 0])
	standings.ranked[2].science_choices = PackedInt32Array([0, 0, 0])
	view.open(standings, seats, 0)
	t.check(not choices.visible, "and hidden when there is nothing to say")
	view.free()


# --- helpers ------------------------------------------------------------------

func _view() -> ScoreView:
	var view: ScoreView = VIEW_SCENE.instantiate()
	UiReady.new().make_ready(view)
	return view


## The grid's cells as rows, header dropped.
func _rows(view: ScoreView) -> Array:
	var cells := PackedStringArray()
	for cell: Node in view.get_node("%Grid").get_children():
		cells.append((cell as Label).text)
	var width := ScoreView.COLUMN_TITLES.size()
	var rows := []
	for start in range(width, cells.size(), width):
		rows.append(cells.slice(start, start + width))
	return rows
