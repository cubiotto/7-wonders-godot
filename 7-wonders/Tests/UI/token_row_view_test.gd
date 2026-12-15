class_name TokenRowViewTest
extends RefCounted

## `TokenRowView` -- a seat's conflict tokens and their total.

const ROW_SCENE := preload("res://Scenes/Components/token_row.tscn")


func run(t) -> void:
	_test_it_shows_what_it_is_told(t)
	_test_totals(t)
	_test_token_text_is_signed(t)
	_test_redrawing_replaces_the_marks(t)
	_test_it_does_not_share_the_caller_s_array(t)
	_test_it_matches_the_values_core_awards(t)
	_test_it_can_be_filled_before_it_is_ready(t)


func _test_it_shows_what_it_is_told(t) -> void:
	t.section("token row: it shows what it is told")

	var row := _view()
	row.show_tokens([1, 3, -1])

	t.check(_marks(row) == PackedStringArray(["+1", "+3", "-1"]),
		"one mark per token, in order")
	t.check((row.get_node("%Total") as IconCount).value() == "+3", "the total is shown signed")
	t.check((row.get_node("%Total") as IconCount).icon().icon_name == &"laurel",
		"beside a laurel, as the game's victory tokens show (W)")
	t.check((row.get_node("%Total") as IconCount).words() == "Conflict tokens: +3",
		"and says what it is in words, on hover")
	var expected: Array[int] = [1, 3, -1]
	t.check(row.tokens() == expected, "it remembers the tokens")

	row.free()


func _test_totals(t) -> void:
	t.section("token row: totals, including negative ones")

	var row := _view()

	row.show_tokens([])
	t.check(row.total() == 0, "no tokens is zero")
	t.check(_marks(row).is_empty(), "and draws no marks")
	t.check((row.get_node("%Total") as IconCount).value() == "0", "zero is shown unsigned")

	# A seat that lost every fight in a three-age game. Showing this as 6 would
	# misreport the one thing this row exists to say.
	row.show_tokens([-1, -1, -1, -1, -1, -1])
	t.check(row.total() == -6, "six defeats total minus six")
	t.check((row.get_node("%Total") as IconCount).value() == "-6", "and read as minus six")

	row.show_tokens([1, 3, 5, -1])
	t.check(row.total() == 8, "a mixed record adds up")

	row.free()


func _test_token_text_is_signed(t) -> void:
	t.section("token row: a win and a loss cannot be confused")

	t.check(TokenRowView.token_text(1) == "+1", "an Age I victory")
	t.check(TokenRowView.token_text(3) == "+3", "an Age II victory")
	t.check(TokenRowView.token_text(5) == "+5", "an Age III victory")
	t.check(TokenRowView.token_text(-1) == "-1", "a defeat keeps its minus")
	t.check(TokenRowView.token_text(0) == "0", "a draw is bare")


func _test_redrawing_replaces_the_marks(t) -> void:
	t.section("token row: redrawing replaces rather than appends")

	# This row is redrawn at every age end, three times a game per seat.
	var row := _view()
	row.show_tokens([1])
	row.show_tokens([1, 3])
	row.show_tokens([1, 3, 5])
	t.check(_marks(row).size() == 3, "three redraws leave three marks, not six")

	row.show_tokens([])
	t.check(_marks(row).is_empty(), "and clearing really clears")

	row.free()


func _test_it_does_not_share_the_caller_s_array(t) -> void:
	t.section("token row: it copies what it is handed")

	# `PlayerState.conflict_tokens` is live, and the AI clones positions.
	# Holding the caller's array would let the row change under itself, or let
	# a caller change the row.
	var row := _view()
	var live: Array[int] = [1, 3]
	row.show_tokens(live)

	live.append(5)
	t.check(row.total() == 4, "appending to the caller's array does not change the row")

	var read_back := row.tokens()
	read_back.append(99)
	t.check(row.total() == 4, "and changing what tokens() returned does not either")

	row.free()


func _test_it_matches_the_values_core_awards(t) -> void:
	t.section("token row: the values are the ones Core hands out")

	# Rather than hard-coding 1/3/5 twice, take them from the resolver. If the
	# rule changes, this row is drawing whatever Core now awards.
	var row := _view()
	var awarded: Array[int] = [
		ConflictResolver.victory_token(1),
		ConflictResolver.victory_token(2),
		ConflictResolver.victory_token(3),
		ConflictResolver.DEFEAT_TOKEN,
	]
	row.show_tokens(awarded)

	t.check(_marks(row) == PackedStringArray(["+1", "+3", "+5", "-1"]),
		"a win in each age and one defeat")
	t.check(row.total() == 8, "which totals eight")

	row.free()


func _test_it_can_be_filled_before_it_is_ready(t) -> void:
	t.section("token row: it survives being filled before it is ready")

	var row: TokenRowView = ROW_SCENE.instantiate()
	row.show_tokens([5, -1])
	row.notification(Node.NOTIFICATION_READY)

	t.check(_marks(row) == PackedStringArray(["+5", "-1"]), "the marks arrive once ready")
	t.check((row.get_node("%Total") as IconCount).value() == "+4", "and so does the total")

	row.free()


# --- helpers ------------------------------------------------------------------

func _view() -> TokenRowView:
	var row: TokenRowView = ROW_SCENE.instantiate()
	row.notification(Node.NOTIFICATION_READY)
	return row


func _marks(row: TokenRowView) -> PackedStringArray:
	var found := PackedStringArray()
	for label: Node in row.get_node("%Marks").get_children():
		found.append((label as Label).text)
	return found
