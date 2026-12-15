class_name ScienceScorer
extends RefCounted

## Scores the green cards. Two formulas, **added together** — not a choice
## between them.
##
##   1. `n²` for each symbol's own count. Three tablets score 9.
##   2. `7` for every complete set of all three different symbols, so
##      `7 × min(tablets, compasses, gears)`.
##
## The squares are why science is all-or-nothing: the first tablet is worth 1
## point, but the fourth is worth 7 more than the third.
##
## ## Wildcards
##
## A few effects grant "a symbol of your choice" — Babylon B's stage, the
## Scientists Guild, and Olympia B copying that guild. The choice is made **at
## the end of the game, to maximise the score**, never when the card was
## played. At most three exist in one game.
##
## There is no rule of thumb for assigning them. Both of these are one
## wildcard away from a decision, and they want opposite answers:
##
##   1 tablet, 1 compass, 0 gears → completing the set scores 10, growing the
##                                  biggest pile scores 5
##   4 tablets, 0, 0              → completing the set scores 17, growing the
##                                  biggest pile scores 25
##
## So every assignment is tried and the best kept.

const SET_BONUS := 7


## The best score obtainable from these symbols, wildcards assigned freely:
## `score_fixed()` of the split `best_wildcards()` finds, so the points and
## the split the score screen names can never disagree.
static func score(tablets: int, compasses: int, gears: int,
		wildcards: int) -> int:
	var split := best_wildcards(tablets, compasses, gears, wildcards)
	return score_fixed(tablets + split[0], compasses + split[1], gears + split[2])


## How the wildcards are best counted: how many as tablets, compasses and
## gears, by `Enums.ScienceSymbol`. All zero with no wildcards.
##
## The loop enumerates every way to split `wildcards` between the three
## symbols: `t` from all of them down to none, `c` from whatever is left down,
## and `g` takes the remainder. That covers every distinct outcome exactly
## once. Which wildcard became which symbol does not matter — only the totals
## do — so this is the same search as trying all `3^wildcards` orderings, with
## the duplicates left out. A test checks that claim against the naive version
## rather than taking it on trust. On a tie the first split found is kept,
## so the answer is fixed: most tablets first.
static func best_wildcards(tablets: int, compasses: int, gears: int,
		wildcards: int, set_bonus: int = SET_BONUS) -> PackedInt32Array:
	var best := PackedInt32Array([0, 0, 0])
	if wildcards <= 0:
		return best
	var best_score := -1
	for extra_tablets in range(wildcards, -1, -1):
		for extra_compasses in range(wildcards - extra_tablets, -1, -1):
			var extra_gears := wildcards - extra_tablets - extra_compasses
			var points := score_fixed(tablets + extra_tablets,
				compasses + extra_compasses, gears + extra_gears, set_bonus)
			if points > best_score:
				best_score = points
				best = PackedInt32Array([extra_tablets, extra_compasses, extra_gears])
	return best


## `set_bonus` is 7 in the base game. Aristotle (Leaders) makes a set worth 3
## more, which can change where a symbol of choice is best spent (LD5b).
static func score_fixed(tablets: int, compasses: int, gears: int,
		set_bonus: int = SET_BONUS) -> int:
	var squares := tablets * tablets + compasses * compasses + gears * gears
	var sets := set_bonus * mini(tablets, mini(compasses, gears))
	return squares + sets
