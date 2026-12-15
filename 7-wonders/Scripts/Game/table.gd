class_name Table
extends RefCounted

## One table on the server (session ON3): its seats, its host, its timer and,
## once started, its `Match`. No sockets and no clock of its own: the time
## comes in with every call, and every call returns the messages to send, as
## `{"to": client, "text": json}` -- so a whole game, timeouts and all, plays
## in the suite in no time at all. `Lobby` routes to it.
##
## ## Seats
##
## Each seat is open, a person (by name, with the client they play from), or
## an AI at a difficulty. The host sits at seat 0 and sets the others; people
## who join take the first open seat. It starts only when no seat is open.
##
## ## The timer
##
## One deadline per turn, shared by every seat that has not picked, set when
## the turn begins; a dig or a seventh card gets a full timer of its own.
## When it passes, `tick()` makes each owed decision the timeout's way
## (`Match.act_for(TIMEOUT)`: the leftmost card sold, a dig declined). A timer
## of 0 is no limit.
##
## ## Someone leaves mid-game
##
## Their seat is marked away and played by the Medium stand-in at once, so a
## table with no time limit cannot freeze waiting for someone who has gone.
##
## ## Coming back (ON6)
##
## A join from the device whose key a seat holds takes the seat back
## (`seat_for_key()`, `rejoin()`), and the stand-in stops. **While nobody is
## connected the game waits**: no stand-in, no timer. Otherwise a table of
## one person and AIs would play itself to the end the moment that person's
## connection dropped, and so would every table after a server restart. The
## clock starts afresh when someone comes back.
##
## ## Kept on disk (ON6)
##
## A started table is `to_dict()`: its seats, names, keys and levels, and the
## game as a `SavedGame` -- the seed and every decision. `from_dict()` builds
## it again after a restart, every person away until they rejoin. A pick in
## a turn that had not resolved is not in the save, so that seat is asked
## again.

enum Kind { OPEN, HUMAN, AI }

const NO_CLIENT := -1

var code := ""
var player_count := 0
## Seconds per turn; 0 for no limit.
var timer := 0
## Played with the Leaders expansion (LD7c2).
var leaders := false

var _kinds: Array[Kind] = []
var _names: Array[String] = []
var _levels: Array[int] = []
var _clients: Array[int] = []
var _keys: Array[String] = []
var _away: Array[bool] = []
## Per seat: has asked for a rematch of the finished game (2026-10-26).
var _rematch: Array[bool] = []
var _match: Match = null
var _deadline := -1.0
var _deadline_key := ""
## When the last person left a started table; -1 while someone is at it.
var _empty_since := -1.0



## A new table, its host at seat 0 and `seats` (one "open" or difficulty
## name per other seat, as `TableProtocol` checked them) for the rest.
static func create(p_code: String, host: int, host_name: String, players: int, p_timer: int,
		seats: Array, host_key := "", p_leaders := false) -> Table:
	var table := Table.new()
	table.code = p_code
	table.leaders = p_leaders
	table.player_count = players
	table.timer = p_timer
	for seat in players:
		table._kinds.append(Kind.OPEN)
		table._names.append("")
		table._levels.append(AiPlayer.Difficulty.MEDIUM)
		table._clients.append(NO_CLIENT)
		table._keys.append("")
		table._away.append(false)
		table._rematch.append(false)
	table._sit(0, host, host_name, host_key)
	for seat in range(1, players):
		table._set_seat(seat, seats[seat - 1])
	return table


## A started table rebuilt after a restart, from what `to_dict()` kept and
## `TableStore` checked: every person away and not connected, so the game
## waits until someone rejoins.
static func restored(p_code: String, p_timer: int, kinds: Array[Kind], names: Array[String],
		levels: Array[int], keys: Array[String], game: Match, now: float) -> Table:
	var table := Table.new()
	table.code = p_code
	table.player_count = kinds.size()
	table.timer = p_timer
	table._kinds = kinds
	table._names = names
	table._levels = levels
	table._keys = keys
	for seat in kinds.size():
		table._clients.append(NO_CLIENT)
		table._away.append(kinds[seat] == Kind.HUMAN)
		table._rematch.append(false)
	table.leaders = game.leaders_on()
	table._match = game
	table._empty_since = now
	return table


## What a restart needs to rebuild a started table: its seats and the game
## as a `SavedGame`. Keys are in it; the file stays on the server.
func to_dict() -> Dictionary:
	return {"code": code, "timer": timer, "kinds": _kinds.map(func(kind: Kind) -> String: return Kind.find_key(kind)),
		"names": _names.duplicate(), "levels": _levels.duplicate(), "keys": _keys.duplicate(),
		"game": SavedGame.of(_match).to_dict()}


# --- reading ------------------------------------------------------------------

func host() -> int:
	return _clients[0]


func is_started() -> bool:
	return _match != null


## The live game, once started. For tests and diagnostics.
func game() -> Match:
	return _match


func seat_of(client: int) -> int:
	return _clients.find(client)


## The client playing `seat`, or `NO_CLIENT`.
func client_at(seat: int) -> int:
	return _clients[seat]


