class_name HandViewTest
extends RefCounted

## `HandView` -- the human's hand, fed by a real `Match`.
##
## Until session V2 the hand drew its own action row. The actions now live in
## the large card view, and their checks moved with them to
## `card_detail_view_test`; what is left here is the hand's side of the
## contract: a tap asks for the card to be opened with its moves, and a move
## handed back comes out as `move_chosen`.

const HAND_SCENE := preload("res://Scenes/Game/hand.tscn")
const MEDIUM := AiPlayer.Difficulty.MEDIUM


func run(t) -> void:
	_test_one_card_per_card_held(t)
	_test_two_copies_are_two_cards(t)
	_test_playable_follows_the_build(t)
	_test_tapping_a_card_opens_it(t)
	_test_choosing_passes_the_move_on(t)
	_test_nothing_to_pick(t)


func _test_one_card_per_card_held(t) -> void:
	t.section("hand: one card on screen per card held")

	var game := _game(4, 0, 7)
	var hand := _hand()
	hand.show_options(game.human_options())
	var held := game.state().seat_at(0).hand

	t.check(_cards(hand).size() == held.size(), "seven cards held, seven shown")
	var same_order := true
	for index in held.size():
		same_order = same_order and (_cards(hand)[index] as CardView).card() == held[index]
	t.check(same_order, "in hand order")
	t.check(hand.get_node("%Cards") is CardStack, "laid out card-shaped by a card stack")
	t.check(hand.find_child("Actions", true, false) == null,
		"and no action row -- the actions are in the large view")
	t.check(hand.get_node("%Prompt").text == "Choose a card", "the prompt says what to do")

	hand.show_options(game.human_options())
	t.check(_cards(hand).size() == held.size(), "showing again replaces rather than adds")
	hand.free()


func _test_two_copies_are_two_cards(t) -> void:
	t.section("hand: two copies of one card are two cards")

	# At five players and up an age can deal the same card twice, and one hand
	# can hold both: one CardData, two cards.
	var game := _game(4, 0, 7)
	var lumber: CardData = load("res://Data/Cards/age1/lumber_yard.tres")
	var stone: CardData = load("res://Data/Cards/age1/stone_pit.tres")
	var doubled: Array[CardData] = [lumber, lumber, stone]
	game.state().seat_at(0).hand = doubled
	var hand := _hand()
	hand.show_options(game.human_options())
	t.check(_cards(hand).size() == 3, "three cards held, three shown")
	t.check((_cards(hand)[0] as CardView).card() == lumber
			and (_cards(hand)[1] as CardView).card() == lumber,
		"both copies are there")
	t.check(HandView.group_by_card(game.human_options()).size() == 3,
		"the options fall into three groups")
	hand.free()


func _test_playable_follows_the_build(t) -> void:
	t.section("hand: a card is playable when it can be built")

	var game := _game(4, 0, 7)
	var hand := _hand()
	hand.show_options(game.human_options())
	var groups := HandView.group_by_card(game.human_options())
	var agree := true
	var some_unplayable := false
	for index in groups.size():
		var build: Move = groups[index][0]
		var view := _cards(hand)[index] as CardView
		agree = agree and view.is_playable() == build.is_legal()
		if not build.is_legal():
			some_unplayable = true
			agree = agree and view.reason() == build.status
	t.check(agree, "every card's playable flag and reason come from its build move")
	t.check(some_unplayable, "and at least one card could not be built, so that meant something")
	hand.free()


