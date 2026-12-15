class_name ViewCodec
extends RefCounted

## A `SeatView` and a turn's events as plain data -- numbers, strings, lists
## and objects that JSON carries -- and back again (session ON2).
##
## The server turns a view into data; `Protocol` makes it text. The device
## reads it back into real `SeatSnapshot`s, `Move`s and `CostPlan`s, so the
## screens built for single-player draw it unchanged.
##
## ## Nothing named in the data is loaded
##
## A card or board arrives as an id and is looked up in the game's own lists
## -- `DeckBuilder`'s catalogue, `Match.WONDER_IDS` -- never used to build a
## file path. An id that is not in them makes the whole view unreadable, as
## does any field missing or of the wrong type: `view_from_dict()` returns
## null and `error` says what was wrong. Enums travel by name, as saves do.

## Why the last `view_from_dict()` or `events_from_list()` failed.
static var error := ""

static var _cards := {}
static var _wonders := {}


# --- to data ------------------------------------------------------------------

static func view_to_dict(view: SeatView) -> Dictionary:
	var seats := []
	for snapshot: SeatSnapshot in view.seats:
		seats.append(_snapshot_to_dict(snapshot))
	var data := {"seat": view.seat, "player_count": view.player_count, "humans": view.humans.duplicate(),
		"age": view.age, "turn": view.turn, "phase": Match.Phase.find_key(view.phase),
		"waiting_on": view.waiting_on.duplicate(), "seats": seats, "hand": _ids(view.hand),
		"options": _moves_to_list(view.options, view.ways), "notice": view.notice,
		"seventh_card": String(view.seventh_card.id) if view.seventh_card != null else "",
		"seventh_options": _moves_to_list(view.seventh_options, view.seventh_ways),
		"dig": _ids(view.dig), "standings": null}
	# The seat's own pick, as an option list of none or one. Added in 2.1:
	# a 2.0 device ignores a field it does not know, so no version change.
	var picked: Array[Move] = []
	var no_ways := []
	if view.pick != null:
		picked.append(view.pick)
		no_ways.append([])
	data["pick"] = _moves_to_list(picked, no_ways)
	if view.standings != null:
		var ranked := []
		for score: ScoreBreakdown in view.standings.ranked:
			ranked.append(_score_to_dict(score))
		data["standings"] = {"ranked": ranked, "winners": view.standings.winners.duplicate()}
	LeaderCodec.add_to(view, data)   # LD7c
	return data


static func events_to_list(events: Array[GameEvent]) -> Array:
	var list := []
	for event: GameEvent in events:
		list.append({"kind": GameEvent.Kind.find_key(event.kind), "seat": event.seat,
			"other_seat": event.other_seat, "amount": event.amount,
			"card": String(event.card.id) if event.card != null else "",
			"leader": String(event.leader.id) if event.leader != null else ""})
	return list


static func _snapshot_to_dict(s: SeatSnapshot) -> Dictionary:
	var choices := []
	for options: PackedInt32Array in s.production_choices:
		choices.append(Array(options))
	var data := {"seat": s.seat, "left_seat": s.left_seat, "right_seat": s.right_seat,
		"wonder": String(s.wonder.id), "stages_built": s.stages_built, "coins": s.coins,
		"shields": s.shields, "conflict_tokens": s.conflict_tokens.duplicate(),
		"structures": _ids(s.structures), "color_counts": Array(s.color_counts),
		"science": Array(s.science), "science_wildcards": s.science_wildcards,
		"production": Array(s.production), "production_choices": choices,
		"score": _score_to_dict(s.score) if s.score != null else null}
	LeaderCodec.add_snapshot(s, data)   # LD7c
	return data


static func _score_to_dict(score: ScoreBreakdown) -> Dictionary:
	return {"seat": score.seat, "military": score.military, "treasury": score.treasury,
		"wonders": score.wonders, "civilian": score.civilian, "science": score.science,
		"commercial": score.commercial, "guilds": score.guilds,
		"science_choices": Array(score.science_choices), "leaders": score.leaders}


## Each move with every way to pay it, from `ways` at the same index.
static func _moves_to_list(moves: Array[Move], ways: Array) -> Array:
	var list := []
	for index in moves.size():
		var move := moves[index]
		var paid := []
		for way: Move in ways[index]:
			paid.append(_plan_to_dict(way.plan))
		list.append({"card": String(move.card.id), "action": Enums.ActionType.find_key(move.action),
			"status": Move.Status.find_key(move.status), "free": move.uses_free_build,
			"plan": _plan_to_dict(move.plan), "ways": paid})
	return list


static func _plan_to_dict(plan: CostPlan) -> Variant:
	if plan == null:
		return null
	var purchases := []
	for bought: ResourcePurchase in plan.purchases:
		purchases.append([Enums.Neighbour.find_key(bought.side), Enums.ResourceType.find_key(bought.type),
			bought.units, bought.unit_price])
	var shortfall := []
	for short: ResourceAmount in plan.shortfall:
		shortfall.append([Enums.ResourceType.find_key(short.type), short.amount])
	return {"status": CostPlan.Status.find_key(plan.status), "coins_to_bank": plan.coins_to_bank,
		"purchases": purchases, "shortfall": shortfall}


