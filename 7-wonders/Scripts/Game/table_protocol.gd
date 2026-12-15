class_name TableProtocol
extends RefCounted

## The messages that make and fill a table, before and around the game
## (session ON3). The same envelope and the same rule as `Protocol`: every
## field checked, every refusal with its reason.
##
## A device asks:
##
##   {"v": 2, "type": "create", "name": text, "players": 3-7, "timer": 0 | 60 | 120,
##    "seats": ["open" | "EASY" | "MEDIUM" | "HARD", ...], "key": hex?}   -- one per seat after the host's
##   {"v": 2, "type": "join", "code": "KPRT", "name": text, "key": hex?}
##   {"v": 2, "type": "seat", "seat": 1-6, "as": "open" | "EASY" | "MEDIUM" | "HARD"}   -- the host, before the start
##   {"v": 2, "type": "start"}                                                      -- the host
##   {"v": 2, "type": "leave"}
##
## The server tells everyone at the table how it stands after every change,
## and tells them when it closes:
##
##   {"v": 2, "type": "table", "code": .., "players": n, "timer": s, "you": seat, "started": bool,
##    "seats": [{"kind": "open" | "human" | "ai", "name": text, "level": "" | "EASY" | ..,
##               "away": bool}, ...]}
##   {"v": 2, "type": "closed", "reason": text}
##
## The host always sits at seat 0. A timer of 0 means no limit.
##
## ## The device key (ON6)
##
## Each device makes a random key once and keeps it (`Settings.device_key()`).
## It goes with create and join, and the server keeps it with the seat --
## never in any message it sends. A join to a started table whose key is a
## seat's takes that seat back: that is how a player whose connection
## dropped rejoins. Knowing the room code and a name is not enough, so no one
## can take another player's seat. Without a key a seat cannot be rejoined.

const TYPE_CREATE := "create"
const TYPE_JOIN := "join"
const TYPE_SEAT := "seat"
const TYPE_START := "start"
const TYPE_LEAVE := "leave"
## A finished table's person asks to play again (2026-10-26). The new game
## starts when everyone still at the table has asked.
const TYPE_REMATCH := "rematch"
const TYPE_TABLE := "table"
const TYPE_CLOSED := "closed"

const OPEN := "open"
const KIND_OPEN := "open"
const KIND_HUMAN := "human"
const KIND_AI := "ai"

const TIMERS: Array[int] = [0, 60, 120]
const MAX_NAME_LENGTH := 20

## Room codes: four consonants -- no vowels, so no code spells a word, and no
## O or I to mistake for 0 or 1. 20^4 = 160,000 of them.
const CODE_LETTERS := "BCDFGHJKLMNPQRSTVWXZ"
const CODE_LENGTH := 4

## A device key: 32 lowercase hex digits, 16 random bytes.
const KEY_LENGTH := 32

const _FIELDS := {
	TYPE_CREATE: ["v", "type", "name", "players", "timer", "seats"],
	TYPE_JOIN: ["v", "type", "code", "name"],
	TYPE_SEAT: ["v", "type", "seat", "as"],
	TYPE_START: ["v", "type"],
	TYPE_LEAVE: ["v", "type"],
	TYPE_REMATCH: ["v", "type"],
}
## Fields a type may carry but need not.
const _OPTIONAL := {
	TYPE_CREATE: ["key", "leaders"],
	TYPE_JOIN: ["key"],
}


# --- a device's requests ------------------------------------------------------

## `key` is the device's (`Settings.device_key()`); "" sends none.
## `leaders`: play with the Leaders expansion (LD7c2). Sent only when true, so
## a table without Leaders asks exactly as before.
static func create_message(name: String, players: int, timer: int, seats: Array[String], key := "",
		leaders := false) -> String:
	var d := {"name": name, "players": players, "timer": timer, "seats": seats}
	if leaders:
		d["leaders"] = true
	return _message(TYPE_CREATE, _with_key(d, key))


