class_name TradeChoiceTest
extends RefCounted

## Session PL2b: choosing whom to buy from, asked for by the owner.
##
## One seller: a line under the button says whom you will pay. Both: a prompt
## asks, a way to pay per button, split purchases included. Core offers every
## way that no other beats on both sides; the one chosen is what is paid; the
## save records it and replays it.
##
## Turn 1 never offers a choice -- every board makes a different resource --
## so the positions come from whole games, played by a Medium driver that
## always takes the way paying the most to the RIGHT, the opposite of the
## engine's own tie-break, so a choice that was not honoured would show.

const LEFT := Enums.Neighbour.LEFT
const RIGHT := Enums.Neighbour.RIGHT
const MEDIUM := AiPlayer.Difficulty.MEDIUM
const AWAITING_MOVE := Match.Phase.AWAITING_MOVE
const AWAITING_DIG := Match.Phase.AWAITING_DIG
const AWAITING_SEVENTH := Match.Phase.AWAITING_SEVENTH
const FINISHED := Match.Phase.FINISHED
const DISCARD := Enums.ActionType.DISCARD_FOR_COINS
const GAME_SCENE := preload("res://Scenes/Game/game.tscn")
const DETAIL_SCENE := preload("res://Scenes/Components/card_detail.tscn")
const PROMPT_SCENE := preload("res://Scenes/UI/trade_prompt.tscn")

## [count, seed, human]: whole games in which the human chooses sellers.
const CASES: Array = [[3, 1, 0], [5, 4, 2], [7, 2, 2]]
## Turn 1 of these: a Baths whose Stone only the left neighbour sells, and a
## Stockade whose Wood only the right one does. Found by search, 2026-09-24.
const ONE_LEFT_CASE: Array = [3, 1, 0, &"baths"]
const ONE_RIGHT_CASE: Array = [3, 2, 0, &"stockade"]
## The game in which the human gets Babylon Night's seventh card (match_test).
const SEVENTH_CASE: Array = [7, 2, 2]
## One card for each resource, given to both neighbours for the seventh-card case.
const PRODUCERS: Array[String] = ["lumber_yard", "stone_pit", "clay_pool", "ore_vein",
	"glassworks_1", "press_1", "loom_1"]

var _readier := UiReady.new()


func run(t) -> void:
	_test_the_ways_on_offer(t)
	var choice := _to_choice(CASES[2])
	_test_a_way_pays_what_it_says(t, choice)
	_test_a_way_not_on_offer_is_refused(t, choice)
	_test_the_save_keeps_the_seller(t)
	_test_the_words(t, choice)
	_test_the_card_view(t)
	_test_the_prompt(t, choice)
	_test_the_game_screen_asks(t)
	_test_the_seventh_card_asks(t)


# --- Core: what is offered -----------------------------------------------------

func _test_the_ways_on_offer(t) -> void:
	t.section("trade: every way to pay is offered, and none that is beaten")
	var choices := 0
	var splits := 0
	for case: Array in CASES:
		var game := _new_game(case)
		var driver := _driver(case)
		var problems := PackedStringArray()
		var steps := 0
		while game.phase() != FINISHED and steps < 80:
			steps += 1
			if game.phase() == AWAITING_MOVE:
				var found := _audit(game, problems)
				choices += found[0]
				splits += found[1]
			_step_choosing(game, driver)
		t.check(game.phase() == FINISHED, "%s: the game is played to its end, choosing sellers" % [case])
		t.check(problems.is_empty(), "%s: at every turn, every way offered is legal, affordable, in order and unbeaten -- %s"
			% [case, problems[0] if not problems.is_empty() else "none wrong"])
	t.check(choices > 0, "a choice of seller came up (%d times)" % choices)
	t.check(splits > 0, "and a split between both neighbours among the ways (%d times)" % splits)


