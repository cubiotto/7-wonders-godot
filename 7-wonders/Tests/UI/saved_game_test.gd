class_name SavedGameTest
extends RefCounted

## `SavedGame` -- a game as its seed and the human's decisions, replayed back
## into a `Match` (session PL1).
##
## The claim is strong: replaying the decisions rebuilds the position exactly,
## AI moves included. So it is tested the strong way -- whole games played by a
## driver, fingerprinted at several points, and every point rebuilt from its
## save and compared field by field -- through the two awkward paths, the dig
## and the seventh card, where a replay is most likely to go wrong.

const MEDIUM := AiPlayer.Difficulty.MEDIUM
const FINISHED := Match.Phase.FINISHED
const AWAITING_MOVE := Match.Phase.AWAITING_MOVE
const AWAITING_DIG := Match.Phase.AWAITING_DIG
const AWAITING_SEVENTH := Match.Phase.AWAITING_SEVENTH

## [count, seed, human seat]. The first four are match_test's PATH_CASES: the
## human really digs (the first two) and really plays Babylon Night's seventh
## card (the last two). Then one game at every table size.
const CASES: Array = [[4, 3, 2], [6, 3, 2], [7, 2, 2], [3, 7, 1],
	[3, 8, 0], [4, 8, 0], [5, 8, 0], [6, 8, 0], [7, 8, 0]]

## [count, seed, human seats] tables of several humans, played by the
## stand-in (session ON1): every seat human with seat 2 digging, every seat
## human with seat 1 playing Babylon Night's seventh card -- match_test's
## path games -- and a table mixing humans and AI.
const TABLE_CASES: Array = [[4, 3, [0, 1, 2, 3]], [3, 7, [0, 1, 2]], [5, 8, [1, 3]]]


func run(t) -> void:
	_test_what_is_recorded(t)
	_test_whole_games_replay(t)
	_test_a_bad_save_is_refused(t)
	_test_a_bad_file_is_refused(t)
	_test_several_humans_replay(t)
	_test_a_format_2_save_still_loads(t)


func _test_what_is_recorded(t) -> void:
	t.section("saved game: a match records the human's accepted decisions")
	var game := Match.create(4, 0, _levels(4), 42)
	t.check(game.decisions().is_empty(), "a new game has none")
	t.check(game.levels() == _levels(4), "and remembers every seat's difficulty")
	var fresh := SavedGame.of(game).restore()
	t.check(fresh != null and _fingerprint(fresh) == _fingerprint(game),
		"a new game's save restores to the same new game")

	var illegal: Move = null
	for option in game.human_options():
		if not option.is_legal():
			illegal = option
			break
	if illegal != null:
		game.submit(illegal)
		t.check(game.decisions().is_empty(), "a refused move is not recorded")
	# A move that claims to be legal passes the flag check and is turned down
	# by the validator on arrival (since ON1; before, by the resolver). The
	# card is not in the hand.
	var forged := Move.legal(_card_not_in(game.state().seat_at(0).hand),
		Enums.ActionType.DISCARD_FOR_COINS, CostPlan.no_cost())
	t.check(not game.submit(forged).ok and game.decisions().is_empty(),
		"nor is one the resolver turns down")

	var move := _first_legal(game)
	game.submit(move)
	var recorded: Array[Dictionary] = game.decisions()
	t.check(recorded.size() == 1, "an accepted move is, once")
	t.check(recorded.size() == 1 and recorded[0] == {"kind": "move", "seat": 0, "card": String(move.card.id),
			"action": Enums.ActionType.find_key(move.action), "free": move.uses_free_build},
		"by seat, card id, action name and free-build flag: %s" % [recorded])
	recorded.clear()
	t.check(game.decisions().size() == 1, "and handed out as a copy")


