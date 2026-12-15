class_name AnimationTest
extends RefCounted

## PL4: what a turn animates (`AnimationPlan`, pure), where the table says
## things are (`TableView`'s lookups), and that out of a tree nothing is made
## -- which is how every other suite's game screens play whole games without
## waiting. Playing the animations is checked in a real tree.

const GAME_SCENE := preload("res://Scenes/Game/game.tscn")
const TABLE_SCENE := preload("res://Scenes/Game/table.tscn")
const Kind := AnimationPlan.Kind
const Speed := Settings.AnimationSpeed

var _readier := UiReady.new()


func run(t) -> void:
	_test_off_is_nothing(t)
	_test_your_moves(t)
	_test_opponents(t)
	_test_the_coins(t)
	_test_the_speeds(t)
	_test_the_age_end_rows(t)
	_test_a_real_turn(t)
	_test_the_landing(t)
	_test_the_table_lookups(t)
	_test_nothing_made_out_of_a_tree(t)
	_test_the_glow_is_the_themes(t)


func _test_off_is_nothing(t) -> void:
	t.section("animation: at Off nothing is planned")
	var events: Array[GameEvent] = [GameEvent.card_built(0, _card(&"altar")),
		GameEvent.card_built(1, _card(&"baths")), GameEvent.card_discarded(2, _card(&"well"), 3)]
	t.check(AnimationPlan.steps(events, 0, 3, 6, Speed.OFF).is_empty(), "no steps, whatever happened")
	t.check(AnimationPlan.row_delays(4, Speed.OFF).is_empty(), "and no age-end rows")
	t.check(AnimationPlan.scaled(0.5, Speed.OFF) == 0.0, "every length is nothing")


func _test_your_moves(t) -> void:
	t.section("animation: your card goes where it went")
	var altar := _card(&"altar")
	var built := AnimationPlan.steps([GameEvent.card_built(2, altar)] as Array[GameEvent], 2, 3, 3, Speed.NORMAL)
	t.check(built.size() == 1 and built[0].kind == Kind.FLY_TO_TILE and built[0].card == altar
			and built[0].seat == 2, "a card you build flies to its tile")
	t.check(built[0].delay == 0.0 and built[0].duration == AnimationPlan.FLIGHT, "at once, for half a second")
	var stage := AnimationPlan.steps([GameEvent.wonder_stage_built(2, altar, 2)] as Array[GameEvent], 2, 3, 3, Speed.NORMAL)
	t.check(stage.size() == 1 and stage[0].kind == Kind.FLY_TO_STAGE and stage[0].stage == 2
			and stage[0].card == altar, "a card under a wonder stage flies to that stage")
	var sold := AnimationPlan.steps([GameEvent.card_discarded(2, altar, 3)] as Array[GameEvent], 2, 3, 6, Speed.NORMAL)
	t.check(sold.size() == 2 and sold[0].kind == Kind.FLY_TO_COINS and sold[0].card == altar,
		"a card you sell flies to your coins")
	t.check(sold[1].kind == Kind.TICK_COINS and sold[1].delay == AnimationPlan.FLIGHT,
		"which tick as it arrives, not before")


func _test_opponents(t) -> void:
	t.section("animation: an opponent's new card glows")
	var baths := _card(&"baths")
	var plan := AnimationPlan.steps([GameEvent.card_built(1, baths), GameEvent.wonder_stage_built(3, baths, 1),
		GameEvent.card_discarded(4, baths, 3)] as Array[GameEvent], 0, 3, 3, Speed.NORMAL)
	t.check(plan.size() == 2, "a build and a stage, and nothing for a sale -- it leaves no mark")
	t.check(plan[0].kind == Kind.GLOW_CARD and plan[0].seat == 1 and plan[0].card == baths
			and plan[0].duration == AnimationPlan.GLOW, "their card glows for a second")
	t.check(plan[1].kind == Kind.GLOW_STAGE and plan[1].seat == 3 and plan[1].stage == 1, "and their stage")


