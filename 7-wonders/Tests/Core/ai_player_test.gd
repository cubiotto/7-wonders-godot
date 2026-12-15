class_name AiPlayerTest
extends RefCounted

## The chooser: does it pick the move its evaluation says is best, and does it
## do so without disturbing anything?
##
## What is *not* asserted here is that the choices are good. "Good" is session
## Q's job, and it is measured by playing games rather than by reading moves.
## What this suite pins is the machinery: the best move wins, ties break the
## same way every time, the real position is never touched, and a neighbour's
## hand is invisible.
##
## The table is the same one `position_value_test.gd` uses, so the numbers
## quoted in comments below line up with the baseline worked out there: seat 0
## is Olympia A, which makes Clay and nothing else.

const WONDER_IDS := ["olympia_a", "rhodos_a", "alexandria_a"]

const BUILD := Enums.ActionType.BUILD_STRUCTURE
const WONDER := Enums.ActionType.BUILD_WONDER_STAGE
const DISCARD := Enums.ActionType.DISCARD_FOR_COINS


func run(t) -> void:
	_test_it_picks_the_best_move(t)
	_test_it_counts_what_a_move_costs(t)
	_test_it_counts_what_a_move_earns(t)
	_test_ties_go_to_the_earlier_move(t)
	_test_the_real_position_is_untouched(t)
	_test_no_peeking_at_a_neighbours_hand(t)
	_test_it_spends_olympias_waiver(t)
	_test_the_hypothetical_is_a_faithful_position(t)
	_test_difficulty_slips(t)
	_test_the_slip_uses_its_own_generator(t)
	_test_it_digs_through_the_discard_pile(t)
	_test_it_plays_a_seventh_card(t)
	_test_it_builds_a_wonder_ability(t)
	_test_it_plays_a_whole_game(t)


func _test_it_picks_the_best_move(t) -> void:
	t.section("chooser: the best move, not the first legal one")
	var state := _table()
	if state == null:
		t.check(false, "the table loads")
		return
	# The Altar is 3 points and opens a chain; the Clay Pool is a second Clay
	# on a board that already makes Clay; both beat selling. The Altar is
	# second in hand, so picking it is not an accident of ordering.
	_give(state, 0, ["age1/clay_pool", "age1/altar"])
	state.begin_turn()

	var move := AiPlayer.new(AiWeights.default()).choose(state, 0)
	t.check(move != null, "a move comes back")
	if move == null:
		return
	t.check(move.card.id == &"altar",
		"it builds the Altar, not the Clay Pool -- got %s" % move.card.id)
	t.check(move.action == BUILD, "and builds it rather than selling it")
	t.check(MoveValidator.new(state, 0).check(move.card, move.action).is_legal(),
		"and the move it returned is legal")

	t.section("chooser: it will discard when discarding is the best there is")
	state = _table()
	# One card, far out of reach, and no wonder stage affordable either.
	_give(state, 0, ["age3/palace"])
	state.begin_turn()
	var forced := AiPlayer.new(AiWeights.default()).choose(state, 0)
	t.check(forced != null and forced.action == DISCARD,
		"the Palace is sold for coins")


## The hypothetical has to charge for what it builds. An evaluation run on a
## position where the card is up and the coins are still in the treasury makes
## every expensive card look free.
func _test_it_counts_what_a_move_costs(t) -> void:
	t.section("chooser: a move is valued after it has been paid for")
	var state := _table()
	if state == null:
		return
	# Two cards that add exactly the same production: the Mine offers a choice
	# of Ore or Stone, the Ore Vein gives Ore outright. The difference is that
	# the Mine costs a coin -- and that coin is this seat's third, so losing it
	# also loses a treasury point.
	_give(state, 0, ["age1/mine", "age1/ore_vein"])
	state.begin_turn()

	var move := AiPlayer.new(AiWeights.default()).choose(state, 0)
	t.check(move != null and move.card.id == &"ore_vein",
		"the free one wins although the paid one comes first -- got %s"
			% (move.card.id if move != null else &"nothing"))
	t.check(move != null and move.is_free(), "and it really is free")


