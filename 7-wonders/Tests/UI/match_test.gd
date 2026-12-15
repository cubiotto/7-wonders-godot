class_name MatchTest
extends RefCounted

## `Match` -- the turn loop, paused wherever the human owes a decision.
##
## ## The oracle
##
## `AiArena` already plays whole games, and its loop has been proven by the
## Milestone 4 suites. So the strongest test available here is parity: a Match
## whose human seat is played by an AI must reproduce `AiArena.play()` for the
## same seed and levels, exactly -- every coin, every card in every city, every
## token, every score. That one comparison covers what is hardest to test
## piece by piece: that the budget opens before the human is asked, that
## Babylon Night's seventh card is played on a turn of its own, that digs are
## settled before the next turn, and that ages close and deal in order.
##
## It is run for every seat as the human, at every table size, and counts how
## often the human was really offered a dig and a seventh card -- otherwise the
## two awkward paths could be compared without ever being taken.

const MEDIUM := AiPlayer.Difficulty.MEDIUM
const HARD := AiPlayer.Difficulty.HARD
const FINISHED := Match.Phase.FINISHED
const AWAITING_MOVE := Match.Phase.AWAITING_MOVE
const AWAITING_DIG := Match.Phase.AWAITING_DIG
const AWAITING_SEVENTH := Match.Phase.AWAITING_SEVENTH

## Every seat as the human, at every table size, for each of these.
const PARITY_SEEDS: Array[int] = [8, 31]

## [count, seed, human seat] games found by search in which the human really
## is offered a dig (the first two) and really plays Babylon Night's seventh card
## (the last two). The sweep above reached neither for the human.
const PATH_CASES: Array = [[4, 3, 2], [6, 3, 2], [7, 2, 2], [3, 7, 1]]

## A game in which the human sits at Babylon Night and reaches a sixth turn
## with its first stage built -- in Age I, the quicker of PATH_CASES' two.
const SEVENTH_CASE: Array = [7, 2, 2]

## A seventh-card decision at which every one of the three actions is legal,
## so each is really taken -- found by search.
const ALL_LEGAL_CASE: Array = [6, 2, 2]

## How often `_step()` really took the two awkward paths for the human --
## counted, not inferred from which board the human sat at. Sitting at
## Halicarnassus is not the same as being offered a dig.
var _human_digs := 0
var _human_sevenths := 0


func run(t) -> void:
	_test_creation_is_checked(t)
	_test_a_new_game(t)
	_test_the_options_are_the_whole_hand(t)
	_test_a_refused_move_changes_nothing(t)
	_test_a_move_moves_the_game_on(t)
	_test_a_whole_game(t)
	_test_it_plays_exactly_as_the_arena_does(t)
	_test_the_human_s_dig(t)
	_test_the_seventh_card_waits_for_the_human(t)
	_test_the_seventh_card_options_never_lie(t)


func _test_creation_is_checked(t) -> void:
	t.section("match: only tables the rules allow")

	t.check(Match.create(2, 0, _levels(2), 1) == null, "two players is refused")
	t.check(Match.create(8, 0, _levels(8), 1) == null, "eight players is refused")
	t.check(Match.create(4, -1, _levels(4), 1) == null, "a human seat below the table is refused")
	t.check(Match.create(4, 4, _levels(4), 1) == null, "a human seat past the table is refused")
	t.check(Match.create(4, 0, _levels(3), 1) == null, "a level for every seat is required")
	t.check(Match.create(3, 0, _levels(3), 1) != null, "three players is fine")
	t.check(Match.create(7, 6, _levels(7), 1) != null, "and so is seven, with the human last")


func _test_a_new_game(t) -> void:
	t.section("match: a new game is dealt and waiting for the human")

	var game := Match.create(5, 2, _levels(5), 42)
	var human := game.state().seat_at(2)
	t.check(game.phase() == AWAITING_MOVE, "it waits for a move")
	t.check(game.age() == 1 and game.turn() == 1, "at Age I, turn 1")
	t.check(game.human_seat() == 2 and game.player_count() == 5, "with the table asked for")
	t.check(game.seed_value() == 42, "and remembers its seed, so the game can be replayed")
	t.check(human.hand.size() == Enums.HAND_SIZE, "the human holds seven cards")
	var dealt := true
	for seat in 5:
		dealt = dealt and game.state().seat_at(seat).hand.size() == Enums.HAND_SIZE
	t.check(dealt, "and so does every seat")
	# Not a test that the budget was opened: a fresh seat's budget already
	# matches its coins, so this passes with begin_turn() deleted (checked by
	# mutation). The whole-game test below is the one that notices.
	t.check(human.spendable_coins == human.coins and human.coins == Enums.STARTING_COINS,
		"the human starts with three coins, all of them spendable")
	t.check(game.standings() == null, "there is no result yet")
	t.check(game.snapshots().size() == 5, "every seat can be drawn")


