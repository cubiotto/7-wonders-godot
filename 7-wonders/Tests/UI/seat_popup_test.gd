class_name SeatPopupTest
extends RefCounted

## `SeatPopup` -- a seat's full board over the table.
##
## The rule under test is docs/14's: a popup opened by tap closes by tapping
## outside it or its close button -- never by the pointer moving away -- and
## `ui_cancel` closes it too.
##
## What headless tests can and cannot show about "outside". Real routing --
## which Control a tap lands on -- needs a live viewport. What they *can*
## show is the two halves that together make it work: the mouse filters are
## set so a tap inside the panel stops there and a tap anywhere else falls
## through to the root, and the root closes on any press that reaches it.

const POPUP_SCENE := preload("res://Scenes/UI/seat_popup.tscn")

var _finished: Array[SeatSnapshot] = []


func run(t) -> void:
	_test_it_starts_closed(t)
	_test_opening_shows_the_seat(t)
	_test_it_covers_most_of_the_screen(t)
	_test_it_is_a_page_that_scrolls(t)
	_test_a_city_card_asks_to_open(t)
	_test_the_close_button(t)
	_test_a_tap_outside(t)
	_test_taps_inside_never_reach_the_root(t)
	_test_cancel(t)
	_test_closing_is_idempotent(t)
	_test_opening_again_replaces(t)


func _test_it_starts_closed(t) -> void:
	t.section("seat popup: it starts closed")

	var popup := _popup()
	t.check(not popup.is_open(), "closed until something opens it")
	t.check(popup.seat() == -1, "with no seat")
	popup.free()


func _test_opening_shows_the_seat(t) -> void:
	t.section("seat popup: opening shows the seat, large, with everything the table leaves out")

	var popup := _popup()
	var snapshot := _seat(2)
	popup.open(snapshot, "Right neighbour")
	t.check(popup.is_open(), "it is open")
	t.check(popup.seat() == snapshot.seat and popup.snapshot() == snapshot, "on the seat asked for")
	t.check((popup.get_node("%Title") as Label).text == "Right neighbour: " + snapshot.city_name(),
		"captioned with whose seat it is")
	t.check(SeatPopup.title_text(snapshot, "") == snapshot.city_name(), "or the city alone")
	t.check((popup.get_node("%Coins") as IconCount).words() == DisplayNames.count_text(snapshot.coins, "coin", "coins")
			and (popup.get_node("%Shields") as IconCount).words()
				== DisplayNames.count_text(snapshot.shields, "shield", "shields"),
		"its coins and shields")
	t.check((popup.get_node("%Points") as IconCount).value() == str(snapshot.points())
			and (popup.get_node("%Points") as IconCount).icon().icon_name == &"points",
		"its points so far, beside a crown")
	t.check((popup.get_node("%Score") as Label).text == SeatPopup.score_text(snapshot.score)
			and (popup.get_node("%Score") as Label).visible,
		"and what they are made of")
	var tokens: TokenRowView = popup.get_node("%Tokens")
	t.check(tokens.tokens() == snapshot.conflict_tokens and not snapshot.conflict_tokens.is_empty(),
		"its conflict tokens, which the table no longer shows")
	var wonder: WonderDetailView = popup.get_node("%Wonder")
	t.check(wonder.wonder() == snapshot.wonder and wonder.built_count() == snapshot.stages_built,
		"the board at size, with its stages")
	var city: CityView = popup.get_node("%City")
	t.check(city.snapshot() == snapshot and city.get_child_count() > 0, "and the city as card stacks")
	popup.free()


func _test_it_covers_most_of_the_screen(t) -> void:
	t.section("seat popup: about 80% of the screen, from anchors")

	var popup := _popup()
	var panel: Control = popup.get_node("%Panel")
	var margin := (1.0 - SeatPopup.SCREEN_SHARE) / 2.0
	t.check(is_equal_approx(panel.anchor_left, margin) and is_equal_approx(panel.anchor_top, margin)
			and is_equal_approx(panel.anchor_right, 1.0 - margin)
			and is_equal_approx(panel.anchor_bottom, 1.0 - margin),
		"the panel runs from 10% to 90% each way, whatever the screen")
	t.check(is_equal_approx(SeatPopup.SCREEN_SHARE, 0.8), "the share the owner asked for")
	t.check(is_zero_approx(panel.offset_left) and is_zero_approx(panel.offset_right)
			and is_zero_approx(panel.offset_top) and is_zero_approx(panel.offset_bottom),
		"with no fixed pixels added on")
	popup.free()


func _test_a_city_card_asks_to_open(t) -> void:
	t.section("seat popup: a card in the city asks to be opened, passed up")

	var popup := _popup()
	popup.open(_seat(2))
	var opened: Array[CardData] = []
	popup.card_opened.connect(func(card: CardData) -> void: opened.append(card))
	var card := popup.find_children("*", "CardView", true, false)[0] as CardView
	card.notification(Node.NOTIFICATION_READY)
	card.pressed.emit()
	t.check(opened.size() == 1 and opened[0] == card.card(), "the card tapped, up to the table")
	t.check(popup.is_open(), "and the seat stays open beneath it")
	popup.free()


func _test_the_close_button(t) -> void:
	t.section("seat popup: the close button closes it")

	var popup := _popup()
	var closes := _count_closes(popup)
	popup.open(_seat(1))

	var close: Button = popup.get_node("%Close")
	close.pressed.emit()
	t.check(not popup.is_open(), "Close closes")
	t.check(closes[0] == 1, "and says so once")

	# The one control on a popup that gets forgotten at phone size.
	t.check(close.custom_minimum_size.x >= 48.0 and close.custom_minimum_size.y >= 48.0,
		"the close button is at least 48x48")
	t.check(not close.disabled, "and live")
	popup.free()


