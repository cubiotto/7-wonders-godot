class_name RejoinTest
extends LobbyTest

## ON6: dropping out and coming back. A seat taken back by its device key,
## a table nobody is at waiting for its players, tables kept on disk and
## picked up after a restart, and devices and servers of different versions
## saying which needs updating. Everything by message, as `LobbyTest`, whose
## machinery this borrows; nothing opens a port.
##
## Files go under `user://test_scratch/tables/`.

const SCRATCH := "user://test_scratch/tables"
const KEY_1 := "11111111111111111111111111111111"
const KEY_2 := "22222222222222222222222222222222"
const KEY_3 := "33333333333333333333333333333333"
const KEY_OTHER := "abcdefabcdefabcdefabcdefabcdef00"

var _texts: Array[String] = []


func run(t) -> void:
	_test_the_key_in_the_messages(t)
	_test_a_dropped_seat_is_taken_back(t)
	_test_only_the_key_takes_a_seat(t)
	_test_a_second_connection_takes_over(t)
	_test_nobody_connected_waits(t)
	_test_an_abandoned_game_is_dropped(t)
	_test_tables_survive_a_restart(t)
	_test_a_bad_file_is_set_aside(t)
	_test_versions(t)
	_remove_scratch()


func _test_the_key_in_the_messages(t) -> void:
	t.section("rejoin: the device key goes with create and join, and never comes back")
	var create := TableProtocol.read_request(TableProtocol.create_message("Hieu", 3, 0, ["EASY", "EASY"] as Array[String], KEY_1))
	t.check(create.is_ok() and create.decision["key"] == KEY_1, "a create carries it")
	var join := TableProtocol.read_request(TableProtocol.join_message("KPRT", "Lan", KEY_2))
	t.check(join.is_ok() and join.decision["key"] == KEY_2, "a join carries it")
	var bare := TableProtocol.read_request(TableProtocol.join_message("KPRT", "Lan"))
	t.check(bare.is_ok() and bare.decision["key"] == "", "and may go without, as \"\"")
	for bad: String in ["1234", KEY_1.to_upper().replace("1", "A"), KEY_1 + "0", "zz" + KEY_1.substr(2)]:
		var text := JSON.stringify({"v": Protocol.VERSION, "type": "join", "code": "KPRT", "name": "Lan", "key": bad})
		t.check(not TableProtocol.read_request(text).is_ok(), "a key that is not 32 hex digits is refused: %s" % bad)
	t.check(TableProtocol.is_key(KEY_OTHER) and not TableProtocol.is_key(42), "is_key")

	_fresh_keyed()
	var code := _keyed_table(0)
	_play_turns([1, 2, 3], 3)
	_send(4, TableProtocol.join_message(code, "Lan", KEY_2))
	var leaked := 0
	for text in _texts:
		for key: String in [KEY_1, KEY_2, KEY_3]:
			leaked += 1 if text.contains(key) else 0
	t.check(_texts.size() > 20 and leaked == 0,
		"no message the server sent holds a key (%d messages, %d with one)" % [_texts.size(), leaked])


func _test_a_dropped_seat_is_taken_back(t) -> void:
	t.section("rejoin: a dropped seat is played by the stand-in until its device comes back")
	_fresh_keyed()
	var code := _keyed_table(0)
	var game := _lobby.table(code).game()
	_send(1, _pick_from_view(1))
	_disconnect(2)
	t.check(_tables[1]["seats"][1]["away"] == true, "the others see the seat away")
	_send(3, _pick_from_view(3))
	t.check(game.turn() == 2, "the stand-in played it, so the turn went on (turn %d)" % game.turn())
	_send(7, TableProtocol.join_message(code, "Lan", KEY_2))
	t.check(_tables.has(7) and _tables[7]["you"] == 1 and _tables[7]["started"],
		"the same device, on a new connection, is back at seat 1")
	t.check(_tables[1]["seats"][1]["away"] == false, "and the others see it back")
	t.check(_views.has(7) and _views[7].seat == 1 and _views[7].turn == 2, "with its view of the game as it is now")
	# The stand-in had already picked for turn 2 when seat 1 came back; that
	# pick stands, as any pick does until the turn resolves.
	_send(1, _pick_from_view(1))
	_send(3, _pick_from_view(3))
	t.check(game.turn() == 3, "turn 2 resolves with the stand-in's pick (turn %d)" % game.turn())
	_send(1, _pick_from_view(1))
	_send(3, _pick_from_view(3))
	t.check(game.turn() == 3 and game.waiting_on() == [1],
		"then the stand-in has stopped: turn 3 waits for seat 1 (%s)" % [game.waiting_on()])
	_send(7, _pick_from_view(7))
	t.check(game.turn() == 4, "and seat 1's own pick moves it on")
	_play_by_views([1, 3, 7], 0.0, 0.0)
	t.check(game.phase() == FINISHED, "the game finishes with the player back")