func _test_whole_games_replay(t) -> void:
	t.section("saved game: whole games rebuilt from their saves, point by point")
	var played := 0
	var points := 0
	var wrong: Array[String] = []
	var kinds := {}
	var largest := 0
	for case: Array in CASES:
		var where := "%dp seed %d human %d" % case
		var game := Match.create(case[0], case[2], _levels(case[0]), case[1])
		var driver := AiPlayer.new(AiWeights.default(), MEDIUM, SeededRng.new(case[1] * 1000 + case[2]))
		# The save and the fingerprint at a few points on the way: a third of
		# the way through, two thirds, and the moment any dig or seventh card
		# is waiting -- the states a replay is likeliest to get wrong.
		var checkpoints: Array = []
		var steps := 0
		while game.phase() != FINISHED and steps < 80:
			steps += 1
			if steps == 6 or steps == 12 or game.phase() != AWAITING_MOVE:
				checkpoints.append([SavedGame.of(game), _fingerprint(game)])
			if not _step(game, driver).ok:
				wrong.append(where + ": a turn was refused while playing")
				break
		if game.phase() != FINISHED:
			continue
		played += 1
		checkpoints.append([SavedGame.of(game), _fingerprint(game)])
		for decision: Dictionary in game.decisions():
			kinds[decision["kind"]] = true

		for point: Array in checkpoints:
			points += 1
			var saved: SavedGame = point[0]
			var restored := saved.restore()
			if restored == null:
				wrong.append("%s, after %d decisions: refused -- %s" % [where, saved.decisions.size(), saved.error])
			elif _fingerprint(restored) != point[1]:
				wrong.append("%s, after %d decisions: a different position" % [where, saved.decisions.size()])

		# And through JSON, as the file will carry it: every number comes back
		# a float, and the save must not care.
		var text := JSON.stringify(SavedGame.of(game).to_dict())
		largest = maxi(largest, text.length())
		var reread := SavedGame.from_dict(JSON.parse_string(text))
		var from_text := reread.restore() if reread != null else null
		if from_text == null or _fingerprint(from_text) != _fingerprint(game):
			wrong.append(where + ": the JSON round trip did not restore the game")

	t.check(played == CASES.size(), "all %d games played through (%d)" % [CASES.size(), played])
	t.check(wrong.is_empty(), "%d points rebuilt exactly: %s" % [points, "; ".join(wrong)])
	# Without these the replay could pass having never recorded the two
	# awkward kinds of decision.
	t.check(kinds.has("dig"), "a dig was saved and replayed")
	t.check(kinds.has("seventh"), "a seventh card was saved and replayed")
	t.check(largest > 0 and largest < 4096, "a whole game saves in under 4 KB (%d bytes)" % largest)
	t.note("%d games, %d positions rebuilt from their saves; the largest save %d bytes"
		% [played, points, largest])


