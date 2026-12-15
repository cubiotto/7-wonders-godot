class_name FullGameTest
extends RefCounted

## Plays complete games, headless, for every legal table size.
##
## This is Milestone 2's definition of done. Every other suite checks one
## class against cases chosen by hand; this one runs the whole engine
## against positions nobody chose, and asserts the things that must hold no
## matter what happened:
##
##   * every turn resolves — a legal move always exists, because discarding
##     always does
##   * cards are conserved — every card dealt ends up in a city, under a
##     wonder board, or in the discard pile, exactly once
##   * no city holds two structures of the same name
##   * no treasury goes negative, and no budget is overspent
##   * the same seed replays the same game, exactly
##
## Moves are drawn by a *separate* generator from the one that deals, so the
## choices cannot perturb the deal.

const SEED := 424242


func run(t) -> void:
	_test_every_table_size(t)
	_test_determinism(t)
	_test_the_game_actually_happens(t)
	_test_every_game_scores(t)


func _test_every_table_size(t) -> void:
	t.section("game: a full 3-age game at every table size")
	for count in range(Enums.MIN_PLAYERS, Enums.MAX_PLAYERS + 1):
		var game := _play(count, SEED + count)
		t.check(game["ok"], "%dp: every turn of every age resolved" % count)
		if not game["ok"]:
			t.note("%dp: first refusal — %s" % [count, game["error"]])
			continue

		var state: GameState = game["state"]

		# Card conservation. Each age deals 7 per player, and every one of
		# them ends in a city, under a wonder board as a stage marker, or in
		# the discard pile. A card that goes missing here is a turn-loop bug
		# that nothing else would notice.
		var built := 0
		var staged := 0
		for seat in range(count):
			built += state.seat_at(seat).city.size()
			staged += state.seat_at(seat).wonder.built_count
		var accounted := built + staged + state.discard_pile.size()
		var dealt := 3 * Enums.HAND_SIZE * count
		t.check(accounted == dealt,
			"%dp: %d cards accounted for, %d were dealt" % [count, accounted, dealt])

		for seat in range(count):
			var player := state.seat_at(seat)
			t.check(player.hand.is_empty(), "%dp: seat %d ends empty-handed" % [count, seat])
			t.check(player.coins >= 0, "%dp: seat %d never went into debt" % [count, seat])
			t.check(player.spendable_coins >= 0,
				"%dp: seat %d never overspent its budget" % [count, seat])
			t.check(player.wonder.built_count <= player.wonder.stage_count(),
				"%dp: seat %d did not overbuild its wonder" % [count, seat])
			t.check(player.conflict_tokens.size() <= 6,
				"%dp: seat %d took at most 2 tokens an age" % [count, seat])

			var seen := {}
			var duplicated := false
			for card in player.city.structures:
				if seen.has(card.id):
					duplicated = true
				seen[card.id] = true
			t.check(not duplicated,
				"%dp: seat %d built no structure twice" % [count, seat])


func _test_determinism(t) -> void:
	t.section("game: the same seed replays the same game")
	for count in [3, 5, 7]:
		var first := _play(count, SEED)
		var second := _play(count, SEED)
		t.check(first["ok"] and second["ok"], "%dp: both runs finished" % count)
		t.check(_signature(first["state"]) == _signature(second["state"]),
			"%dp: and reached an identical position" % count)

	var other := _play(5, SEED + 1)
	t.check(_signature(other["state"]) != _signature(_play(5, SEED)["state"]),
		"a different seed reaches a different position")


