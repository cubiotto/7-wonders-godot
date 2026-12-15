class_name GameControllerTest
extends RefCounted

## `GameController` -- the game screen, played through its own controls.
##
## Whole games are played here the way a person plays them: a card in the
## hand, then an action in its large view; the seventh-card and dig prompts answered
## through their own buttons; every age's end dismissed with Continue; the
## score read at the end. Everything between a press and the redrawn table --
## the submit, every AI seat, the digs, the ages -- runs for real.
##
## What headless cannot show is the layout, and the one defect only a real
## tree shows (a button freed while it was still emitting); both were checked
## by playing whole games headless in a real tree, and are written up in
## docs/15.

const Log := preload("res://Scripts/Autoload/logger.gd")
const GAME_SCENE := preload("res://Scenes/Game/game.tscn")
const LOG_DIR := "user://test_logs_game"
const MEDIUM := AiPlayer.Difficulty.MEDIUM

## From match_test: [count, seed, human] games in which a Medium human is
## offered a dig, and reaches Babylon Night's seventh card.
const DIG_CASE: Array = [4, 3, 2]
const SEVENTH_CASE: Array = [7, 2, 2]

var _readier := UiReady.new()


func run(t) -> void:
	var echo_before: bool = Log.is_echoing()
	Log.set_echo(false)
	Log.open_session(LOG_DIR)

	_test_texts(t)
	_test_it_starts_the_game_it_is_given(t)
	_test_a_whole_game_through_the_screen(t)
	_test_the_dig_is_asked(t)
	_test_the_seventh_card_is_asked(t)
	_test_olympia_night_is_told(t)

	Log.close_session()
	_erase(LOG_DIR)
	Log.set_echo(echo_before)


func _test_texts(t) -> void:
	t.section("game screen: the words it shows")

	t.check(GameController.status_text(1, 1) == "Age I, turn 1 of 6", "Age I")
	t.check(GameController.status_text(2, 3) == "Age II, turn 3 of 6", "Age II")
	t.check(GameController.status_text(3, 6) == "Age III, turn 6 of 6", "Age III")


func _test_it_starts_the_game_it_is_given(t) -> void:
	t.section("game screen: it starts the game it was configured with")

	var screen := _screen([5, 12, 0])
	var game := screen.game()
	t.check(game != null, "a game was started")
	t.check(game.player_count() == 5 and game.seed_value() == 12, "the one asked for")
	t.check(screen.get_node("%Status").text == "Age I, turn 1 of 6", "the status reads Age I")
	var table: TableView = screen.get_node("%Table")
	t.check(table.own_seat() == game.human_seat(), "the table is drawn from the human's seat")
	t.check(table.hand().options().size() == game.human_options().size(),
		"and the hand holds the human's options")
	var nothing_on_top := true
	for overlay: String in ["%SeventhPrompt", "%DigPrompt", "%AgeEnd", "%Score"]:
		nothing_on_top = nothing_on_top and not (screen.get_node(overlay) as Control).visible
	t.check(nothing_on_top, "and nothing is on top of it")
	t.check(_log().contains("seed 12"), "the seed is logged, so the game can be replayed")
	screen.free()


