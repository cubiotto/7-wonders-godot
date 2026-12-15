class_name WonderDetailViewTest
extends RefCounted

## `WonderDetailView` -- one wonder board, large, with every word about it.
##
## The name, side and "Produces" line that the board on the table used to
## carry are checked here now. The stage table is counted against two-, three-
## and four-stage boards, as the board's markers are, because three is right
## eleven times out of fourteen and wrong where it matters.

const DETAIL_SCENE := preload("res://Scenes/Components/wonder_detail.tscn")

const TWO_STAGE := "rhodos_b"
const THREE_STAGE := "gizah_a"
const FOUR_STAGE := "gizah_b"


func run(t) -> void:
	_test_it_names_the_board(t)
	_test_a_row_per_stage(t)
	_test_each_stage_says_what_it_does(t)
	_test_progress(t)
	_test_redrawing_replaces_the_rows(t)
	_test_it_can_be_filled_before_it_is_ready(t)


func _test_it_names_the_board(t) -> void:
	t.section("wonder detail: the city, the side, and what the board produces")

	var detail := _detail()
	var giza_b := _wonder(FOUR_STAGE)
	detail.show_wonder(giza_b, 0)
	t.check(detail.wonder() == giza_b, "it remembers the board")
	t.check((detail.get_node("%Art") as TextureRect).texture == giza_b.art, "drawn large")
	# At its file's own size, never stretched -- the owner's choice in V4.
	var art: TextureRect = detail.get_node("%Art")
	t.check(art.expand_mode == TextureRect.EXPAND_KEEP_SIZE and art.get_minimum_size() == giza_b.art.get_size(),
		"drawn at the file's own size (%s)" % art.get_minimum_size())
	t.check(art.stretch_mode == TextureRect.STRETCH_KEEP_CENTERED
			and art.size_flags_horizontal == Control.SIZE_SHRINK_CENTER, "centred, not stretched to the row")
	# Every word in the effects zone, under the board.
	var zone: Control = detail.get_node("%Effects")
	t.check(zone is PanelContainer and zone.get_index() > art.get_index(), "an effects zone, below the board")
	t.check(zone.is_ancestor_of(detail.get_node("%Title")) and zone.is_ancestor_of(detail.get_node("%Stages")),
		"holding the name and every stage")
	t.check(_text(detail, "%Title") == "The Pyramids of Giza, side B", "the wonder and the side")
	t.check(_text(detail, "%Produces") == "The board produces 1 Stone each turn.",
		"what the board itself produces, by the rulebook's name")
	detail.show_wonder(_wonder(THREE_STAGE), 0)
	t.check(_text(detail, "%Title") == "The Pyramids of Giza, side A", "and side A says so too")
	t.check(WonderDetailView.title_text(_wonder("alexandria_a")) == "The Lighthouse of Alexandria, side A",
		"another city")
	t.check(WonderDetailView.produces_text(_wonder("alexandria_a")).contains("Glass"),
		"another resource")
	detail.free()


func _test_a_row_per_stage(t) -> void:
	t.section("wonder detail: one row for every stage, two, three or four")

	var detail := _detail()
	for id: String in [TWO_STAGE, THREE_STAGE, FOUR_STAGE]:
		var wonder := _wonder(id)
		detail.show_wonder(wonder, 0)
		t.check(_rows(detail).size() == wonder.stage_count(),
			"%s has a row for each of its %d stages" % [id, wonder.stage_count()])
	t.check(_wonder(TWO_STAGE).stage_count() == 2 and _wonder(FOUR_STAGE).stage_count() == 4,
		"and the boards really differ, so that means something")
	t.check((detail.get_node("%Stages") as GridContainer).columns == WonderDetailView.STAGE_COLUMNS,
		"each row is stage, cost, effect and whether it is built")
	var cells := detail.get_node("%Stages").get_children()
	t.check((cells[0] as Control).theme_type_variation == &"ColumnHeader"
			and (cells[1] as Control).theme_type_variation == &""
			and (cells[WonderDetailView.STAGE_COLUMNS] as Control).theme_type_variation == &"ColumnHeader",
		"each row starts with its stage's name drawn as a header, and only that (W)")
	detail.free()


