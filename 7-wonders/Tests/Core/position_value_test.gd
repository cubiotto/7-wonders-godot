class_name PositionValueTest
extends RefCounted

## The AI's judgement, term by term.
##
## Every assertion here is an exact number rather than a comparison wherever
## one is available. That is deliberate: this file is the only thing standing
## between a tuning change and a silent one, and "the value went up" would
## pass just as happily if two terms had swapped places.
##
## The fixture is always the same table, so the baseline is computable by
## hand. Seat 0 is Olympia A, which produces Clay and nothing else; its
## neighbours are Rhodes and Alexandria. An untouched seat therefore holds:
##
##   score      1  (3 starting coins, 1 point per 3)
##   coins      3 x 0.15  = 0.45
##   production 1 unit of Clay x 2.5 = 2.5
##   conflict   0 shields against 0 and 0 -- two draws
##   chains     none
##                                    total 3.95

const BASELINE := 3.95
const EPSILON := 0.0001

const WONDER_IDS := ["olympia_a", "rhodos_a", "alexandria_a"]


func run(t) -> void:
	_test_baseline(t)
	_test_the_score_term(t)
	_test_coins(t)
	_test_production(t)
	_test_conflict(t)
	_test_chains(t)
	_test_coins_fade(t)
	_test_wonder_abilities(t)
	_test_weights_are_the_only_knobs(t)
	_test_no_peeking_at_a_neighbours_hand(t)


func _test_baseline(t) -> void:
	t.section("value: an untouched seat")
	var state := _table()
	if state == null:
		t.check(false, "the table loads")
		return
	var weights := AiWeights.default()

	var value := PositionValue.of(state, 0, weights)
	t.check(_near(value, BASELINE),
		"a fresh seat is worth %f, expected %f" % [value, BASELINE])
	t.check(_near(PositionValue.of(state, 0, weights), value),
		"and asking twice gives the same answer")
	t.check(_near(PositionValue.of(state.clone(), 0, weights), value),
		"as does asking a clone -- the AI plans on clones")


func _test_the_score_term(t) -> void:
	t.section("value: the real score counts, at its real size")
	var state := _table()
	if state == null:
		return
	var weights := AiWeights.default()
	# The Pantheon is 7 points and nothing else -- no production, no shields,
	# and it opens no chain of its own.
	_stock(state, 0, ["age3/pantheon"])
	var value := PositionValue.of(state, 0, weights)
	t.check(_near(value, BASELINE + 7.0),
		"7 victory points are worth 7, got %f over baseline" % (value - BASELINE))

	weights.victory_point = 2.0
	# Doubling the weight doubles the whole score column, which is 1 + 7 = 8.
	t.check(_near(PositionValue.of(state, 0, weights), value + 8.0),
		"and the weight scales the column, not just the new card")


func _test_coins(t) -> void:
	t.section("value: coins are worth more than the points they score")
	var weights := AiWeights.default()

	# 3 coins and 4 coins both score 1 treasury point. Anything the extra coin
	# is worth here comes from the coin term and from nowhere else -- which is
	# the whole reason the term exists.
	var state := _table()
	if state == null:
		return
	state.seat_at(0).coins = 4
	var value := PositionValue.of(state, 0, weights)
	t.check(_near(value, BASELINE + 0.15),
		"a coin that scores nothing is still worth 0.15, got %f"
			% (value - BASELINE))

	# Three more coins cross the boundary: one point, plus flexibility.
	state = _table()
	state.seat_at(0).coins = 6
	value = PositionValue.of(state, 0, weights)
	t.check(_near(value, BASELINE + 1.0 + 0.45),
		"six coins are a point and change, got %f over baseline"
			% (value - BASELINE))

	weights.coin = 0.0
	state = _table()
	state.seat_at(0).coins = 4
	t.check(_near(PositionValue.of(state, 0, weights), BASELINE - 0.45),
		"and with the weight at zero the fourth coin is worth nothing extra")