func _test_the_coins(t) -> void:
	t.section("animation: your coins tick to what the table shows")
	var none := AnimationPlan.steps([] as Array[GameEvent], 0, 5, 5, Speed.NORMAL)
	t.check(none.is_empty(), "unchanged, no tick")
	var paid := AnimationPlan.steps([GameEvent.coins_paid(0, 1, 2)] as Array[GameEvent], 0, 5, 3, Speed.NORMAL)
	t.check(paid.size() == 1 and paid[0].kind == Kind.TICK_COINS and paid[0].from_value == 5
			and paid[0].to_value == 3 and paid[0].delay == 0.0, "down from 5 to 3, at once")
	var earned := AnimationPlan.steps([] as Array[GameEvent], 0, 3, 7, Speed.NORMAL)
	t.check(earned[0].from_value == 3 and earned[0].to_value == 7,
		"counted from the snapshots, so a neighbour buying from you ticks too")


func _test_the_speeds(t) -> void:
	t.section("animation: Fast is half as long")
	var events: Array[GameEvent] = [GameEvent.card_discarded(0, _card(&"altar"), 3), GameEvent.card_built(1, _card(&"baths"))]
	var fast := AnimationPlan.steps(events, 0, 3, 6, Speed.FAST)
	t.check(fast[0].duration == AnimationPlan.FLIGHT * 0.5 and fast[1].duration == AnimationPlan.GLOW * 0.5,
		"the flight and the glow")
	t.check(fast[2].delay == AnimationPlan.FLIGHT * 0.5 and fast[2].duration == AnimationPlan.TICK * 0.5,
		"and the tick, waiting for the faster flight")
	t.check(AnimationPlan.length_of(fast) == AnimationPlan.GLOW * 0.5, "the longest decides when it is over")
	var sale := AnimationPlan.steps([GameEvent.card_discarded(0, _card(&"altar"), 3)] as Array[GameEvent], 0, 3, 6, Speed.NORMAL)
	t.check(AnimationPlan.length_of(sale) == AnimationPlan.FLIGHT + AnimationPlan.TICK,
		"a sale lasts its flight and then its tick: a delay counts")
	t.check(AnimationPlan.length_of([] as Array[AnimationPlan.Step]) == 0.0, "nothing lasts no time")


func _test_the_age_end_rows(t) -> void:
	t.section("animation: the war tokens appear row by row")
	t.check(AnimationPlan.row_delays(3, Speed.NORMAL) == ([0.0, 0.15, 0.3] as Array[float]), "a row every 0.15s")
	t.check(AnimationPlan.row_delays(2, Speed.FAST) == ([0.0, 0.075] as Array[float]), "twice as fast at Fast")
	var view: AgeEndView = preload("res://Scenes/UI/age_end.tscn").instantiate()
	_readier.make_ready(view)
	var seats := SeatSnapshot.of_all(UiFixtures.fresh_state(4))
	view.open(1, [] as Array[GameEvent], seats, 0)
	var rows := view.result_rows()
	t.check(rows.size() == 4, "a row per seat, the header left alone")
	var cells: Array = rows[1]
	t.check(cells.size() == 3 and (cells[2] as Label).text == TokenRowView.token_text(0),
		"each its two results and its tokens, not the city's name")
	view.free()