## And credit what it earns, or every card that pays coins looks worthless.
func _test_it_counts_what_a_move_earns(t) -> void:
	t.section("chooser: a move is valued after it has been paid out")
	var state := _table()
	if state == null:
		return
	# The Tavern is free and hands over 5 coins. The Clay Pool is free and
	# adds a second Clay to a board that already makes Clay. Without the
	# Tavern's coins the Clay Pool is the better of the two.
	_give(state, 0, ["age1/clay_pool", "age1/tavern"])
	state.begin_turn()

	var move := AiPlayer.new(AiWeights.default()).choose(state, 0)
	t.check(move != null and move.card.id == &"tavern",
		"five coins beat a duplicate resource -- got %s"
			% (move.card.id if move != null else &"nothing"))
	t.check(move != null and move.action == BUILD,
		"and the Tavern is built, not sold")


## Ties are broken by move order and by nothing else, so the same position
## gives the same answer on every machine and every run.
func _test_ties_go_to_the_earlier_move(t) -> void:
	t.section("chooser: an exact tie goes to the earlier move")
	var weights := AiWeights.default()

	# Two free brown cards, each adding one unit of a resource this board does
	# not make. Same points, same production, same everything.
	var first := _table()
	if first == null:
		return
	_give(first, 0, ["age1/ore_vein", "age1/stone_pit"])
	first.begin_turn()
	var a := AiPlayer.new(weights).choose(first, 0)
	t.check(a != null and a.card.id == &"ore_vein",
		"the Ore Vein comes first in hand, so it wins -- got %s"
			% (a.card.id if a != null else &"nothing"))

	# The same two cards the other way round. If anything but hand order were
	# deciding this, one of these two assertions would fail.
	var second := _table()
	_give(second, 0, ["age1/stone_pit", "age1/ore_vein"])
	second.begin_turn()
	var b := AiPlayer.new(weights).choose(second, 0)
	t.check(b != null and b.card.id == &"stone_pit",
		"and reversing the hand reverses the answer -- got %s"
			% (b.card.id if b != null else &"nothing"))

	t.check(AiPlayer.new(weights).choose(first, 0).card.id == a.card.id,
		"asking again gives the same answer")


## Every candidate is tried on a clone. If one were tried on the real state,
## the AI would leave a trail of half-played turns behind it.
func _test_the_real_position_is_untouched(t) -> void:
	t.section("chooser: thinking changes nothing")
	var state := _table()
	if state == null:
		return
	_give(state, 0, ["age1/altar", "age1/ore_vein", "age3/palace"])
	_give(state, 1, ["age1/baths"])
	state.begin_turn()

	var before_city := state.seat_at(0).city.size()
	var before_coins := state.seat_at(0).coins
	var before_hand := state.seat_at(0).hand.size()
	var before_pile := state.discard_pile.size()
	var before_neighbour := state.seat_at(1).coins

	var _move := AiPlayer.new(AiWeights.default()).choose(state, 0)

	t.check(state.seat_at(0).city.size() == before_city, "no city was built")
	t.check(state.seat_at(0).coins == before_coins, "no coins moved")
	t.check(state.seat_at(0).hand.size() == before_hand, "the hand is intact")
	t.check(state.discard_pile.size() == before_pile, "the pile is intact")
	t.check(state.seat_at(1).coins == before_neighbour,
		"and the neighbour is untouched too")


func _test_no_peeking_at_a_neighbours_hand(t) -> void:
	t.section("chooser: a neighbour's hand is invisible")
	var state := _table()
	if state == null:
		return
	_give(state, 0, ["age1/altar", "age1/ore_vein"])
	state.begin_turn()
	var before := AiPlayer.new(AiWeights.default()).choose(state, 0)

	# Whatever the neighbours are holding, this seat cannot see it and must
	# not act on it.
	_give(state, 1, ["age3/palace", "age3/pantheon"])
	_give(state, 2, ["age1/tavern"])
	var after := AiPlayer.new(AiWeights.default()).choose(state, 0)
	t.check(before != null and after != null
			and before.card.id == after.card.id
			and before.action == after.action,
		"filling both neighbours' hands changes nothing")


func _test_it_spends_olympias_waiver(t) -> void:
	t.section("chooser: it takes a free build when that is the best move")
	var state := _table()
	if state == null:
		return
	# Olympia A's stage 2 builds the first card of each colour free, and the
	# city holds no blue card yet.
	state.seat_at(0).wonder.build_next()
	state.seat_at(0).wonder.build_next()
	# The Pantheon is 7 points and unbuyable here. Free-building it is worth
	# far more than the 3 coins selling it would bring.
	_give(state, 0, ["age3/pantheon"])
	state.begin_turn()

	var move := AiPlayer.new(AiWeights.default()).choose(state, 0)
	t.check(move != null and move.uses_free_build,
		"the waiver pays for the Pantheon")
	t.check(move != null and move.action == BUILD and move.card.id == &"pantheon",
		"which is built rather than sold")
	t.check(move != null and move.is_free(), "and costs nothing")