func _test_production(t) -> void:
	t.section("value: production, which the scorer cannot see at all")
	var weights := AiWeights.default()

	# A Clay Pool makes Clay, which this board already makes. Worth having,
	# worth less than the first one.
	var deep := _table()
	if deep == null:
		return
	_stock(deep, 0, ["age1/clay_pool"])
	var deep_value := PositionValue.of(deep, 0, weights)
	t.check(_near(deep_value, BASELINE + 0.35 * 2.5),
		"a second Clay is worth 0.875, got %f" % (deep_value - BASELINE))

	# A Stone Pit makes something the board does not.
	var wide := _table()
	_stock(wide, 0, ["age1/stone_pit"])
	var wide_value := PositionValue.of(wide, 0, weights)
	t.check(_near(wide_value, BASELINE + 2.5),
		"a first Stone is worth 2.5, got %f" % (wide_value - BASELINE))
	t.check(wide_value > deep_value,
		"so breadth beats depth, %f against %f" % [wide_value, deep_value])
	t.check(_near(PositionValue.of(deep, 0, weights), deep_value),
		"and neither city changed by being asked")

	# Both cards score zero victory points. If the scorer were carrying this,
	# both of the numbers above would be the baseline.
	t.check(Scorer.score_seat(wide, 0).total() == Scorer.score_seat(_table(), 0).total(),
		"a brown card scores nothing -- the value above is the production term")

	t.section("value: a card that produces a choice counts as a fresh unit")
	var choice := _table()
	_stock(choice, 0, ["age2/caravansary"])
	# The Caravansery is one choice of raw material (2.5) and it opens the
	# chain to the Lighthouse (0.8).
	t.check(_near(PositionValue.of(choice, 0, weights), BASELINE + 3.3),
		"the Caravansery is worth 3.3 over baseline, got %f"
			% (PositionValue.of(choice, 0, weights) - BASELINE))
	weights.chain = 0.0
	t.check(_near(PositionValue.of(choice, 0, weights), BASELINE + 2.5),
		"of which 2.5 is the production once the chain is not counted")


func _test_conflict(t) -> void:
	t.section("value: the war that has not happened yet")
	var weights := AiWeights.default()

	var state := _table()
	if state == null:
		return
	# A Stockade is one shield and nothing else: no points, no production.
	_stock(state, 0, ["age1/stockade"])
	var age_one := PositionValue.of(state, 0, weights)
	t.check(_near(age_one, BASELINE + 2.0 * 1.0 * 0.6),
		"beating both neighbours in Age I is worth 1.2, got %f"
			% (age_one - BASELINE))

	# The same shield in Age III is worth five times as much, because the
	# token is. An evaluation blind to the age would call these equal. Measured
	# against an untouched seat in the same age, because the coins' share of
	# the value fades with the turns left (see _test_coins_fade).
	state.age = 3
	var bare_three := _table()
	bare_three.age = 3
	var base_three := PositionValue.of(bare_three, 0, weights)
	var age_three := PositionValue.of(state, 0, weights)
	t.check(_near(age_three, base_three + 2.0 * 5.0 * 0.6),
		"and in Age III it is worth 6.0, got %f" % (age_three - base_three))
	t.check(age_three > age_one, "so a shield is worth more later than earlier")

	# Losing counts too, and it is counted per side.
	var losing := _table()
	_stock(losing, 1, ["age1/stockade"])
	_stock(losing, 2, ["age1/stockade"])
	var losing_value := PositionValue.of(losing, 0, weights)
	t.check(_near(losing_value, BASELINE - 2.0 * 0.6),
		"two defeats are worth -1.2, got %f" % (losing_value - BASELINE))

	# One of each: a seat can be winning on one side and losing on the other,
	# which is the rulebook's own example and not an edge case.
	var split := _table()
	_stock(split, 0, ["age1/stockade"])
	_stock(split, 1, ["age1/stockade", "age1/guard_tower"])
	# Seat 0 has 1 shield, its left neighbour has 2 and its right has none:
	# one defeat, one victory, and in Age I those are -1 and +1.
	t.check(_near(PositionValue.of(split, 0, weights), BASELINE),
		"a win on one side and a defeat on the other net to zero in Age I, got %f"
			% (PositionValue.of(split, 0, weights) - BASELINE))


func _test_chains(t) -> void:
	t.section("value: a chain opened is a card that will be free")
	var weights := AiWeights.default()

	var state := _table()
	if state == null:
		return
	# The Altar is 3 points and chains to the Pantheon.
	_stock(state, 0, ["age1/altar"])
	t.check(_near(PositionValue.of(state, 0, weights), BASELINE + 3.0 + 0.8),
		"the Altar is 3 points and an open chain, got %f"
			% (PositionValue.of(state, 0, weights) - BASELINE))

	# The Theater opens a second chain (to the Gardens); the Pantheon spends
	# the Altar's. Still one open chain, not two -- a chain already used is
	# not an opportunity.
	_stock(state, 0, ["age1/theater", "age3/pantheon"])
	t.check(_near(PositionValue.of(state, 0, weights), BASELINE + 13.0 + 0.8),
		"after the Pantheon it is 13 points and still one open chain, got %f"
			% (PositionValue.of(state, 0, weights) - BASELINE))

	# And once the end of both lines is built, nothing is open.
	_stock(state, 0, ["age3/gardens"])
	t.check(_near(PositionValue.of(state, 0, weights), BASELINE + 18.0),
		"with the Gardens built no chain is left, got %f"
			% (PositionValue.of(state, 0, weights) - BASELINE))


