class_name PlayerAreaViewTest
extends RefCounted

## `PlayerAreaView` -- one seat on the table: header, board, city tiles.
##
## A composite: it holds a WonderBoardView, so it is readied with `UiReady`,
## which readies the children too. docs/15.
##
## Since session V3 the city is not drawn here -- it is in the seat view, and
## its checks are `city_view_test`'s. What is checked here is what replaced
## it: the tiles under the board (PL3b), and the board's tap asking for the seat.

const AREA_SCENE := preload("res://Scenes/Game/player_area.tscn")

var _finished: SeatSnapshot = null


func run(t) -> void:
	_test_it_shows_the_seat(t)
	_test_the_summary(t)
	_test_production_text(t)
	_test_the_board_opens_the_seat(t)
	_test_captions(t)
	_test_it_can_be_filled_before_it_is_ready(t)
	_test_an_empty_area(t)


func _test_it_shows_the_seat(t) -> void:
	t.section("player area: it shows the seat")

	var snapshot := _finished_seat()
	var area := _area()
	area.show_seat(snapshot)

	t.check(area.snapshot() == snapshot, "it remembers the seat")
	t.check(_text(area, "%Name") == snapshot.city_name(), "the city is named")
	var coins: IconCount = area.get_node("%Coins")
	t.check(coins.value() == str(snapshot.coins)
			and coins.words() == DisplayNames.count_text(snapshot.coins, "coin", "coins"),
		"the coins are shown, beside the coin icon, in words on hover")
	t.check(coins.icon().icon_name == &"coin", "the coin icon")
	var shields: IconCount = area.get_node("%Shields")
	t.check(shields.value() == str(snapshot.shields)
			and shields.words() == DisplayNames.count_text(snapshot.shields, "shield", "shields"),
		"the shields are shown")
	t.check(shields.icon().icon_name == &"shield", "the shield icon")
	var points: IconCount = area.get_node("%Points")
	t.check(snapshot.points() > 0 and points.value() == str(snapshot.points())
			and points.words() == DisplayNames.points_words(snapshot.points()),
		"the points so far, beside a crown, in words on hover")
	t.check(points.icon().icon_name == &"points", "the crown")
	var board: WonderBoardView = area.get_node("%Board")
	t.check(board.wonder() == snapshot.wonder, "the board shows the seat's wonder")
	t.check(board.built_count() == snapshot.stages_built, "at the seat's progress")
	t.check(area.find_children("*", "CardView", true, false).is_empty(),
		"and no card of the city is drawn on the table -- that is the seat view's")
	t.check(area.find_child("Tokens", true, false) == null, "nor the tokens")
	area.free()


func _test_the_summary(t) -> void:
	t.section("player area: the city as tiles, resources above the board, the rest on it (PL3c)")

	var snapshot := _finished_seat()
	var area := _area()
	area.show_seat(snapshot)
	var resources: CityTiles = area.get_node("%Resources")
	var tiles := area.tiles()
	var board: WonderBoardView = area.get_node("%Board")
	t.check(area.resources() == resources and resources.get_index() < board.get_index(),
		"a row of tiles above the board")
	t.check(tiles.get_parent() == board.overlay(), "and the rest laid on the board's art")
	t.check(resources.colours == CityTiles.RESOURCE_COLOURS and tiles.colours == CityTiles.OTHER_COLOURS,
		"brown and grey above, every other colour on the board")
	var drawn := resources.cards() + tiles.cards()
	t.check(snapshot.card_count() > 0 and drawn.size() == snapshot.card_count()
			and drawn == CityTiles.in_colour_order(snapshot.structures),
		"every card the seat has built, once, by colour")
	for name: String in ["%Colours", "%Production", "%Science", "%Tiles"]:
		t.check(area.get_node_or_null(name) == null, "nothing under the board: %s has gone" % name)
	t.check(board.size_flags_vertical == Control.SIZE_EXPAND_FILL
			and resources.custom_minimum_size.y == PlayerAreaView.TABLE_TILE_HEIGHT
			and resources.max_height == PlayerAreaView.TABLE_TILE_HEIGHT and tiles.max_height == PlayerAreaView.TABLE_TILE_HEIGHT,
		"the board takes the height the row under it had; the resources keep one row")

	var opened: Array[CardData] = []
	area.card_opened.connect(func(card: CardData) -> void: opened.append(card))
	for row: CityTiles in [resources, tiles]:
		if not row.tiles().is_empty():
			row.tiles()[0].pressed.emit()
	var expected: Array[CardData] = []
	for row: CityTiles in [resources, tiles]:
		if not row.cards().is_empty():
			expected.append(row.cards()[0])
	t.check(not opened.is_empty() and opened == expected, "a tile tapped in either row asks for its card")
	t.check(area.tile_for(drawn[0]) != null and area.tile_for(drawn[drawn.size() - 1]) != null,
		"and the seat finds a card in whichever row holds it")
	var folds: Array = []
	area.fold_opened.connect(func(seat: int, from: Control, by_hover: bool) -> void: folds.append([seat, from, by_hover]))
	resources.fold_button().pressed.emit()
	tiles.fold_button().mouse_entered.emit()
	t.check(folds.size() == 2 and folds[0][0] == snapshot.seat and folds[0][1] == resources.fold_button()
			and not folds[0][2] and folds[1][1] == tiles.fold_button() and folds[1][2],
		"and either row's fold asks for the whole city, saying whose, from where, and how")
	area.free()


