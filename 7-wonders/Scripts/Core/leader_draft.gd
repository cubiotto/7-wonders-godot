class_name LeaderDraft
extends RefCounted

## The Leaders selection phase, before Age I (docs/19, LD4b). All static.
##
## "Simultaneously and secretly choose 1 Leader card from those in your hand
## and put it face down in front of you. When all players have chosen their
## card, pass your hand of cards to the neighbor on your right ... Repeat the
## previous two steps until you receive and keep a single card." After 4
## rounds every seat holds 4 leaders.
##
## A round is like a turn: every seat's pick is checked before any is applied,
## and one bad pick rejects the whole round. The draft always passes **to the
## right**, whatever the age deck does: seat s hands its leftovers to
## `right_of(s)`.
##
## Deal first (LeaderDeal); call `resolve_round()` until `is_done()`.


## Rounds still to play: the size of the hand each seat is holding.
static func rounds_left(state: GameState) -> int:
	return state.seat_at(0).draft_hand.size() if state.player_count() > 0 else 0


static func is_done(state: GameState) -> bool:
	return rounds_left(state) == 0


## Applies one round. `picks` maps every seat to a LeaderData from its own
## draft hand. The pick goes face down into `leader_hand`, then every hand
## moves one seat to the right.
static func resolve_round(state: GameState, picks: Dictionary) -> TurnResult:
	var errors := _validate(state, picks)
	if not errors.is_empty():
		return TurnResult.rejected(errors)

	var count := state.player_count()
	for seat in range(count):
		var player := state.seat_at(seat)
		var pick: LeaderData = picks[seat]
		player.draft_hand.remove_at(player.draft_hand.find(pick))
		player.leader_hand.append(pick)

	var passing: Array = []
	for seat in range(count):
		passing.append(state.seat_at(seat).draft_hand)
	for seat in range(count):
		state.seat_at(state.right_of(seat)).draft_hand = passing[seat]
	return TurnResult.new()


static func _validate(state: GameState, picks: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if not state.leaders_on:
		errors.append("this is not a Leaders game")
		return errors
	if is_done(state):
		errors.append("the draft is over")
		return errors
	for seat in range(state.player_count()):
		if not picks.has(seat):
			errors.append("seat %d did not pick" % seat)
			continue
		var pick: LeaderData = picks[seat]
		if pick == null:
			errors.append("seat %d picked nothing" % seat)
		elif not pick in state.seat_at(seat).draft_hand:
			errors.append("seat %d: %s is not in its hand" % [seat, pick.id])
	for seat in picks:
		if seat < 0 or seat >= state.player_count():
			errors.append("no such seat: %s" % seat)
	return errors
