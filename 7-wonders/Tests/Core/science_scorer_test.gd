class_name ScienceScorerTest
extends RefCounted

## Science scoring: `n²` per symbol **plus** 7 per complete set, and wildcards
## assigned at the end of the game to maximise.
##
## Three things are easy to get wrong here and all of them return a plausible
## number:
##
##   * scoring the better of the two formulas instead of their sum
##   * assigning wildcards by a rule of thumb rather than by search
##   * assigning them when the card was played rather than at scoring time
##
## The second is the interesting one. This suite pins two cases that want
## *opposite* answers, so no single heuristic can satisfy both, and then
## cross-checks the whole search against a deliberately stupid one.

const WONDER_IDS := ["gizah_a", "rhodos_a", "alexandria_a", "babylon_b",
	"ephesos_a", "olympia_a", "halikarnassos_a"]


func run(t) -> void:
	_test_both_formulas_are_added(t)
	_test_rulebook_examples(t)
	_test_wildcards_are_searched(t)
	_test_search_matches_the_naive_one(t)
	_test_through_the_scorer(t)
	_test_symbols_from_wonder_stages(t)


func _test_both_formulas_are_added(t) -> void:
	t.section("science: squares and sets are added, not chosen between")

	t.check(ScienceScorer.score_fixed(0, 0, 0) == 0, "nothing scores nothing")
	t.check(ScienceScorer.score_fixed(1, 0, 0) == 1, "one tablet is 1")
	t.check(ScienceScorer.score_fixed(2, 0, 0) == 4, "two tablets are 4")
	t.check(ScienceScorer.score_fixed(3, 0, 0) == 9, "three tablets are 9")
	t.check(ScienceScorer.score_fixed(4, 0, 0) == 16, "four tablets are 16")

	# One of each: squares give 3, the set gives 7. Taking the better formula
	# would score 7, and taking only the squares 3.
	t.check(ScienceScorer.score_fixed(1, 1, 1) == 10,
		"1/1/1 is 3 + 7 = 10, got %d" % ScienceScorer.score_fixed(1, 1, 1))

	# Two of each: squares 12, sets 14.
	t.check(ScienceScorer.score_fixed(2, 2, 2) == 26,
		"2/2/2 is 12 + 14 = 26, got %d" % ScienceScorer.score_fixed(2, 2, 2))

	# Sets are limited by the rarest symbol, not the commonest.
	t.check(ScienceScorer.score_fixed(9, 9, 0) == 162,
		"9/9/0 makes no sets at all: 81 + 81 + 0, got %d"
			% ScienceScorer.score_fixed(9, 9, 0))

	t.check(ScienceScorer.score_fixed(1, 1, 1) == ScienceScorer.score(1, 1, 1, 0),
		"score() with no wildcards is score_fixed()")


## The rulebook's own worked examples.
func _test_rulebook_examples(t) -> void:
	t.section("science: the rulebook's worked examples")
	t.check(ScienceScorer.score_fixed(3, 2, 1) == 21,
		"3/2/1 is (9+4+1) + 7x1 = 21, got %d" % ScienceScorer.score_fixed(3, 2, 1))
	t.check(ScienceScorer.score_fixed(3, 2, 2) == 31,
		"3/2/2 is (9+4+4) + 7x2 = 31, got %d" % ScienceScorer.score_fixed(3, 2, 2))