func _test_only_the_key_takes_a_seat(t) -> void:
	t.section("rejoin: a started table lets back only the device that sat there")
	_fresh_keyed()
	var code := _keyed_table(0)
	_disconnect(2)
	_send(8, TableProtocol.join_message(code, "Lan", KEY_OTHER))
	t.check(_last_refusal(8).contains("already started") and not _tables.has(8),
		"the right name on another device is turned away")
	_send(8, TableProtocol.join_message(code, "Lan"))
	t.check(_last_refusal(8).contains("already started"), "and so is a device with no key")
	_send(8, TableProtocol.join_message(code, "Someone", KEY_2))
	t.check(_tables.has(8) and _tables[8]["you"] == 1, "the key is what counts, whatever the name typed")
	t.check(_tables[8]["seats"][1]["name"] == "Lan", "and the seat keeps its name")

	_fresh_keyed()
	_send(1, TableProtocol.create_message("Hieu", 3, 0, ["open", "open"] as Array[String], KEY_1))
	var waiting: String = _tables[1]["code"]
	_send(2, TableProtocol.join_message(waiting, "Lan", KEY_1))
	t.check(_last_refusal(2).contains("already has a seat"), "before the start, one seat per device")


func _test_a_second_connection_takes_over(t) -> void:
	t.section("rejoin: a new connection from the device takes over from its old one")
	_fresh_keyed()
	var code := _keyed_table(0)
	var game := _lobby.table(code).game()
	_send(9, TableProtocol.join_message(code, "Lan", KEY_2))
	t.check(_closed.has(2) and _closed[2].contains("another connection"), "the old connection is told why it lost the seat")
	t.check(_tables[9]["you"] == 1, "the new one has it")
	var stale := _pick_from_view(2)
	_send(2, stale)
	t.check(_last_refusal(2).contains("not in a game"), "the old connection's picks are refused")
	_disconnect(2)
	t.check(_tables[1]["seats"][1]["away"] == false, "and its closing later changes nothing")
	_send(1, _pick_from_view(1))
	_send(3, _pick_from_view(3))
	_send(9, _pick_from_view(9))
	t.check(game.turn() == 2, "the new connection plays the seat")


func _test_nobody_connected_waits(t) -> void:
	t.section("rejoin: with nobody connected the game waits -- no stand-in, no timer")
	_fresh_keyed()
	_send(1, TableProtocol.create_message("Hieu", 3, 60, ["EASY", "EASY"] as Array[String], KEY_1), 0.0)
	var code: String = _tables[1]["code"]
	_send(1, TableProtocol.start_message(), 0.0)
	var table := _lobby.table(code)
	var game := table.game()
	_send(1, _pick_from_view(1), 10.0)
	var decisions := game.decisions().size()
	_deliver(_lobby.disconnected(1, 20.0))
	t.check(_lobby.table(code) != null, "the table is kept")
	t.check(table.empty_since() == 20.0, "noting when it emptied")
	t.check(game.decisions().size() == decisions and game.waiting_on() == [0],
		"the stand-in does not play the only person's seat")
	_deliver(_lobby.tick(3000.0))
	t.check(game.decisions().size() == decisions and game.turn() == 2, "nor does the timer, however long it waits")
	_send(5, TableProtocol.join_message(code, "Hieu", KEY_1), 3500.0)
	t.check(_views[5].seat == 0 and _seconds[5] == 60, "back, with a full minute on a fresh clock (%d s)" % _seconds[5])
	t.check(table.empty_since() < 0.0, "and the table no longer empty")
	_deliver(_lobby.tick(3559.0))
	t.check(game.turn() == 2, "the clock runs from the rejoin")
	_deliver(_lobby.tick(3561.0))
	t.check(game.turn() == 3, "and then sells the card as ever")


