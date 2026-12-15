class_name LeaderDeal
extends RefCounted

## Deals the leaders at the start of a Leaders game (docs/19, LD4a).
##
## "Randomly and secretly deal 4 Leader cards to each player. Remaining
## Leaders are put back in the box." Each seat's 4 land in its `draft_hand`,
## the hand the selection phase passes round (LeaderDraft, LD4b); the rest go
## to `GameState.leader_box`.
##
## The catalogue is sorted by id before it is shuffled, as DeckBuilder's is.
## Directory listing order is not guaranteed stable, and an unsorted catalogue
## would make the same seed deal different leaders on different machines.

const LEADERS_DIR := "res://Data/Leaders"
const PER_SEAT := 4


## Every Standard leader, sorted by id. Expert and Cities leaders are not in
## play (docs/19: Expert waits for LD9, Cities is out of scope).
static func load_standard() -> Array[LeaderData]:
	var leaders: Array[LeaderData] = []
	for file in ResourceLoader.list_directory(LEADERS_DIR):
		if not file.ends_with(".tres"):
			continue
		var leader: LeaderData = load("%s/%s" % [LEADERS_DIR, file])
		if leader != null:
			leaders.append(leader)
	return standard_of(leaders)


## The Standard leaders among `leaders`, sorted by id. Separate from the
## loading so the filter can be tested before any Expert data exists.
static func standard_of(leaders: Array[LeaderData]) -> Array[LeaderData]:
	var standard: Array[LeaderData] = []
	for leader in leaders:
		if leader.deck == LeaderData.Deck.STANDARD:
			standard.append(leader)
	standard.sort_custom(func(a: LeaderData, b: LeaderData) -> bool:
		return String(a.id) < String(b.id))
	return standard


## Shuffles `catalogue` on the state's generator and deals PER_SEAT to each
## seat, in seat order; the rest go in the box. `catalogue` must be sorted
## (`load_standard()` is) and is not changed.
static func deal(state: GameState, catalogue: Array[LeaderData]) -> void:
	assert(state.leaders_on, "leaders are dealt only in a Leaders game")
	assert(catalogue.size() >= PER_SEAT * state.player_count(),
		"%d leaders cannot deal %d to %d seats" % [catalogue.size(), PER_SEAT, state.player_count()])
	var pile := catalogue.duplicate()
	state.rng.shuffle(pile)
	for seat in state.seats:
		seat.draft_hand.clear()
		for i in PER_SEAT:
			seat.draft_hand.append(pile.pop_back())
	state.leader_box.assign(pile)
