class_name ScorerTest
extends RefCounted

## The four plain scoring categories: military, treasury, wonders, civilian.
##
## Science, commercial and guilds arrive in sessions I and J and must read
## zero until then, which is asserted rather than assumed — a category that
## started returning garbage early would otherwise hide inside a total.
##
## The mistakes this suite is built to catch are not arithmetic ones. They are
## the two sources getting crossed: victory points printed on a wonder stage
## landing in the civilian column, or points printed on a blue card landing in
## the wonders column. Both give a right-looking total. So every fixture that
## exercises one of those columns leaves the other empty.

const WONDER_IDS := ["gizah_a", "rhodos_a", "alexandria_a", "babylon_b",
	"ephesos_a", "olympia_a", "halikarnassos_a"]

## Giza A: three stages worth 3, 5 and 7 victory points.
const GIZAH_A_STAGE_POINTS := [3, 5, 7]


func run(t) -> void:
	_test_treasury(t)
	_test_military(t)
	_test_wonders(t)
	_test_civilian(t)
	_test_columns_do_not_cross(t)
	_test_breakdown_and_table(t)


## 1 point per three coins, remainder worth nothing.
func _test_treasury(t) -> void:
	t.section("score: treasury is coins / 3, truncated")
	var cases := [[0, 0], [1, 0], [2, 0], [3, 1], [4, 1], [5, 1], [6, 2],
		[7, 2], [8, 2], [9, 3], [14, 4], [45, 15]]
	for case: Array in cases:
		var coins: int = case[0]
		var expected: int = case[1]
		t.check(Scorer.treasury_points(coins) == expected,
			"%d coins is %d points, got %d"
				% [coins, expected, Scorer.treasury_points(coins)])

	# And through the real path, not just the helper.
	var state := _table()
	if state == null:
		t.check(false, "the table loads")
		return
	state.seat_at(0).coins = 8
	t.check(Scorer.score_seat(state, 0).treasury == 2,
		"8 coins in the treasury scores 2, not 2.67 rounded up")


## The only category that can go negative.
func _test_military(t) -> void:
	t.section("score: military is the sum of the tokens")
	var state := _table()
	if state == null:
		t.check(false, "the table loads")
		return

	t.check(Scorer.score_seat(state, 0).military == 0,
		"a seat that fought nobody scores 0")

	# Two defeats and one Age II victory: -1 -1 +3.
	state.seat_at(0).add_conflict_token(ConflictResolver.DEFEAT_TOKEN)
	state.seat_at(0).add_conflict_token(ConflictResolver.DEFEAT_TOKEN)
	state.seat_at(0).add_conflict_token(3)
	t.check(Scorer.score_seat(state, 0).military == 1,
		"-1 -1 +3 is 1, got %d" % Scorer.score_seat(state, 0).military)

	# A seat that lost all six conflicts and spent every coin. The empty
	# treasury matters: seats start on 3 coins, which is worth a point and
	# would otherwise lift the total back off the floor.
	state.seat_at(1).coins = 0
	for _i in range(6):
		state.seat_at(1).add_conflict_token(ConflictResolver.DEFEAT_TOKEN)
	var loser := Scorer.score_seat(state, 1)
	t.check(loser.military == -6, "six defeats score -6, got %d" % loser.military)
	t.check(loser.total() == -6,
		"and the total goes negative with it — no clamping at zero")


func _test_wonders(t) -> void:
	t.section("score: wonders count built stages only")
	var state := _table()
	if state == null:
		t.check(false, "the table loads")
		return

	t.check(Scorer.score_seat(state, 0).wonders == 0,
		"an unbuilt wonder scores nothing, whatever is printed on the board")

	var running := 0
	for index in range(GIZAH_A_STAGE_POINTS.size()):
		state.seat_at(0).wonder.build_next()
		running += int(GIZAH_A_STAGE_POINTS[index])
		t.check(Scorer.score_seat(state, 0).wonders == running,
			"%d stages built scores %d, got %d"
				% [index + 1, running, Scorer.score_seat(state, 0).wonders])


func _test_civilian(t) -> void:
	t.section("score: civilian is the points on blue cards")
	var state := _table()
	if state == null:
		t.check(false, "the table loads")
		return

	t.check(Scorer.score_seat(state, 0).civilian == 0, "an empty city scores 0")

	# Altar 3 + Pantheon 7 + Palace 8.
	_stock(state, 0, ["age1/altar", "age3/pantheon", "age3/palace"])
	t.check(Scorer.score_seat(state, 0).civilian == 18,
		"3 + 7 + 8 = 18, got %d" % Scorer.score_seat(state, 0).civilian)

	# Cards of every other colour, none of which is civilian.
	_stock(state, 0, ["age1/lumber_yard", "age1/loom_1", "age1/tavern",
		"age1/stockade", "age1/apothecary", "age3/workers_guild"])
	t.check(Scorer.score_seat(state, 0).civilian == 18,
		"and six cards of other colours add nothing")

	# The filter is the COLOUR, not the effect. No card in the real data
	# prints flat victory points outside blue, so the rule is pinned with a
	# card built here: remove the colour test and this is what notices.
	state.seat_at(0).city.add(_fake_scoring_card(&"test_yellow_vp",
		Enums.CardColor.YELLOW, 5))
	t.check(Scorer.score_seat(state, 0).civilian == 18,
		"a yellow card printing 5 VP is not civilian score")


