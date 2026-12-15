class_name LeadersTableTest
extends RefCounted

## LD8b (docs/19): the Leaders expansion on the table. A recruited leader as
## a tile on its board and as art in the seat view, both opening its large
## view; the score screen's Leaders column; and Roma's own words.

const AREA_SCENE := preload("res://Scenes/Game/player_area.tscn")
const POPUP_SCENE := preload("res://Scenes/UI/seat_popup.tscn")
const DETAIL_SCENE := preload("res://Scenes/Components/card_detail.tscn")
const SCORE_SCENE := preload("res://Scenes/UI/score.tscn")

var _readier := UiReady.new()
var _catalogue: Array[LeaderData] = []


func run(t) -> void:
	_catalogue = LeaderDeal.load_standard()
	_test_the_tile(t)
	_test_the_board(t)
	_test_the_seat_view(t)
	_test_the_large_view(t)
	_test_the_score(t)
	_test_roma(t)


func _test_the_tile(t) -> void:
	t.section("leaders table: a leader's tile is cut from its own face")
	var caesar := _leader(&"caesar")
	var texture := LeaderTile.tile_texture(caesar)
	t.check(texture.atlas == caesar.art and texture.region == LeaderTile.CUT, "its icons, from its face")
	var inside := true
	for leader in _catalogue:
		var face := Rect2(Vector2.ZERO, leader.art.get_size())
		inside = inside and face.encloses(LeaderTile.CUT)
	t.check(inside, "and the one cut lies inside every leader's face")
	t.check(is_equal_approx(LeaderTile.aspect(), LeaderTile.CUT.size.x / LeaderTile.CUT.size.y), "as wide as its cut")
	t.check(LeaderTile.tooltip_for(caesar).begins_with("Caesar: ") and LeaderTile.tooltip_for(caesar).length() > 10,
		"hovered, it names the leader and what it does: %s" % LeaderTile.tooltip_for(caesar))
	var tile := LeaderTile.new()
	tile.show_leader(caesar)
	var opened := []
	tile.leader_chosen.connect(func(leader: LeaderData) -> void: opened.append(leader))
	tile.pressed.emit()
	t.check(opened == [caesar], "and a tap asks for that leader")
	tile.free()


func _test_the_board(t) -> void:
	t.section("leaders table: recruited leaders on the board")
	var area: PlayerAreaView = AREA_SCENE.instantiate()
	_readier.make_ready(area)
	var snapshot := _snapshot([&"plato", &"caesar"], 0)
	area.show_seat(snapshot)
	var tiles := area.leader_tiles()
	t.check(tiles.size() == 2 and tiles[0].leader() == _leader(&"plato") and tiles[1].leader() == _leader(&"caesar"),
		"a tile for each, in the order recruited")
	t.check((area.get_node("%Leaders") as Control).visible, "in a row of their own")
	t.check(is_equal_approx(tiles[0].custom_minimum_size.y, PlayerAreaView.TABLE_TILE_HEIGHT),
		"as tall as the city's tiles")
	var opened := []
	area.leader_opened.connect(func(leader: LeaderData) -> void: opened.append(leader))
	tiles[1].pressed.emit()
	t.check(opened == [_leader(&"caesar")], "a tap asks for that leader")
	area.show_seat(_snapshot([], 0))
	t.check(area.leader_tiles().is_empty() and not (area.get_node("%Leaders") as Control).visible,
		"and a seat without leaders has no row, as before Leaders")
	area.free()


func _test_the_seat_view(t) -> void:
	t.section("leaders table: recruited and buried leaders in the seat view")
	var popup: SeatPopup = POPUP_SCENE.instantiate()
	_readier.make_ready(popup)
	popup.open(_snapshot([&"sappho", &"nero", &"hiram"], 2))
	var faces := popup.leader_faces()
	t.check(faces.size() == 3 and faces[2].icon == _leader(&"hiram").art, "each recruited leader as its art")
	var opened := []
	popup.leader_opened.connect(func(leader: LeaderData) -> void: opened.append(leader))
	faces[1].pressed.emit()
	t.check(opened == [_leader(&"nero")], "a tap asks for that leader")
	var buried: Label = popup.get_node("%Buried")
	t.check(buried.visible and buried.text == "2 leaders buried under Abu Simbel, face down",
		"and how many lie buried, never which: %s" % buried.text)
	t.check(SeatPopup.buried_text(1) == "1 leader buried under Abu Simbel, face down", "one, singular")
	popup.open(_snapshot([], 0))
	t.check(popup.leader_faces().is_empty() and not buried.visible
		and not (popup.get_node("%Leaders") as Control).visible, "a seat with none shows neither")
	popup.free()


