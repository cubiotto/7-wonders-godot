class_name LeaderDecisions
extends RefCounted

## The Leaders expansion's decisions in a save (LD7b, docs/19): their shapes,
## and replaying them into a `Match`. All static. `SavedGame` hands a decision
## of one of these kinds here, and checks it the way it checks a card's: the
## seat, the phase, the leader, that the choice is on offer and legal, and
## that the match accepts it. The decision is data from outside -- a save or
## a pick over the network -- so nothing in it is trusted.
##
##   draft          {kind: "draft", seat: n, leader: id}
##   recruit        {kind: "recruit", seat: n, leader: id, action: "RECRUIT" | "BUILD_WONDER_STAGE" | "SELL",
##                   pay: [to left, to right] -- only when a stage bought resources}
##   extra_recruit  {kind: "extra_recruit", seat: n, leader: id, or "" for declined}
##   burial         {kind: "burial", seat: n, leader: id}
##
## A leader is stored by id: every leader is unique. Actions are stored by
## name, so reordering `LeaderMove.Action` cannot turn a recruit into a sale.

const KIND_DRAFT := "draft"
const KIND_RECRUIT := "recruit"
const KIND_EXTRA_RECRUIT := "extra_recruit"
const KIND_BURIAL := "burial"
const KINDS: Array[String] = [KIND_DRAFT, KIND_RECRUIT, KIND_EXTRA_RECRUIT, KIND_BURIAL]


static func draft(seat: int, leader: LeaderData) -> Dictionary:
	return {"kind": KIND_DRAFT, "seat": seat, "leader": String(leader.id)}


static func recruit(seat: int, move: LeaderMove) -> Dictionary:
	var decision := {"kind": KIND_RECRUIT, "seat": seat, "leader": String(move.leader.id),
		"action": LeaderMove.Action.find_key(move.action)}
	if move.plan != null and not move.plan.is_trade_free():
		decision["pay"] = [move.plan.coins_to(Enums.Neighbour.LEFT), move.plan.coins_to(Enums.Neighbour.RIGHT)]
	return decision


## `leader` is null when the extra recruit was declined.
static func extra_recruit(seat: int, leader: LeaderData) -> Dictionary:
	return {"kind": KIND_EXTRA_RECRUIT, "seat": seat, "leader": String(leader.id) if leader != null else ""}


static func burial(seat: int, leader: LeaderData) -> Dictionary:
	return {"kind": KIND_BURIAL, "seat": seat, "leader": String(leader.id)}


## Plays one leader decision into `game`; the report says why when it cannot.
## `seat` has been read and checked as a whole number by `SavedGame.play()`.
static func play(game: Match, decision: Dictionary, seat: int) -> TurnReport:
	if not game.leaders_on():
		return _no("this game is not played with Leaders")
	var id := str(decision.get("leader", ""))
	match str(decision.get("kind", "")):
		KIND_DRAFT:
			if game.phase() != Match.Phase.AWAITING_DRAFT:
				return _no("the game is not drafting")
			for leader in game.draft_hand(seat):
				if String(leader.id) == id:
					return _or(game.draft_pick(leader, seat), "drafting %s was refused" % id)
			return _no("%s is not in seat %d's draft hand" % [id, seat])
		KIND_RECRUIT:
			if game.phase() != Match.Phase.AWAITING_RECRUIT:
				return _no("the game is not recruiting")
			var action: Variant = LeaderMove.Action.get(str(decision.get("action", "")))
			for option in game.recruit_options(seat):
				if String(option.leader.id) == id and option.action == action and option.is_legal():
					if not _paid_as_saved(option, decision):
						return _no("%s cannot be paid as it was" % id)
					return _or(game.recruit(option, seat), "recruiting with %s was refused" % id)
			return _no("%s is not a legal choice here" % id)
		KIND_EXTRA_RECRUIT:
			if game.phase() != Match.Phase.AWAITING_EXTRA_RECRUIT or not game.waiting_on().has(seat):
				return _no("no extra recruit is owed to seat %d" % seat)
			if id == "":
				return _or(game.complete_extra_recruit(null, seat), "declining was refused")
			for leader in game.state().seat_at(seat).leader_hand:
				if String(leader.id) == id:
					return _or(game.complete_extra_recruit(leader, seat), "recruiting %s was refused" % id)
			return _no("%s is not in seat %d's hand" % [id, seat])
		KIND_BURIAL:
			if game.phase() != Match.Phase.AWAITING_BURIAL or not game.waiting_on().has(seat):
				return _no("no burial is owed by seat %d" % seat)
			for leader in game.state().seat_at(seat).leaders:
				if String(leader.id) == id:
					return _or(game.complete_burial(leader, seat), "burying %s was refused" % id)
			return _no("seat %d has not recruited %s" % [seat, id])
	return _no("an unknown kind of decision")


## A stage is paid the cheapest way; the save's `pay` must agree. A screen to
## choose the seller for a leader's stage is LD8's, and will widen this.
static func _paid_as_saved(option: LeaderMove, decision: Dictionary) -> bool:
	if not decision.has("pay"):
		return option.plan == null or option.plan.is_trade_free()
	var pay: Variant = decision["pay"]
	if not pay is Array or (pay as Array).size() != 2 or option.plan == null:
		return false
	return option.plan.coins_to(Enums.Neighbour.LEFT) == int(pay[0]) \
		and option.plan.coins_to(Enums.Neighbour.RIGHT) == int(pay[1])


static func _no(why: String) -> TurnReport:
	return TurnReport.rejected([why] as Array[String])


static func _or(report: TurnReport, why: String) -> TurnReport:
	return report if report.ok else _no(why)
