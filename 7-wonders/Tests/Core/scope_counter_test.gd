class_name ScopeCounterTest
extends RefCounted

## Counting cards and stages across the three scopes.
##
## The counts themselves are trivial. What this suite is really defending is
## *which cities got counted*, because every way of getting that wrong still
## returns a plausible number:
##
##   * NEIGHBOURS quietly including the seat itself
##   * only one of the two neighbours being reached
##   * a bigger table letting non-adjacent seats leak in
##
## So every fixture gives the three cities **different** counts. A left-only
## or right-only bug cannot then land on the right total by luck.

const WONDER_IDS := ["gizah_a", "rhodos_a", "alexandria_a", "babylon_b",
	"ephesos_a", "olympia_a", "halikarnassos_a"]

const SELF := Enums.Scope.SELF
const NEIGHBOURS := Enums.Scope.NEIGHBOURS
const BOTH := Enums.Scope.SELF_AND_NEIGHBOURS


func run(t) -> void:
	_test_colors(t)
	_test_only_adjacent_seats(t)
	_test_cards_not_production(t)
	_test_stages(t)


func _test_colors(t) -> void:
	t.section("scope: counting cards by colour")
	var state := _table()
	if state == null:
		t.check(false, "the table loads")
		return

	# Deliberately lopsided: 2 brown for the seat, 3 for its LEFT neighbour,
	# 1 for its RIGHT. Every scope therefore has its own total, and so does
	# each single-sided mistake.
	_build(state, 0, ["age1/lumber_yard", "age1/ore_vein"])
	_build(state, 1, ["age1/lumber_yard", "age1/ore_vein", "age1/clay_pit"])
	_build(state, 2, ["age1/lumber_yard"])

	var brown: Array[Enums.CardColor] = [Enums.CardColor.BROWN]
	t.check(ScopeCounter.count_colors(state, 0, brown, SELF) == 2,
		"SELF counts the seat's own city")
	t.check(ScopeCounter.count_colors(state, 0, brown, NEIGHBOURS) == 4,
		"NEIGHBOURS counts both neighbours — 3 left + 1 right")
	t.check(ScopeCounter.count_colors(state, 0, brown, BOTH) == 6,
		"SELF_AND_NEIGHBOURS counts all three")

	# The mistake worth naming: six of the ten guilds score nothing at all for
	# their owner's own cards, and a NEIGHBOURS that included the seat would
	# still look like a working guild.
	t.check(ScopeCounter.count_colors(state, 0, brown, NEIGHBOURS)
			!= ScopeCounter.count_colors(state, 0, brown, BOTH),
		"and NEIGHBOURS excludes the seat itself")

	# Read from a different seat, so the wrap-around is exercised: seat 2's
	# left is seat 0 and its right is seat 1.
	t.check(ScopeCounter.count_colors(state, 2, brown, NEIGHBOURS) == 5,
		"a seat at the end of the table still reaches both neighbours")

	t.section("scope: several colours at once")
	# The Shipowners Guild shape: brown + grey + purple, own city only.
	_build(state, 0, ["age1/loom_1", "age3/workers_guild"])
	var shipowners: Array[Enums.CardColor] = [Enums.CardColor.BROWN,
		Enums.CardColor.GREY, Enums.CardColor.PURPLE]
	t.check(ScopeCounter.count_colors(state, 0, shipowners, SELF) == 4,
		"colours are summed: 2 brown + 1 grey + 1 purple")

	var red: Array[Enums.CardColor] = [Enums.CardColor.RED]
	t.check(ScopeCounter.count_colors(state, 0, red, BOTH) == 0,
		"a colour nobody has scores nothing")

	var empty: Array[Enums.CardColor] = []
	t.check(ScopeCounter.count_colors(state, 0, empty, BOTH) == 0,
		"and no colours at all scores nothing rather than everything")


