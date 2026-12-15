class_name ReconnectTest
extends OnlineGameTest

## ON6 on the device: the key each device keeps, the game rejoining by itself
## when its connection drops -- a blink of Wi-Fi, a restarted server -- and
## the online screen sending the key and remembering the table. Over
## `LoopbackNet`, as `OnlineGameTest`, whose machinery this borrows.

const SCRATCH := "user://test_scratch/reconnect_tables"
const KEY_1 := "11111111111111111111111111111111"
const KEY_2 := "22222222222222222222222222222222"

## Client numbers for new connections, so none repeats within a test.
var _next_client := 100


func run(t) -> void:
	_test_the_device_key(t)
	_test_the_reconnector(t)
	_test_a_drop_is_rejoined(t)
	_test_a_restarted_server_is_rejoined(t)
	_test_it_gives_up(t)
	_test_the_screen_sends_the_key(t)
	_test_the_status_while_reconnecting(t)
	UiFixtures.fresh_settings()


func _test_the_device_key(t) -> void:
	t.section("device key: made once, kept, and never a bad one")
	UiFixtures.fresh_settings()
	var settings := Settings.current()
	var key := settings.device_key()
	t.check(TableProtocol.is_key(key), "32 hex digits: %s" % key)
	t.check(settings.device_key() == key, "the same every time")
	t.check(Settings.load_from(Settings.file()).device_key() == key, "and after a restart: it was saved")
	UiFixtures.fresh_settings()
	t.check(Settings.current().device_key() != key, "another device (a fresh file) makes another")
	var path := "user://test_scratch/device_key.cfg"
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("[player]\nname=\"Lan\"\nkey=\"not a key\"\n")
	file.close()
	var odd := Settings.load_from(path)
	t.check(TableProtocol.is_key(odd.device_key()), "a key in the file that is not one is replaced")


func _test_the_reconnector(t) -> void:
	t.section("reconnector: tries every 2 s, asks for the seat back, gives up after a minute")
	var net := LoopbackNet.new(Lobby.new(SeededRng.new(1)))
	var made: Array[LoopbackNet.Client] = []
	var dead := [true]
	var connect := func() -> NetClient:
		var client := net.client(_new_number())
		if dead[0]:
			client.closed = true
		made.append(client)
		return client
	var again := Reconnector.new(connect, "KPRT", "Hieu", KEY_1)
	t.check(not again.is_trying() and again.poll(0.0) == null, "idle until the connection is lost")
	again.start(10.0)
	t.check(again.is_trying(), "trying once it is")
	for now: float in [10.0, 10.5, 11.9, 12.0, 13.0, 14.0]:
		again.poll(now)
	t.check(made.size() == 3, "a try at once, then every 2 s (%d tries)" % made.size())
	t.check(not again.has_given_up(69.9) and again.has_given_up(70.0), "giving up a minute after the loss")
	dead[0] = false
	again.poll(16.0)
	var opened := again.poll(16.1)
	t.check(opened != null and opened == made.back(), "a connection that opens is handed over")
	t.check((opened as LoopbackNet.Client).sent.back() == TableProtocol.join_message("KPRT", "Hieu", KEY_1),
		"having asked for the seat by code, name and key")
	again.done()
	t.check(not again.is_trying() and not again.has_given_up(1000.0), "and it stops when told the game is back")


func _test_a_drop_is_rejoined(t) -> void:
	t.section("reconnect: a dropped connection rejoins by itself and plays on")
	var net := LoopbackNet.new(Lobby.new(SeededRng.new(3)))
	var remote := _keyed_start(net, 0)
	var closings: Array[String] = []
	var updates := [0]
	remote.closed.connect(func(why: String) -> void: closings.append(why))
	remote.updated.connect(func(_report: TurnReport) -> void: updates[0] += 1)
	remote.rejoin_with(func() -> NetClient: return net.client(_new_number()), "Hieu", KEY_1)
	_pick_first(remote)
	net.client(1).close()
	remote.poll(1.0)
	t.check(remote.is_reconnecting() and closings.is_empty(), "the drop is not the end: it is reconnecting")
	t.check(not remote.submit(remote.human_options()[0]).ok, "a pick meanwhile is refused, not lost silently")
	var before: int = updates[0]
	remote.poll(1.1)
	remote.poll(1.2)
	t.check(not remote.is_reconnecting() and updates[0] > before, "back at the table, with a new view")
	t.check(remote.table_info()["seats"][0]["away"] == false, "and the seat no longer away")
	var guest: LoopbackNet.Client = net.client(2)
	var guest_view := _latest_view(guest)
	guest.send(Protocol.move_message(_first_legal(guest_view.options, guest_view.ways), guest_view))
	remote.poll(2.0)
	if remote.waiting_on().has(remote.human_seat()):
		_pick_first(remote)
		remote.poll(2.1)
	t.check(remote.turn() >= 2, "the game goes on over the new connection (turn %d)" % remote.turn())
	t.check(closings.is_empty(), "never closed")

	net.client(_next_client).close()
	remote.poll(3.0)
	t.check(remote.is_reconnecting(), "dropped again, reconnecting again")
	remote.leave()
	remote.poll(3.1)
	t.check(remote.is_closed() and not remote.is_reconnecting(), "and leaving on purpose stops it for good")


