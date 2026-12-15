class_name TableViewTest
extends RefCounted

## `TableView` -- where every seat goes, and whether it is shown full or as a
## strip.
##
## The policy is tested as a truth table over every relation, every table size
## and every density, because it is the whole of the layout decision in one
## function and a single wrong cell is a seat drawn wrong at one table size
## only. The seating order is tested against Core's own neighbour calls at
## every size and from every seat, because a table that got left and right
## backwards would still look perfectly plausible.

const TABLE_SCENE := preload("res://Scenes/Game/table.tscn")

const FULL := TableView.Mode.FULL
const COMPACT := TableView.Mode.COMPACT
const DESKTOP := TableView.Density.DESKTOP
const TABLET := TableView.Density.TABLET
const PHONE := TableView.Density.PHONE


func run(t) -> void:
	_test_the_policy(t)
	_test_seating_order_is_core_s(t)
	_test_relations_and_captions(t)
	_test_three_and_four_players_show_everyone(t)
	_test_five_to_seven_keep_neighbours_full(t)
	_test_phone_turns_every_opponent_into_a_strip(t)
	_test_own_seat_need_not_be_seat_zero(t)
	_test_a_strip_opens_the_popup(t)
	_test_redrawing_replaces_the_table(t)
	_test_an_open_popup_survives_a_redraw(t)
	_test_density_changes_the_layout(t)
	_test_a_card_in_hand_opens_large(t)
	_test_a_board_opens_the_seat_view(t)


func _test_the_policy(t) -> void:
	t.section("table: the full-or-compact policy, cell by cell")

	var own := TableView.Relation.OWN
	var left := TableView.Relation.LEFT
	var right := TableView.Relation.RIGHT
	var distant := TableView.Relation.DISTANT

	var wrong := PackedStringArray()
	for count in range(3, 8):
		for density: int in [DESKTOP, TABLET, PHONE]:
			_expect(wrong, own, count, density, FULL)
			var neighbour_mode := COMPACT if density == PHONE else FULL
			_expect(wrong, left, count, density, neighbour_mode)
			_expect(wrong, right, count, density, neighbour_mode)
			var distant_mode := FULL if density != PHONE and count <= 4 else COMPACT
			_expect(wrong, distant, count, density, distant_mode)
	t.check(wrong.is_empty(), "every cell of the table: " + ", ".join(wrong))

	# The cells that carry the decisions, stated outright.
	t.check(TableView.mode_for(own, 7, PHONE) == FULL, "your own seat is full even on a phone")
	t.check(TableView.mode_for(left, 7, DESKTOP) == FULL,
		"at seven players your left neighbour is still full")
	t.check(TableView.mode_for(distant, 5, DESKTOP) == COMPACT,
		"at five players a distant seat is a strip")
	t.check(TableView.mode_for(distant, 4, DESKTOP) == FULL,
		"at four players the seat opposite is full")
	t.check(TableView.mode_for(right, 3, PHONE) == COMPACT,
		"on a phone even a three-player neighbour is a strip")


func _test_seating_order_is_core_s(t) -> void:
	t.section("table: opponents run left to right as they sit, from every seat")

	var wrong := PackedStringArray()
	for count in range(3, 8):
		var state := UiFixtures.fresh_state(count)
		var seats := SeatSnapshot.of_all(state)
		for own in count:
			var order := TableView.opponents_in_order(seats, own)
			var where := "%dp from %d" % [count, own]
			if order.size() != count - 1:
				wrong.append(where + " size")
				continue
			if order[0] != state.left_of(own):
				wrong.append(where + " first is not the left neighbour")
			if order[order.size() - 1] != state.right_of(own):
				wrong.append(where + " last is not the right neighbour")
			if order.has(own):
				wrong.append(where + " includes own seat")
			# Each step is one more seat round the table the same way.
			for index in range(1, order.size()):
				if order[index] != state.left_of(order[index - 1]):
					wrong.append(where + " breaks the ring at %d" % index)
	t.check(wrong.is_empty(), "every size, every seat: " + ", ".join(wrong))

	# Pinned outright: seating is clockwise and a left neighbour is the next
	# seat up, so from seat 0 of five the table reads 1, 2, 3, 4.
	var five := SeatSnapshot.of_all(UiFixtures.fresh_state(5))
	var expected: Array[int] = [1, 2, 3, 4]
	t.check(TableView.opponents_in_order(five, 0) == expected,
		"from seat 0 of five, left to right is 1, 2, 3, 4")
	var from_three: Array[int] = [4, 0, 1, 2]
	t.check(TableView.opponents_in_order(five, 3) == from_three,
		"and from seat 3 it is 4, 0, 1, 2")


