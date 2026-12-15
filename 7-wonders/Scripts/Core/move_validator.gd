class_name MoveValidator
extends RefCounted

## What one seat may legally do this turn, and what each option costs.
##
## Construct one per seat per turn and ask it many questions. It builds the
## three production pools, the trade rates and a CostResolver once, in the
## constructor -- doing that per card would be wasteful for the UI and far
## worse for an AI that examines thousands of positions.
##
## The figure it works from is `spendable_coins`, never `coins`. That
## is the coin-timing rule: money arriving during a turn cannot be spent in
## the same turn.
##
## ## The three actions
##
##   BUILD_STRUCTURE     pay the card's cost, add it to the city
##   BUILD_WONDER_STAGE  pay the cost printed on the BOARD; the card is only
##                       a face-down marker, so any card in hand will do
##   DISCARD_FOR_COINS   always legal, always 3 coins
##
## A discard is always worth 3 coins here. The rulebook's no-coin discard is
## the *leftover* card of the sixth turn, which nobody chooses to play -- the
## turn loop handles that, not this class.
##
## ## Olympia's waivers
##
## Olympia Day builds the first card of each colour for nothing; Olympia Night
## builds the card played on the first and on the sixth turn of an age for
## nothing. All are standing cost waivers, like a chain, and are applied
## here automatically: a free build is never worse than a paid one, so there
## is nothing for the player to choose. `Move.uses_free_build` records that a
## waiver, not a chain, made the build free.
##
## A waiver pays a cost; it does not make an illegal build legal. A structure
## the city already holds is refused with or without one, and a wonder stage
## or a discard has no card cost to waive.

var _state: GameState
var _seat: int
var _player: PlayerState
var _resolver: CostResolver

const ALL_ACTIONS: Array[Enums.ActionType] = [
	Enums.ActionType.BUILD_STRUCTURE,
	Enums.ActionType.BUILD_WONDER_STAGE,
	Enums.ActionType.DISCARD_FOR_COINS,
]


func _init(state: GameState, seat: int) -> void:
	_state = state
	_seat = seat
	_player = state.seat_at(seat)
	var left := state.seat_at(state.left_of(seat))
	var right := state.seat_at(state.right_of(seat))
	_resolver = CostResolver.new(
		_player.production_own(),
		left.production_for_sale(),
		right.production_for_sale(),
		_player.trade_rates(),
		_player.spendable_coins)


## Every legal option, in hand order then action order so the list is stable.
## This is also the AI's input.
func legal_moves() -> Array[Move]:
	var moves: Array[Move] = []
	for card in _player.hand:
		for action in ALL_ACTIONS:
			var move := check(card, action)
			if move.is_legal():
				moves.append(move)
	return moves


## The rulebook's forced discard: if neither the structure nor a wonder stage
## can be afforded, the player has to discard.
##
## A waiver that covers a card in hand lifts it for that card.
func must_discard() -> bool:
	for move in legal_moves():
		if move.action != Enums.ActionType.DISCARD_FOR_COINS:
			return false
	return true


## Whether a wonder ability builds `card` for nothing this turn, as a
## structure. Asked of the city BEFORE the card is added, so "the first of its
## colour" means none of that colour is built yet. Says nothing about whether
## the build is legal otherwise -- `check()` refuses a duplicate first.
func waives(card: CardData) -> bool:
	if card == null:
		return false
	if waives_this_turn():
		return true
	for effect in _player.all_effects():
		if effect is FirstOfColourFreeEffect \
				and _player.city.count_of_color(card.color) == 0:
			return true
	return false


## Olympia Night: whether whatever card this seat builds THIS turn is free,
## because it is the first turn of the age (stage 1) or the sixth (stage 2).
##
## Only the stages already built count, which is the owner's ruling (docs/04):
## stage 1 must be up before the age begins -- and on the first turn nothing
## has been built yet this age, so any stage 1 here was built in an earlier
## one -- and stage 2 before the sixth turn. Using the card for a wonder stage
## or selling it instead gives the turn's free build up; nothing carries over,
## because nothing is stored.
func waives_this_turn() -> bool:
	for effect in _player.all_effects():
		if not (effect is AgeTurnFreeBuildEffect):
			continue
		match (effect as AgeTurnFreeBuildEffect).turn:
			AgeTurnFreeBuildEffect.Turn.FIRST:
				if _state.turn == 1:
					return true
			AgeTurnFreeBuildEffect.Turn.LAST:
				if _state.turn == Enums.TURNS_PER_AGE:
					return true
	return false