func _test_an_abandoned_game_is_dropped(t) -> void:
	t.section("rejoin: a game nobody comes back to is dropped after an hour")
	_remove_scratch()
	_fresh_keyed()
	var store := TableStore.new(SCRATCH)
	_lobby.store = store
	_send(1, TableProtocol.create_message("Hieu", 3, 0, ["EASY", "EASY"] as Array[String], KEY_1))
	var code: String = _tables[1]["code"]
	_send(1, TableProtocol.start_message())
	_deliver(_lobby.disconnected(1, 100.0))
	_deliver(_lobby.tick(100.0 + Lobby.ABANDONED_SECONDS - 1.0))
	t.check(_lobby.table(code) != null and FileAccess.file_exists(store.path(code)),
		"kept for just under an hour, on disk too")
	_deliver(_lobby.tick(100.0 + Lobby.ABANDONED_SECONDS))
	t.check(_lobby.table(code) == null, "then dropped")
	t.check(not FileAccess.file_exists(store.path(code)), "and its file with it")
	_send(1, TableProtocol.join_message(code, "Hieu", KEY_1))
	t.check(_last_refusal(1).contains("no table"), "and a late rejoin is told there is no such table")


func _test_tables_survive_a_restart(t) -> void:
	t.section("rejoin: started tables are kept on disk and picked up after a restart")
	_remove_scratch()
	_fresh_keyed()
	var store := TableStore.new(SCRATCH)
	_lobby.store = store
	_send(1, TableProtocol.create_message("Hieu", 4, 60, ["open", "open", "HARD"] as Array[String], KEY_1))
	var code: String = _tables[1]["code"]
	_send(2, TableProtocol.join_message(code, "Lan", KEY_2))
	t.check(not FileAccess.file_exists(store.path(code)), "nothing is kept before the start")
	_send(3, TableProtocol.join_message(code, "Minh", KEY_3))
	_send(1, TableProtocol.start_message())
	t.check(FileAccess.file_exists(store.path(code)), "the start is kept")
	_play_turns([1, 2, 3], 9)
	var before := _lobby.table(code).game()
	_send(1, _pick_from_view(1))
	var file_text := FileAccess.get_file_as_string(store.path(code))
	t.check(file_text.contains(KEY_2), "the keys are in the file, on the server's disk only")
	var saved_before := SavedGame.of(before).to_dict()

	# The server stops. A new one starts and reads the folder.
	var restarted := Lobby.new(SeededRng.new(99))
	var tables := TableStore.new(SCRATCH).read_all(500.0)
	t.check(tables.size() == 1, "one table read back")
	restarted.restore(tables)
	restarted.store = store
	_lobby = restarted
	var table := _lobby.table(code)
	var game := table.game()
	t.check(game != null and game.age() == before.age() and game.turn() == before.turn(),
		"at the same age and turn (age %d, turn %d)" % [game.age(), game.turn()])
	t.check(SavedGame.of(game).to_dict()["decisions"] == saved_before["decisions"],
		"with every decision made")
	t.check(game.waiting_on().has(0), "Hieu's pick in the unfinished turn was not kept: seat 0 is asked again")
	t.check(table.clients().is_empty() and table.empty_since() == 500.0, "nobody connected, so it waits")
	var info := table.info_for(0)
	t.check(info["seats"][1]["name"] == "Lan" and info["seats"][3]["level"] == "HARD" and info["timer"] == 60,
		"names, levels and the timer kept")
	t.check(info["seats"][0]["away"] and info["seats"][1]["away"] and info["seats"][2]["away"]
			and not info["seats"][3]["away"], "every person away until they rejoin, the AI not")

	_views = {}
	_tables = {}
	_send(11, TableProtocol.join_message(code, "Hieu", KEY_1), 510.0)
	_send(12, TableProtocol.join_message(code, "Lan", KEY_2), 510.0)
	_send(13, TableProtocol.join_message(code, "Minh", KEY_3), 510.0)
	t.check(_views.has(11) and _views.has(12) and _views.has(13) and _views[12].seat == 1,
		"everyone rejoins with their device key")
	_play_by_views([11, 12, 13], 510.0, 0.0)
	t.check(game.phase() == FINISHED, "and the game plays to its end")
	t.check(not FileAccess.file_exists(store.path(code)), "whose file then goes")