func _test_relations_and_captions(t) -> void:
	t.section("table: relations and captions")

	var seats := SeatSnapshot.of_all(UiFixtures.fresh_state(5))
	var own := seats[2]
	t.check(TableView.relation_of(2, own) == TableView.Relation.OWN, "your own seat")
	t.check(TableView.relation_of(3, own) == TableView.Relation.LEFT, "the next seat up is left")
	t.check(TableView.relation_of(1, own) == TableView.Relation.RIGHT, "the one below is right")
	t.check(TableView.relation_of(0, own) == TableView.Relation.DISTANT, "the rest are distant")

	t.check(TableView.caption_for(TableView.Relation.OWN) == "You", "yours says You")
	t.check(TableView.caption_for(TableView.Relation.LEFT) == "Left neighbour", "left says so")
	t.check(TableView.caption_for(TableView.Relation.RIGHT) == "Right neighbour", "right says so")
	t.check(TableView.caption_for(TableView.Relation.DISTANT) == "", "a distant seat has none")


func _test_three_and_four_players_show_everyone(t) -> void:
	t.section("table: three or four players show every seat in full")

	for count: int in [3, 4]:
		var kit := _table(count, 0, DESKTOP)
		var table: TableView = kit[0]
		var shape := _shape(table)
		t.check(shape == _full_run(count - 1),
			"%d players: %d full areas across the top" % [count, count - 1])
		t.check(_opponent_seats(table) == TableView.opponents_in_order(kit[1], 0),
			"%d players: in seating order" % count)
		table.free()


func _test_five_to_seven_keep_neighbours_full(t) -> void:
	t.section("table: five to seven players -- neighbours full, the rest strips between")

	for count: int in [5, 6, 7]:
		var kit := _table(count, 0, DESKTOP)
		var table: TableView = kit[0]
		var expected := ["full", "strips:%d" % (count - 3), "full"]
		t.check(_shape(table) == expected,
			"%d players: left full, %d strips, right full" % [count, count - 3])
		t.check(_opponent_seats(table) == TableView.opponents_in_order(kit[1], 0),
			"%d players: in seating order, strips included" % count)
		t.check(_captions(table)[0] == "Left neighbour"
				and _captions(table)[count - 2] == "Right neighbour",
			"%d players: the ends are captioned as the neighbours" % count)
		table.free()


func _test_phone_turns_every_opponent_into_a_strip(t) -> void:
	t.section("table: at phone density every opponent is a strip")

	for count: int in [3, 7]:
		var kit := _table(count, 0, PHONE)
		var table: TableView = kit[0]
		t.check(_shape(table) == ["strips:%d" % (count - 1)],
			"%d players: one column of %d strips" % [count, count - 1])
		t.check(_opponent_seats(table) == TableView.opponents_in_order(kit[1], 0),
			"%d players: still in seating order, left neighbour first" % count)
		var own: PlayerAreaView = table.get_node("%Own")
		t.check(own.snapshot() != null and own.snapshot().seat == 0,
			"%d players: your own seat is still full" % count)
		table.free()


func _test_own_seat_need_not_be_seat_zero(t) -> void:
	t.section("table: the human can sit anywhere")

	# Everything above sits at seat 0. A layout that quietly assumed it would
	# pass all of that, so here the human is at seat 4 of 7.
	var kit := _table(7, 4, DESKTOP)
	var table: TableView = kit[0]
	var own: PlayerAreaView = table.get_node("%Own")
	t.check(own.snapshot().seat == 4, "seat 4 is shown as your own")
	t.check(own.caption() == "You", "captioned as yours")
	var expected: Array[int] = [5, 6, 0, 1, 2, 3]
	t.check(_opponent_seats(table) == expected, "and the table runs 5, 6, 0, 1, 2, 3")
	t.check(table.mode_of(5) == FULL and table.mode_of(3) == FULL,
		"its neighbours, 5 and 3, are full")
	t.check(table.mode_of(0) == COMPACT, "and seat 0, across the table, is a strip")
	t.check(table.mode_of(4) == FULL, "and its own seat is full")
	table.free()


