class_name SeatSnapshotTest
extends RefCounted

## `SeatSnapshot` -- the Game layer's copy of one seat, which is all a scene
## script is ever handed.
##
## Two things are tested hard. **It agrees with Core**: every number is checked
## against the Core call that owns it, over finished games at every table
## size, so the table cannot show a seat differently from how the rules see
## it. **It is a copy**: changing the state after the snapshot is taken must
## not reach it, because the AI clones and rolls states forward and a view
## holding live state would change under the player's eyes.

const COUNTS: Array[int] = [3, 4, 5, 6, 7]
const SEEDS: Array[int] = [11, 29]


func run(t) -> void:
	_test_a_fresh_seat(t)
	_test_neighbours_come_from_core(t)
	_test_every_seat_in_order(t)
	_test_it_agrees_with_core_after_whole_games(t)
	_test_science_reproduces_the_scorer(t)
	_test_it_is_a_copy(t)
	_test_cards_by_colour(t)
	_test_production(t)


func _test_a_fresh_seat(t) -> void:
	t.section("seat snapshot: a seat at the start of the game")

	var state := UiFixtures.fresh_state(3)
	var snapshot := SeatSnapshot.of(state, 1)

	t.check(snapshot.seat == 1, "it is the seat asked for")
	t.check(snapshot.wonder == state.seat_at(1).wonder.data, "with that seat's board")
	t.check(snapshot.city_name() == snapshot.wonder.city_name, "and that board's city")
	t.check(snapshot.coins == Enums.STARTING_COINS, "starting coins")
	t.check(snapshot.stages_built == 0, "no stages built")
	t.check(snapshot.shields == 0, "no shields")
	t.check(snapshot.card_count() == 0, "no cards")
	t.check(snapshot.conflict_tokens.is_empty(), "no tokens")
	t.check(snapshot.color_counts.size() == Enums.CardColor.size(),
		"a count slot for every colour")
	t.check(_sum(snapshot.color_counts) == 0, "all of them zero")
	t.check(snapshot.science.size() == Enums.ScienceSymbol.size(),
		"a count slot for every symbol")
	t.check(_sum(snapshot.science) == 0 and snapshot.science_wildcards == 0,
		"and no science")
	t.check(snapshot.score != null and snapshot.score.seat == 1
			and snapshot.points() == Scorer.treasury_points(Enums.STARTING_COINS),
		"points so far: only the starting coins' treasury point")
	t.check(SeatSnapshot.new().points() == 0, "a snapshot made by hand has none")


func _test_neighbours_come_from_core(t) -> void:
	t.section("seat snapshot: neighbours are Core's, at every table size")

	var wrong := PackedStringArray()
	for count: int in COUNTS:
		var state := UiFixtures.fresh_state(count)
		for seat in count:
			var snapshot := SeatSnapshot.of(state, seat)
			if snapshot.left_seat != state.left_of(seat):
				wrong.append("%dp seat %d left" % [count, seat])
			if snapshot.right_seat != state.right_of(seat):
				wrong.append("%dp seat %d right" % [count, seat])
	t.check(wrong.is_empty(), "every seat's neighbours match GameState: " + ", ".join(wrong))

	# Pin the direction as well as the agreement. Seating is clockwise, so the
	# left neighbour is the next seat *up* -- if Core ever changed, the table's
	# left and right would swap and this is where it should be noticed.
	var five := SeatSnapshot.of(UiFixtures.fresh_state(5), 0)
	t.check(five.left_seat == 1, "at five players, seat 0's left neighbour is seat 1")
	t.check(five.right_seat == 4, "and its right neighbour is seat 4")


func _test_every_seat_in_order(t) -> void:
	t.section("seat snapshot: of_all is every seat, in seat order")

	var state := UiFixtures.fresh_state(6)
	var all := SeatSnapshot.of_all(state)
	t.check(all.size() == 6, "one snapshot per seat")
	var in_order := true
	for index in all.size():
		in_order = in_order and all[index].seat == index
	t.check(in_order, "in seat order")


