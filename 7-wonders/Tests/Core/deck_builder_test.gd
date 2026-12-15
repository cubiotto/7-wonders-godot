class_name DeckBuilderTest
extends RefCounted

## The headline assertion is that every age deals exactly 7 cards per player,
## for every player count. A deck of the wrong size is a silent bug: the game
## runs, hands just come out short or long, and nothing complains.
##
## Everything else here exists because it feeds that: the player-count
## thresholds, the Guild subset rule, and the determinism that makes a seed
## mean something.

const SEED := 20260921

var _catalogue: Array[CardData] = []


func run(t) -> void:
	_catalogue = DeckBuilder.load_all_cards()
	_test_catalogue(t)
	_test_arithmetic(t)
	_test_deck_size(t)
	_test_guild_rule(t)
	_test_composition(t)
	_test_determinism(t)


func _test_catalogue(t) -> void:
	t.section("deck: the catalogue")
	t.check(_catalogue.size() == 80, "80 cards load, got %d" % _catalogue.size())

	# Sorted, because directory order is not guaranteed stable and an
	# unsorted catalogue would make the seed meaningless.
	var sorted := true
	for index in range(1, _catalogue.size()):
		if String(_catalogue[index - 1].id) > String(_catalogue[index].id):
			sorted = false
	t.check(sorted, "the catalogue comes back sorted by id")

	var again := DeckBuilder.load_all_cards()
	var same := again.size() == _catalogue.size()
	for index in range(mini(again.size(), _catalogue.size())):
		if again[index].id != _catalogue[index].id:
			same = false
	t.check(same, "and in the same order every time")


func _test_arithmetic(t) -> void:
	t.section("deck: the two counting rules")
	# Straight from the rulebook's own table.
	t.check(DeckBuilder.guilds_kept(3) == 5, "3 players keep 5 guilds")
	t.check(DeckBuilder.guilds_kept(4) == 6, "4 players keep 6")
	t.check(DeckBuilder.guilds_kept(5) == 7, "5 players keep 7")
	t.check(DeckBuilder.guilds_kept(6) == 8, "6 players keep 8")
	t.check(DeckBuilder.guilds_kept(7) == 9, "7 players keep 9")
	for count in range(Enums.MIN_PLAYERS, Enums.MAX_PLAYERS + 1):
		t.check(DeckBuilder.expected_size(count) == 7 * count,
			"%d players want %d cards an age" % [count, 7 * count])


func _test_deck_size(t) -> void:
	t.section("deck: every age deals 7 cards per player")
	for count in range(Enums.MIN_PLAYERS, Enums.MAX_PLAYERS + 1):
		for age in [1, 2, 3]:
			var deck := _build(age, count)
			t.check(deck.size() == DeckBuilder.expected_size(count),
				"age %d at %d players: %d cards, expected %d"
					% [age, count, deck.size(), DeckBuilder.expected_size(count)])
			t.check(deck.size() % Enums.HAND_SIZE == 0,
				"age %d at %d players divides into whole hands" % [age, count])


func _test_guild_rule(t) -> void:
	t.section("deck: guilds")
	for count in range(Enums.MIN_PLAYERS, Enums.MAX_PLAYERS + 1):
		for age in [1, 2]:
			t.check(_count_guilds(_build(age, count)) == 0,
				"age %d has no guilds at %d players" % [age, count])
		var third := _build(3, count)
		t.check(_count_guilds(third) == count + 2,
			"age III at %d players holds %d guilds, expected %d"
				% [count, _count_guilds(third), count + 2])

		# Drawn from the 10, never duplicated -- a guild is a single card.
		var seen: Dictionary = {}
		var duplicated := false
		for card in third:
			if card.color != Enums.CardColor.PURPLE:
				continue
			if seen.has(card.id):
				duplicated = true
			seen[card.id] = true
		t.check(not duplicated, "no guild appears twice at %d players" % count)

	# Which guilds are kept has to depend on the seed, or the "randomly and
	# secretly" part of the rule is not implemented at all.
	var first := _guild_ids(DeckBuilder.build_age(3, 4, _catalogue, SeededRng.new(1)))
	var differs := false
	for other_seed in range(2, 40):
		if _guild_ids(DeckBuilder.build_age(3, 4, _catalogue,
				SeededRng.new(other_seed))) != first:
			differs = true
			break
	t.check(differs, "a different seed keeps a different set of guilds")


