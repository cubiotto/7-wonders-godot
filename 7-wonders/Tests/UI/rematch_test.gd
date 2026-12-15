class_name RematchTest
extends RefCounted

## A quick rematch at the same table, and *Play again* alone (2026-10-26):
## `Table`'s votes and new game, `Lobby`'s routing, the message, the score
## screen's button and line, and both game screens -- online over
## `LoopbackNet`, so no port is opened.

const GAME_SCENE := preload("res://Scenes/Game/game.tscn")
const SCORE_SCENE := preload("res://Scenes/UI/score.tscn")
const HOST_KEY := "0123456789abcdef0123456789abcdef"
const GUEST_KEY := "fedcba9876543210fedcba9876543210"

var _readier := UiReady.new()


func run(t) -> void:
	_test_the_message(t)
	_test_everyone_asks_then_it_starts(t)
	_test_a_player_who_left_becomes_an_ai(t)
	_test_the_last_one_leaving_starts_it(t)
	_test_the_rematch_line(t)
	_test_the_score_screen_s_button(t)
	_test_play_again_alone(t)
	_test_a_rematch_through_the_screen(t)


func _test_the_message(t) -> void:
	t.section("rematch: the request, and the table saying who asked")

	var asked := TableProtocol.read_request(TableProtocol.rematch_message())
	t.check(asked.is_ok() and asked.type == TableProtocol.TYPE_REMATCH, "a rematch request is read")
	var extra := TableProtocol.read_request(JSON.stringify({"v": Protocol.VERSION, "type": "rematch", "seat": 1}))
	t.check(not extra.is_ok() and extra.reason.contains("no field seat"), "and nothing else may ride on it")

	var table := Table.create("KPRT", 11, "Hieu", 3, 60, ["open", "EASY"])
	table.join(12, "Lan")
	var info := table.info_for(0)
	var read := Protocol.read_server(TableProtocol.table_message(info))
	t.check(read.is_ok() and read.table["seats"][0]["rematch"] == false, "each seat says whether it asked")
	var old := info.duplicate(true)
	for seat: Dictionary in old["seats"]:
		seat.erase("rematch")
	var from_old := Protocol.read_server(TableProtocol.table_message(old))
	t.check(from_old.is_ok() and from_old.table["seats"][1]["rematch"] == false,
		"a 2.1 server's table, which does not say, reads as no one having asked")
	var bad := info.duplicate(true)
	bad["seats"][1]["rematch"] = "yes"
	t.check(not Protocol.read_server(TableProtocol.table_message(bad)).is_ok(), "a rematch that is not yes or no is refused")


func _test_everyone_asks_then_it_starts(t) -> void:
	t.section("rematch: it starts when everyone still at the table has asked")

	var lobby := Lobby.new(SeededRng.new(3))
	var code := _finished_table(lobby)
	var table := lobby.table(code)
	var finished := table.game()
	t.check(table.is_finished(), "the game is over")

	var first := lobby.receive(1, TableProtocol.rematch_message(), 0.0)
	t.check(table.game() == finished and not table.can_rematch(), "one asking is not enough")
	var seen := _table_from(first, 2)
	t.check(not seen.is_empty() and seen["seats"][0]["rematch"] == true and seen["seats"][1]["rematch"] == false,
		"the other person is told who has asked")
	var again := lobby.receive(1, TableProtocol.rematch_message(), 0.0)
	t.check(table.game() == finished and not _table_from(again, 1).is_empty(), "asking twice changes nothing")

	var second := lobby.receive(2, TableProtocol.rematch_message(), 0.0)
	var game := table.game()
	t.check(game != finished and game.phase() == Match.Phase.AWAITING_MOVE and game.age() == 1 and game.turn() == 1,
		"once both have, a new game starts")
	t.check(game.player_count() == 3 and game.human_seats() == [0, 1] and table.timer == 60,
		"at the same table: its size, its people, its timer")
	t.check(game.levels()[2] == AiPlayer.Difficulty.EASY, "its AI at the same level")
	t.check(game.seed_value() != finished.seed_value(), "with a new deal")
	var after := _table_from(second, 1)
	t.check(not after.is_empty() and after["started"] and after["seats"][0]["rematch"] == false
			and after["seats"][1]["rematch"] == false,
		"everyone is told, and the asks start afresh")
	t.check(_has_view(second, 1) and _has_view(second, 2), "and each person is sent the new game's first view")
	t.check(lobby.receive(1, TableProtocol.rematch_message(), 0.0).size() == 1
			and not table.can_rematch() and table.game() == game,
		"a rematch asked mid-game is refused")
	t.check(lobby.table(code).seat_for_key(GUEST_KEY) == 1, "the people keep their seats, keys and all")


