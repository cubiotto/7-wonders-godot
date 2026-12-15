class_name CityTilesTest
extends RefCounted

## PL3b: the city as tiles under each board -- the tile cut from the card's
## face, the rows that shrink and fold, the panel the fold opens, and the
## totals that moved to the seat view.
##
## Hovering needs a real pointer, so what a hover *shows* is checked through
## `_make_custom_tooltip()` directly, and what a hover *does* through the
## signals the fold button sends; a real tree checks the rest.

const AREA_SCENE := preload("res://Scenes/Game/player_area.tscn")
const FOLD_SCENE := preload("res://Scenes/UI/city_fold.tscn")
const TABLE_SCENE := preload("res://Scenes/Game/table.tscn")
const SEAT_SCENE := preload("res://Scenes/UI/seat_popup.tscn")
## The top of a card face, above the Greek key under its effect band.
const FACE_TOP := Rect2(0, 0, 300, 120)

var _readier := UiReady.new()
var _finished: Array[SeatSnapshot] = []


func run(t) -> void:
	_test_the_tile(t)
	_test_every_card_has_a_band(t)
	_test_the_preview(t)
	_test_colour_order(t)
	_test_the_fit(t)
	_test_every_fit_fits(t)
	_test_the_layout(t)
	_test_the_board_overlay(t)
	_test_the_fold_button(t)
	_test_the_fold_view(t)
	_test_the_fold_closes(t)
	_test_the_table(t)
	_test_the_totals_moved(t)


func _test_the_preview(t) -> void:
	t.section("city tiles: a hover shows the whole card and its words")
	var card := _card(&"library")
	var tile := CardTile.new()
	tile.show_card(card)
	var lines := CardTile.preview_lines(card)
	t.check(lines[0] == card.title, "the name first")
	t.check(lines.has("Cost: " + CardView.cost_text(card.cost)), "the cost")
	for line: String in DisplayNames.effect_lines(card.effects):
		t.check(lines.has(line), "what it does: " + line)
	var preview := tile._make_custom_tooltip(tile.tooltip_text) as Control
	var arts := preview.find_children("*", "TextureRect", true, false)
	t.check(arts.size() == 1 and (arts[0] as TextureRect).texture == card.art, "and the whole card, not the band")
	var labels := preview.find_children("*", "Label", true, false)
	var texts: Array[String] = []
	for label: Label in labels:
		texts.append(label.text)
	t.check(texts == Array(lines), "with its words beside it")
	t.check((labels[0] as Label).theme_type_variation == &"Heading", "the name as a heading")
	t.check(labels.all(func(l: Label) -> bool: return l.custom_minimum_size.x == CardTile.PREVIEW_TEXT_WIDTH),
		"every line given its width -- left to the popup, the preview grew to 528x1290")
	t.check((arts[0] as TextureRect).custom_minimum_size == Vector2(120, 186) and CardTile.PREVIEW_TEXT_WIDTH == 240.0,
		"and small: the card at 40%, a narrow column of words (the owner, 2026-09-25)")
	preview.free()
	tile.free()


func _test_colour_order(t) -> void:
	t.section("city tiles: by colour, brown and grey first, build order within a colour")
	var mixed: Array[CardData] = [_card(&"altar"), _card(&"lumber_yard"), _card(&"baths"),
		_card(&"glassworks_1"), _card(&"stone_pit")]
	var sorted := CityTiles.in_colour_order(mixed)
	var ids: Array[StringName] = []
	for card: CardData in sorted:
		ids.append(card.id)
	t.check(ids == [&"lumber_yard", &"stone_pit", &"glassworks_1", &"altar", &"baths"],
		"brown, brown, grey, then the blues in the order they were built")
	t.check(mixed[0].id == &"altar", "and the city itself is left as it was")


func _test_the_fold_button(t) -> void:
	t.section("city tiles: the fold opens on a hover or a tap")
	var tiles := CityTiles.new()
	var heard: Array = []
	tiles.fold_opened.connect(func(from: Control, by_hover: bool) -> void: heard.append([from, by_hover]))
	tiles.fold_button().mouse_entered.emit()
	tiles.fold_button().pressed.emit()
	t.check(heard == [[tiles.fold_button(), true], [tiles.fold_button(), false]],
		"a hover (a PC) and a tap (a touchscreen), each saying which")
	var opened: Array[CardData] = []
	tiles.card_opened.connect(func(card: CardData) -> void: opened.append(card))
	tiles.show_cards(_cards().slice(0, 3))
	tiles.tiles()[2].pressed.emit()
	t.check(opened == [tiles.cards()[2]], "and a tile's tap is passed on")
	tiles.free()


