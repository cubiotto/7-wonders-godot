class_name DetailPopupTest
extends RefCounted

## `DetailPopup` -- the large view of a card, over the table.
##
## It closes the way the seat popup does -- a tap outside, Close, or
## `ui_cancel`, never the pointer moving away -- and is tested the same way:
## headless cannot route a real tap, so what is shown is the two halves that
## make "outside" work, the mouse filters and the root closing on a press.
## What it adds is backing out: closing without an action must play nothing,
## and an action must close it before the move goes on.

const POPUP_SCENE := preload("res://Scenes/UI/detail_popup.tscn")


func run(t) -> void:
	_test_it_starts_closed(t)
	_test_opening_shows_the_card(t)
	_test_closing_three_ways(t)
	_test_taps_inside_never_reach_the_root(t)
	_test_backing_out_plays_nothing(t)
	_test_an_action_closes_then_chooses(t)


func _test_it_starts_closed(t) -> void:
	t.section("detail popup: it starts closed")

	var popup := _popup()
	t.check(not popup.is_open(), "closed until something opens it")
	t.check(popup.card() == null, "showing no card")
	popup.free()


func _test_opening_shows_the_card(t) -> void:
	t.section("detail popup: opening shows the card, with or without its moves")

	var popup := _popup()
	var card := _card()
	popup.open_card(card)
	var detail: CardDetailView = popup.get_node("%Card")
	t.check(popup.is_open(), "it opens")
	t.check(popup.card() == card and detail.card() == card, "on the card asked for")
	t.check(detail.moves().is_empty(), "with no moves when only looking")

	var other: CardData = load("res://Data/Cards/age3/pantheon.tres")
	popup.open_card(other, _moves(other))
	t.check(popup.card() == other, "opening again replaces the card")
	t.check(detail.moves().size() == 2, "and brings its moves")
	popup.free()


func _test_closing_three_ways(t) -> void:
	t.section("detail popup: a tap outside, Close, or ui_cancel closes it")

	var popup := _popup()
	var closes := _count_closes(popup)

	popup.open_card(_card())
	var close: Button = popup.get_node("%Close")
	t.check(close.custom_minimum_size.x >= 48.0 and close.custom_minimum_size.y >= 48.0,
		"the close button is at least 48x48")
	close.pressed.emit()
	t.check(not popup.is_open() and closes[0] == 1, "Close closes it, once")

	popup.open_card(_card())
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	popup._gui_input(release)
	t.check(popup.is_open(), "a release alone does not close it")
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(400, 0)
	popup._gui_input(motion)
	t.check(popup.is_open(), "nor does the pointer moving away")

	# The wheel: to Godot a button press, and a page scrolled to its end passes
	# it on up. It must never close the popup -- found by the owner, V4.
	for index: int in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN,
			MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		var wheel := InputEventMouseButton.new()
		wheel.button_index = index
		wheel.pressed = true
		popup._gui_input(wheel)
	t.check(popup.is_open(), "nor does turning the mouse wheel, any way")
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	t.check(SeatPopup.is_tap(tap), "while a left press -- and so a finger -- is a tap")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	popup._gui_input(press)
	t.check(not popup.is_open() and closes[0] == 2, "a press on the root closes it")
	t.check(popup.card() == null, "and a closed popup shows no card")

	popup.open_card(_card())
	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	popup._input(cancel)
	t.check(not popup.is_open() and closes[0] == 3, "ui_cancel closes it")
	popup._input(cancel)
	popup.close()
	t.check(closes[0] == 3, "and closing a closed popup does nothing")
	popup.free()


func _test_taps_inside_never_reach_the_root(t) -> void:
	t.section("detail popup: taps on the panel stop at the panel")

	var popup := _popup()
	t.check(popup.mouse_filter == Control.MOUSE_FILTER_STOP, "the root catches what falls through")
	t.check((popup.get_node("Center") as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"the centring container lets taps fall through")
	t.check((popup.get_node("%Panel") as Control).mouse_filter == Control.MOUSE_FILTER_STOP,
		"the panel stops them, so a tap on the card never closes it")
	t.check(popup.anchor_right == 1.0 and popup.anchor_bottom == 1.0, "and the root covers the screen")
	popup.free()


func _test_backing_out_plays_nothing(t) -> void:
	t.section("detail popup: closing without an action plays nothing")

	var popup := _popup()
	var card := _card()
	var chosen := _listen(popup)
	popup.open_card(card, _moves(card))
	(popup.get_node("%Close") as Button).pressed.emit()
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	popup.open_card(card, _moves(card))
	popup._gui_input(press)
	t.check(chosen.is_empty(), "backing out, either way, chooses no move")
	popup.free()


func _test_an_action_closes_then_chooses(t) -> void:
	t.section("detail popup: an action closes the popup, then passes the move on")

	var popup := _popup()
	var card := _card()
	var moves := _moves(card)
	var order := PackedStringArray()
	var chosen: Array[Move] = []
	popup.closed.connect(func() -> void: order.append("closed"))
	popup.move_chosen.connect(func(move: Move) -> void:
		order.append("open" if popup.is_open() else "chosen")
		chosen.append(move))
	popup.open_card(card, moves)
	var buttons := popup.get_node("%Card").get_node("%Actions").get_children()
	(buttons[1] as Button).pressed.emit()
	t.check(chosen.size() == 1 and chosen[0] == moves[1], "the move behind the button")
	t.check(order == PackedStringArray(["closed", "chosen"]),
		"closed first, so no popup is left over the redrawn table")
	popup.free()


# --- helpers ------------------------------------------------------------------

func _popup() -> DetailPopup:
	var popup: DetailPopup = POPUP_SCENE.instantiate()
	UiReady.new().make_ready(popup)
	return popup


func _card() -> CardData:
	return load("res://Data/Cards/age1/lumber_yard.tres")


func _moves(card: CardData) -> Array[Move]:
	var moves: Array[Move] = [
		Move.legal(card, Enums.ActionType.BUILD_STRUCTURE, CostPlan.no_cost()),
		Move.legal(card, Enums.ActionType.DISCARD_FOR_COINS, CostPlan.no_cost()),
	]
	return moves


func _count_closes(popup: DetailPopup) -> Array[int]:
	var closes: Array[int] = [0]
	popup.closed.connect(func() -> void: closes[0] += 1)
	return closes


func _listen(popup: DetailPopup) -> Array[Move]:
	var chosen: Array[Move] = []
	popup.move_chosen.connect(func(move: Move) -> void: chosen.append(move))
	return chosen