func _test_the_options_are_the_whole_hand(t) -> void:
	t.section("match: the human is offered every card against every action")

	var game := Match.create(4, 0, _levels(4), 7)
	var hand := game.state().seat_at(0).hand
	var options := game.human_options()
	var per_card := MoveValidator.ALL_ACTIONS.size()

	t.check(options.size() == hand.size() * per_card,
		"%d options: %d cards by %d actions" % [options.size(), hand.size(), per_card])
	var every_card_every_action := true
	for card: CardData in hand:
		for action: Enums.ActionType in MoveValidator.ALL_ACTIONS:
			var found := 0
			for move: Move in options:
				if move.card == card and move.action == action:
					found += 1
			every_card_every_action = every_card_every_action and found == 1
	t.check(every_card_every_action, "each card appears once against each action")

	var discards_legal := true
	for move: Move in options:
		if move.action == Enums.ActionType.DISCARD_FOR_COINS:
			discards_legal = discards_legal and move.is_legal()
	t.check(discards_legal, "discarding is always on offer")

	var refused := 0
	for move: Move in options:
		if not move.is_legal():
			refused += 1
	t.check(refused > 0, "refused moves are offered too, with their reason, so the hand can say why")


func _test_a_refused_move_changes_nothing(t) -> void:
	t.section("match: a refused move is refused whole")

	var game := Match.create(4, 0, _levels(4), 7)
	var hand_before := game.state().seat_at(0).hand.duplicate()

	var null_report := game.submit(null)
	t.check(not null_report.ok, "no move is refused")

	var illegal: Move = null
	for move: Move in game.human_options():
		if not move.is_legal():
			illegal = move
			break
	var report := game.submit(illegal)
	t.check(not report.ok and not report.errors.is_empty(), "an illegal move is refused, with a reason")
	t.check(game.turn() == 1 and game.phase() == AWAITING_MOVE, "the turn has not moved")
	t.check(game.state().seat_at(0).hand == hand_before, "and the hand is untouched")

	t.check(not game.complete_dig(null).ok, "settling a dig nobody is owed is refused")


func _test_a_move_moves_the_game_on(t) -> void:
	t.section("match: a legal move resolves the turn for everyone")

	var game := Match.create(4, 0, _levels(4), 7)
	var report := game.submit(_first_legal(game))
	t.check(report.ok, "the move is taken")
	t.check(not report.events.is_empty(), "and the turn reports what happened")
	t.check(game.turn() == 2 and game.phase() == AWAITING_MOVE, "it is turn 2, waiting again")
	var passed := true
	for seat in 4:
		passed = passed and game.state().seat_at(seat).hand.size() == Enums.HAND_SIZE - 1
	t.check(passed, "every seat played a card, and the hands have passed")


func _test_a_whole_game(t) -> void:
	t.section("match: a whole game, turn by turn, to a result")

	var game := Match.create(6, 3, _levels(6), 99)
	var moves := 0
	var ages_ended: Array[int] = []
	var finishes := 0
	var budgets_open := true
	var steps := 0
	while game.phase() != FINISHED and steps < 60:
		steps += 1
		# Every step's report is counted, whichever call produced it: an age
		# that closes on a dig or a seventh card is reported by that call.
		var report: TurnReport
		if game.phase() == AWAITING_DIG:
			report = game.complete_dig(null)
		elif game.phase() == AWAITING_SEVENTH:
			report = game.complete_seventh(null)
		else:
			var human := game.state().seat_at(3)
			budgets_open = budgets_open and human.spendable_coins == human.coins
			report = game.submit(_first_legal(game))
			moves += 1
		if report.age_ended > 0:
			ages_ended.append(report.age_ended)
		if report.is_finished:
			finishes += 1

	t.check(game.phase() == FINISHED, "the game ends")
	t.check(moves == 3 * Enums.TURNS_PER_AGE, "after eighteen moves from the human")
	var in_order: Array[int] = [1, 2, 3]
	t.check(ages_ended == in_order, "each age is reported closed once, in order")
	t.check(finishes == 1, "the end is reported once")
	t.check(budgets_open, "every turn's budget was open before the human was asked")
	t.check(game.human_options().is_empty(), "a finished game offers nothing")
	t.check(not game.submit(_any_move(game)).ok, "and refuses a move")
	var standings := game.standings()
	t.check(standings != null and standings.ranked.size() == 6, "and has a ranking of every seat")