static func join_message(code: String, name: String, key := "") -> String:
	return _message(TYPE_JOIN, _with_key({"code": code, "name": name}, key))


static func seat_message(seat: int, as_what: String) -> String:
	return _message(TYPE_SEAT, {"seat": seat, "as": as_what})


static func start_message() -> String:
	return _message(TYPE_START, {})


static func rematch_message() -> String:
	return _message(TYPE_REMATCH, {})


static func leave_message() -> String:
	return _message(TYPE_LEAVE, {})


## A request received from a device, its fields checked; a name comes back
## with its outer spaces trimmed, and a create or join always has a "key",
## "" when none was sent. `decision` holds the request.
static func read_request(text: String) -> Protocol.Received:
	var parsed := Protocol.parse(text, Protocol.MAX_PICK_BYTES)
	if not parsed.is_ok():
		return parsed
	var d: Dictionary = parsed.decision
	var type := str(d["type"])
	if not _FIELDS.has(type):
		return Protocol.Received.refused("a message of type %s is not a table request" % type)
	var fields: Array = _FIELDS[type]
	for key: String in fields:
		if not d.has(key):
			return Protocol.Received.refused("a %s message needs %s" % [type, key])
	var optional: Array = _OPTIONAL.get(type, [])
	for key: Variant in d.keys():
		if not fields.has(key) and not optional.has(key):
			return Protocol.Received.refused("a %s message has no field %s" % [type, key])

	var request := {}
	if optional.has("key"):
		if d.has("key") and not is_key(d["key"]):
			return Protocol.Received.refused("a device key is %d of the digits 0-9 and a-f" % KEY_LENGTH)
		request["key"] = d.get("key", "")
	if d.has("name"):
		var name := name_problem(d["name"])
		if name != "":
			return Protocol.Received.refused(name)
		request["name"] = (d["name"] as String).strip_edges()
	if d.has("code"):
		if not is_code(d["code"]):
			return Protocol.Received.refused("the room code is %d of the letters %s" % [CODE_LENGTH, CODE_LETTERS])
		request["code"] = d["code"]
	if type == TYPE_CREATE:
		var players: Variant = d["players"]
		if not _is_whole_in(players, Enums.MIN_PLAYERS, Enums.MAX_PLAYERS):
			return Protocol.Received.refused("players is a number from %d to %d" % [Enums.MIN_PLAYERS, Enums.MAX_PLAYERS])
		request["players"] = int(players)
		var timer: Variant = d["timer"]
		if not _is_whole_in(timer, 0, 120) or not TIMERS.has(int(timer)):
			return Protocol.Received.refused("the timer is one of %s seconds (0: no limit)" % [TIMERS])
		request["timer"] = int(timer)
		var seats: Variant = d["seats"]
		if not seats is Array or (seats as Array).size() != int(players) - 1:
			return Protocol.Received.refused("seats lists every seat but the host's: %d" % (int(players) - 1))
		for entry: Variant in seats:
			if not is_seat_choice(entry):
				return Protocol.Received.refused("a seat is \"open\" or one of %s" % [AiPlayer.Difficulty.keys()])
		request["seats"] = (seats as Array).duplicate()
		if d.has("leaders") and not d["leaders"] is bool:
			return Protocol.Received.refused("leaders is true or false")
		request["leaders"] = d.get("leaders", false)
	if type == TYPE_SEAT:
		if not _is_whole_in(d["seat"], 1, Enums.MAX_PLAYERS - 1):
			return Protocol.Received.refused("seat is a number from 1 to %d" % (Enums.MAX_PLAYERS - 1))
		request["seat"] = int(d["seat"])
		if not is_seat_choice(d["as"]):
			return Protocol.Received.refused("a seat is \"open\" or one of %s" % [AiPlayer.Difficulty.keys()])
		request["as"] = d["as"]
	var received := Protocol.Received.new()
	received.type = type
	received.decision = request
	return received


# --- the server's messages ----------------------------------------------------

