class_name CardDetailViewTest
extends RefCounted

## `CardDetailView` -- one card, large, with every word about it and, when it
## is handed moves, its actions.
##
## Everything the card face said in words until session V2 is said here now,
## so the checks that used to read the face read this instead: the name, the
## cost, why a move is refused. And the action row that used to live in the
## hand lives here, so its checks moved here too, against a real `Match`.

const DETAIL_SCENE := preload("res://Scenes/Components/card_detail.tscn")
const MEDIUM := AiPlayer.Difficulty.MEDIUM


func run(t) -> void:
	_test_it_shows_every_word(t)
	_test_chains_in_and_out(t)
	_test_each_effect_once(t)
	_test_information_only(t)
	_test_a_card_in_hand_offers_its_actions(t)
	_test_a_refused_action_says_why(t)
	_test_pressing_an_action_chooses_the_move(t)
	_test_action_labels(t)
	_test_olympia_s_waiver_is_its_own_action(t)
	_test_it_can_be_filled_before_it_is_ready(t)


func _test_it_shows_every_word(t) -> void:
	t.section("card detail: the art large, and the words the face no longer has")

	var card := _card("age3/pantheon")
	var detail := _detail()
	detail.show_card(card)
	t.check(detail.card() == card, "it remembers the card")
	t.check(_art(detail).texture == card.art, "the art is the card's")
	t.check(_art(detail).custom_minimum_size == CardDetailView.ART_SIZE, "drawn at the size declared")
	t.check(CardDetailView.ART_SIZE.x >= 300.0 and CardDetailView.ART_SIZE.y >= 465.0,
		"at least the printed card's own size")
	t.check(is_equal_approx(CardDetailView.ART_SIZE.x / CardDetailView.ART_SIZE.y, CardView.ASPECT),
		"and its shape")
	t.check(_text(detail, "%Title") == "Pantheon", "the name")
	t.check(_text(detail, "%Cost") == "Cost: " + CardView.cost_text(card.cost), "the cost in words")

	var second := _card("age1/tree_farm")
	detail.show_card(second)
	t.check(_text(detail, "%Title") == "Tree Farm", "showing another card replaces the words")
	t.check(_text(detail, "%Cost") == "Cost: 1 coin", "cost included")
	t.check(_effects(detail).size() == 1, "and the effects, rather than adding to them")
	detail.free()


func _test_chains_in_and_out(t) -> void:
	t.section("card detail: the chains printed on the card, in words")

	var detail := _detail()
	detail.show_card(_card("age2/caravansary"))
	t.check(_text(detail, "%Chain") == "Free if you have built Marketplace", "what makes it free")
	t.check(_text(detail, "%Leads") == "Makes free later: Lighthouse", "and what it makes free")
	t.check((detail.get_node("%Chain") as Label).visible and (detail.get_node("%Leads") as Label).visible,
		"both shown")

	# Forum chains from either trading post: two ids, one line.
	detail.show_card(_card("age2/forum"))
	t.check(_text(detail, "%Chain") == "Free if you have built East Trading Post or West Trading Post",
		"either of two, by printed name")

	detail.show_card(_card("age1/lumber_yard"))
	t.check(not (detail.get_node("%Chain") as Label).visible, "a card with no chain in shows no line")
	t.check(not (detail.get_node("%Leads") as Label).visible, "nor one with no chain out")
	var none: Array[StringName] = []
	t.check(CardDetailView.chain_text(none).is_empty() and CardDetailView.leads_text(none).is_empty(),
		"no chains, no words")
	var unknown: Array[StringName] = [&"no_such_card"]
	t.check(CardDetailView.chain_text(unknown).ends_with("no_such_card"),
		"an id no card has shows as itself rather than vanishing")
	detail.free()


func _test_each_effect_once(t) -> void:
	t.section("card detail: what a card does, each sentence once")

	# A card or stage with several effects stores the same whole sentence on
	# each -- Rhodes B's stages carry theirs three times.
	var card := CardData.new()
	var effects: Array[CardEffect] = []
	for text: String in ["Grants 1 coin.", "Grants 1 coin.", "Grants 2 VP.", ""]:
		var effect := CardEffect.new()
		effect.description = text
		effects.append(effect)
	card.effects = effects
	t.check(CardDetailView.effect_lines(card) == PackedStringArray(["Grants 1 coin.", "Grants 2 VP."]),
		"distinct, in order, blanks dropped")
	t.check(CardDetailView.effect_lines(null).is_empty(), "no card, no lines")

	var detail := _detail()
	detail.show_card(_card("age1/clay_pit"))
	t.check(_effects(detail) == PackedStringArray([_card("age1/clay_pit").effects[0].description]),
		"a real card's sentence, shown as written")
	t.check(not _effects(detail)[0].contains("brick"), "in the words fixed for the player")
	detail.free()


