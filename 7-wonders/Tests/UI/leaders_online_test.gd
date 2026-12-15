class_name LeadersOnlineTest
extends RefCounted

## LD8c (docs/19): the Leaders expansion at an online table, over
## `LoopbackNet` as `OnlineGameTest` plays one. `RemoteMatch` answers the
## leader questions from its view and sends the picks; a whole Leaders game
## is played by pressing the host's game screen while a friend plays from
## their own view; and the online screen makes a table with Leaders.

const GAME_SCENE := preload("res://Scenes/Game/game.tscn")
const ONLINE_SCENE := preload("res://Scenes/Main/online.tscn")
const Log := preload("res://Scripts/Autoload/logger.gd")
const LOG_DIR := "user://test_scratch/online_logs"

var _readier := UiReady.new()
var _last_views := {}


func run(t) -> void:
	_test_the_remote_match_asks_from_its_view(t)
	_test_a_whole_online_leaders_game(t)
	_test_the_online_screen(t)


func _test_the_remote_match_asks_from_its_view(t) -> void:
	t.section("leaders online: the remote match asks the leader questions from its view")
	var net := LoopbackNet.new(Lobby.new(SeededRng.new(5)))
	var remote := _started_table(net)
	var game := _only_game(net)
	t.check(remote.leaders_on() and remote.phase() == Match.Phase.AWAITING_DRAFT, "a Leaders table starts drafting")
	t.check(remote.draft_hand() == game.draft_hand(0) and remote.draft_hand().size() == 4,
		"the host's draft hand is the server's")
	t.check(remote.leader_hand_of(1).is_empty() and remote.draft_hand(1).is_empty(),
		"and another seat's leaders are not known here")
	t.check(remote.state() == null, "nothing of the rules engine is used")
	var kept := remote.draft_hand()[0]
	t.check(remote.draft_pick(kept).ok and not remote.waiting_on().has(0),
		"a pick is sent, and the host is no longer waited on while it travels")
	t.check(not remote.recruit(LeaderMove.legal(kept, LeaderMove.Action.SELL)).ok and not remote.complete_burial(kept).ok
		and not remote.complete_extra_recruit(kept).ok,
		"a question not being asked is refused here, never sent")
	# The server takes the pick; the friend picks too, and the next round comes.
	remote.poll(0.0)
	t.check(not remote.waiting_on().has(0), "a view from before the friend picks does not ask again")
	var guest: LoopbackNet.Client = net.client(2)
	guest.send(_pick_from(_latest_view(guest)))
	remote.poll(0.0)
	t.check(remote.waiting_on().has(0) and remote.draft_hand().size() == 3 and game.leader_hand_of(0).has(kept),
		"the next round asks again, from three, and the server holds the leader kept")
	t.check(remote.leader_hand_of(0).size() == 1 and remote.leader_hand_of(0)[0] == kept and remote.leader_hand_of(1).is_empty(),
		"the host knows its own leader kept, and not the friend's")
	# A pick the server refuses -- a leader not in the hand -- is asked again.
	remote.draft_pick(kept)
	t.check(not remote.waiting_on().has(0), "a second pick is on its way")
	remote.poll(0.0)
	t.check(remote.waiting_on().has(0) and remote.phase() == Match.Phase.AWAITING_DRAFT,
		"refused, the question is asked again")


func _test_a_whole_online_leaders_game(t) -> void:
	t.section("leaders online: a whole Leaders game at an online table, through the game screen")
	Log.open_session(LOG_DIR)
	var net := LoopbackNet.new(Lobby.new(SeededRng.new(9)))
	var remote := _started_table(net)
	var screen: GameController = GAME_SCENE.instantiate()
	screen.join_online(remote)
	_readier.make_ready(screen)
	var prompt: LeaderPromptView = screen.get_node("%LeaderPrompt")
	t.check(prompt.is_open() and prompt.mode() == LeaderPromptView.Mode.DRAFT, "the host is asked to draft")
	var guest: LoopbackNet.Client = net.client(2)
	var modes := {}
	var reopened_too_soon := false
	var extra_while_recruiting := false
	var presses := 0
	while presses < 600 and not (screen.get_node("%Score") as Control).visible:
		presses += 1
		screen._process(0.0)
		# The prompt asks only what the host owes now.
		reopened_too_soon = reopened_too_soon or (prompt.is_open() and not remote.waiting_on().has(remote.human_seat()))
		if remote.phase() == Match.Phase.AWAITING_RECRUIT and not remote.recruit_options().is_empty():
			extra_while_recruiting = extra_while_recruiting or not remote.extra_recruit_options().is_empty()
		var age_end: AgeEndView = screen.get_node("%AgeEnd")
		if age_end.visible:
			_press(age_end.get_node("%Continue"))
			continue
		var notice: NoticeView = screen.get_node("%Notice")
		if notice.visible:
			_press(notice.get_node("%Ok"))
			continue
		if remote.waiting_on().has(remote.human_seat()):
			if prompt.is_open():
				modes[prompt.mode()] = true
				if not _press_prompt(prompt):
					break
				# Until the server answers, the same question is not asked again.
				reopened_too_soon = reopened_too_soon or prompt.is_open()
				screen._process(0.0)
				continue
			if not _answer_table(screen):
				break
			screen._process(0.0)
			continue
		var view := _latest_view(guest)
		if view != null and view.waiting_on.has(view.seat):
			guest.send(_pick_from(view))
	t.check(_only_game(net).phase() == Match.Phase.FINISHED, "the table's game ends (%d steps)" % presses)
	t.check(modes.has(LeaderPromptView.Mode.DRAFT) and modes.has(LeaderPromptView.Mode.RECRUIT),
		"the host drafted and recruited through the prompt: %s" % [modes.keys()])
	t.check(not reopened_too_soon, "and no leader question was asked twice while its answer travelled")
	t.check(not extra_while_recruiting, "and Roma's extra recruit is never offered on a recruit turn")
	var score: ScoreView = screen.get_node("%Score")
	t.check(score.visible and (score.get_node("%Grid") as GridContainer).columns == ScoreView.titles(true).size(),
		"the score has its Leaders column online too")
	screen.free()


