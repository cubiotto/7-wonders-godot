class_name LeaderProtocol
extends RefCounted

## The Leaders expansion's picks as messages (LD7c2, docs/19). All static.
## `Protocol` checks the envelope and the fields every pick shares; this
## builds a device's leader picks and checks the fields they add. The decision
## that comes out is `LeaderDecisions`', and `SavedGame.play()` checks it
## against the game, so a leader pick takes the same single path as a card.
##
##   draft          {v, type: "draft", age, turn, leader}
##   recruit        {v, type: "recruit", age, turn, leader, action, pay?}
##   extra_recruit  {v, type: "extra_recruit", age, turn, leader -- "" declines}
##   burial         {v, type: "burial", age, turn, leader}

const FIELDS := {
	LeaderDecisions.KIND_DRAFT: {"required": ["v", "type", "age", "turn", "leader"], "optional": []},
	LeaderDecisions.KIND_RECRUIT: {"required": ["v", "type", "age", "turn", "leader", "action"], "optional": ["pay"]},
	LeaderDecisions.KIND_EXTRA_RECRUIT: {"required": ["v", "type", "age", "turn", "leader"], "optional": []},
	LeaderDecisions.KIND_BURIAL: {"required": ["v", "type", "age", "turn", "leader"], "optional": []},
}


# --- a device's messages ------------------------------------------------------

static func draft_message(leader: LeaderData, view: SeatView) -> String:
	return _pick(LeaderDecisions.draft(0, leader), view)


## One of `view.recruit_options`.
static func recruit_message(move: LeaderMove, view: SeatView) -> String:
	return _pick(LeaderDecisions.recruit(0, move), view)


## A leader from the hand, or null to decline.
static func extra_recruit_message(leader: LeaderData, view: SeatView) -> String:
	return _pick(LeaderDecisions.extra_recruit(0, leader), view)


static func burial_message(leader: LeaderData, view: SeatView) -> String:
	return _pick(LeaderDecisions.burial(0, leader), view)


static func _pick(decision: Dictionary, view: SeatView) -> String:
	decision["type"] = decision["kind"]
	decision.erase("kind")
	decision.erase("seat")
	decision["v"] = Protocol.VERSION
	decision["age"] = view.age
	decision["turn"] = view.turn
	return JSON.stringify(decision)


# --- the server: the fields a leader pick adds -----------------------------------

## Copies the checked leader fields of `d` into `decision`; the reason it
## cannot, or "".
static func read_into(type: String, d: Dictionary, decision: Dictionary) -> String:
	var may_decline := type == LeaderDecisions.KIND_EXTRA_RECRUIT
	if not Protocol._is_id(d["leader"], not may_decline):
		return "the leader is not a leader id"
	decision["leader"] = d["leader"]
	if d.has("action"):
		var action: Variant = d["action"]
		if not action is String or not LeaderMove.Action.has(action):
			return "the action is not one of %s" % [LeaderMove.Action.keys()]
		decision["action"] = action
	return ""