## A coin's flexibility is only worth the turns left to spend it in (backlog
## A1). Its points are the scorer's and never fade; only the extra weight does.
func _test_coins_fade(t) -> void:
	t.section("value: a coin's flexibility fades with the turns left")
	var state := _table()
	if state == null:
		return
	var weights := AiWeights.default()
	t.check(_near(_term(state, "coin"), 3.0 * 0.15),
		"on the first turn three coins carry their full 0.45, got %f" % _term(state, "coin"))
	state.age = 2
	t.check(_near(_term(state, "coin"), 3.0 * 0.15 * 11.0 / 17.0),
		"at the start of Age II, 11 turns of 17 are left, got %f" % _term(state, "coin"))
	state.age = 3
	state.turn = Enums.TURNS_PER_AGE
	t.check(_near(_term(state, "coin"), 0.0),
		"and on the last turn nothing is left, got %f" % _term(state, "coin"))
	state.seat_at(0).coins = 9
	t.check(_near(PositionValue.of(state, 0, weights), float(Scorer.score_seat(state, 0).total()) + 2.5),
		"while the coins still score their points: 9 coins are 3, got %f"
			% PositionValue.of(state, 0, weights))


## A wonder stage whose reward is an ability is worth what it will still pay
## out, counted from the calendar (backlog A1). Each number is the term
## alone: the value with its weight on, less the value with it off.
func _test_wonder_abilities(t) -> void:
	t.section("value: a wonder ability is worth what it will still grant")

	# Olympia Day's second stage: the first card of each colour free, about
	# one free card for this age and each after it.
	var day := _table()
	if day == null:
		return
	day.seat_at(0).build_wonder_stage()
	t.check(_near(_term(day, "free_build"), 0.0), "a points stage grants no free build")
	day.seat_at(0).build_wonder_stage()
	t.check(_near(_term(day, "free_build"), 3.0 * 1.5),
		"Olympia Day's free colours in Age I: three ages of them, got %f" % _term(day, "free_build"))
	day.age = 3
	t.check(_near(_term(day, "free_build"), 1.0 * 1.5),
		"and in Age III, one, got %f" % _term(day, "free_build"))

	# Olympia Night: the first turn's card free from stage 1, the last turn's
	# from stage 2. A first turn is never still ahead in the age it is built.
	var night := _table_of(["olympia_b", "rhodos_a", "alexandria_a"])
	night.seat_at(0).build_wonder_stage()
	t.check(_near(_term(night, "free_build"), 2.0 * 1.5),
		"Olympia Night's first turns, in Age I: the two later ages, got %f" % _term(night, "free_build"))
	night.seat_at(0).build_wonder_stage()
	t.check(_near(_term(night, "free_build"), (2.0 + 3.0) * 1.5),
		"with its last turns too: this age's still ahead, got %f" % _term(night, "free_build"))
	night.age = 3
	night.turn = Enums.TURNS_PER_AGE - 1
	t.check(_near(_term(night, "free_build"), 1.0 * 1.5),
		"in Age III on turn 5, only the last turn is left, got %f" % _term(night, "free_build"))
	night.turn = Enums.TURNS_PER_AGE
	t.check(_near(_term(night, "free_build"), 0.0),
		"and on turn 6 nothing, got %f" % _term(night, "free_build"))

	# Halicarnassus Night digs on every stage, once each.
	var dig := _table_of(["halikarnassos_b", "rhodos_a", "alexandria_a"])
	dig.seat_at(0).build_wonder_stage()
	dig.seat_at(0).build_wonder_stage()
	t.check(_near(_term(dig, "free_build"), 2.0 * 1.5),
		"two dig stages are two free cards, got %f" % _term(dig, "free_build"))

	# Babylon Night's first stage: a seventh card played at the end of this
	# age and every age after.
	var babylon := _table_of(["babylon_b", "rhodos_a", "alexandria_a"])
	babylon.seat_at(0).build_wonder_stage()
	t.check(_near(_term(babylon, "extra_turn"), 3.0 * 2.5),
		"Babylon Night's seventh cards in Age I: three, got %f" % _term(babylon, "extra_turn"))
	babylon.age = 3
	t.check(_near(_term(babylon, "extra_turn"), 1.0 * 2.5),
		"and in Age III, one, got %f" % _term(babylon, "extra_turn"))
	t.check(_near(_term(babylon, "free_build"), 0.0), "and no free builds")