## Two cases one wildcard from a decision, wanting opposite answers.
func _test_wildcards_are_searched(t) -> void:
	t.section("science: a wildcard has no rule of thumb")

	# Completing the set wins: 1/1/1 is 10, while 2/1/0 is only 5.
	t.check(ScienceScorer.score(1, 1, 0, 1) == 10,
		"1/1/0 + wildcard completes the set for 10, got %d"
			% ScienceScorer.score(1, 1, 0, 1))

	# Growing the pile wins: 5/0/0 is 25, while 4/0/1 is only 17.
	t.check(ScienceScorer.score(4, 0, 0, 1) == 25,
		"4/0/0 + wildcard grows the pile for 25, got %d"
			% ScienceScorer.score(4, 0, 0, 1))

	# So neither "always complete a set" nor "always grow the biggest pile"
	# can be right, which is the whole reason the assignment is searched.
	t.check(ScienceScorer.score(1, 1, 0, 1) != ScienceScorer.score_fixed(2, 1, 0)
			and ScienceScorer.score(4, 0, 0, 1) != ScienceScorer.score_fixed(4, 0, 1),
		"the two cases genuinely disagree about what to do")

	t.check(ScienceScorer.score(0, 0, 0, 1) == 1,
		"a lone wildcard is worth 1 — it still has to become something")
	t.check(ScienceScorer.score(0, 0, 0, 3) == 10,
		"three wildcards alone make a set: 1/1/1 = 10, beating 9 for 3/0/0")

	# Three is the ceiling: Babylon B's stage, the Scientists Guild, and
	# Olympia B copying that guild.
	# 2/2/1 + 3 wildcards. Three different splits all reach 38 — 5/2/1 and
	# 2/5/1 reach only 37 — so piling them all onto one symbol is wrong here.
	t.check(ScienceScorer.score(2, 2, 1, 3) == 38,
		"2/2/1 + 3 wildcards best is 2/2/4 = 24 + 14 = 38, got %d"
			% ScienceScorer.score(2, 2, 1, 3))


## `score()` enumerates splits of the wildcards rather than all orderings of
## them, on the reasoning that only the totals matter. That reasoning is
## checked here against an enumeration that assigns each wildcard separately,
## which is the version nobody could doubt.
func _test_search_matches_the_naive_one(t) -> void:
	t.section("science: the search agrees with a deliberately stupid one")
	var mismatches := 0
	var checked := 0
	var bad_splits := 0
	for tablets in range(4):
		for compasses in range(4):
			for gears in range(4):
				for wildcards in range(4):
					checked += 1
					var fast := ScienceScorer.score(tablets, compasses, gears,
						wildcards)
					var slow := _naive_best(tablets, compasses, gears, wildcards)
					var split := ScienceScorer.best_wildcards(tablets, compasses, gears, wildcards)
					if split.size() != 3 or split[0] < 0 or split[1] < 0 or split[2] < 0 \
							or split[0] + split[1] + split[2] != wildcards \
							or ScienceScorer.score_fixed(tablets + split[0], compasses + split[1],
								gears + split[2]) != slow:
						bad_splits += 1
					if fast != slow:
						mismatches += 1
	t.check(checked == 256, "checked every small position (%d)" % checked)
	t.check(mismatches == 0,
		"and the two searches never disagree (%d mismatches)" % mismatches)
	t.check(bad_splits == 0, "and the split it reports uses every wildcard and scores the best (%d wrong)" % bad_splits)
	t.check(ScienceScorer.best_wildcards(0, 0, 0, 1) == PackedInt32Array([1, 0, 0])
			and ScienceScorer.best_wildcards(2, 2, 2, 0) == PackedInt32Array([0, 0, 0]),
		"a tie keeps the first split, most tablets; no wildcards, no split")


func _test_through_the_scorer(t) -> void:
	t.section("science: counted from a real city")
	var state := _table()
	if state == null:
		t.check(false, "the table loads")
		return

	t.check(Scorer.score_seat(state, 0).science == 0
			and Scorer.score_seat(state, 0).science_choices == PackedInt32Array([0, 0, 0]),
		"no green cards, no science, and nothing chosen")

	# Scriptorium tablet, Apothecary compass, Workshop cog: 1/1/1 = 10.
	_stock(state, 0, ["age1/scriptorium", "age1/apothecary", "age1/workshop"])
	t.check(Scorer.score_seat(state, 0).science == 10,
		"one of each symbol is 10, got %d" % Scorer.score_seat(state, 0).science)

	# The Laboratory is a COG, not a tablet — the corrected data. As a tablet
	# this would be 2/1/1 = 13; as a cog it is 1/1/2 = 13 too, so pair it with
	# the Library to break the symmetry: with the Laboratory as a cog the
	# counts are 2/1/2, and as a tablet they would be 3/1/1.
	_stock(state, 0, ["age2/laboratory", "age2/library"])
	t.check(Scorer.score_seat(state, 0).science == 16,
		"2/1/2 is (4+1+4) + 7 = 16; a mislabelled Laboratory would give 18, got %d"
			% Scorer.score_seat(state, 0).science)

	# The Scientists Guild is a purple card, but what it grants is a symbol,
	# so it scores in the science column and NOT in the guilds column.
	_stock(state, 0, ["age3/scientists_guild"])
	var with_guild := Scorer.score_seat(state, 0)
	# 2/1/2 plus a wildcard. Becoming a compass makes 2/2/2 = 12 + 14 = 26,
	# which beats 21 for either of the other two choices.
	t.check(with_guild.science == 26,
		"the wildcard becomes a compass for 2/2/2 = 26, got %d"
			% with_guild.science)
	t.check(with_guild.science_choices == PackedInt32Array([0, 1, 0]),
		"and the breakdown says it counted as a compass, for the score screen")
	t.check(with_guild.guilds == 0,
		"and the Scientists Guild adds nothing to the guilds column")

	# Non-green cards contribute nothing.
	_stock(state, 0, ["age1/altar", "age1/lumber_yard"])
	t.check(Scorer.score_seat(state, 0).science == 26,
		"cards without a symbol change nothing")


