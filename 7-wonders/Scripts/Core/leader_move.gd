class_name LeaderMove
extends RefCounted

## One seat's choice on a Leaders recruitment turn, checked (docs/19, LD4c).
##
## Its own type rather than a `Move`: `Move.card` is an Age card, and every
## validator, resolver and AI weight reads it as one. Keeping leaders apart is
## what leaves a game without Leaders exactly as it was.
##
## Made by `RecruitResolver.check()`. A submitted move says only which leader
## and what to do with it (and, for a stage, whom the seat chose to pay);
## `RecruitResolver.resolve()` checks it again before anything is applied.

enum Action { RECRUIT, BUILD_WONDER_STAGE, SELL }

var leader: LeaderData
var action: Action = Action.SELL
## What the stage costs and whom it pays, for BUILD_WONDER_STAGE.
var plan: CostPlan
## Coins to the bank, for RECRUIT.
var coins: int = 0
var status: Move.Status = Move.Status.LEGAL


static func legal(p_leader: LeaderData, p_action: Action, p_plan: CostPlan = null,
		p_coins: int = 0) -> LeaderMove:
	var move := LeaderMove.new()
	move.leader = p_leader
	move.action = p_action
	move.plan = p_plan
	move.coins = p_coins
	return move


static func illegal(p_leader: LeaderData, p_action: Action, p_status: Move.Status,
		p_plan: CostPlan = null, p_coins: int = 0) -> LeaderMove:
	var move := legal(p_leader, p_action, p_plan, p_coins)
	move.status = p_status
	return move


func is_legal() -> bool:
	return status == Move.Status.LEGAL


func describe() -> String:
	var name := leader.title if leader != null else "a leader"
	var what := "sell %s" % name
	match action:
		Action.RECRUIT:
			what = "recruit %s for %d coins" % [name, coins]
		Action.BUILD_WONDER_STAGE:
			what = "build a wonder stage with %s" % name
			if plan != null and plan.total_coins() > 0:
				what += " (%s)" % plan.describe()
	if not is_legal():
		return "%s -- illegal (%s)" % [what, Move.Status.find_key(status)]
	return what
