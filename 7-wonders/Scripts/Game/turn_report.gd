class_name TurnReport
extends RefCounted

## What one step of a `Match` did, for the controller to log and show.
##
## A step is a human move being resolved, or a human's dig being settled.
## Either may carry the rest of the turn with it -- every AI seat's choice,
## any AI dig, and when a sixth turn closes an age, that age's conflict.

var ok := true
var errors: Array[String] = []

## Everything Core reported, in the order it happened: the turn's builds,
## discards and coins, then any digs, then the age's conflict.
var events: Array[GameEvent] = []

## The age this step closed, or 0 if it closed none.
var age_ended := 0

## The game is over; `Match.standings()` has the result.
var is_finished := false

## The human is owed a card from the discard pile, and nothing moves on until
## `Match.complete_dig()` settles it.
var is_awaiting_dig := false

## The human is at Babylon B on a sixth turn, and nothing is resolved until
## `Match.complete_seventh()` says what to do with the other card.
var is_awaiting_seventh := false


static func rejected(reasons: Array[String]) -> TurnReport:
	var report := TurnReport.new()
	report.ok = false
	report.errors = reasons
	return report