func _test_a_real_turn(t) -> void:
	t.section("animation: a real turn's report plans one flight and a glow per other build")
	var game := Match.create(4, 0, [AiPlayer.Difficulty.MEDIUM, AiPlayer.Difficulty.MEDIUM,
		AiPlayer.Difficulty.MEDIUM, AiPlayer.Difficulty.MEDIUM], 11)
	var before := game.snapshots()[0].coins
	var move: Move = null
	for option: Move in game.human_options():
		if option.is_legal() and option.action == Enums.ActionType.BUILD_STRUCTURE:
			move = option
			break
	var report := game.submit(move)
	var after := game.snapshots()[0].coins
	var plan := AnimationPlan.steps(report.events, 0, before, after, Speed.NORMAL)
	var flights := plan.filter(func(s: AnimationPlan.Step) -> bool: return s.kind == Kind.FLY_TO_TILE)
	t.check(flights.size() == 1 and flights[0].card == move.card, "your card, the one you built")
	var others := 0
	for event: GameEvent in report.events:
		if event.seat != 0 and event.kind in [GameEvent.Kind.CARD_BUILT, GameEvent.Kind.WONDER_STAGE_BUILT]:
			others += 1
	var glows := plan.filter(func(s: AnimationPlan.Step) -> bool: return s.kind in [Kind.GLOW_CARD, Kind.GLOW_STAGE])
	t.check(glows.size() == others, "and a glow for each of the %d other builds" % others)
	t.check(plan.all(func(s: AnimationPlan.Step) -> bool: return s.seat == 0 or s.kind in [Kind.GLOW_CARD, Kind.GLOW_STAGE]),
		"nothing of an opponent's flies")


func _test_the_landing(t) -> void:
	t.section("animation: a card lands in its own shape, as tall as its target")
	var land := TableAnimator.landing(Vector2(172, 266), Rect2(100, 200, 121, 32))
	t.check(is_equal_approx(land.size.y, 32.0) and is_equal_approx(land.size.x, 172.0 * 32.0 / 266.0),
		"shrunk to the tile's height, not squashed to its width")
	t.check(land.get_center().is_equal_approx(Vector2(160.5, 216)), "on the tile's centre")
	t.check(TableAnimator.landing(Vector2.ZERO, Rect2(0, 0, 10, 10)).size == Vector2.ZERO, "no card, no size")
	t.check(TableAnimator.coin_change_text(3) == "+3" and TableAnimator.coin_change_text(-2) == "−2"
			and TableAnimator.coin_change_text(0).is_empty(), "coins floating up: +3, −2 with a true minus, nothing for none")


func _test_the_table_lookups(t) -> void:
	t.section("animation: the table says where each thing is")
	var table: TableView = TABLE_SCENE.instantiate()
	_readier.make_ready(table)
	var seats := SeatSnapshot.of_all(UiFixtures.finished_state(5, 7))
	table.show_table(seats, 0)
	_readier.make_ready(table)
	var own: PlayerAreaView = table.get_node("%Own")
	# Laid out by hand: out of a tree nothing sorts itself (docs/15).
	own.tiles().size = Vector2(900, 400)
	own.tiles().notification(Container.NOTIFICATION_SORT_CHILDREN)
	var card: CardData = own.tiles().cards()[0]
	var tile := table.tile_for(0, card)
	t.check(tile is CardTile and (tile as CardTile).card() == card, "your card's tile")
	var resource: CardData = null
	for seat_view: PlayerAreaView in table.find_children("*", "PlayerAreaView", true, false):
		if resource == null and not seat_view.resources().cards().is_empty():
			resource = seat_view.resources().cards()[0]
			t.check(table.tile_for(seat_view.snapshot().seat, resource) == seat_view.resources().tile_for(resource)
					and table.tile_for(seat_view.snapshot().seat, resource) != null, "a resource card's tile, in the row above the board")
	t.check(resource != null, "and there was a resource card to find")
	t.check(table.stage_marker(0, 1) == (own.get_node("%Board") as WonderBoardView).stage_marker(1),
		"your first stage's marker")
	var markers := own.get_node("%Board").get_node("%Stages")
	t.check(table.stage_marker(0, 2) == markers.get_child(1) and table.stage_marker(0, 0) == null
			and table.stage_marker(0, markers.get_child_count() + 1) == null, "the second stage's its own, and none past either end")
	t.check(table.coins_of(0) == own.get_node("%Coins"), "your coin count")
	t.check(table.own_snapshot() == seats[0], "and your seat as drawn")
	var strips := table.find_children("*", "PlayerStripView", true, false)
	var strip: PlayerStripView = strips[0]
	var strip_card: CardData = strip.snapshot().structures[0]
	t.check(table.tile_for(strip.seat(), strip_card) == strip and table.stage_marker(strip.seat(), 1) == strip,
		"a strip seat has no tiles or markers: the strip itself")
	t.check(table.coins_of(strip.seat()) == null, "and no coin count to tick")
	var elsewhere: CardData = null
	for other: CardData in own.tiles().cards():
		if not strip.snapshot().structures.has(other):
			elsewhere = other
	t.check(elsewhere != null and table.tile_for(strip.seat(), elsewhere) == null, "nor a card that strip's city does not hold")
	t.check(table.tile_for(0, _card(&"palace")) == null and table.tile_for(99, card) == null,
		"a card or a seat that is not there: nothing")

	own.tiles().size = Vector2(250, 32)
	own.tiles().notification(Container.NOTIFICATION_SORT_CHILDREN)
	var hidden := own.tiles().cards()[own.tiles().cards().size() - 1]
	t.check(own.tiles().is_folded() and table.tile_for(0, hidden) == own.tiles().fold_button(),
		"a folded card: the fold it hides behind")

	# A real hand, not the finished game's -- whose hands are empty, so a
	# lookup that found nothing would match them.
	var dealt := Match.create(5, 0, [AiPlayer.Difficulty.MEDIUM, AiPlayer.Difficulty.MEDIUM,
		AiPlayer.Difficulty.MEDIUM, AiPlayer.Difficulty.MEDIUM, AiPlayer.Difficulty.MEDIUM], 3)
	table.hand().show_options(dealt.human_options())
	_readier.make_ready(table)
	var hand := table.hand_card_rects()
	var held := table.hand().options().map(func(m: Move) -> StringName: return m.card.id)
	t.check(hand.size() == 7 and hand.size() == HandView.group_by_card(table.hand().options()).size()
			and hand.keys().all(func(id: StringName) -> bool: return held.has(id)),
		"and where each card of your hand is, by card")
	table.free()