## Checks every one of the human's options; returns [choices, splits] seen.
func _audit(game: Match, problems: PackedStringArray) -> Array[int]:
	var seen: Array[int] = [0, 0]
	var spendable := game.state().seat_at(game.human_seat()).spendable_coins
	for option: Move in game.human_options():
		var ways := game.ways_to_pay(option)
		var name := "turn %d.%d %s %s" % [game.age(), game.turn(), option.card.id,
			Enums.ActionType.find_key(option.action)]
		if not option.is_legal():
			if not ways.is_empty():
				problems.append(name + ": a refused move has ways to pay")
			continue
		if option.plan.is_trade_free():
			if ways.size() != 1 or ways[0].plan.total_coins() != option.plan.total_coins():
				problems.append(name + ": nothing bought, yet not the one way")
			continue
		var cheapest := 0
		var both_sides := false
		for index in ways.size():
			var way := ways[index]
			if not way.is_legal() or way.card != option.card or way.action != option.action:
				problems.append(name + ": a way is not the same legal move")
			if way.plan.total_coins() > spendable:
				problems.append(name + ": a way costs more than can be spent")
			if way.plan.coins_to_bank != option.plan.coins_to_bank:
				problems.append(name + ": a way changes what the bank gets")
			if way.plan.same_payment(option.plan):
				cheapest += 1
			if way.plan.coins_to(LEFT) > 0 and way.plan.coins_to(RIGHT) > 0:
				both_sides = true
			if index > 0 and not (way.plan.coins_to(LEFT) < ways[index - 1].plan.coins_to(LEFT)
					and way.plan.coins_to(RIGHT) > ways[index - 1].plan.coins_to(RIGHT)):
				problems.append(name + ": ways out of order, or one beaten by another")
		if cheapest != 1:
			problems.append(name + ": the cheapest way is offered %d times" % cheapest)
		if ways.size() >= 2:
			seen[0] += 1
			if both_sides:
				seen[1] += 1
	return seen


func _test_a_way_pays_what_it_says(t, choice: Array) -> void:
	t.section("trade: each way pays each neighbour what it says")
	if choice.is_empty():
		t.check(false, "a position with a choice of seller was found")
		return
	var game: Match = choice[0]
	var option: Move = choice[1]
	var human := game.human_seat()
	var left := game.state().left_of(human)
	var right := game.state().right_of(human)
	var all_honest := true
	var lefts := {}
	for way: Move in game.ways_to_pay(option):
		var state := game.state().clone()
		var before_left := state.seat_at(left).coins
		var before_right := state.seat_at(right).coins
		var choices := {}
		for seat in state.player_count():
			choices[seat] = way if seat == human \
				else MoveValidator.new(state, seat).check(state.seat_at(seat).hand[0], DISCARD)
		var result := TurnResolver.resolve(state, choices)
		# Everyone else sold a card, for 3.
		all_honest = all_honest and result.ok \
			and state.seat_at(left).coins - before_left == way.plan.coins_to(LEFT) + 3 \
			and state.seat_at(right).coins - before_right == way.plan.coins_to(RIGHT) + 3
		lefts[way.plan.coins_to(LEFT)] = true
	t.check(all_honest, "every way, played, gives the left and the right neighbour exactly its coins")
	t.check(lefts.size() >= 2, "and the ways really differ in whom they pay")


func _test_a_way_not_on_offer_is_refused(t, choice: Array) -> void:
	t.section("trade: a way to pay that is not on offer is refused")
	if choice.is_empty():
		t.check(false, "a position with a choice of seller was found")
		return
	var game: Match = choice[0]
	var option: Move = choice[1]
	var human := game.human_seat()
	# The first purchase at 1 coin a unit less than asked: a discount nobody has.
	var forged := CostPlan.new()
	forged.coins_to_bank = option.plan.coins_to_bank
	var first := option.plan.purchases[0]
	var cheaper: Array[ResourcePurchase] = [ResourcePurchase.new(first.side, first.type, first.units, first.unit_price - 1)]
	forged.purchases = cheaper
	var checked := MoveValidator.new(game.state(), human).check(option.card, option.action, forged)
	t.check(checked.status == Move.Status.PAYMENT_NOT_OFFERED,
		"the validator refuses it: " + checked.describe())
	t.check(CardView.reason_text(checked.status) != "", "and the refusal has words")
	var cheapest := MoveValidator.new(game.state(), human).check(option.card, option.action, null)
	t.check(cheapest.is_legal() and cheapest.plan.same_payment(option.plan),
		"without a way named, the move is paid the cheapest way")

	var before := _fingerprint(game)
	var decisions := game.decisions().size()
	var report := game.submit(Move.legal(option.card, option.action, forged))
	t.check(not report.ok, "the match refuses it too")
	t.check(_fingerprint(game) == before and game.decisions().size() == decisions,
		"and nothing changed, nothing was recorded")


# --- the save --------------------------------------------------------------------