func _test_a_restarted_server_is_rejoined(t) -> void:
	t.section("reconnect: a restarted server's table is rejoined and finished")
	_clear(SCRATCH)
	var lobby := Lobby.new(SeededRng.new(4))
	lobby.store = TableStore.new(SCRATCH)
	var nets := [LoopbackNet.new(lobby)]
	var remote := _keyed_start(nets[0], 0)
	remote.rejoin_with(func() -> NetClient: return (nets[0] as LoopbackNet).client(_new_number()), "Hieu", KEY_1)
	var closings: Array[String] = []
	remote.closed.connect(func(why: String) -> void: closings.append(why))
	var guest: LoopbackNet.Client = nets[0].client(2)
	_play_round(remote, guest, 1.0)
	var turn_before := remote.turn()

	# The server stops; a new one reads the folder. Every old connection is dead.
	var restarted := Lobby.new(SeededRng.new(5))
	var store := TableStore.new(SCRATCH)
	restarted.restore(store.read_all(10.0))
	restarted.store = store
	nets[0].client(1).closed = true
	guest.closed = true
	nets[0] = LoopbackNet.new(restarted)
	remote.poll(11.0)
	t.check(remote.is_reconnecting(), "the device notices and reconnects")
	remote.poll(11.1)
	remote.poll(11.2)
	t.check(not remote.is_reconnecting() and remote.turn() == turn_before,
		"back at the restored table, at the same turn (%d)" % remote.turn())
	var new_guest: LoopbackNet.Client = nets[0].client(_new_number())
	new_guest.send(TableProtocol.join_message(remote.code(), "Lan", KEY_2))
	var steps := 0
	while remote.phase() != Match.Phase.FINISHED and steps < 200:
		steps += 1
		_play_round(remote, new_guest, 20.0 + steps)
	t.check(remote.phase() == Match.Phase.FINISHED, "and played to the end (%d rounds)" % steps)
	t.check(closings.is_empty(), "never closed on the way")
	t.check(not FileAccess.file_exists(store.path(remote.code())), "the finished table's file is gone")


func _test_it_gives_up(t) -> void:
	t.section("reconnect: after a minute, or when the table is gone, it says so")
	var net := LoopbackNet.new(Lobby.new(SeededRng.new(6)))
	var remote := _keyed_start(net, 0)
	var closings: Array[String] = []
	remote.closed.connect(func(why: String) -> void: closings.append(why))
	remote.rejoin_with(func() -> NetClient:
		var client := net.client(_new_number())
		client.closed = true
		return client, "Hieu", KEY_1)
	net.client(1).close()
	for now: float in [1.0, 20.0, 40.0, 60.9]:
		remote.poll(now)
	t.check(closings.is_empty() and remote.is_reconnecting(), "still trying just under a minute on")
	remote.poll(61.0)
	t.check(closings.size() == 1 and closings[0].contains("lost") and remote.is_closed(),
		"then the connection is lost for good: %s" % [closings])

	var gone := LoopbackNet.new(Lobby.new(SeededRng.new(7)))
	var other_net := LoopbackNet.new(Lobby.new(SeededRng.new(8)))
	var other := _keyed_start(other_net, 0)
	var reasons: Array[String] = []
	other.closed.connect(func(why: String) -> void: reasons.append(why))
	other.rejoin_with(func() -> NetClient: return gone.client(_new_number()), "Hieu", KEY_1)
	other_net.client(1).closed = true
	for now: float in [1.0, 1.1, 1.2]:
		other.poll(now)
	t.check(reasons.size() == 1 and reasons[0].contains("no table"),
		"a server without the table says so at once: %s" % [reasons])


