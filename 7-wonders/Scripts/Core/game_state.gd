class_name GameState
extends RefCounted

## Everything about one game in progress.
##
## Cloneable, and that is the point: the AI plans by copying a position and
## playing it forward. A single mutable field shared between a state and its
## clone would let a hypothetical move corrupt the real game, silently and
## much later. `clone()` is therefore the most safety-critical method here.
##
## ## Seating
##
## Seats are numbered **clockwise**. The rulebook pins the rest: Age I hands
## pass "to the left (clockwise)", so a seat's left neighbour is the next
## index round and its right neighbour is the previous one.

var seats: Array[PlayerState] = []
var age: int = 1
var turn: int = 1

## Cards discarded for coins, plus the unplayed 6th card of each age.
## Halicarnassus digs through this.
var discard_pile: Array[CardData] = []

var rng: SeededRng

## The Leaders expansion is in play (docs/19). Off unless `create()` is told.
var leaders_on: bool = false
## Leaders not dealt, or put back: "the rest go back in the box". Roma Night
## draws from here (LD5).
var leader_box: Array[LeaderData] = []


## Blank. Use `create()`; `clone()` needs a state it can fill itself.
func _init() -> void:
	pass


## With `p_leaders_on`, every seat starts with 6 coins instead of 3. Dealing
## the leaders is `LeaderDeal`'s job, not this one's.
static func create(wonders: Array[WonderData], p_rng: SeededRng,
		p_leaders_on: bool = false) -> GameState:
	assert(wonders.size() >= Enums.MIN_PLAYERS and wonders.size() <= Enums.MAX_PLAYERS,
		"7 Wonders seats 3 to 7 players, got %d" % wonders.size())
	var state := GameState.new()
	state.rng = p_rng
	state.leaders_on = p_leaders_on
	for index in range(wonders.size()):
		var seat := PlayerState.new(index, wonders[index])
		if p_leaders_on:
			seat.coins = Enums.LEADERS_STARTING_COINS
			seat.spendable_coins = Enums.LEADERS_STARTING_COINS
		state.seats.append(seat)
	return state


func player_count() -> int:
	return seats.size()


func seat_at(index: int) -> PlayerState:
	return seats[index]


func left_of(seat: int) -> int:
	return (seat + 1) % player_count()


func right_of(seat: int) -> int:
	return (seat + player_count() - 1) % player_count()


func neighbour_of(seat: int, side: Enums.Neighbour) -> int:
	return left_of(seat) if side == Enums.Neighbour.LEFT else right_of(seat)


## Which way hands travel this age: I left, II right, III left.
func pass_direction() -> Enums.Neighbour:
	return Enums.Neighbour.RIGHT if age == 2 else Enums.Neighbour.LEFT


## Snapshots every treasury. The coin-timing rule depends on this happening
## once, for everyone, before any choice is validated -- see TurnResolver.
func begin_turn() -> void:
	for seat in seats:
		seat.begin_turn()


## A copy that can be played forward without touching this one.
##
## Everything mutable is duplicated; CardData and WonderData are shared on
## purpose, because they are immutable and already shared by every game.
func clone() -> GameState:
	var copy := GameState.new()
	copy.age = age
	copy.turn = turn
	copy.discard_pile = discard_pile.duplicate()
	copy.leaders_on = leaders_on
	copy.leader_box = leader_box.duplicate()
	copy.rng = rng.clone() if rng != null else null
	for seat in seats:
		copy.seats.append(seat.clone())
	return copy
