class_name LobbyTest
extends RefCounted

## `Lobby` and `Table` -- tables made, filled and played by message alone,
## the clock handed in (session ON3).
##
## Each test is a little evening at the server: clients are numbers, every
## message they send is JSON text, and everything the lobby sends back is
## read the way a device reads it (`Protocol.read_server()`) into what that
## client last saw -- its table, its view, its refusals. A client plays from
## its own latest view, never from the game.

const MEDIUM := AiPlayer.Difficulty.MEDIUM
const FINISHED := Match.Phase.FINISHED
const AWAITING_MOVE := Match.Phase.AWAITING_MOVE
const AWAITING_DIG := Match.Phase.AWAITING_DIG
const AWAITING_SEVENTH := Match.Phase.AWAITING_SEVENTH

var _lobby: Lobby = null
## What each client last received.
var _views := {}
var _seconds := {}
var _tables := {}
var _refusals := {}
var _closed := {}
var _unreadable: Array[String] = []
var _refused_total := 0


func run(t) -> void:
	_test_a_table_is_made_and_filled(t)
	_test_a_start_needs_every_seat(t)
	_test_a_whole_game_by_message(t)
	_test_timeouts_at_60_seconds(t)
	_test_a_table_with_no_limit(t)
	_test_someone_leaves_mid_game(t)
	_test_the_host_leaves_before_the_start(t)
	_test_what_is_refused(t)
	t.check(_unreadable.is_empty(), "every message the lobby sent could be read: %s" % "; ".join(_unreadable))


func _test_a_table_is_made_and_filled(t) -> void:
	t.section("lobby: a table made with a room code, and joined by it")
	_fresh()
	_send(1, TableProtocol.create_message("Hieu", 4, 60, ["open", "open", "HARD"] as Array[String]))
	var table: Dictionary = _tables.get(1, {})
	t.check(not table.is_empty() and TableProtocol.is_code(table["code"]), "the host is told the room code: %s" % table.get("code"))
	t.check(table.get("you") == 0 and table.get("timer") == 60 and table.get("started") == false,
		"sitting at seat 0, 60 s a turn, not started")
	t.check(_kinds(table) == ["human", "open", "open", "ai"] and table["seats"][3]["level"] == "HARD",
		"with the seats the host chose")
	var code: String = table.get("code", "")
	_send(2, TableProtocol.join_message(code, "Lan"))
	t.check(_tables.get(2, {}).get("you") == 1 and _tables[1]["seats"][1]["name"] == "Lan",
		"a friend joins by the code, takes the first open seat, and the host sees it")
	_send(3, TableProtocol.join_message(code, "  lan "))
	t.check(_last_refusal(3).contains("already called"), "a name taken at the table is refused, whatever its case")
	_send(3, TableProtocol.join_message("ZZZZ", "Minh"))
	t.check(_last_refusal(3).contains("no table"), "so is a code no table has")
	_send(3, TableProtocol.join_message(code, "Minh"))
	_send(4, TableProtocol.join_message(code, "Tuan"))
	t.check(_tables.get(3, {}).get("you") == 2 and _last_refusal(4).contains("full"),
		"the last open seat fills, and then the table is full")


func _test_a_start_needs_every_seat(t) -> void:
	t.section("lobby: the start is refused while a seat is open")
	_fresh()
	_send(1, TableProtocol.create_message("Hieu", 3, 0, ["open", "EASY"] as Array[String]))
	var code: String = _tables[1]["code"]
	_send(1, TableProtocol.start_message())
	t.check(_last_refusal(1).contains("every seat"), "the host cannot start with a seat open: %s" % _last_refusal(1))
	t.check(not _lobby.table(code).is_started(), "and it has not started")
	_send(2, TableProtocol.join_message(code, "Lan"))
	_send(2, TableProtocol.start_message())
	t.check(_last_refusal(2).contains("host"), "a guest cannot start it")
	_send(2, TableProtocol.seat_message(2, "HARD"))
	t.check(_last_refusal(2).contains("host") and _tables[1]["seats"][2]["level"] == "EASY", "or set a seat")
	_send(1, TableProtocol.seat_message(1, "HARD"))
	t.check(_last_refusal(1).contains("Lan sits there"), "the host cannot turn a person into an AI")
	_send(1, TableProtocol.seat_message(2, "MEDIUM"))
	t.check(_tables[1]["seats"][2]["level"] == "MEDIUM", "but can change an AI seat")
	_send(1, TableProtocol.start_message())
	t.check(_lobby.table(code).is_started() and _tables[1]["started"] == true and _tables[2]["started"] == true,
		"every seat taken, the host starts it, and both are told")
	t.check(_views.has(1) and _views.has(2) and (_views[2] as SeatView).seat == 1 and (_views[2] as SeatView).hand.size() == 7,
		"each person gets their own first view")
	_send(3, TableProtocol.join_message(code, "Minh"))
	t.check(_last_refusal(3).contains("started"), "nobody joins a table that has started")