func _test_the_fold_closes(t) -> void:
	t.section("city fold: closes when the pointer leaves, or on a press outside")
	var fold := _fold_view()
	var button := Button.new()
	button.position = Vector2(100, 500)
	button.size = Vector2(121, 32)
	var panel: Control = fold.get_node("%Panel")

	fold.open(_finished_seat(), button, true)
	panel.position = Vector2(100, 532)
	panel.size = Vector2(740, 300)
	fold._gui_input(_motion(Vector2(160, 516)))
	t.check(fold.is_open(), "opened by a hover, the pointer still on the button: open")
	fold._gui_input(_motion(Vector2(160, 540)))
	t.check(fold.is_open(), "moving into the panel: open")
	t.check(fold.is_near(Vector2(228, 520)) and not fold.is_near(Vector2(240, 520)),
		"just beside the button counts as near -- a hand moving to the panel wobbles")
	fold._gui_input(_motion(Vector2(1500, 200)))
	t.check(not fold.is_open(), "moving away: closed")

	fold.open(_finished_seat(), button, false)
	fold._gui_input(_motion(Vector2(1500, 200)))
	t.check(fold.is_open(), "opened by a tap, moving does not close it -- a finger does not hover")
	fold._gui_input(_press(Vector2(150, 510)))
	t.check(fold.is_open(), "a press on the button is not outside")
	fold._gui_input(_press(Vector2(1500, 200)))
	t.check(not fold.is_open(), "a press outside: closed")
	t.check(fold.mouse_filter == Control.MOUSE_FILTER_STOP and panel.mouse_filter == Control.MOUSE_FILTER_STOP,
		"the root sees what the panel does not")
	fold.free()
	button.free()


func _test_the_totals_moved(t) -> void:
	t.section("city tiles: the totals the table showed are in the seat view now")
	var popup: SeatPopup = SEAT_SCENE.instantiate()
	_readier.make_ready(popup)
	var snapshot := _finished_seat()
	popup.open(snapshot, "You")
	t.check((popup.get_node("%Production") as Label).text == "Makes each turn: "
			+ PlayerAreaView.production_text(snapshot.production, snapshot.production_choices),
		"what the city makes each turn")
	t.check((popup.get_node("%Science") as Label).text == "Science: "
			+ PlayerStripView.science_text(snapshot.science, snapshot.science_wildcards),
		"and its science")
	popup.free()