func _test_a_whole_game_through_the_screen(t) -> void:
	t.section("game screen: a whole game, played by pressing its buttons")

	var screen := _screen([3, 5, 0])
	var age_ends := 0
	var age_end_titles := PackedStringArray()
	var rows_right := true
	var presses := 0
	var scores_too_soon := false
	while presses < 60 and not (screen.get_node("%Score") as Control).visible:
		presses += 1
		var age_end: AgeEndView = screen.get_node("%AgeEnd")
		if age_end.visible:
			age_ends += 1
			scores_too_soon = scores_too_soon or (screen.get_node("%ScoresButton") as Button).visible
			age_end_titles.append(age_end.get_node("%Title").text)
			var grid: GridContainer = age_end.get_node("%Grid")
			rows_right = rows_right and _data_rows(grid, AgeEndView.COLUMN_TITLES.size()) == 3
			_press(age_end.get_node("%Continue"))
			continue
		if not _answer_whatever_is_asked(screen):
			break

	t.check(screen.game().phase() == Match.Phase.FINISHED, "the game ends")
	t.check(age_ends == 3, "each age's end was shown once (%d)" % age_ends)
	t.check(age_end_titles == PackedStringArray(["End of Age I", "End of Age II", "End of Age III"]),
		"in order")
	t.check(rows_right, "each with a row for every seat")
	var score: ScoreView = screen.get_node("%Score")
	t.check(score.visible, "then the score")
	var grid: GridContainer = score.get_node("%Grid")
	t.check(_data_rows(grid, ScoreView.COLUMN_TITLES.size()) == 3, "with a row for every seat")
	t.check(not score.get_node("%Headline").text.is_empty(), "and a headline")
	t.check(screen.get_node("%Status").text == "Game over", "and the status says so")
	t.check(not (screen.get_node("%Table") as TableView).detail().is_open(),
		"every card opened to play it closed as it was played")

	# Looking at the finished table (2026-10-26).
	var scores_button: Button = screen.get_node("%ScoresButton")
	t.check(not scores_too_soon, "nor while an age's end is shown, the last one too")
	t.check(not scores_button.visible, "no Scores button while the score is up")
	_press(score.get_node("%ViewTable"))
	t.check(not score.visible and scores_button.visible,
		"Look at the table puts the score away, and Scores is offered")
	var table: TableView = screen.get_node("%Table")
	_readier.make_ready(table)
	var own: PlayerAreaView = table.get_node("%Own")
	(own.get_node("%Board").get_node("%Tap") as Button).pressed.emit()
	var final_total := -1
	for ranked: ScoreBreakdown in screen.game().standings().ranked:
		if ranked.seat == screen.game().human_seat():
			final_total = ranked.total()
	t.check(table.seat_view().is_open() and table.seat_view().snapshot().points() == final_total,
		"a board opens its seat view, its points the final score (%d)" % final_total)
	table.seat_view().close()
	_press(scores_button)
	t.check(score.visible and not scores_button.visible and _data_rows(grid, ScoreView.COLUMN_TITLES.size()) == 3,
		"Scores brings the score back, whole")

	var log_text := _log()
	t.check(log_text.contains("event: "), "every event was logged")
	t.check(log_text.contains("game: age 3 ended") and log_text.contains("game: finished"),
		"and the ages and the end")
	screen.free()


func _test_the_dig_is_asked(t) -> void:
	t.section("game screen: Halicarnassus' dig is asked, and answered through the prompt")

	var screen := _screen(DIG_CASE)
	var game := screen.game()
	var driver := _driver(DIG_CASE)
	var dig: DigPromptView = screen.get_node("%DigPrompt")
	var steps := 0
	while not dig.visible and game.phase() != Match.Phase.FINISHED and steps < 40:
		steps += 1
		_drive_one(screen, driver)
	t.check(dig.visible, "the dig prompt opened")
	if not dig.visible:
		screen.free()
		return
	t.check(game.phase() == Match.Phase.AWAITING_DIG, "because the game is waiting on it")
	t.check(dig.options() == game.pending_dig().options, "offering exactly what Core offers")
	t.check((screen.get_node("%Table") as TableView).hand().options().is_empty(),
		"and the hand has nothing to pick meanwhile")
	t.check(screen.get_node("%Status").text.ends_with("Halicarnassus digs"), "the status says why")

	var city_before := game.state().seat_at(game.human_seat()).city.size()
	var build: Button = dig.get_node("%Build")
	t.check(build.disabled, "Build waits for a card to be picked")
	dig.select(0)
	var picked := dig.selected_card()
	t.check(not build.disabled, "and is live once one is")
	_press(build)
	t.check(not dig.visible, "answering closes the prompt")
	t.check(game.phase() != Match.Phase.AWAITING_DIG, "the game moves on")
	t.check(game.state().seat_at(game.human_seat()).city.structures.has(picked),
		"and the card picked is in the human's city")
	t.check(game.state().seat_at(game.human_seat()).city.size() == city_before + 1, "once")
	screen.free()