static func _ids(cards: Array) -> Array:
	var ids := []
	for card: CardData in cards:
		ids.append(String(card.id))
	return ids


# --- from data ----------------------------------------------------------------

## The view `data` describes, or null with the reason in `error`.
static func view_from_dict(data: Variant) -> SeatView:
	var r := _Reader.new()
	var d := r.object(data, "the view")
	var view := SeatView.new()
	view.seat = r.whole(d, "seat")
	view.player_count = r.whole(d, "player_count")
	view.humans = r.wholes(d, "humans")
	view.age = r.whole(d, "age")
	view.turn = r.whole(d, "turn")
	view.phase = r.named(Match.Phase, d, "phase") as Match.Phase
	view.waiting_on = r.wholes(d, "waiting_on")
	for entry: Variant in r.list(d, "seats"):
		view.seats.append(_snapshot_from(r, r.object(entry, "a seat")))
	view.hand = r.cards(r.list(d, "hand"))
	var options := _moves_from(r, r.list(d, "options"))
	view.options = options[0]
	view.ways = options[1]
	view.notice = r.text(d, "notice")
	# A 2.0 server sends no pick: then there is none to show.
	if d.has("pick"):
		var picked: Array[Move] = _moves_from(r, r.list(d, "pick"))[0]
		view.pick = picked[0] if not picked.is_empty() else null
	var seventh := r.text(d, "seventh_card")
	view.seventh_card = r.card(seventh) if seventh != "" else null
	var sevenths := _moves_from(r, r.list(d, "seventh_options"))
	view.seventh_options = sevenths[0]
	view.seventh_ways = sevenths[1]
	view.dig = r.cards(r.list(d, "dig"))
	if d.get("standings") != null:
		view.standings = _standings_from(r, r.object(d.get("standings"), "the standings"))
	LeaderCodec.read_into(r, d, view)   # LD7c
	error = r.error
	return view if r.error == "" else null


## The events `list` describes, or null with the reason in `error`.
static func events_from_list(list: Variant) -> Variant:
	var r := _Reader.new()
	var events: Array[GameEvent] = []
	if not list is Array:
		r.fail("the events are not a list")
	else:
		for entry: Variant in list:
			var d := r.object(entry, "an event")
			var event := GameEvent.new()
			event.kind = r.named(GameEvent.Kind, d, "kind") as GameEvent.Kind
			event.seat = r.whole(d, "seat")
			event.other_seat = r.whole(d, "other_seat")
			event.amount = r.whole(d, "amount")
			var id := r.text(d, "card")
			event.card = r.card(id) if id != "" else null
			# A server before LD7c sends no leader.
			var leader_id := str(d.get("leader", ""))
			event.leader = LeaderCodec.leader(r, leader_id) if leader_id != "" else null
			events.append(event)
	error = r.error
	return events if r.error == "" else null


static func _snapshot_from(r: _Reader, d: Dictionary) -> SeatSnapshot:
	var s := SeatSnapshot.new()
	s.seat = r.whole(d, "seat")
	s.left_seat = r.whole(d, "left_seat")
	s.right_seat = r.whole(d, "right_seat")
	s.wonder = r.wonder(r.text(d, "wonder"))
	s.stages_built = r.whole(d, "stages_built")
	s.coins = r.whole(d, "coins")
	s.shields = r.whole(d, "shields")
	s.conflict_tokens = r.wholes(d, "conflict_tokens")
	s.structures = r.cards(r.list(d, "structures"))
	s.color_counts = PackedInt32Array(r.wholes(d, "color_counts"))
	s.science = PackedInt32Array(r.wholes(d, "science"))
	s.science_wildcards = r.whole(d, "science_wildcards")
	s.production = PackedInt32Array(r.wholes(d, "production"))
	for entry: Variant in r.list(d, "production_choices"):
		s.production_choices.append(PackedInt32Array(r.wholes({"x": entry}, "x")))
	if d.get("score") != null:
		s.score = _score_from(r, r.object(d.get("score"), "a seat's score"))
	LeaderCodec.read_snapshot(r, d, s)   # LD7c
	return s


## [moves, ways] from `list`.
static func _moves_from(r: _Reader, list: Array) -> Array:
	var moves: Array[Move] = []
	var ways := []
	for entry: Variant in list:
		var d := r.object(entry, "an option")
		var card := r.card(r.text(d, "card"))
		var action := r.named(Enums.ActionType, d, "action") as Enums.ActionType
		var status := r.named(Move.Status, d, "status") as Move.Status
		var free := r.flag(d, "free")
		var plan := _plan_from(r, d.get("plan"))
		moves.append(Move.legal(card, action, plan, free) if status == Move.Status.LEGAL
			else Move.illegal(card, action, status, plan))
		var paid: Array[Move] = []
		for way: Variant in r.list(d, "ways"):
			paid.append(Move.legal(card, action, _plan_from(r, way), free))
		ways.append(paid)
	return [moves, ways]


