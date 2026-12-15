class_name PlayerStripViewTest
extends RefCounted

## `PlayerStripView` -- one seat in a single tappable row.

const STRIP_SCENE := preload("res://Scenes/Game/player_strip.tscn")

var _finished: SeatSnapshot = null


func run(t) -> void:
	_test_it_shows_the_seat(t)
	_test_stages_use_the_board_s_own_count(t)
	_test_science_text(t)
	_test_colors_text(t)
	_test_tapping_opens_the_seat(t)
	_test_it_can_be_filled_before_it_is_ready(t)


func _test_it_shows_the_seat(t) -> void:
	t.section("player strip: one row says who and how they stand")

	var snapshot := _finished_seat()
	var strip := _strip()
	strip.show_seat(snapshot)

	t.check(strip.seat() == snapshot.seat, "it knows its seat")
	t.check(strip.get_node("%Name").text == snapshot.city_name(), "the city, uncaptioned")
	t.check((strip.get_node("%Coins") as IconCount).value() == str(snapshot.coins)
			and (strip.get_node("%Coins") as IconCount).words()
			== DisplayNames.count_text(snapshot.coins, "coin", "coins"), "the coins")
	t.check((strip.get_node("%Shields") as IconCount).value() == str(snapshot.shields)
			and (strip.get_node("%Shields") as IconCount).words()
			== DisplayNames.count_text(snapshot.shields, "shield", "shields"), "the shields")
	t.check((strip.get_node("%Coins") as IconCount).icon().icon_name == &"coin"
			and (strip.get_node("%Shields") as IconCount).icon().icon_name == &"shield",
		"each beside its own icon (W)")
	var points: IconCount = strip.get_node("%Points")
	t.check(points.value() == str(snapshot.points()) and points.icon().icon_name == &"points"
			and points.words() == DisplayNames.points_words(snapshot.points()),
		"the points so far, beside a crown")
	t.check(strip.get_node("%Science").text
			== PlayerStripView.science_text(snapshot.science, snapshot.science_wildcards),
		"the science")
	t.check(strip.get_node("%Colors").text == PlayerStripView.colors_text(snapshot.color_counts),
		"the cards by colour")

	strip.show_seat(snapshot, "Right neighbour")
	t.check(strip.get_node("%Name").text == "Right neighbour: " + snapshot.city_name(),
		"a caption goes in front of the city")

	strip.free()


func _test_stages_use_the_board_s_own_count(t) -> void:
	t.section("player strip: wonder progress is out of the board's own stages")

	t.check(PlayerStripView.stages_text(1, 2) == "Wonder 1/2", "a two-stage board")
	t.check(PlayerStripView.stages_text(0, 4) == "Wonder 0/4", "a four-stage board")

	# Against real boards, since "/3" is right eleven times in fourteen.
	var strip := _strip()
	for id: String in ["rhodos_b", "gizah_a", "gizah_b"]:
		var snapshot := SeatSnapshot.new()
		snapshot.seat = 0
		snapshot.wonder = load("res://Data/Wonders/%s.tres" % id)
		snapshot.stages_built = 1
		strip.show_seat(snapshot)
		t.check(strip.get_node("%Stages").text
				== "Wonder 1/%d" % snapshot.wonder.stage_count(),
			"%s shows out of %d" % [id, snapshot.wonder.stage_count()])
	strip.free()


func _test_science_text(t) -> void:
	t.section("player strip: science lists every symbol, even at zero")

	var counts := PackedInt32Array([2, 0, 1])
	t.check(PlayerStripView.science_text(counts, 0) == "Tablet 2, Compass 0, Gear 1",
		"all three symbols, the empty one included")
	t.check(PlayerStripView.science_text(counts, 1) == "Tablet 2, Compass 0, Gear 1, Any 1",
		"wildcards only when there are some")
	t.check(PlayerStripView.science_text(PackedInt32Array(), 0)
			== "Tablet 0, Compass 0, Gear 0",
		"a short array does not crash, it reads as nothing yet")


func _test_colors_text(t) -> void:
	t.section("player strip: cards by colour, only the colours held")

	var counts := PackedInt32Array([3, 1, 0, 0, 2, 0, 0])
	t.check(PlayerStripView.colors_text(counts) == "Brown 3, Grey 1, Red 2",
		"empty colours are left out, the rest in colour order")
	t.check(PlayerStripView.colors_text(PackedInt32Array([0, 0, 0, 0, 0, 0, 0])) == "No cards",
		"an empty city says so")


func _test_tapping_opens_the_seat(t) -> void:
	t.section("player strip: a tap asks for the full board")

	var snapshot := _finished_seat()
	var strip := _strip()
	strip.show_seat(snapshot)

	var opened: Array[int] = []
	strip.seat_opened.connect(func(seat: int) -> void: opened.append(seat))
	strip.pressed.emit()
	t.check(opened.size() == 1 and opened[0] == snapshot.seat,
		"one tap, one request, for this seat")

	# `disabled` is what would stop a real tap, and emitting `pressed` by hand
	# cannot see it. docs/15.
	t.check(not strip.disabled, "the strip is live")
	t.check(strip.custom_minimum_size.y >= 48.0, "and at least 48px tall")
	t.check(strip.custom_minimum_size.y == PlayerStripView.MIN_HEIGHT,
		"at the height the script declares")

	var blank := _strip()
	var from_blank: Array[int] = []
	blank.seat_opened.connect(func(seat: int) -> void: from_blank.append(seat))
	blank.pressed.emit()
	t.check(from_blank.is_empty(), "a strip with no seat asks for nothing")

	strip.free()
	blank.free()


func _test_it_can_be_filled_before_it_is_ready(t) -> void:
	t.section("player strip: it survives being filled before it is ready")

	var snapshot := _finished_seat()
	var strip: PlayerStripView = STRIP_SCENE.instantiate()
	strip.show_seat(snapshot, "Left neighbour")
	UiReady.new().make_ready(strip)
	t.check(strip.get_node("%Name").text == "Left neighbour: " + snapshot.city_name(),
		"the row arrives once ready")
	strip.free()


# --- helpers ------------------------------------------------------------------

func _strip() -> PlayerStripView:
	var strip: PlayerStripView = STRIP_SCENE.instantiate()
	UiReady.new().make_ready(strip)
	return strip


func _finished_seat() -> SeatSnapshot:
	if _finished == null:
		_finished = SeatSnapshot.of(UiFixtures.finished_state(5, 29), 2)
	return _finished
