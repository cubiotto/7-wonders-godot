class_name LeaderStages
extends RefCounted

## Wonder stages that act on leaders: Roma Night's (LD5d) and Abu Simbel's
## (LD5e, docs/19). All static.
##
##   Abu Simbel's bury  a recruited leader goes face down under the board;
##                      a required choice, `TurnResult.pending_burials`,
##                      settled by `complete_burial()`
##
##   stage 1  DrawLeadersEffect  draw 4 leaders from the box, at random, into
##                               the leader hand -- at once
##   stages 2, 3  ExtraRecruitEffect  recruit one more leader, paying its cost
##
## The draw needs no choice, so it happens as the stage is built. The extra
## recruit is a choice, so it is reported in `TurnResult.pending_recruits` and
## settled by the caller with `complete_extra_recruit()`, as Halicarnassus'
## dig is with `TurnResolver.complete_free_build()`. It is paid from the
## stage's turn budget: coins arriving that turn cannot pay for it.
##
## Every resolver that can build a stage calls `apply()`: TurnResolver's turn
## and seventh card, and RecruitResolver's turn. Without Leaders no stage
## carries these effects, so it does nothing.


## Draws for each stage built this turn that draws, and reports each extra
## recruit owed to a seat holding a leader.
static func apply(state: GameState, result: TurnResult) -> void:
	for event in result.events:
		if event.kind != GameEvent.Kind.WONDER_STAGE_BUILT:
			continue
		var player := state.seat_at(event.seat)
		var stage: WonderStage = player.wonder.data.stages[event.amount - 1]
		for effect in stage.effects:
			if effect is DrawLeadersEffect:
				_draw(state, player, (effect as DrawLeadersEffect).count)
			elif effect is ExtraRecruitEffect and not player.leader_hand.is_empty():
				result.pending_recruits.append(event.seat)
			elif effect is BuryLeaderEffect:
				# MoveValidator refused the stage without a recruited leader, so
				# there is always one to bury.
				result.pending_burials.append(event.seat)


## Abu Simbel (LD5e): turns one of the seat's recruited leaders face down
## under the board. Its effect ends; it scores at game end (Scorer). Not
## optional, so null is refused, as is a leader the seat has not recruited.
static func complete_burial(state: GameState, seat: int, leader: LeaderData) -> TurnResult:
	var player := state.seat_at(seat)
	if leader == null or not leader in player.leaders:
		return TurnResult.rejected(["seat %d must bury a leader it has recruited" % seat])
	player.leaders.erase(leader)
	player.buried.append(leader)
	return TurnResult.new()


## Settles one extra recruit. `leader` null declines. Refused if the leader is
## not in the seat's hand or costs more than the turn's budget has left.
static func complete_extra_recruit(state: GameState, seat: int, leader: LeaderData) -> TurnResult:
	var result := TurnResult.new()
	if leader == null:
		return result
	var player := state.seat_at(seat)
	if not leader in player.leader_hand:
		return TurnResult.rejected(["seat %d: %s is not in its hand" % [seat, leader.id]])
	var cost := RecruitResolver.recruit_cost(state, seat, leader)
	if cost > player.spendable_coins:
		return TurnResult.rejected(["seat %d cannot pay %d for %s" % [seat, cost, leader.id]])
	player.leader_hand.erase(leader)
	player.leaders.append(leader)
	if cost > 0:
		player.pay(cost)
		result.events.append(GameEvent.coins_to_bank(seat, cost))
	result.events.append(GameEvent.leader_recruited(seat, leader, cost))
	var income := RecruitResolver.coins_on_recruit(leader)
	if income > 0:
		player.receive(income)
		result.events.append(GameEvent.coins_from_bank(seat, income))
	RecruitResolver.offer_leader_digs(state, result)
	return result


static func _draw(state: GameState, player: PlayerState, count: int) -> void:
	for i in mini(count, state.leader_box.size()):
		var index := state.rng.randi_range(0, state.leader_box.size() - 1)
		player.leader_hand.append(state.leader_box[index])
		state.leader_box.remove_at(index)
