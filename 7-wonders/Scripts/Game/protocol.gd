class_name Protocol
extends RefCounted

## Every message of an online game, as JSON text both ways, and the checks on
## everything received (session ON2). Pure: text in, values out.
##
## ## The messages
##
## A device sends one message per decision, in the shape a save keeps it
## (`SavedGame`'s decisions), with a version and a type in place of its kind:
##
##   {"v": 2, "type": "move", "age": n, "turn": n, "card": id, "action": name, "free": bool, "pay": [left, right]?}
##   {"v": 2, "type": "seventh", "age": n, "turn": n, "card": id, "action": name or "", "pay": [left, right]?}
##   {"v": 2, "type": "dig", "age": n, "turn": n, "card": id or ""}
##
## It never says which seat it is: the server knows who sent it, and
## `read_pick()` writes that seat in. The server answers with the sender's
## view after every step, or a refusal:
##
##   {"v": 2, "type": "view", "view": {...}, "events": [...], "age_ended": n}
##   {"v": 2, "type": "refused", "reason": text}
##
## The table and lobby messages join these in ON3, through the same checks.
##
## ## What is checked, in order
##
## Size first, before anything is parsed; then that it is JSON, an object, of
## this version and a known type, with exactly the fields its type has, each
## of the right type and length. What passes is a decision for
## `SavedGame.apply()`, which checks the rest against the game itself -- the
## phase, the seat, that the move is on offer and legal -- so a message never
## reaches the engine unchecked, and every refusal carries its reason.

## Raised whenever a message changes shape, so a device and a server of
## different builds say so rather than misread each other. 2: the device key
## (ON6). 3: every seat's points so far, in the view. 4: the Leaders
## expansion -- the table option, the leader fields of a view, and the four
## leader picks (LD7c2, `LeaderProtocol`). **A refusal's shape never changes** -- `{"v", "type": "refused",
## "reason"}` -- so a device reads the server's refusal whatever its version,
## and can show why it was turned away.
const VERSION := 4

## The longest a device's message may be, in bytes. A pick is about 120.
const MAX_PICK_BYTES := 1024
## The longest a view the server sends may be, in bytes. A 7-player view
## late in the game is about 30 KB.
const MAX_VIEW_BYTES := 262144
const MAX_ID_LENGTH := 64

const TYPE_MOVE := "move"
const TYPE_SEVENTH := "seventh"
const TYPE_DIG := "dig"
const TYPE_VIEW := "view"
const TYPE_REFUSED := "refused"

## Every field each pick may carry, and which are required.
const _PICK_FIELDS := {
	TYPE_MOVE: {"required": ["v", "type", "age", "turn", "card", "action", "free"], "optional": ["pay"]},
	TYPE_SEVENTH: {"required": ["v", "type", "age", "turn", "card", "action"], "optional": ["pay"]},
	TYPE_DIG: {"required": ["v", "type", "age", "turn", "card"], "optional": []},
}


## What a message said, or why it was refused.
class Received:
	var reason := ""
	var type := ""
	## A pick: the decision for `SavedGame.apply()`, seat written in.
	var decision := {}
	## A view message.
	var view: SeatView = null
	var events: Array[GameEvent] = []
	var age_ended := 0
	## Seconds the seat has left to decide; -1 with no limit or nothing owed.
	var seconds_left := -1
	## A table or closed message (ON3), as `TableProtocol.read_table()` checked it.
	var table := {}
	## A refusal from the server: its reason.
	var refusal := ""

	func is_ok() -> bool:
		return reason == ""

	static func refused(why: String) -> Received:
		var received := Received.new()
		received.reason = why
		return received


# --- a device's messages ------------------------------------------------------

## A move from `view` -- one of its `options`, or one of the `ways` to pay
## one. Every pick names the age and turn of the view it answers, so a pick
## that crosses a turn in flight is refused rather than played on a later
## turn it was never meant for.
static func move_message(move: Move, view: SeatView) -> String:
	return _pick(TYPE_MOVE, SavedGame.move_decision(0, move), view)