## The person's seat whose device key is `key`; -1 for none, or no key.
func seat_for_key(key: String) -> int:
	if key == "":
		return -1
	for seat in player_count:
		if _kinds[seat] == Kind.HUMAN and _keys[seat] == key:
			return seat
	return -1


func is_finished() -> bool:
	return is_started() and _match.phase() == Match.Phase.FINISHED


## When the last person left the started game; -1 while anyone is at it.
func empty_since() -> float:
	return _empty_since


## How many decisions the game has made: the save changes when this does.
func decision_count() -> int:
	return _match.decision_count() if is_started() else 0


## Every client still at the table.
func clients() -> Array[int]:
	var connected: Array[int] = []
	for client in _clients:
		if client != NO_CLIENT:
			connected.append(client)
	return connected


func has_open_seat() -> bool:
	return _kinds.has(Kind.OPEN)


func has_name(name: String) -> bool:
	for index in player_count:
		if _kinds[index] == Kind.HUMAN and _names[index].to_lower() == name.to_lower():
			return true
	return false


## The table as `seat` sees it, for `TableProtocol.table_message()`.
func info_for(seat: int) -> Dictionary:
	var seats := []
	for index in player_count:
		seats.append({"kind": [TableProtocol.KIND_OPEN, TableProtocol.KIND_HUMAN, TableProtocol.KIND_AI][_kinds[index]],
			"name": _names[index],
			"level": AiPlayer.Difficulty.find_key(_levels[index]) if _kinds[index] == Kind.AI else "",
			"away": _away[index], "rematch": _rematch[index]})
	return {"code": code, "players": player_count, "timer": timer, "you": seat, "started": is_started(),
		"seats": seats, "leaders": leaders}


# --- before the start -----------------------------------------------------------

## Seats `client` at the first open seat. Returns why not, or "".
func join(client: int, name: String, key := "") -> String:
	if is_started():
		return "that table has already started"
	if has_name(name):
		return "someone at that table is already called %s" % name
	if seat_for_key(key) >= 0:
		return "this device already has a seat at that table"
	var seat := _kinds.find(Kind.OPEN)
	if seat < 0:
		return "that table is full"
	_sit(seat, client, name, key)
	return ""


## The host sets a seat other than their own to open or an AI. Why not, or "".
func set_seat(client: int, seat: int, choice: String) -> String:
	if client != host():
		return "only the host sets the seats"
	if is_started():
		return "the game has started"
	if seat >= player_count:
		return "this table has %d seats" % player_count
	if _kinds[seat] == Kind.HUMAN:
		return "%s sits there" % _names[seat]
	_set_seat(seat, choice)
	return ""


## Starts the game on `seed_value`. Why not, or "".
func start(client: int, seed_value: int, now: float) -> String:
	if client != host():
		return "only the host starts the game"
	if is_started():
		return "the game has already started"
	if has_open_seat():
		return "every seat needs a player or an AI first"
	var humans: Array[int] = []
	for seat in player_count:
		if _kinds[seat] == Kind.HUMAN:
			humans.append(seat)
	_match = Match.create_table(player_count, humans, _levels, seed_value, leaders)
	_update_deadline(now)
	return ""


# --- messages out -------------------------------------------------------------

## Everyone at the table, told how it stands.
func table_messages() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for seat in player_count:
		if _clients[seat] != NO_CLIENT:
			out.append({"to": _clients[seat], "text": TableProtocol.table_message(info_for(seat))})
	return out


## Every person at the table, sent their view after `reports`.
func view_messages(reports: Array[TurnReport], now: float) -> Array[Dictionary]:
	var events: Array[GameEvent] = []
	var age_ended := 0
	for report in reports:
		events.append_array(report.events)
		if report.age_ended > 0:
			age_ended = report.age_ended
	var out: Array[Dictionary] = []
	for seat in player_count:
		if _clients[seat] != NO_CLIENT:
			out.append({"to": _clients[seat], "text": Protocol.view_message(SeatView.of(_match, seat),
				events, age_ended, seconds_left(seat, now))})
	return out


## Whole seconds `seat` has left to decide, or -1: no limit, or nothing owed.
func seconds_left(seat: int, now: float) -> int:
	if _deadline < 0.0 or not _match.waiting_on().has(seat):
		return -1
	return maxi(0, ceili(_deadline - now))


# --- during the game ------------------------------------------------------------

## A pick from `client`. Messages out: everyone's views, or a refusal to them.
func pick(client: int, text: String, now: float) -> Array[Dictionary]:
	var seat := seat_of(client)
	var received := Protocol.read_pick(text, seat)
	if not received.is_ok():
		return [{"to": client, "text": Protocol.refusal_message(received.reason)}] as Array[Dictionary]
	var report := SavedGame.play(_match, received.decision)
	if not report.ok:
		return [{"to": client, "text": Protocol.refusal_message("; ".join(report.errors))}] as Array[Dictionary]
	var reports: Array[TurnReport] = [report]
	reports.append_array(_after_step(now))
	return view_messages(reports, now)