func _test_a_strip_opens_the_popup(t) -> void:
	t.section("table: tapping a strip opens that seat's full board")

	var kit := _table(7, 0, DESKTOP)
	var table: TableView = kit[0]
	var popup: SeatPopup = table.get_node("%Popup")
	t.check(not popup.is_open(), "closed to begin with")

	var strip := _strips(table)[1]
	strip.pressed.emit()
	t.check(popup.is_open(), "a tap opens it")
	t.check(popup.seat() == strip.seat(), "on the tapped seat")
	t.check(popup.snapshot().seat == strip.seat(),
		"showing that seat in full")

	# On a phone the strip may be a neighbour, and the popup should say so.
	var phone_kit := _table(5, 0, PHONE)
	var phone_table: TableView = phone_kit[0]
	var first := _strips(phone_table)[0]
	first.pressed.emit()
	var phone_popup: SeatPopup = phone_table.get_node("%Popup")
	t.check((phone_popup.get_node("%Title") as Label).text.begins_with("Left neighbour: "),
		"a neighbour's popup is captioned as the neighbour")

	table.free()
	phone_table.free()


func _test_redrawing_replaces_the_table(t) -> void:
	t.section("table: redrawing replaces the seats rather than adding to them")

	var kit := _table(6, 0, DESKTOP)
	var table: TableView = kit[0]
	var shape := _shape(table)
	table.show_table(kit[1], 0)
	table.show_table(kit[1], 0)
	kit[2].make_ready(table)
	t.check(_shape(table) == shape, "three draws, one table")
	table.free()


func _test_an_open_popup_survives_a_redraw(t) -> void:
	t.section("table: a turn resolving does not close an open popup")

	var kit := _table(7, 0, DESKTOP)
	var table: TableView = kit[0]
	var strip := _strips(table)[0]
	var seat := strip.seat()
	strip.pressed.emit()

	# A new snapshot of the same table, as after a turn.
	var later := SeatSnapshot.of_all(UiFixtures.finished_state(7, 11))
	table.show_table(later, 0)
	kit[2].make_ready(table)
	var popup: SeatPopup = table.get_node("%Popup")
	t.check(popup.is_open(), "still open")
	t.check(popup.seat() == seat, "on the same seat")
	t.check(popup.snapshot() == later[seat],
		"now showing that seat's new snapshot")
	table.free()


func _test_density_changes_the_layout(t) -> void:
	t.section("table: changing density re-lays the table")

	var kit := _table(4, 0, DESKTOP)
	var table: TableView = kit[0]
	t.check(_shape(table) == _full_run(3), "four players on a desktop: three full areas")
	table.set_density(PHONE)
	kit[2].make_ready(table)
	t.check(table.density() == PHONE, "the density reads back")
	t.check(_shape(table) == ["strips:3"], "on a phone: one column of three strips")
	table.set_density(DESKTOP)
	kit[2].make_ready(table)
	t.check(_shape(table) == _full_run(3), "and back again")
	table.free()


func _test_a_card_in_hand_opens_large(t) -> void:
	t.section("table: a card tapped in the hand opens large, and is played from there")

	var kit := _table(4, 0, DESKTOP)
	var table: TableView = kit[0]
	var game := Match.create(4, 0, [AiPlayer.Difficulty.MEDIUM, AiPlayer.Difficulty.MEDIUM,
		AiPlayer.Difficulty.MEDIUM, AiPlayer.Difficulty.MEDIUM], 7)
	var hand := table.hand()
	hand.show_options(game.human_options())
	(kit[2] as UiReady).make_ready(table)
	var detail := table.detail()
	var chosen: Array[Move] = []
	hand.move_chosen.connect(func(move: Move) -> void: chosen.append(move))
	t.check(not detail.is_open(), "closed to begin with")
	t.check(table.get_child(table.get_child_count() - 1) == detail,
		"last in the table, so it draws over the seat popup too")

	var cards := hand.get_node("%Cards")
	(cards.get_child(1) as CardView).pressed.emit()
	var group: Array = HandView.group_by_card(hand.options())[1]
	var view: CardDetailView = detail.get_node("%Card")
	t.check(detail.is_open(), "a tap on a card opens it")
	t.check(detail.card() == (group[0] as Move).card, "on the card tapped")
	t.check(view.moves() == group, "with that card's moves")

	(detail.get_node("%Close") as Button).pressed.emit()
	t.check(chosen.is_empty(), "backing out plays nothing")

	(cards.get_child(1) as CardView).pressed.emit()
	var buttons := view.get_node("%Actions").get_children()
	var last := buttons.size() - 1
	(buttons[last] as Button).pressed.emit()
	t.check(chosen.size() == 1 and chosen[0] == group[last],
		"an action in the large view comes out of the hand as that move")
	t.check(not detail.is_open(), "and the large view is closed")
	table.free()


