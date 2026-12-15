class_name LeadersSaveTest
extends RefCounted

## LD7b (docs/19): a Leaders game rebuilt exactly from its saves, at every step.
##
## Games are played by standing in for every human seat, and saved after every
## decision. Each save is replayed into a fresh `Match` and its position --
## cards and leaders alike -- must be the one it was saved from. The searched
## seeds make sure a human really drafts, recruits, takes Roma's extra recruit
## and buries along the way.

const MEDIUM := AiPlayer.Difficulty.MEDIUM


func run(t) -> void:
	_test_every_step_rebuilds(t)
	_test_the_flag_and_formats(t)
	_test_a_bad_leader_decision_is_refused(t)


func _test_every_step_rebuilds(t) -> void:
	t.section("leaders save: every step rebuilt exactly")
	var wrong: Array[String] = []
	var points := 0
	var kinds := {}
	var seed_value := 100
	var games := 0
	while games < 3 or not (kinds.has("extra_recruit") and kinds.has("burial")):
		if seed_value >= 160:
			break
		var count := 7 if games >= 1 else 4
		var game := Match.create_table(count, range(count), _levels(count), seed_value, true)
		seed_value += 1
		var steps := 0
		while game.phase() != Match.Phase.FINISHED and steps < 600:
			steps += 1
			var saved := SavedGame.of(game)
			var reread := SavedGame.from_dict(JSON.parse_string(JSON.stringify(saved.to_dict())))
			var restored := reread.restore() if reread != null else null
			points += 1
			if restored == null:
				wrong.append("seed %d step %d: refused -- %s" % [seed_value - 1, steps,
					reread.error if reread != null else "not read"])
				break
			if _fingerprint(restored) != _fingerprint(game):
				wrong.append("seed %d step %d: a different position" % [seed_value - 1, steps])
				break
			var owed := game.waiting_on()
			if owed.is_empty() or not game.act_for(owed[0], Match.Proxy.STAND_IN).ok:
				wrong.append("seed %d step %d: a decision was refused" % [seed_value - 1, steps])
				break
		for decision: Dictionary in game.decisions():
			kinds[decision["kind"]] = true
		games += 1
	t.check(wrong.is_empty(), "%d positions rebuilt exactly: %s" % [points, "; ".join(wrong.slice(0, 3))])
	for kind in ["draft", "recruit", "extra_recruit", "burial", "move"]:
		t.check(kinds.has(kind), "a %s decision was saved and replayed" % kind)


func _test_the_flag_and_formats(t) -> void:
	t.section("leaders save: the flag, and older formats")
	var game := Match.create_table(3, [0], _levels(3), 5, true)
	var saved := SavedGame.of(game).to_dict()
	t.check(saved["format"] == 4 and saved["leaders"] == true, "a Leaders save is format 4 and says so")
	var plain := SavedGame.of(Match.create_table(3, [0], _levels(3), 5)).to_dict()
	t.check(plain["leaders"] == false, "a game without Leaders says so too")
	var old := plain.duplicate(true)
	old["format"] = 3
	old.erase("leaders")
	var read := SavedGame.from_dict(old)
	t.check(read != null and read.format == 3 and not read.leaders_on, "a format 3 save is read, without Leaders")
	var missing := saved.duplicate(true)
	missing.erase("leaders")
	t.check(SavedGame.from_dict(missing) == null, "a format 4 save without the flag is refused")
	var lying := saved.duplicate(true)
	lying["leaders"] = "yes"
	t.check(SavedGame.from_dict(lying) == null, "and one whose flag is not true or false")


func _test_a_bad_leader_decision_is_refused(t) -> void:
	t.section("leaders save: a bad leader decision is refused")
	var game := Match.create_table(3, [0], _levels(3), 5, true)
	var mine: LeaderData = game.draft_hand()[0]
	var theirs: LeaderData = game.state().seat_at(1).draft_hand[0]
	t.check(SavedGame.apply(game, LeaderDecisions.draft(0, theirs)) != "", "drafting another seat's leader")
	t.check(SavedGame.apply(game, {"kind": "draft", "seat": 0, "leader": "nobody"}) != "", "a leader that does not exist")
	t.check(SavedGame.apply(game, {"kind": "burial", "seat": 0, "leader": String(mine.id)}) != "",
		"a burial nobody owes")
	t.check(SavedGame.apply(game, LeaderDecisions.draft(0, mine)) == "", "a good draft pick plays")
	var plain := Match.create_table(3, [0], _levels(3), 5)
	t.check(SavedGame.apply(plain, LeaderDecisions.draft(0, mine)) != "", "no leader decision in a game without Leaders")


# --- helpers ---------------------------------------------------------------

## A position, cards and leaders alike: every seat's coins, stages, tokens,
## city, hand and its four leader lists; the box, the discard pile, the age,
## the turn and the phase. Not who is owed: a pick in an unfinished round is
## not saved, by design, so its seat is asked again after a restore.
func _fingerprint(game: Match) -> String:
	var state := game.state()
	var parts: PackedStringArray = ["age %d turn %d phase %d" % [state.age, state.turn, game.phase()]]
	for seat in state.player_count():
		var p := state.seat_at(seat)
		parts.append("seat %d: %d coins, %d stages, tokens %s, city %s, hand %s, leaders %s / %s / %s / %s"
			% [seat, p.coins, p.wonder.built_count, p.conflict_tokens, _ids(p.city.structures),
				_ids(p.hand), _ids(p.draft_hand), _ids(p.leader_hand), _ids(p.leaders), _ids(p.buried)])
	parts.append("box %s, discard %s" % [_ids(state.leader_box), _ids(state.discard_pile)])
	return "\n".join(parts)


func _ids(items: Array) -> String:
	var ids: PackedStringArray = []
	for item in items:
		ids.append(String(item.id))
	return ",".join(ids)


func _levels(count: int) -> Array:
	var levels := []
	levels.resize(count)
	levels.fill(MEDIUM)
	return levels
