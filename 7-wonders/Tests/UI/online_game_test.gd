class_name OnlineGameTest
extends RefCounted

## Session ON5: `RemoteMatch`, the online screen, and a whole online game
## played through the real game screen -- over `LoopbackNet`, clients wired
## straight to a `Lobby`, so no port is ever opened.
##
## The whole-game test is the one that matters: the host plays by pressing
## the game screen's buttons, as on the PC or the tablet; a friend plays at
## the same table from their own `RemoteMatch`; an AI fills the third seat.
## Every age's end and the score must appear on the host's screen, and the
## lobby's game must end with them.

const GAME_SCENE := preload("res://Scenes/Game/game.tscn")
const ONLINE_SCENE := preload("res://Scenes/Main/online.tscn")
const Log := preload("res://Scripts/Autoload/logger.gd")
const LOG_DIR := "user://test_scratch/online_logs"

var _readier := UiReady.new()


func run(t) -> void:
	_test_the_remote_match_answers_from_its_view(t)
	_test_the_remote_match_hears_the_server(t)
	_test_the_status_line(t)
	_test_addresses(t)
	_test_the_lobby_screen(t)
	_test_a_whole_online_game_through_the_screen(t)
	_test_a_new_turn_closes_a_stale_card(t)
	_test_the_seats_are_named(t)


func _test_the_remote_match_answers_from_its_view(t) -> void:
	t.section("online: a RemoteMatch answers the screen's questions from its view")
	var net := LoopbackNet.new(Lobby.new(SeededRng.new(1)))
	var remote := _started_table(net, 60)
	var lobby_game := _only_game(net)
	var view := SeatView.of(lobby_game, 0)
	t.check(remote.phase() == Match.Phase.AWAITING_MOVE and remote.human_seat() == 0 and remote.player_count() == 3,
		"where the game is and whose seat")
	t.check(remote.snapshots().size() == 3 and remote.snapshots()[1].wonder == view.seats[1].wonder, "every board")
	t.check(remote.human_options().size() == view.options.size() and remote.human_options(1).is_empty(),
		"its own options, and none for another seat")
	var legal: Move = null
	for option in remote.human_options():
		if option.is_legal():
			legal = option
			break
	t.check(remote.ways_to_pay(legal).size() == lobby_game.ways_to_pay(legal, 0).size(), "the ways to pay one")
	t.check(remote.seed_value() == -1 and remote.state() == null and remote.decisions().is_empty(),
		"and nothing the server keeps to itself")
	t.check(remote.code() == remote.table_info()["code"] and TableProtocol.is_code(remote.code()), "its table's code")
	var host: LoopbackNet.Client = net.client(1)
	var report := remote.submit(legal)
	t.check(report.ok and report.events.is_empty(), "a move is sent, and answered later")
	var sent: Dictionary = JSON.parse_string(host.sent.back())
	t.check(sent["type"] == "move" and sent["card"] == String(legal.card.id) and sent["age"] == 1 and sent["turn"] == 1,
		"as a pick naming its card, age and turn")
	t.check(not remote.complete_dig(null).ok and not remote.act_for(0, Match.Proxy.TIMEOUT).ok,
		"no dig can be sent when none is owed, and only the server decides for a seat")


