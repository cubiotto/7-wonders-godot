class_name GameStateTest
extends RefCounted

## Two things here are load-bearing and easy to get quietly wrong.
##
## Seating: the rulebook says Age I hands pass "to the left (clockwise)", so
## with seats numbered clockwise, left must be the next index. Get it
## backwards and the game still runs -- hands just circulate the wrong way
## and every neighbour purchase pays the wrong player.
##
## Cloning: the AI copies a position and plays it forward. One mutable field
## shared between a state and its clone corrupts the real game, silently and
## long after the fact.

const WONDER_IDS := ["gizah_a", "rhodos_a", "alexandria_a", "babylon_a",
	"ephesos_a", "olympia_a", "halikarnassos_a"]


func run(t) -> void:
	_test_setup(t)
	_test_seating(t)
	_test_pass_direction(t)
	_test_begin_turn(t)
	_test_clone(t)


func _test_setup(t) -> void:
	t.section("game: setup")
	var state := _state(4)
	if state == null:
		t.check(false, "four wonder boards load")
		return

	t.check(state.player_count() == 4, "four boards seat four players")
	t.check(state.age == 1 and state.turn == 1, "the game starts at age 1, turn 1")
	t.check(state.discard_pile.is_empty(), "with an empty discard pile")
	for index in range(4):
		t.check(state.seat_at(index).seat == index,
			"seat %d knows its own index" % index)
		t.check(state.seat_at(index).coins == 3, "seat %d starts on 3 coins" % index)
	t.check(state.seat_at(0).wonder.data != state.seat_at(1).wonder.data,
		"each seat gets its own board")


func _test_seating(t) -> void:
	t.section("game: seating")

	# Seats run clockwise, and the rulebook makes clockwise mean left.
	var state := _state(4)
	if state == null:
		return
	t.check(state.left_of(0) == 1, "the seat clockwise of 0 is on its left")
	t.check(state.right_of(0) == 3, "and the one anticlockwise is on its right")
	t.check(state.left_of(3) == 0, "left wraps round the table")
	t.check(state.right_of(0) == 3, "and right wraps the other way")
	t.check(state.neighbour_of(2, Enums.Neighbour.LEFT) == state.left_of(2),
		"neighbour_of agrees with left_of")
	t.check(state.neighbour_of(2, Enums.Neighbour.RIGHT) == state.right_of(2),
		"and with right_of")

	# The invariants that must hold at every legal table size.
	for count in range(Enums.MIN_PLAYERS, Enums.MAX_PLAYERS + 1):
		var table := _state(count)
		if table == null:
			t.check(false, "a %d player table can be built" % count)
			continue
		for index in range(count):
			t.check(table.left_of(index) != index,
				"%dp: seat %d is not its own left neighbour" % [count, index])
			t.check(table.right_of(index) != index,
				"%dp: seat %d is not its own right neighbour" % [count, index])
			t.check(table.left_of(index) != table.right_of(index),
				"%dp: seat %d has two different neighbours" % [count, index])
			t.check(table.right_of(table.left_of(index)) == index,
				"%dp: left then right returns to seat %d" % [count, index])
			t.check(table.left_of(table.right_of(index)) == index,
				"%dp: right then left returns to seat %d" % [count, index])
			t.check(table.left_of(index) >= 0 and table.left_of(index) < count,
				"%dp: seat %d's left neighbour is a real seat" % [count, index])

	# At three players the two neighbours are everyone else, which is the
	# case where a wrap bug is invisible if you only check one direction.
	var three := _state(3)
	if three != null:
		var others := [three.left_of(0), three.right_of(0)]
		others.sort()
		t.check(others == [1, 2], "at 3 players seat 0 neighbours both others")


func _test_pass_direction(t) -> void:
	t.section("game: hands pass I left, II right, III left")
	var state := _state(3)
	if state == null:
		return

	state.age = 1
	t.check(state.pass_direction() == Enums.Neighbour.LEFT, "Age I passes left")
	state.age = 2
	t.check(state.pass_direction() == Enums.Neighbour.RIGHT, "Age II passes right")
	state.age = 3
	t.check(state.pass_direction() == Enums.Neighbour.LEFT, "Age III passes left")