func _test_it_agrees_with_core_after_whole_games(t) -> void:
	t.section("seat snapshot: agrees with Core after whole games at every size")

	var games := 0
	var mismatches := PackedStringArray()
	for count: int in COUNTS:
		for seed_value: int in SEEDS:
			var state := UiFixtures.finished_state(count, seed_value)
			if state == null:
				mismatches.append("%dp seed %d did not finish" % [count, seed_value])
				continue
			games += 1
			for seat in count:
				_compare(state, seat, "%dp/%d seat %d" % [count, seed_value, seat], mismatches)
	t.check(games == COUNTS.size() * SEEDS.size(), "every game played to the end")
	t.check(mismatches.is_empty(), "every seat agrees with Core: " + ", ".join(mismatches))


func _test_science_reproduces_the_scorer(t) -> void:
	t.section("seat snapshot: its science counts score what the scorer scores")

	# The snapshot counts symbols itself, and the scorer counts them privately.
	# Two counters can drift -- a new source of symbols added to one and not
	# the other -- so this feeds the snapshot's counts to the scoring formula
	# and demands the scorer's own answer back, for every seat of every game.
	var compared := 0
	var with_symbols := 0
	var wrong := PackedStringArray()
	for count: int in COUNTS:
		for seed_value: int in SEEDS:
			var state := UiFixtures.finished_state(count, seed_value)
			if state == null:
				continue
			for seat in count:
				var snapshot := SeatSnapshot.of(state, seat)
				var from_snapshot := ScienceScorer.score(snapshot.science[0],
					snapshot.science[1], snapshot.science[2], snapshot.science_wildcards)
				var from_scorer := Scorer.score_seat(state, seat).science
				compared += 1
				if _sum(snapshot.science) + snapshot.science_wildcards > 0:
					with_symbols += 1
				if from_snapshot != from_scorer:
					wrong.append("%dp/%d seat %d: %d vs %d" % [
						count, seed_value, seat, from_snapshot, from_scorer])
	t.check(wrong.is_empty(), "the snapshot's counts score the same: " + ", ".join(wrong))
	# Guards against a pass that compared nothing but empty cities.
	t.check(with_symbols >= 10,
		"and that covered real science: %d of %d seats held symbols" % [with_symbols, compared])


func _test_it_is_a_copy(t) -> void:
	t.section("seat snapshot: later changes to the game do not reach it")

	var state := UiFixtures.fresh_state(3)
	var snapshot := SeatSnapshot.of(state, 0)
	var player := state.seat_at(0)

	player.receive(7)
	player.add_conflict_token(5)
	player.city.add(load("res://Data/Cards/age1/lumber_yard.tres"))
	player.wonder.build_next()

	t.check(snapshot.coins == Enums.STARTING_COINS, "coins received afterwards do not show")
	t.check(snapshot.conflict_tokens.is_empty(), "a token won afterwards does not show")
	t.check(snapshot.card_count() == 0, "a card built afterwards does not show")
	t.check(_sum(snapshot.color_counts) == 0, "nor in the colour counts")
	t.check(snapshot.stages_built == 0, "a stage built afterwards does not show")
	t.check(snapshot.points() == Scorer.treasury_points(Enums.STARTING_COINS),
		"nor do the points any of it would score")

	# And the other way round: changing the snapshot must not reach the game.
	snapshot.conflict_tokens.append(-1)
	snapshot.structures.clear()
	var seat_tokens: Array[int] = [5]
	t.check(player.conflict_tokens == seat_tokens,
		"appending to the snapshot's tokens leaves the seat's alone")
	t.check(player.city.size() == 1, "clearing the snapshot's city leaves the seat's alone")