func _test_the_game_actually_happens(t) -> void:
	t.section("game: and it is a real game, not an empty one")

	# A run where every seat discarded everything would satisfy all the
	# invariants above and prove nothing, so check the engine is being used.
	var totals := {"built": 0, "staged": 0, "traded": 0, "tokens": 0, "wonders_done": 0}
	for count in range(Enums.MIN_PLAYERS, Enums.MAX_PLAYERS + 1):
		var game := _play(count, SEED + count)
		if not game["ok"]:
			continue
		var state: GameState = game["state"]
		totals["traded"] += int(game["trades"])
		for seat in range(count):
			var player := state.seat_at(seat)
			totals["built"] += player.city.size()
			totals["staged"] += player.wonder.built_count
			totals["tokens"] += player.conflict_tokens.size()
			if player.wonder.is_complete():
				totals["wonders_done"] += 1

	t.check(totals["built"] > 50, "structures were built (%d)" % totals["built"])
	t.check(totals["staged"] > 5, "wonder stages were raised (%d)" % totals["staged"])
	t.check(totals["traded"] > 0,
		"resources were bought from neighbours (%d payments)" % totals["traded"])
	t.check(totals["tokens"] > 0, "conflicts were resolved (%d tokens)" % totals["tokens"])
	t.note("across all table sizes: %d structures, %d stages, %d wonders finished"
		% [totals["built"], totals["staged"], totals["wonders_done"]])


## Scores every finished game and checks what must hold in any of them.
##
## The hand-written scoring suites use positions somebody chose, which means
## they can only catch mistakes somebody thought of. These games reach
## positions nobody chose — seven-player tables, wonders half-built, seats that
## lost every war — and assert the properties that hold regardless.
##
## No expected totals here. There is no independent way to compute the right
## score for a random position short of writing a second scorer, and two
## implementations of the same misunderstanding agree with each other. What is
## checked instead is internal consistency: the columns against their own
## sources, and the total against its columns.
func _test_every_game_scores(t) -> void:
	t.section("game: every finished game scores, and the scores hold up")
	var shared_wins := 0
	var negatives := 0

	for count in range(Enums.MIN_PLAYERS, Enums.MAX_PLAYERS + 1):
		var game := _play(count, SEED + count)
		if not game["ok"]:
			t.check(false, "%dp: the game finished so it could be scored" % count)
			continue
		var state: GameState = game["state"]
		var table := Standings.of(state)

		t.check(table.ranked.size() == count,
			"%dp: one breakdown per seat, got %d" % [count, table.ranked.size()])
		t.check(not table.winners.is_empty(), "%dp: somebody won" % count)
		if table.is_shared_win():
			shared_wins += 1

		var best := table.ranked[0].total()
		var ordered := true
		var seats_seen := {}
		for entry in table.ranked:
			if entry.total() > best:
				ordered = false
			best = entry.total()
			seats_seen[entry.seat] = true

			var player := state.seat_at(entry.seat)

			# Each column against the thing it is derived from.
			t.check(entry.treasury == Scorer.treasury_points(player.coins),
				"%dp seat %d: treasury %d matches %d coins"
					% [count, entry.seat, entry.treasury, player.coins])
			t.check(entry.military == player.military_score(),
				"%dp seat %d: military %d matches its tokens"
					% [count, entry.seat, entry.military])

			# The total against its own columns — a column dropped from
			# total() is invisible to every other check here.
			var summed := entry.military + entry.treasury + entry.wonders \
				+ entry.civilian + entry.science + entry.commercial + entry.guilds
			t.check(entry.total() == summed,
				"%dp seat %d: total %d is the sum of its columns %d"
					% [count, entry.seat, entry.total(), summed])

			# Military is the only category that may go negative.
			var floors := entry.treasury >= 0 and entry.wonders >= 0 \
				and entry.civilian >= 0 and entry.science >= 0 \
				and entry.commercial >= 0 and entry.guilds >= 0
			t.check(floors,
				"%dp seat %d: no category but military went negative (%s)"
					% [count, entry.seat, entry.describe()])
			if entry.military < 0:
				negatives += 1

		t.check(ordered, "%dp: ranked best first" % count)
		t.check(seats_seen.size() == count,
			"%dp: every seat appears exactly once" % count)

		for seat: int in table.winners:
			t.check(Scorer.score_seat(state, seat).total() == table.ranked[0].total(),
				"%dp: winner seat %d holds the top total" % [count, seat])

	# Not assertions about the rules — a report on whether these games were
	# varied enough to have exercised the interesting paths at all.
	t.note("across all table sizes: %d shared wins, %d seats with negative military"
		% [shared_wins, negatives])


# --- the driver ------------------------------------------------------------

