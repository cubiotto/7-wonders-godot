class_name AiPlayer
extends RefCounted

## One AI opponent. Give it a position and a seat, get back a move.
##
## The search is as simple as a search gets: try every legal move, play it out
## on a private copy of the position, ask `PositionValue` what the result is
## worth, and keep the best one. All the judgement lives in the evaluation, so
## making the AI smarter means changing weights or adding a term there, not
## changing anything here.
##
## ## Why it does not resolve a turn
##
## `TurnResolver.resolve()` takes **every** seat's choice and applies them
## together. That is correct for the rules -- a simultaneous turn is all or
## nothing -- and no use for "what if I built this?", because this seat does
## not know what anybody else is doing and must not find out.
##
## So `_play_out()` below moves **one seat** forward on a clone: card out of
## hand, structure or stage up, coins moved. It is a hypothetical, not a turn,
## and it stays private for that reason. It is also deliberately an
## approximation -- it skips what the neighbours build this turn and the coins
## they would pay -- which is the price of not knowing the future.
##
## ## What it may look at
##
## Public state, plus its own hand. **Never a neighbour's hand.** In 7 Wonders
## you see the hand you were passed, never the one your neighbour is holding
## now, and `GameState` cannot enforce that because it holds every hand. Tests
## pin it in both classes.
##
## ## Difficulty
##
## All three levels share this evaluation and these weights. What changes is
## how often the seat fails to take the move it judged best: roughly a third
## of turns on Easy, one in ten on Medium, never on Hard.
##
## That is a deliberate choice over weakening the evaluation. An AI made weak
## by blinding its judgement plays a recognisably broken game -- hoarding blue
## cards, never building production, losing every war -- and a player reads
## that as a bug rather than as an easy opponent. A full-strength evaluation
## that occasionally does something else builds a city that makes sense and
## misses the obvious play now and then, which is what a weaker human looks
## like.
##
## A slip picks uniformly among the seat's **other** legal moves, not the
## second-best. Second-best is nearly as strong as best, so a third of a
## game's worth of it would barely register.
##
## ## Determinism
##
## Ties go to the earlier move in `legal_moves()`, which is stable -- hand
## order, then action order -- so the same position produces the same move on
## every machine and every run.
##
## The slip is the only randomness, and it draws from **this seat's own**
## generator, never from `GameState.rng`. That one deals the cards: drawing
## from it would mean the AI's thinking changed what everybody was dealt, and
## the same seed would stop reproducing the same game the moment a difficulty
## changed. Hard draws zero times, so a table of Hard seats needs no generator
## at all.

enum Difficulty { EASY, MEDIUM, HARD }

## How often the seat throws a turn away, as a percentage, indexed by
## `Difficulty`.
##
## Percentages rather than fractions because `SeededRng` deals in integers --
## it has `randi_range()` and no `randf()` -- and adding a float draw to the
## engine's one generator for this would be a wider change than the feature
## needs.
##
## These are tuning data, not rules. Session Q is what says whether they are
## right; see docs/13-milestone-4-plan.md.
const SLIP_PERCENT_BY_DIFFICULTY := [35, 20, 0]

var _weights: AiWeights
var _difficulty: Difficulty
var _rng: SeededRng


## `p_rng` must be this seat's own generator, derived from the game seed and
## the seat index -- never `GameState.rng`. Hard ignores it entirely, which is
## why it may be left out.
func _init(p_weights: AiWeights, p_difficulty: Difficulty = Difficulty.HARD,
		p_rng: SeededRng = null) -> void:
	_weights = p_weights
	_difficulty = p_difficulty
	_rng = p_rng


## The best legal move for this seat, by the evaluation's reckoning.
##
## Never returns null in a real position: `legal_moves()` is never empty,
## because discarding is always legal. A null here means an empty hand, which
## is a caller bug rather than a position.
##
## The state passed in is not modified. Every candidate is tried on a clone.
func choose(state: GameState, seat: int) -> Move:
	var moves := MoveValidator.new(state, seat).legal_moves()
	if moves.is_empty():
		return null
	var best := _best_of(moves, state, seat)
	if not _slips():
		return best
	return _some_other_move(moves, best)


## Halicarnassus' dig, offered by `TurnResolver` at the end of a turn. Returns
## the card to take, or null to decline.
##
## **It never declines on purpose.** Nothing in `PositionValue` can be lowered
## by a free card -- points, production and chains only ever go up, and a card
## cannot reduce shields -- so taking the best option is always at least as
## good as passing. Declining stays reachable through a slip, because not
## bothering to dig is exactly the sort of thing a careless player does.
func choose_free_build(state: GameState, seat: int,
		pending: PendingFreeBuild) -> CardData:
	if pending == null or pending.is_empty():
		return null

	var best: CardData = pending.options[0]
	var best_value := _value_after_free_build(state, seat, best)
	for index in range(1, pending.options.size()):
		var value := _value_after_free_build(state, seat, pending.options[index])
		if value > best_value:
			best_value = value
			best = pending.options[index]

	if not _slips():
		return best
	return _some_other_card(pending.options, best)


