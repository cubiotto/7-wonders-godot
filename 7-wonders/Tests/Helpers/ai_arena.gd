class_name AiArena
extends RefCounted

## Plays complete games between AI seats and the random chooser.
##
## This is the only place a whole game is driven from for the strength tests,
## because a driver that differs between two measurements measures the driver.
## It does everything the turn loop asks of a caller and nothing more:
##
##   * deals three ages from `DeckBuilder`
##   * collects one choice per seat, per turn
##   * settles Halicarnassus' dig when `resolve()` reports one pending
##   * plays Babylon Night's seventh card as a turn of its own, after the
##     sixth turn and its digs
##   * resolves conflict at the end of each age
##
## ## Two generators, never one
##
## The deal comes from `GameState.rng` and every decision comes from a
## separate generator per seat. That separation is the reason a difficulty can
## be changed without changing what anybody was dealt -- which is exactly what
## the level-against-level comparison depends on, since otherwise Easy and
## Hard would be playing different games and the comparison would be noise.

## A seat played by the random chooser rather than by an `AiPlayer`. Not a
## difficulty -- it is the baseline the difficulties are measured against.
const RANDOM := -1

## The Leaders expansion's boards, drawn only in a Leaders game.
const LEADERS_WONDER_IDS := ["roma_a", "roma_b", "abusimbel_a", "abusimbel_b"]


## Plays one game through and hands back the finished state.
##
## `levels` holds one entry per seat: an `AiPlayer.Difficulty`, or `RANDOM`.
## Returns null if any turn was refused, which is itself a test failure --
## every seat here is supposed to produce legal choices.
##
## With `leaders_on` (LD4d, docs/19) it plays the Leaders expansion too:
## leaders dealt and drafted before Age I, and a recruitment turn before each
## age's first turn. Every seat, AI or not, plays its leaders at random from
## its own generator: the AI learns leaders in LD6. Off, nothing here differs
## from before, so every seed plays the game it always played.
##
## An AI seat chooses its leaders with LeaderAi (LD6b), unless it is in
## `random_leader_seats`: it then plays its cards as itself and its leaders at
## random, the baseline the leader AI is measured against.
static func play(count: int, seed_value: int, levels: Array,
		leaders_on: bool = false, random_leader_seats: Array = []) -> GameState:
	var catalogue := DeckBuilder.load_all_cards()
	var state := GameState.create(_wonders_for(count, seed_value, leaders_on),
		SeededRng.new(seed_value), leaders_on)

	var choosers: Array[SeededRng] = []
	var players: Array = []
	var leader_ais: Array = []
	for seat in range(count):
		# Each seat's own generator, derived from the seed and the seat so
		# that a game replays exactly and no seat shares a stream.
		var rng := SeededRng.new(seed_value * 1000 + seat)
		choosers.append(rng)
		if int(levels[seat]) == RANDOM:
			players.append(null)
			leader_ais.append(null)
		else:
			var level := int(levels[seat]) as AiPlayer.Difficulty
			players.append(AiPlayer.new(AiWeights.default(), level, rng))
			leader_ais.append(null if seat in random_leader_seats
				else LeaderAi.new(AiWeights.default(), level, rng))

	if leaders_on and not _draft(state, leader_ais, choosers):
		return null

	for age in [1, 2, 3]:
		state.age = age
		_deal(state, DeckBuilder.build_age(age, count, catalogue, state.rng), count)

		if leaders_on:
			state.turn = 1
			state.begin_turn()
			var recruits := {}
			for seat in range(count):
				var moves := RecruitResolver.legal_moves(state, seat)
				if moves.is_empty():
					continue
				if leader_ais[seat] != null:
					recruits[seat] = (leader_ais[seat] as LeaderAi).choose_recruit(state, seat)
				else:
					recruits[seat] = moves[choosers[seat].randi_range(0, moves.size() - 1)]
			var recruited := RecruitResolver.resolve(state, recruits)
			if not recruited.ok:
				return null
			_settle_digs(state, recruited, players, choosers)
			_settle_recruits(state, recruited, players, leader_ais, choosers)
			_settle_burials(state, recruited, leader_ais, choosers)

		for turn in range(1, Enums.TURNS_PER_AGE + 1):
			state.turn = turn
			state.begin_turn()

			var choices := {}
			for seat in range(count):
				choices[seat] = _choose(state, seat, players[seat], choosers[seat])

			var result := TurnResolver.resolve(state, choices)
			if not result.ok:
				return null
			_settle_digs(state, result, players, choosers)
			_settle_recruits(state, result, players, leader_ais, choosers)
			_settle_burials(state, result, leader_ais, choosers)

		# Babylon Night's kept card, as a new turn of its own.
		var holder := TurnResolver.seventh_card_seat(state)
		if holder != TurnResolver.NO_SEAT:
			state.begin_turn()
			var extra := _choose(state, holder, players[holder], choosers[holder])
			if not TurnResolver.resolve_seventh(state, holder, extra).ok:
				return null

		ConflictResolver.resolve_age(state, age)

	return state


## Deals the leaders and drafts them, each seat keeping one of its hand every
## round: its LeaderAi's pick, or one at random. False if a round was refused.
static func _draft(state: GameState, leader_ais: Array, choosers: Array[SeededRng]) -> bool:
	LeaderDeal.deal(state, LeaderDeal.load_standard())
	while not LeaderDraft.is_done(state):
		var picks := {}
		for seat in range(state.player_count()):
			var hand := state.seat_at(seat).draft_hand
			if leader_ais[seat] != null:
				picks[seat] = (leader_ais[seat] as LeaderAi).choose_draft_pick(state, seat)
			else:
				picks[seat] = hand[choosers[seat].randi_range(0, hand.size() - 1)]
		if not LeaderDraft.resolve_round(state, picks).ok:
			return false
	return true


