class_name LeadersGameTest
extends RefCounted

## LD4d (docs/19): whole Leaders games, headless, at every table size.
##
## Leaders do nothing yet (LD5): this checks the calendar -- deal, draft, a
## recruitment turn before each age -- runs a game to its end with the
## leaders where the rules put them.

const SEEDS := [11, 23]
const R := AiArena.RANDOM



func _keeps(seat: PlayerState) -> bool:
	return seat.wonder.data.board_effects.any(func(e: CardEffect) -> bool: return e is KeepLeadersEffect)


func _extra_recruits(seat: PlayerState) -> int:
	var count := 0
	for effect in seat.wonder.built_effects():
		if effect is ExtraRecruitEffect:
			count += 1
	return count


func run(t) -> void:
	_test_whole_games(t)
	_test_ai_seats(t)
	_test_both_boards_play(t)
	_test_seeded(t)


func _test_whole_games(t) -> void:
	t.section("leaders game: 3 to 7 players, start to finish")
	for count in range(Enums.MIN_PLAYERS, Enums.MAX_PLAYERS + 1):
		for seed_value in SEEDS:
			var levels := []
			levels.resize(count)
			levels.fill(R)
			var state := AiArena.play(count, seed_value, levels, true)
			var label := "%d players, seed %d" % [count, seed_value]
			t.check(state != null, "%s: every draft round and turn is accepted" % label)
			if state == null:
				continue
			var hands_empty := true
			var recruits_ok := true
			var burials_ok := true
			var night := false
			var seen := {}
			var once := true
			for seat in state.seats:
				var keeps := _keeps(seat)
				night = night or keeps
				hands_empty = hands_empty and seat.draft_hand.is_empty() \
					and (keeps or seat.leader_hand.is_empty())
				recruits_ok = recruits_ok and seat.leaders.size() <= 3 + _extra_recruits(seat)
				burials_ok = burials_ok and seat.buried.size() == _bury_stages(seat)
				for leader in seat.leader_hand + seat.leaders + seat.buried:
					once = once and not seen.has(leader.id)
					seen[leader.id] = true
			for leader in state.leader_box:
				once = once and not seen.has(leader.id)
				seen[leader.id] = true
			t.check(hands_empty, "%s: no leader left in a hand, but Roma Night's" % label)
			t.check(recruits_ok, "%s: one recruit an age, plus Roma Night's extra ones" % label)
			t.check(once, "%s: no leader in two places" % label)
			t.check(burials_ok, "%s: every Abu Simbel bury stage has its leader under it" % label)
			# Undealt, plus each seat's Age III leader not played. Sold and spent
			# leaders leave play (ruling L5). Roma Night keeps and draws, so the
			# count holds only without it.
			if not night:
				t.check(state.leader_box.size() == 34 - 4 * count + count,
					"%s: the box holds %d, found %d" % [label, 34 - 3 * count, state.leader_box.size()])
			t.check(Scorer.score(state).size() == count, "%s: the game scores" % label)


func _test_ai_seats(t) -> void:
	t.section("leaders game: AI seats play it too")
	var state := AiArena.play(4, 5, [AiPlayer.Difficulty.HARD, R, AiPlayer.Difficulty.EASY, R], true)
	t.check(state != null, "AI seats finish a Leaders game, leaders played at random for now")


func _test_seeded(t) -> void:
	t.section("leaders game: a seed means one game")
	var levels := [R, R, R, R, R]
	var a := AiArena.play(5, 42, levels, true)
	var b := AiArena.play(5, 42, levels, true)
	t.check(a != null and b != null and AiArena.difference(a, b) == "", "the same seed plays the same game")
	var same_leaders := a != null and b != null
	if same_leaders:
		for seat in range(5):
			same_leaders = same_leaders and a.seat_at(seat).leaders == b.seat_at(seat).leaders
	t.check(same_leaders, "and recruits the same leaders")
	var plain := AiArena.play(5, 42, levels)
	t.check(plain != null and AiArena.difference(a, plain) != "",
		"and is not the game the same seed plays without Leaders")


## Seeds decide which boards a game draws, so rather than trust two seeds to
## build Roma Night's stages and bury a leader under Abu Simbel, look through
## up to 40 seven-player games for each. Bounded, so a rule that never fires
## fails rather than hangs.
func _test_both_boards_play(t) -> void:
	t.section("leaders game: Roma Night and Abu Simbel get played")
	var night := false
	var buried := false
	var levels := [R, R, R, R, R, R, R]
	for seed_value in range(1, 41):
		var state := AiArena.play(7, seed_value, levels, true)
		if state == null:
			continue
		for seat in state.seats:
			night = night or (_keeps(seat) and seat.wonder.built_count > 0)
			buried = buried or not seat.buried.is_empty()
		if night and buried:
			break
	t.check(night, "some game builds a Roma Night stage, so its rules run")
	t.check(buried, "some game buries a leader under Abu Simbel")


func _bury_stages(seat: PlayerState) -> int:
	var count := 0
	for effect in seat.wonder.built_effects():
		if effect is BuryLeaderEffect:
			count += 1
	return count