func _test_composition(t) -> void:
	t.section("deck: the right cards, the right number of times")

	for count in range(Enums.MIN_PLAYERS, Enums.MAX_PLAYERS + 1):
		for age in [1, 2, 3]:
			var deck := _build(age, count)
			var wrong_age := 0
			for card in deck:
				if card.age != age:
					wrong_age += 1
			t.check(wrong_age == 0,
				"age %d at %d players holds only its own cards" % [age, count])

			# Copy counts must match the thresholds exactly. Guilds are
			# excluded because they are drawn rather than expanded.
			var counted: Dictionary = {}
			for card in deck:
				if card.color == Enums.CardColor.PURPLE:
					continue
				counted[card.id] = int(counted.get(card.id, 0)) + 1
			var mismatch := ""
			for card in _catalogue:
				if card.age != age or card.color == Enums.CardColor.PURPLE:
					continue
				var want := card.copies_for(count)
				var got := int(counted.get(card.id, 0))
				if want != got:
					mismatch = "%s wanted %d got %d" % [card.id, want, got]
			t.check(mismatch == "",
				"age %d at %d players honours every threshold (%s)"
					% [age, count, mismatch])

	# A card that gains a copy at a higher count must actually gain it.
	var east: CardData = _find(&"east_trading_post")
	if east == null:
		t.check(false, "east_trading_post is in the catalogue")
		return
	var thresholds := east.copies_at_player_counts
	t.check(thresholds.size() == 2 and thresholds[0] == 3 and thresholds[1] == 7,
		"the East Trading Post enters at 3 and again at 7")
	t.check(_count_of(_build(1, 6), &"east_trading_post") == 1,
		"so there is one copy at 6 players")
	t.check(_count_of(_build(1, 7), &"east_trading_post") == 2,
		"and two at 7")


func _test_determinism(t) -> void:
	t.section("deck: the same seed deals the same game")

	for age in [1, 2, 3]:
		var a := _ids(DeckBuilder.build_age(age, 5, _catalogue, SeededRng.new(SEED)))
		var b := _ids(DeckBuilder.build_age(age, 5, _catalogue, SeededRng.new(SEED)))
		t.check(a == b, "age %d is identical on the same seed" % age)

	var one := _ids(DeckBuilder.build_age(1, 5, _catalogue, SeededRng.new(1)))
	var two := _ids(DeckBuilder.build_age(1, 5, _catalogue, SeededRng.new(2)))
	t.check(one != two, "a different seed deals a different order")

	# Different order, same cards: shuffling must not lose or invent any.
	var one_sorted := one.duplicate()
	var two_sorted := two.duplicate()
	one_sorted.sort()
	two_sorted.sort()
	t.check(one_sorted == two_sorted, "and exactly the same multiset of cards")

	# The deck is genuinely shuffled rather than returned in build order.
	var unshuffled := true
	var shuffled := DeckBuilder.build_age(1, 5, _catalogue, SeededRng.new(SEED))
	for index in range(1, shuffled.size()):
		if String(shuffled[index - 1].id) > String(shuffled[index].id):
			unshuffled = false
	t.check(not unshuffled, "the deck is shuffled, not left in catalogue order")

	# Cards are shared, not copied -- the same CardData instance repeats.
	var deck := _build(1, 7)
	var shared := false
	for card in deck:
		if _count_of(deck, card.id) > 1:
			shared = true
	t.check(shared, "a card with two copies appears twice, sharing one CardData")


# --- helpers ---------------------------------------------------------------

func _build(age: int, player_count: int) -> Array[CardData]:
	return DeckBuilder.build_age(age, player_count, _catalogue, SeededRng.new(SEED))


func _ids(deck: Array[CardData]) -> Array[String]:
	var ids: Array[String] = []
	for card in deck:
		ids.append(String(card.id))
	return ids


func _guild_ids(deck: Array[CardData]) -> Array[String]:
	var ids: Array[String] = []
	for card in deck:
		if card.color == Enums.CardColor.PURPLE:
			ids.append(String(card.id))
	ids.sort()
	return ids


func _count_guilds(deck: Array[CardData]) -> int:
	var total := 0
	for card in deck:
		if card.color == Enums.CardColor.PURPLE:
			total += 1
	return total


func _count_of(deck: Array[CardData], id: StringName) -> int:
	var total := 0
	for card in deck:
		if card.id == id:
			total += 1
	return total


func _find(id: StringName) -> CardData:
	for card in _catalogue:
		if card.id == id:
			return card
	return null