func _test_information_only(t) -> void:
	t.section("card detail: with no moves it only informs")

	var detail := _detail()
	detail.show_card(_card("age1/lumber_yard"))
	t.check(_actions(detail).is_empty(), "no action buttons")
	t.check(not (detail.get_node("%Actions") as Control).visible, "and no action column")
	t.check(detail.moves().is_empty(), "and no moves remembered")
	detail.free()


func _test_a_card_in_hand_offers_its_actions(t) -> void:
	t.section("card detail: a card in hand offers everything it can do")

	var game := _game(4, 0, 7)
	var groups := HandView.group_by_card(game.human_options())
	var group: Array[Move] = []
	group.assign(groups[2])
	var detail := _detail()
	detail.show_card(group[0].card, group)
	t.check(_actions(detail).size() == group.size(), "one button per thing it can do")
	t.check((detail.get_node("%Actions") as Control).visible, "in a column that is shown")
	var sized := true
	for button: Node in _actions(detail):
		sized = sized and (button as Button).custom_minimum_size.x >= 48.0 \
			and (button as Button).custom_minimum_size.y >= 48.0
	t.check(sized, "each at least 48x48")

	var one: Array[Move] = [group[group.size() - 1]]
	detail.show_card(group[0].card, one)
	t.check(_actions(detail).size() == 1, "showing again replaces the buttons")
	detail.free()


func _test_a_refused_action_says_why(t) -> void:
	t.section("card detail: a refused action is shown, disabled, with its reason")

	var game := _game(4, 0, 7)
	var groups := HandView.group_by_card(game.human_options())
	var detail := _detail()
	var found := false
	for group_index in groups.size():
		var group: Array[Move] = []
		group.assign(groups[group_index])
		for position in group.size():
			var move := group[position]
			if move.is_legal():
				continue
			detail.show_card(move.card, group)
			var button := _actions(detail)[position] as Button
			t.check(button.disabled, "a refused move's button is disabled")
			# The generic reason, or -- since V3 -- what Core names as short.
			t.check(button.text == CardDetailView.action_label(move) and (button.text.ends_with(
					CardView.reason_text(move.status)) or button.text.contains(": short of ")),
				"and says why")
			found = true
			break
		if found:
			break
	t.check(found, "a refused move was on offer to look at")
	detail.free()


func _test_pressing_an_action_chooses_the_move(t) -> void:
	t.section("card detail: pressing an action chooses exactly that move")

	var game := _game(4, 0, 7)
	var group: Array[Move] = []
	group.assign(HandView.group_by_card(game.human_options())[0])
	var detail := _detail()
	detail.show_card(group[0].card, group)
	var chosen: Array[Move] = []
	detail.move_chosen.connect(func(move: Move) -> void: chosen.append(move))

	var last := _actions(detail).size() - 1
	var button := _actions(detail)[last] as Button
	button.pressed.emit()
	t.check(chosen.size() == 1, "one press, one move")
	t.check(chosen[0] == group[last], "the move behind the button pressed")
	t.check(chosen[0].action == Enums.ActionType.DISCARD_FOR_COINS and chosen[0].is_legal(),
		"here the discard, which is always legal")
	t.check(not button.disabled, "and its button was live")
	detail.free()


