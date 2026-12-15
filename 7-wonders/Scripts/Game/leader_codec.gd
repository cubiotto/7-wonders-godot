class_name LeaderCodec
extends RefCounted

## The Leaders expansion's part of a view as data, and back (LD7c, docs/19).
## All static. `ViewCodec` calls it for the parts that are about leaders, so
## it does not grow by them, and reads with the same reader: a missing field,
## a wrong type or an unknown name makes the whole view unreadable.
##
## A leader travels by id and is looked up among the Standard leaders only;
## an id never builds a path. A view without Leaders carries none of this, so
## a game without them sends exactly what it sent before.

static var _leaders := {}


## The view's own leader fields, added to `data` when Leaders is on.
static func add_to(view: SeatView, data: Dictionary) -> void:
	if not view.leaders_on:
		return
	data["leaders"] = {"hand": ids(view.leader_hand), "draft": ids(view.draft_hand),
		"recruit_options": _moves_to(view.recruit_options),
		"extra_options": _moves_to(view.extra_recruit_options),
		"owes_extra_recruit": view.owes_extra_recruit, "owes_burial": view.owes_burial,
		"buried": ids(view.buried)}


## Reads the view's own leader fields from `d` into `view`, if there are any.
static func read_into(r: ViewCodec._Reader, d: Dictionary, view: SeatView) -> void:
	if not d.has("leaders"):
		return
	var l := r.object(d["leaders"], "the leaders")
	view.leaders_on = true
	view.leader_hand = leaders(r, r.list(l, "hand"))
	view.draft_hand = leaders(r, r.list(l, "draft"))
	view.recruit_options = _moves_from(r, r.list(l, "recruit_options"))
	view.extra_recruit_options = _moves_from(r, r.list(l, "extra_options"))
	view.owes_extra_recruit = r.flag(l, "owes_extra_recruit")
	view.owes_burial = r.flag(l, "owes_burial")
	view.buried = leaders(r, r.list(l, "buried"))


## A board's public leader fields, added to its snapshot's data.
static func add_snapshot(s: SeatSnapshot, data: Dictionary) -> void:
	data["leaders"] = ids(s.leaders)
	data["buried_count"] = s.buried_count


static func read_snapshot(r: ViewCodec._Reader, d: Dictionary, s: SeatSnapshot) -> void:
	# A view from a server before LD7c has neither; then there are none.
	if d.has("leaders"):
		s.leaders = leaders(r, r.list(d, "leaders"))
		s.buried_count = r.whole(d, "buried_count")


static func ids(list: Array) -> Array:
	var out := []
	for leader: LeaderData in list:
		out.append(String(leader.id))
	return out


static func leaders(r: ViewCodec._Reader, list: Array) -> Array[LeaderData]:
	var out: Array[LeaderData] = []
	for id: Variant in list:
		out.append(leader(r, str(id)))
	return out


## A Standard leader by id, or null with the reader failed.
static func leader(r: ViewCodec._Reader, id: String) -> LeaderData:
	if _leaders.is_empty():
		for each: LeaderData in LeaderDeal.load_standard():
			_leaders[String(each.id)] = each
	if not _leaders.has(id):
		r.fail("an unknown leader: %s" % id)
		return null
	return _leaders[id]


## Leader moves as data: each leader by id, its action, why refused, its coins
## and its payment plan.
static func _moves_to(moves: Array[LeaderMove]) -> Array:
	var out := []
	for move: LeaderMove in moves:
		out.append({"leader": String(move.leader.id), "action": LeaderMove.Action.find_key(move.action),
			"status": Move.Status.find_key(move.status), "coins": move.coins,
			"plan": ViewCodec._plan_to_dict(move.plan)})
	return out


static func _moves_from(r: ViewCodec._Reader, list: Array) -> Array[LeaderMove]:
	var out: Array[LeaderMove] = []
	for entry: Variant in list:
		var o := r.object(entry, "a leader option")
		var leader := leader(r, r.text(o, "leader"))
		var action := r.named(LeaderMove.Action, o, "action") as LeaderMove.Action
		var status := r.named(Move.Status, o, "status") as Move.Status
		var plan := ViewCodec._plan_from(r, o.get("plan"))
		out.append(LeaderMove.illegal(leader, action, status, plan, r.whole(o, "coins")))
	return out
