class_name CityViewTest
extends RefCounted

## `CityView` -- a seat's city as stacks of card art, one per colour.
##
## These checks were `player_area_view_test`'s in session V2, when the stacks
## lived on the table. Since V3 the city is drawn in the seat view, and the
## checks moved with it.

var _finished: SeatSnapshot = null


func run(t) -> void:
	_test_a_stack_per_colour(t)
	_test_a_tapped_card_asks_to_open(t)
	_test_redrawing_replaces_the_city(t)


func _test_a_stack_per_colour(t) -> void:
	t.section("city: a stack of card art per colour")

	var snapshot := _finished_seat()
	var city := CityView.new()
	city.show_city(snapshot)
	var columns := city.get_children()

	var colours_held := 0
	for color: int in Enums.CardColor.values():
		if snapshot.color_counts[color] > 0:
			colours_held += 1
	t.check(columns.size() == colours_held,
		"one stack for each colour the seat holds, and none for the rest")
	t.check(colours_held >= 3, "a finished city spans several colours, so this means something")

	# Stacks follow the enum -- brown and grey first, as the physical game is
	# laid out -- and each holds its colour's cards in build order.
	var expected_order := PackedStringArray()
	var contents_right := true
	var entries := 0
	for color: int in Enums.CardColor.values():
		var cards := snapshot.structures_of(color)
		if cards.is_empty():
			continue
		expected_order.append(DisplayNames.color_name(color))
		var column := city.get_node_or_null(NodePath(DisplayNames.color_name(color)))
		if column == null:
			contents_right = false
			continue
		var title := column.get_child(0) as Label
		var shown := _stack_cards(column)
		contents_right = contents_right and title != null \
			and title.text == CityView.stack_title(cards.size()) \
			and shown.size() == cards.size()
		for index in mini(cards.size(), shown.size()):
			contents_right = contents_right and shown[index].card() == cards[index]
		entries += shown.size()

	var actual_order := PackedStringArray()
	for column: Node in columns:
		actual_order.append(column.name)
	t.check(actual_order == expected_order, "stacks run in colour order")
	t.check(contents_right, "each stack is headed by its count and holds its cards in build order")
	t.check(entries == snapshot.card_count(), "every card in the city appears exactly once")
	var captioned := not columns.is_empty()
	for column: Node in columns:
		captioned = captioned and (column.get_child(0) as Control).theme_type_variation == &"Caption"
	t.check(captioned, "each count is drawn as a caption (W)")
	t.check(CityView.stack_title(3) == "3 cards" and CityView.stack_title(1) == "1 card",
		"a stack is headed with its count")

	var stack := columns[0].get_node("Stack") as CardStack
	t.check(stack != null and stack.vertical, "each colour is a stack running down")
	t.check(stack.visible_fraction == CityView.CITY_BAND and is_zero_approx(stack.gap),
		"its cards overlapping so each shows its top band")
	t.check(is_equal_approx(CityView.CITY_BAND, 0.25), "the quarter where the effect is printed")
	t.check(stack.find_children("*", "Label", true, false).is_empty(),
		"and no card in it carries a word")
	t.check(not stack.grow_to_width, "by default a stack fits the height it is given")

	# On a scrolling page every stack grows to its width (V4).
	var page := CityView.new()
	page.grow_to_width = true
	page.show_city(snapshot)
	var all_grow := page.get_child_count() > 0
	for column: Node in page.get_children():
		all_grow = all_grow and (column.get_node("Stack") as CardStack).grow_to_width
	t.check(all_grow, "a city told to grow passes it to every one of its stacks")
	page.free()
	city.free()


func _test_a_tapped_card_asks_to_open(t) -> void:
	t.section("city: every card opens large on a tap")

	var snapshot := _finished_seat()
	var city := CityView.new()
	city.show_city(snapshot)
	var opened: Array[CardData] = []
	city.card_opened.connect(func(card: CardData) -> void: opened.append(card))
	var views: Array[CardView] = []
	for column: Node in city.get_children():
		views.append_array(_stack_cards(column))
	var live := true
	for view: CardView in views:
		# Drawn outside a tree; the tree would ready them.
		view.notification(Node.NOTIFICATION_READY)
		live = live and not view.disabled and view.is_playable()
	t.check(live, "none is disabled or dimmed -- a built card is not a refusal")
	for view: CardView in views:
		view.pressed.emit()
	var all_asked := opened.size() == views.size()
	for index in mini(opened.size(), views.size()):
		all_asked = all_asked and opened[index] == views[index].card()
	t.check(all_asked and views.size() == snapshot.card_count(),
		"a tap on any of the %d cards asks for that card" % views.size())
	city.free()


func _test_redrawing_replaces_the_city(t) -> void:
	t.section("city: redrawing replaces rather than adds")

	var snapshot := _finished_seat()
	var city := CityView.new()
	city.show_city(snapshot)
	var once := city.get_child_count()
	city.show_city(snapshot)
	city.show_city(snapshot)
	t.check(city.get_child_count() == once, "three draws of the same seat, one set of stacks")
	t.check(city.snapshot() == snapshot, "and it remembers the seat")
	city.show_city(SeatSnapshot.of(UiFixtures.fresh_state(3), 0))
	t.check(city.get_child_count() == 0, "an empty city clears them")
	city.show_city(null)
	t.check(city.get_child_count() == 0 and city.snapshot() == null, "and so does no seat at all")
	city.free()


# --- helpers ------------------------------------------------------------------

## The seat from a finished four-player game with the most colours in its
## city, so the checks above have something to bite on.
func _finished_seat() -> SeatSnapshot:
	if _finished == null:
		for snapshot: SeatSnapshot in SeatSnapshot.of_all(UiFixtures.finished_state(4, 11)):
			if _finished == null or _colours(snapshot) > _colours(_finished):
				_finished = snapshot
	return _finished


func _colours(snapshot: SeatSnapshot) -> int:
	var held := 0
	for count in snapshot.color_counts:
		if count > 0:
			held += 1
	return held


func _stack_cards(column: Node) -> Array[CardView]:
	var found: Array[CardView] = []
	for child: Node in column.get_node("Stack").get_children():
		found.append(child as CardView)
	return found