func _test_cards_by_colour(t) -> void:
	t.section("seat snapshot: cards by colour")

	var state := UiFixtures.finished_state(4, 11)
	var snapshot := SeatSnapshot.of(state, 0)
	var every_card_once := 0
	var only_that_colour := true
	for color: int in Enums.CardColor.values():
		var cards := snapshot.structures_of(color)
		every_card_once += cards.size()
		for card: CardData in cards:
			only_that_colour = only_that_colour and card.color == color
	t.check(snapshot.card_count() > 0, "a finished seat has cards to sort")
	t.check(only_that_colour, "each colour's list holds only that colour")
	t.check(every_card_once == snapshot.card_count(), "and between them hold every card once")

	# Build order is kept within a colour, because it is the order a city grew.
	var browns := snapshot.structures_of(Enums.CardColor.BROWN)
	var expected: Array[CardData] = []
	for card: CardData in snapshot.structures:
		if card.color == Enums.CardColor.BROWN:
			expected.append(card)
	t.check(browns == expected, "within a colour, cards stay in build order")


func _test_production(t) -> void:
	t.section("seat snapshot: what the seat makes each turn, from Core's own pool")

	var state := UiFixtures.fresh_state(3)
	var player := state.seat_at(0)
	var fresh := SeatSnapshot.of(state, 0)
	t.check(fresh.production.size() == Enums.ResourceType.size(), "a slot for every resource")
	t.check(_sum(fresh.production) == 1 and fresh.production[player.board_resource()] == 1,
		"a fresh seat makes one unit: its board's own resource")
	t.check(fresh.production_choices.is_empty(), "and nothing either-or")

	player.city.add(load("res://Data/Cards/age1/lumber_yard.tres"))
	player.city.add(load("res://Data/Cards/age1/clay_pit.tres"))
	player.city.add(load("res://Data/Cards/age2/caravansary.tres"))
	var built := SeatSnapshot.of(state, 0)
	t.check(built.production[Enums.ResourceType.WOOD] == fresh.production[Enums.ResourceType.WOOD] + 1,
		"the Lumber Yard adds a Wood")
	var clay_ore := PackedInt32Array([Enums.ResourceType.CLAY, Enums.ResourceType.ORE])
	t.check(built.production_choices.has(clay_ore), "the Clay Pit is one Clay-or-Ore")
	t.check(built.production_choices.size() == 2,
		"and the Caravansary counts too -- the owner may use what neighbours cannot buy")
	t.check(fresh.production_choices.is_empty(), "and the earlier snapshot did not change")

	# Against Core, every seat of finished games.
	var agree := true
	var seats := 0
	for seed_value: int in [3, 11]:
		var finished := UiFixtures.finished_state(4, seed_value)
		for seat in finished.player_count():
			var pool := finished.seat_at(seat).production_own()
			var snapshot := SeatSnapshot.of(finished, seat)
			agree = agree and snapshot.production == pool.fixed \
				and snapshot.production_choices.size() == pool.choices.size()
			seats += 1
	t.check(agree, "matches production_own() for all %d seats of two finished games" % seats)


# --- helpers ------------------------------------------------------------------

func _compare(state: GameState, seat: int, where: String, mismatches: PackedStringArray) -> void:
	var player := state.seat_at(seat)
	var snapshot := SeatSnapshot.of(state, seat)
	if snapshot.coins != player.coins:
		mismatches.append(where + " coins")
	if snapshot.shields != player.shields():
		mismatches.append(where + " shields")
	if snapshot.stages_built != player.wonder.built_count:
		mismatches.append(where + " stages")
	if snapshot.conflict_tokens != player.conflict_tokens:
		mismatches.append(where + " tokens")
	if snapshot.card_count() != player.city.size():
		mismatches.append(where + " card count")
	if _sum(snapshot.color_counts) != player.city.size():
		mismatches.append(where + " colour total")
	for color: int in Enums.CardColor.values():
		if snapshot.color_counts[color] != player.city.count_of_color(color):
			mismatches.append("%s %s" % [where, DisplayNames.color_name(color)])
	# Column by column, so a score filed in the wrong column shows.
	if snapshot.score == null or snapshot.score.describe() != Scorer.score_seat(state, seat).describe():
		mismatches.append(where + " score")


func _sum(values: PackedInt32Array) -> int:
	var total := 0
	for value in values:
		total += value
	return total