## The seventh card, with a move from `seventh_options` or its ways; null leaves it.
static func seventh_message(card: CardData, move: Move, view: SeatView) -> String:
	return _pick(TYPE_SEVENTH, SavedGame.seventh_decision(0, card, move), view)


## A card from the dig's options; null declines.
static func dig_message(card: CardData, view: SeatView) -> String:
	return _pick(TYPE_DIG, SavedGame.dig_decision(0, card), view)


static func _pick(type: String, decision: Dictionary, view: SeatView) -> String:
	decision.erase("kind")
	decision.erase("seat")
	decision["v"] = VERSION
	decision["type"] = type
	decision["age"] = view.age
	decision["turn"] = view.turn
	return JSON.stringify(decision)


## A pick received from the device at `seat`: the decision to apply, or why
## it was refused. Nothing in `text` is trusted.
static func read_pick(text: String, seat: int) -> Received:
	var parsed := parse(text, MAX_PICK_BYTES)
	if not parsed.is_ok():
		return parsed
	var d: Dictionary = parsed.decision
	var type := str(d["type"])
	var is_leader := LeaderProtocol.FIELDS.has(type)
	if not _PICK_FIELDS.has(type) and not is_leader:
		return Received.refused("a message of type %s is not a pick" % type)
	var fields: Dictionary = LeaderProtocol.FIELDS[type] if is_leader else _PICK_FIELDS[type]
	for key: String in fields["required"]:
		if not d.has(key):
			return Received.refused("a %s message needs %s" % [type, key])
	for key: Variant in d.keys():
		if not fields["required"].has(key) and not fields["optional"].has(key):
			return Received.refused("a %s message has no field %s" % [type, key])

	var decision := {"kind": type, "seat": seat}
	if is_leader:
		var why := LeaderProtocol.read_into(type, d, decision)
		if why != "":
			return Received.refused(why)
	elif not _is_id(d["card"], type != TYPE_DIG):
		return Received.refused("the card is not a card id")
	else:
		decision["card"] = d["card"]
	if not _is_count(d["age"]) or int(d["age"]) < 1 or int(d["age"]) > Match.LAST_AGE \
			or not _is_count(d["turn"]) or int(d["turn"]) < 1 or int(d["turn"]) > Enums.TURNS_PER_AGE:
		return Received.refused("age and turn name the view the pick answers")
	decision["age"] = int(d["age"])
	decision["turn"] = int(d["turn"])
	if d.has("action") and not is_leader:
		var action: Variant = d["action"]
		var may_leave := type == TYPE_SEVENTH
		if not action is String or not (Enums.ActionType.has(action) or (may_leave and action == "")):
			return Received.refused("the action is not one of %s" % [Enums.ActionType.keys()])
		decision["action"] = action
	if d.has("free"):
		if not d["free"] is bool:
			return Received.refused("free is not true or false")
		decision["free"] = d["free"]
	if d.has("pay"):
		var pay: Variant = d["pay"]
		if not pay is Array or (pay as Array).size() != 2 or not _is_count(pay[0]) or not _is_count(pay[1]):
			return Received.refused("pay is not two numbers of coins")
		decision["pay"] = [int(pay[0]), int(pay[1])]
	var received := Received.new()
	received.type = type
	received.decision = decision
	return received


# --- the server's messages ----------------------------------------------------

## `view`, with the step's events as its seat may see them and the seconds
## it has left to decide (-1: no limit, or nothing owed).
static func view_message(view: SeatView, events: Array[GameEvent], age_ended := 0,
		seconds_left := -1) -> String:
	return JSON.stringify({"v": VERSION, "type": TYPE_VIEW, "view": ViewCodec.view_to_dict(view),
		"events": ViewCodec.events_to_list(SeatView.events_for(view.seat, events)),
		"age_ended": age_ended, "seconds_left": seconds_left})


static func refusal_message(reason: String) -> String:
	return JSON.stringify({"v": VERSION, "type": TYPE_REFUSED, "reason": reason})