## `info` is `Table.info_for()`'s.
static func table_message(info: Dictionary) -> String:
	return _message(TYPE_TABLE, info)


static func closed_message(reason: String) -> String:
	return _message(TYPE_CLOSED, {"reason": reason})


## Checks a table or closed message read on the device, filling
## `received.table` (a table) or `received.refusal` (the closing's reason).
## Returns why it cannot be read, or "".
static func read_table(d: Dictionary, received: Protocol.Received) -> String:
	if received.type == TYPE_CLOSED:
		if not d.get("reason") is String:
			return "a closing without its reason"
		received.refusal = d["reason"]
		return ""
	if not is_code(d.get("code")):
		return "the table has no room code"
	if not _is_whole_in(d.get("players"), Enums.MIN_PLAYERS, Enums.MAX_PLAYERS):
		return "the table's player count is not one"
	if not _is_whole_in(d.get("timer"), 0, 120):
		return "the table's timer is not one"
	if not _is_whole_in(d.get("you"), 0, Enums.MAX_PLAYERS - 1) or not d.get("started") is bool:
		return "the table does not say where you sit or whether it started"
	var seats: Variant = d.get("seats")
	if not seats is Array or (seats as Array).size() != int(d["players"]):
		return "the table's seats do not match its player count"
	var checked := []
	for entry: Variant in seats:
		if not entry is Dictionary:
			return "a seat is not an object"
		var seat: Dictionary = entry
		if not seat.get("kind") in [KIND_OPEN, KIND_HUMAN, KIND_AI] or not seat.get("name") is String \
				or not seat.get("level") is String or not seat.get("away") is bool:
			return "a seat is not one"
		if seat.has("rematch") and not seat["rematch"] is bool:
			return "a seat's rematch is not yes or no"
		# Whether the seat has asked for a rematch (2.2): a 2.1 server sends
		# none, which is not having asked.
		checked.append({"kind": seat["kind"], "name": seat["name"], "level": seat["level"], "away": seat["away"],
			"rematch": seat.get("rematch", false)})
	if d.has("leaders") and not d["leaders"] is bool:
		return "the table's leaders is not true or false"
	received.table = {"code": d["code"], "players": int(d["players"]), "timer": int(d["timer"]),
		"you": int(d["you"]), "started": d["started"], "seats": checked,
		"leaders": d.get("leaders", false)}
	return ""


# --- checks -------------------------------------------------------------------

## Why `value` is not a player's name, or "" when it is: text of 1 to 20
## characters once trimmed, no control characters.
static func name_problem(value: Variant) -> String:
	if not value is String:
		return "the name is not text"
	var name := (value as String).strip_edges()
	if name.is_empty() or name.length() > MAX_NAME_LENGTH:
		return "a name is 1 to %d characters" % MAX_NAME_LENGTH
	for character in name:
		if character.unicode_at(0) < 32 or character.unicode_at(0) == 127:
			return "a name has no control characters"
	return ""


static func is_code(value: Variant) -> bool:
	if not value is String or (value as String).length() != CODE_LENGTH:
		return false
	for character in value:
		if not CODE_LETTERS.contains(character):
			return false
	return true


static func is_key(value: Variant) -> bool:
	if not value is String or (value as String).length() != KEY_LENGTH:
		return false
	for character in value:
		if not "0123456789abcdef".contains(character):
			return false
	return true


## "open", or a difficulty by name.
static func is_seat_choice(value: Variant) -> bool:
	return value is String and (value == OPEN or AiPlayer.Difficulty.has(value))


static func _is_whole_in(value: Variant, low: int, high: int) -> bool:
	if not (value is int or (value is float and is_equal_approx(value, roundf(value)))):
		return false
	return int(value) >= low and int(value) <= high


static func _with_key(fields: Dictionary, key: String) -> Dictionary:
	if key != "":
		fields["key"] = key
	return fields


static func _message(type: String, fields: Dictionary) -> String:
	var message := {"v": Protocol.VERSION, "type": type}
	message.merge(fields)
	return JSON.stringify(message)