func _test_the_screen_sends_the_key(t) -> void:
	t.section("online screen: the key goes with every create and join, and the table is remembered")
	UiFixtures.fresh_settings()
	var settings := Settings.current()
	settings.player_name = "Hieu"
	settings.online_table = "KPRT"
	var key := settings.device_key()
	var screen: OnlineScreen = ONLINE_SCENE.instantiate()
	_readier.make_ready(screen)
	t.check((screen.get_node("%Code") as LineEdit).text == "KPRT", "the last table's code is filled in")
	screen.get_node("%Join").pressed.emit()
	t.check(screen.last_sent == TableProtocol.join_message("KPRT", "Hieu", key), "a join carries the key")
	screen.get_node("%Create").pressed.emit()
	t.check(screen.last_sent.contains(key), "and so does a create")
	var table := Table.create("BCDF", 1, "Hieu", 3, 0, ["EASY", "EASY"], key)
	table.start(1, 5, 0.0)
	screen.take(_received(TableProtocol.table_message(table.info_for(0))), 0.0)
	screen.take(_received(Protocol.view_message(SeatView.of(table.game(), 0), [] as Array[GameEvent])), 0.0)
	t.check(screen.started != null and Settings.current().online_table == "BCDF",
		"a game started is the table remembered")
	t.check(Settings.load_from(Settings.file()).online_table == "BCDF", "on disk")
	screen.free()


func _test_the_status_while_reconnecting(t) -> void:
	t.section("online: the status line while reconnecting")
	t.check(GameController.online_status(42, 1, false, true) == " -- reconnecting...", "says so, and only that")
	t.check(GameController.online_status(42, 1, true, true) == " -- disconnected", "a lost game says that instead")


# --- machinery ------------------------------------------------------------------

## A 3-seat table with no limit on `net`: client 1 hosts at seat 0 with
## KEY_1, client 2 at seat 1 with KEY_2, an Easy AI; client 1's game.
func _keyed_start(net: LoopbackNet, timer: int) -> RemoteMatch:
	var host: LoopbackNet.Client = net.client(1)
	var guest: LoopbackNet.Client = net.client(2)
	host.send(TableProtocol.create_message("Hieu", 3, timer, ["open", "EASY"] as Array[String], KEY_1))
	var code: String = _latest_table(host)["code"]
	guest.send(TableProtocol.join_message(code, "Lan", KEY_2))
	host.send(TableProtocol.start_message())
	var table := {}
	var first: Protocol.Received = null
	for received in host.poll():
		if received.type == TableProtocol.TYPE_TABLE:
			table = received.table
		elif received.type == Protocol.TYPE_VIEW and first == null:
			first = received
	return RemoteMatch.joined(host, first.view, table, first.seconds_left, 0.0)


## One round: the host picks if owed, the guest picks from its latest view if
## owed, and the host reads the result.
func _play_round(remote: RemoteMatch, guest: LoopbackNet.Client, now: float) -> void:
	remote.poll(now)
	if remote.waiting_on().has(remote.human_seat()):
		_pick_host(remote)
	var view := _latest_view(guest)
	if view != null and view.waiting_on.has(view.seat):
		guest.send(_guest_pick(view))
	remote.poll(now)


## The host's owed decision, whatever it is: a pick, the seventh card, a dig.
func _pick_host(remote: RemoteMatch) -> void:
	match remote.phase():
		Match.Phase.AWAITING_DIG:
			var dig := remote.pending_dig()
			remote.complete_dig(dig.options[0] if not dig.options.is_empty() else null)
		Match.Phase.AWAITING_SEVENTH:
			remote.complete_seventh(null)
		_:
			_pick_first(remote)


func _guest_pick(view: SeatView) -> String:
	match view.phase:
		Match.Phase.AWAITING_DIG:
			return Protocol.dig_message(view.dig[0] if not view.dig.is_empty() else null, view)
		Match.Phase.AWAITING_SEVENTH:
			return Protocol.seventh_message(view.seventh_card, null, view)
	return Protocol.move_message(_first_legal(view.options, view.ways), view)


func _new_number() -> int:
	_next_client += 1
	return _next_client


func _clear(dir: String) -> void:
	if DirAccess.dir_exists_absolute(dir):
		for file_name in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(file_name))