func _test_a_bad_save_is_refused(t) -> void:
	t.section("saved game: a save that no longer replays is refused, not resumed")
	var game := Match.create(4, 3, _levels(4), 3)
	var driver := AiPlayer.new(AiWeights.default(), MEDIUM, SeededRng.new(3 * 1000 + 3))
	for step in 8:
		_step(game, driver)
	var good := SavedGame.of(game)
	t.check(good.restore() != null and good.error == "", "the untouched save restores")

	var tampered := SavedGame.of(game)
	tampered.decisions[4]["card"] = "no_such_card"
	t.check(tampered.restore() == null, "a card that is not in the hand is refused")
	t.check(tampered.error.begins_with("decision 5 of"), "and it says which decision: %s" % tampered.error)

	var wrong_kind := SavedGame.of(game)
	wrong_kind.decisions[0]["kind"] = "dig"
	t.check(wrong_kind.restore() == null and wrong_kind.error.contains("no"),
		"a dig where a move was owed is refused: %s" % wrong_kind.error)

	var other_seed := SavedGame.of(game)
	other_seed.seed_value += 1
	t.check(other_seed.restore() == null, "the same decisions on another seed are refused: %s" % other_seed.error)

	var bad_table := SavedGame.of(game)
	bad_table.player_count = 9
	t.check(bad_table.restore() == null and bad_table.error != "", "a table the rules do not allow is refused")

	var free_flag := SavedGame.of(game)
	free_flag.decisions[0]["free"] = not free_flag.decisions[0]["free"]
	t.check(free_flag.restore() == null, "a move saved as free that is not, or the reverse, is refused")

	var other_seat := SavedGame.of(game)
	other_seat.decisions[0]["seat"] = 1
	t.check(other_seat.restore() == null and other_seat.error.contains("seat 1"),
		"a move saved for a seat that is not a person's is refused: %s" % other_seat.error)
	var no_seat := SavedGame.of(game)
	no_seat.decisions[0].erase("seat")
	t.check(no_seat.restore() == null and no_seat.error.contains("no seat"),
		"so is a decision that names no seat: %s" % no_seat.error)
	var twice := SavedGame.of(game)
	twice.human_seats = [3, 3] as Array[int]
	t.check(twice.restore() == null and twice.error != "", "and a table with a seat named twice")

	# The two awkward kinds, tampered: an honest replay always matches their
	# card, so only a tampered one shows the check is there at all.
	var dig_game := _played(CASES[0])
	var seventh_game := _played(CASES[3])
	var dig_save := SavedGame.of(dig_game)
	var dig_at := _first_of(dig_save, "dig")
	if dig_at >= 0:
		dig_save.decisions[dig_at]["card"] = "no_such_card"
	t.check(dig_at >= 0 and dig_save.restore() == null, "a dig for a card not in the pile is refused: %s" % dig_save.error)
	var seventh_save := SavedGame.of(seventh_game)
	var seventh_at := _first_of(seventh_save, "seventh")
	if seventh_at >= 0:
		seventh_save.decisions[seventh_at]["card"] = "no_such_card"
	t.check(seventh_at >= 0 and seventh_save.restore() == null,
		"a seventh card that is not the one waiting is refused: %s" % seventh_save.error)
	# And saved for the wrong seat: only a table of several humans has another
	# human seat to name, so these are played on one.
	var dig_table := SavedGame.of(_table_played(TABLE_CASES[0]))
	dig_at = _first_of(dig_table, "dig")
	if dig_at >= 0:
		dig_table.decisions[dig_at]["seat"] = (int(dig_table.decisions[dig_at]["seat"]) + 1) % 4
	t.check(dig_at >= 0 and dig_table.restore() == null and dig_table.error.contains("dig is seat"),
		"a dig saved for another seat is refused: %s" % dig_table.error)
	var seventh_table := SavedGame.of(_table_played(TABLE_CASES[1]))
	seventh_at = _first_of(seventh_table, "seventh")
	if seventh_at >= 0:
		seventh_table.decisions[seventh_at]["seat"] = (int(seventh_table.decisions[seventh_at]["seat"]) + 1) % 3
	t.check(seventh_at >= 0 and seventh_table.restore() == null and seventh_table.error.contains("seventh card is seat"),
		"a seventh card saved for another seat is refused: %s" % seventh_table.error)


func _test_a_bad_file_is_refused(t) -> void:
	t.section("saved game: data that is not a save is not read as one")
	var good := SavedGame.of(Match.create(3, 0, _levels(3), 5)).to_dict()
	t.check(SavedGame.from_dict(good) != null, "a real save is read")
	var newer := good.duplicate(true)
	newer["format"] = SavedGame.FORMAT + 1
	t.check(SavedGame.from_dict(newer) == null, "a save of another format is turned away unreplayed")
	t.check(SavedGame.from_dict(null) == null, "nothing is not a save")
	t.check(SavedGame.from_dict({}) == null, "nor is an empty object")
	var missing := good.duplicate(true)
	missing.erase("seed")
	t.check(SavedGame.from_dict(missing) == null, "nor one without its seed")
	var bad_level := good.duplicate(true)
	bad_level["levels"] = ["hard", 1, 1]
	t.check(SavedGame.from_dict(bad_level) == null, "nor one whose difficulty is not a number")
	var bad_decision := good.duplicate(true)
	bad_decision["decisions"] = ["build the altar"]
	t.check(SavedGame.from_dict(bad_decision) == null, "nor one whose decision is not an object")
	var bad_seats := good.duplicate(true)
	bad_seats["human_seats"] = 0
	t.check(SavedGame.from_dict(bad_seats) == null, "nor one whose human seats are not a list")
	bad_seats["human_seats"] = ["first"]
	t.check(SavedGame.from_dict(bad_seats) == null, "nor one whose human seat is not a number")
	var older := good.duplicate(true)
	older["format"] = SavedGame.ONE_HUMAN_FORMAT - 1
	t.check(SavedGame.from_dict(older) == null, "nor a format 1 save")