## A message from the server, read on the device: a view, a table, the table's
## closing, a refusal -- or why it could not be read.
static func read_server(text: String) -> Received:
	var parsed := parse(text, MAX_VIEW_BYTES, true)
	if not parsed.is_ok():
		return parsed
	var d: Dictionary = parsed.decision
	var received := Received.new()
	received.type = str(d["type"])
	match received.type:
		TYPE_REFUSED:
			if not d.get("reason") is String:
				return Received.refused("a refusal without its reason")
			received.refusal = d["reason"]
		TYPE_VIEW:
			received.view = ViewCodec.view_from_dict(d.get("view"))
			if received.view == null:
				return Received.refused("the view cannot be read: " + ViewCodec.error)
			var events: Variant = ViewCodec.events_from_list(d.get("events"))
			if events == null:
				return Received.refused("the events cannot be read: " + ViewCodec.error)
			received.events = events
			if not _is_count(d.get("age_ended")):
				return Received.refused("age_ended is not a number")
			received.age_ended = int(d["age_ended"])
			var left: Variant = d.get("seconds_left")
			if not (_is_count(left) or (left is int or left is float) and left == -1):
				return Received.refused("seconds_left is not a number")
			received.seconds_left = int(left)
		TableProtocol.TYPE_TABLE, TableProtocol.TYPE_CLOSED:
			var why := TableProtocol.read_table(d, received)
			if why != "":
				return Received.refused(why)
		_:
			return Received.refused("a message of type %s is not the server's" % received.type)
	return received


# --- checks -------------------------------------------------------------------

## The envelope: not too long, JSON, an object, this version, with a type.
## On success the object is handed back in `decision`. `TableProtocol` shares it.
## `from_server`: read on a device, where a refusal of any version is read
## and a version mismatch is worded for the player.
static func parse(text: String, max_bytes: int, from_server := false) -> Received:
	if text.to_utf8_buffer().size() > max_bytes:
		return Received.refused("the message is longer than %d bytes" % max_bytes)
	var json := JSON.new()
	if json.parse(text) != OK:
		return Received.refused("the message is not JSON: " + json.get_error_message())
	if not json.data is Dictionary:
		return Received.refused("the message is not an object")
	var d: Dictionary = json.data
	if not _is_count(d.get("v")):
		return Received.refused("the message has no version")
	if not d.get("type") is String:
		return Received.refused("the message has no type")
	if int(d["v"]) != VERSION and not (from_server and d["type"] == TYPE_REFUSED):
		return Received.refused(version_problem(int(d["v"]), from_server))
	var received := Received.new()
	received.decision = d
	return received


## Why a message of version `theirs` cannot be read here, saying which side
## needs updating. `on_device`: this is the player's game and the other side
## the server; otherwise the other way round.
static func version_problem(theirs: int, on_device: bool) -> String:
	if on_device:
		if theirs > VERSION:
			return "the server has a newer version of the game (%d; this is %d) -- update this game" % [theirs, VERSION]
		return "the server has an older version of the game (%d; this is %d) -- the server needs an update" \
			% [theirs, VERSION]
	if theirs < VERSION:
		return "your game is older than the server's (%d; the server's is %d) -- update your game" % [theirs, VERSION]
	return "your game is newer than the server's (%d; the server's is %d) -- the server needs an update" \
		% [theirs, VERSION]


## A card id: lowercase letters, digits and underscores, not too long; empty
## only where declining is allowed.
static func _is_id(value: Variant, must_name_one: bool) -> bool:
	if not value is String:
		return false
	var id: String = value
	if id == "":
		return not must_name_one
	if id.length() > MAX_ID_LENGTH:
		return false
	for character in id:
		if not (character >= "a" and character <= "z") and not (character >= "0" and character <= "9") \
				and character != "_":
			return false
	return true


## A whole number, not negative. JSON makes every number a float.
static func _is_count(value: Variant) -> bool:
	if value is int:
		return value >= 0
	return value is float and value >= 0.0 and is_equal_approx(value, roundf(value)) and value < 1e9