func _test_a_board_opens_the_seat_view(t) -> void:
	t.section("table: any board opens its seat's view, and a card in it opens over it")

	var seats := SeatSnapshot.of_all(UiFixtures.finished_state(7, 3))
	var table: TableView = TABLE_SCENE.instantiate()
	var readier := UiReady.new()
	readier.make_ready(table)
	table.show_table(seats, 0)
	readier.make_ready(table)
	var popup := table.seat_view()
	var detail := table.detail()
	t.check(popup == table.get_node("%Popup"), "the seat view is the table's seat popup")
	t.check(table.get_child(table.get_child_count() - 1) == detail,
		"and the card view comes after it, so it draws on top")

	var own: PlayerAreaView = table.get_node("%Own")
	(own.get_node("%Board").get_node("%Tap") as Button).pressed.emit()
	t.check(popup.is_open() and popup.seat() == 0, "your own board opens your seat")
	t.check((popup.get_node("%Title") as Label).text.begins_with("You: "), "captioned as yours")
	popup.close()

	var neighbour := table.get_node("%Opponents").get_child(0) as PlayerAreaView
	(neighbour.get_node("%Board").get_node("%Tap") as Button).pressed.emit()
	t.check(popup.is_open() and popup.seat() == seats[0].left_seat,
		"a neighbour's board opens the neighbour's seat")

	# The city's cards are drawn as the popup opens; the tree would ready them.
	readier.make_ready(table)
	var inside := popup.find_children("*", "CardView", true, false)[0] as CardView
	inside.pressed.emit()
	var view: CardDetailView = detail.get_node("%Card")
	t.check(detail.is_open() and detail.card() == inside.card(), "a card in the seat view opens large")
	t.check(view.moves().is_empty(), "with nothing to do but read it")
	detail.close()
	t.check(popup.is_open(), "closing the card leaves the seat open beneath it")
	table.free()


# --- helpers ------------------------------------------------------------------

## [table, snapshots, readier]. The readier is returned because a table adds
## seats at runtime, and each redraw's new seats must be readied by the same
## one, so nothing is readied twice.
func _table(count: int, own: int, density: TableView.Density) -> Array:
	var seats := SeatSnapshot.of_all(UiFixtures.fresh_state(count))
	var table: TableView = TABLE_SCENE.instantiate()
	var readier := UiReady.new()
	readier.make_ready(table)
	table.set_density(density)
	table.show_table(seats, own)
	readier.make_ready(table)
	return [table, seats, readier]


func _expect(wrong: PackedStringArray, relation: TableView.Relation, count: int,
		density: TableView.Density, expected: TableView.Mode) -> void:
	if TableView.mode_for(relation, count, density) != expected:
		wrong.append("%s/%dp/%s" % [TableView.Relation.find_key(relation), count,
			TableView.Density.find_key(density)])


## What sits across the top, left to right: "full" for a full area,
## "strips:N" for a column of N strips.
func _shape(table: TableView) -> Array:
	var shape := []
	for child: Node in table.get_node("%Opponents").get_children():
		if child is PlayerAreaView:
			shape.append("full")
		else:
			shape.append("strips:%d" % child.get_child_count())
	return shape


func _full_run(count: int) -> Array:
	var run := []
	for index in count:
		run.append("full")
	return run


## The seats across the top, left to right, whatever form each takes.
func _opponent_seats(table: TableView) -> Array[int]:
	var seats: Array[int] = []
	for child: Node in table.get_node("%Opponents").get_children():
		if child is PlayerAreaView:
			seats.append((child as PlayerAreaView).snapshot().seat)
		else:
			for strip: Node in child.get_children():
				seats.append((strip as PlayerStripView).seat())
	return seats


func _captions(table: TableView) -> PackedStringArray:
	var captions := PackedStringArray()
	for child: Node in table.get_node("%Opponents").get_children():
		if child is PlayerAreaView:
			captions.append((child as PlayerAreaView).caption())
		else:
			for strip: Node in child.get_children():
				var text: String = (strip as PlayerStripView).get_node("%Name").text
				captions.append(text.get_slice(":", 0) if text.contains(":") else "")
	return captions


func _strips(table: TableView) -> Array[PlayerStripView]:
	var strips: Array[PlayerStripView] = []
	for child: Node in table.get_node("%Opponents").get_children():
		if not child is PlayerAreaView:
			for strip: Node in child.get_children():
				strips.append(strip as PlayerStripView)
	return strips
