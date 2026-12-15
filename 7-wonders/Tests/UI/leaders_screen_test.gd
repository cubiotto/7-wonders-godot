class_name LeadersScreenTest
extends RefCounted

## LD8a (docs/19): the Leaders screens. The leader prompt on its own; a whole
## Leaders game played by pressing the game screen's buttons, the way a
## person would; and the new-game screen's Leaders switch.

const Log := preload("res://Scripts/Autoload/logger.gd")
const PROMPT_SCENE := preload("res://Scenes/UI/leader_prompt.tscn")
const GAME_SCENE := preload("res://Scenes/Game/game.tscn")
const NEW_GAME_SCENE := preload("res://Scenes/Main/new_game.tscn")
const LOG_DIR := "user://test_logs_leaders"

var _readier := UiReady.new()
var _catalogue: Array[LeaderData] = []


func run(t) -> void:
	_catalogue = LeaderDeal.load_standard()
	_test_the_prompt(t)
	_test_a_whole_game_through_the_screen(t)
	_test_the_new_game_switch(t)


func _test_the_prompt(t) -> void:
	t.section("leader prompt: the four questions")
	var prompt: LeaderPromptView = PROMPT_SCENE.instantiate()
	_readier.make_ready(prompt)
	var hand: Array[LeaderData] = [_leader(&"caesar"), _leader(&"plato"), _leader(&"sappho")]
	prompt.open(LeaderPromptView.Mode.DRAFT, hand)
	t.check(prompt.is_open() and prompt.get_node("%Cards").get_child_count() == 3, "a face for each leader")
	t.check(prompt.buttons().size() == 1 and prompt.buttons()[0].disabled, "nothing to keep until one is chosen")
	var kept := []
	prompt.leader_chosen.connect(func(leader: LeaderData) -> void: kept.append(leader))
	prompt.select(1)
	t.check(prompt.get_node("%Prompt").text.begins_with("Plato:"), "the chosen leader's effect is in words")
	var frames: Array = prompt.get_node("%Cards").get_children().map(
		func(face: Button) -> StringName: return face.theme_type_variation)
	t.check(frames == [CardView.VARIATION, CardView.PICKED_VARIATION, CardView.VARIATION],
		"and its face wears the picked frame, the others the plain one: %s" % [frames])
	# Online every other seat's pick redraws the screen, opening it again (2026-11-29).
	prompt.open(LeaderPromptView.Mode.DRAFT, hand)
	t.check(prompt.selected_leader() == _leader(&"plato") and prompt.get_node("%Prompt").text.begins_with("Plato:"),
		"opened again on the same question, Plato stays selected, his words still shown")
	var face := prompt.get_node("%Cards").get_child(1)
	prompt.open(LeaderPromptView.Mode.DRAFT, hand)
	t.check(prompt.get_node("%Cards").get_child(1) == face, "and nothing is rebuilt under a tap")
	var changed: Array[LeaderData] = [_leader(&"sappho"), _leader(&"plato")]
	prompt.open(LeaderPromptView.Mode.DRAFT, changed)
	t.check(prompt.selected_leader() == _leader(&"plato"), "a changed hand still holding Plato keeps him selected")
	prompt.open(LeaderPromptView.Mode.DRAFT, hand)
	prompt.close()
	prompt.open(LeaderPromptView.Mode.DRAFT, hand)
	t.check(prompt.selected_leader() == null, "closed and opened afresh, nothing is selected")
	prompt.select(1)
	_press(prompt.buttons()[0])
	t.check(kept == [_leader(&"plato")], "Keep Plato keeps Plato")

	var state := GameState.create(_wonders(), SeededRng.new(1), true)
	state.seat_at(0).leader_hand.assign([_leader(&"pericles")])
	state.seat_at(0).coins = 2
	state.begin_turn()
	var options: Array[LeaderMove] = []
	for action in [LeaderMove.Action.RECRUIT, LeaderMove.Action.BUILD_WONDER_STAGE, LeaderMove.Action.SELL]:
		options.append(RecruitResolver.check(state, 0, _leader(&"pericles"), action))
	var played := []
	prompt.recruit_chosen.connect(func(move: LeaderMove) -> void: played.append(move))
	prompt.open(LeaderPromptView.Mode.RECRUIT, [] as Array[LeaderData], options)
	var buttons := prompt.buttons()
	t.check(buttons.size() == 3, "one leader alone is chosen already, with its three actions")
	t.check(buttons[0].disabled and buttons[0].text.contains("Recruit (6 coins)") and buttons[0].text.contains("--"),
		"a recruit it cannot pay is disabled, with why: %s" % buttons[0].text)
	t.check(not buttons[2].disabled and buttons[2].text == "Sell for 3 coins", "selling is always there")
	_press(buttons[2])
	t.check(played.size() == 1 and played[0].action == LeaderMove.Action.SELL, "and pressing it sells")

	kept.clear()
	state.seat_at(0).leader_hand.assign([_leader(&"pericles"), _leader(&"sappho")])
	var extra: Array[LeaderMove] = []
	for leader in state.seat_at(0).leader_hand:
		extra.append(RecruitResolver.check(state, 0, leader, LeaderMove.Action.RECRUIT))
	prompt.open(LeaderPromptView.Mode.EXTRA, [] as Array[LeaderData], extra)
	t.check(prompt.leaders() == state.seat_at(0).leader_hand,
		"Roma's extra recruit offers the hand, read from its options")
	prompt.select(0)
	t.check(prompt.buttons()[1].disabled and prompt.buttons()[1].text.contains("--"),
		"a leader it cannot pay for cannot be recruited, and says why: %s" % prompt.buttons()[1].text)
	prompt.select(1)
	_press(prompt.buttons()[1])
	t.check(kept == [_leader(&"sappho")], "one it can pay for is: %s" % prompt.buttons()[1].text)
	kept.clear()
	_press(prompt.buttons()[0])
	t.check(kept == [null], "Recruit nobody declines Roma's extra recruit")
	prompt.open(LeaderPromptView.Mode.BURIAL, hand)
	prompt.select(0)
	_press(prompt.buttons()[0])
	t.check(kept.back() == _leader(&"caesar"), "Bury Caesar buries Caesar")