func _test_the_save_keeps_the_seller(t) -> void:
	t.section("trade: a save records whom the human paid, and replays it")
	var paid_entries := 0
	for case: Array in CASES:
		var game := _new_game(case)
		var driver := _driver(case)
		var steps := 0
		var halfway := ""
		var halfway_save: Dictionary = {}
		while game.phase() != FINISHED and steps < 80:
			steps += 1
			_step_choosing(game, driver)
			if steps == 10:
				halfway = _fingerprint(game)
				halfway_save = SavedGame.of(game).to_dict()
		var saved := SavedGame.of(game)
		for decision: Dictionary in saved.decisions:
			if decision.has("pay"):
				paid_entries += 1
		var json := JSON.new()
		json.parse(JSON.stringify(saved.to_dict()))
		var restored := SavedGame.from_dict(json.data).restore()
		t.check(restored != null and _fingerprint(restored) == _fingerprint(game),
			"%s: the whole game, through JSON, replays exactly" % [case])
		var mid := SavedGame.from_dict(halfway_save).restore()
		t.check(mid != null and _fingerprint(mid) == halfway, "%s: and so does its middle" % [case])
	t.check(paid_entries > 0, "the saves say whom was paid (%d decisions)" % paid_entries)

	# A payment no way on offer makes, and a format 1 save.
	var game := _new_game(CASES[0])
	var driver := _driver(CASES[0])
	var steps := 0
	while game.phase() != FINISHED and steps < 80:
		steps += 1
		_step_choosing(game, driver)
	var data := SavedGame.of(game).to_dict()
	var tampered := false
	for decision: Dictionary in data["decisions"]:
		if decision.has("pay"):
			decision["pay"] = [99, 0]
			tampered = true
			break
	var refused := SavedGame.from_dict(data)
	t.check(tampered and refused.restore() == null and refused.error.contains("cannot be paid"),
		"a save paying in a way that is not on offer is refused: " + refused.error)
	data["format"] = 1
	t.check(SavedGame.from_dict(data) == null, "and a format 1 save is turned away unreplayed")


# --- the words ---------------------------------------------------------------------

func _test_the_words(t, choice: Array) -> void:
	t.section("trade: the words for whom a move pays")
	var one_left := _one_seller(ONE_LEFT_CASE)
	var one_right := _one_seller(ONE_RIGHT_CASE)
	if one_left.is_empty() or one_right.is_empty() or choice.is_empty():
		t.check(false, "the one-seller and two-seller positions were found")
		return
	var game: Match = one_left[0]
	var trade := TradeChoices.new(game)
	var seats := game.snapshots()
	var own := seats[game.human_seat()]
	var left_name: String = seats[own.left_seat].city_name()
	var right_name: String = seats[own.right_seat].city_name()
	t.check(trade.notice(one_left[1]) == "You will pay 2 coins to %s (left)." % left_name,
		"one seller on the left: " + trade.notice(one_left[1]))
	t.check(not trade.has_choice(one_left[1]), "and nothing to choose")
	var right_trade := TradeChoices.new(one_right[0])
	var right_seats: Array[SeatSnapshot] = (one_right[0] as Match).snapshots()
	var right_own := right_seats[(one_right[0] as Match).human_seat()]
	t.check(right_trade.notice(one_right[1]) == "You will pay 2 coins to %s (right)."
		% right_seats[right_own.right_seat].city_name(), "one seller on the right: " + right_trade.notice(one_right[1]))

	var discard: Move = null
	for option: Move in game.human_options():
		if option.action == DISCARD:
			discard = option
	t.check(trade.notice(discard) == "", "a move that buys nothing says nothing")

	var two := TradeChoices.new(choice[0])
	t.check(two.has_choice(choice[1]) and two.notice(choice[1]) == TradeChoices.CHOICE_NOTICE,
		"two sellers: the button says a choice follows")

	var split := CostPlan.new()
	split.coins_to_bank = 1
	var both: Array[ResourcePurchase] = [ResourcePurchase.new(LEFT, Enums.ResourceType.WOOD, 1, 2),
		ResourcePurchase.new(RIGHT, Enums.ResourceType.STONE, 1, 1)]
	split.purchases = both
	t.check(trade.payees_text(split) == "2 coins to %s (left) and 1 coin to %s (right)" % [left_name, right_name],
		"a split names both: " + trade.payees_text(split))
	var way := Move.legal(one_left[1].card, one_left[1].action, split)
	t.check(trade.way_text(way) == "2 coins to %s (left), for 1 Wood\n1 coin to %s (right), for 1 Stone\nand 1 coin to the bank"
		% [left_name, right_name], "a way says whom, how much, for what, and the bank: " + trade.way_text(way).replace("\n", " / "))