## The highest-valued move, ties going to the earlier one. Strictly greater,
## so an equal move never displaces the move in front of it -- that is the
## tie-break, and it is the whole of it.
func _best_of(moves: Array[Move], state: GameState, seat: int) -> Move:
	var best: Move = moves[0]
	var best_value := _value_after(state, seat, moves[0])
	for index in range(1, moves.size()):
		var value := _value_after(state, seat, moves[index])
		if value > best_value:
			best_value = value
			best = moves[index]
	return best


## Whether this seat throws this decision away.
##
## Hard never does and never draws, so a Hard seat is deterministic whether it
## was handed a generator or not.
func _slips() -> bool:
	var percent: int = SLIP_PERCENT_BY_DIFFICULTY[_difficulty]
	if percent <= 0:
		return false
	assert(_rng != null,
		"an AI that slips needs its own generator -- see _init()")
	if _rng == null:
		return false
	return _rng.randi_range(1, 100) <= percent


## Any legal move but the best one, uniformly. Falls back to the best when it
## was the only option, because a slip cannot invent a move that is not there.
func _some_other_move(moves: Array[Move], best: Move) -> Move:
	var others: Array[Move] = []
	for move in moves:
		if move != best:
			others.append(move)
	if others.is_empty():
		return best
	return others[_rng.randi_range(0, others.size() - 1)]


## The same for a dig, except that declining is one of the things a careless
## player does, so null is in the hat alongside the other cards.
func _some_other_card(options: Array[CardData], best: CardData) -> CardData:
	var others: Array[CardData] = [null]
	for card in options:
		if card != best:
			others.append(card)
	return others[_rng.randi_range(0, others.size() - 1)]


## What the position would be worth with this card taken out of the discard
## pile. `TurnResolver` settles the dig itself, on a clone, so the rules of it
## -- the card moves rather than copies, and pays its own coins -- are not
## written down a second time here.
func _value_after_free_build(state: GameState, seat: int,
		card: CardData) -> float:
	var hypothetical := state.clone()
	var result := TurnResolver.complete_free_build(hypothetical, seat, card)
	if not result.ok:
		return -INF
	return PositionValue.of(hypothetical, seat, _weights)


## What the position would be worth with this move played.
func _value_after(state: GameState, seat: int, move: Move) -> float:
	var hypothetical := state.clone()
	_play_out(hypothetical, seat, move)
	return PositionValue.of(hypothetical, seat, _weights)


## Moves one seat forward on a position that is already a copy.
##
## Mirrors `TurnResolver` for the parts that concern a single seat, in the
## same order and for the same reasons -- in particular the card is in the
## city **before** its coins are counted, which is what makes the Lighthouse
## count itself.
##
## What it does not mirror is everything simultaneous: no other seat builds,
## and no other seat pays this seat. Those need choices this AI is not allowed
## to know.
static func _play_out(state: GameState, seat: int, move: Move) -> void:
	var player := state.seat_at(seat)
	player.hand.erase(move.card)

	match move.action:
		Enums.ActionType.BUILD_STRUCTURE:
			player.build_structure(move.card)
		Enums.ActionType.BUILD_WONDER_STAGE:
			player.build_wonder_stage()
		Enums.ActionType.DISCARD_FOR_COINS:
			state.discard_pile.append(move.card)

	pay_for(state, seat, move)

	var earned := TurnResolver.immediate_coins(move, state, seat)
	if move.action == Enums.ActionType.DISCARD_FOR_COINS:
		earned += Enums.DISCARD_COIN_REWARD
	if earned > 0:
		player.receive(earned)


## Hands over what the move costs: the bank's share and each neighbour's.
##
## The neighbours are paid even though nothing here reads their money, because
## a hypothetical that quietly created coins would be a bad place to build the
## next thing on.
## Public for LeaderAi (LD6a), which pays for a stage built with a leader.
static func pay_for(state: GameState, seat: int, move: Move) -> void:
	if move.plan == null:
		return
	var total := move.plan.total_coins()
	if total <= 0:
		return
	state.seat_at(seat).pay(total)
	for side in [Enums.Neighbour.LEFT, Enums.Neighbour.RIGHT]:
		var amount := move.plan.coins_to(side)
		if amount > 0:
			state.seat_at(state.neighbour_of(seat, side)).receive(amount)