## The clock moved on: make every decision whose time is up. Not while
## nobody is at the table: it waits for them.
func tick(now: float) -> Array[Dictionary]:
	if not is_started() or _deadline < 0.0 or now < _deadline or clients().is_empty():
		return []
	var reports: Array[TurnReport] = []
	for seat in _match.waiting_on():
		if _match.waiting_on().has(seat):
			reports.append(_match.act_for(seat, Match.Proxy.TIMEOUT))
	reports.append_array(_after_step(now))
	return view_messages(reports, now)


## `client` left or dropped. Before the start their seat opens again; after
## it, the stand-in plays it. Returns the messages for everyone left.
func leave(client: int, now: float) -> Array[Dictionary]:
	var seat := seat_of(client)
	if seat < 0:
		return []
	_clients[seat] = NO_CLIENT
	if not is_started():
		_kinds[seat] = Kind.OPEN
		_names[seat] = ""
		return table_messages()
	_away[seat] = true
	if clients().is_empty():
		_empty_since = now
	var out := table_messages()
	out.append_array(view_messages(_after_step(now), now))
	return out


## `client` takes back `seat`, the seat of its device's key, in a started
## game. Whoever held it before -- the same device's dead connection -- is
## let go; `Lobby` forgets them. Everyone is told, and the rejoiner gets
## their view.
func rejoin(client: int, seat: int, now: float) -> Array[Dictionary]:
	var was_empty := clients().is_empty()
	_clients[seat] = client
	_away[seat] = false
	_empty_since = -1.0
	if was_empty:
		# The game waited while nobody was here; the clock starts afresh.
		_deadline_key = ""
	var out := table_messages()
	out.append_array(view_messages(_after_step(now), now))
	return out


# --- after the game -----------------------------------------------------------

## `client` asks to play again (2026-10-26). Why not, or "". The new game
## waits for everyone still at the table -- see `can_rematch()`.
func ask_rematch(client: int) -> String:
	if not is_finished():
		return "the game is not over"
	var seat := seat_of(client)
	if seat < 0:
		return "you are not at this table"
	_rematch[seat] = true
	return ""


## Whether every person still at the finished table has asked to play again.
## Those who left do not hold it up: an AI will take their seat.
func can_rematch() -> bool:
	if not is_finished() or clients().is_empty():
		return false
	for seat in player_count:
		if _clients[seat] != NO_CLIENT and not _rematch[seat]:
			return false
	return true


## The new game, on `seed_value`: the same seats, AI levels and timer, new
## wonders and cards. A person who left is replaced by a Medium AI, their
## name and device key let go -- the seat is no longer theirs to rejoin.
## The votes start afresh. Call only when `can_rematch()`.
func rematch(seed_value: int, now: float) -> void:
	var humans: Array[int] = []
	for seat in player_count:
		if _kinds[seat] == Kind.HUMAN and _clients[seat] == NO_CLIENT:
			_kinds[seat] = Kind.AI
			_levels[seat] = AiPlayer.Difficulty.MEDIUM
			_names[seat] = ""
			_keys[seat] = ""
		if _kinds[seat] == Kind.HUMAN:
			humans.append(seat)
		_away[seat] = false
		_rematch[seat] = false
	_match = Match.create_table(player_count, humans, _levels, seed_value, leaders)
	_empty_since = -1.0
	_deadline_key = ""
	_update_deadline(now)


## After any step: away seats played by the stand-in, then the deadline.
## Nobody at the table, nothing played: the game waits for them.
func _after_step(now: float) -> Array[TurnReport]:
	var reports: Array[TurnReport] = []
	var played := not clients().is_empty()
	while played and _match.phase() != Match.Phase.FINISHED:
		played = false
		for seat in _match.waiting_on():
			if _away[seat] and _match.waiting_on().has(seat):
				reports.append(_match.act_for(seat, Match.Proxy.STAND_IN))
				played = true
	_update_deadline(now)
	return reports


## A new deadline whenever a new set of decisions begins: a turn, a dig, a
## seventh card, a draft round. Picks within a turn do not move it. The
## decisions so far are in the key because the four draft rounds share one
## age, turn and phase (LD7c2): a round's decisions are recorded as it
## resolves, so each round starts a fresh deadline.
func _update_deadline(now: float) -> void:
	var key := "%d/%d/%d/%d" % [_match.age(), _match.turn(), _match.phase(), _match.decision_count()]
	if key == _deadline_key:
		return
	_deadline_key = key
	_deadline = now + timer if timer > 0 and _match.phase() != Match.Phase.FINISHED else -1.0


func _sit(seat: int, client: int, name: String, key: String) -> void:
	_kinds[seat] = Kind.HUMAN
	_names[seat] = name
	_clients[seat] = client
	_keys[seat] = key


func _set_seat(seat: int, choice: String) -> void:
	if choice == TableProtocol.OPEN:
		_kinds[seat] = Kind.OPEN
		return
	_kinds[seat] = Kind.AI
	_levels[seat] = AiPlayer.Difficulty[choice]