func _test_each_stage_says_what_it_does(t) -> void:
	t.section("wonder detail: each stage's cost and effect, in words")

	var rhodes := _wonder(TWO_STAGE)
	var first := WonderDetailView.stage_row(rhodes, 0, 0)
	t.check(first[0] == "Stage 1", "numbered from one")
	t.check(first[1] == CardView.cost_text(rhodes.stages[0].cost), "its cost, as a card's reads")
	# Rhodes B's stages hold three effects that all carry one sentence.
	t.check(rhodes.stages[0].effects.size() == 3, "Rhodes B's first stage has three effects")
	t.check(first[2] == rhodes.stages[0].effects[0].description, "and says their sentence once")

	var babylon := WonderDetailView.stage_row(_wonder("babylon_b"), 0, 0)
	t.check(babylon[2].begins_with("You may play the seventh card"),
		"Babylon B's first stage in the words fixed for the player")
	_check_every_stage_has_words(t)


## Every stage of every board has a cost and an effect to show. A stage with
## an empty cell would be a question the player cannot answer.
func _check_every_stage_has_words(t) -> void:
	var blank := PackedStringArray()
	for wonder: WonderData in _all_wonders():
		for index in wonder.stage_count():
			var row := WonderDetailView.stage_row(wonder, index, 0)
			if row[1].is_empty() or row[2].is_empty():
				blank.append("%s:%d" % [wonder.id, index])
	t.check(blank.is_empty(), "all 14 boards: no stage without a cost and an effect %s" % blank)


func _test_progress(t) -> void:
	t.section("wonder detail: which stages are built")

	var detail := _detail()
	detail.show_wonder(_wonder(FOUR_STAGE), 2)
	var status := PackedStringArray()
	for row: PackedStringArray in _rows(detail):
		status.append(row[3])
	t.check(status == PackedStringArray(["Built", "Built", "Not built", "Not built"]),
		"the first two built, the rest not")
	t.check(detail.built_count() == 2, "and it remembers the count")
	detail.show_wonder(_wonder(TWO_STAGE), 9)
	t.check(_rows(detail).size() == 2 and _rows(detail)[1][3] == "Built",
		"a count past the end marks every stage and adds none")
	detail.free()


func _test_redrawing_replaces_the_rows(t) -> void:
	t.section("wonder detail: redrawing replaces rather than appends")

	var detail := _detail()
	for built in 4:
		detail.show_wonder(_wonder(FOUR_STAGE), built)
	t.check(_rows(detail).size() == 4, "four redraws of a four-stage board, four rows")
	detail.show_wonder(null, 0)
	t.check(_rows(detail).is_empty() and _text(detail, "%Title").is_empty(), "and nothing clears it")
	detail.free()


func _test_it_can_be_filled_before_it_is_ready(t) -> void:
	t.section("wonder detail: it survives being filled before it is ready")

	var detail: WonderDetailView = DETAIL_SCENE.instantiate()
	detail.show_wonder(_wonder(TWO_STAGE), 1)
	detail.notification(Node.NOTIFICATION_READY)
	t.check(_rows(detail).size() == 2, "the rows arrive once ready")
	t.check(_text(detail, "%Title") == "The Colossus of Rhodes, side B", "and so does the name")
	detail.free()


# --- helpers ------------------------------------------------------------------

func _detail() -> WonderDetailView:
	var detail: WonderDetailView = DETAIL_SCENE.instantiate()
	detail.notification(Node.NOTIFICATION_READY)
	return detail


func _text(detail: WonderDetailView, name: String) -> String:
	return (detail.get_node(name) as Label).text


func _rows(detail: WonderDetailView) -> Array[PackedStringArray]:
	var cells := detail.get_node("%Stages").get_children()
	var rows: Array[PackedStringArray] = []
	for start in range(0, cells.size(), WonderDetailView.STAGE_COLUMNS):
		var row := PackedStringArray()
		for column in WonderDetailView.STAGE_COLUMNS:
			row.append((cells[start + column] as Label).text)
		rows.append(row)
	return rows


func _all_wonders() -> Array[WonderData]:
	var wonders: Array[WonderData] = []
	for file in ResourceLoader.list_directory("res://Data/Wonders"):
		if file.ends_with(".tres"):
			wonders.append(load("res://Data/Wonders/" + file))
	return wonders


func _wonder(id: String) -> WonderData:
	return load("res://Data/Wonders/%s.tres" % id)