func _test_action_labels(t) -> void:
	t.section("card detail: what each action says")

	var lumber := _card("age1/lumber_yard")
	t.check(CardDetailView.action_label(Move.legal(lumber, Enums.ActionType.DISCARD_FOR_COINS,
		CostPlan.no_cost())) == "Discard for 3 coins", "a discard says what it pays")
	t.check(CardDetailView.action_label(Move.legal(lumber, Enums.ActionType.BUILD_STRUCTURE,
		CostPlan.no_cost())) == "Build", "a build that costs nothing says Build")
	t.check(CardDetailView.action_label(Move.illegal(lumber, Enums.ActionType.BUILD_WONDER_STAGE,
		Move.Status.RESOURCES_SHORT)) == "Wonder stage: Not enough resources",
		"a refused move says why")

	# When Core can name what is missing, the button does.
	var short := CostPlan.new()
	short.status = CostPlan.Status.RESOURCES_SHORT
	var missing: Array[ResourceAmount] = [ResourceAmount.new(Enums.ResourceType.STONE, 1),
		ResourceAmount.new(Enums.ResourceType.PAPYRUS, 2)]
	short.shortfall = missing
	var named := Move.illegal(lumber, Enums.ActionType.BUILD_WONDER_STAGE, Move.Status.RESOURCES_SHORT, short)
	t.check(CardDetailView.action_label(named) == "Wonder stage: short of 1 Stone, 2 Papyrus",
		"a shortfall Core names is on the button, by the rulebook's names")
	var torn := CostPlan.new()
	torn.status = CostPlan.Status.RESOURCES_SHORT
	t.check(CardDetailView.action_label(Move.illegal(lumber, Enums.ActionType.BUILD_WONDER_STAGE,
		Move.Status.RESOURCES_SHORT, torn)) == "Wonder stage: Not enough resources",
		"and when it names nothing, the button claims nothing")

	# The note explaining "short" shows only beside a named shortfall.
	var detail := _detail()
	var moves: Array[Move] = [named, Move.legal(lumber, Enums.ActionType.DISCARD_FOR_COINS, CostPlan.no_cost())]
	detail.show_card(lumber, moves)
	var note: Label = detail.get_node("%Note")
	t.check(note.visible and note.text == CardDetailView.SHORT_NOTE, "a named shortfall brings the note")
	t.check(note.text.contains("neighbours") and note.text.contains("coins"),
		"which says it is about the neighbourhood, not money")
	var plain: Array[Move] = [Move.legal(lumber, Enums.ActionType.DISCARD_FOR_COINS, CostPlan.no_cost())]
	detail.show_card(lumber, plain)
	t.check(not note.visible, "and goes when nothing is short")
	detail.free()


func _test_olympia_s_waiver_is_its_own_action(t) -> void:
	t.section("card detail: a build Olympia waives says so")

	var game: Match = null
	for seed_value in range(1, 80):
		var boards := Match.wonders_for(4, seed_value)
		for seat in 4:
			if boards[seat].id == &"olympia_a":
				game = Match.create(4, seat, [MEDIUM, MEDIUM, MEDIUM, MEDIUM], seed_value)
		if game != null:
			break
	t.check(game != null, "a table with Olympia A was found")
	if game == null:
		return

	# The waiver is Olympia A's second stage, not something the board starts
	# with, so build the first two stages before asking. The city is empty,
	# so every card in hand is the first of its colour.
	var olympia := game.state().seat_at(game.human_seat())
	olympia.wonder.build_next()
	olympia.wonder.build_next()
	var first_card: CardData = olympia.hand[0]
	t.check(MoveValidator.new(game.state(), game.human_seat()).waives(first_card),
		"with two stages built, the first card in hand is waived")

	var group: Array[Move] = []
	group.assign(HandView.group_by_card(game.human_options())[0])
	var detail := _detail()
	detail.show_card(group[0].card, group)
	var labels := PackedStringArray()
	for button: Node in _actions(detail):
		labels.append((button as Button).text)
	t.check(labels.size() == 3, "three actions, not a paid build and a free one: %s" % ", ".join(labels))
	t.check(labels[0] == "Build for free", "and the build says it is free by the wonder")
	detail.free()


func _test_it_can_be_filled_before_it_is_ready(t) -> void:
	t.section("card detail: it survives being filled before it is ready")

	var card := _card("age2/aqueduct")
	var moves: Array[Move] = [Move.legal(card, Enums.ActionType.DISCARD_FOR_COINS, CostPlan.no_cost())]
	var detail: CardDetailView = DETAIL_SCENE.instantiate()
	detail.show_card(card, moves)
	UiReady.new().make_ready(detail)
	t.check(_text(detail, "%Title") == "Aqueduct", "the name arrives once ready")
	t.check(_actions(detail).size() == 1, "and so do the actions")
	detail.free()


# --- helpers ------------------------------------------------------------------

func _game(count: int, human: int, seed_value: int) -> Match:
	var levels := []
	for seat in count:
		levels.append(MEDIUM)
	return Match.create(count, human, levels, seed_value)


func _detail() -> CardDetailView:
	var detail: CardDetailView = DETAIL_SCENE.instantiate()
	UiReady.new().make_ready(detail)
	return detail


func _art(detail: CardDetailView) -> TextureRect:
	return detail.get_node("%Art")


func _text(detail: CardDetailView, name: String) -> String:
	return (detail.get_node(name) as Label).text


func _effects(detail: CardDetailView) -> PackedStringArray:
	var lines := PackedStringArray()
	for label: Node in detail.get_node("%Effects").get_children():
		lines.append((label as Label).text)
	return lines


func _actions(detail: CardDetailView) -> Array[Node]:
	return detail.get_node("%Actions").get_children()


func _card(path: String) -> CardData:
	return load("res://Data/Cards/%s.tres" % path)
