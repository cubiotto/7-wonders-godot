class_name SeededRngTest
extends RefCounted

## Determinism is a correctness property here, not a nicety: the AI clones a
## position and rolls it forward, and a bug report is only reducible to a seed
## if the seed really does reproduce the game.
##
## Lives under Tests/Core/ although the class is in Scripts/Utils/, because
## what is being tested is a Core guarantee.


func run(t) -> void:
	_test_reproducible(t)
	_test_clone(t)
	_test_shuffle(t)
	_test_bounds(t)


func _test_reproducible(t) -> void:
	t.section("rng: the same seed gives the same game")

	t.check(_draw(SeededRng.new(12345), 20) == _draw(SeededRng.new(12345), 20),
		"two generators on one seed produce identical sequences")
	t.check(_draw(SeededRng.new(1), 20) != _draw(SeededRng.new(2), 20),
		"different seeds produce different sequences")
	t.check(SeededRng.new(4242).seed_value() == 4242, "the seed is readable back")

	# Nothing in Core may reach the global generator, so a global reseed must
	# not disturb a SeededRng mid-stream.
	var rng := SeededRng.new(99)
	var before := _draw(rng, 5)
	var rng_again := SeededRng.new(99)
	seed(7)
	randi()
	t.check(_draw(rng_again, 5) == before,
		"a global reseed does not affect a SeededRng")


func _test_clone(t) -> void:
	t.section("rng: cloning continues the same stream")

	var rng := SeededRng.new(777)
	_draw(rng, 3)  # advance mid-stream, where seed alone is not enough

	var copy := rng.clone()
	t.check(_draw(copy, 6) == _draw(rng, 6),
		"a clone continues from the same point, not from the seed")

	# The whole reason clone() exists: the AI must be able to roll a
	# hypothetical forward without moving the real game's generator.
	var real := SeededRng.new(31337)
	_draw(real, 2)
	var hypothetical := real.clone()
	_draw(hypothetical, 50)
	var control := SeededRng.new(31337)
	_draw(control, 2)
	t.check(_draw(real, 5) == _draw(control, 5),
		"advancing a clone leaves the original untouched")

	var fresh := SeededRng.new(5).clone()
	t.check(fresh.seed_value() == 5, "a clone keeps the seed as well as the position")


func _test_shuffle(t) -> void:
	t.section("rng: shuffling")

	var first := _range_array(20)
	var second := _range_array(20)
	SeededRng.new(2026).shuffle(first)
	SeededRng.new(2026).shuffle(second)
	t.check(first == second, "the same seed shuffles the same way")

	var third := _range_array(20)
	SeededRng.new(2027).shuffle(third)
	t.check(third != first, "a different seed shuffles differently")

	t.check(first != _range_array(20), "shuffling actually reorders")

	var sorted_back := first.duplicate()
	sorted_back.sort()
	t.check(sorted_back == _range_array(20),
		"a shuffle is a permutation -- nothing lost, nothing duplicated")

	# Fisher-Yates loops from the end down to index 1; the degenerate sizes
	# are exactly where an off-by-one would show up.
	var empty: Array[int] = []
	SeededRng.new(1).shuffle(empty)
	t.check(empty.is_empty(), "shuffling an empty array is safe")
	var single: Array[int] = [42]
	SeededRng.new(1).shuffle(single)
	t.check(single.size() == 1 and single[0] == 42, "shuffling one element is safe")

	# Every position must be reachable, or the deal is biased.
	var seen_first: Dictionary = {}
	for s in range(200):
		var deck := _range_array(4)
		SeededRng.new(s).shuffle(deck)
		seen_first[deck[0]] = true
	t.check(seen_first.size() == 4, "every element can land in the first position")


func _test_bounds(t) -> void:
	t.section("rng: bounds")

	var rng := SeededRng.new(8)
	var low := 99
	var high := -99
	for i in range(3000):
		var value := rng.randi_range(0, 3)
		low = mini(low, value)
		high = maxi(high, value)
	t.check(low == 0 and high == 3, "randi_range includes both ends")
	t.check(SeededRng.new(1).randi_range(5, 5) == 5, "a single-value range works")


# --- helpers ---------------------------------------------------------------

func _draw(rng: SeededRng, count: int) -> Array[int]:
	var values: Array[int] = []
	for i in range(count):
		values.append(rng.randi_range(0, 1000))
	return values


func _range_array(count: int) -> Array[int]:
	var values: Array[int] = []
	for i in range(count):
		values.append(i)
	return values