func _test_a_player_who_left_becomes_an_ai(t) -> void:
	t.section("rematch: a seat whose player left goes to an AI")

	var lobby := Lobby.new(SeededRng.new(4))
	var code := _finished_table(lobby)
	var table := lobby.table(code)
	lobby.receive(2, TableProtocol.leave_message(), 0.0)
	t.check(table.is_finished() and table.clients() == [1], "the guest left the finished table")
	var out := lobby.receive(1, TableProtocol.rematch_message(), 0.0)
	var game := table.game()
	t.check(game.phase() == Match.Phase.AWAITING_MOVE and game.human_seats() == [0],
		"the host alone asks, and the rematch starts with one person")
	var seat: Dictionary = _table_from(out, 1)["seats"][1]
	t.check(seat["kind"] == TableProtocol.KIND_AI and seat["level"] == "MEDIUM" and seat["name"] == "",
		"the guest's seat is a Medium AI, nameless")
	t.check(table.seat_for_key(GUEST_KEY) == -1, "and no longer theirs to rejoin")
	t.check(table.to_dict()["keys"][1] == "" and table.to_dict()["keys"][0] == HOST_KEY,
		"their device key is let go, not kept in the table's saved file; the host's stays")
	t.check(game.levels()[1] == AiPlayer.Difficulty.MEDIUM, "it plays at Medium")


func _test_the_last_one_leaving_starts_it(t) -> void:
	t.section("rematch: when the one not asking leaves, it starts for the rest")

	var lobby := Lobby.new(SeededRng.new(5))
	var code := _finished_table(lobby)
	var table := lobby.table(code)
	lobby.receive(1, TableProtocol.rematch_message(), 0.0)
	var out := lobby.receive(2, TableProtocol.leave_message(), 0.0)
	t.check(table.game().phase() == Match.Phase.AWAITING_MOVE and table.game().human_seats() == [0],
		"the guest leaves rather than ask: the host's rematch begins")
	t.check(_has_view(out, 1), "and the host is sent its first view")

	var empty := Lobby.new(SeededRng.new(6))
	var gone := _finished_table(empty)
	empty.receive(1, TableProtocol.leave_message(), 0.0)
	empty.receive(2, TableProtocol.leave_message(), 0.0)
	t.check(empty.table(gone) == null, "a finished table everyone left is still dropped")


func _test_the_rematch_line(t) -> void:
	t.section("rematch: the line saying who is ready")

	var seats := [
		{"kind": "human", "name": "Hieu", "away": false, "rematch": true},
		{"kind": "human", "name": "Lan", "away": false, "rematch": false},
		{"kind": "ai", "name": "", "away": false, "rematch": false},
		{"kind": "human", "name": "Kai", "away": true, "rematch": false},
	]
	t.check(ScoreView.rematch_text(seats, 1) == "Ready for a rematch: Hieu. Waiting for you. An AI takes Kai's seat.",
		"who is ready, who is waited for, who left: %s" % ScoreView.rematch_text(seats, 1))
	t.check(ScoreView.rematch_text(seats, 0) == "Ready for a rematch: you. Waiting for Lan. An AI takes Kai's seat.",
		"you are you: %s" % ScoreView.rematch_text(seats, 0))
	seats[1]["rematch"] = false
	seats[0]["rematch"] = false
	t.check(ScoreView.rematch_text(seats, 0) == "", "nothing until someone asks")
	t.check(ScoreView.rematch_text([], 0) == "", "nor at no table")