func _test_olympia_night_is_told(t) -> void:
	t.section("game screen: Olympia Night's free turn is told, once")

	var case := _olympia_night_case()
	t.check(not case.is_empty(), "a table with the human at Olympia Night was found")
	if case.is_empty():
		return
	var screen := _screen(case)
	var game := screen.game()
	var notice: NoticeView = screen.get_node("%Notice")
	t.check(not notice.visible, "no notice before the stage is built")
	# Stage 1 put up directly, then the screen redrawn as after any turn.
	game.state().seat_at(game.human_seat()).wonder.build_next()
	game.state().age = 2
	screen._refresh()
	t.check(notice.visible, "turn 1 of Age II opens it")
	t.check(notice.text() == game.free_build_notice(), "with the match's words")
	_press(notice.get_node("%Ok"))
	t.check(not notice.visible, "OK dismisses it")
	screen._refresh()
	t.check(not notice.visible, "and a redraw on the same turn does not bring it back")
	screen.free()


## [count, seed, human] with the human at Olympia Night.
func _olympia_night_case() -> Array:
	for seed_value in range(1, 120):
		var boards := Match.wonders_for(4, seed_value)
		for seat in 4:
			if boards[seat].id == &"olympia_b":
				return [4, seed_value, seat]
	return []


func _test_the_seventh_card_is_asked(t) -> void:
	t.section("game screen: Babylon Night's seventh card is asked, and played through the prompt")

	var screen := _screen(SEVENTH_CASE)
	var game := screen.game()
	var driver := _driver(SEVENTH_CASE)
	var seventh: SeventhPromptView = screen.get_node("%SeventhPrompt")
	var steps := 0
	while not seventh.visible and game.phase() != Match.Phase.FINISHED and steps < 40:
		steps += 1
		_drive_one(screen, driver)
	t.check(seventh.visible, "the seventh-card prompt opened")
	if not seventh.visible:
		screen.free()
		return
	t.check(game.phase() == Match.Phase.AWAITING_SEVENTH, "because the game is waiting on it")
	t.check(seventh.options().size() == MoveValidator.ALL_ACTIONS.size(),
		"offering every action for the card")
	t.check(screen.get_node("%Status").text.ends_with("Babylon's seventh card"), "the status says why")

	var card := game.seventh_card()
	var detail: CardDetailView = seventh.get_node("%Detail")
	t.check(detail.card() == card, "showing the card -- there is only one")
	# The discard, always legal, so the result is known: three more coins.
	var discard_button: Button = detail.get_node("%Actions").get_child(2)
	t.check(not discard_button.disabled, "selling it is always on offer")
	_press(discard_button)
	t.check(not seventh.visible, "answering closes the prompt")
	t.check(game.phase() != Match.Phase.AWAITING_SEVENTH, "the game moves on")
	# Sold and dropped both end in the discard pile, so the pile cannot tell
	# them apart. The event can: a sale pays three coins, the age's leftover
	# nothing -- and the controller logs every event Core reports.
	var sold := GameEvent.card_discarded(game.human_seat(), card, Enums.DISCARD_COIN_REWARD)
	var dropped := GameEvent.card_discarded(game.human_seat(), card, 0)
	t.check(_log().contains("event: " + sold.describe()), "the seventh card was sold for its coins")
	t.check(not _log().contains("event: " + dropped.describe()), "not dropped as the leftover")
	screen.free()


# --- helpers ------------------------------------------------------------------