func _test_the_remote_match_hears_the_server(t) -> void:
	t.section("online: a RemoteMatch hears the server")
	var net := LoopbackNet.new(Lobby.new(SeededRng.new(1)))
	var remote := _started_table(net, 60)
	var reports: Array[TurnReport] = []
	var refusals: Array[String] = []
	var closings: Array[String] = []
	remote.updated.connect(func(report: TurnReport) -> void: reports.append(report))
	remote.refused.connect(func(why: String) -> void: refusals.append(why))
	remote.closed.connect(func(why: String) -> void: closings.append(why))
	t.check(remote.seconds_left(10.5) == 50, "60 seconds, counted down (%d)" % remote.seconds_left(10.5))
	t.check(remote.waiting_for() == 0, "while it still owes a pick, it waits for nobody")

	_pick_first(remote)
	remote.poll(1.0)
	t.check(reports.size() == 1 and reports[0].events.is_empty() and remote.waiting_for() == 1,
		"after its pick: a view with no events yet, waiting for 1 other")
	t.check(remote.seconds_left(1.0) == -1, "and no time shown, since it owes nothing")
	var guest: LoopbackNet.Client = net.client(2)
	var guest_view := _latest_view(guest)
	guest.send(Protocol.move_message(_first_legal(guest_view.options, guest_view.ways), guest_view))
	remote.poll(2.0)
	t.check(reports.size() == 2 and not reports[1].events.is_empty() and remote.turn() == 2,
		"the other's pick resolves the turn, and the report carries its events")
	remote.submit(Move.legal(load("res://Data/Cards/age3/palace.tres"), Enums.ActionType.DISCARD_FOR_COINS,
		CostPlan.no_cost()))
	remote.poll(3.0)
	t.check(refusals.size() == 1 and not refusals[0].is_empty(), "a pick the server refuses is heard: %s" % refusals)
	guest.close()
	net.client(1).close()
	remote.poll(4.0)
	t.check(closings.size() == 1 and remote.is_closed(), "and a lost connection closes it: %s" % closings)

	# A dig opens once. The game reaches a human dig (match_table_test's
	# path game); the view of it is sent twice, as it would be when the
	# table changes while the digger thinks.
	var game := Match.create_table(4, [0, 1, 2, 3], [1, 1, 1, 1], 3)
	var steps := 0
	while game.phase() != Match.Phase.AWAITING_DIG and steps < 400:
		steps += 1
		var owed := game.waiting_on()
		game.act_for(owed[owed.size() - 1], Match.Proxy.STAND_IN)
	var digger := game.pending_dig().seat if game.phase() == Match.Phase.AWAITING_DIG else 0
	var loop := LoopbackNet.new(Lobby.new(SeededRng.new(2)))
	var client: LoopbackNet.Client = loop.client(9)
	var watcher := RemoteMatch.joined(client, SeatView.of(game, digger), {}, -1, 0.0)
	var opened: Array[bool] = []
	watcher.updated.connect(func(report: TurnReport) -> void: opened.append(report.is_awaiting_dig))
	var text := Protocol.view_message(SeatView.of(game, digger), [] as Array[GameEvent])
	client.inbox = [Protocol.read_server(text), Protocol.read_server(text)] as Array[Protocol.Received]
	watcher.poll(0.0)
	t.check(game.phase() == Match.Phase.AWAITING_DIG and opened == [false, false],
		"a view of a dig already on screen does not open it again: %s" % [opened])
	var before := RemoteMatch.joined(loop.client(8), SeatView.of(Match.create_table(4, [0, 1, 2, 3],
		[1, 1, 1, 1], 3), digger), {}, -1, 0.0)
	var fresh: Array[bool] = []
	before.updated.connect(func(report: TurnReport) -> void: fresh.append(report.is_awaiting_dig))
	loop.client(8).inbox = [Protocol.read_server(text)] as Array[Protocol.Received]
	before.poll(0.0)
	t.check(fresh == [true], "but the first view of it does: %s" % [fresh])

	# The address and name are remembered.
	var path := "user://test_scratch/online_settings.cfg"
	var settings := Settings.new()
	settings.online_address = "192.168.1.5:7777"
	settings.player_name = "Hieu"
	settings.save_to(path)
	var back := Settings.load_from(path)
	t.check(back.online_address == "192.168.1.5:7777" and back.player_name == "Hieu",
		"the server's address and the name are remembered")


func _test_the_status_line(t) -> void:
	t.section("online: the status line adds the clock and whom the table waits for")
	t.check(GameController.online_status(42, 0, false) == " -- 0:42 left", "seconds left")
	t.check(GameController.online_status(-1, 2, false) == " -- waiting for 2 players", "waiting, no limit")
	t.check(GameController.online_status(-1, 1, false) == " -- waiting for 1 player", "one player")
	t.check(GameController.online_status(75, 0, false) == " -- 1:15 left", "minutes and seconds")
	t.check(GameController.online_status(10, 1, true) == " -- disconnected", "and a lost connection")
	t.check(GameController.sentence("that is not your card") == "That is not your card", "reasons made sentences")


func _test_addresses(t) -> void:
	t.section("online: what may be typed as the server's address")

	var cases := {"192.168.1.5": "ws://192.168.1.5:7777", "192.168.1.5:24500": "ws://192.168.1.5:24500",
		" myhost.playit.gg:1234 ": "ws://myhost.playit.gg:1234", "ws://10.0.0.2:7777": "ws://10.0.0.2:7777",
		"": "", "a b": "", "host:99999": "", "host:port": "", ":7777": "", "http://host": "", "host/x": ""}
	var wrong := PackedStringArray()
	for typed: String in cases:
		var url := ServerAddress.url_for(typed)
		if url != cases[typed]:
			wrong.append("'%s' -> '%s'" % [typed, url])
	t.check(wrong.is_empty(), "%d addresses read as expected: %s" % [cases.size(), ", ".join(wrong)])


