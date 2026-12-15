class_name DecisionMark
extends IconCount

## Whether a person at the table has picked this turn's card (2026-10-25,
## the owner: "display when a player is finish picking their choices"): an
## hourglass and "Choosing" while they decide, the check and "Picked" once
## they have, beside their name on their board or strip.
##
## Only where it tells someone something: at a table of two or more people,
## and only on people's seats. An AI decides the moment the turn plays, so it
## never holds the table up; and alone against the AI, the turn plays as you
## pick, so there is never anyone to wait for. Hidden otherwise.
##
## A pick may be changed until the last person picks, so "Picked" is not
## final -- the hand says so to the one who picked.

enum State { NONE, CHOOSING, PICKED }

const CHOOSING_TEXT := "Choosing"
const PICKED_TEXT := "Picked"
const CHOOSING_WORDS := "Still choosing a card"
const PICKED_WORDS := "Has picked a card -- the turn plays when everyone has"

var _state := State.NONE


func _init() -> void:
	super()
	show_state(State.NONE)


## Draws `state`; NONE hides the mark.
func show_state(state: State) -> void:
	_state = state
	visible = state != State.NONE
	match state:
		State.CHOOSING:
			icon_name = &"choosing"
			show_value(CHOOSING_TEXT, CHOOSING_WORDS)
		State.PICKED:
			icon_name = &"picked"
			show_value(PICKED_TEXT, PICKED_WORDS)
		_:
			show_value("", "")


func state() -> State:
	return _state


## Every seat's state, by seat. While a turn's cards are picked, a person who
## owes one is CHOOSING and one who does not has PICKED. While a seventh card
## or a dig is decided, only that seat is CHOOSING -- the others are waiting,
## not choosing. NONE for AI seats, when fewer than two people sit at the
## table, and once the game is over.
static func states_for(player_count: int, humans: Array[int], waiting_on: Array[int],
		phase: Match.Phase) -> Dictionary:
	var states := {}
	for seat in player_count:
		states[seat] = State.NONE
	if humans.size() < 2 or phase == Match.Phase.FINISHED:
		return states
	for seat: int in humans:
		if waiting_on.has(seat):
			states[seat] = State.CHOOSING
		elif phase == Match.Phase.AWAITING_MOVE:
			states[seat] = State.PICKED
	return states
