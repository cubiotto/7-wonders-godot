class_name LeadersLobbyTest
extends RefCounted

## LD7c2 (docs/19): a Leaders table, played through the lobby by message alone.
##
## Every message the lobby sends is read as a device reads it
## (`Protocol.read_server()`); every pick is chosen from that view and sent as
## text (`LeaderProtocol` and `Protocol`). Then the same table again with
## nobody picking, the timer deciding everything, draft rounds included.

const FINISHED := Match.Phase.FINISHED

var _lobby: Lobby = null
var _views := {}
var _tables := {}
var _seconds := {}
var _unreadable: Array[String] = []
var _refused: Array[String] = []


func run(t) -> void:
	_test_a_whole_game_by_message(t)
	_test_the_timer_plays_it(t)
	_test_the_messages(t)


func _test_a_whole_game_by_message(t) -> void:
	t.section("leaders lobby: a whole Leaders game by message alone")
	var code := _table(60)
	t.check(_tables[1].get("leaders") == true, "the table says it is played with Leaders")
	var sent := 0
	var steps := 0
	var game := _lobby.table(code).game()
	while game.phase() != FINISHED and steps < 800:
		steps += 1
		var picked := false
		for client in [1, 2, 3]:
			var text := _pick_from(_views.get(client))
			if text != "":
				sent += 1
				_send(client, text)
				picked = true
		if not picked:
			break
	t.check(game.leaders_on() and game.phase() == FINISHED, "the game reaches its end (%d picks)" % sent)
	t.check(_refused.is_empty(), "and not one pick was refused: %s" % "; ".join(_refused.slice(0, 3)))
	var kinds := {}
	for decision in game.decisions():
		kinds[decision["kind"]] = true
	t.check(kinds.has("draft") and kinds.has("recruit") and kinds.has("move"),
		"the players drafted, recruited and moved: %s" % [kinds.keys()])
	t.check(_unreadable.is_empty(), "every message could be read: %s" % "; ".join(_unreadable.slice(0, 3)))


func _test_the_timer_plays_it(t) -> void:
	t.section("leaders lobby: the timer plays a Leaders game")
	var code := _table(60)
	var game := _lobby.table(code).game()
	var first_round := LeaderDraft.rounds_left(game.state())
	_deliver(_lobby.tick(61.0))
	t.check(LeaderDraft.rounds_left(game.state()) == first_round - 1, "a draft round times out")
	t.check(int(_seconds.get(1, -1)) == 60, "and the next round has a whole minute: %s" % _seconds.get(1, -1))
	var now := 61.0
	var ticks := 0
	while game.phase() != FINISHED and ticks < 400:
		ticks += 1
		now += 61.0
		_deliver(_lobby.tick(now))
	t.check(game.phase() == FINISHED, "the timer plays it to the end (%d timeouts)" % ticks)


func _test_the_messages(t) -> void:
	t.section("leaders lobby: leader picks are checked as messages")
	var view := SeatView.new()
	view.age = 1
	view.turn = 1
	var leader: LeaderData = LeaderDeal.load_standard()[0]
	var draft := Protocol.read_pick(LeaderProtocol.draft_message(leader, view), 2)
	t.check(draft.is_ok() and draft.decision == {"kind": "draft", "seat": 2, "leader": String(leader.id),
		"age": 1, "turn": 1}, "a draft pick reads back, the seat written in: %s" % [draft.decision])
	var declined := Protocol.read_pick(LeaderProtocol.extra_recruit_message(null, view), 0)
	t.check(declined.is_ok() and declined.decision["leader"] == "", "an extra recruit may be declined")
	var bad := {"v": Protocol.VERSION, "type": "burial", "age": 1, "turn": 1, "leader": ""}
	t.check(not Protocol.read_pick(JSON.stringify(bad), 0).is_ok(), "a burial must name a leader")
	bad = {"v": Protocol.VERSION, "type": "draft", "age": 1, "turn": 1, "leader": "../x"}
	t.check(not Protocol.read_pick(JSON.stringify(bad), 0).is_ok(), "a leader id is checked like a card id")
	bad = {"v": Protocol.VERSION, "type": "recruit", "age": 1, "turn": 1, "leader": "caesar", "action": "STEAL"}
	t.check(not Protocol.read_pick(JSON.stringify(bad), 0).is_ok(), "an action is one of the names")
	bad = {"v": Protocol.VERSION, "type": "draft", "age": 1, "turn": 1, "leader": "caesar", "seat": 3}
	t.check(not Protocol.read_pick(JSON.stringify(bad), 0).is_ok(), "a seat in the message is refused")
	bad = {"v": 3, "type": "draft", "age": 1, "turn": 1, "leader": "caesar"}
	t.check(not Protocol.read_pick(JSON.stringify(bad), 0).is_ok(), "a version 3 device is told to update")


# --- helpers ---------------------------------------------------------------

## A started Leaders table: clients 1-3 at seats 0-2, a Medium AI at seat 3.
func _table(timer: int) -> String:
	_lobby = Lobby.new(SeededRng.new(3))
	_views = {}
	_tables = {}
	_seconds = {}
	_send(1, TableProtocol.create_message("Hieu", 4, timer, ["open", "open", "MEDIUM"] as Array[String], "", true))
	var code: String = _tables[1]["code"]
	_send(2, TableProtocol.join_message(code, "Lan"))
	_send(3, TableProtocol.join_message(code, "Minh"))
	_send(1, TableProtocol.start_message())
	return code


## The first thing on offer in `view`, as the text a device would send; "" when
## the seat owes nothing.
func _pick_from(view: SeatView) -> String:
	if view == null or not view.waiting_on.has(view.seat):
		return ""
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
		Match.Phase.AWAITING_MOVE:
			for move in view.options:
				if move.is_legal():
					return Protocol.move_message(move, view)
	return ""


func _send(client: int, text: String, now := 0.0) -> void:
	_deliver(_lobby.receive(client, text, now))


func _deliver(out: Array[Dictionary]) -> void:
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
			Protocol.TYPE_REFUSED:
				_refused.append(received.refusal)