func _test_the_lobby_screen(t) -> void:
	t.section("online: the lobby screen, driven by the server's messages")
	var screen: OnlineScreen = ONLINE_SCENE.instantiate()
	_readier.make_ready(screen)
	t.check(screen.stage() == 0 and screen.get_node("%ConnectBox").visible, "it opens on the connect box")
	screen.get_node("%Address").text = "not an address"
	screen.get_node("%Connect").pressed.emit()
	t.check(screen.get_node("%Message").text.contains("not a server address") and screen.stage() == 0,
		"a bad address is refused before any connection")
	var table := Table.create("KPRT", 1, "Hieu", 4, 60, ["open", "HARD", "open"])
	screen.take(_received(TableProtocol.table_message(table.info_for(0))), 0.0)
	var seats: VBoxContainer = screen.get_node("%Seats")
	_readier.make_ready(screen)
	t.check(screen.get_node("%LobbyBox").visible and seats.get_child_count() == 4, "the lobby shows every seat")
	t.check(screen.get_node("%Title").text == "Table KPRT" and screen.get_node("%TableCode").text.contains("KPRT"),
		"and the code to tell friends")
	var start: Button = screen.get_node("%Start")
	t.check(start.visible and start.disabled, "the host sees Start, not yet pressable with a seat open")
	var choice := seats.get_child(1).get_child(1) as OptionButton
	t.check(choice != null, "the host chooses for each seat that is not a person")
	if choice != null:
		choice.item_selected.emit(3)
		t.check(screen.last_sent == TableProtocol.seat_message(1, "HARD"), "a choice sends the seat change")
	table.join(2, "Lan")
	table.set_seat(1, 3, "EASY")
	screen.take(_received(TableProtocol.table_message(table.info_for(0))), 0.0)
	t.check(not start.disabled, "every seat taken, Start can be pressed")
	_readier.make_ready(screen)
	var lan := seats.get_child(1).get_child(1)
	t.check(lan is Label and (lan as Label).text == "Lan", "a person's seat is their name, never a choice")
	screen.take(_received(TableProtocol.table_message(table.info_for(1))), 0.0)
	_readier.make_ready(screen)
	t.check(not start.visible and (seats.get_child(1).get_child(1) as Label).text.contains("(you)"),
		"a guest sees no Start, and their own seat marked")
	screen.take(_received(Protocol.refusal_message("only the host starts the game")), 0.0)
	t.check(screen.get_node("%Message").text == "Only the host starts the game.", "a refusal is said")
	screen.take(_received(TableProtocol.closed_message("the host left, so the table closed")), 0.0)
	t.check(screen.stage() == 2 and screen.get_node("%Message").text.begins_with("The host left"),
		"a closed table goes back to choosing one")
	screen.free()


func _test_a_whole_online_game_through_the_screen(t) -> void:
	t.section("online: a whole game at an online table, played through the game screen")
	Log.open_session(LOG_DIR)
	var net := LoopbackNet.new(Lobby.new(SeededRng.new(7)))
	var remote := _started_table(net, 60, Time.get_ticks_msec() / 1000.0)
	Settings.current().online_table = remote.code()
	var screen: GameController = GAME_SCENE.instantiate()
	screen.join_online(remote)
	_readier.make_ready(screen)
	var status: Label = screen.get_node("%Status")
	t.check(status.text.contains("left"), "the clock is on the status line: %s" % status.text)
	var guest: LoopbackNet.Client = net.client(2)
	var saw_waiting := false
	var age_ends := 0
	var presses := 0
	while presses < 400 and not (screen.get_node("%Score") as Control).visible:
		presses += 1
		screen._process(0.0)
		var age_end: AgeEndView = screen.get_node("%AgeEnd")
		if age_end.visible:
			age_ends += 1
			_press(age_end.get_node("%Continue"))
			continue
		var notice: NoticeView = screen.get_node("%Notice")
		if notice.visible:
			_press(notice.get_node("%Ok"))
			continue
		if remote.waiting_on().has(remote.human_seat()):
			if not _answer(screen):
				break
			screen._process(0.0)
			saw_waiting = saw_waiting or status.text.contains("waiting for 1 player")
			continue
		# The host has decided: the friend plays from their own view.
		var view := _latest_view(guest)
		if view != null and view.waiting_on.has(view.seat):
			guest.send(_pick_message(view))
	var finished := _only_game(net).phase() == Match.Phase.FINISHED
	t.check(finished, "the table's game ends (%d steps)" % presses)
	t.check(age_ends == 3, "each age's end was shown on the host's screen (%d)" % age_ends)
	t.check((screen.get_node("%Score") as Control).visible and status.text == "Game over", "then the score")
	t.check(saw_waiting, "and after picking, the host was told whom the table waited for")
	t.check(Settings.current().online_table == "" and Settings.load_from(Settings.file()).online_table == "",
		"and nothing is left to rejoin: the remembered table is cleared (ON6)")
	screen.free()