## `_play_out()` is reached directly here rather than through `choose()`.
##
## It is private, and the evaluation deliberately cannot see all of what it
## does -- an unspent free build, for instance, is worth nothing to
## `PositionValue` today. That makes parts of it unobservable from the
## outside, and unobservable is exactly where a wrong hypothetical would sit
## and wait: the day the evaluation learns to value a waiver, an AI that never
## spent one in its hypotheticals would count the same ability twice.
##
## So the invariant asserted here is faithfulness, not value. A position the
## AI reasons about must be a position the rules could have produced.
func _test_the_hypothetical_is_a_faithful_position(t) -> void:
	t.section("chooser: a hypothetical is a position that could really exist")
	var state := _table()
	if state == null:
		return
	# Seat 1 makes Ore, so the Barracks can be bought for 2 of seat 0's coins.
	_give(state, 0, ["age1/barracks"])
	state.begin_turn()
	var paid := MoveValidator.new(state, 0).check(_card("age1/barracks"), BUILD)
	t.check(paid.is_legal() and paid.plan.total_coins() == 2,
		"the Barracks costs 2 coins to buy")

	var after := state.clone()
	AiPlayer._play_out(after, 0, paid)
	t.check(after.seat_at(0).city.has_structure(&"barracks"),
		"the card is in the city")
	t.check(after.seat_at(0).hand.is_empty(), "and out of the hand")
	t.check(after.seat_at(0).coins == Enums.STARTING_COINS - 2,
		"the coins left the treasury, %d remain" % after.seat_at(0).coins)
	t.check(after.seat_at(1).coins == Enums.STARTING_COINS + 2,
		"and arrived next door, where the Ore came from")

	t.section("chooser: a hypothetical spends what the move spends")
	state = _table()
	state.seat_at(0).wonder.build_next()
	state.seat_at(0).wonder.build_next()
	_give(state, 0, ["age3/pantheon"])
	state.begin_turn()
	var waived := MoveValidator.new(state, 0).check(_card("age3/pantheon"), BUILD)
	t.check(waived.is_legal() and waived.uses_free_build,
		"the free build is available")

	var spent := state.clone()
	AiPlayer._play_out(spent, 0, waived)
	t.check(spent.seat_at(0).city.has_structure(&"pantheon"),
		"the Pantheon is up")
	t.check(spent.seat_at(0).coins == Enums.STARTING_COINS,
		"it cost nothing")
	t.check(not MoveValidator.new(spent, 0).waives(_card("age3/palace")),
		"and blue is no longer the first colour -- a position holding both would not be a real one")

	t.section("chooser: a discarded card goes where discarded cards go")
	state = _table()
	_give(state, 0, ["age3/palace"])
	state.begin_turn()
	var sold := MoveValidator.new(state, 0).check(_card("age3/palace"), DISCARD)
	var dumped := state.clone()
	AiPlayer._play_out(dumped, 0, sold)
	t.check(dumped.discard_pile.size() == 1,
		"the card is in the discard pile")
	t.check(dumped.seat_at(0).coins == Enums.STARTING_COINS + Enums.DISCARD_COIN_REWARD,
		"and paid its 3 coins, %d held" % dumped.seat_at(0).coins)