func _test_nothing_made_out_of_a_tree(t) -> void:
	t.section("animation: out of a tree nothing is made, so no test waits")
	UiFixtures.fresh_settings()
	t.check(Settings.current().animation_speed == Speed.NORMAL, "at the default speed, Normal")
	var setup := MatchSetup.new()
	setup.player_count = 3
	setup.seed_value = 5
	var screen: GameController = GAME_SCENE.instantiate()
	screen.configure(setup)
	_readier.make_ready(screen)
	var animator: TableAnimator = screen.get_node("%Animator")
	t.check(animator.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the layer never takes a tap")
	var table: TableView = screen.get_node("%Table")
	var margins := screen.get_node("Margins") as Control
	t.check(animator.get_parent() == screen and animator.get_index() == margins.get_index() + 1
			and animator.get_index() < (screen.get_node("%SeventhPrompt") as Control).get_index(),
		"drawn over the table, under every prompt")
	var coins := screen.game().snapshots()[0].coins
	var move: Move = null
	for option: Move in screen.game().human_options():
		if option.is_legal() and option.action == Enums.ActionType.DISCARD_FOR_COINS:
			move = option
			break
	table.hand().move_chosen.emit(move)
	t.check(screen.game().decisions().size() == 1, "a turn played")
	t.check(animator.coins_before() == coins, "your coins caught before the turn")
	t.check(animator.get_child_count() == 0 and not animator.is_playing(), "and nothing made or playing")
	screen.free()


func _test_the_glow_is_the_themes(t) -> void:
	t.section("animation: the glow is a theme colour")
	var theme := load("res://Resources/Themes/parchment_gold.tres") as Theme
	t.check(theme.has_color(TableAnimator.GLOW_COLOR, TableAnimator.GLOW_TYPE),
		"`glow` on ArtButton, beside `dim`, in the theme")


func _card(id: StringName) -> CardData:
	for card: CardData in DeckBuilder.load_all_cards():
		if card.id == id:
			return card
	return null