func _test_it_plays_exactly_as_the_arena_does(t) -> void:
	t.section("match: with an AI in the human seat, it IS the arena")

	var cases: Array = []
	for count in range(3, 8):
		for seed_value: int in PARITY_SEEDS:
			for human in count:
				cases.append([count, seed_value, human])
	cases.append_array(PATH_CASES)

	var games := 0
	var different := PackedStringArray()
	_human_digs = 0
	_human_sevenths = 0
	for entry: Array in cases:
		var count: int = entry[0]
		var seed_value: int = entry[1]
		var human: int = entry[2]
		var where := "%dp seed %d human %d" % [count, seed_value, human]
		# Every seat at Medium, the human's included: a Medium seat slips, so
		# its generator is drawn on, and the driver must draw on the same one
		# the arena would -- seed * 1000 + seat -- or the two games part at the
		# first slip. Medium rather than Hard also because a Hard seat all but
		# never builds Babylon B's second stage, which scores nothing, so it
		# never reaches the seventh card at all.
		var levels := _levels(count)
		var expected := AiArena.play(count, seed_value, levels)
		var game := Match.create(count, human, levels, seed_value)
		if not _drive(game, AiPlayer.new(AiWeights.default(), MEDIUM,
				SeededRng.new(seed_value * 1000 + human))):
			different.append(where + ": a turn was refused")
			continue
		games += 1
		var difference := AiArena.difference(expected, game.state())
		if not difference.is_empty():
			different.append("%s: %s" % [where, difference])
	t.check(games == cases.size(), "all %d games played through (%d)" % [cases.size(), games])
	t.check(different.is_empty(), "every one matched the arena: " + "; ".join(different))

	# Without these the parity above could pass having never gone down the two
	# awkward paths -- and once did: the human sat at Halicarnassus without
	# ever being offered a dig, and at Babylon B without ever reaching its
	# seventh card, so a Match that silently declined both still matched.
	# Counted, not inferred from the boards.
	t.check(_human_digs > 0, "the human was offered a dig and took it (%d times)" % _human_digs)
	t.check(_human_sevenths > 0,
		"the human played Babylon B's seventh card (%d times)" % _human_sevenths)


func _test_the_human_s_dig(t) -> void:
	t.section("match: the human's dig stops the loop until it is settled")

	# Find a game where the human at Halicarnassus is actually offered a dig.
	var game: Match = null
	var driver: AiPlayer = null
	for seed_value in range(1, 60):
		var count := 3 + seed_value % 5
		var boards := Match.wonders_for(count, seed_value)
		for seat in count:
			if not String(boards[seat].id).begins_with("halikarnassos"):
				continue
			var candidate := Match.create(count, seat, _levels(count), seed_value)
			var candidate_driver := AiPlayer.new(AiWeights.default(), HARD)
			if _drive_until_dig(candidate, candidate_driver):
				game = candidate
				driver = candidate_driver
			break
		if game != null:
			break
	t.check(game != null, "a seed was found where the human is offered a dig")
	if game == null:
		return

	var pending := game.pending_dig()
	var turn := game.turn()
	t.check(pending != null and pending.seat == game.human_seat(), "the dig is the human's")
	t.check(not pending.options.is_empty(), "with cards on offer")
	t.check(game.human_options().is_empty(), "no move is asked for meanwhile")
	t.check(not game.submit(_first_offer(pending)).ok, "and none is taken")

	var not_offered: CardData = load("res://Data/Cards/age1/lumber_yard.tres")
	if pending.options.has(not_offered):
		not_offered = load("res://Data/Cards/age3/palace.tres")
	t.check(not game.complete_dig(not_offered).ok, "a card not on offer is refused")
	t.check(game.phase() == AWAITING_DIG, "and the dig is still waiting")

	var chosen := driver.choose_free_build(game.state(), game.human_seat(), pending)
	var city_before := game.state().seat_at(game.human_seat()).city.size()
	# A Hard seat never declines a free card -- nothing can be worth less for
	# having one more -- so the driver's pick is a real card here.
	t.check(chosen != null, "the driver picks a card")
	var report := game.complete_dig(chosen)
	t.check(report.ok, "a card on offer is taken")
	t.check(game.state().seat_at(game.human_seat()).city.size() == city_before + 1,
		"and goes into the human's city")
	t.check(game.phase() != AWAITING_DIG, "the loop carries on")
	t.check(game.turn() != turn or game.age() > 1 or game.phase() == FINISHED,
		"past the turn that earned the dig")