## Easy, Medium and Hard share one evaluation and differ only in how often
## they fail to take the move they judged best.
func _test_difficulty_slips(t) -> void:
	t.section("difficulty: Hard always takes its best move")
	var state := _table()
	if state == null:
		return
	# Four cards, so a slip has somewhere to go.
	_give(state, 0, ["age1/clay_pool", "age1/altar", "age1/stone_pit",
		"age1/tavern"])
	state.begin_turn()

	var hard := AiPlayer.new(AiWeights.default(), AiPlayer.Difficulty.HARD,
		SeededRng.new(5))
	var best := AiPlayer.new(AiWeights.default()).choose(state, 0)
	var strayed := 0
	for _attempt in range(100):
		if hard.choose(state, 0).card.id != best.card.id:
			strayed += 1
	t.check(strayed == 0, "100 choices, %d of them not the best" % strayed)

	t.section("difficulty: Easy slips about a third of the time, Medium less")
	var easy_slips := _count_slips(state, AiPlayer.Difficulty.EASY, best)
	var medium_slips := _count_slips(state, AiPlayer.Difficulty.MEDIUM, best)
	t.check(easy_slips > 0 and easy_slips < 200,
		"Easy slipped %d times in 200, which is neither never nor always"
			% easy_slips)
	t.check(easy_slips >= 40 and easy_slips <= 110,
		"and %d is in the region of the 35%% it is meant to be" % easy_slips)
	t.check(medium_slips >= 5 and medium_slips <= 40,
		"Medium slipped %d times, in the region of 10%%" % medium_slips)
	t.check(medium_slips < easy_slips,
		"and Medium slips less than Easy, %d against %d"
			% [medium_slips, easy_slips])

	t.section("difficulty: a slip is still a legal move")
	var easy := AiPlayer.new(AiWeights.default(), AiPlayer.Difficulty.EASY,
		SeededRng.new(3))
	var validator := MoveValidator.new(state, 0)
	var illegal := 0
	for _attempt in range(50):
		var move := easy.choose(state, 0)
		if move == null or not validator.check(move.card, move.action).is_legal():
			illegal += 1
	t.check(illegal == 0, "50 slipped-or-not choices, %d illegal" % illegal)

	t.section("difficulty: with one option there is nothing to slip to")
	var cornered := _table()
	_give(cornered, 0, ["age3/palace"])
	cornered.seat_at(0).coins = 0
	cornered.begin_turn()
	# A single unaffordable card: discarding is the only legal move at all.
	var only := MoveValidator.new(cornered, 0).legal_moves()
	t.check(only.size() == 1, "exactly one legal move, got %d" % only.size())
	var careless := AiPlayer.new(AiWeights.default(),
		AiPlayer.Difficulty.EASY, SeededRng.new(9))
	var wrong := 0
	for _attempt in range(30):
		if careless.choose(cornered, 0).action != DISCARD:
			wrong += 1
	t.check(wrong == 0, "and it is taken every time, %d exceptions" % wrong)


## The slip must not draw on the generator that deals the cards. If it did,
## changing a seat's difficulty would change what everybody was dealt, and the
## same seed would stop replaying the same game.
func _test_the_slip_uses_its_own_generator(t) -> void:
	t.section("difficulty: slipping does not disturb the deal")
	var state := _table()
	if state == null:
		return
	_give(state, 0, ["age1/clay_pool", "age1/altar", "age1/stone_pit"])
	state.begin_turn()

	# What the game's generator would produce next, without consuming it.
	var expected := state.rng.clone().randi_range(0, 1_000_000)
	var easy := AiPlayer.new(AiWeights.default(), AiPlayer.Difficulty.EASY,
		SeededRng.new(21))
	for _attempt in range(50):
		easy.choose(state, 0)
	t.check(state.rng.clone().randi_range(0, 1_000_000) == expected,
		"50 slipping choices later, the deal's generator has not moved")

	t.section("difficulty: the same seed slips in the same places")
	var first: Array[StringName] = []
	var second: Array[StringName] = []
	var one := AiPlayer.new(AiWeights.default(), AiPlayer.Difficulty.EASY,
		SeededRng.new(77))
	var two := AiPlayer.new(AiWeights.default(), AiPlayer.Difficulty.EASY,
		SeededRng.new(77))
	for _attempt in range(30):
		first.append(one.choose(state, 0).card.id)
		second.append(two.choose(state, 0).card.id)
	t.check(first == second, "two seats on one seed choose identically")
	t.check(first.has(&"altar"), "and the sequence is not all one card")


