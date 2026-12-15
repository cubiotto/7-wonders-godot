class_name LeadersStrengthTest
extends RefCounted

## LD6b (docs/19): the AI's strength with the Leaders expansion on.
##
## Two measurements, the Milestone 4 way (docs/13):
##
##   * Hard against random seats, Leaders on: the same bars as the base game
##     -- at least twice the fair share of wins at every table size, and an
##     average margin of at least 15 points on the best opponent. A win rate
##     saturates against random play, so the margin is a bar too.
##   * Hard choosing its leaders (LeaderAi) against Hard choosing them at
##     random, head to head. Against random seats any AI looks strong; this
##     is what shows the leader choices themselves are worth something.
##
## Seeds are fixed, so the numbers are too: a failure means the play changed.

const STRENGTH_SEEDS := [101, 202, 303, 404, 505, 606, 707, 808, 909, 111]
const HEAD_TO_HEAD_GAMES := 100
const FAIR_SHARE_MULTIPLE := 2.0
const MIN_AVERAGE_MARGIN := 15.0
## Measured +1.6 to +1.8 over 300 games; anything above nothing passes, so a
## leader AI that has stopped helping fails without the bar chasing noise.
const MIN_HEAD_TO_HEAD_GAP := 0.0
## Measured 1.81 recruits a seat against 1.29 (LD6b).
const MIN_RECRUIT_LEAD := 0.3

const HARD := AiPlayer.Difficulty.HARD


func run(t) -> void:
	_test_hard_beats_random(t)
	_test_choosing_leaders_pays(t)


func _test_hard_beats_random(t) -> void:
	t.section("leaders strength: a Hard seat against random opponents")
	var margin_sum := 0.0
	for count in range(Enums.MIN_PLAYERS, Enums.MAX_PLAYERS + 1):
		var wins := 0
		var margin := 0
		var finished := 0
		for seed_value: int in STRENGTH_SEEDS:
			var ai_seat: int = seed_value % count
			var levels := []
			for seat in count:
				levels.append(HARD if seat == ai_seat else AiArena.RANDOM)
			var state := AiArena.play(count, seed_value, levels, true)
			if state == null:
				continue
			finished += 1
			if Standings.of(state).winners.has(ai_seat):
				wins += 1
			margin += _margin(state, ai_seat)
		var fair := float(finished) / float(count)
		var ratio := float(wins) / fair if fair > 0.0 else 0.0
		t.check(finished == STRENGTH_SEEDS.size(), "%dp: every game finished" % count)
		t.check(ratio >= FAIR_SHARE_MULTIPLE,
			"%dp: %d of %d wins is %.2f times the fair share" % [count, wins, finished, ratio])
		var per_game := float(margin) / float(maxi(finished, 1))
		margin_sum += per_game
		t.note("%dp: %d/%d wins, %+.1f points on the best opponent" % [count, wins, finished, per_game])
	var average := margin_sum / float(Enums.MAX_PLAYERS - Enums.MIN_PLAYERS + 1)
	t.check(average >= MIN_AVERAGE_MARGIN,
		"Hard finishes %+.1f points clear on average, bar %.1f" % [average, MIN_AVERAGE_MARGIN])


func _test_choosing_leaders_pays(t) -> void:
	t.section("leaders strength: choosing leaders beats choosing at random")
	var chosen := 0.0
	var random := 0.0
	var chosen_seats := 0
	var random_seats := 0
	var chosen_recruits := 0
	var random_recruits := 0
	for game in HEAD_TO_HEAD_GAMES:
		var count := Enums.MIN_PLAYERS + game % 5
		var levels := []
		levels.resize(count)
		levels.fill(HARD)
		# Half the seats choose at random, alternating which half by game, so
		# neither group always sits in the same chairs.
		var at_random := []
		for seat in count:
			if (seat + game) % 2 == 1:
				at_random.append(seat)
		var state := AiArena.play(count, 5000 + game, levels, true, at_random)
		if state == null:
			continue
		var scores := Scorer.score(state)
		for seat in count:
			if seat in at_random:
				random += scores[seat].total()
				random_seats += 1
				random_recruits += _recruited(state.seat_at(seat))
			else:
				chosen += scores[seat].total()
				chosen_seats += 1
				chosen_recruits += _recruited(state.seat_at(seat))
	var gap := chosen / maxi(chosen_seats, 1) - random / maxi(random_seats, 1)
	t.check(chosen_seats + random_seats > 0, "the games finished")
	t.check(gap > MIN_HEAD_TO_HEAD_GAP,
		"seats choosing their leaders finish %+.1f points a seat ahead" % gap)
	# The gap is small, so with the leader AI switched off it can still come out
	# above 0 on noise. How often a seat recruits cannot: the AI recruits about
	# 1.8 leaders a seat, random choice about 1.3.
	var chosen_rate := float(chosen_recruits) / maxi(chosen_seats, 1)
	var random_rate := float(random_recruits) / maxi(random_seats, 1)
	t.check(chosen_rate >= random_rate + MIN_RECRUIT_LEAD,
		"choosing seats recruit %.2f leaders a seat, random ones %.2f" % [chosen_rate, random_rate])
	t.note("head to head over %d games: %+.1f points a seat" % [HEAD_TO_HEAD_GAMES, gap])


func _margin(state: GameState, seat: int) -> int:
	var scores := Scorer.score(state)
	var best_other := -999999
	for other in state.player_count():
		if other != seat:
			best_other = maxi(best_other, scores[other].total())
	return scores[seat].total() - best_other


## Leaders a seat recruited, the buried ones included.
func _recruited(player: PlayerState) -> int:
	return player.leaders.size() + player.buried.size()