## Nothing is valued outside the weights. A term with a hard-coded multiplier
## somewhere would survive every test above and fail this one.
func _test_weights_are_the_only_knobs(t) -> void:
	t.section("value: every term goes through a weight")
	var state := _table()
	if state == null:
		return
	_stock(state, 0, ["age1/altar", "age1/stockade", "age1/stone_pit",
		"age3/pantheon"])
	state.seat_at(0).coins = 11
	# Olympia Day's first two stages: 3 points and an ability, so the ability
	# weights have something to switch off too.
	state.seat_at(0).build_wonder_stage()
	state.seat_at(0).build_wonder_stage()

	var silent := AiWeights.new()
	silent.victory_point = 0.0
	silent.coin = 0.0
	silent.production = 0.0
	silent.shield = 0.0
	silent.chain = 0.0
	silent.free_build = 0.0
	silent.extra_turn = 0.0
	t.check(_near(PositionValue.of(state, 0, silent), 0.0),
		"a rich position with every weight at zero is worth exactly nothing, got %f"
			% PositionValue.of(state, 0, silent))

	var score_only := AiWeights.new()
	score_only.coin = 0.0
	score_only.production = 0.0
	score_only.shield = 0.0
	score_only.chain = 0.0
	score_only.free_build = 0.0
	score_only.extra_turn = 0.0
	var expected := float(Scorer.score_seat(state, 0).total())
	t.check(_near(PositionValue.of(state, 0, score_only), expected),
		"and with only the score weight left it is the score, %f against %f"
			% [PositionValue.of(state, 0, score_only), expected])


## The rule from docs/13: the AI reads public state plus its own hand. It may
## not read what a neighbour is holding right now, and `GameState` cannot stop
## it -- every hand is in there. So the test does.
func _test_no_peeking_at_a_neighbours_hand(t) -> void:
	t.section("value: a neighbour's hand is invisible")
	var state := _table()
	if state == null:
		return
	# The Workers Guild scores off the brown cards in both neighbouring
	# cities, so this seat has every reason to care what is over there.
	_stock(state, 0, ["age1/altar", "age1/stone_pit", "age3/workers_guild"])
	var weights := AiWeights.default()
	var before := PositionValue.of(state, 0, weights)

	state.seat_at(1).hand = [_card("age3/palace"), _card("age3/pantheon")] as Array[CardData]
	state.seat_at(2).hand = [_card("age1/tavern")] as Array[CardData]
	t.check(_near(PositionValue.of(state, 0, weights), before),
		"filling both neighbours' hands changes nothing, %f against %f"
			% [PositionValue.of(state, 0, weights), before])

	# Their cities are a different matter -- those are face up on the table.
	# The same card that was invisible in a hand counts once it is built.
	_stock(state, 1, ["age1/lumber_yard"])
	t.check(PositionValue.of(state, 0, weights) > before,
		"while a brown card built next door raises the Workers Guild, %f against %f"
			% [PositionValue.of(state, 0, weights), before])


# --- helpers ---------------------------------------------------------------

func _near(a: float, b: float) -> bool:
	return absf(a - b) < EPSILON


## One term of the value on its own: the value with the weight named, less
## the value with that weight at zero.
func _term(state: GameState, weight: String) -> float:
	var off := AiWeights.default()
	off.set(weight, 0.0)
	return PositionValue.of(state, 0, AiWeights.default()) - PositionValue.of(state, 0, off)


func _table() -> GameState:
	return _table_of(WONDER_IDS)


func _table_of(ids: Array) -> GameState:
	var wonders: Array[WonderData] = []
	for id: String in ids:
		var data: WonderData = load("res://Data/Wonders/%s.tres" % id)
		if data == null:
			return null
		wonders.append(data)
	return GameState.create(wonders, SeededRng.new(4))


func _card(path: String) -> CardData:
	return load("res://Data/Cards/%s.tres" % path)


## Puts cards straight into a city, past the rules. These tests are about what
## a position is worth, not about how it was reached.
func _stock(state: GameState, seat: int, paths: Array) -> void:
	for path: String in paths:
		var card := _card(path)
		if card != null:
			state.seat_at(seat).city.add(card)
