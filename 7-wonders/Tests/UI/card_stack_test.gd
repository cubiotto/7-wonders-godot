class_name CardStackTest
extends RefCounted

## `CardStack` -- cards at their printed shape, as large as the space allows, in a row or an
## overlapping stack.
##
## A `--script` run has no layout pass, so the container itself never sorts
## here (backlog T1). Its arithmetic is a pure static function, and that is
## what is tested: every rect it hands out, for rows and stacks, roomy and
## cramped. Applying the rects is one `fit_child_in_rect()` per child, checked
## in a real tree by the art probe.

const ROW_GAP := 8.0
const BAND := 0.25


func run(t) -> void:
	_test_nothing_to_lay_out(t)
	_test_a_row_limited_by_width(t)
	_test_a_row_limited_by_height(t)
	_test_a_stack_shows_each_band(t)
	_test_the_touch_floor_holds_in_a_stack(t)
	_test_a_cramped_stack_keeps_the_floor(t)
	_test_later_cards_lie_on_top(t)
	_test_the_minimum_size_is_the_floor(t)
	_test_a_stack_can_grow_to_its_width(t)


func _test_nothing_to_lay_out(t) -> void:
	t.section("card stack: nothing to lay out")

	t.check(CardStack.card_rects(0, Vector2(500, 500), false, 1.0, ROW_GAP, true).is_empty(),
		"no cards, no rects")
	var one := CardStack.card_rects(1, Vector2(200, 310), true, BAND, 0.0, false)
	t.check(one.size() == 1, "one card, one rect")
	t.check(one[0].size.is_equal_approx(Vector2(200, 310)), "filling a card-shaped space exactly")
	var big := CardStack.card_rects(1, Vector2(500, 775), true, BAND, 0.0, false)
	t.check(big[0].size.is_equal_approx(CardView.NATIVE_SIZE),
		"but never past the art's own 300x465, however much room -- past it the art goes soft")
	var wide := CardStack.card_rects(2, Vector2(2000, 1000), false, 1.0, ROW_GAP, true)
	t.check(wide[0].size.is_equal_approx(CardView.NATIVE_SIZE), "in a row as in a stack")
	var stack := CardStack.new()
	t.check(stack.get_minimum_size() == Vector2.ZERO, "an empty stack asks for no room")
	stack.free()


func _test_a_row_limited_by_width(t) -> void:
	t.section("card stack: a hand of seven, narrower than it is tall enough for")

	# 1000 across and 400 high: seven cards at 400 high would need 2000.
	var rects := CardStack.card_rects(7, Vector2(1000, 400), false, 1.0, ROW_GAP, true)
	var width := (1000.0 - 6 * ROW_GAP) / 7.0
	t.check(rects.size() == 7, "a rect per card")
	t.check(_all_card_shaped(rects), "every one card-shaped and all the same")
	t.check(is_equal_approx(rects[0].size.x, width), "as wide as seven fit, gaps included")
	t.check(is_equal_approx(rects[6].end.x, 1000.0), "reaching exactly the far edge")
	t.check(is_equal_approx(rects[1].position.x - rects[0].end.x, ROW_GAP), "with the gap between")
	t.check(is_equal_approx(rects[0].position.y, (400.0 - rects[0].size.y) / 2.0),
		"and centred in the height left over")


func _test_a_row_limited_by_height(t) -> void:
	t.section("card stack: a short hand in a wide row")

	# Two cards in 1000x310: the height is the limit, 200x310 each.
	var rects := CardStack.card_rects(2, Vector2(1000, 310), false, 1.0, ROW_GAP, true)
	t.check(rects[0].size.is_equal_approx(Vector2(200, 310)), "as tall as the row")
	var total := 2 * 200.0 + ROW_GAP
	t.check(is_equal_approx(rects[0].position.x, (1000.0 - total) / 2.0), "centred along the row")
	var start := CardStack.card_rects(2, Vector2(1000, 310), false, 1.0, ROW_GAP, false)
	t.check(is_zero_approx(start[0].position.x), "or at its start when not centred")


func _test_a_stack_shows_each_band(t) -> void:
	t.section("card stack: a roomy stack shows each card's printed band")

	# 300 wide, room to spare: full-size 300x465 cards, each showing its top
	# quarter -- 116.25px, over the touch floor.
	var rects := CardStack.card_rects(3, Vector2(300, 1000), true, BAND, 0.0, false)
	t.check(_all_card_shaped(rects), "every card card-shaped")
	t.check(rects[0].size.is_equal_approx(Vector2(300, 465)), "as wide as the column")
	t.check(is_equal_approx(rects[1].position.y - rects[0].position.y, 116.25),
		"each card showing its top quarter")
	t.check(is_zero_approx(rects[0].position.y), "from the top of the column")
	t.check(is_zero_approx(rects[0].position.x), "and across its whole width")


func _test_the_touch_floor_holds_in_a_stack(t) -> void:
	t.section("card stack: a narrow stack shows at least 48px of every card")

	# 100 wide: cards 100x155, whose quarter is 38.75px -- too thin to hit.
	var rects := CardStack.card_rects(5, Vector2(100, 600), true, BAND, 0.0, false)
	t.check(rects[0].size.is_equal_approx(Vector2(100, 155)), "cards as wide as the column")
	t.check(_steps_at_least(rects, true, CardView.TOUCH_FLOOR), "every band at least 48px")
	t.check(is_equal_approx(rects[1].position.y - rects[0].position.y, CardView.TOUCH_FLOOR),
		"and exactly 48, the floor rather than the quarter")