func _test_a_new_turn_closes_a_stale_card(t) -> void:
	t.section("online: a card left open when the turn moves on is closed")
	var net := LoopbackNet.new(Lobby.new(SeededRng.new(4)))
	var remote := _started_table(net, 60)
	var screen: GameController = GAME_SCENE.instantiate()
	screen.join_online(remote)
	_readier.make_ready(screen)
	var table: TableView = screen.get_node("%Table")
	_readier.make_ready(table)
	var cards := table.hand().get_node("%Cards")
	(cards.get_child(0) as CardView).pressed.emit()
	t.check(table.detail().is_open(), "the host opens a card's large view")
	var guest: LoopbackNet.Client = net.client(2)
	var view := _latest_view(guest)
	guest.send(Protocol.move_message(_first_legal(view.options, view.ways), view))
	screen._process(0.0)
	t.check(table.detail().is_open(), "another player's pick, same turn: it stays open")
	# The host thinks too long: at 60 s the timer sells their card.
	net.deliver((net._lobby as Lobby).tick(61.0))
	screen._process(0.0)
	t.check(remote.turn() == 2 and not table.detail().is_open(),
		"the timer plays the host's turn, and the card they no longer hold is closed")
	screen.free()


# --- helpers ---------------------------------------------------------------

## A 3-seat table on `net`: client 1 hosts at seat 0, client 2 joins at seat
## 1, an Easy AI at seat 2; started, and client 1's game handed over.
func _started_table(net: LoopbackNet, timer: int, now := 0.0) -> RemoteMatch:
	var host: LoopbackNet.Client = net.client(1)
	var guest: LoopbackNet.Client = net.client(2)
	host.send(TableProtocol.create_message("Hieu", 3, timer, ["open", "EASY"] as Array[String]))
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
	return RemoteMatch.joined(host, first.view, table, first.seconds_left, now)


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
var _last_views := {}
func _latest_view(client: LoopbackNet.Client) -> SeatView:
	for received in client.poll():
		if received.type == Protocol.TYPE_VIEW:
			_last_views[client] = received.view
	return _last_views.get(client)


func _first_legal(options: Array[Move], ways: Array) -> Move:
	for index in options.size():
		if options[index].is_legal():
			return ways[index][0]
	return null


func _pick_first(remote: RemoteMatch) -> void:
	for option in remote.human_options():
		if option.is_legal():
			remote.submit(remote.ways_to_pay(option)[0])
			return


func _pick_message(view: SeatView) -> String:
	match view.phase:
		Match.Phase.AWAITING_DIG:
			return Protocol.dig_message(null, view)
		Match.Phase.AWAITING_SEVENTH:
			return Protocol.seventh_message(view.seventh_card, null, view)
	return Protocol.move_message(_first_legal(view.options, view.ways), view)


func _received(text: String) -> Protocol.Received:
	return Protocol.read_server(text)


## One answer pressed into the screen, as a person would: a prompt through
## its own buttons, otherwise a card and a live action in the hand.
func _answer(screen: GameController) -> bool:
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


func _test_the_seats_are_named(t) -> void:
	t.section("online: every seat goes by its player's name, an AI by its level")
	var net := LoopbackNet.new(Lobby.new(SeededRng.new(5)))
	var remote := _started_table(net, 0)
	t.check(_names(remote) == ["Hieu", "Lan", "Easy AI"], "as the table joined: %s" % [_names(remote)])
	_pick_first(remote)
	var guest: LoopbackNet.Client = net.client(2)
	var guest_view := _latest_view(guest)
	guest.send(Protocol.move_message(_first_legal(guest_view.options, guest_view.ways), guest_view))
	remote.poll(1.0)
	t.check(remote.turn() == 2, "a pick moved the table on (the next check is not vacuous)")
	t.check(_names(remote) == ["Hieu", "Lan", "Easy AI"], "and still after a new view: %s" % [_names(remote)])
	var renamed := remote.table_info()
	renamed["seats"][1]["name"] = "Lan B"
	net.client(1).inbox.append(Protocol.read_server(TableProtocol.table_message(renamed)))
	remote.poll(2.0)
	t.check(_names(remote) == ["Hieu", "Lan B", "Easy AI"], "a table message alone renames the seats: %s" % [_names(remote)])
	var easy := AiPlayer.Difficulty.EASY
	var alone := Match.create(3, 0, [easy, easy, easy], 1)
	t.check(_names(alone) == ["", "", ""], "single-player seats have no names: %s" % [_names(alone)])


func _names(game: Match) -> Array:
	return game.snapshots().map(func(seat: SeatSnapshot) -> String: return seat.player_name)