func _test_several_humans_replay(t) -> void:
	t.section("saved game: a table of several humans rebuilt from its saves")
	var played := 0
	var points := 0
	var wrong: Array[String] = []
	var kinds := {}
	for case: Array in TABLE_CASES:
		var where := "%dp seed %d humans %s" % case
		var game := Match.create_table(case[0], case[2], _levels(case[0]), case[1])
		var checkpoints: Array = []
		var steps := 0
		while game.phase() != FINISHED and steps < 400:
			steps += 1
			# Every 7th step lands in the middle of a turn now and then: the
			# picks already made there are not saved, and the position is.
			if steps % 7 == 0 or game.phase() != AWAITING_MOVE:
				checkpoints.append([SavedGame.of(game), _fingerprint(game)])
			var owed := game.waiting_on()
			if not game.act_for(owed[owed.size() - 1], Match.Proxy.STAND_IN).ok:
				wrong.append(where + ": a decision was refused while playing")
				break
		if game.phase() != FINISHED:
			continue
		played += 1
		checkpoints.append([SavedGame.of(game), _fingerprint(game)])
		for decision: Dictionary in game.decisions():
			kinds["%s by %d" % [decision["kind"], decision["seat"]]] = true
		for point: Array in checkpoints:
			points += 1
			var saved: SavedGame = point[0]
			var restored := saved.restore()
			if restored == null:
				wrong.append("%s, after %d decisions: refused -- %s" % [where, saved.decisions.size(), saved.error])
			elif _fingerprint(restored) != point[1]:
				wrong.append("%s, after %d decisions: a different position" % [where, saved.decisions.size()])
		var reread := SavedGame.from_dict(JSON.parse_string(JSON.stringify(SavedGame.of(game).to_dict())))
		var from_text := reread.restore() if reread != null else null
		if from_text == null or _fingerprint(from_text) != _fingerprint(game):
			wrong.append(where + ": the JSON round trip did not restore the game")
	t.check(played == TABLE_CASES.size(), "all %d games played through (%d)" % [TABLE_CASES.size(), played])
	t.check(wrong.is_empty(), "%d points rebuilt exactly: %s" % [points, "; ".join(wrong)])
	t.check(kinds.has("dig by 2") and kinds.has("seventh by 1") and kinds.has("move by 3"),
		"a dig, a seventh card and moves saved by seats other than the lowest: %s" % [kinds.keys()])

	# A pick in a turn that has not resolved is not saved: its seat is asked
	# again after a restore.
	var game := Match.create_table(4, [0, 1, 2], _levels(4), 42)
	game.act_for(2, Match.Proxy.STAND_IN)
	var saved := SavedGame.of(game)
	var restored := saved.restore()
	t.check(saved.decisions.is_empty() and restored != null
		and restored.waiting_on() == [0, 1, 2],
		"a pick in an unresolved turn is not saved, and its seat is asked again")