## Symbols do not only come from green cards. Babylon A's second stage and
## Babylon B's third each grant a wildcard, so the scorer has to read the
## built wonder stages as well as the city.
##
## This is the only wonder in the game that does it, so without a Babylon at
## the table the distinction is invisible — a scorer reading `city` alone
## passes every other test in this file. A mutation proved exactly that.
func _test_symbols_from_wonder_stages(t) -> void:
	t.section("science: Babylon's wonder stage grants a symbol too")
	var state := _table_of(["babylon_a", "rhodos_a", "alexandria_a"])
	if state == null:
		t.check(false, "the Babylon table loads")
		return

	t.check(Scorer.score_seat(state, 0).science == 0,
		"an unbuilt Babylon grants nothing")

	# Stage 1 is 3 victory points; the wildcard is stage 2.
	state.seat_at(0).wonder.build_next()
	t.check(Scorer.score_seat(state, 0).science == 0,
		"and stage 1 is victory points, not a symbol")

	state.seat_at(0).wonder.build_next()
	t.check(Scorer.score_seat(state, 0).science == 1,
		"stage 2's wildcard alone is worth 1, got %d"
			% Scorer.score_seat(state, 0).science)

	# One tablet and one compass, plus the wonder's wildcard: the wildcard
	# becomes a cog and completes the set for 3 + 7 = 10.
	_stock(state, 0, ["age1/scriptorium", "age1/apothecary"])
	t.check(Scorer.score_seat(state, 0).science == 10,
		"with a tablet and a compass it completes the set for 10, got %d"
			% Scorer.score_seat(state, 0).science)
	t.check(Scorer.score_seat(state, 0).science_choices == PackedInt32Array([0, 0, 1]),
		"and says the wonder's wildcard counted as a gear")

	# Two wildcards at once: the Scientists Guild on top of the wonder stage.
	# 1 tablet, 1 compass, 2 wildcards. Any split that completes the set
	# reaches 13; piling both on one symbol reaches only 10.
	_stock(state, 0, ["age3/scientists_guild"])
	t.check(Scorer.score_seat(state, 0).science == 13,
		"two wildcards complete the set for 13, not 10, got %d"
			% Scorer.score_seat(state, 0).science)


# --- helpers ---------------------------------------------------------------

## Every wildcard assigned one at a time, all 3^n orderings, no shortcuts.
func _naive_best(tablets: int, compasses: int, gears: int,
		wildcards: int) -> int:
	if wildcards <= 0:
		return ScienceScorer.score_fixed(tablets, compasses, gears)
	return maxi(
		_naive_best(tablets + 1, compasses, gears, wildcards - 1),
		maxi(
			_naive_best(tablets, compasses + 1, gears, wildcards - 1),
			_naive_best(tablets, compasses, gears + 1, wildcards - 1)))


func _table(count: int = 3) -> GameState:
	return _table_of(WONDER_IDS.slice(0, count))


func _table_of(ids: Array) -> GameState:
	var wonders: Array[WonderData] = []
	for id: String in ids:
		var data: WonderData = load("res://Data/Wonders/%s.tres" % id)
		if data == null:
			return null
		wonders.append(data)
	return GameState.create(wonders, SeededRng.new(7))


func _stock(state: GameState, seat: int, paths: Array) -> void:
	for path: String in paths:
		var card: CardData = load("res://Data/Cards/%s.tres" % path)
		if card != null:
			state.seat_at(seat).city.add(card)