func _test_the_online_screen(t) -> void:
	t.section("leaders online: making a table with Leaders")
	var remembered := UiFixtures.fresh_settings()
	remembered.leaders = true
	remembered.player_name = "Hieu"
	var screen: OnlineScreen = ONLINE_SCENE.instantiate()
	_readier.make_ready(screen)
	var switch: CheckButton = screen.get_node("%Leaders")
	t.check(switch.button_pressed, "the switch starts as the last game made was")
	screen.get_node("%Create").pressed.emit()
	t.check(JSON.parse_string(screen.last_sent).get("leaders", false) == true, "on, the table asked for has Leaders")
	switch.button_pressed = false
	screen.get_node("%Create").pressed.emit()
	t.check(not JSON.parse_string(screen.last_sent).has("leaders"), "off, it has none")
	var table := Table.create("KPRT", 1, "Hieu", 3, 60, ["open", "EASY"], "", true)
	screen.take(Protocol.read_server(TableProtocol.table_message(table.info_for(0))), 0.0)
	t.check(screen.get_node("%TableCode").text.ends_with("With Leaders"),
		"and the lobby says so: %s" % screen.get_node("%TableCode").text)
	screen.free()


# --- helpers ------------------------------------------------------------------

## A 3-seat Leaders table: client 1 hosts at seat 0, client 2 joins at seat 1,
## an Easy AI at seat 2; started, and client 1's game handed over.
func _started_table(net: LoopbackNet) -> RemoteMatch:
	var host: LoopbackNet.Client = net.client(1)
	var guest: LoopbackNet.Client = net.client(2)
	host.send(TableProtocol.create_message("Hieu", 3, 60, ["open", "EASY"] as Array[String], "", true))
	var code: String = _latest_table(host)["code"]
	guest.send(TableProtocol.join_message(code, "Lan"))
	host.send(TableProtocol.start_message())
	var table := {}
	var first: Protocol.Received = null
	for received in host.poll():
		if received.type == TableProtocol.TYPE_TABLE:
			table = received.table
		elif received.type == Protocol.TYPE_VIEW and first == null:
			first = received
	return RemoteMatch.joined(host, first.view, table, first.seconds_left, 0.0)


func _only_game(net: LoopbackNet) -> Match:
	var lobby: Lobby = net._lobby
	for code: String in lobby._tables:
		return (lobby._tables[code] as Table).game()
	return null


func _latest_table(client: LoopbackNet.Client) -> Dictionary:
	var table := {}
	for received in client.inbox:
		if received.type == TableProtocol.TYPE_TABLE:
			table = received.table
	return table


## The newest view in `client`'s inbox, the inbox emptied; kept between calls.
func _latest_view(client: LoopbackNet.Client) -> SeatView:
	for received in client.poll():
		if received.type == Protocol.TYPE_VIEW:
			_last_views[client] = received.view
	return _last_views.get(client)


## The friend's pick, chosen from their own view as their device would.
func _pick_from(view: SeatView) -> String:
	match view.phase:
		Match.Phase.AWAITING_DRAFT:
			return LeaderProtocol.draft_message(view.draft_hand[0], view)
		Match.Phase.AWAITING_RECRUIT:
			for move in view.recruit_options:
				if move.is_legal():
					return LeaderProtocol.recruit_message(move, view)
		Match.Phase.AWAITING_EXTRA_RECRUIT:
			return LeaderProtocol.extra_recruit_message(null, view)
		Match.Phase.AWAITING_BURIAL:
			return LeaderProtocol.burial_message(view.seats[view.seat].leaders[0], view)
		Match.Phase.AWAITING_SEVENTH:
			return Protocol.seventh_message(view.seventh_card, null, view)
		Match.Phase.AWAITING_DIG:
			return Protocol.dig_message(null, view)
	for index in view.options.size():
		if view.options[index].is_legal():
			return Protocol.move_message(view.ways[index][0], view)
	return ""


## The prompt's first leader and its first live button.
func _press_prompt(prompt: LeaderPromptView) -> bool:
	prompt.select(0)
	for button in prompt.buttons():
		if not button.disabled:
			_press(button)
			return true
	return false


## Anything but the leader prompt: a prompt through its own buttons, otherwise
## a card and a live action in the hand.
func _answer_table(screen: GameController) -> bool:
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
	for index in cards.get_child_count():
		(cards.get_child(index) as CardView).pressed.emit()
		if _press_first_live(table.detail().get_node("%Card")):
			return true
	table.detail().close()
	return false


func _press_first_live(detail: CardDetailView) -> bool:
	for button: Node in detail.get_node("%Actions").get_children():
		if button is Button and not (button as Button).disabled:
			_press(button as Button)
			return true
	return false


func _press(button: Button) -> void:
	button.pressed.emit()
	_readier.make_ready(button.owner if button.owner != null else button)
