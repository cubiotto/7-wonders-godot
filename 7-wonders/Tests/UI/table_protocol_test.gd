class_name TableProtocolTest
extends RefCounted

## `TableProtocol` -- the messages that make and fill a table (session ON3):
## every malformed request refused with its reason, and the table message
## read back on the device as it was sent.


func run(t) -> void:
	_test_good_requests_read(t)
	_test_bad_requests_are_refused(t)
	_test_the_table_reads_back(t)
	_test_room_codes_and_names(t)


func _test_good_requests_read(t) -> void:
	t.section("table protocol: each request reads as it was sent")
	var create := TableProtocol.read_request(TableProtocol.create_message("  Hieu ", 4, 120,
		["open", "EASY", "HARD"] as Array[String]))
	t.check(create.is_ok() and create.type == "create" and create.decision == {"key": "", "name": "Hieu", "players": 4,
		"timer": 120, "seats": ["open", "EASY", "HARD"], "leaders": false}, "a create, its name trimmed: %s" % [create.decision])
	var join := TableProtocol.read_request(TableProtocol.join_message("KPRT", "Lan"))
	t.check(join.is_ok() and join.decision == {"key": "", "code": "KPRT", "name": "Lan"}, "a join")
	var seat := TableProtocol.read_request(TableProtocol.seat_message(3, "open"))
	t.check(seat.is_ok() and seat.decision == {"seat": 3, "as": "open"}, "a seat change")
	t.check(TableProtocol.read_request(TableProtocol.start_message()).type == "start"
		and TableProtocol.read_request(TableProtocol.leave_message()).type == "leave", "a start and a leave")
	var no_limit := TableProtocol.read_request(TableProtocol.create_message("Hieu", 3, 0, ["open", "open"] as Array[String]))
	t.check(no_limit.is_ok() and no_limit.decision["timer"] == 0, "a timer of 0 is no limit")


func _test_bad_requests_are_refused(t) -> void:
	t.section("table protocol: every malformed request is refused, and says why")
	# A message of the next version, whatever this one is.
	var ahead := "{\"v\": %d" % (Protocol.VERSION + 1)
	var cases: Array = [
		[_text({"type": "move"}), "not a table request"],
		[_text({"type": "create", "name": "H", "players": 4, "timer": 60}), "needs seats"],
		[_text({"type": "join", "code": "KPRT", "name": "Lan", "seat": 2}), "no field seat"],
		[_text({"type": "create", "name": "H", "players": 2, "timer": 60, "seats": ["open"]}), "players"],
		[_text({"type": "create", "name": "H", "players": 8, "timer": 60, "seats": []}), "players"],
		[_text({"type": "create", "name": "H", "players": 3.5, "timer": 60, "seats": []}), "players"],
		[_text({"type": "create", "name": "H", "players": 3, "timer": 90, "seats": ["open", "open"]}), "timer"],
		[_text({"type": "create", "name": "H", "players": 3, "timer": 60, "seats": ["open"]}), "every seat but the host"],
		[_text({"type": "create", "name": "H", "players": 3, "timer": 60, "seats": ["open", "GENIUS"]}), "open"],
		[_text({"type": "create", "name": "H", "players": 3, "timer": 60, "seats": "open"}), "every seat but the host"],
		[_text({"type": "create", "name": "", "players": 3, "timer": 60, "seats": ["open", "open"]}), "1 to 20"],
		[_text({"type": "create", "name": "   ", "players": 3, "timer": 60, "seats": ["open", "open"]}), "1 to 20"],
		[_text({"type": "create", "name": "x".repeat(21), "players": 3, "timer": 60, "seats": ["open", "open"]}), "1 to 20"],
		[_text({"type": "create", "name": "a\nb", "players": 3, "timer": 60, "seats": ["open", "open"]}), "control"],
		[_text({"type": "create", "name": 7, "players": 3, "timer": 60, "seats": ["open", "open"]}), "not text"],
		[_text({"type": "join", "code": "kprt", "name": "Lan"}), "room code"],
		[_text({"type": "join", "code": "KAPT", "name": "Lan"}), "room code"],
		[_text({"type": "join", "code": "KPRTX", "name": "Lan"}), "room code"],
		[_text({"type": "seat", "seat": 0, "as": "EASY"}), "seat is a number"],
		[_text({"type": "seat", "seat": 7, "as": "EASY"}), "seat is a number"],
		[_text({"type": "seat", "seat": 2, "as": "human"}), "open"],
		[ahead + ", \"type\": \"start\"}", "update"],
	]
	var wrong := PackedStringArray()
	for case: Array in cases:
		var received := TableProtocol.read_request(case[0])
		if received.is_ok():
			wrong.append("accepted: %s" % str(case[0]).left(80))
		elif not received.reason.contains(case[1]):
			wrong.append("%s -- '%s' does not say '%s'" % [str(case[0]).left(60), received.reason, case[1]])
	t.check(wrong.is_empty(), "%d malformed requests, each refused with its reason: %s" % [cases.size(), "; ".join(wrong)])


