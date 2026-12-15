class_name ConflictResolver
extends RefCounted

## Military conflict, resolved after the sixth turn of each age.
##
## Every seat compares its shields against **each neighbour separately**, so
## one seat can win on one side and lose on the other in the same age. That
## is the rulebook's own worked example: Alexandria on 3 shields takes a -1
## from Rhodes on 5 and a +3 from Ephesus on 2, in the same breath.
##
##   more shields  -> the victory token for the age just played, +1/+3/+5
##   fewer         -> a defeat token, always -1, whatever the age
##   equal         -> nothing
##
## A seat therefore takes 0, 1 or 2 tokens an age, and a total may end up
## negative. Tokens accumulate across all three ages and are never removed.

## Indexed by age; index 0 is unused so the ages read 1, 2, 3.
const VICTORY_TOKEN_BY_AGE := [0, 1, 3, 5]
const DEFEAT_TOKEN := -1


static func victory_token(age: int) -> int:
	if age < 1 or age >= VICTORY_TOKEN_BY_AGE.size():
		return 0
	return VICTORY_TOKEN_BY_AGE[age]


## Awards every token for one age and returns what happened. Draws are
## reported too, with a token of 0, because "nothing was awarded here" is
## worth having in the log.
static func resolve_age(state: GameState, age: int) -> Array[GameEvent]:
	var events: Array[GameEvent] = []
	var count := state.player_count()

	# Snapshot first. Tokens do not grant shields, so this is only to make
	# the comparison obviously independent of the order it runs in.
	var shields: Array[int] = []
	for seat in range(count):
		shields.append(state.seat_at(seat).shields())

	for seat in range(count):
		for side in [Enums.Neighbour.LEFT, Enums.Neighbour.RIGHT]:
			var other := state.neighbour_of(seat, side)
			var token := _compare(shields[seat], shields[other], age)
			if token != 0:
				state.seat_at(seat).add_conflict_token(token)
			events.append(GameEvent.conflict_resolved(seat, other, token))
			if token > 0:
				_pay_on_victory(state, seat, events)

	events.append(GameEvent.age_ended(age))
	return events


## Nero (Leaders, LD5c): coins from the bank for each victory token taken.
static func _pay_on_victory(state: GameState, seat: int, events: Array[GameEvent]) -> void:
	var coins := 0
	for effect in state.seat_at(seat).leader_effects():
		if effect is CoinTriggerEffect \
				and (effect as CoinTriggerEffect).trigger == CoinTriggerEffect.Trigger.VICTORY_TOKEN:
			coins += (effect as CoinTriggerEffect).coins
	if coins > 0:
		state.seat_at(seat).receive(coins)
		events.append(GameEvent.coins_from_bank(seat, coins))


static func _compare(mine: int, theirs: int, age: int) -> int:
	if mine > theirs:
		return victory_token(age)
	if mine < theirs:
		return DEFEAT_TOKEN
	return 0
