extends SceneTree

## The loopback probe (session ON4): a real server and real clients over
## real sockets, in one process, on 127.0.0.1 -- the check the suite cannot
## make, because the suite never opens a port.
##
##   "D:/Godot/Godot Engine/Godot_v4.7.2-stable_win64_console.exe" --headless \
##       --path "D:/Godot/Godot Projects/7 Wonders/7-wonders" \
##       --script "D:/Godot/Godot Projects/7 Wonders/tools/net_probe.gd"
##
## Three clients make a table, join it by its code and play a whole game with
## a Medium AI in the fourth seat, each picking from its own latest view. A
## fourth client, at the same time, sends everything a server should survive:
## junk, a binary message, a message too long, a pick from outside any game,
## a flood. The probe passes when the game reaches its end with every player
## sent the standings, the junk was refused or its connection closed, and
## the server is still listening. It prints one line per check and exits 0
## on a pass, 1 on a failure. Kept in tools/, outside the game, like mutate.sh.

const TIME_LIMIT := 120.0
const PLAYERS := [1, 2, 3]

var _server: NetServer
var _clients := {}          # number -> NetClient; 4 and 5 send junk
var _views := {}            # number -> SeatView
var _tables := {}           # number -> table dictionary
var _refusals := {}         # number -> count
var _waiting := {}          # number -> the "age/turn/phase" it last picked for
var _unreadable := 0
var _stage := "connect"
var _started_at := 0.0
var _junk_stage := 0
var _slow_downs := 0
var _reasons: Array[String] = []
var _port := 0
var _idle := StreamPeerTCP.new()
var _junk_until := 0.0
var _idle_dropped := false
var _tables_left := -1
var _picks := 0
var _failures := 0


func _initialize() -> void:
	# `-- --connect=PORT`: play against a server already running there (the
	# game started with `-- --server`), instead of one made here.
	var port := -1
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--connect="):
			port = int(arg.trim_prefix("--connect="))
	if port > 0:
		_check(true, "playing against the server on 127.0.0.1:%d" % port)
	else:
		_server = NetServer.new(Lobby.new(SeededRng.new(5)))
		if _server.listen(0, "127.0.0.1") != OK:
			_check(false, "the server listens on the loopback address")
			quit(1)
			return
		port = _server.port()
		_check(true, "the server listens on 127.0.0.1:%d" % port)
	_port = port
	for number in [1, 2, 3, 4, 5]:
		var client := NetClient.new()
		client.connect_to("ws://127.0.0.1:%d" % port)
		_clients[number] = client
		_refusals[number] = 0
	_started_at = Time.get_ticks_msec() / 1000.0


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_msec() / 1000.0
	if _server != null:
		_server.poll(now)
	for number: int in _clients:
		for received in (_clients[number] as NetClient).poll():
			_take(number, received)
	match _stage:
		"connect":
			if _all_open():
				_send(1, TableProtocol.create_message("Host", 4, 0, ["open", "open", "MEDIUM"] as Array[String]))
				_stage = "create"
		"create":
			if _tables.has(1):
				_send(2, TableProtocol.join_message(_tables[1]["code"], "Two"))
				_send(3, TableProtocol.join_message(_tables[1]["code"], "Three"))
				_stage = "join"
		"join":
			if _tables.has(3) and _humans(_tables[1]) == 3:
				_send(1, TableProtocol.start_message())
				_stage = "play"
		"play":
			if _views.size() == 3:
				_junk_step(now)
			for number: int in PLAYERS:
				_maybe_pick(number)
			if _finished() and _junk_stage >= 6:
				return _report(now)
	if now - _started_at > TIME_LIMIT:
		_check(false, "the game finished within %d s (stuck at '%s', %d picks)" % [TIME_LIMIT, _stage, _picks])
		return _finish()
	return false


func _take(number: int, received: Protocol.Received) -> void:
	if not received.is_ok():
		_unreadable += 1
		return
	match received.type:
		Protocol.TYPE_VIEW:
			_views[number] = received.view
		TableProtocol.TYPE_TABLE:
			_tables[number] = received.table
		Protocol.TYPE_REFUSED:
			_refusals[number] += 1
			if number == 4:
				_reasons.append(received.refusal)
				if received.refusal.contains("slow down"):
					_slow_downs += 1
			_waiting.erase(number)


func _maybe_pick(number: int) -> void:
	var view: SeatView = _views.get(number)
	if view == null or _waiting.get(number) == _key(view) or view.phase == Match.Phase.FINISHED \
			or not view.waiting_on.has(view.seat):
		return
	# The players wait at turn 2 until every stage of junk is through, so the
	# game shown to play on does play on after it, not beside it.
	if view.age == 1 and view.turn >= 2 and _junk_stage < 6:
		return
	_send(number, _pick_from(view))
	_waiting[number] = _key(view)
	_picks += 1