## Plays one complete game and hands back the final state.
func _play(count: int, seed: int) -> Dictionary:
	var catalogue := DeckBuilder.load_all_cards()
	var wonders := _wonders_for(count, seed)
	var state := GameState.create(wonders, SeededRng.new(seed))
	# Choices are drawn from their own generator, so that what the players
	# decide cannot change what they were dealt.
	var chooser := SeededRng.new(seed * 31 + 7)
	var trades := 0

	for age in [1, 2, 3]:
		state.age = age
		_deal(state, DeckBuilder.build_age(age, count, catalogue, state.rng), count)

		for turn in range(1, Enums.TURNS_PER_AGE + 1):
			state.turn = turn
			state.begin_turn()

			var choices := {}
			for seat in range(count):
				choices[seat] = _pick(state, seat, chooser)

			var result := TurnResolver.resolve(state, choices)
			if not result.ok:
				return {"ok": false, "state": state, "trades": trades,
					"error": "age %d turn %d: %s" % [age, turn, "; ".join(result.errors)]}
			for event in result.events:
				if event.kind == GameEvent.Kind.COINS_PAID:
					trades += 1

		# Babylon Night's kept card, as a turn of its own.
		var holder := TurnResolver.seventh_card_seat(state)
		if holder != TurnResolver.NO_SEAT:
			state.begin_turn()
			var extra := TurnResolver.resolve_seventh(state, holder, _pick(state, holder, chooser))
			if not extra.ok:
				return {"ok": false, "state": state, "trades": trades,
					"error": "age %d seventh card: %s" % [age, "; ".join(extra.errors)]}

		ConflictResolver.resolve_age(state, age)

	return {"ok": true, "state": state, "trades": trades, "error": ""}


## Shuffles all 14 board sides and takes the first `count`, so B sides — and
## with them Rhodes' two stages, Giza's four and Babylon's seventh card —
## turn up as readily as A sides.
func _wonders_for(count: int, seed: int) -> Array[WonderData]:
	var ids := ["alexandria_a", "alexandria_b", "babylon_a", "babylon_b",
		"ephesos_a", "ephesos_b", "gizah_a", "gizah_b", "halikarnassos_a",
		"halikarnassos_b", "olympia_a", "olympia_b", "rhodos_a", "rhodos_b"]
	SeededRng.new(seed).shuffle(ids)
	var chosen: Array[WonderData] = []
	var used := {}
	for id: String in ids:
		if chosen.size() >= count:
			break
		# One side per city; a table never has both faces of one wonder.
		var city := id.substr(0, id.rfind("_"))
		if used.has(city):
			continue
		used[city] = true
		var data: WonderData = load("res://Data/Wonders/%s.tres" % id)
		if data != null:
			chosen.append(data)
	return chosen


func _deal(state: GameState, deck: Array[CardData], count: int) -> void:
	for seat in range(count):
		var hand: Array[CardData] = []
		for offset in range(Enums.HAND_SIZE):
			hand.append(deck[seat * Enums.HAND_SIZE + offset])
		state.seat_at(seat).hand = hand


## A legal move at random. `legal_moves()` is never empty: discarding is
## always available, which is the rulebook's forced discard.
func _pick(state: GameState, seat: int, chooser: SeededRng) -> Move:
	var moves := MoveValidator.new(state, seat).legal_moves()
	if moves.is_empty():
		return null
	return moves[chooser.randi_range(0, moves.size() - 1)]


## Everything about a finished position that a replay must reproduce.
func _signature(state: GameState) -> String:
	var parts: Array[String] = []
	for seat in range(state.player_count()):
		var player := state.seat_at(seat)
		var ids: Array[String] = []
		for card in player.city.structures:
			ids.append(String(card.id))
		ids.sort()
		var tokens := player.conflict_tokens.duplicate()
		tokens.sort()
		parts.append("%s|%s|%d|%d|%s" % [player.wonder.data.id, ",".join(ids),
			player.wonder.built_count, player.coins, str(tokens)])
	parts.append("discard=%d" % state.discard_pile.size())
	return "\n".join(parts)
