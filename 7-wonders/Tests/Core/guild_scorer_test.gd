class_name GuildScorerTest
extends RefCounted

## The last two scoring columns: commercial (Age III yellow) and guilds
## (purple).
##
## **All ten guilds are covered here**, which is a requirement in CLAUDE.md §7
## rather than thoroughness for its own sake — each one reads a different
## colour or a different scope, and a guild pointed at the wrong colour still
## returns a number.
##
## The shared neighbour fixture below gives every colour a **different** count
## on purpose, so no two of the six neighbour-scope guilds can score the same
## value. A guild reading blue where it should read red would otherwise pass.

const NEIGHBOUR_TOTALS := "brown 3, grey 1, blue 4, yellow 1, red 5, green 6"

## Left neighbour of seat 0 (seat 1) and right neighbour (seat 2).
const LEFT_CITY := ["age1/lumber_yard", "age1/ore_vein", "age1/altar",
	"age1/baths", "age1/stockade", "age1/barracks", "age1/guard_tower",
	"age1/apothecary", "age1/workshop", "age1/scriptorium", "age1/tavern"]
const RIGHT_CITY := ["age1/stone_pit", "age1/loom_1", "age1/theater",
	"age1/well", "age2/walls", "age2/training_ground", "age2/dispensary",
	"age2/library", "age2/school"]


func run(t) -> void:
	_test_the_fixture_is_what_it_claims(t)
	_test_neighbour_guilds(t)
	_test_self_scope_guilds(t)
	_test_commercial_cards(t)
	_test_columns_do_not_cross(t)


## The six guilds below are only meaningful if these counts are right, so the
## fixture is checked before anything is built on it.
func _test_the_fixture_is_what_it_claims(t) -> void:
	t.section("guilds: the shared fixture (%s)" % NEIGHBOUR_TOTALS)
	var state := _table()
	if state == null:
		t.check(false, "the table loads")
		return
	_populate_neighbours(state)

	var expected := {
		Enums.CardColor.BROWN: 3, Enums.CardColor.GREY: 1,
		Enums.CardColor.BLUE: 4, Enums.CardColor.YELLOW: 1,
		Enums.CardColor.RED: 5, Enums.CardColor.GREEN: 6,
	}
	for colour: int in expected:
		var colours: Array[Enums.CardColor] = [colour]
		var found := ScopeCounter.count_colors(state, 0, colours,
			Enums.Scope.NEIGHBOURS)
		t.check(found == int(expected[colour]),
			"colour %d appears %d times next door, expected %d"
				% [colour, found, expected[colour]])


## Six of the ten: 1 VP per card of one colour in both neighbouring cities,
## except the Craftsmens Guild which pays 2.
func _test_neighbour_guilds(t) -> void:
	t.section("guilds: the six that count a colour next door")
	var cases := [
		["age3/workers_guild", 3, "1 VP per brown"],
		["age3/craftsmens_guild", 2, "2 VP per grey"],
		["age3/magistrates_guild", 4, "1 VP per blue"],
		["age3/traders_guild", 1, "1 VP per yellow"],
		["age3/spies_guild", 5, "1 VP per red"],
		["age3/philosophers_guild", 6, "1 VP per green"],
	]
	for case: Array in cases:
		var state := _table()
		if state == null:
			t.check(false, "the table loads")
			return
		_populate_neighbours(state)
		_stock(state, 0, [case[0]])
		var score := Scorer.score_seat(state, 0)
		t.check(score.guilds == int(case[1]),
			"%s scores %d (%s), got %d"
				% [case[0], case[1], case[2], score.guilds])
		t.check(score.commercial == 0,
			"%s is purple, so nothing lands in the commercial column" % case[0])


## The four that do not simply count a neighbour's colours.
func _test_self_scope_guilds(t) -> void:
	t.section("guilds: Shipowners counts its own city, and itself")
	var state := _table()
	if state == null:
		t.check(false, "the table loads")
		return
	_populate_neighbours(state)
	# 2 brown, 1 grey, and the guild itself is the purple one.
	_stock(state, 0, ["age1/lumber_yard", "age1/ore_vein", "age1/loom_1",
		"age3/shipowners_guild"])
	t.check(Scorer.score_seat(state, 0).guilds == 4,
		"2 brown + 1 grey + itself = 4, got %d"
			% Scorer.score_seat(state, 0).guilds)
	# The neighbours are stuffed with brown and grey and none of it counts.
	t.check(Scorer.score_seat(state, 0).guilds != 8,
		"and it does not reach next door")

	t.section("guilds: Builders counts stages in all three cities")
	state = _table()
	if state == null:
		t.check(false, "the table loads")
		return
	state.seat_at(0).wonder.build_next()
	for _i in range(3):
		state.seat_at(1).wonder.build_next()
	for _i in range(2):
		state.seat_at(2).wonder.build_next()
	_stock(state, 0, ["age3/builders_guild"])
	t.check(Scorer.score_seat(state, 0).guilds == 6,
		"1 own + 3 left + 2 right = 6, got %d"
			% Scorer.score_seat(state, 0).guilds)

	t.section("guilds: Decorators scores 7 for a complete wonder, and nothing short of it")
	state = _table()
	if state == null:
		t.check(false, "the table loads")
		return
	_stock(state, 0, ["age3/decorators_guild"])
	# A neighbour's finished wonder is not the owner's.
	for _i in range(3):
		state.seat_at(1).wonder.build_next()
	state.seat_at(0).wonder.build_next()
	state.seat_at(0).wonder.build_next()
	t.check(Scorer.score_seat(state, 0).guilds == 0,
		"two of Giza's three stages, and a finished wonder next door, score 0, got %d"
			% Scorer.score_seat(state, 0).guilds)
	state.seat_at(0).wonder.build_next()
	var decorated := Scorer.score_seat(state, 0)
	t.check(decorated.guilds == 7, "the third stage makes it 7, got %d" % decorated.guilds)
	t.check(decorated.commercial == 0, "in the guilds column only")
	# "All stages" is the board's own count: two on Rhodes Night, four on Giza Night.
	state = _table_of(["rhodos_b", "gizah_b", "alexandria_a"])
	if state == null:
		return
	_stock(state, 0, ["age3/decorators_guild"])
	_stock(state, 1, ["age3/decorators_guild"])
	for _i in range(2):
		state.seat_at(0).wonder.build_next()
	for _i in range(3):
		state.seat_at(1).wonder.build_next()
	t.check(Scorer.score_seat(state, 0).guilds == 7,
		"Rhodes Night is complete at two stages, got %d" % Scorer.score_seat(state, 0).guilds)
	t.check(Scorer.score_seat(state, 1).guilds == 0,
		"and Giza Night is not complete at three, got %d" % Scorer.score_seat(state, 1).guilds)

	t.section("guilds: the Scientists Guild scores as science, not as a guild")
	state = _table()
	if state == null:
		t.check(false, "the table loads")
		return
	_stock(state, 0, ["age1/scriptorium", "age1/apothecary",
		"age3/scientists_guild"])
	var sci := Scorer.score_seat(state, 0)
	# 1 tablet, 1 compass, 1 wildcard: the wildcard becomes a cog for 3 + 7.
	t.check(sci.science == 10, "its wildcard completes the set for 10, got %d"
		% sci.science)
	t.check(sci.guilds == 0,
		"and the guilds column stays empty — counting it twice is the trap")