func _test_a_whole_game_through_the_screen(t) -> void:
	t.section("leaders screen: a whole Leaders game, played by pressing buttons")
	Log.open_session(LOG_DIR)
	var screen := _leaders_screen(4, 101)
	t.check(screen.game().leaders_on() and screen.game().phase() == Match.Phase.AWAITING_DRAFT,
		"a game set up with Leaders starts in the draft")
	var prompt: LeaderPromptView = screen.get_node("%LeaderPrompt")
	t.check(prompt.is_open() and prompt.mode() == LeaderPromptView.Mode.DRAFT, "and asks for a leader to keep")
	t.check(screen.get_node("%Status").text.begins_with("Choosing leaders"), "the status says so")
	# A look at the table mid-question, and back (2026-11-02).
	var choice_button: Button = screen.get_node("%LeaderChoiceButton")
	t.check(prompt.view_table_button().visible and not choice_button.visible,
		"a question offers a look at the table, with no way back needed yet")
	prompt.select(1)
	_press(prompt.view_table_button())
	t.check(not prompt.is_open() and choice_button.visible and screen.game().phase() == Match.Phase.AWAITING_DRAFT,
		"Look at the table puts the question away, the top bar offers it back, nothing chosen")
	screen.call(&"_refresh")
	t.check(not prompt.is_open() and choice_button.visible, "and a redraw leaves it away")
	_press(choice_button)
	t.check(prompt.is_open() and prompt.mode() == LeaderPromptView.Mode.DRAFT and prompt.selected_leader() == prompt.leaders()[1]
		and not choice_button.visible, "Back to leaders reopens the same question, the same leader selected")
	var modes := {}
	var presses := 0
	var looked := false
	var leaders_button: Button = screen.get_node("%LeadersButton")
	var hand_view: LeaderPromptView = screen.get_node("%LeaderHand")
	while presses < 200 and screen.game().phase() != Match.Phase.FINISHED:
		presses += 1
		# Once, on a card turn after the draft: a look at the leaders still held.
		if not looked and screen.game().phase() == Match.Phase.AWAITING_MOVE and not screen.get_node("%AgeEnd").visible:
			looked = true
			var held := screen.game().leader_hand_of(screen.game().human_seat())
			t.check(leaders_button.visible and leaders_button.text == "Leaders (%d)" % held.size() and not held.is_empty(),
				"between the questions, the top bar offers your leaders: %s" % leaders_button.text)
			_press(leaders_button)
			t.check(hand_view.is_open() and hand_view.mode() == LeaderPromptView.Mode.LOOK and hand_view.leaders() == held,
				"a tap shows the leaders you hold")
			t.check(hand_view.buttons().size() == 1 and hand_view.buttons()[0].text == "Close"
				and not hand_view.view_table_button().visible, "only to look at, over the table already")
			_press(hand_view.buttons()[0])
			t.check(not hand_view.is_open() and screen.game().phase() == Match.Phase.AWAITING_MOVE,
				"and Close puts it away, the game where it was")
		if not _answer(screen, modes):
			break
	t.check(looked, "a card turn came after the draft")
	t.check(not leaders_button.visible and not hand_view.is_open(), "the game over, the leaders button is gone")
	t.check(screen.game().phase() == Match.Phase.FINISHED, "the game ends (%d presses)" % presses)
	t.check(modes.has(LeaderPromptView.Mode.DRAFT) and modes.has(LeaderPromptView.Mode.RECRUIT),
		"the human drafted and recruited through the prompt: %s" % [modes.keys()])
	t.check(not prompt.is_open(), "and the prompt is closed at the end")
	var age_end: AgeEndView = screen.get_node("%AgeEnd")
	if age_end.visible:
		_press(age_end.get_node("%Continue"))
	var score: ScoreView = screen.get_node("%Score")
	t.check(score.visible and (score.get_node("%Grid") as GridContainer).columns == ScoreView.titles(true).size(),
		"the score has its Leaders column")
	# Play again keeps Leaders on (2026-11-01: it used to drop it).
	var next: Array[GameController] = []
	screen.replaced.connect(func(fresh: GameController) -> void: next.append(fresh))
	score.again_button().pressed.emit()
	if next.size() == 1:
		_readier.make_ready(next[0])
	t.check(next.size() == 1 and next[0].game().leaders_on() and next[0].game().phase() == Match.Phase.AWAITING_DRAFT,
		"Play again deals a new Leaders game, starting with the draft")
	for fresh in next:
		fresh.free()
	# The finished table, to look at: a recruited leader opens from its board.
	_press(score.get_node("%ViewTable"))
	var table: TableView = screen.get_node("%Table")
	_readier.make_ready(table)
	var own: PlayerAreaView = table.get_node("%Own")
	var tiles := own.leader_tiles()
	t.check(tiles.size() == screen.game().state().seat_at(screen.game().human_seat()).leaders.size() and not tiles.is_empty(),
		"your board shows a tile for each leader you recruited (%d)" % tiles.size())
	if not tiles.is_empty():
		tiles[0].pressed.emit()
		t.check(table.detail().leader() == tiles[0].leader(), "and a tap on one opens it large")

	# Seeds that seat the human at Roma Night and Abu Simbel Night, found by
	# scanning; building every stage it can reaches their questions.
	for case in [[12, LeaderPromptView.Mode.EXTRA, "Roma's extra recruit"],
			[24, LeaderPromptView.Mode.BURIAL, "Abu Simbel's burial"]]:
		var wonder_screen := _leaders_screen(3, case[0])
		var asked := {}
		presses = 0
		while presses < 200 and wonder_screen.game().phase() != Match.Phase.FINISHED:
			presses += 1
			if not _answer(wonder_screen, asked, true, case[1] == LeaderPromptView.Mode.EXTRA):
				break
		t.check(wonder_screen.game().phase() == Match.Phase.FINISHED and asked.has(case[1]),
			"%s is asked through the prompt, and the game ends: %s" % [case[2], asked.keys()])
		if case[1] == LeaderPromptView.Mode.EXTRA:
			t.check(asked.has(&"extra"), "Roma's extra leader was recruited at least once")
		if asked.has(&"extra"):
			var human := wonder_screen.game().human_seat()
			t.check(asked[&"extra"] in wonder_screen.game().state().seat_at(human).leaders,
				"and the leader chosen for it is recruited: %s" % asked[&"extra"].title)
		wonder_screen.free()
	screen.free()