func _test_a_tap_outside(t) -> void:
	t.section("seat popup: a tap that reaches the root closes it")

	var popup := _popup()
	var closes := _count_closes(popup)
	popup.open(_seat(1))

	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	popup._gui_input(release)
	t.check(popup.is_open(), "a release alone does not close it")

	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	popup._gui_input(press)
	t.check(not popup.is_open(), "a press closes it")
	t.check(closes[0] == 1, "once")

	# Moving the pointer is not a way to close -- there is no pointer on a
	# touchscreen to move away.
	popup.open(_seat(1))
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(400, 0)
	popup._gui_input(motion)
	t.check(popup.is_open(), "moving the pointer does not close it")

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
	popup.free()


func _test_taps_inside_never_reach_the_root(t) -> void:
	t.section("seat popup: taps on the panel stop at the panel")

	var popup := _popup()
	t.check(popup.mouse_filter == Control.MOUSE_FILTER_STOP,
		"the root catches whatever falls through to it")
	t.check((popup.get_node("%Panel") as Control).mouse_filter == Control.MOUSE_FILTER_STOP,
		"the panel stops taps, so one on the board never closes it")
	t.check(popup.anchor_right == 1.0 and popup.anchor_bottom == 1.0,
		"and the root covers the whole table, so every tap off the panel reaches it")
	popup.free()


func _test_cancel(t) -> void:
	t.section("seat popup: ui_cancel closes it")

	var popup := _popup()
	var closes := _count_closes(popup)
	popup.open(_seat(1))

	var cancel := InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	t.check(cancel.is_action_pressed("ui_cancel"), "the built-in ui_cancel action exists here")
	popup._input(cancel)
	t.check(not popup.is_open(), "Escape, or the back button, closes it")

	popup._input(cancel)
	t.check(closes[0] == 1, "and cancelling a closed popup does nothing")
	popup.free()


func _test_closing_is_idempotent(t) -> void:
	t.section("seat popup: closing twice is closing once")

	var popup := _popup()
	var closes := _count_closes(popup)
	popup.open(_seat(1))
	popup.close()
	popup.close()
	t.check(closes[0] == 1, "two closes, one closed signal")

	popup.close()
	t.check(closes[0] == 1, "and closing a popup that was never reopened does nothing")
	popup.free()


func _test_opening_again_replaces(t) -> void:
	t.section("seat popup: opening again replaces what is shown")

	var popup := _popup()
	popup.open(_seat(1), "Left neighbour")
	popup.open(_seat(3), "")
	t.check(popup.seat() == 3, "the second seat is on show")
	t.check(popup.snapshot().seat == 3 and (popup.get_node("%City") as CityView).snapshot().seat == 3,
		"in the city too")
	t.check((popup.get_node("%Title") as Label).text == _seat(3).city_name(),
		"with the second caption, not the first")
	t.check(popup.is_open(), "still open")
	popup.free()


func _test_it_is_a_page_that_scrolls(t) -> void:
	t.section("seat popup: a page that scrolls -- board, then effects, then the city")

	var popup := _popup()
	var scroll: ScrollContainer = popup.get_node("%Scroll")
	var page: Control = popup.get_node("%Page")
	var wonder: Control = popup.get_node("%Wonder")
	var city: CityView = popup.get_node("%City")
	t.check(scroll.vertical_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED
			and scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED,
		"it scrolls up and down, never sideways")
	t.check(page.get_parent() == scroll and page.is_ancestor_of(wonder) and page.is_ancestor_of(city),
		"the board and the city are on the page")
	t.check(wonder.get_index() < city.get_index(), "board and its effects first, the city under them")
	t.check(not scroll.is_ancestor_of(popup.get_node("%Close")),
		"the header, Close included, stays put while the page scrolls")
	t.check(city.grow_to_width, "the city's stacks take the height their width needs")

	# A different seat opens at the top; a refresh of the one open keeps its place.
	popup.open(_seat(1))
	scroll.scroll_vertical = 300
	var marked := scroll.scroll_vertical
	t.check(marked > 0, "the page really scrolled, so the checks below can fail (%d)" % marked)
	popup.open(_seat(1))
	t.check(scroll.scroll_vertical == marked, "a refresh while open keeps the place (%d)" % marked)
	popup.open(_seat(2))
	t.check(scroll.scroll_vertical == 0, "another seat starts at the top")
	scroll.scroll_vertical = 300
	popup.close()
	popup.open(_seat(2))
	t.check(scroll.scroll_vertical == 0, "and so does one reopened after closing")
	popup.free()


# --- helpers ------------------------------------------------------------------

func _popup() -> SeatPopup:
	var popup: SeatPopup = POPUP_SCENE.instantiate()
	UiReady.new().make_ready(popup)
	return popup


## A one-element array, so the lambda can count into it.
func _count_closes(popup: SeatPopup) -> Array[int]:
	var closes: Array[int] = [0]
	popup.closed.connect(func() -> void: closes[0] += 1)
	return closes


func _seat(index: int) -> SeatSnapshot:
	if _finished.is_empty():
		_finished = SeatSnapshot.of_all(UiFixtures.finished_state(5, 11))
	return _finished[index]
