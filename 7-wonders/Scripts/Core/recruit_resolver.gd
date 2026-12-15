class_name RecruitResolver
extends RefCounted

## A Leaders recruitment turn, at the start of each age (docs/19, LD4c). All
## static.
##
## "At the beginning of each Age ... simultaneously choose 1 of your Leaders",
## then recruit it (pay its cost in coins), build a wonder stage with it, or
## sell it for 3 coins. In Age III each seat holds 2: it plays 1, and "the
## unchosen Leader [goes] back in the box".
##
## It is a turn of its own (ruling L2, docs/04), and resolves like one:
##
##   1. Every choice is checked against the state as it stands. One bad
##      choice rejects the turn and nothing is applied.
##   2. Leaders are played. No money moves.
##   3. Every payer pays (recruits, and stages with their purchases); only
##      then does any receiver receive. The coin-timing rule, through
##      TurnResolver's own `settle()`.
##   4. Income lands: sales, and what a new stage pays (ruling L3: its
##      effects happen at once).
##   5. In Age III, each seat's leader not played goes back in the box.
##   6. Free builds earned (Halicarnassus) are reported, as TurnResolver does.
##
## The caller calls `GameState.begin_turn()` before collecting choices, as for
## any turn. Leader *effects* are LD5's: a recruited leader does nothing yet.

const SALE_COINS := Enums.DISCARD_COIN_REWARD


## What recruiting `leader` costs `seat` now: the printed cost for this age,
## less what LeaderCostEffects take off, never below 0 (ruling 3, docs/04).
##
##   free       the seat's own: Maecenas (once recruited), Roma Day's board
##   own        the seat's own: Roma Night's board, 2 less
##   neighbour  a neighbour's: Roma Night's board, 1 less for each neighbour
static func recruit_cost(state: GameState, seat: int, leader: LeaderData) -> int:
	var cost := leader.printed_cost(state.age)
	for effect in _cost_effects(state.seat_at(seat)):
		if effect.is_free:
			return 0
		cost -= effect.own_discount
	for neighbour in [state.left_of(seat), state.right_of(seat)]:
		for effect in _cost_effects(state.seat_at(neighbour)):
			cost -= effect.neighbour_discount
	return maxi(0, cost)


## The seat's leader-cost effects: its recruited leaders' and its board's.
static func _cost_effects(player: PlayerState) -> Array[LeaderCostEffect]:
	var found: Array[LeaderCostEffect] = []
	for effect in player.leader_effects() + player.wonder.data.board_effects:
		if effect is LeaderCostEffect:
			found.append(effect as LeaderCostEffect)
	return found


## Checks one choice. `paying` says whom the seat chose to buy from for a
## stage, as `MoveValidator.check()` takes it.
static func check(state: GameState, seat: int, leader: LeaderData,
		action: LeaderMove.Action, paying: CostPlan = null) -> LeaderMove:
	var player := state.seat_at(seat)
	if not state.leaders_on or leader == null or not leader in player.leader_hand:
		return LeaderMove.illegal(leader, action, Move.Status.NOT_IN_HAND)
	match action:
		LeaderMove.Action.RECRUIT:
			var cost := recruit_cost(state, seat, leader)
			if cost > player.spendable_coins:
				return LeaderMove.illegal(leader, action, Move.Status.COINS_SHORT, null, cost)
			return LeaderMove.legal(leader, action, null, cost)
		LeaderMove.Action.BUILD_WONDER_STAGE:
			var stage := MoveValidator.new(state, seat).check_stage(null, paying)
			if not stage.is_legal():
				return LeaderMove.illegal(leader, action, stage.status, stage.plan)
			return LeaderMove.legal(leader, action, stage.plan)
	return LeaderMove.legal(leader, LeaderMove.Action.SELL)


## Every legal choice for `seat`: each leader in hand, each action.
static func legal_moves(state: GameState, seat: int) -> Array[LeaderMove]:
	var moves: Array[LeaderMove] = []
	for leader in state.seat_at(seat).leader_hand:
		for action in [LeaderMove.Action.RECRUIT, LeaderMove.Action.BUILD_WONDER_STAGE,
				LeaderMove.Action.SELL]:
			var move := check(state, seat, leader, action)
			if move.is_legal():
				moves.append(move)
	return moves