func _test_the_score_screen_s_button(t) -> void:
	t.section("rematch: the score screen's button")

	var score: ScoreView = SCORE_SCENE.instantiate()
	_readier.make_ready(score)
	var button := score.again_button()
	t.check(not button.visible, "hidden until offered")
	var asked := [0]
	score.again_requested.connect(func() -> void: asked[0] += 1)
	score.offer_again("Rematch")
	t.check(button.visible and button.text == "Rematch" and not button.disabled
			and button.custom_minimum_size.y >= 48.0, "offered, big enough to tap")
	button.pressed.emit()
	t.check(asked[0] == 1, "and asks")
	score.offer_again("Rematch", true)
	t.check(button.disabled and button.text == ScoreView.REMATCH_ASKED, "once asked, it waits for the rest")
	score.show_rematch("Ready for a rematch: you.")
	t.check((score.get_node("%Rematch") as Label).visible
			and (score.get_node("%Rematch") as Label).text == "Ready for a rematch: you.", "with the line")
	score.show_rematch("")
	score.offer_again("")
	t.check(not (score.get_node("%Rematch") as Label).visible and not button.visible, "and both can hide")
	score.free()


func _test_play_again_alone(t) -> void:
	t.section("rematch alone: Play again starts the same kind of game afresh")

	UiFixtures.fresh_settings()
	var setup := MatchSetup.new()
	setup.player_count = 5
	setup.human_seat = 0
	setup.difficulty = AiPlayer.Difficulty.HARD
	setup.seed_value = 9
	var screen: GameController = GAME_SCENE.instantiate()
	screen.configure(setup)
	screen.save_dir = "user://test_scratch/rematch_save"
	_readier.make_ready(screen)
	var game := screen.game()
	while game.phase() != Match.Phase.FINISHED:
		var report: TurnReport = null
		match game.phase():
			Match.Phase.AWAITING_MOVE:
				report = game.submit(_first_sale(game.human_options()))
			Match.Phase.AWAITING_SEVENTH:
				report = game.complete_seventh(null)
			Match.Phase.AWAITING_DIG:
				report = game.complete_dig(null)
		screen._handle(report)
	screen._on_age_end_dismissed()
	var score: ScoreView = screen.get_node("%Score")
	t.check(score.visible and score.again_button().visible and score.again_button().text == GameController.PLAY_AGAIN,
		"the score offers Play again")
	t.check(not (score.get_node("%Rematch") as Label).visible, "with no rematch line")

	var next: Array[GameController] = []
	screen.replaced.connect(func(screen_next: GameController) -> void: next.append(screen_next))
	score.again_button().pressed.emit()
	t.check(next.size() == 1, "pressing it hands over to a new game screen")
	if next.size() == 1:
		var fresh := next[0]
		_readier.make_ready(fresh)
		var new_game := fresh.game()
		t.check(new_game != game and new_game.phase() == Match.Phase.AWAITING_MOVE and new_game.turn() == 1,
			"a new game, at its start")
		t.check(new_game.player_count() == 5 and new_game.human_seat() == 0
				and new_game.levels()[1] == AiPlayer.Difficulty.HARD,
			"the same table size, seat and AI level")
		t.check(new_game.seed_value() != 9, "dealt afresh")
		t.check(fresh.save_dir == screen.save_dir, "saving where the last game did")
		fresh.free()
	screen.free()


