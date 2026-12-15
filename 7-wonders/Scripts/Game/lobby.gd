class_name Lobby
extends RefCounted

## Every table on the server, and which client sits at which (session ON3).
##
## The server's whole game logic sits behind three calls, each given the
## time and each returning the messages to send, as `{"to": client, "text":
## json}`:
##
##   receive(client, text, now)   -- a message arrived
##   tick(now)                    -- the clock moved on (turn timers)
##   disconnected(client, now)    -- a connection closed
##
## A client is whatever number the connection layer (ON4) gives a
## connection; nothing here knows what a socket is. Room codes and each
## game's seed come from the generator handed in, so a test can replay a
## whole evening of tables exactly.
##
## ## Dropping out and coming back (ON6)
##
## A started game outlives its players' connections: a join from a device
## whose key holds a seat takes the seat back (`Table.rejoin()`), and a table
## nobody is connected to waits for them rather than being dropped -- for
## `ABANDONED_SECONDS`, then it goes. Given a `TableStore`, every started
## table is written to disk after each of its decisions, so a restarted
## server `restore()`s them.

## How long a started game nobody is connected to is kept: an hour.
const ABANDONED_SECONDS := 3600.0

## Where started tables are kept; null keeps nothing (most tests).
var store: TableStore = null

var _rng: SeededRng
## Room code to `Table`.
var _tables := {}
## Client to the room code of the table they are at.
var _table_of := {}
## Room code to the decision count last written to the store.
var _saved := {}


func _init(rng: SeededRng) -> void:
	_rng = rng


## Tables read back after a restart (`TableStore.read_all()`), each waiting
## for its players. A code already in use here is skipped.
func restore(tables: Array[Table]) -> void:
	for table in tables:
		if not _tables.has(table.code):
			_tables[table.code] = table
			_saved[table.code] = table.decision_count()


## The table with `code`, or null. For tests and diagnostics.
func table(code: String) -> Table:
	return _tables.get(code)


func table_count() -> int:
	return _tables.size()


## A message from `client`.
func receive(client: int, text: String, now: float) -> Array[Dictionary]:
	var out := _receive(client, text, now)
	_save_changes()
	return out


func _receive(client: int, text: String, now: float) -> Array[Dictionary]:
	var envelope := Protocol.parse(text, Protocol.MAX_PICK_BYTES)
	if not envelope.is_ok():
		return _refuse(client, envelope.reason)
	var type := str(envelope.decision["type"])
	if type in [Protocol.TYPE_MOVE, Protocol.TYPE_SEVENTH, Protocol.TYPE_DIG] or LeaderProtocol.FIELDS.has(type):
		var at := _table_for(client)
		if at == null or not at.is_started():
			return _refuse(client, "you are not in a game")
		return at.pick(client, text, now)

	var request := TableProtocol.read_request(text)
	if not request.is_ok():
		return _refuse(client, request.reason)
	var d := request.decision
	match request.type:
		TableProtocol.TYPE_CREATE:
			if _table_for(client) != null:
				return _refuse(client, "you are already at a table")
			var code := _new_code()
			var created := Table.create(code, client, d["name"], d["players"], d["timer"], d["seats"], d["key"],
				d.get("leaders", false))
			_tables[code] = created
			_table_of[client] = code
			return created.table_messages()
		TableProtocol.TYPE_JOIN:
			if _table_for(client) != null:
				return _refuse(client, "you are already at a table")
			var wanted: Table = _tables.get(d["code"])
			if wanted == null:
				return _refuse(client, "there is no table %s" % d["code"])
			var seat := wanted.seat_for_key(d["key"]) if wanted.is_started() else -1
			if seat >= 0:
				return _rejoin(client, wanted, seat, now)
			var why := wanted.join(client, d["name"], d["key"])
			if why != "":
				return _refuse(client, why)
			_table_of[client] = wanted.code
			return wanted.table_messages()
		TableProtocol.TYPE_SEAT:
			var at := _table_for(client)
			if at == null:
				return _refuse(client, "you are not at a table")
			var why := at.set_seat(client, d["seat"], d["as"])
			return _refuse(client, why) if why != "" else at.table_messages()
		TableProtocol.TYPE_START:
			var at := _table_for(client)
			if at == null:
				return _refuse(client, "you are not at a table")
			var why := at.start(client, _rng.randi_range(0, 999_999), now)
			if why != "":
				return _refuse(client, why)
			var out := at.table_messages()
			out.append_array(at.view_messages([] as Array[TurnReport], now))
			return out
		TableProtocol.TYPE_REMATCH:
			var at := _table_for(client)
			if at == null:
				return _refuse(client, "you are not at a table")
			var why := at.ask_rematch(client)
			if why != "":
				return _refuse(client, why)
			return _rematch_if_ready(at, now)
	# TableProtocol.TYPE_LEAVE
	return _leave(client, now)