func _leaders_screen(players: int, seed_value: int) -> GameController:
	var setup := MatchSetup.new()
	setup.player_count = players
	setup.seed_value = seed_value
	setup.difficulty = AiPlayer.Difficulty.MEDIUM
	setup.leaders = true
	var screen: GameController = GAME_SCENE.instantiate()
	screen.configure(setup)
	_readier.make_ready(screen)
	return screen


func _test_the_new_game_switch(t) -> void:
	t.section("leaders screen: the new-game switch")
	var screen: Control = NEW_GAME_SCENE.instantiate()
	_readier.make_ready(screen)
	var switch: CheckButton = screen.get_node("%Leaders")
	switch.button_pressed = true
	t.check((screen as Object).call("setup").leaders, "switched on, the game is set up with Leaders")
	switch.button_pressed = false
	t.check(not (screen as Object).call("setup").leaders, "switched off, without")
	screen.free()


# --- pressing -----------------------------------------------------------------

## One press of whatever the screen is waiting for. The leader prompt picks
## its first leader and its first live button. With `stages_first`, a wonder
## stage is built whenever one can be.
func _answer(screen: GameController, modes: Dictionary, stages_first := false, selling := false) -> bool:
	for name in ["%Notice", "%AgeEnd"]:
		var node: Control = screen.get_node(name)
		if node.visible:
			_press(node.get_node("%Ok" if name == "%Notice" else "%Continue"))
			return true
	var prompt: LeaderPromptView = screen.get_node("%LeaderPrompt")
	if prompt.is_open():
		modes[prompt.mode()] = true
		prompt.select(0)
		var buttons := prompt.buttons()
		# Building every stage, Roma recruits its extra leader rather than declining.
		# Roma keeps its coins for the extra recruit: it sells on recruit turns,
		# then recruits rather than declining.
		if selling and prompt.mode() in [LeaderPromptView.Mode.RECRUIT, LeaderPromptView.Mode.EXTRA]:
			buttons.reverse()
		for button in buttons:
			if not button.disabled:
				if prompt.mode() == LeaderPromptView.Mode.EXTRA and button.text.begins_with("Recruit ("):
					modes[&"extra"] = prompt.selected_leader()
				_press(button)
				return true
		return false
	var dig: DigPromptView = screen.get_node("%DigPrompt")
	if dig.visible:
		_press(dig.get_node("%Decline"))
		return true
	var trade: TradePromptView = screen.get_node("%TradePrompt")
	if trade.visible:
		_press(trade.get_node("%Ways").get_child(0) as Button)
		return true
	var seventh: SeventhPromptView = screen.get_node("%SeventhPrompt")
	if seventh.visible:
		return _press_first_live(seventh.get_node("%Detail"))
	var table: TableView = screen.get_node("%Table")
	_readier.make_ready(table)
	var cards := table.hand().get_node("%Cards")
	for pass_stage in ([true, false] if stages_first else [false]):
		for index in cards.get_child_count():
			(cards.get_child(index) as CardView).pressed.emit()
			if _press_first_live(table.detail().get_node("%Card"), "Wonder stage" if pass_stage else ""):
				return true
	table.detail().close()
	return false


func _press_first_live(detail: CardDetailView, text := "") -> bool:
	for button: Node in detail.get_node("%Actions").get_children():
		if button is Button and not (button as Button).disabled and (button as Button).text.begins_with(text):
			_press(button as Button)
			return true
	return false


## Presses a button and readies what the press put on screen, as the tree would.
func _press(button: Button) -> void:
	button.pressed.emit()
	_readier.make_ready(button.owner if button.owner != null else button)


func _leader(id: StringName) -> LeaderData:
	for leader in _catalogue:
		if leader.id == id:
			return leader
	return null


func _wonders() -> Array[WonderData]:
	var wonders: Array[WonderData] = []
	for id in ["gizah_a", "ephesos_a", "rhodos_a"]:
		wonders.append(load("res://Data/Wonders/%s.tres" % id))
	return wonders