static func _plan_from(r: _Reader, data: Variant) -> CostPlan:
	if data == null:
		return null
	var d := r.object(data, "a cost plan")
	var plan := CostPlan.new()
	plan.status = r.named(CostPlan.Status, d, "status") as CostPlan.Status
	plan.coins_to_bank = r.whole(d, "coins_to_bank")
	for entry: Variant in r.list(d, "purchases"):
		var row := r.row(entry, 4)
		plan.purchases.append(ResourcePurchase.new(r.named(Enums.Neighbour, {"x": row[0]}, "x") as Enums.Neighbour,
			r.named(Enums.ResourceType, {"x": row[1]}, "x") as Enums.ResourceType, r.whole({"x": row[2]}, "x"),
			r.whole({"x": row[3]}, "x")))
	for entry: Variant in r.list(d, "shortfall"):
		var row := r.row(entry, 2)
		var short := ResourceAmount.new()
		short.type = r.named(Enums.ResourceType, {"x": row[0]}, "x") as Enums.ResourceType
		short.amount = r.whole({"x": row[1]}, "x")
		plan.shortfall.append(short)
	return plan


static func _standings_from(r: _Reader, d: Dictionary) -> Standings:
	var standings := Standings.new()
	for entry: Variant in r.list(d, "ranked"):
		standings.ranked.append(_score_from(r, r.object(entry, "a score")))
	standings.winners = r.wholes(d, "winners")
	return standings


static func _score_from(r: _Reader, row: Dictionary) -> ScoreBreakdown:
	var score := ScoreBreakdown.new(r.whole(row, "seat"))
	score.military = r.whole(row, "military")
	score.treasury = r.whole(row, "treasury")
	score.wonders = r.whole(row, "wonders")
	score.civilian = r.whole(row, "civilian")
	score.science = r.whole(row, "science")
	score.commercial = r.whole(row, "commercial")
	score.guilds = r.whole(row, "guilds")
	score.science_choices = PackedInt32Array(r.wholes(row, "science_choices"))
	if row.has("leaders"):   # LD7c; a server before it sends none
		score.leaders = r.whole(row, "leaders")
	return score


static func _card_by_id(id: String) -> CardData:
	if _cards.is_empty():
		for card: CardData in DeckBuilder.load_all_cards():
			_cards[String(card.id)] = card
	return _cards.get(id)


static func _wonder_by_id(id: String) -> WonderData:
	if not Match.WONDER_IDS.has(id) and not Match.LEADERS_WONDER_IDS.has(id):
		return null
	if not _wonders.has(id):
		_wonders[id] = load("res://Data/Wonders/%s.tres" % id)
	return _wonders[id]


## Reads fields out of untrusted data, remembering the first thing wrong and
## handing back harmless defaults after it, so a reader can run to the end
## and be judged once.
class _Reader:
	var error := ""

	func fail(why: String) -> void:
		if error == "":
			error = why

	func object(value: Variant, what: String) -> Dictionary:
		if value is Dictionary:
			return value
		fail("%s is not an object" % what)
		return {}

	func list(d: Dictionary, key: String) -> Array:
		if d.get(key) is Array:
			return d[key]
		fail("%s is not a list" % key)
		return []

	func row(value: Variant, size: int) -> Array:
		if value is Array and (value as Array).size() == size:
			return value
		fail("a row is not %d long" % size)
		var empty := []
		empty.resize(size)
		return empty

	func whole(d: Dictionary, key: String) -> int:
		var value: Variant = d.get(key)
		if (value is int) or (value is float and is_equal_approx(value, roundf(value))):
			return int(value)
		fail("%s is not a whole number" % key)
		return 0

	func wholes(d: Dictionary, key: String) -> Array[int]:
		var numbers: Array[int] = []
		for value: Variant in list(d, key):
			numbers.append(whole({key: value}, key))
		return numbers

	func flag(d: Dictionary, key: String) -> bool:
		if d.get(key) is bool:
			return d[key]
		fail("%s is not true or false" % key)
		return false

	func text(d: Dictionary, key: String) -> String:
		if d.get(key) is String:
			return d[key]
		fail("%s is not text" % key)
		return ""

	## An enum value by name, from the enum's own names only.
	func named(names: Dictionary, d: Dictionary, key: String) -> int:
		var name := text(d, key)
		if names.has(name):
			return names[name]
		fail("%s is not one of its names: %s" % [key, name])
		return 0

	func card(id: String) -> CardData:
		var found := ViewCodec._card_by_id(id)
		if found == null:
			fail("no card is called %s" % id)
		return found

	func cards(ids: Array) -> Array[CardData]:
		var found: Array[CardData] = []
		for id: Variant in ids:
			if not id is String:
				fail("a card id is not text")
				continue
			var one := card(id)
			if one != null:
				found.append(one)
		return found

	func wonder(id: String) -> WonderData:
		var found := ViewCodec._wonder_by_id(id)
		if found == null:
			fail("no board is called %s" % id)
		return found
