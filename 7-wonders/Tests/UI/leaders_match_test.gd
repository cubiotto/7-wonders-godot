class_name LeadersMatchTest
extends RefCounted

## LD7a (docs/19): a Leaders `Match` is `AiArena.play(..., true)` move for move.
##
## Every human seat is driven as the arena drives that seat: an `AiPlayer` and
## a `LeaderAi` at the seat's level, sharing the generator `seed * 1000 + seat`.
## Medium, so slips happen and both sides must draw on that generator in the
## same order. Then the finished games must agree on everything a seat has --
## and on its leaders, recruited and buried.
##
## Parity alone could pass with a human who never meets the new decisions, so
## the paths are counted: a human must really draft, recruit, take Roma's
## extra recruit and bury under Abu Simbel somewhere in the games played.

const MEDIUM := AiPlayer.Difficulty.MEDIUM
const SEEDS: Array[int] = [8, 31]

var _counts := {"draft": 0, "recruit": 0, "extra": 0, "burial": 0, "dig": 0}


func run(t) -> void:
	_test_one_human(t)
	_test_every_seat_human(t)
	_test_the_paths_are_met(t)
	_test_refusals(t)
	_test_stand_in(t)


func _test_one_human(t) -> void:
	t.section("leaders match: one human, against the arena")
	for count in range(Enums.MIN_PLAYERS, Enums.MAX_PLAYERS + 1):
		for seed_value in SEEDS:
			var human := seed_value % count
			var diff := _play_and_compare(count, seed_value, [human])
			t.check(diff == "", "%dp seed %d, human at %d: %s" % [count, seed_value, human, diff])


func _test_every_seat_human(t) -> void:
	t.section("leaders match: every seat human, against the arena")
	for count in [3, 5, 7]:
		var humans := range(count)
		var diff := _play_and_compare(count, 44, humans)
		t.check(diff == "", "%dp, all human: %s" % [count, diff])


## A human must meet each new decision somewhere: seeds are searched,
## bounded, for an extra recruit and a burial landing on a human seat.
func _test_the_paths_are_met(t) -> void:
	t.section("leaders match: a human really meets every new decision")
	var seed_value := 100
	while (_counts["extra"] == 0 or _counts["burial"] == 0) and seed_value < 160:
		var count := 7
		var diff := _play_and_compare(count, seed_value, range(count))
		if diff != "":
			t.check(false, "seed %d all human: %s" % [seed_value, diff])
		seed_value += 1
	t.check(_counts["draft"] > 0 and _counts["recruit"] > 0, "humans drafted and recruited")
	t.check(_counts["extra"] > 0, "a human took Roma Night's extra recruit (%d)" % _counts["extra"])
	t.check(_counts["burial"] > 0, "a human buried under Abu Simbel (%d)" % _counts["burial"])


func _test_refusals(t) -> void:
	t.section("leaders match: refusals")
	var game := Match.create_table(4, [0, 1], _levels(4), 9, true)
	t.check(game.phase() == Match.Phase.AWAITING_DRAFT and game.leaders_on(), "a Leaders game starts in the draft")
	t.check(game.waiting_on() == [0, 1], "both humans owe a pick")
	var other: LeaderData = game.draft_hand(1)[0]
	t.check(not game.draft_pick(other, 0).ok, "a leader from another seat's hand is refused")
	t.check(game.draft_hand().is_empty(), "no seat named on a table of two: nothing shown")
	t.check(not game.draft_pick(game.draft_hand(2)[0] if not game.draft_hand(2).is_empty() else other, 2).ok,
		"an AI seat cannot pick")
	t.check(game.draft_pick(game.draft_hand(0)[0], 0).ok and game.waiting_on() == [1],
		"a good pick waits for the other human")
	t.check(not game.submit(null, 0).ok and not game.recruit(null, 0).ok, "no card move or recruit while drafting")
	var plain := Match.create_table(3, [0], _levels(3), 9)
	t.check(not plain.leaders_on() and plain.phase() == Match.Phase.AWAITING_MOVE,
		"without Leaders the game starts on the first move, as before")