func _test_begin_turn(t) -> void:
	t.section("game: begin_turn snapshots every treasury")
	var state := _state(5)
	if state == null:
		return

	for index in range(5):
		state.seat_at(index).receive(index * 2)
	for index in range(5):
		t.check(state.seat_at(index).spendable_coins == 3,
			"seat %d has not snapshotted yet" % index)

	state.begin_turn()
	for index in range(5):
		t.check(state.seat_at(index).spendable_coins == 3 + index * 2,
			"seat %d snapshotted its own total" % index)

	# Every seat, or none: a single missed seat is a coin-timing bug for one
	# player only, which is the hardest kind to notice.
	state.seat_at(2).receive(50)
	state.begin_turn()
	t.check(state.seat_at(2).spendable_coins == 57, "the next turn picks it up")
	t.check(state.seat_at(3).spendable_coins == 9, "without disturbing the others")


func _test_clone(t) -> void:
	t.section("game: cloning is total")
	var original := _state(3)
	var lumber := _card("age1/lumber_yard")
	var stockade := _card("age1/stockade")
	if original == null or lumber == null or stockade == null:
		t.check(false, "clone fixtures load")
		return

	original.age = 2
	original.turn = 4
	original.discard_pile.append(lumber)
	original.seat_at(0).build_structure(lumber)
	original.seat_at(1).receive(7)
	original.seat_at(2).add_conflict_token(5)
	original.rng.randi_range(0, 100)

	var copy := original.clone()
	t.check(copy.age == 2 and copy.turn == 4, "age and turn carry over")
	t.check(copy.player_count() == 3, "the table size does")
	t.check(copy.discard_pile.size() == 1, "the discard pile does")
	t.check(copy.seat_at(0).city.size() == 1, "each seat's city does")
	t.check(copy.seat_at(1).coins == 10, "each seat's coins do")
	t.check(copy.seat_at(2).military_score() == 5, "each seat's war record does")
	t.check(copy.seat_at(0).wonder.data == original.seat_at(0).wonder.data,
		"immutable boards are shared")
	t.check(copy.discard_pile[0] == original.discard_pile[0],
		"and so are immutable cards")
	t.check(copy.seat_at(0) != original.seat_at(0),
		"but the seats themselves are new objects")

	# One field at a time. Any of these passing by accident because the
	# fields alias would hide the bug the whole class exists to avoid.
	copy.age = 3
	t.check(original.age == 2, "changing the clone's age leaves the original")

	copy.turn = 6
	t.check(original.turn == 4, "and its turn")

	copy.discard_pile.append(stockade)
	t.check(original.discard_pile.size() == 1, "and its discard pile")

	copy.seat_at(0).build_structure(stockade)
	t.check(original.seat_at(0).city.size() == 1, "and each seat's city")

	copy.seat_at(1).begin_turn()  # the 7 arrived mid-turn; open a budget for it
	copy.seat_at(1).pay(10)
	t.check(original.seat_at(1).coins == 10, "and each seat's treasury")
	t.check(original.seat_at(1).spendable_coins == 3, "and each seat's budget")

	copy.seat_at(2).add_conflict_token(-1)
	t.check(original.seat_at(2).conflict_tokens.size() == 1, "and each war record")

	copy.seat_at(0).hand.append(lumber)
	t.check(original.seat_at(0).hand.is_empty(), "and each hand")

	# The generator has to come too, or a simulated game diverges from the
	# real one the moment either of them draws. The original has already
	# drawn once above, so a clone that restarted from the seed would fail
	# this rather than matching by luck.
	var twin := original.clone()
	t.check(twin.rng.randi_range(0, 1000) == original.rng.randi_range(0, 1000),
		"a clone's generator continues the stream rather than restarting")

	# Capture what the original owes next, then roll a different clone a long
	# way forward. If the generator were shared, that would move the original.
	var expected := original.clone().rng.randi_range(0, 1000)
	var advanced := original.clone()
	for i in range(20):
		advanced.rng.randi_range(0, 1000)
	t.check(original.rng.randi_range(0, 1000) == expected,
		"rolling a clone forward leaves the original's generator where it was")


# --- helpers ---------------------------------------------------------------

func _state(count: int) -> GameState:
	var wonders: Array[WonderData] = []
	for index in range(count):
		var data: WonderData = load("res://Data/Wonders/%s.tres" % WONDER_IDS[index])
		if data == null:
			return null
		wonders.append(data)
	return GameState.create(wonders, SeededRng.new(4242))


func _card(path: String) -> CardData:
	return load("res://Data/Cards/%s.tres" % path)
