extends SceneTree

## Dropping out and coming back, over real sockets (session ON6): what the
## suite runs over `LoopbackNet`, here through a real `NetServer` and real
## `NetClient`s on 127.0.0.1.
##
##   "D:/Godot/Godot Engine/Godot_v4.7.2-stable_win64_console.exe" --headless \
##       --path "D:/Godot/Godot Projects/7 Wonders/7-wonders" \
##       --script "D:/Godot/Godot Projects/7 Wonders/tools/rejoin_probe.gd"
##
## A host (a `RemoteMatch`, reconnecting by itself as the game does) and a
## guest (a bare client) start a table with an AI and play two turns. Then:
##   1. the host's connection is cut mid-turn; its game reconnects and the
##      table plays on;
##   2. the server stops mid-game and a new one starts on the same port,
##      reading the tables folder; the host's game finds it by itself, the
##      guest rejoins with its key, and they play to the score.
## Tables are kept in a scratch folder, never the server's own.

const TIME_LIMIT := 120.0
const TABLES := "user://test_scratch/rejoin_probe_tables"
const KEY_HOST := "0123456789abcdef0123456789abcdef"
const KEY_GUEST := "fedcba9876543210fedcba9876543210"

var _server: NetServer
var _port := 0
var _url := ""
var _host := NetClient.new()
var _guest := NetClient.new()
var _guest_view: SeatView = null
var _remote: RemoteMatch = null
var _code := ""
var _stage := "create"
var _started_at := 0.0
var _stage_at := 0.0
var _turn_at_cut := 0
var _failures := 0
var _host_key := ""
var _guest_key := ""


func _initialize() -> void:
	Settings.use_file("user://test_scratch/rejoin_probe_settings.cfg")
	_clear()
	_server = _new_server()
	if _server.listen(0, "127.0.0.1") != OK:
		_check(false, "the server listens")
		quit(1)
		return
	_port = _server.port()
	_url = "ws://127.0.0.1:%d" % _port
	_host.connect_to(_url)
	_guest.connect_to(_url)
	_started_at = _now()


func _process(_delta: float) -> bool:
	var now := _now()
	if _server != null:
		_server.poll(now)
	for received in _guest.poll():
		if received.type == Protocol.TYPE_VIEW:
			_guest_view = received.view
	match _stage:
		"create":
			_host.poll()
			if _host.is_open() and _guest.is_open():
				_host.send(TableProtocol.create_message("Host", 3, 0, ["open", "MEDIUM"] as Array[String], KEY_HOST))
				_stage = "created"
		"created":
			for received in _host.poll():
				if received.type == TableProtocol.TYPE_TABLE:
					_code = received.table["code"]
					_guest.send(TableProtocol.join_message(_code, "Guest", KEY_GUEST))
					_host.send(TableProtocol.start_message())
				elif received.type == Protocol.TYPE_VIEW:
					var table := {"code": _code, "seats": []}
					_remote = RemoteMatch.joined(_host, received.view, table, received.seconds_left, now)
					var url := _url
					_remote.rejoin_with(func() -> NetClient: return OnlineScreen.connection_to(url), "Host", KEY_HOST)
					_remote.closed.connect(func(why: String) -> void: _check(false, "the host's game never closes (%s)" % why))
					_check(true, "a table of two people and an AI started, code %s" % _code)
					_stage = "warm up"
		"warm up":
			_play(now)
			if _remote.turn() >= 3:
				_turn_at_cut = _remote.turn()
				_host.close()
				_stage = "cut"
				_stage_at = now
		"cut":
			_play(now)
			if _remote.is_reconnecting():
				_check(true, "the host's connection was cut at turn %d; its game is reconnecting" % _turn_at_cut)
				_stage = "reconnecting"
		"reconnecting":
			_play(now)
			if not _remote.is_reconnecting():
				_check(true, "and got back to the table after %.1f s" % (now - _stage_at))
				_host_key = ""
				_stage = "after cut"
		"after cut":
			_play(now)
			if _remote.turn() >= _turn_at_cut + 2:
				_check(true, "the table played on: turn %d" % _remote.turn())
				_turn_at_cut = _remote.turn()
				_server.stop()
				_server = null
				_guest.close()
				_stage = "restarting"
				_stage_at = now
		"restarting":
			_remote.poll(now)
			if now - _stage_at > 1.0:
				var restarted := _new_server()
				if restarted.listen(_port, "127.0.0.1") == OK:
					_server = restarted
					_check(_server._lobby.table(_code) != null,
						"a new server on port %d read the table back" % _port)
					_guest = NetClient.new()
					_guest.connect_to(_url)
					_stage = "guest rejoins"
		"guest rejoins":
			_remote.poll(now)
			if _guest.is_open() and _guest_key != "sent":
				_guest.send(TableProtocol.join_message(_code, "Guest", KEY_GUEST))
				_guest_key = "sent"
			if _guest_view != null and not _remote.is_reconnecting():
				_check(_remote.turn() == _turn_at_cut, "both back at the restored table, at turn %d" % _remote.turn())
				_guest_key = ""
				_host_key = ""
				_stage = "finish"
		"finish":
			_play(now)
			if _remote.phase() == Match.Phase.FINISHED:
				_check(_remote.standings() != null, "and they played it to the score")
				_check(not FileAccess.file_exists(TableStore.new(TABLES).path(_code)), "whose table file is gone")
				return _finish()
	if now - _started_at > TIME_LIMIT:
		_check(false, "reached the end within %d s (stuck at '%s')" % [TIME_LIMIT, _stage])
		return _finish()
	return false


func _new_server() -> NetServer:
	var lobby := Lobby.new(SeededRng.new(21))
	var store := TableStore.new(TABLES)
	lobby.restore(store.read_all(_now()))
	lobby.store = store
	return NetServer.new(lobby)


## Each side answers each decision once.
func _play(now: float) -> void:
	_remote.poll(now)
	var key := "%d/%d/%d" % [_remote.age(), _remote.turn(), _remote.phase()]
	if _remote.waiting_on().has(_remote.human_seat()) and _host_key != key and not _remote.is_reconnecting():
		if _host_pick():
			_host_key = key
	if _guest_view != null and _guest_view.waiting_on.has(_guest_view.seat):
		var guest_key := "%d/%d/%d" % [_guest_view.age, _guest_view.turn, _guest_view.phase]
		if _guest_key != guest_key and _guest.send(_guest_pick(_guest_view)):
			_guest_key = guest_key


func _host_pick() -> bool:
	match _remote.phase():
		Match.Phase.AWAITING_DIG:
			return _remote.complete_dig(null).ok
		Match.Phase.AWAITING_SEVENTH:
			return _remote.complete_seventh(null).ok
	for option in _remote.human_options():
		if option.is_legal():
			return _remote.submit(_remote.ways_to_pay(option)[0]).ok
	return false


func _guest_pick(view: SeatView) -> String:
	match view.phase:
		Match.Phase.AWAITING_DIG:
			return Protocol.dig_message(null, view)
		Match.Phase.AWAITING_SEVENTH:
			return Protocol.seventh_message(view.seventh_card, null, view)
	for index in view.options.size():
		if view.options[index].is_legal():
			return Protocol.move_message(view.ways[index][0], view)
	return ""


func _clear() -> void:
	if DirAccess.dir_exists_absolute(TABLES):
		for file_name in DirAccess.get_files_at(TABLES):
			DirAccess.remove_absolute(TABLES.path_join(file_name))


func _finish() -> bool:
	_guest.close()
	if _server != null:
		_server.stop()
	print("%s: %d failed" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)
	return true


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failures += 1