func _test_it_digs_through_the_discard_pile(t) -> void:
	t.section("dig: it takes the best card in the pile")
	var state := _table()
	if state == null:
		return
	# The Pantheon is 7 points; the Clay Pool is a second Clay on a board
	# that already makes Clay.
	var options: Array[CardData] = [_card("age1/clay_pool"),
		_card("age3/pantheon"), _card("age1/stockade")]
	for card in options:
		state.discard_pile.append(card)
	var pending := PendingFreeBuild.new(0, FreeBuildEffect.Source.DISCARD_PILE,
		options)

	var taken := AiPlayer.new(AiWeights.default()).choose_free_build(
		state, 0, pending)
	t.check(taken != null and taken.id == &"pantheon",
		"the Pantheon is dug out -- got %s"
			% (taken.id if taken != null else &"nothing"))
	t.check(state.discard_pile.size() == 3,
		"and deciding took nothing out of the pile")

	t.section("dig: nothing on offer, nothing taken")
	t.check(AiPlayer.new(AiWeights.default()).choose_free_build(state, 0, null)
			== null,
		"no pending dig means no card")
	var nothing: Array[CardData] = []
	t.check(AiPlayer.new(AiWeights.default()).choose_free_build(state, 0,
			PendingFreeBuild.new(0, FreeBuildEffect.Source.DISCARD_PILE, nothing))
			== null,
		"and an empty offer means no card")

	t.section("dig: a careless player sometimes takes the wrong one, or none")
	var easy := AiPlayer.new(AiWeights.default(), AiPlayer.Difficulty.EASY,
		SeededRng.new(13))
	var not_best := 0
	var declined := 0
	for _attempt in range(200):
		var pick := easy.choose_free_build(state, 0, pending)
		if pick == null:
			declined += 1
			not_best += 1
		elif pick.id != &"pantheon":
			not_best += 1
	t.check(not_best > 0 and not_best < 200,
		"%d of 200 digs were not the best card" % not_best)
	t.check(declined > 0, "and %d of them passed up the dig entirely" % declined)


func _test_it_plays_a_seventh_card(t) -> void:
	t.section("seventh card: the kept card is played on its own turn, not discarded")
	var state := _table()
	if state == null:
		return
	# Babylon Night's stage 1 is what allows this at all.
	var babylon: WonderData = load("res://Data/Wonders/babylon_b.tres")
	if babylon == null:
		t.check(false, "Babylon Night loads")
		return
	state.seats[0] = PlayerState.new(0, babylon)
	state.seat_at(0).wonder.build_next()
	t.check(TurnResolver.can_play_seventh_card(state.seat_at(0)),
		"the seat may play a seventh card")

	state.turn = Enums.TURNS_PER_AGE
	_give(state, 0, ["age1/altar", "age1/tavern"])
	state.begin_turn()
	var player := AiPlayer.new(AiWeights.default())
	var primary := player.choose(state, 0)
	t.check(primary != null, "a first card is chosen")
	var result := TurnResolver.resolve(state, {
		0: primary,
		1: _pick_for(state, 1),
		2: _pick_for(state, 2),
	})
	t.check(result.ok, "the sixth turn resolves: %s" % "; ".join(result.errors))
	t.check(TurnResolver.seventh_card_seat(state) == 0, "and seat 0 kept its other card")

	# Its own turn: the same chooser, on a one-card hand.
	state.begin_turn()
	var seventh := player.choose(state, 0)
	t.check(seventh != null and seventh.card != primary.card,
		"the AI plays the other card, not the same one again")
	t.check(seventh != null and seventh.action == BUILD,
		"and builds it rather than selling it -- both cards here are free")
	t.check(TurnResolver.resolve_seventh(state, 0, seventh).ok, "the extra turn resolves")
	t.check(state.seat_at(0).city.size() == 2,
		"and seat 0 built both, %d in the city" % state.seat_at(0).city.size())


## The acceptance criterion that matters most before any of the rest: an AI
## that cannot always produce a legal choice is broken, and `TurnResolver`
## rejects a whole turn if any seat submits one.
## Backlog A1: an ability stage used to be worth nothing, so selling the card
## always beat it and Babylon Night never once played a seventh card.
func _test_it_builds_a_wonder_ability(t) -> void:
	t.section("chooser: it raises a stage whose reward is an ability")
	var wonders: Array[WonderData] = []
	for id: String in ["babylon_b", "rhodos_a", "alexandria_a"]:
		wonders.append(load("res://Data/Wonders/%s.tres" % id))
	var state := GameState.create(wonders, SeededRng.new(11))
	# The Palace is far out of reach, so the choice is selling it for three
	# coins or burying it under stage 1, which the Quarry's two Stone pay for.
	# The stage grants no points at all -- only the seventh card.
	state.seat_at(0).city.add(_card("age2/quarry"))
	_give(state, 0, ["age3/palace"])
	state.begin_turn()
	var move := AiPlayer.new(AiWeights.default()).choose(state, 0)
	t.check(move != null and move.action == WONDER,
		"it raises Babylon Night's first stage rather than selling the card, got %s"
			% (Enums.ActionType.keys()[move.action] if move != null else "nothing"))