## The Age III yellow cards. Same effect classes as the guilds, different
## column, and their coin rates were already paid on build.
func _test_commercial_cards(t) -> void:
	t.section("commercial: the Age III yellow cards")

	var state := _table()
	if state == null:
		t.check(false, "the table loads")
		return
	# Haven: 1 VP per brown at home. Neighbours' browns must not count.
	_populate_neighbours(state)
	_stock(state, 0, ["age1/lumber_yard", "age1/ore_vein", "age3/haven"])
	t.check(Scorer.score_seat(state, 0).commercial == 2,
		"the Haven scores 2 for its own browns, got %d"
			% Scorer.score_seat(state, 0).commercial)

	state = _table()
	if state == null:
		return
	# Lighthouse: 1 VP per yellow, counting ITSELF.
	_stock(state, 0, ["age1/tavern", "age1/marketplace", "age3/lighthouse"])
	t.check(Scorer.score_seat(state, 0).commercial == 3,
		"the Lighthouse counts itself: 3, not 2, got %d"
			% Scorer.score_seat(state, 0).commercial)

	state = _table()
	if state == null:
		return
	# Chamber of Commerce: 2 VP per grey. The rulebook's own example — two
	# grey cards, 4 points.
	_stock(state, 0, ["age1/loom_1", "age1/press_1", "age3/chamber_of_commerce"])
	t.check(Scorer.score_seat(state, 0).commercial == 4,
		"two grey cards score 4, got %d"
			% Scorer.score_seat(state, 0).commercial)

	state = _table()
	if state == null:
		return
	# Arena: 1 VP per stage — and it pays 3 COINS per stage, which is the
	# rate that must not be used here.
	for _i in range(3):
		state.seat_at(0).wonder.build_next()
	_stock(state, 0, ["age3/arena"])
	t.check(Scorer.score_seat(state, 0).commercial == 3,
		"three stages score 3 points, not the 9 coins it paid, got %d"
			% Scorer.score_seat(state, 0).commercial)


## Colour is the only thing separating the two columns, so a seat holding one
## of each proves they are told apart.
func _test_columns_do_not_cross(t) -> void:
	t.section("commercial and guilds land in different columns")
	var state := _table()
	if state == null:
		t.check(false, "the table loads")
		return
	_populate_neighbours(state)
	# Chamber of Commerce (yellow, 2 VP per grey AT HOME) beside the
	# Craftsmens Guild (purple, 2 VP per grey NEXT DOOR). Same rate, same
	# colour counted, different scope and different column.
	_stock(state, 0, ["age1/loom_1", "age1/press_1", "age1/glassworks_1",
		"age3/chamber_of_commerce", "age3/craftsmens_guild"])
	var score := Scorer.score_seat(state, 0)
	t.check(score.commercial == 6, "3 grey at home is 6 commercial, got %d"
		% score.commercial)
	t.check(score.guilds == 2, "1 grey next door is 2 guild points, got %d"
		% score.guilds)
	t.check(score.commercial != score.guilds,
		"and the two columns genuinely differ, so a swap would show")


# --- fixtures --------------------------------------------------------------

func _table(count: int = 3) -> GameState:
	return _table_of(["gizah_a", "rhodos_a", "alexandria_a"].slice(0, count))


func _table_of(ids: Array) -> GameState:
	var wonders: Array[WonderData] = []
	for id: String in ids:
		var data: WonderData = load("res://Data/Wonders/%s.tres" % id)
		if data == null:
			return null
		wonders.append(data)
	return GameState.create(wonders, SeededRng.new(7))


func _populate_neighbours(state: GameState) -> void:
	_stock(state, 1, LEFT_CITY)
	_stock(state, 2, RIGHT_CITY)


func _stock(state: GameState, seat: int, paths: Array) -> void:
	for path: String in paths:
		var card: CardData = load("res://Data/Cards/%s.tres" % path)
		if card != null:
			state.seat_at(seat).city.add(card)