## The first legal option paid the first way; the seventh card likewise or
## left; a dig's first card.
func _pick_from(view: SeatView) -> String:
	match view.phase:
		Match.Phase.AWAITING_DIG:
			return Protocol.dig_message(view.dig[0] if not view.dig.is_empty() else null, view)
		Match.Phase.AWAITING_SEVENTH:
			for index in view.seventh_options.size():
				if view.seventh_options[index].is_legal():
					return Protocol.seventh_message(view.seventh_card, view.seventh_ways[index][0], view)
			return Protocol.seventh_message(view.seventh_card, null, view)
	for index in view.options.size():
		if view.options[index].is_legal():
			return Protocol.move_message(view.ways[index][0], view)
	return ""


## The junk, in stages, each waiting for the server's answer to the last.
func _junk_step(now: float) -> void:
	var junk: NetClient = _clients[4]
	match _junk_stage:
		0:
			junk.send("this is not json")
			junk.send("{\"v\": %d, \"type\": \"move\", \"card\": \"altar\", \"action\": \"BUILD_STRUCTURE\", \"free\": false}" % Protocol.VERSION)
			junk.send_binary(PackedByteArray([0, 1, 2, 3]))
			junk.send(TableProtocol.join_message(_tables[1]["code"], "Four"))
			# Client 5 sits at a table of its own, to be dropped from it later;
			# a bare TCP connection never starts its handshake at all.
			(_clients[5] as NetClient).send(TableProtocol.create_message("Five", 3, 0,
				["EASY", "EASY"] as Array[String]))
			_idle.connect_to_host("127.0.0.1", _port)
			_junk_stage = 1
		1:
			if _refusals[4] >= 4 and _tables.has(5):
				for index in 30:
					junk.send("{\"v\": %d, \"type\": \"start\"}" % Protocol.VERSION)
				_junk_stage = 2
		2:
			if _slow_downs > 0:
				for index in 60:
					junk.send("{\"v\": %d, \"type\": \"start\"}" % Protocol.VERSION)
				_junk_stage = 3
		3:
			if junk.is_closed():
				(_clients[5] as NetClient).send("x".repeat(10_000))
				_junk_stage = 4
		4:
			if (_clients[5] as NetClient).is_closed():
				_junk_until = now + NetServer.HANDSHAKE_SECONDS + 1.0
				_junk_stage = 5
		5:
			_idle.poll()
			if now >= _junk_until:
				if _server != null:
					_idle_dropped = _server.client_count() == PLAYERS.size()
					_tables_left = _server._lobby.table_count()
				_junk_stage = 6


func _report(now: float) -> bool:
	var results := 0
	for number: int in PLAYERS:
		if (_views[number] as SeatView).standings != null:
			results += 1
	_check(true, "a whole game played over the sockets: %d picks in %.1f s" % [_picks, now - _started_at])
	_check(results == 3, "every player was sent the standings (%d of 3)" % results)
	_check(_refusals[1] + _refusals[2] + _refusals[3] == 0, "no player's pick was refused")
	var first := " / ".join(_reasons.slice(0, 4))
	_check(first.contains("not JSON") and first.contains("not in a game") and first.contains("text")
		and first.contains("started"), "junk, a stray pick, a binary message and a late join each refused: %s" % first)
	_check(_slow_downs > 0 and (_clients[4] as NetClient).is_closed(),
		"a burst was told to slow down (%d times), and a flood after it cut off" % _slow_downs)
	_check((_clients[5] as NetClient).is_closed(), "a 10 KB message closed only its own connection")
	if _server != null:
		_check(_tables_left == 1, "and its table, left with nobody, was dropped (%d tables left)" % _tables_left)
		_check(_idle_dropped, "a connection that never finished its handshake was dropped after %d s" % NetServer.HANDSHAKE_SECONDS)
	else:
		print("  --    the dropped table and the silent connection are checked in-process only")
	_check(_unreadable == 0, "every message the server sent could be read (%d not)" % _unreadable)
	_check(_server == null or _server.is_listening(), "and the server is still listening")
	return _finish()


func _finish() -> bool:
	for number: int in _clients:
		(_clients[number] as NetClient).close()
	if _server != null:
		_server.stop()
	print("%s: %d failed" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)
	return true


func _finished() -> bool:
	for number: int in PLAYERS:
		var view: SeatView = _views.get(number)
		if view == null or view.phase != Match.Phase.FINISHED:
			return false
	return true


func _all_open() -> bool:
	for number: int in _clients:
		if not (_clients[number] as NetClient).is_open():
			return false
	return true


func _humans(table: Dictionary) -> int:
	var count := 0
	for seat: Dictionary in table["seats"]:
		count += 1 if seat["kind"] == "human" else 0
	return count


func _send(number: int, text: String) -> void:
	(_clients[number] as NetClient).send(text)


func _check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failures += 1


## Which decision a view asks for. A device picks once per decision: a fresh
## view of the same turn -- sent because someone else picked -- is not a
## new question, and picking again would be answered with the next turn's.
func _key(view: SeatView) -> String:
	return "%d/%d/%d" % [view.age, view.turn, view.phase]