## Crossing the two sources is the mistake that survives a correct total.
func _test_columns_do_not_cross(t) -> void:
	t.section("score: wonder points and card points stay in their columns")
	var state := _table()
	if state == null:
		t.check(false, "the table loads")
		return

	# Stages only, no blue cards.
	for _i in range(3):
		state.seat_at(0).wonder.build_next()
	var staged := Scorer.score_seat(state, 0)
	t.check(staged.wonders == 15, "three Giza stages are 15 points")
	t.check(staged.civilian == 0,
		"and none of it leaks into civilian, which has no cards at all")

	# Blue cards only, no stages.
	_stock(state, 1, ["age1/altar", "age3/pantheon", "age3/palace"])
	var built := Scorer.score_seat(state, 1)
	t.check(built.civilian == 18, "three blue cards are 18 points")
	t.check(built.wonders == 0,
		"and none of it leaks into wonders, which has no stages at all")


func _test_breakdown_and_table(t) -> void:
	t.section("score: the breakdown adds up, and every seat gets one")
	var state := _table()
	if state == null:
		t.check(false, "the table loads")
		return

	state.seat_at(0).coins = 9
	state.seat_at(0).add_conflict_token(5)
	state.seat_at(0).wonder.build_next()
	_stock(state, 0, ["age3/palace"])

	var one := Scorer.score_seat(state, 0)
	t.check(one.seat == 0, "the breakdown knows its seat")
	t.check(one.military == 5 and one.treasury == 3 and one.wonders == 3
			and one.civilian == 8,
		"5 + 3 + 3 + 8 across four columns (%s)" % one.describe())
	t.check(one.total() == 19, "and the total is 19, got %d" % one.total())

	t.check(one.science == 0,
		"science is 0 here because this city holds no green cards")

	# Not yet built. Asserted so that session J landing early cannot hide
	# inside a total that still looks plausible.
	t.check(one.commercial == 0, "commercial is not scored yet")
	t.check(one.guilds == 0, "guilds are not scored yet")

	# Every column, each a different value, so dropping ANY one of the seven
	# from total() changes the answer. Distinct values matter: with two
	# columns equal, swapping them would also go unnoticed.
	var filled := ScoreBreakdown.new(4)
	filled.military = 1
	filled.treasury = 2
	filled.wonders = 4
	filled.civilian = 8
	filled.science = 16
	filled.commercial = 32
	filled.guilds = 64
	t.check(filled.total() == 127,
		"total() adds all seven columns, got %d" % filled.total())
	t.check(filled.describe().find("seat 4") >= 0,
		"and describe() names the seat")

	var all := Scorer.score(state)
	t.check(all.size() == 3, "one breakdown per seat")
	var in_order := true
	for seat in range(3):
		if all[seat].seat != seat:
			in_order = false
	t.check(in_order, "returned in seat order")
	t.check(all[0].total() == one.total(),
		"and score() agrees with score_seat()")


# --- fixtures --------------------------------------------------------------

func _table(count: int = 3) -> GameState:
	var wonders: Array[WonderData] = []
	for index in range(count):
		var data: WonderData = load("res://Data/Wonders/%s.tres" % WONDER_IDS[index])
		if data == null:
			return null
		wonders.append(data)
	return GameState.create(wonders, SeededRng.new(7))


func _stock(state: GameState, seat: int, paths: Array) -> void:
	for path: String in paths:
		var card: CardData = load("res://Data/Cards/%s.tres" % path)
		if card != null:
			state.seat_at(seat).city.add(card)


## A card that does not exist in the real game, printing flat victory points
## in a colour that never does. It exists to test the colour filter, which the
## shipped data cannot exercise.
func _fake_scoring_card(id: StringName, color: Enums.CardColor,
		points: int) -> CardData:
	var effect := VictoryPointEffect.new()
	effect.points = points
	var card := CardData.new()
	card.id = id
	card.title = "Test Card"
	card.age = 3
	card.color = color
	card.cost = CostData.new()
	var effects: Array[CardEffect] = [effect]
	card.effects = effects
	return card