## Abu Simbel's burial (LD5e): the LeaderAi's choice, or a random recruited
## leader. Required, so always.
static func _settle_burials(state: GameState, result: TurnResult, leader_ais: Array,
		choosers: Array[SeededRng]) -> void:
	for seat in result.pending_burials:
		var leaders := state.seat_at(seat).leaders
		var pick: LeaderData
		if leader_ais[seat] != null:
			pick = (leader_ais[seat] as LeaderAi).choose_burial(state, seat)
		else:
			pick = leaders[choosers[seat].randi_range(0, leaders.size() - 1)]
		LeaderStages.complete_burial(state, seat, pick)


## Roma Night's extra recruit (LD5d): a random leader the seat can pay for, or
## none. Settling may owe Solomon a dig, which is settled too.
static func _settle_recruits(state: GameState, result: TurnResult, players: Array,
		leader_ais: Array, choosers: Array[SeededRng]) -> void:
	for seat in result.pending_recruits:
		if leader_ais[seat] != null:
			var chosen := (leader_ais[seat] as LeaderAi).choose_extra_recruit(state, seat)
			_settle_digs(state, LeaderStages.complete_extra_recruit(state, seat, chosen), players, choosers)
			continue
		var player := state.seat_at(seat)
		var options: Array[LeaderData] = []
		for leader in player.leader_hand:
			if RecruitResolver.recruit_cost(state, seat, leader) <= player.spendable_coins:
				options.append(leader)
		var pick: LeaderData = null
		var index := choosers[seat].randi_range(-1, options.size() - 1)
		if index >= 0:
			pick = options[index]
		var extra := LeaderStages.complete_extra_recruit(state, seat, pick)
		_settle_digs(state, extra, players, choosers)


## One seat's choice: the AI's, or a legal move at random.
static func _choose(state: GameState, seat: int, player,
		chooser: SeededRng) -> Move:
	if player != null:
		return (player as AiPlayer).choose(state, seat)
	var moves := MoveValidator.new(state, seat).legal_moves()
	if moves.is_empty():
		return null
	return moves[chooser.randi_range(0, moves.size() - 1)]


## Halicarnassus reaching a dig stage leaves the turn open. Settling it is the
## caller's job, so the arena does it: the AI picks, a random seat picks at
## random, and either may decline.
static func _settle_digs(state: GameState, result: TurnResult, players: Array,
		choosers: Array[SeededRng]) -> void:
	for pending in result.pending_free_builds:
		var seat := pending.seat
		var card: CardData = null
		if players[seat] != null:
			card = (players[seat] as AiPlayer).choose_free_build(state, seat, pending)
		elif not pending.options.is_empty():
			# The random chooser may pass, which is legal, so nothing is
			# forced here either.
			var index := choosers[seat].randi_range(-1, pending.options.size() - 1)
			if index >= 0:
				card = pending.options[index]
		TurnResolver.complete_free_build(state, seat, card)


## All 14 board sides shuffled, first `count` taken, never two faces of one
## city. B sides turn up as readily as A sides, so Rhodes' two stages, Giza's
## four and Babylon's seventh card all get exercised. A Leaders game adds the
## expansion's boards (LD5d, LD5e); without it the list, and so every seed, is as
## it always was.
static func _wonders_for(count: int, seed_value: int, leaders_on: bool = false) -> Array[WonderData]:
	var ids := ["alexandria_a", "alexandria_b", "babylon_a", "babylon_b",
		"ephesos_a", "ephesos_b", "gizah_a", "gizah_b", "halikarnassos_a",
		"halikarnassos_b", "olympia_a", "olympia_b", "rhodos_a", "rhodos_b"]
	if leaders_on:
		ids.append_array(LEADERS_WONDER_IDS)
	SeededRng.new(seed_value).shuffle(ids)
	var chosen: Array[WonderData] = []
	var used := {}
	for id: String in ids:
		if chosen.size() >= count:
			break
		var city := id.substr(0, id.rfind("_"))
		if used.has(city):
			continue
		used[city] = true
		var data: WonderData = load("res://Data/Wonders/%s.tres" % id)
		if data != null:
			chosen.append(data)
	return chosen


static func _deal(state: GameState, deck: Array[CardData], count: int) -> void:
	for seat in range(count):
		var hand: Array[CardData] = []
		for offset in range(Enums.HAND_SIZE):
			hand.append(deck[seat * Enums.HAND_SIZE + offset])
		state.seat_at(seat).hand = hand


## Empty when two finished games agree on everything a seat has -- coins,
## stages, tokens, city, score -- and on the discard pile; else the first
## difference. How `Match` is held to the arena (match_test, match_table_test).
static func difference(expected: GameState, actual: GameState) -> String:
	if expected == null:
		return "the arena refused a turn"
	var scores_a := Scorer.score(expected)
	var scores_b := Scorer.score(actual)
	for seat in expected.player_count():
		var a := expected.seat_at(seat)
		var b := actual.seat_at(seat)
		if a.coins != b.coins:
			return "seat %d coins %d vs %d" % [seat, a.coins, b.coins]
		if a.wonder.built_count != b.wonder.built_count:
			return "seat %d stages" % seat
		if a.conflict_tokens != b.conflict_tokens:
			return "seat %d tokens" % seat
		if a.city.structures != b.city.structures:
			return "seat %d city" % seat
		if scores_a[seat].total() != scores_b[seat].total():
			return "seat %d score %d vs %d" % [seat, scores_a[seat].total(), scores_b[seat].total()]
	if expected.discard_pile != actual.discard_pile:
		return "discard pile"
	return ""
