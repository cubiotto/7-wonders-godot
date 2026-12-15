class_name DisplayNamesTest
extends RefCounted

## `DisplayNames` -- the words for the enums the table shows.
##
## Checked entry by entry against the enums, because their order is
## load-bearing in Core and a table that drifted would mislabel the screen
## without failing anywhere else.


func run(t) -> void:
	_test_colors(t)
	_test_science(t)
	_test_counts(t)


func _test_colors(t) -> void:
	t.section("display names: card colours line up with Enums.CardColor")

	t.check(DisplayNames.COLOR_NAMES.size() == Enums.CardColor.size(),
		"there is a name for every colour")
	t.check(DisplayNames.color_name(Enums.CardColor.BROWN) == "Brown", "BROWN")
	t.check(DisplayNames.color_name(Enums.CardColor.GREY) == "Grey", "GREY")
	t.check(DisplayNames.color_name(Enums.CardColor.BLUE) == "Blue", "BLUE")
	t.check(DisplayNames.color_name(Enums.CardColor.YELLOW) == "Yellow", "YELLOW")
	t.check(DisplayNames.color_name(Enums.CardColor.RED) == "Red", "RED")
	t.check(DisplayNames.color_name(Enums.CardColor.GREEN) == "Green", "GREEN")
	t.check(DisplayNames.color_name(Enums.CardColor.PURPLE) == "Purple", "PURPLE")
	t.check(DisplayNames.color_name(-1) == "?", "a colour off the front does not crash")
	t.check(DisplayNames.color_name(99) == "?", "nor one off the end")


func _test_science(t) -> void:
	t.section("display names: science symbols line up with Enums.ScienceSymbol")

	t.check(DisplayNames.SCIENCE_NAMES.size() == Enums.ScienceSymbol.size(),
		"there is a name for every symbol")
	t.check(DisplayNames.science_name(Enums.ScienceSymbol.TABLET) == "Tablet", "TABLET")
	t.check(DisplayNames.science_name(Enums.ScienceSymbol.COMPASS) == "Compass", "COMPASS")
	t.check(DisplayNames.science_name(Enums.ScienceSymbol.GEAR) == "Gear", "GEAR")
	t.check(DisplayNames.science_name(3) == "?", "a symbol off the end does not crash")
	t.check(not DisplayNames.WILDCARD_NAME.is_empty(), "the wildcard has a name")


func _test_counts(t) -> void:
	t.section("display names: counts agree with their number")

	t.check(DisplayNames.count_text(1, "coin", "coins") == "1 coin", "one is singular")
	t.check(DisplayNames.count_text(2, "coin", "coins") == "2 coins", "two is plural")
	t.check(DisplayNames.count_text(0, "coin", "coins") == "0 coins", "zero is plural")
	t.check(DisplayNames.points_words(1) == "1 point if the game ended now"
			and DisplayNames.points_words(23) == "23 points if the game ended now",
		"points so far say they are not final")

	var score := ScoreBreakdown.new(0)
	score.military = -2
	score.treasury = 1
	score.wonders = 3
	score.civilian = 5
	score.science = 10
	score.commercial = 4
	score.guilds = 7
	t.check(DisplayNames.score_columns_text(score) == "Military -2, Treasury 1, Wonder 3, Civilian 5, "
			+ "Science 10, Commercial 4, Guilds 7",
		"a score's seven columns, in the score screen's order, military signed: %s"
			% DisplayNames.score_columns_text(score))
	t.check(SeatPopup.score_text(score) == "Points if the game ended now: 28 ("
			+ DisplayNames.score_columns_text(score) + ")", "and the seat view's line, with its total")
	t.check(SeatPopup.score_text(null).is_empty(), "nothing without a score")