func _test_a_bad_file_is_set_aside(t) -> void:
	t.section("rejoin: a file that does not read is set aside, never stopping the server")
	_remove_scratch()
	_fresh_keyed()
	var store := TableStore.new(SCRATCH)
	_lobby.store = store
	var code := _keyed_table(0)
	_play_turns([1, 2, 3], 2)
	var good := FileAccess.get_file_as_string(store.path(code))
	_write(SCRATCH.path_join("BCDF.json"), "{ not json")
	_write(SCRATCH.path_join("CDFG.json"), good)
	var tampered: Dictionary = JSON.parse_string(good)
	tampered["code"] = "DFGH"
	(tampered["game"]["decisions"] as Array)[0]["card"] = "palace"
	_write(SCRATCH.path_join("DFGH.json"), JSON.stringify(tampered))
	var keyless: Dictionary = JSON.parse_string(good)
	keyless["code"] = "FGHJ"
	keyless["keys"] = ["x", "", "", ""]
	_write(SCRATCH.path_join("FGHJ.json"), JSON.stringify(keyless))
	var reader := TableStore.new(SCRATCH)
	var tables := reader.read_all(0.0)
	t.check(tables.size() == 1 and tables[0].code == code, "the good table is read (%d)" % tables.size())
	t.check(reader.problems.size() == 4, "four set aside: %s" % [reader.problems])
	var reasons := "\n".join(reader.problems)
	t.check(reasons.contains("BCDF.json: not JSON"), "junk")
	t.check(reasons.contains("CDFG.json: named for another table"), "a file under another table's name")
	t.check(reasons.contains("DFGH.json: the game does not replay"), "a game that does not replay")
	t.check(reasons.contains("FGHJ.json: seat 0's key is not one"), "a key that is not one")
	t.check(FileAccess.file_exists(SCRATCH.path_join("BCDF.json.bad")) and not FileAccess.file_exists(SCRATCH.path_join("BCDF.json")),
		"renamed .bad, so they are reported once")
	t.check(TableStore.new(SCRATCH).read_all(0.0).size() == 1 and reader.problems.size() == 4,
		"and the next start reads only the good one")


func _test_versions(t) -> void:
	t.section("versions: each side says which needs updating")
	var old_join := JSON.stringify({"v": Protocol.VERSION - 1, "type": "join", "code": "KPRT", "name": "Lan"})
	var server_side := TableProtocol.read_request(old_join)
	t.check(not server_side.is_ok() and server_side.reason.contains("your game is older") \
			and server_side.reason.contains("update your game"), "the server, to an old game: %s" % server_side.reason)
	var new_join := JSON.stringify({"v": Protocol.VERSION + 1, "type": "join", "code": "KPRT", "name": "Lan"})
	t.check(TableProtocol.read_request(new_join).reason.contains("the server needs an update"),
		"the server, to a newer game: %s" % TableProtocol.read_request(new_join).reason)
	var old_table := JSON.stringify({"v": Protocol.VERSION - 1, "type": "table"})
	t.check(Protocol.read_server(old_table).reason.contains("the server has an older version"),
		"a device, from an old server: %s" % Protocol.read_server(old_table).reason)
	var new_table := JSON.stringify({"v": Protocol.VERSION + 1, "type": "table"})
	t.check(Protocol.read_server(new_table).reason.contains("update this game"),
		"a device, from a newer server: %s" % Protocol.read_server(new_table).reason)
	var any_refusal := JSON.stringify({"v": Protocol.VERSION + 5, "type": "refused", "reason": "update your game"})
	var read := Protocol.read_server(any_refusal)
	t.check(read.is_ok() and read.type == Protocol.TYPE_REFUSED and read.refusal == "update your game",
		"a refusal is read whatever its version, so a device can show why it was turned away")
	_fresh_keyed()
	_send(1, old_join)
	t.check(_last_refusal(1).contains("update your game"), "and the server's refusal reaches the device")


# --- machinery ------------------------------------------------------------------

func _fresh_keyed() -> void:
	_fresh()
	_texts = []


## A started four-seat table with no limit: clients 1-3, each with a key, at
## seats 0-2, and a Medium AI.
func _keyed_table(timer: int) -> String:
	_send(1, TableProtocol.create_message("Hieu", 4, timer, ["open", "open", "MEDIUM"] as Array[String], KEY_1))
	var code: String = _tables[1]["code"]
	_send(2, TableProtocol.join_message(code, "Lan", KEY_2))
	_send(3, TableProtocol.join_message(code, "Minh", KEY_3))
	_send(1, TableProtocol.start_message())
	return code


## `turns` whole rounds of picks, each client from its own view.
func _play_turns(clients: Array, turns: int) -> void:
	for turn in turns:
		for client: int in clients:
			var view: SeatView = _views.get(client)
			if view != null and view.waiting_on.has(view.seat):
				_send(client, _pick_from_view(client))


func _deliver(out: Array[Dictionary]) -> Array[Dictionary]:
	for message in out:
		_texts.append(message["text"])
	return super(out)


func _remove_scratch() -> void:
	if not DirAccess.dir_exists_absolute(SCRATCH):
		return
	for file_name in DirAccess.get_files_at(SCRATCH):
		DirAccess.remove_absolute(SCRATCH.path_join(file_name))


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()
