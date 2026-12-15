class_name TurnResult
extends RefCounted

## What came of resolving one turn.
##
## A turn either resolves, producing an event list, or is rejected with
## reasons and nothing applied. It is never half-applied: TurnResolver
## validates every seat's choice before it touches the state, because a
## partially resolved simultaneous turn is not a state the rules describe.

var ok: bool = true
var events: Array[GameEvent] = []
var errors: Array[String] = []

## Free builds earned this turn and not yet chosen — Halicarnassus' dig
## through the discard pile. Empty on almost every turn of almost every game.
##
## When this is not empty the turn is **finished but not closed**: the state is
## consistent and hands have already passed, but one seat is still owed a card.
## The caller settles each one with `TurnResolver.complete_free_build()` before
## starting the next turn.
##
## It is a list rather than a single entry only because nothing in the rules
## forbids two seats being owed one at once. In the base game it cannot happen
## — there is one Halicarnassus and one of each wonder per table — so in
## practice this holds zero or one.
var pending_free_builds: Array[PendingFreeBuild] = []

## Seats owed an extra leader recruit by a stage (Roma Night, LD5d). The
## caller settles each with `LeaderStages.complete_extra_recruit()`.
var pending_recruits: Array[int] = []

## Seats that must bury a recruited leader (Abu Simbel, LD5e). Not optional:
## the caller settles each with `LeaderStages.complete_burial()`.
var pending_burials: Array[int] = []


static func rejected(reasons: Array[String]) -> TurnResult:
	var result := TurnResult.new()
	result.ok = false
	result.errors = reasons
	return result


func describe() -> String:
	if not ok:
		return "turn rejected: " + "; ".join(errors)
	var lines: Array[String] = []
	for event in events:
		lines.append(event.describe())
	return "\n".join(lines)