func _test_the_card_view(t) -> void:
	t.section("trade: the card view says whom you will pay, under the button")
	var found := _one_seller(ONE_LEFT_CASE)
	if found.is_empty():
		t.check(false, "the one-seller position was found")
		return
	var game: Match = found[0]
	var moves: Array[Move] = []
	for option: Move in game.human_options():
		if option.card == (found[1] as Move).card:
			moves.append(option)
	var trade := TradeChoices.new(game)
	var view: CardDetailView = DETAIL_SCENE.instantiate()
	_readier.make_ready(view)
	view.show_card((found[1] as Move).card, moves, trade)
	var actions := view.get_node("%Actions")
	var buttons := 0
	var lines := PackedStringArray()
	var under_build := false
	for index in actions.get_child_count():
		var child := actions.get_child(index)
		if child is Button:
			buttons += 1
		elif child is Label:
			lines.append((child as Label).text)
			under_build = index > 0 and (actions.get_child(index - 1) as Button).text.begins_with("Build")
	t.check(buttons == moves.size(), "a button per action still")
	t.check(lines.size() == 1 and lines[0] == trade.notice(found[1]), "one line, the notice: %s" % [lines])
	t.check(under_build, "and it is under the Build button")
	view.show_card((found[1] as Move).card, moves)
	var plain := 0
	for child: Node in actions.get_children():
		if child is Label:
			plain += 1
	t.check(plain == 0, "told nothing of trade, it says nothing")
	view.free()


func _test_the_prompt(t, choice: Array) -> void:
	t.section("trade: the prompt offers each way, and Back plays nothing")
	if choice.is_empty():
		t.check(false, "a position with a choice of seller was found")
		return
	var game: Match = choice[0]
	var trade := TradeChoices.new(game)
	var ways := trade.ways(choice[1])
	var prompt: TradePromptView = PROMPT_SCENE.instantiate()
	_readier.make_ready(prompt)
	t.check(not prompt.is_open(), "closed until asked")
	prompt.open(ways, trade)
	var box := prompt.get_node("%Ways")
	var texts_match := box.get_child_count() == ways.size()
	for index in mini(box.get_child_count(), ways.size()):
		texts_match = texts_match and (box.get_child(index) as Button).text == trade.way_text(ways[index])
	t.check(prompt.is_open() and texts_match, "open, a button per way, each worded by the way (%d)" % ways.size())
	t.check((prompt.get_node("%Body") as Label).text == TradePromptView.body_text(ways[0]),
		"the body names what is being paid for: " + TradePromptView.body_text(ways[0]))
	var picked: Array = []
	prompt.way_chosen.connect(func(way: Move) -> void: picked.append(way))
	var backed: Array = []
	prompt.cancelled.connect(func() -> void: backed.append(true))
	(box.get_child(box.get_child_count() - 1) as Button).pressed.emit()
	t.check(picked.size() == 1 and picked[0] == ways.back(), "pressing a way sends that way")
	(prompt.get_node("%Back") as Button).pressed.emit()
	t.check(backed.size() == 1 and picked.size() == 1, "Back sends cancelled, and no way")
	prompt.free()


# --- the game screen ------------------------------------------------------------