## Every table whose timer ran out plays on; a game abandoned for
## `ABANDONED_SECONDS` is dropped.
func tick(now: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for code: String in _tables.keys():
		var table: Table = _tables[code]
		if table.empty_since() >= 0.0 and now - table.empty_since() >= ABANDONED_SECONDS:
			_drop(code)
			continue
		out.append_array(table.tick(now))
	_save_changes()
	return out


## A connection closed: the same as leaving.
func disconnected(client: int, now: float) -> Array[Dictionary]:
	var out := _leave(client, now)
	_save_changes()
	return out


## `client` takes back `seat` at `table`. The seat's old connection, if the
## server still thinks it open, is told and forgotten.
func _rejoin(client: int, table: Table, seat: int, now: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var old := table.client_at(seat)
	if old != Table.NO_CLIENT:
		_table_of.erase(old)
		out.append({"to": old, "text": TableProtocol.closed_message("you rejoined this table from another connection")})
	_table_of[client] = table.code
	out.append_array(table.rejoin(client, seat, now))
	return out


## `client` leaves their table. A host leaving before the start closes it;
## a table nobody is left at is dropped, unless its game is under way: that
## waits for its players to rejoin.
func _leave(client: int, now: float) -> Array[Dictionary]:
	var at := _table_for(client)
	if at == null:
		return []
	_table_of.erase(client)
	var closing := client == at.host() and not at.is_started()
	var out := at.leave(client, now)
	if closing:
		out = []
		for other in at.clients():
			_table_of.erase(other)
			out.append({"to": other, "text": TableProtocol.closed_message("the host left, so the table closed")})
		_drop(at.code)
	elif at.clients().is_empty() and (not at.is_started() or at.is_finished()):
		_drop(at.code)
	elif at.can_rematch():
		# The one who left was the last not yet asking to play again.
		out.append_array(_rematch_if_ready(at, now))
	return out


## Everyone at `at` told who asks for a rematch; once all still there have,
## the new game starts and they are sent its first views (2026-10-26).
func _rematch_if_ready(at: Table, now: float) -> Array[Dictionary]:
	if at.can_rematch():
		at.rematch(_rng.randi_range(0, 999_999), now)
		var out := at.table_messages()
		out.append_array(at.view_messages([] as Array[TurnReport], now))
		return out
	return at.table_messages()


## Forgets a table, and its file.
func _drop(code: String) -> void:
	_tables.erase(code)
	_saved.erase(code)
	if store != null:
		store.delete(code)


## Writes every started table whose game has moved on since it was last
## written; a finished game's file goes, as there is nothing to resume.
func _save_changes() -> void:
	if store == null:
		return
	for code: String in _tables:
		var table: Table = _tables[code]
		if not table.is_started():
			continue
		if table.is_finished():
			if _saved.get(code) != -1:
				store.delete(code)
				_saved[code] = -1
			continue
		var count := table.decision_count()
		if _saved.get(code) != count:
			store.write(table)
			_saved[code] = count


func _table_for(client: int) -> Table:
	return _tables.get(_table_of.get(client, ""))


## A room code no table has.
func _new_code() -> String:
	while true:
		var code := ""
		for index in TableProtocol.CODE_LENGTH:
			code += TableProtocol.CODE_LETTERS[_rng.randi_range(0, TableProtocol.CODE_LETTERS.length() - 1)]
		if not _tables.has(code):
			return code
	return ""


func _refuse(client: int, why: String) -> Array[Dictionary]:
	return [{"to": client, "text": Protocol.refusal_message(why)}] as Array[Dictionary]