func _test_a_whole_game_by_message(t) -> void:
	t.section("lobby: a whole game played through the lobby by message alone")
	_fresh()
	var code := _table_of_three_and_an_ai(60)
	var refused_before := _refused_total
	var sent := _play_by_views([1, 2, 3], 0.0, 0.0)
	var game := _lobby.table(code).game()
	t.check(game.phase() == FINISHED, "the game reaches its end (%d picks sent)" % sent)
	t.check(_refused_total == refused_before, "and not one pick was refused")
	var results := 0
	for client in [1, 2, 3]:
		if _views.has(client) and (_views[client] as SeatView).standings != null:
			results += 1
	t.check(results == 3, "every player is sent the standings (%d of 3)" % results)
	var sales := 0
	for decision in game.decisions():
		sales += 1 if decision.get("action") == "DISCARD_FOR_COINS" else 0
	t.check(sales < game.decisions().size(), "the players' own picks were played, not the timer's")


func _test_timeouts_at_60_seconds(t) -> void:
	t.section("lobby: at 60 s a turn, the timer plays whoever has not picked")
	_fresh()
	var code := _table_of_three_and_an_ai(60)
	var game := _lobby.table(code).game()
	t.check(_seconds.get(1) == 60 and _seconds.get(2) == 60, "each player is told they have 60 seconds")
	t.check(_deliver(_lobby.tick(59.9)).is_empty() and game.turn() == 1, "at 59.9 s nothing has happened")

	# Seat 1 picks at 30 s; the others are left to the timer.
	var picked := _pick_from_view(2)
	_send(2, picked, 30.0)
	t.check(_seconds.get(1) == 30, "a pick at 30 s tells the others they have 30 left (%s)" % _seconds.get(1))
	t.check(_seconds.get(2) == -1, "and the one who picked that they owe nothing")
	var hands := [game.hand_of(0)[0], game.hand_of(2)[0]]
	_deliver(_lobby.tick(60.0))
	t.check(game.turn() == 2, "at 60 s the turn is played")
	var first_turn := game.decisions().slice(0, 3)
	t.check(first_turn[0]["action"] == "DISCARD_FOR_COINS" and first_turn[0]["card"] == String(hands[0].id)
		and first_turn[2]["action"] == "DISCARD_FOR_COINS" and first_turn[2]["card"] == String(hands[1].id),
		"the two who did not pick sold their leftmost card")
	t.check(JSON.stringify(first_turn[1]).contains(str(JSON.parse_string(picked)["card"])),
		"the one who did keeps their pick")
	t.check(_seconds.get(1) == 60, "and the next turn starts a fresh 60 seconds")

	# Nobody picks again: the timer alone plays the game to its end.
	var now := 60.0
	var ticks := 0
	while game.phase() != FINISHED and ticks < 200:
		now += 60.0
		ticks += 1
		_deliver(_lobby.tick(now))
	t.check(game.phase() == FINISHED, "the timer alone finishes the game (%d more timeouts)" % ticks)
	var only_timer := true
	for decision in game.decisions().slice(3):
		only_timer = only_timer and (decision["action"] == "DISCARD_FOR_COINS"
			or decision["kind"] == "dig" and decision["card"] == "")
	t.check(only_timer, "every decision it made was a sale or a declined dig")


func _test_a_table_with_no_limit(t) -> void:
	t.section("lobby: a table with no limit waits as long as it takes")
	_fresh()
	var code := _table_of_three_and_an_ai(0)
	var game := _lobby.table(code).game()
	t.check(_seconds.get(1) == -1, "nobody is given a time")
	t.check(_deliver(_lobby.tick(1_000_000.0)).is_empty() and game.turn() == 1 and game.waiting_on() == [0, 1, 2],
		"a million seconds later, nothing has moved")
	_play_by_views([1, 2, 3], 1_000_000.0, 0.0)
	t.check(game.phase() == FINISHED, "and the players finish it in their own time")


func _test_someone_leaves_mid_game(t) -> void:
	t.section("lobby: someone who leaves mid-game is played by the stand-in")
	_fresh()
	var code := _table_of_three_and_an_ai(0)
	var game := _lobby.table(code).game()
	_send(3, TableProtocol.leave_message())
	t.check(_tables[1]["seats"][2]["away"] == true, "the others see the seat marked away")
	_disconnect(2)
	t.check(_tables[1]["seats"][1]["away"] == true, "a dropped connection is the same")
	_play_by_views([1], 0.0, 0.0)
	t.check(game.phase() == FINISHED, "one person left can still finish, with no time limit")
	var others := 0
	for decision in game.decisions():
		others += 1 if decision["seat"] != 0 else 0
	t.check(others > 30, "the stand-in played the two empty seats (%d decisions)" % others)
	_send(1, TableProtocol.leave_message())
	t.check(_lobby.table(code) == null, "and a table nobody is left at is dropped")