func _test_it_plays_a_whole_game(t) -> void:
	t.section("chooser: three AI seats play a complete game")
	var state := _table()
	if state == null:
		return
	var catalogue := DeckBuilder.load_all_cards()
	var players: Array[AiPlayer] = []
	for seat in range(state.player_count()):
		players.append(AiPlayer.new(AiWeights.default()))

	var refusals := 0
	for age in [1, 2, 3]:
		state.age = age
		var deck := DeckBuilder.build_age(age, state.player_count(),
			catalogue, state.rng)
		for seat in range(state.player_count()):
			var hand: Array[CardData] = []
			for offset in range(Enums.HAND_SIZE):
				hand.append(deck[seat * Enums.HAND_SIZE + offset])
			state.seat_at(seat).hand = hand

		for turn in range(1, Enums.TURNS_PER_AGE + 1):
			state.turn = turn
			state.begin_turn()
			var choices := {}
			for seat in range(state.player_count()):
				choices[seat] = players[seat].choose(state, seat)
			var result := TurnResolver.resolve(state, choices)
			if not result.ok:
				refusals += 1
				t.note("age %d turn %d refused: %s"
					% [age, turn, "; ".join(result.errors)])
		ConflictResolver.resolve_age(state, age)

	t.check(refusals == 0,
		"every turn of every age resolved, %d refusals" % refusals)

	var accounted := state.discard_pile.size()
	for seat in range(state.player_count()):
		var player := state.seat_at(seat)
		accounted += player.city.size() + player.wonder.built_count
		t.check(player.hand.is_empty(), "seat %d ends empty-handed" % seat)
		t.check(player.coins >= 0, "seat %d never went into debt" % seat)
	var dealt := 3 * Enums.HAND_SIZE * state.player_count()
	t.check(accounted == dealt,
		"every card is accounted for, %d of %d" % [accounted, dealt])

	# An AI that discarded everything would satisfy all of the above.
	var built := 0
	var staged := 0
	for seat in range(state.player_count()):
		built += state.seat_at(seat).city.size()
		staged += state.seat_at(seat).wonder.built_count
	t.check(built > 20, "and it built a real city, %d structures" % built)
	t.note("three AI seats: %d structures, %d wonder stages, scores %s"
		% [built, staged, _scores(state)])


# --- helpers ---------------------------------------------------------------

func _table() -> GameState:
	var wonders: Array[WonderData] = []
	for id: String in WONDER_IDS:
		var data: WonderData = load("res://Data/Wonders/%s.tres" % id)
		if data == null:
			return null
		wonders.append(data)
	return GameState.create(wonders, SeededRng.new(11))


func _card(path: String) -> CardData:
	return load("res://Data/Cards/%s.tres" % path)


## How often a difficulty fails to take the move a Hard seat would take, over
## 200 decisions in one fixed position.
func _count_slips(state: GameState, difficulty: AiPlayer.Difficulty,
		best: Move) -> int:
	var player := AiPlayer.new(AiWeights.default(), difficulty, SeededRng.new(1))
	var slips := 0
	for _attempt in range(200):
		var move := player.choose(state, 0)
		# Card *and* action: taking the best card and then selling it rather
		# than building it is every bit as much a slip.
		if move.card.id != best.card.id or move.action != best.action:
			slips += 1
	return slips


## A legal move for a seat whose choice is not what a test is about.
func _pick_for(state: GameState, seat: int) -> Move:
	if state.seat_at(seat).hand.is_empty():
		_give(state, seat, ["age1/theater"])
	var card: CardData = state.seat_at(seat).hand[0]
	return MoveValidator.new(state, seat).check(card, DISCARD)


func _give(state: GameState, seat: int, paths: Array) -> void:
	var hand: Array[CardData] = []
	for path: String in paths:
		var card: CardData = load("res://Data/Cards/%s.tres" % path)
		if card != null:
			hand.append(card)
	state.seat_at(seat).hand = hand


func _scores(state: GameState) -> String:
	var parts: Array[String] = []
	for entry in Standings.of(state).ranked:
		parts.append("seat %d %d" % [entry.seat, entry.total()])
	return ", ".join(parts)