## Resolves the turn. `choices` maps every seat to a LeaderMove.
static func resolve(state: GameState, choices: Dictionary) -> TurnResult:
	var validated := {}
	var errors := _validate(state, choices, validated)
	if not errors.is_empty():
		return TurnResult.rejected(errors)

	var result := TurnResult.new()
	var to_bank := {}
	var to_neighbour := {}
	var income := {}

	# --- 2. leaders are played ----------------------------------------
	for seat in range(state.player_count()):
		if not validated.has(seat):
			continue
		var move: LeaderMove = validated[seat]
		var player := state.seat_at(seat)
		player.leader_hand.erase(move.leader)
		match move.action:
			LeaderMove.Action.RECRUIT:
				player.leaders.append(move.leader)
				if move.coins > 0:
					to_bank[seat] = int(to_bank.get(seat, 0)) + move.coins
				# Croesus: coins from the bank on recruiting, with the turn's income.
				income[seat] = int(income.get(seat, 0)) + coins_on_recruit(move.leader)
				result.events.append(GameEvent.leader_recruited(seat, move.leader, move.coins))
			LeaderMove.Action.BUILD_WONDER_STAGE:
				player.build_wonder_stage()
				TurnResolver.record_cost(state, seat, _as_stage_move(move), to_bank, to_neighbour)
				result.events.append(GameEvent.stage_built_with_leader(
					seat, move.leader, player.wonder.built_count))
			LeaderMove.Action.SELL:
				income[seat] = int(income.get(seat, 0)) + SALE_COINS
				result.events.append(GameEvent.leader_sold(seat, move.leader, SALE_COINS))

	# --- 4. a new stage pays at once, once every seat has played ------
	for seat in range(state.player_count()):
		var move: LeaderMove = validated.get(seat)
		if move != null and move.action == LeaderMove.Action.BUILD_WONDER_STAGE:
			income[seat] = int(income.get(seat, 0)) \
				+ TurnResolver.immediate_coins(_as_stage_move(move), state, seat)

	# --- 3 and 4: everyone pays, then everyone receives ---------------
	TurnResolver.settle(state, to_bank, to_neighbour, result.events)
	TurnResolver.pay_income(state, income, result.events)
	LeaderStages.apply(state, result)   # Roma Night: draw 4, extra recruits

	# --- 5. Age III: the leader not played goes back in the box,
	#        unless the board keeps it (Roma Night) --------------------
	if state.age >= 3:
		for seat in range(state.player_count()):
			var player := state.seat_at(seat)
			if _keeps_leaders(player):
				continue
			for leader in player.leader_hand:
				state.leader_box.append(leader)
				result.events.append(GameEvent.leader_returned(seat, leader))
			player.leader_hand.clear()

	# --- 6. free builds -----------------------------------------------
	# Halicarnassus first, then Solomon (ruling L4), as the list is settled
	# in order. Solomon digs "at the end of the turn" he is recruited.
	TurnResolver.offer_free_builds(state, result)
	offer_leader_digs(state, result)
	return result


## Coins a leader pays out the moment it is recruited (Croesus).
static func coins_on_recruit(leader: LeaderData) -> int:
	var total := 0
	for effect in leader.effects:
		if effect is CoinEffect:
			total += (effect as CoinEffect).coins
	return total


## Solomon: each leader recruited this turn that digs the discard pile is
## offered the pile, as a Halicarnassus stage is. An empty pile (Age I)
## offers nothing.
static func offer_leader_digs(state: GameState, result: TurnResult) -> void:
	for event in result.events:
		if event.kind != GameEvent.Kind.LEADER_RECRUITED:
			continue
		for effect in event.leader.effects:
			if effect is FreeBuildEffect \
					and (effect as FreeBuildEffect).source == FreeBuildEffect.Source.DISCARD_PILE:
				var options := TurnResolver.buildable_from(state.discard_pile, state.seat_at(event.seat))
				if not options.is_empty():
					result.pending_free_builds.append(PendingFreeBuild.new(
						event.seat, FreeBuildEffect.Source.DISCARD_PILE, options))


## Every seat holding a leader must choose one legal move; a seat with none
## may not choose.
static func _validate(state: GameState, choices: Dictionary,
		validated: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if not state.leaders_on:
		errors.append("this is not a Leaders game")
		return errors
	for seat in range(state.player_count()):
		var holds := not state.seat_at(seat).leader_hand.is_empty()
		if not choices.has(seat):
			if holds:
				errors.append("seat %d did not choose" % seat)
			continue
		var submitted: LeaderMove = choices[seat]
		if submitted == null:
			errors.append("seat %d submitted nothing" % seat)
			continue
		var move := check(state, seat, submitted.leader, submitted.action, submitted.plan)
		if not move.is_legal():
			errors.append("seat %d: %s" % [seat, move.describe()])
			continue
		validated[seat] = move
	for seat in choices:
		if seat < 0 or seat >= state.player_count():
			errors.append("no such seat: %s" % seat)
	return errors


## The stage, as the base turn's helpers read it: no card, the plan paid.
static func _as_stage_move(move: LeaderMove) -> Move:
	return Move.legal(null, Enums.ActionType.BUILD_WONDER_STAGE, move.plan)


## Roma Night: its board keeps Age III's unplayed leader.
static func _keeps_leaders(player: PlayerState) -> bool:
	for effect in player.wonder.data.board_effects:
		if effect is KeepLeadersEffect:
			return true
	return false