func _test_the_host_leaves_before_the_start(t) -> void:
	t.section("lobby: the host leaving before the start closes the table")
	_fresh()
	_send(1, TableProtocol.create_message("Hieu", 3, 60, ["open", "open"] as Array[String]))
	var code: String = _tables[1]["code"]
	_send(2, TableProtocol.join_message(code, "Lan"))
	_send(3, TableProtocol.join_message(code, "Minh"))
	_send(3, TableProtocol.leave_message())
	t.check(_tables[1]["seats"][2]["kind"] == "open", "a guest leaving opens their seat again")
	_send(1, TableProtocol.leave_message())
	t.check(_closed.has(2) and _lobby.table(code) == null, "the host leaving closes it, and the guest is told why")
	_send(2, TableProtocol.create_message("Lan", 3, 0, ["EASY", "EASY"] as Array[String]))
	t.check(_tables[2]["you"] == 0 and _tables[2]["code"] != code and _lobby.table_count() == 1,
		"and the guest is free to make a table of their own")


func _test_what_is_refused(t) -> void:
	t.section("lobby: out of place and malformed messages are refused")
	_fresh()
	_send(1, "not json")
	t.check(_last_refusal(1).contains("JSON"), "junk")
	_send(1, TableProtocol.start_message())
	t.check(_last_refusal(1).contains("not at a table"), "a start from nowhere")
	_send(1, Protocol.dig_message(null, SeatView.new()))
	t.check(_last_refusal(1).contains("not in a game"), "a pick from nowhere")
	_send(1, TableProtocol.create_message("Hieu", 3, 60, ["open", "open"] as Array[String]))
	_send(1, TableProtocol.create_message("Hieu", 3, 60, ["open", "open"] as Array[String]))
	t.check(_last_refusal(1).contains("already at a table") and _lobby.table_count() == 1, "a second table from the same client")
	_send(1, Protocol.dig_message(null, SeatView.new()))
	t.check(_last_refusal(1).contains("not in a game"), "a pick before the start")


# --- the evening's machinery -------------------------------------------------

func _fresh() -> void:
	_lobby = Lobby.new(SeededRng.new(1))
	_views = {}
	_seconds = {}
	_tables = {}
	_refusals = {}
	_closed = {}


## A started table: clients 1-3 at seats 0-2, a Medium AI at seat 3.
func _table_of_three_and_an_ai(timer: int) -> String:
	_send(1, TableProtocol.create_message("Hieu", 4, timer, ["open", "open", "MEDIUM"] as Array[String]))
	var code: String = _tables[1]["code"]
	_send(2, TableProtocol.join_message(code, "Lan"))
	_send(3, TableProtocol.join_message(code, "Minh"))
	_send(1, TableProtocol.start_message())
	return code


## Sends as `client`. Their refusals so far are cleared first, so a check reads
## only what this message brought back; `_refused_total` keeps the count.
func _send(client: int, text: String, now := 0.0) -> void:
	_refusals[client] = []
	_deliver(_lobby.receive(client, text, now))


func _disconnect(client: int) -> void:
	_deliver(_lobby.disconnected(client, 0.0))


## Reads every message as its device would, into what that client last saw.
func _deliver(out: Array[Dictionary]) -> Array[Dictionary]:
	for message in out:
		var to: int = message["to"]
		var received := Protocol.read_server(message["text"])
		if not received.is_ok():
			_unreadable.append(received.reason)
			continue
		match received.type:
			Protocol.TYPE_VIEW:
				_views[to] = received.view
				_seconds[to] = received.seconds_left
			TableProtocol.TYPE_TABLE:
				_tables[to] = received.table
			TableProtocol.TYPE_CLOSED:
				_closed[to] = received.refusal
			Protocol.TYPE_REFUSED:
				if not _refusals.has(to):
					_refusals[to] = []
				_refusals[to].append(received.refusal)
				_refused_total += 1
	return out


func _last_refusal(client: int) -> String:
	var list: Array = _refusals.get(client, [])
	return list.back() if not list.is_empty() else ""


func _kinds(table: Dictionary) -> Array:
	var kinds := []
	for seat: Dictionary in table["seats"]:
		kinds.append(seat["kind"])
	return kinds


## Each client picks from its own latest view whenever that view says it
## owes a decision, until the game ends. Returns the number of picks sent.
func _play_by_views(clients: Array, now: float, step: float) -> int:
	var sent := 0
	var guard := 0
	while guard < 600:
		guard += 1
		var anyone := false
		for client: int in clients:
			var view: SeatView = _views.get(client)
			if view == null or view.phase == FINISHED or not view.waiting_on.has(view.seat):
				continue
			_send(client, _pick_from_view(client), now)
			now += step
			sent += 1
			anyone = true
		if not anyone:
			break
	return sent


## What a simple player picks from their view: the first legal option,
## paid the first way; the seventh card likewise, or left; the first card a
## dig offers.
func _pick_from_view(client: int) -> String:
	var view: SeatView = _views[client]
	match view.phase:
		AWAITING_DIG:
			return Protocol.dig_message(view.dig[0] if not view.dig.is_empty() else null, view)
		AWAITING_SEVENTH:
			for index in view.seventh_options.size():
				if view.seventh_options[index].is_legal():
					return Protocol.seventh_message(view.seventh_card, view.seventh_ways[index][0], view)
			return Protocol.seventh_message(view.seventh_card, null, view)
	for index in view.options.size():
		if view.options[index].is_legal():
			return Protocol.move_message(view.ways[index][0], view)
	return ""