func _test_the_game_screen_asks(t) -> void:
	t.section("game screen: two sellers ask whom to pay, one does not")
	var choice := _to_choice(CASES[2])
	if choice.is_empty():
		t.check(false, "a position with a choice of seller was found")
		return
	var game: Match = choice[0]
	var option: Move = choice[1]
	var screen: GameController = GAME_SCENE.instantiate()
	screen.resume(game)
	_readier.make_ready(screen)
	var prompt: TradePromptView = screen.get_node("%TradePrompt")
	var hand := (screen.get_node("%Table") as TableView).hand()
	var decisions := game.decisions().size()

	hand.move_chosen.emit(option)
	t.check(prompt.is_open() and prompt.ways().size() == game.ways_to_pay(option).size(),
		"pressing the action asks whom to pay, with every way")
	t.check(game.decisions().size() == decisions, "and plays nothing yet")
	(prompt.get_node("%Back") as Button).pressed.emit()
	t.check(not prompt.is_open() and game.decisions().size() == decisions, "Back closes it, still nothing played")

	hand.move_chosen.emit(option)
	var last := prompt.ways().back() as Move
	var box := prompt.get_node("%Ways")
	(box.get_child(box.get_child_count() - 1) as Button).pressed.emit()
	var recorded: Dictionary = game.decisions().back() if game.decisions().size() > decisions else {}
	t.check(not prompt.is_open() and game.decisions().size() == decisions + 1, "choosing a way plays the move")
	t.check(recorded.get("pay", []) == [last.plan.coins_to(LEFT), last.plan.coins_to(RIGHT)],
		"paid the way chosen: %s" % [recorded.get("pay", [])])
	screen.free()

	var one := _one_seller(ONE_LEFT_CASE)
	if one.is_empty():
		t.check(false, "the one-seller position was found")
		return
	var single: GameController = GAME_SCENE.instantiate()
	single.resume(one[0])
	_readier.make_ready(single)
	# The card tapped in the hand, as a person would: its view says whom.
	var table := single.get_node("%Table") as TableView
	_readier.make_ready(table)
	var cards := table.hand().get_node("%Cards")
	var opened := false
	for index in cards.get_child_count():
		(cards.get_child(index) as CardView).pressed.emit()
		if table.detail().card() == (one[1] as Move).card:
			opened = true
			break
	t.check(opened and _lines_under(table.detail().get_node("%Card")).has(
		TradeChoices.new(one[0]).notice(one[1])), "the card opened from the hand says whom you will pay")
	table.detail().close()
	table.hand().move_chosen.emit(one[1])
	t.check(not (single.get_node("%TradePrompt") as TradePromptView).is_open()
		and (one[0] as Match).decisions().size() == 1, "one seller: played at once, nothing asked")
	single.free()


func _test_the_seventh_card_asks(t) -> void:
	t.section("game screen: Babylon's seventh card asks whom to pay too, over its prompt")
	# The game match_test knows reaches the human's seventh card, played as it
	# was found. Before the sixth turn that leads to it, both neighbours are
	# handed every raw material and good, so whatever the card buys, both sell
	# it -- set then, so the prompt's options are worked out after. Setting a
	# position up by hand, in a test only.
	var game := _new_game(SEVENTH_CASE)
	var driver := _driver(SEVENTH_CASE)
	var state := game.state()
	var human := game.human_seat()
	var stocked := false
	var steps := 0
	while not (stocked and game.phase() == AWAITING_SEVENTH) and game.phase() != FINISHED and steps < 80:
		steps += 1
		match game.phase():
			AWAITING_DIG:
				game.complete_dig(driver.choose_free_build(state, human, game.pending_dig()))
			AWAITING_SEVENTH:
				game.complete_seventh(driver.choose(state, human))
			_:
				if not stocked and game.turn() == Enums.TURNS_PER_AGE \
						and TurnResolver.can_play_seventh_card(state.seat_at(human)):
					stocked = true
					for seat: int in [state.left_of(human), state.right_of(human)]:
						for path: String in PRODUCERS:
							state.seat_at(seat).city.add(load("res://Data/Cards/age1/%s.tres" % path))
					state.seat_at(human).coins += 30
				game.submit(driver.choose(state, human))
	var option: Move = null
	for candidate: Move in game.seventh_options():
		if game.ways_to_pay(candidate).size() >= 2:
			option = candidate
	if game.phase() != AWAITING_SEVENTH or option == null:
		t.check(false, "a seventh card with two sellers was set up")
		return

	var screen: GameController = GAME_SCENE.instantiate()
	screen.resume(game)
	_readier.make_ready(screen)
	var seventh: SeventhPromptView = screen.get_node("%SeventhPrompt")
	var prompt: TradePromptView = screen.get_node("%TradePrompt")
	var decisions := game.decisions().size()
	t.check(_lines_under(seventh.get_node("%Detail")).has(TradeChoices.CHOICE_NOTICE),
		"the seventh card's view says a choice of seller follows")
	seventh.seventh_chosen.emit(option)
	t.check(prompt.is_open() and seventh.is_open(), "the choice opens over the seventh-card prompt")
	(prompt.get_node("%Back") as Button).pressed.emit()
	t.check(not prompt.is_open() and seventh.is_open() and game.decisions().size() == decisions,
		"Back returns to the seventh card, nothing played")
	seventh.seventh_chosen.emit(option)
	# Not the engine's own choice, so paying that instead would show.
	var cheapest := MoveValidator.new(state, human).check(option.card, option.action).plan
	var pick := 0
	for index in prompt.ways().size():
		if not prompt.ways()[index].plan.same_payment(cheapest):
			pick = index
	var chosen := prompt.ways()[pick]
	var left_before := state.seat_at(state.left_of(human)).coins
	var right_before := state.seat_at(state.right_of(human)).coins
	(prompt.get_node("%Ways").get_child(pick) as Button).pressed.emit()
	var recorded: Dictionary = game.decisions().back() if game.decisions().size() > decisions else {}
	t.check(not prompt.is_open() and not seventh.is_open() and recorded.get("kind", "") == "seventh",
		"a way chosen plays the seventh card, and both close")
	t.check(recorded.get("pay", []) == [chosen.plan.coins_to(LEFT), chosen.plan.coins_to(RIGHT)],
		"recorded as the way chosen: %s" % [recorded.get("pay", [])])
	t.check(state.seat_at(state.left_of(human)).coins - left_before == chosen.plan.coins_to(LEFT)
		and state.seat_at(state.right_of(human)).coins - right_before == chosen.plan.coins_to(RIGHT),
		"and paid that way, coin for coin")
	screen.free()