func _test_the_seventh_card_waits_for_the_human(t) -> void:
	t.section("match: at Babylon Night, the seventh card is a turn of its own")

	var game := _to_seventh_decision(SEVENTH_CASE)
	t.check(game != null, "the human reaches a sixth turn with Babylon Night's stage built")
	if game == null:
		return
	var hand := game.state().seat_at(game.human_seat()).hand.duplicate()
	var primary := _first_legal(game)

	var report := game.submit(primary)
	t.check(report.ok and report.is_awaiting_seventh,
		"the sixth turn resolves, and the other card is asked about")
	t.check(game.phase() == AWAITING_SEVENTH, "the loop waits")
	var held := game.state().seat_at(game.human_seat()).hand
	t.check(held.size() == 1, "the first card is played already; one card is left")
	t.check(game.seventh_card() != null and held.has(game.seventh_card()),
		"the card asked about is the one still held")
	t.check(game.seventh_options().size() == MoveValidator.ALL_ACTIONS.size(),
		"every action is offered for it")
	# A new turn: the budget holds everything the treasury does.
	var human := game.state().seat_at(game.human_seat())
	t.check(human.spendable_coins == human.coins, "its budget was opened afresh")
	t.check(game.human_options().is_empty(), "no move is asked for meanwhile")
	t.check(not game.submit(primary).ok, "and none is taken")
	t.check(not game.complete_dig(null).ok, "nor a dig")

	var wrong_card := Move.legal(_card_not_in(hand), Enums.ActionType.DISCARD_FOR_COINS,
		CostPlan.no_cost())
	t.check(not game.complete_seventh(wrong_card).ok, "a move for some other card is refused")
	t.check(game.phase() == AWAITING_SEVENTH, "and it still waits")

	var discard: Move = null
	for option: Move in game.seventh_options():
		if option.action == Enums.ActionType.DISCARD_FOR_COINS:
			discard = option
	t.check(discard != null and discard.is_legal(), "selling the seventh card is always possible")
	var done := game.complete_seventh(discard)
	t.check(done.ok and game.phase() != AWAITING_SEVENTH, "answering it ends the extra turn")
	t.check(done.age_ended == game.age() - 1 or done.is_finished, "and the age with it")


func _test_the_seventh_card_options_never_lie(t) -> void:
	t.section("match: what the seventh card is offered is what its turn allows")

	# The options are judged on the very position the extra turn resolves on.
	# For every first card the human could play, every offer is taken in a
	# fresh replay: a legal offer must be played, a refused one refused, and
	# the loop must still be waiting after a refusal.
	var tried := 0
	var lies := PackedStringArray()
	for case: Array in [SEVENTH_CASE, ALL_LEGAL_CASE]:
		var probe := _to_seventh_decision(case)
		t.check(probe != null, "the decision point of %s is reached" % [case])
		if probe == null:
			continue
		var primaries := _legal_options(probe)
		for index in primaries.size():
			for action_index in MoveValidator.ALL_ACTIONS.size():
				var result := _try_seventh(case, index, action_index)
				if result.is_empty():
					continue
				tried += 1
				if result["played"] != result["offered"]:
					lies.append(result["what"])
	t.check(tried >= 12, "every offer was tried for every first card (%d)" % tried)
	t.check(lies.is_empty(), "no offer was wrong: " + "; ".join(lies))


## One replay of `case` to its decision point: the human plays its
## `primary_index`-th legal move, then the `action_index`-th seventh-card offer.
## Empty when the two cards held are copies of one card, which events cannot
## tell apart.
func _try_seventh(case: Array, primary_index: int, action_index: int) -> Dictionary:
	var game := _to_seventh_decision(case)
	var primary: Move = _legal_options(game)[primary_index]
	game.submit(primary)
	var spare := game.seventh_card()
	if spare == null or spare == primary.card:
		return {}
	var offer: Move = game.seventh_options()[action_index]
	var report := game.complete_seventh(offer)
	var played := report.ok and _seventh_was_played(report, game.human_seat(), spare)
	if not report.ok and game.phase() != AWAITING_SEVENTH:
		played = true  # a refusal that moved the game on is a lie too
	return {
		"offered": offer.is_legal(),
		"played": played,
		"what": "%s: %s then %s" % [case, primary.describe(), offer.describe()],
	}