func _test_production_text(t) -> void:
	t.section("player area: production reads as words")

	var fixed := PackedInt32Array([0, 0, 0, 0, 0, 0, 0])
	var none: Array[PackedInt32Array] = []
	t.check(PlayerAreaView.production_text(fixed, none) == "Nothing", "nothing made reads Nothing")
	fixed[Enums.ResourceType.WOOD] = 2
	fixed[Enums.ResourceType.CLAY] = 1
	t.check(PlayerAreaView.production_text(fixed, none) == "Clay 1, Wood 2",
		"fixed units by resource, in the enum's order")
	var clay_ore := PackedInt32Array([Enums.ResourceType.CLAY, Enums.ResourceType.ORE])
	var goods := PackedInt32Array([Enums.ResourceType.GLASS, Enums.ResourceType.PAPYRUS,
		Enums.ResourceType.TEXTILE])
	var choices: Array[PackedInt32Array] = [clay_ore, goods, clay_ore]
	t.check(PlayerAreaView.production_text(fixed, choices)
			== "Clay 1, Wood 2, Clay/Ore 2, Glass/Papyrus/Textile 1",
		"then each either-or producer, like ones counted together")

	var fresh := SeatSnapshot.of(UiFixtures.fresh_state(3), 0)
	t.check(PlayerAreaView.production_text(fresh.production, fresh.production_choices)
			== "%s 1" % CardView.resource_name(fresh.wonder.starting_resource),
		"a fresh seat makes its board's one resource")


func _test_the_board_opens_the_seat(t) -> void:
	t.section("player area: a tap on the board asks for the seat view")

	var area := _area()
	var asked: Array[int] = []
	area.seat_opened.connect(func(seat: int) -> void: asked.append(seat))
	var tap: Button = area.get_node("%Board").get_node("%Tap")
	tap.pressed.emit()
	t.check(asked.is_empty(), "an empty area asks for nothing")
	# Seat 2, not 0: a signal that sent a default would pass with seat 0.
	var seat_two := SeatSnapshot.of(UiFixtures.fresh_state(3), 2)
	area.show_seat(seat_two)
	tap.pressed.emit()
	t.check(asked.size() == 1 and asked[0] == 2, "a tap asks for this seat, by number")
	area.free()


func _test_captions(t) -> void:
	t.section("player area: the caption says whose seat it is")

	var area := _area()
	var caption: Label = area.get_node("%Caption")
	area.show_seat(_finished_seat(), "Left neighbour")
	t.check(caption.visible and caption.text == "Left neighbour", "a caption is shown")
	t.check(area.caption() == "Left neighbour", "and remembered")
	area.show_seat(_finished_seat())
	t.check(not caption.visible, "no caption, no line")
	area.free()


func _test_it_can_be_filled_before_it_is_ready(t) -> void:
	t.section("player area: it survives being filled before it is ready")

	var snapshot := _finished_seat()
	var area: PlayerAreaView = AREA_SCENE.instantiate()
	area.show_seat(snapshot, "You")
	UiReady.new().make_ready(area)
	t.check(_text(area, "%Name") == snapshot.city_name(), "the name arrives once ready")
	t.check(area.tiles().tiles().size() + area.resources().tiles().size() == snapshot.card_count(), "and so do the tiles")
	t.check((area.get_node("%Board") as WonderBoardView).wonder() == snapshot.wonder,
		"and the board inside it")
	area.free()


func _test_an_empty_area(t) -> void:
	t.section("player area: showing nothing clears it")

	var area := _area()
	area.show_seat(_finished_seat())
	area.show_seat(null)
	t.check(_text(area, "%Name").is_empty(), "no name")
	t.check((area.get_node("%Points") as IconCount).value().is_empty(), "no points")
	var unscored := SeatSnapshot.new()
	unscored.wonder = _finished_seat().wonder
	area.show_seat(unscored)
	t.check((area.get_node("%Points") as IconCount).value().is_empty()
			and (area.get_node("%Points") as IconCount).words().is_empty(),
		"nor for a seat without a score, rather than a 0 it never scored")
	area.show_seat(null)
	t.check(area.tiles().tiles().is_empty() and area.resources().tiles().is_empty(),
		"no tiles")
	t.check((area.get_node("%Board") as WonderBoardView).wonder() == null, "no board")
	area.free()


# --- helpers ------------------------------------------------------------------

func _area() -> PlayerAreaView:
	var area: PlayerAreaView = AREA_SCENE.instantiate()
	UiReady.new().make_ready(area)
	return area


func _text(area: PlayerAreaView, name: String) -> String:
	return (area.get_node(name) as Label).text


## The seat from a finished four-player game with the most colours in its
## city. Played once and reused -- snapshots are copies, so sharing is safe.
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