func _test_the_table_reads_back(t) -> void:
	t.section("table protocol: the table message reads back on the device")
	var table := Table.create("KPRT", 11, "Hieu", 4, 60, ["open", "HARD", "open"])
	table.join(12, "Lan")
	var sent := table.info_for(1)
	var received := Protocol.read_server(TableProtocol.table_message(sent))
	t.check(received.is_ok() and received.type == "table", "it is read")
	t.check(received.table == sent, "exactly as it was sent: %s" % [received.table])
	t.check(received.table["seats"][1] == {"kind": "human", "name": "Lan", "level": "", "away": false, "rematch": false}
		and received.table["seats"][2]["level"] == "HARD" and received.table["seats"][3]["kind"] == "open",
		"a person, an AI at its level, and an open seat")
	var closed := Protocol.read_server(TableProtocol.closed_message("the host left"))
	t.check(closed.is_ok() and closed.type == "closed" and closed.refusal == "the host left", "a closing, with its reason")
	var bad := sent.duplicate(true)
	bad["seats"].pop_back()
	t.check(not Protocol.read_server(TableProtocol.table_message(bad)).is_ok(), "a table whose seats do not match its size is not")
	bad = sent.duplicate(true)
	bad["seats"][0]["kind"] = "ghost"
	t.check(not Protocol.read_server(TableProtocol.table_message(bad)).is_ok(), "nor one with a seat of no kind")
	bad = sent.duplicate(true)
	bad.erase("code")
	t.check(not Protocol.read_server(TableProtocol.table_message(bad)).is_ok(), "nor one without its code")


func _test_room_codes_and_names(t) -> void:
	t.section("table protocol: room codes and names")
	t.check(TableProtocol.is_code("BCDF") and not TableProtocol.is_code("BCD0") and not TableProtocol.is_code("OBCD")
		and not TableProtocol.is_code(1234), "a code is four of the consonants, no O or 0, not a number")
	var lobby := Lobby.new(SeededRng.new(3))
	var codes := {}
	for client in 1000:
		for message in lobby.receive(client, TableProtocol.create_message("P%d" % client, 3, 0,
				["EASY", "EASY"] as Array[String]), 0.0):
			var received := Protocol.read_server(message["text"])
			if received.type == "table":
				codes[received.table["code"]] = true
	# A thousand, not forty: 160,000 codes make two alike likely only by the
	# hundreds, so fewer would pass without the check that a code is free.
	t.check(codes.size() == 1000 and lobby.table_count() == 1000, "a thousand tables, a thousand different codes")
	t.check(TableProtocol.name_problem("Quang Hiếu") == "", "a name may have spaces and accents")


func _text(fields: Dictionary) -> String:
	var message := {"v": Protocol.VERSION}
	message.merge(fields)
	return JSON.stringify(message)