# --- helpers ------------------------------------------------------------------

## Plays [count, seed, human] with a Medium driver on the arena's generator up
## to the first sixth turn at which the human may play a seventh card, and
## stops *before* the human's sixth-turn move. The same call always stops at the same
## position, which is what lets a test replay it once per thing it tries.
func _to_seventh_decision(case: Array) -> Match:
	var count: int = case[0]
	var seed_value: int = case[1]
	var human: int = case[2]
	var game := Match.create(count, human, _levels(count), seed_value)
	var driver := AiPlayer.new(AiWeights.default(), MEDIUM, SeededRng.new(seed_value * 1000 + human))
	var steps := 0
	while game.phase() != FINISHED and steps < 60:
		steps += 1
		var state := game.state()
		if game.phase() == AWAITING_MOVE and state.turn == Enums.TURNS_PER_AGE \
				and TurnResolver.can_play_seventh_card(state.seat_at(human)):
			return game
		if not _step(game, driver).ok:
			return null
	return null


func _legal_options(game: Match) -> Array[Move]:
	var legal: Array[Move] = []
	for move: Move in game.human_options():
		if move.is_legal():
			legal.append(move)
	return legal


## Whether the seventh card was really played -- built, put under the wonder,
## or sold for coins -- rather than dropped as the age's leftover, which is a
## discard for nothing.
func _seventh_was_played(report: TurnReport, seat: int, spare: CardData) -> bool:
	for event: GameEvent in report.events:
		if event.seat != seat or event.card != spare:
			continue
		if event.kind == GameEvent.Kind.CARD_BUILT or event.kind == GameEvent.Kind.WONDER_STAGE_BUILT:
			return true
		if event.kind == GameEvent.Kind.CARD_DISCARDED and event.amount > 0:
			return true
	return false


func _card_not_in(hand: Array) -> CardData:
	for path: String in ["age1/lumber_yard", "age3/palace", "age2/aqueduct"]:
		var card: CardData = load("res://Data/Cards/%s.tres" % path)
		if not hand.has(card):
			return card
	return null



func _levels(count: int) -> Array:
	var levels := []
	for seat in count:
		levels.append(MEDIUM)
	return levels


func _first_legal(game: Match) -> Move:
	for move: Move in game.human_options():
		if move.is_legal():
			return move
	return null


func _any_move(game: Match) -> Move:
	var card: CardData = load("res://Data/Cards/age1/lumber_yard.tres")
	return Move.legal(card, Enums.ActionType.DISCARD_FOR_COINS, CostPlan.no_cost())


func _first_offer(pending: PendingFreeBuild) -> Move:
	return Move.legal(pending.options[0], Enums.ActionType.BUILD_STRUCTURE, CostPlan.no_cost())


## Plays the human seat with `driver` exactly as the arena plays a seat:
## the turn's card, any dig, then the seventh card on its own turn.
func _drive(game: Match, driver: AiPlayer) -> bool:
	var steps := 0
	while game.phase() != FINISHED and steps < 60:
		steps += 1
		var report := _step(game, driver)
		if not report.ok:
			return false
	return game.phase() == FINISHED


## As `_drive`, but stops the moment the human is owed a dig.
func _drive_until_dig(game: Match, driver: AiPlayer) -> bool:
	var steps := 0
	while game.phase() in [AWAITING_MOVE, AWAITING_SEVENTH] and steps < 60:
		steps += 1
		if not _step(game, driver).ok:
			return false
	return game.phase() == AWAITING_DIG


## One decision for the human, whichever one is owed, in the order the arena's
## seat draws on its own generator: the turn's card, any dig, then Babylon
## Night's seventh card on its own turn -- chosen by the same `choose()`.
func _step(game: Match, driver: AiPlayer) -> TurnReport:
	var state := game.state()
	var seat := game.human_seat()
	if game.phase() == AWAITING_DIG:
		_human_digs += 1
		return game.complete_dig(driver.choose_free_build(state, seat, game.pending_dig()))
	if game.phase() == AWAITING_SEVENTH:
		_human_sevenths += 1
		return game.complete_seventh(driver.choose(state, seat))
	return game.submit(driver.choose(state, seat))
