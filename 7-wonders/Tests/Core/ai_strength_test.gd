class_name AiStrengthTest
extends RefCounted

## Milestone 4's acceptance test: is the AI any good, and are the three
## difficulties actually different?
##
## Every other suite checks machinery — that a move is legal, that a number is
## the number it should be. None of them can tell whether the AI plays well,
## because "well" is not a property of a single decision. It only shows up
## over whole games, so this suite plays them.
##
## Three bars, from docs/13-milestone-4-plan.md:
##
##   1. A Hard seat wins at least **twice its fair share** of games against
##      the random chooser, at every table size. Fair share is `1 / players`,
##      so two players in three at a 3-player table and two in seven at a
##      7-player one.
##   2. Hard, Medium and Easy finish in that order against each other.
##   3. No level is ever refused by `TurnResolver`, at any table size.
##
## The seeds are fixed, so every run plays the identical set of games and an
## assertion here either always passes or always fails. It is a slow suite by
## this project's standards — around nine seconds, where everything else is
## milliseconds — and that is the price of measuring a player rather than a
## function.
##
## **Report the margin, not just the pass.** The notes below print what was
## actually measured, because a bar cleared by 2% and one cleared by 40% are
## different states of the world.

const STRENGTH_SEEDS := [101, 202, 303, 404, 505, 606, 707, 808, 909, 111]

const ORDER_SEEDS := [1000, 1037, 1074, 1111, 1148, 1185, 1222, 1259,
	1296, 1333, 1370, 1407, 1444, 1481, 1518, 1555]

## The bar: twice what a seat would win by chance alone.
const FAIR_SHARE_MULTIPLE := 2.0

## A second bar, on points rather than wins, averaged over every table size.
##
## It is here because the win bar alone turned out not to be enough. The
## regression this project has actually had -- a production weight so low that
## the AI sold its whole hand instead of building -- **still wins** 2.7 to 5.6
## times its fair share, because the random chooser is a weak enough baseline
## that even a bad player beats it. What collapses is the margin: 19.2 points
## a game becomes 9.3. Wins saturate; the margin does not.
const MIN_AVERAGE_MARGIN := 15.0

const EASY := AiPlayer.Difficulty.EASY
const MEDIUM := AiPlayer.Difficulty.MEDIUM
const HARD := AiPlayer.Difficulty.HARD


func run(t) -> void:
	_test_hard_beats_random(t)
	_test_the_levels_are_in_order(t)
	_test_nothing_is_ever_refused(t)


func _test_hard_beats_random(t) -> void:
	t.section("strength: a Hard seat against random opponents")
	var margin_sum := 0.0
	var hard_stages := 0
	var random_stages := 0
	var random_seats := 0
	var table_sizes := 0
	for count in range(Enums.MIN_PLAYERS, Enums.MAX_PLAYERS + 1):
		var wins := 0
		var margin := 0
		var finished := 0
		for seed_value: int in STRENGTH_SEEDS:
			# The AI does not always sit in the same chair. Seat position is
			# worth something -- your neighbours are who you buy from and who
			# you fight -- so pinning it to seat 0 would measure that too.
			var ai_seat: int = seed_value % count
			var state := AiArena.play(count, seed_value,
				_one_ai_among_random(count, ai_seat, HARD))
			if state == null:
				continue
			finished += 1
			var table := Standings.of(state)
			if table.winners.has(ai_seat):
				wins += 1
			margin += _margin_for(table, ai_seat)
			for seat in range(count):
				var built := state.seat_at(seat).wonder.built_count
				if seat == ai_seat:
					hard_stages += built
				else:
					random_stages += built
					random_seats += 1

		var fair := float(finished) / float(count)
		var ratio := float(wins) / fair if fair > 0.0 else 0.0
		t.check(finished == STRENGTH_SEEDS.size(),
			"%dp: all %d games finished, %d did" % [count,
				STRENGTH_SEEDS.size(), finished])
		t.check(ratio >= FAIR_SHARE_MULTIPLE,
			"%dp: %d of %d wins is %.2f times the fair share of %.1f"
				% [count, wins, finished, ratio, fair])
		var per_game := float(margin) / float(maxi(finished, 1))
		margin_sum += per_game
		table_sizes += 1
		t.note("%dp: %d/%d wins, %.2f x fair share, %+.1f points on the best opponent"
			% [count, wins, finished, ratio, per_game])

	# Wins saturate against a weak baseline; the margin is what keeps moving.
	# See MIN_AVERAGE_MARGIN for the regression that made this necessary.
	var average := margin_sum / float(maxi(table_sizes, 1))
	t.check(average >= MIN_AVERAGE_MARGIN,
		"averaged over every table size, Hard finishes %+.1f points clear, bar %.1f"
			% [average, MIN_AVERAGE_MARGIN])
	t.note("average margin across all table sizes: %+.1f points" % average)
	# Not a bar: random builds a stage whenever one is legal, so a stage count
	# is no measure of strength. Reported because backlog A1 was an AI that
	# ignored its own wonder, and this is where that would show first.
	t.note("wonder stages a game: Hard %.2f, the random seats %.2f"
		% [float(hard_stages) / float(STRENGTH_SEEDS.size() * table_sizes),
			float(random_stages) / float(maxi(random_seats, 1))])