## `card` played as `action`, judged against this turn. `paying`, when given,
## is the way to pay the player chose (PL2b): a move that buys resources is
## then paid that way if it is one of `ways_to_pay()`, and refused with
## PAYMENT_NOT_OFFERED if not. Without it, or when nothing has to be bought,
## the plan is the cheapest -- which is what every AI move carries.
func check(card: CardData, action: Enums.ActionType, paying: CostPlan = null) -> Move:
	if card == null or not _player.hand.has(card):
		return Move.illegal(card, action, Move.Status.NOT_IN_HAND)

	match action:
		Enums.ActionType.BUILD_STRUCTURE:
			# Order matters: a chain waives the cost, not the legality, so a
			# duplicate is refused before the chain is even looked at. The
			# wonder waivers are cost waivers too, and come after it for the
			# same reason.
			if _player.city.has_structure(card.id):
				return Move.illegal(card, action, Move.Status.DUPLICATE_STRUCTURE)
			if _player.city.has_chain_to(card):
				var chained := Move.legal(card, action, CostPlan.no_cost())
				chained.by_chain = true   # Vitruvius pays on this (LD5c)
				return chained
			if CostVariants.builds_colour_free(_player, card):   # Ramses: every purple card free
				return Move.legal(card, action, CostPlan.no_cost())
			if waives(card):
				return Move.legal(card, action, CostPlan.no_cost(), true)
			return _paid(card, action, card.cost, paying)

		Enums.ActionType.BUILD_WONDER_STAGE:
			return check_stage(card, paying)

		Enums.ActionType.DISCARD_FOR_COINS:
			return Move.legal(card, action, CostPlan.no_cost())

	return Move.illegal(card, action, Move.Status.NOT_IN_HAND)


## Every way the player may pay for `card` played as `action`, each a legal
## move, most to the left first (`CostResolver.every_plan()`). One move when
## there is nothing to choose -- a chain, a waiver, a discard, own production,
## or a single seller; none when the move is refused.
## The seat's next wonder stage, paid for as `check()` pays for one. `marker`
## is the card tucked under the board, and is not checked against the hand:
## `check()` has done that. A Leaders recruitment turn builds a stage with a
## leader instead, and passes null (RecruitResolver, docs/19).
func check_stage(marker: CardData = null, paying: CostPlan = null) -> Move:
	var action := Enums.ActionType.BUILD_WONDER_STAGE
	var stage := _player.wonder.next_stage()
	if stage == null:
		return Move.illegal(marker, action, Move.Status.WONDER_COMPLETE)
	# Abu Simbel: the stage is built only by burying a recruited leader (the
	# owner's ruling, docs/04).
	if _player.leaders.is_empty() and stage.effects.any(func(e: CardEffect) -> bool: return e is BuryLeaderEffect):
		return Move.illegal(marker, action, Move.Status.NO_LEADER_TO_BURY)
	return _paid(marker, action, stage.cost, paying)


func ways_to_pay(card: CardData, action: Enums.ActionType) -> Array[Move]:
	var ways: Array[Move] = []
	var move := check(card, action)
	if not move.is_legal():
		return ways
	if move.plan.is_trade_free():
		ways.append(move)
		return ways
	for plan: CostPlan in _every_plan(card, action, _cost_of(card, action)):
		ways.append(Move.legal(card, action, plan))
	return ways


## What the move pays for, once chains and waivers are ruled out.
func _cost_of(card: CardData, action: Enums.ActionType) -> CostData:
	if action == Enums.ActionType.BUILD_WONDER_STAGE:
		return _player.wonder.next_stage().cost
	return card.cost


func _paid(card: CardData, action: Enums.ActionType, cost: CostData,
		paying: CostPlan) -> Move:
	var best: CostPlan = null
	for variant in CostVariants.of(_player, card, action, cost):   # leaders, LD5c
		best = CostVariants.better(best, _resolver.resolve(variant))
	var move := _from_plan(card, action, best)
	if paying == null or not move.is_legal() or move.plan.is_trade_free() \
			or paying.same_payment(move.plan):
		return move
	for plan: CostPlan in _every_plan(card, action, cost):
		if paying.same_payment(plan):
			return Move.legal(card, action, plan)
	return Move.illegal(card, action, Move.Status.PAYMENT_NOT_OFFERED, paying)


func _from_plan(card: CardData, action: Enums.ActionType, plan: CostPlan) -> Move:
	match plan.status:
		CostPlan.Status.AFFORDABLE:
			return Move.legal(card, action, plan)
		CostPlan.Status.COINS_SHORT:
			return Move.illegal(card, action, Move.Status.COINS_SHORT, plan)
	return Move.illegal(card, action, Move.Status.RESOURCES_SHORT, plan)


## Every way to pay, over every variant the seat's leaders allow, each
## payment once (CostVariants, LD5c).
func _every_plan(card: CardData, action: Enums.ActionType, cost: CostData) -> Array[CostPlan]:
	var plans: Array[CostPlan] = []
	for variant in CostVariants.of(_player, card, action, cost):
		for plan: CostPlan in _resolver.every_plan(variant):
			if not plans.any(func(p: CostPlan) -> bool: return p.same_payment(plan)):
				plans.append(plan)
	return plans