func _test_a_rematch_through_the_screen(t) -> void:
	t.section("rematch online: through the game screen, start to finish")

	UiFixtures.fresh_settings()
	var net := LoopbackNet.new(Lobby.new(SeededRng.new(8)))
	var remote := _started_remote(net)
	var screen: GameController = GAME_SCENE.instantiate()
	screen.join_online(remote)
	_readier.make_ready(screen)
	var lobby: Lobby = net._lobby
	var table := lobby.table(remote.code())
	_play_to_the_end(table.game())
	net.deliver(table.view_messages([] as Array[TurnReport], 0.0))
	screen._process(0.0)
	screen._on_age_end_dismissed()
	var score: ScoreView = screen.get_node("%Score")
	t.check(remote.phase() == Match.Phase.FINISHED and score.visible
			and score.again_button().text == GameController.REMATCH and not score.again_button().disabled,
		"the score offers a Rematch")

	score.again_button().pressed.emit()
	screen._process(0.0)
	t.check(score.again_button().disabled and score.again_button().text == ScoreView.REMATCH_ASKED,
		"once asked, the button waits")
	t.check((score.get_node("%Rematch") as Label).text == "Ready for a rematch: you. Waiting for Lan.",
		"and the line says for whom: %s" % (score.get_node("%Rematch") as Label).text)

	var next: Array[GameController] = []
	screen.replaced.connect(func(screen_next: GameController) -> void: next.append(screen_next))
	net.client(2).send(TableProtocol.rematch_message())
	screen._process(0.0)
	t.check(next.size() == 1 and next[0].game() == remote, "the guest asks too: a fresh screen, the same connection")
	t.check(remote.phase() == Match.Phase.AWAITING_MOVE and remote.turn() == 1 and remote.age() == 1,
		"on the new game's first turn")
	t.check(Settings.current().online_table == remote.code(), "the table remembered again, for a rejoin")
	if next.size() == 1:
		_readier.make_ready(next[0])
		t.check(not (next[0].get_node("%Score") as Control).visible and not (next[0].get_node("%Table") as TableView).hand().options().is_empty(),
			"which shows the new hand, no score")
		next[0].free()
	screen.free()


# --- helpers ------------------------------------------------------------------

## A 3-seat table in `lobby` -- client 1 hosts, client 2 joins, an Easy AI --
## started and played to its end. Its code.
func _finished_table(lobby: Lobby) -> String:
	var created := lobby.receive(1, TableProtocol.create_message("Hieu", 3, 60, ["open", "EASY"] as Array[String], HOST_KEY), 0.0)
	var code: String = _table_from(created, 1)["code"]
	lobby.receive(2, TableProtocol.join_message(code, "Lan", GUEST_KEY), 0.0)
	lobby.receive(1, TableProtocol.start_message(), 0.0)
	_play_to_the_end(lobby.table(code).game())
	return code


## Every decision the people owe made by their stand-in, to the end.
func _play_to_the_end(game: Match) -> void:
	var steps := 0
	while game.phase() != Match.Phase.FINISHED and steps < 200:
		steps += 1
		var owed := game.waiting_on()
		game.act_for(owed[owed.size() - 1], Match.Proxy.STAND_IN)


func _table_from(out: Array[Dictionary], client: int) -> Dictionary:
	var latest := {}
	for message: Dictionary in out:
		if message["to"] == client:
			var received := Protocol.read_server(message["text"])
			if received.is_ok() and received.type == TableProtocol.TYPE_TABLE:
				latest = received.table
	return latest


func _has_view(out: Array[Dictionary], client: int) -> bool:
	for message: Dictionary in out:
		if message["to"] == client:
			var received := Protocol.read_server(message["text"])
			if received.is_ok() and received.type == Protocol.TYPE_VIEW:
				return true
	return false


func _first_sale(options: Array[Move]) -> Move:
	for option in options:
		if option.action == Enums.ActionType.DISCARD_FOR_COINS:
			return option
	return null


## Client 1 hosts a 3-seat table on `net`, client 2 joins, an Easy AI sits
## third; started, and client 1's game handed over.
func _started_remote(net: LoopbackNet) -> RemoteMatch:
	var host: LoopbackNet.Client = net.client(1)
	var guest: LoopbackNet.Client = net.client(2)
	host.send(TableProtocol.create_message("Hieu", 3, 60, ["open", "EASY"] as Array[String]))
	var code := ""
	for received in host.poll():
		if received.type == TableProtocol.TYPE_TABLE:
			code = received.table["code"]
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