# --- helpers -----------------------------------------------------------------------

func _new_game(case: Array) -> Match:
	var levels := []
	for seat in int(case[0]):
		levels.append(MEDIUM)
	return Match.create(case[0], case[2], levels, case[1])


func _driver(case: Array) -> AiPlayer:
	return AiPlayer.new(AiWeights.default(), MEDIUM, SeededRng.new(int(case[1]) * 1000 + int(case[2])))


## One decision, as the Medium driver would make it -- but paying the way most
## to the RIGHT whenever there is a choice.
func _step_choosing(game: Match, driver: AiPlayer) -> TurnReport:
	var state := game.state()
	var seat := game.human_seat()
	if game.phase() == AWAITING_DIG:
		return game.complete_dig(driver.choose_free_build(state, seat, game.pending_dig()))
	var move := driver.choose(state, seat)
	var ways := game.ways_to_pay(move)
	if ways.size() >= 2:
		move = ways.back()
	if game.phase() == AWAITING_SEVENTH:
		return game.complete_seventh(move)
	return game.submit(move)


## `case` played until the human has an option with two ways or more to pay:
## [the match, that option], or empty if the game ends first.
func _to_choice(case: Array) -> Array:
	var game := _new_game(case)
	var driver := _driver(case)
	var steps := 0
	while game.phase() != FINISHED and steps < 80:
		if game.phase() == AWAITING_MOVE:
			for option: Move in game.human_options():
				if game.ways_to_pay(option).size() >= 2:
					return [game, option]
		steps += 1
		_step_choosing(game, driver)
	return []


## [the match, the build] on turn 1 of `case`, whose card has one seller.
func _one_seller(case: Array) -> Array:
	var game := _new_game(case)
	for option: Move in game.human_options():
		if option.card.id == case[3] and option.action == Enums.ActionType.BUILD_STRUCTURE \
				and option.is_legal() and game.ways_to_pay(option).size() == 1:
			return [game, option]
	return []


## The lines under a card view's buttons.
func _lines_under(view: CardDetailView) -> PackedStringArray:
	var lines := PackedStringArray()
	for child: Node in view.get_node("%Actions").get_children():
		if child is Label:
			lines.append((child as Label).text)
	return lines


func _fingerprint(game: Match) -> String:
	var state := game.state()
	var parts: PackedStringArray = ["age %d turn %d phase %d" % [state.age, state.turn, game.phase()]]
	for seat in state.player_count():
		var p := state.seat_at(seat)
		parts.append("seat %d: %d coins, %d stages, city %s, hand %s" % [seat, p.coins,
			p.wonder.built_count, _ids(p.city.structures), _ids(p.hand)])
	parts.append("discard %s" % _ids(state.discard_pile))
	return "\n".join(parts)


func _ids(cards: Array) -> String:
	var ids := PackedStringArray()
	for card: CardData in cards:
		ids.append(String(card.id))
	return ",".join(ids)