func _test_a_cramped_stack_keeps_the_floor(t) -> void:
	t.section("card stack: a stack short of height shrinks its cards, not its bands")

	# Four cards in 200x300. At full width they would need 310 + 3 x 77.5.
	var rects := CardStack.card_rects(4, Vector2(200, 300), true, BAND, 0.0, false)
	t.check(_all_card_shaped(rects), "still card-shaped")
	t.check(rects[3].end.y <= 300.0 + 0.01, "the last card ends inside the column")
	t.check(rects[0].size.x < 200.0, "because the cards are narrower than the column")
	t.check(_steps_at_least(rects, true, CardView.TOUCH_FLOOR), "and no band under 48px")
	t.check(is_equal_approx(rects[0].position.x, (200.0 - rects[0].size.x) / 2.0),
		"centred across the column")

	# Six in the same column cannot fit even at the smallest card: the floor
	# wins, and the minimum size is what keeps the room for it.
	var six := CardStack.card_rects(6, Vector2(200, 300), true, BAND, 0.0, false)
	t.check(six[0].size.is_equal_approx(CardView.MIN_SIZE), "never smaller than the smallest card")
	t.check(_steps_at_least(six, true, CardView.TOUCH_FLOOR), "and still no band under 48px")


func _test_later_cards_lie_on_top(t) -> void:
	t.section("card stack: each card starts below the band of the one before")

	var rects := CardStack.card_rects(4, Vector2(150, 800), true, BAND, 0.0, false)
	var ordered := true
	for index in range(1, rects.size()):
		ordered = ordered and rects[index].position.y > rects[index - 1].position.y \
			and rects[index].position.y < rects[index - 1].end.y
	t.check(ordered, "overlapping, each lower down than the last -- so a band's tap is its own card's")


func _test_the_minimum_size_is_the_floor(t) -> void:
	t.section("card stack: the room it asks for is the smallest legal layout")

	var stack := CardStack.new()
	stack.vertical = true
	stack.visible_fraction = BAND
	stack.gap = 0.0
	for index in 6:
		var card := Control.new()
		stack.add_child(card)
	var expected := Vector2(CardView.MIN_SIZE.x, CardView.MIN_SIZE.y + 5 * CardView.TOUCH_FLOOR)
	t.check(stack.get_minimum_size().is_equal_approx(expected),
		"six cards: one smallest card plus five 48px bands (%s)" % stack.get_minimum_size())
	(stack.get_child(0) as Control).visible = false
	t.check(is_equal_approx(stack.get_minimum_size().y, CardView.MIN_SIZE.y + 4 * CardView.TOUCH_FLOOR),
		"a hidden card takes no room")

	var row := CardStack.new()
	for index in 3:
		row.add_child(Control.new())
	t.check(row.get_minimum_size().is_equal_approx(
			Vector2(3 * CardView.MIN_SIZE.x + 2 * row.gap, CardView.MIN_SIZE.y)),
		"a row of three: three smallest cards and two gaps")
	stack.free()
	row.free()


func _test_a_stack_can_grow_to_its_width(t) -> void:
	t.section("card stack: on a scrolling page a stack asks for the height its width needs")

	var stack := CardStack.new()
	stack.vertical = true
	stack.visible_fraction = BAND
	stack.gap = 0.0
	for index in 3:
		stack.add_child(Control.new())
	stack.size = Vector2(200, 100)
	var fitted := stack.get_minimum_size()
	t.check(is_equal_approx(fitted.y, CardView.MIN_SIZE.y + 2 * CardView.TOUCH_FLOOR),
		"without it, only the smallest legal stack")
	stack.grow_to_width = true
	var grown := stack.get_minimum_size()
	# 200 wide: cards 200x310, each showing 77.5 of itself -- 310 + 2 x 77.5.
	t.check(is_equal_approx(grown.y, 310.0 + 2 * 77.5), "with it, cards as wide as the column (%s)" % grown)
	t.check(is_equal_approx(grown.x, CardView.MIN_SIZE.x), "and the width stays free, so the column can narrow")
	stack.size = Vector2(900, 100)
	t.check(is_equal_approx(stack.get_minimum_size().y, 465.0 + 2 * 116.25),
		"a column wider than a card asks for native-size cards, no bigger")
	stack.free()


# --- helpers ------------------------------------------------------------------

func _all_card_shaped(rects: Array[Rect2]) -> bool:
	for rect: Rect2 in rects:
		if not is_equal_approx(rect.size.x / rect.size.y, CardView.ASPECT):
			return false
		if not rect.size.is_equal_approx(rects[0].size):
			return false
	return true


func _steps_at_least(rects: Array[Rect2], vertical: bool, floor_px: float) -> bool:
	for index in range(1, rects.size()):
		var step := rects[index].position.y - rects[index - 1].position.y if vertical \
			else rects[index].position.x - rects[index - 1].position.x
		if step < floor_px - 0.01:
			return false
	return true
