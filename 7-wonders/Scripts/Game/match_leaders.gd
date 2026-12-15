class_name MatchLeaders
extends RefCounted

## The Leaders expansion's part of a `Match` (LD7a, docs/19): the leader AIs,
## the picks being collected, and the options a human seat is shown.
##
## `Match` keeps the state machine -- the phases, the queue of decisions owed
## after a turn -- and asks this for everything about leaders. Kept apart so
## `Match` does not grow by it.
##
## Every AI seat and every human seat's stand-in has a `LeaderAi` sharing its
## seat's generator with that seat's `AiPlayer`, as `AiArena` gives it, so a
## Leaders game every human sits out is the arena's, move for move.

## One per seat: a `LeaderAi`, or null for a human seat.
var _ais: Array = []
## One per human seat: the `LeaderAi` that `act_for(seat, STAND_IN)` asks.
var _stand_ins := {}
## This round's or this turn's human picks: seat to LeaderData (draft) or
## LeaderMove (recruitment).
var picks := {}


func _init(ais: Array, stand_ins: Dictionary) -> void:
	_ais = ais
	_stand_ins = stand_ins


# --- the draft -----------------------------------------------------------------

## A human seat's draft hand, in order.
static func draft_hand(state: GameState, seat: int) -> Array[LeaderData]:
	return state.seat_at(seat).draft_hand.duplicate()


## Every pick in, the AI seats' added in seat order, and the round resolved.
func resolve_draft_round(state: GameState) -> TurnResult:
	var all := {}
	for seat in state.player_count():
		all[seat] = picks[seat] if picks.has(seat) else (_ais[seat] as LeaderAi).choose_draft_pick(state, seat)
	return LeaderDraft.resolve_round(state, all)


# --- the recruitment turn ------------------------------------------------------

## Every leader in a human seat's hand against every action, legal or not, in
## hand order -- the refused ones carry their reason.
static func recruit_options(state: GameState, seat: int) -> Array[LeaderMove]:
	var options: Array[LeaderMove] = []
	for leader in state.seat_at(seat).leader_hand:
		for action in [LeaderMove.Action.RECRUIT, LeaderMove.Action.BUILD_WONDER_STAGE,
				LeaderMove.Action.SELL]:
			options.append(RecruitResolver.check(state, seat, leader, action))
	return options


## Every pick in, the AI seats' added in seat order, and the turn resolved. A
## seat holding no leader sits it out.
func resolve_recruitment(state: GameState) -> TurnResult:
	var all := {}
	for seat in state.player_count():
		if picks.has(seat):
			all[seat] = picks[seat]
		elif _ais[seat] != null and not state.seat_at(seat).leader_hand.is_empty():
			all[seat] = (_ais[seat] as LeaderAi).choose_recruit(state, seat)
	return RecruitResolver.resolve(state, all)


# --- after a turn ----------------------------------------------------------------

## An AI seat's Roma Night extra recruit, or null to decline.
func ai_extra_recruit(state: GameState, seat: int) -> LeaderData:
	return (_ais[seat] as LeaderAi).choose_extra_recruit(state, seat)


## An AI seat's Abu Simbel burial.
func ai_burial(state: GameState, seat: int) -> LeaderData:
	return (_ais[seat] as LeaderAi).choose_burial(state, seat)


# --- a human seat's decision made for it (Match.act_for) -------------------------
#
# The timer's rule (docs/19, LD7): the leftmost leader kept, sold or buried,
# and Roma's extra recruit declined. The stand-in asks the seat's Medium AI.

func draft_for(state: GameState, seat: int, stand_in: bool) -> LeaderData:
	if stand_in:
		return (_stand_ins[seat] as LeaderAi).choose_draft_pick(state, seat)
	return state.seat_at(seat).draft_hand[0]


func recruit_for(state: GameState, seat: int, stand_in: bool) -> LeaderMove:
	if stand_in:
		return (_stand_ins[seat] as LeaderAi).choose_recruit(state, seat)
	var leader: LeaderData = state.seat_at(seat).leader_hand[0]
	return RecruitResolver.check(state, seat, leader, LeaderMove.Action.SELL)


func extra_recruit_for(state: GameState, seat: int, stand_in: bool) -> LeaderData:
	return (_stand_ins[seat] as LeaderAi).choose_extra_recruit(state, seat) if stand_in else null


func burial_for(state: GameState, seat: int, stand_in: bool) -> LeaderData:
	if stand_in:
		return (_stand_ins[seat] as LeaderAi).choose_burial(state, seat)
	return state.seat_at(seat).leaders[0]
