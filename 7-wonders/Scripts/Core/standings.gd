class_name Standings
extends RefCounted

## The final table: every seat ranked, and whoever won.
##
## ## The tie-break, and where it stops
##
## Highest total wins. A tie on the total is broken by **the most coins left
## in the treasury** — and a tie on coins as well is **not broken any
## further**. The rulebook stops there, so this does too: the result is a
## shared win, reported as more than one entry in `winners`. Inventing a third
## rule would be quietly changing the game.
##
## Note that the tie-break is on **coins**, not on the treasury *points* those
## coins scored. Eight coins and six coins both score 2 points, but eight wins
## the tie. Comparing the score column instead would call that a draw.
##
## ## Ordering is total, so replays match
##
## `sort_custom()` is not stable, so seats tied on both total and coins could
## otherwise come back in any order and two runs of the same game could print
## different tables. The comparator therefore falls through to the seat index,
## which is unique — the order is fully determined even though the last step
## carries no rules meaning. Seats sharing a win are still all in `winners`.

var ranked: Array[ScoreBreakdown] = []
var winners: Array[int] = []


## Scores the state and ranks it. The state is needed as well as the scores
## because the tie-break reads coins, which are not a scoring category.
static func of(state: GameState) -> Standings:
	var standings := Standings.new()
	var coins := {}
	for seat in range(state.player_count()):
		coins[seat] = state.seat_at(seat).coins

	standings.ranked = Scorer.score(state)
	standings.ranked.sort_custom(
		func(a: ScoreBreakdown, b: ScoreBreakdown) -> bool:
			if a.total() != b.total():
				return a.total() > b.total()
			var coins_a := int(coins[a.seat])
			var coins_b := int(coins[b.seat])
			if coins_a != coins_b:
				return coins_a > coins_b
			return a.seat < b.seat)

	standings.winners = standings._leaders(coins)
	return standings


func first() -> ScoreBreakdown:
	return ranked[0] if not ranked.is_empty() else null


func is_shared_win() -> bool:
	return winners.size() > 1


## Everyone level with the top seat on **both** total and coins. They sit at
## the front of `ranked` by construction, so the scan stops at the first seat
## that is not level rather than checking them all.
func _leaders(coins: Dictionary) -> Array[int]:
	var found: Array[int] = []
	if ranked.is_empty():
		return found

	var best := ranked[0]
	var best_coins := int(coins[best.seat])
	for entry in ranked:
		if entry.total() != best.total() or int(coins[entry.seat]) != best_coins:
			break
		found.append(entry.seat)
	return found