func _test_stand_in(t) -> void:
	t.section("leaders match: act_for covers the new decisions")
	# Every human seat stood in for at Medium is the arena's game.
	var count := 4
	var game := Match.create_table(count, range(count), _levels(count), 77, true)
	var steps := 0
	while game.phase() != Match.Phase.FINISHED and steps < 400:
		steps += 1
		var owed := game.waiting_on()
		if owed.is_empty() or not game.act_for(owed[0], Match.Proxy.STAND_IN).ok:
			break
	var arena := AiArena.play(count, 77, _levels(count), true)
	t.check(game.phase() == Match.Phase.FINISHED, "stood in for to the end")
	t.check(_difference(arena, game.state()) == "", "and it is the arena's game")
	var timed := Match.create_table(3, [0], _levels(3), 12, true)
	var first: LeaderData = timed.draft_hand()[0]
	t.check(timed.act_for(0, Match.Proxy.TIMEOUT).ok, "a timeout drafts")
	t.check(first in timed.state().seat_at(0).leader_hand, "keeping the leftmost leader")
	for round in 3:
		timed.act_for(0, Match.Proxy.TIMEOUT)
	var drafts := timed.decisions().filter(func(d: Dictionary) -> bool: return d["kind"] == LeaderDecisions.KIND_DRAFT)
	t.check(drafts.size() == 4, "every draft pick is recorded, as SavedGame will need: %d" % drafts.size())

	# A human seat with no leader is not waited on at a recruitment. The rules
	# never empty a hand before one, so the hand is emptied here by hand.
	var two := Match.create_table(3, [0, 1], _levels(3), 12, true)
	for round in 4:
		two.act_for(0, Match.Proxy.TIMEOUT)
		two.act_for(1, Match.Proxy.TIMEOUT)
	two.state().seat_at(1).leader_hand.clear()
	t.check(two.phase() == Match.Phase.AWAITING_RECRUIT and two.waiting_on() == [0],
		"only the seat holding a leader is waited on: %s" % [two.waiting_on()])

	# The timer's and the stand-in's other choices, on positions with one answer.
	var catalogue := LeaderDeal.load_standard()
	var cleopatra: LeaderData = catalogue.filter(func(l: LeaderData) -> bool: return l.id == &"cleopatra")[0]
	var sappho: LeaderData = catalogue.filter(func(l: LeaderData) -> bool: return l.id == &"sappho")[0]
	var helper := MatchLeaders.new([null, null, null],
		{0: LeaderAi.new(AiWeights.default(), AiPlayer.Difficulty.HARD)})
	var state := timed.state().clone()
	state.seat_at(0).leaders.assign([sappho, cleopatra])
	t.check(helper.burial_for(state, 0, false) == sappho, "a timeout buries the leftmost recruited leader")
	state.seat_at(0).leader_hand.assign([cleopatra])
	state.seat_at(0).spendable_coins = 9
	t.check(helper.extra_recruit_for(state, 0, false) == null, "a timeout declines the extra recruit")
	t.check(helper.extra_recruit_for(state, 0, true) == cleopatra, "the stand-in takes a good one")


# --- driving ---------------------------------------------------------------

func _play_and_compare(count: int, seed_value: int, humans: Array) -> String:
	var levels := _levels(count)
	var game := Match.create_table(count, humans, levels, seed_value, true)
	if game == null:
		return "the table was refused"
	var drivers := {}
	for seat: int in humans:
		var rng := SeededRng.new(seed_value * 1000 + seat)
		drivers[seat] = [AiPlayer.new(AiWeights.default(), MEDIUM, rng),
			LeaderAi.new(AiWeights.default(), MEDIUM, rng)]
	var steps := 0
	while game.phase() != Match.Phase.FINISHED and steps < 600:
		steps += 1
		var owed := game.waiting_on()
		if owed.is_empty():
			return "stuck in phase %s with nobody owing" % Match.Phase.find_key(game.phase())
		var seat: int = owed[0]
		var report := _step(game, seat, drivers[seat][0], drivers[seat][1])
		if not report.ok:
			return "refused in %s: %s" % [Match.Phase.find_key(game.phase()), report.errors]
	if game.phase() != Match.Phase.FINISHED:
		return "did not finish"
	return _difference(AiArena.play(count, seed_value, levels, true), game.state())


func _step(game: Match, seat: int, player: AiPlayer, leaders: LeaderAi) -> TurnReport:
	var state := game.state()
	match game.phase():
		Match.Phase.AWAITING_DRAFT:
			_counts["draft"] += 1
			return game.draft_pick(leaders.choose_draft_pick(state, seat), seat)
		Match.Phase.AWAITING_RECRUIT:
			_counts["recruit"] += 1
			return game.recruit(leaders.choose_recruit(state, seat), seat)
		Match.Phase.AWAITING_EXTRA_RECRUIT:
			_counts["extra"] += 1
			return game.complete_extra_recruit(leaders.choose_extra_recruit(state, seat), seat)
		Match.Phase.AWAITING_BURIAL:
			_counts["burial"] += 1
			return game.complete_burial(leaders.choose_burial(state, seat), seat)
		Match.Phase.AWAITING_DIG:
			_counts["dig"] += 1
			return game.complete_dig(player.choose_free_build(state, seat, game.pending_dig()), seat)
		Match.Phase.AWAITING_SEVENTH:
			return game.complete_seventh(player.choose(state, seat), seat)
	return game.submit(player.choose(state, seat), seat)


## The arena's own comparison, plus every seat's leaders, recruited and buried.
func _difference(expected: GameState, actual: GameState) -> String:
	var diff := AiArena.difference(expected, actual)
	if diff != "":
		return diff
	for seat in expected.player_count():
		if expected.seat_at(seat).leaders != actual.seat_at(seat).leaders:
			return "seat %d recruited leaders" % seat
		if expected.seat_at(seat).buried != actual.seat_at(seat).buried:
			return "seat %d buried leaders" % seat
	return ""


func _levels(count: int) -> Array:
	var levels := []
	levels.resize(count)
	levels.fill(MEDIUM)
	return levels
