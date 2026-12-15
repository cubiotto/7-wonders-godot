class_name LeaderDraftTest
extends RefCounted

## LD4b (docs/19): the Leaders selection phase.

const WONDER_IDS := ["alexandria_a", "babylon_a", "ephesos_a", "gizah_a",
	"halikarnassos_a", "olympia_a", "rhodos_a"]


func run(t) -> void:
	_test_whole_draft(t)
	_test_passes_right(t)
	_test_refusals(t)


func _test_whole_draft(t) -> void:
	t.section("draft: four rounds, four leaders each")
	for count in range(Enums.MIN_PLAYERS, Enums.MAX_PLAYERS + 1):
		var state := _dealt(count)
		var dealt := {}
		for seat in state.seats:
			for leader in seat.draft_hand:
				dealt[leader.id] = true
		var rounds := []
		var all_ok := true
		while not LeaderDraft.is_done(state) and rounds.size() < 10:
			rounds.append(LeaderDraft.rounds_left(state))
			all_ok = all_ok and LeaderDraft.resolve_round(state, _last_picks(state)).ok
		t.check(all_ok and rounds == [4, 3, 2, 1], "%d players: 4 rounds, %s" % [count, rounds])
		var fours := true
		var kept := {}
		for seat in state.seats:
			fours = fours and seat.leader_hand.size() == 4 and seat.draft_hand.is_empty()
			for leader in seat.leader_hand:
				kept[leader.id] = true
		t.check(fours, "%d players: every seat keeps 4, nothing left in transit" % count)
		t.check(kept.size() == 4 * count and kept.keys().all(func(id) -> bool: return dealt.has(id)),
			"%d players: the dealt leaders are kept, each once" % count)
		t.check(state.leader_box.size() == 34 - 4 * count, "%d players: the box is untouched" % count)


func _test_passes_right(t) -> void:
	t.section("draft: hands pass to the right")
	for count in range(Enums.MIN_PLAYERS, Enums.MAX_PLAYERS + 1):
		var state := _dealt(count)
		var before: Array = []
		for seat in state.seats:
			before.append(seat.draft_hand.duplicate())
		var picks := _last_picks(state)
		LeaderDraft.resolve_round(state, picks)
		var right := true
		var kept := true
		for seat in range(count):
			var expected: Array = before[seat].duplicate()
			expected.erase(picks[seat])
			right = right and state.seat_at(state.right_of(seat)).draft_hand == expected
			kept = kept and state.seat_at(seat).leader_hand == [picks[seat]]
		t.check(kept, "%d players: each pick is kept face down by its picker" % count)
		t.check(right, "%d players: each seat's leftovers go to its right neighbour" % count)


func _test_refusals(t) -> void:
	t.section("draft: a bad pick rejects the round")
	var state := _dealt(4)
	var stolen := _last_picks(state)
	stolen[0] = state.seat_at(1).draft_hand[0]
	t.check(not LeaderDraft.resolve_round(state, stolen).ok, "a leader from another seat's hand is refused")
	t.check(_untouched(state), "and nothing moves, not even the good picks")

	var missing := _last_picks(state)
	missing.erase(2)
	t.check(not LeaderDraft.resolve_round(state, missing).ok, "a seat that did not pick is refused")
	t.check(_untouched(state), "and nothing moves")

	var extra := _last_picks(state)
	extra[4] = state.seat_at(0).draft_hand[0]
	t.check(not LeaderDraft.resolve_round(state, extra).ok, "a pick for a seat not at the table is refused")

	var done := _dealt(3)
	for round in 4:   # bounded: a draft that never ends must fail, not hang
		LeaderDraft.resolve_round(done, _last_picks(done))
	var fifth := LeaderDraft.resolve_round(done, {})
	t.check(not fifth.ok and fifth.errors == ["the draft is over"],
		"there is no fifth round, and the refusal says why: %s" % [fifth.errors])

	# Hands that hold leaders, so only the flag can refuse them.
	var plain := GameState.create(_wonders(3), SeededRng.new(1))
	var catalogue := LeaderDeal.load_standard()
	for seat in plain.seats:
		seat.draft_hand.append(catalogue.pop_back())
	t.check(not LeaderDraft.resolve_round(plain, _last_picks(plain)).ok,
		"no draft in a game without Leaders, even with leaders in hand")


# --- helpers ---------------------------------------------------------------

func _wonders(count: int) -> Array[WonderData]:
	var wonders: Array[WonderData] = []
	for index in range(count):
		wonders.append(load("res://Data/Wonders/%s.tres" % WONDER_IDS[index]))
	return wonders


func _dealt(count: int) -> GameState:
	var state := GameState.create(_wonders(count), SeededRng.new(77 + count), true)
	LeaderDeal.deal(state, LeaderDeal.load_standard())
	return state


## Each seat picks the last leader in its hand.
func _last_picks(state: GameState) -> Dictionary:
	var picks := {}
	for seat in range(state.player_count()):
		picks[seat] = state.seat_at(seat).draft_hand.back()
	return picks


func _untouched(state: GameState) -> bool:
	for seat in state.seats:
		if seat.draft_hand.size() != 4 or not seat.leader_hand.is_empty():
			return false
	return true