func _test_the_large_view(t) -> void:
	t.section("leaders table: a leader's large view")
	var view: CardDetailView = DETAIL_SCENE.instantiate()
	_readier.make_ready(view)
	var plato := _leader(&"plato")
	view.show_leader(plato)
	t.check(view.leader() == plato and view.card() == null, "a leader on show, and no card")
	t.check((view.get_node("%Art") as TextureRect).texture == plato.art
		and (view.get_node("%Title") as Label).text == "Plato", "its face and its name")
	t.check((view.get_node("%Cost") as Label).text == "Cost: 4 coins", "its cost in coins")
	var effects: VBoxContainer = view.get_node("%Effects")
	t.check(effects.get_child_count() == 1
		and (effects.get_child(0) as Label).text == plato.effects[0].description, "what it does, in words")
	t.check(not (view.get_node("%Actions") as Control).visible, "and nothing to do with it: it is only looked at")
	var by_age := LeaderData.new()
	by_age.cost_by_age = true
	t.check(CardDetailView.leader_cost_text(by_age) == "Cost: 1 coin in Age I, 2 in Age II, 3 in Age III",
		"a leader marked A costs its age")
	t.check(CardDetailView.leader_cost_text(_leader(&"sappho")) == "Cost: 1 coin", "one coin, singular")
	view.show_card(load("res://Data/Cards/Age1/lumber_yard.tres"))
	t.check(view.leader() == null and (view.get_node("%Title") as Label).text == "Lumber Yard",
		"a card shown afterwards replaces the leader")
	view.free()


func _test_the_score(t) -> void:
	t.section("leaders table: the score screen's Leaders column")
	var titles := ScoreView.titles(true)
	t.check(titles.size() == ScoreView.COLUMN_TITLES.size() + 1 and titles[titles.size() - 2] == "Leaders"
		and titles[titles.size() - 1] == "Total", "Leaders, the rulebook's eighth line, before the total")
	t.check(ScoreView.titles(false) == ScoreView.COLUMN_TITLES, "a game without Leaders keeps its columns")
	var score := ScoreBreakdown.new()
	score.military = 3
	score.leaders = 7
	var with := ScoreView.row_values(score, true)
	t.check(with.size() == 9 and with[7] == 7 and with[8] == score.total() and score.total() == 10,
		"the leaders' points in their column, and in the total: %s" % [with])
	t.check(ScoreView.row_values(score).size() == 8, "and not without Leaders")
	t.check(DisplayNames.score_columns_text(score).ends_with("Leaders 7"),
		"the seat view's line names them: %s" % DisplayNames.score_columns_text(score))
	score.leaders = 0
	t.check(not DisplayNames.score_columns_text(score).contains("Leaders"), "and not when they score nothing")

	var view: ScoreView = SCORE_SCENE.instantiate()
	_readier.make_ready(view)
	var state := UiFixtures.finished_state(3, 7)
	var standings := Standings.of(state)
	view.open(standings, SeatSnapshot.of_all(state), 0, true)
	var grid: GridContainer = view.get_node("%Grid")
	t.check(grid.columns == ScoreView.COLUMN_TITLES.size() + 1, "the grid is one column wider")
	view.open(standings, SeatSnapshot.of_all(state), 0)
	t.check(grid.columns == ScoreView.COLUMN_TITLES.size(), "and as before without")
	view.free()


func _test_roma(t) -> void:
	t.section("leaders table: Roma produces nothing, and says what its board does")
	var night: WonderData = load("res://Data/Wonders/roma_b.tres")
	var words := WonderDetailView.produces_text(night)
	t.check(not words.contains("produces 1") and words.begins_with("The board produces nothing.")
		and words.contains("leaders cost you 2 coins less"), "Roma Night: %s" % words)
	var day: WonderData = load("res://Data/Wonders/roma_a.tres")
	t.check(WonderDetailView.produces_text(day) == "The board produces nothing, but you recruit every leader free.",
		"Roma Day: %s" % WonderDetailView.produces_text(day))
	var gizah: WonderData = load("res://Data/Wonders/gizah_a.tres")
	t.check(WonderDetailView.produces_text(gizah) == "The board produces 1 Stone each turn.",
		"a base board is as it was")


# --- helpers ------------------------------------------------------------------

func _snapshot(ids: Array, buried: int) -> SeatSnapshot:
	var snapshot := SeatSnapshot.of(UiFixtures.fresh_state(3), 0)
	snapshot.leaders.clear()
	for id: StringName in ids:
		snapshot.leaders.append(_leader(id))
	snapshot.buried_count = buried
	return snapshot


func _leader(id: StringName) -> LeaderData:
	for leader in _catalogue:
		if leader.id == id:
			return leader
	return null
