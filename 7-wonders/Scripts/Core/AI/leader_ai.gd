class_name LeaderAi
extends RefCounted

## The AI's four Leaders decisions (LD6a, docs/19): the draft pick, the
## recruitment move, Roma Night's extra recruit and Abu Simbel's burial.
##
## Each is made the way AiPlayer chooses a move: every option is played on a
## clone and valued with PositionValue, and the best is kept. The judgement is
## all in PositionValue -- points, symbols and shields from leaders reach the
## score, and its standing-leader term covers the rest. Difficulty works the
## same: a seat that slips takes some other option, drawn on its own
## generator, never the game's.
##
## The state passed in is never modified. Ties go to the earlier option, and
## every option list is in a fixed order, so a position gives the same choice
## on every machine.

var _weights: AiWeights
var _difficulty: AiPlayer.Difficulty
var _rng: SeededRng


func _init(p_weights: AiWeights, p_difficulty: AiPlayer.Difficulty = AiPlayer.Difficulty.HARD,
		p_rng: SeededRng = null) -> void:
	_weights = p_weights
	_difficulty = p_difficulty
	_rng = p_rng


## The leader to keep from the draft hand: the one worth most recruited now,
## its printed Age I cost paid.
func choose_draft_pick(state: GameState, seat: int) -> LeaderData:
	var hand := state.seat_at(seat).draft_hand
	if hand.is_empty():
		return null
	var values: Array[float] = []
	for leader in hand:
		var hypothetical := state.clone()
		var player := hypothetical.seat_at(seat)
		player.leaders.append(leader)
		player.coins -= mini(player.coins, leader.printed_cost(1))
		values.append(PositionValue.of(hypothetical, seat, _weights))
	return _pick(hand, values)


## One legal recruitment move: recruit, a wonder stage, or a sale.
func choose_recruit(state: GameState, seat: int) -> LeaderMove:
	var moves := RecruitResolver.legal_moves(state, seat)
	if moves.is_empty():
		return null
	var values: Array[float] = []
	for move in moves:
		values.append(_value_after(state, seat, move))
	return _pick(moves, values)


## Roma Night's extra recruit: an affordable leader, or null to decline when
## nothing is worth its price.
func choose_extra_recruit(state: GameState, seat: int) -> LeaderData:
	var player := state.seat_at(seat)
	var options: Array = [null]
	var values: Array[float] = [PositionValue.of(state, seat, _weights)]
	for leader in player.leader_hand:
		var hypothetical := state.clone()
		if LeaderStages.complete_extra_recruit(hypothetical, seat, leader).ok:
			options.append(leader)
			values.append(PositionValue.of(hypothetical, seat, _weights))
	return _pick(options, values)


## Abu Simbel's burial: the recruited leader whose burial leaves the best
## position -- twice its cost in points, against the effect it loses.
func choose_burial(state: GameState, seat: int) -> LeaderData:
	var leaders := state.seat_at(seat).leaders
	if leaders.is_empty():
		return null
	var values: Array[float] = []
	for leader in leaders:
		var hypothetical := state.clone()
		LeaderStages.complete_burial(hypothetical, seat, leader)
		values.append(PositionValue.of(hypothetical, seat, _weights))
	return _pick(leaders, values)


func _value_after(state: GameState, seat: int, move: LeaderMove) -> float:
	var hypothetical := state.clone()
	var player := hypothetical.seat_at(seat)
	player.leader_hand.erase(move.leader)
	match move.action:
		LeaderMove.Action.RECRUIT:
			player.leaders.append(move.leader)
			player.pay(move.coins)
			player.receive(RecruitResolver.coins_on_recruit(move.leader))
		LeaderMove.Action.BUILD_WONDER_STAGE:
			player.build_wonder_stage()
			var stage := Move.legal(null, Enums.ActionType.BUILD_WONDER_STAGE, move.plan)
			AiPlayer.pay_for(hypothetical, seat, stage)
			player.receive(TurnResolver.immediate_coins(stage, hypothetical, seat))
		LeaderMove.Action.SELL:
			player.receive(RecruitResolver.SALE_COINS)
	return PositionValue.of(hypothetical, seat, _weights)


## The best option, or on a slip any other.
func _pick(options: Array, values: Array[float]) -> Variant:
	var best := 0
	for index in range(1, options.size()):
		if values[index] > values[best]:
			best = index
	if not _slips() or options.size() < 2:
		return options[best]
	var others := range(options.size()).filter(func(i: int) -> bool: return i != best)
	return options[others[_rng.randi_range(0, others.size() - 1)]]


func _slips() -> bool:
	var percent: int = AiPlayer.SLIP_PERCENT_BY_DIFFICULTY[_difficulty]
	if percent <= 0 or _rng == null:
		return false
	return _rng.randi_range(1, 100) <= percent