## A slip rate only means something if it changes the outcome. Levels sit at
## different chairs on different seeds, because otherwise this would measure
## seat position as much as difficulty.
func _test_the_levels_are_in_order(t) -> void:
	t.section("strength: Hard, then Medium, then Easy")
	for count in [3, 5]:
		var points := [0, 0, 0]
		var wins := [0, 0, 0]
		var games := 0
		for seed_value: int in ORDER_SEEDS:
			var levels := []
			for seat in range(count):
				levels.append((seat + seed_value) % 3)
			var state := AiArena.play(count, seed_value, levels)
			if state == null:
				continue
			games += 1
			var table := Standings.of(state)
			for entry in table.ranked:
				var level: int = levels[entry.seat]
				points[level] += entry.total()
				if table.winners.has(entry.seat):
					wins[level] += 1

		t.check(games == ORDER_SEEDS.size(),
			"%dp: all %d games finished, %d did"
				% [count, ORDER_SEEDS.size(), games])
		t.check(points[HARD] > points[MEDIUM],
			"%dp: Hard scores more than Medium, %.1f against %.1f a game"
				% [count, _per_game(points[HARD], games),
					_per_game(points[MEDIUM], games)])
		t.check(points[MEDIUM] > points[EASY],
			"%dp: Medium scores more than Easy, %.1f against %.1f a game"
				% [count, _per_game(points[MEDIUM], games),
					_per_game(points[EASY], games)])
		t.note("%dp: Hard %.1f pts / %d wins, Medium %.1f / %d, Easy %.1f / %d"
			% [count, _per_game(points[HARD], games), wins[HARD],
				_per_game(points[MEDIUM], games), wins[MEDIUM],
				_per_game(points[EASY], games), wins[EASY]])


## `TurnResolver` rejects a whole turn if any seat submits an illegal choice,
## and `AiArena.play()` gives up and returns null when that happens. So a
## finished game is itself the assertion -- this one just makes sure every
## difficulty and every table size gets asked, with no random seats to hide
## behind.
func _test_nothing_is_ever_refused(t) -> void:
	t.section("strength: every level plays a legal game at every table size")
	for count in range(Enums.MIN_PLAYERS, Enums.MAX_PLAYERS + 1):
		var levels := []
		for seat in range(count):
			levels.append([EASY, MEDIUM, HARD][seat % 3])
		var state := AiArena.play(count, 7777 + count, levels)
		t.check(state != null, "%dp: a table of mixed levels finished" % count)
		if state == null:
			continue

		var accounted := state.discard_pile.size()
		var empty_handed := true
		for seat in range(count):
			var player := state.seat_at(seat)
			accounted += player.city.size() + player.wonder.built_count
			if not player.hand.is_empty():
				empty_handed = false
		t.check(empty_handed, "%dp: every seat ended empty-handed" % count)
		t.check(accounted == 3 * Enums.HAND_SIZE * count,
			"%dp: %d cards accounted for, %d dealt"
				% [count, accounted, 3 * Enums.HAND_SIZE * count])


# --- helpers ---------------------------------------------------------------

func _one_ai_among_random(count: int, ai_seat: int,
		difficulty: AiPlayer.Difficulty) -> Array:
	var levels := []
	for seat in range(count):
		levels.append(AiArena.RANDOM)
	levels[ai_seat] = difficulty
	return levels


## How far ahead of the best opponent this seat finished. Negative when it
## lost, which is the number worth knowing.
func _margin_for(table: Standings, seat: int) -> int:
	var mine := 0
	var best_other := 0
	var seen_other := false
	for entry in table.ranked:
		if entry.seat == seat:
			mine = entry.total()
		elif not seen_other or entry.total() > best_other:
			best_other = entry.total()
			seen_other = true
	return mine - best_other


func _per_game(total: int, games: int) -> float:
	return float(total) / float(maxi(games, 1))
