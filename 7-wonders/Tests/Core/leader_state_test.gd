class_name LeaderStateTest
extends RefCounted

## LD4a (docs/19): the Leaders expansion's state on GameState and PlayerState,
## and LeaderDeal.

const WONDER_IDS := ["alexandria_a", "babylon_a", "ephesos_a", "gizah_a",
	"halikarnassos_a", "olympia_a", "rhodos_a"]


func run(t) -> void:
	_test_off_by_default(t)
	_test_six_coins(t)
	_test_clone(t)
	_test_catalogue(t)
	_test_deal(t)
	_test_deal_is_seeded(t)


func _test_off_by_default(t) -> void:
	t.section("leaders: off unless asked")
	var state := _state(3, false)
	t.check(not state.leaders_on, "a game is not a Leaders game by default")
	t.check(state.seat_at(0).coins == Enums.STARTING_COINS, "every seat starts with 3 coins")
	t.check(state.leader_box.is_empty(), "there is no box")
	var seat := state.seat_at(1)
	t.check(seat.draft_hand.is_empty() and seat.leader_hand.is_empty() and seat.leaders.is_empty(),
		"and no seat holds a leader")


func _test_six_coins(t) -> void:
	t.section("leaders: 6 starting coins")
	var state := _state(5, true)
	t.check(state.leaders_on, "the flag is set")
	var all_six := true
	for seat in state.seats:
		all_six = all_six and seat.coins == 6 and seat.spendable_coins == 6
	t.check(all_six, "every seat starts with 6 coins, and 6 to spend")


func _test_clone(t) -> void:
	t.section("leaders: cloning is total")
	var catalogue := LeaderDeal.load_standard()
	var original := _state(3, true)
	LeaderDeal.deal(original, catalogue)
	var seat := original.seat_at(0)
	seat.leader_hand.append(seat.draft_hand.pop_back())
	seat.leaders.append(seat.draft_hand.pop_back())
	seat.buried.append(seat.draft_hand.pop_back())

	var copy := original.clone()
	t.check(copy.leaders_on, "the flag carries over")
	t.check(copy.leader_box.size() == original.leader_box.size(), "the box does")
	var mine := copy.seat_at(0)
	t.check(mine.draft_hand.size() == 1 and mine.leader_hand.size() == 1 and mine.leaders.size() == 1
		and mine.buried.size() == 1,
		"each seat's four leader lists do")
	t.check(mine.leaders[0] == seat.leaders[0], "immutable leaders are shared")

	# One list at a time: any alias would let a simulated game move the real one.
	copy.leader_box.pop_back()
	t.check(original.leader_box.size() == catalogue.size() - 12, "changing the clone's box leaves the original")
	mine.draft_hand.clear()
	t.check(seat.draft_hand.size() == 1, "and each draft hand")
	mine.leader_hand.clear()
	t.check(seat.leader_hand.size() == 1, "and each leader hand")
	mine.leaders.clear()
	t.check(seat.leaders.size() == 1, "and each seat's recruited leaders")
	mine.buried.clear()
	t.check(seat.buried.size() == 1, "and each seat's buried leaders")


func _test_catalogue(t) -> void:
	t.section("leaders: the Standard catalogue")
	var catalogue := LeaderDeal.load_standard()
	t.check(catalogue.size() == 34, "34 Standard leaders, got %d" % catalogue.size())
	var sorted := true
	for i in range(1, catalogue.size()):
		sorted = sorted and String(catalogue[i - 1].id) < String(catalogue[i].id)
	t.check(sorted, "sorted by id, so a seed means one deal everywhere")
	# No Expert data exists yet (LD9), so the filter is checked on a stand-in.
	var expert := LeaderData.new()
	expert.id = &"aaa_expert"
	expert.deck = LeaderData.Deck.EXPERT
	var mixed: Array[LeaderData] = [expert]
	mixed.append_array(catalogue)
	t.check(not expert in LeaderDeal.standard_of(mixed), "an Expert leader is never dealt")


func _test_deal(t) -> void:
	t.section("leaders: the deal")
	var catalogue := LeaderDeal.load_standard()
	var first := catalogue[0]
	for count in range(Enums.MIN_PLAYERS, Enums.MAX_PLAYERS + 1):
		var state := _state(count, true)
		LeaderDeal.deal(state, catalogue)
		var seen := {}
		var fours := true
		for seat in state.seats:
			fours = fours and seat.draft_hand.size() == LeaderDeal.PER_SEAT
			fours = fours and seat.leader_hand.is_empty() and seat.leaders.is_empty()
			for leader in seat.draft_hand:
				seen[leader.id] = true
		t.check(fours, "%d players: 4 leaders to each draft hand, none kept yet" % count)
		t.check(state.leader_box.size() == 34 - 4 * count,
			"%d players: the other %d go in the box" % [count, 34 - 4 * count])
		for leader in state.leader_box:
			seen[leader.id] = true
		t.check(seen.size() == 34, "%d players: every leader dealt or boxed exactly once" % count)
	t.check(catalogue.size() == 34 and catalogue[0] == first, "the catalogue itself is not changed")


func _test_deal_is_seeded(t) -> void:
	t.section("leaders: a seed means one deal")
	var catalogue := LeaderDeal.load_standard()
	var a := _state(4, true, 99)
	var b := _state(4, true, 99)
	var c := _state(4, true, 100)
	LeaderDeal.deal(a, catalogue)
	LeaderDeal.deal(b, catalogue)
	LeaderDeal.deal(c, catalogue)
	t.check(_ids(a) == _ids(b), "the same seed deals the same leaders to the same seats")
	t.check(_ids(a) != _ids(c), "another seed deals differently")


# --- helpers ---------------------------------------------------------------

func _state(count: int, leaders_on: bool, seed_value: int = 4242) -> GameState:
	var wonders: Array[WonderData] = []
	for index in range(count):
		wonders.append(load("res://Data/Wonders/%s.tres" % WONDER_IDS[index]))
	return GameState.create(wonders, SeededRng.new(seed_value), leaders_on)


func _ids(state: GameState) -> Array:
	var ids := []
	for seat in state.seats:
		for leader in seat.draft_hand:
			ids.append(leader.id)
	return ids