## A new game screen, and a new log session for it, so what a test reads back
## from the log is only its own game's.
func _screen(case: Array) -> GameController:
	Log.open_session(LOG_DIR)
	var setup := MatchSetup.new()
	setup.player_count = case[0]
	setup.seed_value = case[1]
	setup.human_seat = case[2]
	setup.difficulty = MEDIUM
	var screen: GameController = GAME_SCENE.instantiate()
	screen.configure(setup)
	_readier.make_ready(screen)
	return screen


func _driver(case: Array) -> AiPlayer:
	return AiPlayer.new(AiWeights.default(), MEDIUM, SeededRng.new(int(case[1]) * 1000 + int(case[2])))


## One press of whatever the screen is waiting for, the way a person would:
## an age's end is dismissed, a prompt is answered through its own buttons,
## otherwise a card and a live action in the hand.
func _answer_whatever_is_asked(screen: GameController) -> bool:
	var notice: NoticeView = screen.get_node("%Notice")
	if notice.visible:
		_press(notice.get_node("%Ok"))
		return true
	var dig: DigPromptView = screen.get_node("%DigPrompt")
	if dig.visible:
		_press(dig.get_node("%Decline"))
		return true
	# Over the seventh-card prompt when it opens from there, so asked first.
	var trade: TradePromptView = screen.get_node("%TradePrompt")
	if trade.visible:
		_press(trade.get_node("%Ways").get_child(0) as Button)
		return true
	var seventh: SeventhPromptView = screen.get_node("%SeventhPrompt")
	if seventh.visible:
		return _press_first_live(seventh.get_node("%Detail"))
	return _press_first_live_action(screen.get_node("%Table"))


## The human's move as `driver` would make it -- so a game known to reach a
## dig or a seventh card reaches it again here -- pressed into the screen.
## Ages' ends and notices are dismissed on the way.
func _drive_one(screen: GameController, driver: AiPlayer) -> void:
	var age_end: AgeEndView = screen.get_node("%AgeEnd")
	if age_end.visible:
		_press(age_end.get_node("%Continue"))
		return
	var notice: NoticeView = screen.get_node("%Notice")
	if notice.visible:
		_press(notice.get_node("%Ok"))
		return
	var game := screen.game()
	var hand := (screen.get_node("%Table") as TableView).hand()
	var move := driver.choose(game.state(), game.human_seat())
	hand.move_chosen.emit(move)
	# Both neighbours sell: pay as the driver's own plan does, so the game
	# stays the one the case was found in.
	var trade: TradePromptView = screen.get_node("%TradePrompt")
	if trade.visible:
		var ways := trade.ways()
		for index in ways.size():
			if ways[index].plan.same_payment(move.plan):
				_press(trade.get_node("%Ways").get_child(index) as Button)
				break


## A card in the hand tapped, the way a person taps it, and then the first
## live action in the large view that opens.
func _press_first_live_action(table: TableView) -> bool:
	_readier.make_ready(table)
	var cards := table.hand().get_node("%Cards")
	for index in cards.get_child_count():
		(cards.get_child(index) as CardView).pressed.emit()
		if _press_first_live(table.detail().get_node("%Card")):
			return true
	table.detail().close()
	return false


func _press_first_live(detail: CardDetailView) -> bool:
	for button: Node in detail.get_node("%Actions").get_children():
		# Under a button may sit a line saying whom it pays (PL2b).
		if button is Button and not (button as Button).disabled:
			_press(button as Button)
			return true
	return false


## Presses a button and readies whatever the press put on screen, as the tree
## would have. A prompt opened by the press draws its cards at once; the cards
## are only live once readied.
func _press(button: Button) -> void:
	button.pressed.emit()
	_readier.make_ready(button.owner if button.owner != null else button)


func _data_rows(grid: GridContainer, columns: int) -> int:
	return grid.get_child_count() / columns - 1


func _log() -> String:
	return FileAccess.get_file_as_string(Log.session_path())


func _erase(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for name: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(name))
	DirAccess.remove_absolute(dir)
