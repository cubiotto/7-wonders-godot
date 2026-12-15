class_name Move
extends RefCounted

## One candidate action: a card, what to do with it, and what it would cost.
##
## Produced by MoveValidator. An illegal move is still returned rather than
## dropped, so the UI can grey a card out and say why, and so the AI can tell
## "cannot afford" from "already built".

enum Status {
	LEGAL,
	NOT_IN_HAND,          ## the card is not this seat's to play
	DUPLICATE_STRUCTURE,  ## never two structures with the same name
	WONDER_COMPLETE,      ## no stage left to build
	RESOURCES_SHORT,      ## nobody produces enough, at any price
	COINS_SHORT,          ## buyable, but not with the coins held at turn start
	PAYMENT_NOT_OFFERED,  ## affordable, but not paid that way -- PL2b's choice of seller
	NO_LEADER_TO_BURY,    ## an Abu Simbel stage needs a recruited leader to bury (LD5e)
}

var card: CardData
var action: Enums.ActionType = Enums.ActionType.DISCARD_FOR_COINS
var plan: CostPlan
var status: Status = Status.LEGAL

## The build costs nothing because a wonder ability waives it — Olympia Day's
## first card of a colour, or Olympia Night's first or sixth turn of an age —
## rather than because of a chain. Set by `MoveValidator`, never by a player:
## the waivers are automatic, since a free build is never worse than a paid
## one, and `TurnResolver` re-validates every submitted move, so the flag
## cannot be claimed. It is here so the UI can say why a card is free.
var uses_free_build: bool = false

## Built free through a chain. Set by MoveValidator; Vitruvius pays on it (LD5c).
var by_chain: bool = false


static func legal(p_card: CardData, p_action: Enums.ActionType,
		p_plan: CostPlan, p_uses_free_build: bool = false) -> Move:
	var move := Move.new()
	move.card = p_card
	move.action = p_action
	move.plan = p_plan
	move.status = Status.LEGAL
	move.uses_free_build = p_uses_free_build
	return move


static func illegal(p_card: CardData, p_action: Enums.ActionType,
		p_status: Status, p_plan: CostPlan = null) -> Move:
	var move := Move.new()
	move.card = p_card
	move.action = p_action
	move.plan = p_plan
	move.status = p_status
	return move


func is_legal() -> bool:
	return status == Status.LEGAL


## Nothing leaves the treasury. True for a chained build, a wonder stage with
## a free cost, and a discard.
func is_free() -> bool:
	return plan == null or plan.total_coins() == 0


func describe() -> String:
	var what := "play %s" % (card.title if card != null else "a card")
	match action:
		Enums.ActionType.BUILD_STRUCTURE:
			what = "build %s" % (card.title if card != null else "a card")
		Enums.ActionType.BUILD_WONDER_STAGE:
			what = "build a wonder stage"
		Enums.ActionType.DISCARD_FOR_COINS:
			what = "discard %s for coins" % (card.title if card != null else "a card")
	if not is_legal():
		return "%s -- illegal (%s)" % [what, _status_name()]
	if uses_free_build:
		return "%s (free, by the wonder)" % what
	if plan != null and plan.total_coins() > 0:
		return "%s (%s)" % [what, plan.describe()]
	return what


func _status_name() -> String:
	match status:
		Status.NOT_IN_HAND: return "not in hand"
		Status.DUPLICATE_STRUCTURE: return "already built"
		Status.WONDER_COMPLETE: return "wonder finished"
		Status.RESOURCES_SHORT: return "cannot produce or buy the resources"
		Status.COINS_SHORT: return "not enough coins"
		Status.PAYMENT_NOT_OFFERED: return "not a way to pay on offer"
		Status.NO_LEADER_TO_BURY: return "no recruited leader to bury"
	return "legal"