func _test_tapping_a_card_opens_it(t) -> void:
	t.section("hand: tapping a card asks for it large, with everything it can do")

	var game := _game(4, 0, 7)
	var hand := _hand()
	hand.show_options(game.human_options())
	var groups := HandView.group_by_card(hand.options())
	var opened := []
	hand.card_opened.connect(func(card: CardData, moves: Array[Move]) -> void:
		opened.append([card, moves]))
	var first_card_node := _cards(hand)[0]
	# Drawn after the hand was readied, as a redraw draws them; the tree would
	# ready them, so a press can reach them.
	for card: Node in _cards(hand):
		card.notification(Node.NOTIFICATION_READY)

	(_cards(hand)[2] as CardView).pressed.emit()
	var card: CardData = (groups[2][0] as Move).card
	t.check(opened.size() == 1, "a tap on a card asks once")
	t.check(opened[0][0] == card, "for the card tapped")
	t.check(opened[0][1] == groups[2], "with exactly its moves, in order")
	t.check(hand.selected_card() == card and hand.selected_moves() == groups[2],
		"and the hand remembers which")
	# The same node, not just the same count: the card tapped is still emitting
	# when this runs, and replacing the row would free it from under itself.
	t.check(_cards(hand)[0] == first_card_node, "tapping does not redraw the cards")

	hand.select(-1)
	t.check(hand.selected_card() == null and hand.selected_moves().is_empty(), "it can be undone")
	t.check(opened.size() == 1, "and undoing opens nothing")
	hand.free()


func _test_choosing_passes_the_move_on(t) -> void:
	t.section("hand: a move chosen in the large view comes out of the hand")

	var game := _game(4, 0, 7)
	var hand := _hand()
	hand.show_options(game.human_options())
	var chosen: Array[Move] = []
	hand.move_chosen.connect(func(move: Move) -> void: chosen.append(move))

	# The hand's own options, not a fresh `human_options()` -- that makes new
	# Move objects, and the check is about the very move offered.
	var offered: Move = hand.options()[1]
	hand.choose(offered)
	t.check(chosen.size() == 1 and chosen[0] == offered, "one move in, that move out")

	# A move this hand never offered -- from an older hand, say -- is not
	# played, even if it looks the same.
	hand.choose(game.human_options()[1])
	hand.choose(null)
	t.check(chosen.size() == 1, "a move from anywhere else is ignored, and so is nothing")
	hand.free()

	# Online every other seat's pick redraws with the options decoded afresh:
	# the same hand in new objects (2026-11-29, the owner's missed clicks).
	t.section("hand: the same hand again keeps the card open playable")
	hand = _hand()
	hand.show_options(game.human_options())
	chosen.clear()
	hand.move_chosen.connect(func(move: Move) -> void: chosen.append(move))
	hand.select(2)
	var open_move: Move = hand.selected_moves()[0]
	var faces := _cards(hand)
	var fresh := game.human_options()
	t.check(fresh[0] != hand.options()[0] and HandView.same_moves(fresh, hand.options()),
		"a fresh copy is new objects offering the same moves")
	hand.show_options(fresh)
	t.check(_cards(hand) == faces and hand.selected_card() == (faces[2] as CardView).card(),
		"shown again, the same faces stay, the open card still selected")
	hand.choose(open_move)
	t.check(chosen == [open_move], "and the open card's move still plays")
	var fewer := game.human_options().slice(1)
	t.check(not HandView.same_moves(fewer, hand.options()), "a changed hand is not the same")
	var discards := fresh.filter(func(move: Move) -> bool:
		return move.action == Enums.ActionType.DISCARD_FOR_COINS)
	t.check(discards.size() >= 2 and not HandView.same_moves([discards[0]], [discards[1]]),
		"nor is another card's move of the same standing")
	hand.free()


func _test_nothing_to_pick(t) -> void:
	t.section("hand: with nothing to pick, it shows nothing")

	var hand := _hand()
	var none: Array[Move] = []
	hand.show_options(none)
	t.check(_cards(hand).is_empty(), "no cards")
	t.check(hand.get_node("%Prompt").text == "Waiting for the other players", "and says why")
	hand.select(0)
	t.check(hand.selected_card() == null, "and picking nothing picks nothing")
	hand.free()


# --- helpers ------------------------------------------------------------------

func _game(count: int, human: int, seed_value: int) -> Match:
	var levels := []
	for seat in count:
		levels.append(MEDIUM)
	return Match.create(count, human, levels, seed_value)


func _hand() -> HandView:
	var hand: HandView = HAND_SCENE.instantiate()
	UiReady.new().make_ready(hand)
	return hand


func _cards(hand: HandView) -> Array[Node]:
	return hand.get_node("%Cards").get_children()


func _card(path: String) -> CardData:
	return load("res://Data/Cards/%s.tres" % path)