## The one that a 3-player table can never catch: with five seats, two of them
## are not adjacent to seat 0 and must not be counted. An implementation that
## looped over every seat would pass all of the tests above.
func _test_only_adjacent_seats(t) -> void:
	t.section("scope: at a bigger table, only the adjacent seats count")
	var state := _table(5)
	if state == null:
		t.check(false, "the 5-player table loads")
		return

	_build(state, 0, ["age1/lumber_yard"])
	_build(state, 1, ["age1/lumber_yard", "age1/ore_vein"])
	_build(state, 4, ["age1/clay_pit"])
	# Seats 2 and 3 sit across the table from seat 0. Loudly stocked, so that
	# counting them would be unmissable.
	_build(state, 2, ["age1/lumber_yard", "age1/ore_vein", "age1/clay_pit",
		"age1/timber_yard"])
	_build(state, 3, ["age1/lumber_yard", "age1/ore_vein", "age1/clay_pit",
		"age1/timber_yard"])

	var brown: Array[Enums.CardColor] = [Enums.CardColor.BROWN]
	t.check(ScopeCounter.count_colors(state, 0, brown, NEIGHBOURS) == 3,
		"5p: seat 0 sees seats 1 and 4 only, not the whole table")
	t.check(ScopeCounter.count_colors(state, 0, brown, BOTH) == 4,
		"5p: and with itself, 4 — not the 12 on the table")


## "Ressources produced by boards are NOT considered as cards (Vineyard,
## Bazar, Guilds, ...)" — the rulebook, verbatim. Every seat here produces a
## raw material from its board and has no brown card at all.
func _test_cards_not_production(t) -> void:
	t.section("scope: board production is not a card")
	var state := _table()
	if state == null:
		t.check(false, "the table loads")
		return

	var produces := 0
	for seat in range(3):
		if Enums.is_raw_material(state.seat_at(seat).board_resource()):
			produces += 1
	t.check(produces >= 1, "at least one board produces a raw material (%d)" % produces)

	var brown: Array[Enums.CardColor] = [Enums.CardColor.BROWN]
	t.check(ScopeCounter.count_colors(state, 0, brown, BOTH) == 0,
		"and none of it counts as a brown card")

	# Nor is a wonder stage a card, whatever it grants.
	state.seat_at(0).wonder.build_next()
	t.check(ScopeCounter.count_colors(state, 0, brown, BOTH) == 0,
		"nor does a built wonder stage count as one")


func _test_stages(t) -> void:
	t.section("scope: counting wonder stages")
	var state := _table()
	if state == null:
		t.check(false, "the table loads")
		return

	t.check(ScopeCounter.count_stages(state, 0, BOTH) == 0,
		"an untouched table has no stages")

	# Again lopsided: 1 for the seat, 3 left, 2 right.
	state.seat_at(0).wonder.build_next()
	for _i in range(3):
		state.seat_at(1).wonder.build_next()
	for _i in range(2):
		state.seat_at(2).wonder.build_next()

	t.check(ScopeCounter.count_stages(state, 0, SELF) == 1, "SELF: 1 stage")
	t.check(ScopeCounter.count_stages(state, 0, NEIGHBOURS) == 5,
		"NEIGHBOURS: 3 left + 2 right")
	t.check(ScopeCounter.count_stages(state, 0, BOTH) == 6,
		"SELF_AND_NEIGHBOURS: the Builders Guild's 6")


func _table(count: int = 3) -> GameState:
	var wonders: Array[WonderData] = []
	for index in range(count):
		var data: WonderData = load("res://Data/Wonders/%s.tres" % WONDER_IDS[index])
		if data == null:
			return null
		wonders.append(data)
	return GameState.create(wonders, SeededRng.new(7))


## Puts cards straight into a city, with no cost and no legality check. This
## is a counting test; how the cards got there is somebody else's suite.
func _build(state: GameState, seat: int, paths: Array) -> void:
	for path: String in paths:
		var card: CardData = load("res://Data/Cards/%s.tres" % path)
		if card != null:
			state.seat_at(seat).city.add(card)