func _test_a_format_2_save_still_loads(t) -> void:
	t.section("saved game: a format 2 save, from before ON1, still loads")
	var game := _played(CASES[0])
	var old := SavedGame.of(game).to_dict()
	# The format 2 shape exactly: one "human_seat", decisions without a seat.
	old["format"] = 2
	old["human_seat"] = CASES[0][2]
	old.erase("human_seats")
	for decision: Dictionary in old["decisions"]:
		decision.erase("seat")
	var read := SavedGame.from_dict(JSON.parse_string(JSON.stringify(old)))
	t.check(read != null and read.format == 2, "it is read")
	if read == null:
		return
	t.check(read.human_seats == [CASES[0][2]], "its human seat becomes the list")
	var seats := {}
	for decision in read.decisions:
		seats[decision.get("seat")] = true
	t.check(seats.keys() == [CASES[0][2]], "and every decision is that seat's: %s" % [seats.keys()])
	var restored := read.restore()
	t.check(restored != null and _fingerprint(restored) == _fingerprint(game),
		"it replays to the same game: %s" % read.error)
	var rewritten := read.to_dict()
	t.check(rewritten["format"] == SavedGame.FORMAT and rewritten.has("human_seats")
		and not rewritten.has("human_seat"), "and is written back as format %d" % SavedGame.FORMAT)
	var no_seat := old.duplicate(true)
	no_seat.erase("human_seat")
	no_seat["human_seats"] = [CASES[0][2]]
	t.check(SavedGame.from_dict(no_seat) == null, "a format 2 save without its human seat is refused")


# --- helpers ---------------------------------------------------------------

## Everything a position is: every seat's coins, stages, tokens, city and hand,
## the discard pile, the age, the turn and the phase.
func _fingerprint(game: Match) -> String:
	var state := game.state()
	var parts: PackedStringArray = ["age %d turn %d phase %d" % [state.age, state.turn, game.phase()]]
	for seat in state.player_count():
		var p := state.seat_at(seat)
		parts.append("seat %d: %d coins, %d stages, tokens %s, city %s, hand %s" % [seat, p.coins,
			p.wonder.built_count, p.conflict_tokens, _ids(p.city.structures), _ids(p.hand)])
	parts.append("discard %s" % _ids(state.discard_pile))
	return "\n".join(parts)


func _ids(cards: Array) -> String:
	var ids: PackedStringArray = []
	for card: CardData in cards:
		ids.append(String(card.id))
	return ",".join(ids)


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


## [count, seed, human] played to the end by the Medium driver.
func _played(case: Array) -> Match:
	var game := Match.create(case[0], case[2], _levels(case[0]), case[1])
	var driver := AiPlayer.new(AiWeights.default(), MEDIUM, SeededRng.new(case[1] * 1000 + case[2]))
	var steps := 0
	while game.phase() != FINISHED and steps < 80:
		steps += 1
		_step(game, driver)
	return game


## [count, seed, human seats] played to the end by the stand-in.
func _table_played(case: Array) -> Match:
	var game := Match.create_table(case[0], case[2], _levels(case[0]), case[1])
	var steps := 0
	while game.phase() != FINISHED and steps < 400:
		steps += 1
		var owed := game.waiting_on()
		game.act_for(owed[owed.size() - 1], Match.Proxy.STAND_IN)
	return game


func _card_not_in(hand: Array) -> CardData:
	for card: CardData in DeckBuilder.load_all_cards():
		if not hand.has(card):
			return card
	return null


func _first_of(saved: SavedGame, kind: String) -> int:
	for index in saved.decisions.size():
		if saved.decisions[index]["kind"] == kind:
			return index
	return -1


## One decision for the human, whichever is owed -- as match_test drives it.
func _step(game: Match, driver: AiPlayer) -> TurnReport:
	var state := game.state()
	var seat := game.human_seat()
	if game.phase() == AWAITING_DIG:
		return game.complete_dig(driver.choose_free_build(state, seat, game.pending_dig()))
	if game.phase() == AWAITING_SEVENTH:
		return game.complete_seventh(driver.choose(state, seat))
	return game.submit(driver.choose(state, seat))