func _test_the_tile(t) -> void:
	t.section("city tiles: a tile is its card's effect, cut from its own face")
	var card := _card(&"lumber_yard")
	var tile := CardTile.new()
	tile.show_card(card)
	var art := tile.get_child(0) as TextureRect
	var cut := art.texture as AtlasTexture
	t.check(cut != null and cut.atlas == card.art and cut.region == CardTile.region_of(card),
		"the picture is the card's measured cut of its art, not a copy")
	t.check(CardTile.region_of(card).size.x < CardTile.BAND.size.x / 2.0,
		"one icon: a tile much narrower than the band (PL3c)")
	t.check(is_equal_approx(tile.aspect(), CardTile.region_of(card).size.x / CardTile.region_of(card).size.y),
		"and as wide as its cut")
	t.check(art.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the picture leaves the taps to the tile")
	t.check(tile.theme_type_variation == &"ArtButton", "a button that draws nothing behind its art")
	t.check(tile.tooltip_text == card.title, "a tooltip, so a hover shows the preview")
	var chosen: Array[CardData] = []
	tile.card_chosen.connect(func(c: CardData) -> void: chosen.append(c))
	tile.pressed.emit()
	t.check(chosen == [card] and tile.card() == card, "a tap asks for its card")
	tile.show_card(null)
	t.check(art.texture == null and tile.tooltip_text.is_empty(), "no card, no picture and no preview")
	t.check(CardTile.region_of(null) == CardTile.BAND, "and an unknown card falls back to the whole band")
	tile.free()


func _test_every_card_has_a_band(t) -> void:
	t.section("city tiles: every card has a measured cut, its icons centred, and it is current")
	var regions := load(CardTile.REGIONS_PATH) as TileRegions
	var wrong: Array[String] = []
	for card: CardData in _cards():
		var region: Rect2 = regions.regions.get(card.id, Rect2())
		# Above the picture, one height (three taller), never narrower than tall.
		if not FACE_TOP.encloses(region) or region.size.y < CardTile.CUT_HEIGHT or region.size.y > 86.0 \
				or region.size.x < region.size.y:
			wrong.append(String(card.id))
	t.check(regions.regions.size() == 80 and wrong.is_empty(),
		"all 80 cards, each cut above the picture, %d tall or a little more, and at least square%s"
			% [CardTile.CUT_HEIGHT, "" if wrong.is_empty() else ": not " + ", ".join(wrong)])
	# Diff, don't trust: measured again from the art, a sample must match the file.
	var tool := load("res://Tools/build_tile_regions.gd") as GDScript
	var stale: Array[String] = []
	# A narrow icon (a square wider than it) and a tall effect (a taller cut) too.
	for id: StringName in [&"lumber_yard", &"caravansary", &"gardens", &"scientists_guild", &"tree_farm", &"forum", &"library", &"builders_guild"]:
		if tool.call("measure", _card(id).art) != regions.regions[id]:
			stale.append(String(id))
	t.check(stale.is_empty(), "eight cards measured afresh match the file%s -- rerun Tools/build_tile_regions.gd"
		% ("" if stale.is_empty() else " (not " + ", ".join(stale) + ")"))
	# Centred: the icons' own middle is the cut's, both ways, on the cards whose
	# icons sit lowest and highest on their faces (the owner found them low).
	var off: Array[String] = []
	for id: StringName in [&"altar", &"press_1", &"theater", &"lumber_yard", &"ludus", &"scientists_guild", &"forum"]:
		var icon: Rect2 = tool.call("icon_rect", _card(id).art)
		var gap := (regions.regions[id] as Rect2).get_center() - icon.get_center()
		if absf(gap.x) > 1.0 or absf(gap.y) > 1.0:
			off.append("%s by %s" % [id, gap])
	t.check(off.is_empty(), "the icons sit in the middle of their tile%s" % ("" if off.is_empty() else ": not " + ", ".join(off)))
	var one := CardTile.region_of(_card(&"lumber_yard")).size.x
	var four := CardTile.region_of(_card(&"caravansary")).size.x
	t.check(one < 90.0 and four > 180.0, "one icon is narrow (%d), four icons long (%d)" % [one, four])


func _test_the_fit(t) -> void:
	t.section("city tiles: as tall as lets every one flow in, then folded")
	t.check(CityTiles.width_at(1.0, 48.0) == 48.0 and CityTiles.width_at(2.5, 33.0) == 82.0,
		"a width is the aspect at that height, in whole pixels")
	var rects := CityTiles.flow(PackedFloat32Array([100, 100, 100, 50]), 40.0, 310.0)
	t.check(rects[0] == Rect2(0, 0, 100, 40) and rects[1].position == Vector2(104, 0)
			and rects[2].position == Vector2(208, 0), "left to right, a gap between")
	t.check(rects[3].position == Vector2(0, 44), "the next that does not fit starts a row")
	t.check(CityTiles.flow(PackedFloat32Array([500]), 40.0, 300.0)[0].position == Vector2.ZERO,
		"a slot wider than the row still takes the row's start")

	var squares := PackedFloat32Array([1.0, 1.0, 1.0])
	t.check(CityTiles.fit(squares, Vector2(600, 100)) == [48.0, 3], "a few: full size")
	# Ten squares in 300x80: at 48 five across fill two rows only just not; at 36 seven go across.
	var ten := PackedFloat32Array([1, 1, 1, 1, 1, 1, 1, 1, 1, 1])
	var ten_fit := CityTiles.fit(ten, Vector2(300, 80))
	t.check(ten_fit[1] == 10 and ten_fit[0] < 48.0 and ten_fit[0] >= CityTiles.MIN_HEIGHT,
		"ten squares in two short rows: shrunk to %d, all shown" % ten_fit[0])
	var many := PackedFloat32Array()
	for i in 40:
		many.append(1.0)
	var folded := CityTiles.fit(many, Vector2(300, 68))
	var slots := CityTiles.slot_rects(many, folded[1], CityTiles.MIN_HEIGHT, 300.0)
	t.check(folded[0] == CityTiles.MIN_HEIGHT and folded[1] < 40 and CityTiles.fits(slots, Vector2(300, 68)),
		"forty: at the floor, %d shown and the fold, all inside" % folded[1])
	t.check(not CityTiles.fits(CityTiles.slot_rects(many, folded[1] + 1, CityTiles.MIN_HEIGHT, 300.0), Vector2(300, 68)),
		"and one more would not fit")
	t.check(CityTiles.fit(PackedFloat32Array(), Vector2(600, 100)) == [48.0, 0], "an empty row: nothing to show")
	t.check(CityTiles.fit(squares, Vector2(20, 20))[1] == 0, "no room for one: nothing shown")
	t.check(CityTiles.fit(squares, Vector2(600, 100), 40.0) == [40.0, 3], "never above the top it is given")


func _test_every_fit_fits(t) -> void:
	t.section("city tiles: every answer fits its space, and is the tallest that does")
	var wrong: Array[String] = []
	var cases := 0
	var all := _cards()
	for space: Vector2 in [Vector2(593, 154), Vector2(593, 36), Vector2(430, 90), Vector2(900, 200), Vector2(250, 36)]:
		for count in range(0, 26, 3):
			var aspects := CityTiles.aspects_of(all.slice(count, count * 2))
			cases += 1
			var answer := CityTiles.fit(aspects, space)
			var height: float = answer[0]
			var shown: int = answer[1]
			var rects := CityTiles.slot_rects(aspects, shown, height, space.x)
			var fits := rects.is_empty() or CityTiles.fits(rects, space)
			var in_range := height >= CityTiles.MIN_HEIGHT and height <= CityTiles.MAX_HEIGHT
			var tallest := shown < aspects.size() or height >= CityTiles.MAX_HEIGHT \
				or not CityTiles.fits(CityTiles.slot_rects(aspects, aspects.size(), height + 1.0, space.x), space)
			var fold_only_at_floor := shown == aspects.size() or height == CityTiles.MIN_HEIGHT
			if not (fits and in_range and tallest and fold_only_at_floor):
				wrong.append("%d in %s -> %s" % [aspects.size(), space, answer])
	t.check(wrong.is_empty(), "%d cases of real cards, none too big, too small or folded early%s"
		% [cases, "" if wrong.is_empty() else ": " + ", ".join(wrong)])


func _test_the_layout(t) -> void:
	t.section("city tiles: laid out as the fit says")
	var aspects := PackedFloat32Array([1.0, 2.0, 1.0])
	var rects := CityTiles.slot_rects(aspects, 2, 32.0, 200.0)
	t.check(rects.size() == 3 and rects[0] == Rect2(0, 0, 32, 32) and rects[1] == Rect2(36, 0, 64, 32),
		"each tile its own width")
	t.check(rects[2].size == Vector2(CityTiles.width_at(CityTiles.FOLD_ASPECT, 32.0), 32),
		"and the fold after the tiles shown, at its own width")
	t.check(CityTiles.slot_rects(aspects, 3, 32.0, 200.0).size() == 3, "nothing hidden: no fold slot")

	# Which tiles show, and what the fold says, is applied out of a tree too;
	# where `fit_child_in_rect()` puts them is not, and is checked in a real one.
	var tiles := CityTiles.new()
	var cards := _cards().slice(0, 40)
	tiles.show_cards(cards)
	t.check(tiles.tiles().size() == 40 and tiles.get_minimum_size() == Vector2(0, CityTiles.MIN_HEIGHT),
		"a tile per card, asking for one row at the floor")
	t.check(tiles.shown_count() == 40 and not tiles.is_folded(), "every one counted as shown until laid out")
	t.check(tiles.mouse_filter == Control.MOUSE_FILTER_IGNORE, "a tap between tiles goes to what is under them")
	tiles.size = Vector2(300, 68)
	tiles.notification(Container.NOTIFICATION_SORT_CHILDREN)
	var expected := CityTiles.fit(CityTiles.aspects_of(tiles.cards()), Vector2(300, 68))
	var shown := tiles.tiles().filter(func(tile: CardTile) -> bool: return tile.visible)
	t.check(tiles.is_folded() and tiles.shown_count() == expected[1] and shown == tiles.tiles().slice(0, expected[1]),
		"%d shown, the first ones, as the fit says" % expected[1])
	var fold := tiles.fold_button()
	var hidden: int = 40 - int(expected[1])
	t.check(fold.visible and tiles.fold_label().text == CityTiles.fold_text(hidden) and CityTiles.fold_text(5) == "+5 ▸",
		"the fold says how many it hides")
	t.check(fold.get_combined_minimum_size().y <= CityTiles.MIN_HEIGHT,
		"and fits a slot at the floor -- its words are a label, not the button's own")
	t.check(tiles.get_child(tiles.get_child_count() - 1) == fold, "on top of the tiles")
	var hidden_card := tiles.cards()[39]
	t.check(tiles.tile_for(hidden_card) == fold and tiles.tile_for(tiles.cards()[0]) == tiles.tiles()[0],
		"a hidden card is found behind the fold, a shown one on its tile")

	tiles.size = Vector2(1400, 400)
	tiles.notification(Container.NOTIFICATION_SORT_CHILDREN)
	t.check(tiles.shown_count() == 40 and not tiles.fold_button().visible, "given room, nothing folds")
	tiles.colours = CityTiles.RESOURCE_COLOURS
	tiles.show_cards(cards)
	t.check(tiles.cards().all(func(c: CardData) -> bool: return CityTiles.RESOURCE_COLOURS.has(c.color))
			and tiles.cards().size() == cards.filter(func(c: CardData) -> bool: return CityTiles.RESOURCE_COLOURS.has(c.color)).size(),
		"a row given colours holds those, and all of those")
	tiles.show_cards([] as Array[CardData])
	t.check(tiles.tiles().is_empty() and tiles.get_minimum_size() == Vector2.ZERO,
		"an empty row asks for nothing")
	tiles.free()


func _test_the_board_overlay(t) -> void:
	t.section("city tiles: the board keeps its badge and its stage slots clear")
	var margins := WonderBoardView.overlay_margins(Vector2(590, 286))
	t.check(margins == ([112, 26, 12, 74] as Array[int]),
		"on a 590x286 board: 112px clear at the left for the badge, 26 at the top for the name, 74 at the bottom for the slots")
	var board: WonderBoardView = preload("res://Scenes/Components/wonder_board.tscn").instantiate()
	_readier.make_ready(board)
	t.check(board.overlay() != null and board.overlay().mouse_filter == Control.MOUSE_FILTER_IGNORE
			and board.overlay().get_parent() == board.get_node("%Tap").get_parent(),
		"its overlay shares the art's frame and never takes a tap")
	board.free()


func _test_the_fold_view(t) -> void:
	t.section("city fold: the whole city, full size, beside the button")
	var squares := PackedFloat32Array([1, 1, 1])
	t.check(CityFoldView.size_for(squares) == Vector2(152, 48), "three squares: one row, as wide as they are")
	var many := CityTiles.aspects_of(_cards().slice(0, 30))
	var room := CityFoldView.size_for(many)
	t.check(room.x <= CityFoldView.WIDTH and room.y > CityTiles.MAX_HEIGHT, "thirty: rows no wider than the panel")
	var never_folds := true
	for count in range(1, 30):
		var aspects := CityTiles.aspects_of(_cards().slice(0, count))
		if CityTiles.fit(aspects, CityFoldView.size_for(aspects)) != [CityTiles.MAX_HEIGHT, count]:
			never_folds = false
	t.check(never_folds, "its room always holds every tile at full size -- no fold in the fold")

	var screen := Vector2(1920, 1080)
	var below := CityFoldView.place_beside(Rect2(100, 500, 121, 32), Vector2(740, 256), screen)
	t.check(below == Vector2(100, 532), "below the button, from its left edge")
	var above := CityFoldView.place_beside(Rect2(100, 900, 121, 32), Vector2(740, 256), screen)
	t.check(above == Vector2(100, 644), "above it when there is no room below")
	var inside := CityFoldView.place_beside(Rect2(1700, 500, 121, 32), Vector2(740, 256), screen)
	t.check(inside.x == 1920 - 740 - CityFoldView.EDGE, "pushed back inside the screen's right edge")

	var fold := _fold_view()
	var snapshot := _finished_seat()
	var button := Button.new()
	fold.open(snapshot, button)
	t.check(fold.is_open(), "open")
	t.check((fold.get_node("%Title") as Label).text == "%s -- %s" % [snapshot.city_name(),
		DisplayNames.count_text(snapshot.card_count(), "card", "cards")], "whose city, and how many cards")
	t.check(fold.tiles().cards() == CityTiles.in_colour_order(snapshot.structures)
			and fold.tiles().custom_minimum_size == CityFoldView.size_for(CityTiles.aspects_of(fold.tiles().cards())),
		"every card, resources too, with room for all")
	var opened: Array[CardData] = []
	fold.card_opened.connect(func(card: CardData) -> void: opened.append(card))
	fold.tiles().tiles()[0].pressed.emit()
	t.check(opened == [fold.tiles().cards()[0]], "a tile in it asks for its card")
	fold.free()
	button.free()


func _test_the_table(t) -> void:
	t.section("city tiles: on the table, a tile opens its card, the fold its city")
	var table: TableView = TABLE_SCENE.instantiate()
	_readier.make_ready(table)
	var seats := _finished_seats()
	table.show_table(seats, 0)
	_readier.make_ready(table)
	var own: PlayerAreaView = table.get_node("%Own")
	var own_row := _row_with_tiles(own)
	var card := own_row.cards()[0]
	own_row.tiles()[0].pressed.emit()
	t.check(table.detail().is_open() and table.detail().card() == card, "your tile opens your card large")
	table.detail().close()
	var areas := table.find_children("*", "PlayerAreaView", true, false)
	var neighbour: PlayerAreaView = areas.filter(func(a: Node) -> bool: return a != own)[0]
	var their_row := _row_with_tiles(neighbour)
	their_row.tiles()[0].pressed.emit()
	t.check(table.detail().is_open() and table.detail().card() == their_row.cards()[0],
		"and a neighbour's tile theirs")
	table.detail().close()
	neighbour.resources().fold_button().pressed.emit()
	t.check(table.fold().is_open() and table.fold().tiles().cards()
			== CityTiles.in_colour_order(neighbour.snapshot().structures), "their fold opens their whole city")
	t.check(table.get_child(table.get_child_count() - 1) == table.detail()
			and table.fold().get_index() < table.detail().get_index(),
		"under the card view, so a tile in it opens over it")
	table.show_table(seats, 0)
	t.check(not table.fold().is_open(), "a redraw closes it: its button is gone")
	own.tiles().fold_button().mouse_entered.emit()
	t.check(table.fold().is_open(), "and your own board's fold opens it too")
	table.free()


# --- helpers ------------------------------------------------------------------

func _cards() -> Array[CardData]:
	return DeckBuilder.load_all_cards()


func _card(id: StringName) -> CardData:
	for card: CardData in _cards():
		if card.id == id:
			return card
	return null


func _finished_seats() -> Array[SeatSnapshot]:
	if _finished.is_empty():
		_finished = SeatSnapshot.of_all(UiFixtures.finished_state(4, 7))
	return _finished


func _finished_seat() -> SeatSnapshot:
	return _finished_seats()[0]


func _fold_view() -> CityFoldView:
	var fold: CityFoldView = FOLD_SCENE.instantiate()
	_readier.make_ready(fold)
	fold.size = Vector2(1920, 1080)
	return fold


func _motion(at: Vector2) -> InputEventMouseMotion:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	return motion


func _press(at: Vector2) -> InputEventMouseButton:
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = at
	press.global_position = at
	return press


## Whichever of a seat's rows has tiles -- the board's, else the resources'.
func _row_with_tiles(area: PlayerAreaView) -> CityTiles:
	return area.tiles() if not area.tiles().tiles().is_empty() else area.resources()
