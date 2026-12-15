class_name PickChangeTest
extends RefCounted

## Who has picked, and changing a pick (2026-10-25): `Match.pick_of()`,
## `SeatView.pick` and its codec, `RemoteMatch`'s pick on its way, the
## hand's framed pick, `DecisionMark`, and the table and game screen that
## draw them -- online over `LoopbackNet`, so no port is opened.

const TABLE_SCENE := preload("res://Scenes/Game/table.tscn")
const GAME_SCENE := preload("res://Scenes/Game/game.tscn")
const HAND_SCENE := preload("res://Scenes/Game/hand.tscn")
const THEME := preload("res://Resources/Themes/parchment_gold.tres")
const MEDIUM := AiPlayer.Difficulty.MEDIUM
const S := DecisionMark.State

var _readier := UiReady.new()


func run(t) -> void:
	_test_a_seat_s_pick_can_change(t)
	_test_a_pick_is_only_its_seat_s(t)
	_test_the_view_carries_the_pick(t)
	_test_a_pick_on_its_way(t)
	_test_when_a_pick_on_its_way_is_done_with(t)
	_test_the_hand_frames_the_pick(t)
	_test_the_marks(t)
	_test_the_table_draws_the_marks(t)
	_test_the_game_screen_online(t)
	_test_alone_against_the_ai_nothing_shows(t)
	_test_the_picked_look(t)


func _test_a_seat_s_pick_can_change(t) -> void:
	t.section("picks: a seat's pick shows, can change until the last pick, and is gone after")

	var game := Match.create_table(3, [0, 1, 2], _levels(3), 7)
	t.check(game.pick_of(0) == null, "nothing picked yet")
	var first := _sale(game, 0, 0)
	var second := _sale(game, 0, 1)
	t.check(first != null and second != null and first.card != second.card, "two different cards to sell")
	t.check(game.submit(first, 0).ok and game.pick_of(0) == first, "a pick shows as the seat's")
	t.check(game.waiting_on() == [1, 2], "and the seat no longer holds the table up")
	t.check(game.submit(second, 0).ok and game.pick_of(0) == second,
		"picking again replaces it")
	t.check(game.waiting_on() == [1, 2] and game.turn() == 1,
		"and the turn still waits for the others")

	game.submit(_sale(game, 1, 0), 1)
	t.check(game.turn() == 1 and game.pick_of(1) != null, "one more pick: still waiting")
	game.submit(_sale(game, 2, 0), 2)
	t.check(game.turn() == 2, "the last pick plays the turn")
	t.check(game.pick_of(0) == null and game.pick_of(1) == null and game.pick_of(2) == null,
		"and the new turn starts with no picks")
	var played := ""
	for decision: Dictionary in game.decisions():
		if decision["seat"] == 0:
			played = decision["card"]
	t.check(played == String(second.card.id), "what was played is the last pick, not the first: %s" % played)


func _test_a_pick_is_only_its_seat_s(t) -> void:
	t.section("picks: no one asks for another seat's pick")

	var game := Match.create_table(3, [0, 1], _levels(3), 7)
	game.submit(_sale(game, 0, 0), 0)
	t.check(game.pick_of() == null, "no seat on a table of several: refused")
	t.check(game.pick_of(2) == null, "an AI seat: refused")
	t.check(game.pick_of(9) == null, "a seat off the table: refused")

	var alone := Match.create(3, 0, _levels(3), 7)
	t.check(alone.pick_of() == null, "alone, before a pick")
	alone.submit(_sale(alone, Match.THE_HUMAN, 0))
	t.check(alone.turn() == 2 and alone.pick_of() == null,
		"and after one: alone, the pick plays the turn at once")


func _test_the_view_carries_the_pick(t) -> void:
	t.section("picks: a seat's view has its own pick, and it survives the wire")

	var game := Match.create_table(3, [0, 1, 2], _levels(3), 7)
	var pick := _sale(game, 0, 2)
	game.submit(pick, 0)
	var own := SeatView.of(game, 0)
	t.check(own.pick == pick, "the picking seat's view holds its pick")
	t.check(SeatView.of(game, 1).pick == null and SeatView.of(game, 2).pick == null,
		"no other seat's view holds it -- they see only who has picked")
	t.check(not SeatView.of(game, 1).waiting_on.has(0), "which they do")

	var back := ViewCodec.view_from_dict(JSON.parse_string(JSON.stringify(ViewCodec.view_to_dict(own))))
	t.check(back != null and RemoteMatch.is_same_pick(back.pick, pick) and back.pick.is_legal(),
		"read back: the same card, the same action")
	var none := ViewCodec.view_from_dict(JSON.parse_string(JSON.stringify(ViewCodec.view_to_dict(SeatView.of(game, 1)))))
	t.check(none != null and none.pick == null, "no pick reads back as none")
	var old := ViewCodec.view_to_dict(own)
	old.erase("pick")
	var from_old := ViewCodec.view_from_dict(JSON.parse_string(JSON.stringify(old)))
	t.check(from_old != null and from_old.pick == null,
		"a view from a 2.0 server, which sends no pick, is still read")


func _test_a_pick_on_its_way(t) -> void:
	t.section("picks online: the device shows a pick at once, and the server's after")

	var net := LoopbackNet.new(Lobby.new(SeededRng.new(5)))
	var remote := _started_table(net, 60)
	t.check(remote.pick_of() == null, "nothing picked yet")
	var first := _remote_sale(remote, 0)
	var second := _remote_sale(remote, 1)
	t.check(remote.submit(first).ok and remote.pick_of() == first,
		"a pick shows the moment it is sent, before the server answers")
	remote.poll(0.0)
	t.check(RemoteMatch.is_same_pick(remote.pick_of(), first) and remote.pick_of() != first,
		"then the server's view holds it, and it is the view's that shows")
	t.check(remote.waiting_for() == 1, "the table now waits on the one other person")
	remote.submit(second)
	t.check(remote.pick_of() == second, "a changed pick shows at once too")
	remote.poll(0.0)
	t.check(RemoteMatch.is_same_pick(remote.pick_of(), second), "and the server holds the change")

	var guest: LoopbackNet.Client = net.client(2)
	var view := _latest_view(guest)
	t.check(view != null and view.pick == null and not view.waiting_on.has(0),
		"the other person sees that the host has picked, not what")
	guest.send(Protocol.move_message(_sale_in(view.options), view))
	remote.poll(0.0)
	t.check(remote.turn() == 2 and remote.pick_of() == null, "the last pick plays the turn; no pick after")
	var lobby_game := _only_game(net)
	var played := ""
	for decision: Dictionary in lobby_game.decisions():
		if decision["seat"] == 0:
			played = decision["card"]
	t.check(played == String(second.card.id), "the server played the changed pick: %s" % played)

	# A pick the server refuses is not shown as made.
	var refused := remote.human_options()
	var illegal: Move = null
	for option in refused:
		if not option.is_legal():
			illegal = Move.legal(option.card, option.action, option.plan, option.uses_free_build)
			break
	if illegal != null:
		remote.submit(illegal)
		t.check(remote.pick_of() == illegal, "a pick the server will refuse shows while on its way")
		remote.poll(0.0)
		t.check(remote.pick_of() == null, "and is gone once it is refused")
	else:
		t.check(false, "the hand had a refused option to try")


func _test_when_a_pick_on_its_way_is_done_with(t) -> void:
	t.section("picks online: when a pick on its way stops being shown")

	var net := LoopbackNet.new(Lobby.new(SeededRng.new(6)))
	var remote := _started_table(net, 60)
	var here: Array[int] = [remote.age(), remote.turn(), remote.phase()]
	var sending := _remote_sale(remote, 0)

	remote._sending = sending
	remote._settle_sending(false, here)
	t.check(remote._sending == sending,
		"a view for someone else's pick, made before this one arrived, leaves it")
	remote._settle_sending(true, here)
	t.check(remote._sending == null, "the first view after a rejoin ends it: the server's word stands")
	remote._sending = sending
	var earlier: Array[int] = [remote.age(), remote.turn() - 1, remote.phase()]
	remote._settle_sending(false, earlier)
	t.check(remote._sending == null, "so does a new turn")
	remote._sending = sending
	remote._view.pick = sending
	remote._settle_sending(false, here)
	t.check(remote._sending == null, "and a view that holds it")

	var other := _remote_sale(remote, 1)
	t.check(RemoteMatch.is_same_pick(sending, sending) and not RemoteMatch.is_same_pick(sending, other)
			and not RemoteMatch.is_same_pick(sending, null) and not RemoteMatch.is_same_pick(null, null),
		"the same pick is the same card played the same way")
	var built := Move.legal(sending.card, Enums.ActionType.BUILD_STRUCTURE, sending.plan)
	t.check(not RemoteMatch.is_same_pick(sending, built), "a different action is a different pick")


func _test_the_hand_frames_the_pick(t) -> void:
	t.section("picks: the hand frames the card picked and says it can change")

	var game := Match.create_table(3, [0, 1, 2], _levels(3), 7)
	var options := game.human_options(0)
	var hand: HandView = HAND_SCENE.instantiate()
	_readier.make_ready(hand)
	hand.show_options(options)
	t.check(_framed(hand) == [] and _prompt(hand) == "Choose a card", "no pick: nothing framed")

	var pick := _sale(game, 0, 3)
	hand.show_options(options, pick)
	# Cards added after the hand was readied: the tree would ready them.
	_readier.make_ready(hand)
	var index := HandView.picked_group(HandView.group_by_card(options), pick)
	t.check(index >= 0 and _framed(hand) == [index], "the picked card, and only it, is framed")
	t.check(hand.pick() == pick, "the hand knows the pick")
	t.check(_prompt(hand) == "Your pick: %s, %s -- tap a card to change it"
			% [pick.card.title, CardDetailView.action_label(pick)],
		"and says what it is, and that it can change: %s" % _prompt(hand))
	var cards := hand.get_node("%Cards")
	t.check(cards.get_child_count() == HandView.group_by_card(options).size()
			and not (cards.get_child(index) as CardView).disabled,
		"every card is still there to tap, the picked one too")

	var opened: Array[CardData] = []
	hand.card_opened.connect(func(card: CardData, _moves: Array[Move]) -> void: opened.append(card))
	var other := 0 if index != 0 else 1
	(cards.get_child(other) as CardView).pressed.emit()
	t.check(opened.size() == 1 and opened[0] == (cards.get_child(other) as CardView).card(),
		"tapping another card opens it to pick instead")

	t.check(HandView.prompt_text(false, pick) == "Waiting for the other players",
		"with nothing to pick, the hand waits, pick or not")
	var stranger := Move.legal(load("res://Data/Cards/age3/palace.tres"), Enums.ActionType.DISCARD_FOR_COINS, null)
	t.check(HandView.picked_group(HandView.group_by_card(options), stranger) == -1
			and HandView.picked_group(HandView.group_by_card(options), null) == -1,
		"a pick of a card not held, or none, frames nothing")
	hand.free()


func _test_the_marks(t) -> void:
	t.section("picks: who is choosing and who has picked")

	var humans: Array[int] = [0, 1]
	var states := DecisionMark.states_for(3, humans, [1] as Array[int], Match.Phase.AWAITING_MOVE)
	t.check(states[0] == S.PICKED and states[1] == S.CHOOSING, "a person who picked, one still choosing")
	t.check(states[2] == S.NONE, "an AI never holds the table up: no mark")
	var everyone := DecisionMark.states_for(3, humans, [0, 1] as Array[int], Match.Phase.AWAITING_MOVE)
	t.check(everyone[0] == S.CHOOSING and everyone[1] == S.CHOOSING, "at the start of a turn, everyone chooses")
	var dig := DecisionMark.states_for(3, humans, [1] as Array[int], Match.Phase.AWAITING_DIG)
	t.check(dig[1] == S.CHOOSING and dig[0] == S.NONE,
		"while one person digs, only they are choosing; the other is not 'picked'")
	var seventh := DecisionMark.states_for(3, humans, [0] as Array[int], Match.Phase.AWAITING_SEVENTH)
	t.check(seventh[0] == S.CHOOSING and seventh[1] == S.NONE, "the same for Babylon's seventh card")
	var over := DecisionMark.states_for(3, humans, [] as Array[int], Match.Phase.FINISHED)
	t.check(over.values().all(func(state: int) -> bool: return state == S.NONE), "nothing once the game is over")
	var alone := DecisionMark.states_for(3, [0] as Array[int], [0] as Array[int], Match.Phase.AWAITING_MOVE)
	t.check(alone.size() == 3 and alone.values().all(func(state: int) -> bool: return state == S.NONE),
		"alone against the AI, never: there is no one to wait for")

	var mark := DecisionMark.new()
	t.check(not mark.visible and mark.state() == S.NONE, "a mark starts hidden")
	mark.show_state(S.CHOOSING)
	t.check(mark.visible and mark.value() == DecisionMark.CHOOSING_TEXT and mark.icon().icon_name == &"choosing"
			and mark.words() == DecisionMark.CHOOSING_WORDS, "Choosing, beside an hourglass")
	mark.show_state(S.PICKED)
	t.check(mark.visible and mark.value() == DecisionMark.PICKED_TEXT and mark.icon().icon_name == &"picked"
			and mark.words() == DecisionMark.PICKED_WORDS, "Picked, beside the check")
	mark.show_state(S.NONE)
	t.check(not mark.visible and mark.value().is_empty(), "and hidden again")
	mark.free()


func _test_the_table_draws_the_marks(t) -> void:
	t.section("picks: the table marks every board and strip, and keeps it through a redraw")

	var seats := SeatSnapshot.of_all(UiFixtures.finished_state(7, 3))
	var table: TableView = TABLE_SCENE.instantiate()
	_readier.make_ready(table)
	table.show_table(seats, 0)
	_readier.make_ready(table)
	var strip_seat := -1
	for seat in 7:
		if table.mode_of(seat) == TableView.Mode.COMPACT:
			strip_seat = seat
	var humans: Array[int] = [0, 1, strip_seat]
	table.show_decisions(DecisionMark.states_for(7, humans, [1] as Array[int], Match.Phase.AWAITING_MOVE))
	t.check(table.decision_of(0) == S.PICKED, "your own board")
	t.check(table.decision_of(1) == S.CHOOSING, "a full board")
	t.check(strip_seat > 0 and table.decision_of(strip_seat) == S.PICKED, "a strip")
	var ai_seat := -1
	for seat in range(1, 7):
		if not humans.has(seat):
			ai_seat = seat
			break
	t.check(ai_seat > 0 and table.decision_of(ai_seat) == S.NONE, "and not an AI's")
	var own: PlayerAreaView = table.get_node("%Own")
	t.check(own.decision().visible and own.decision().state() == S.PICKED, "drawn on the board itself")

	table.show_table(seats, 0)
	_readier.make_ready(table)
	t.check(table.decision_of(1) == S.CHOOSING and table.decision_of(strip_seat) == S.PICKED,
		"a redraw keeps the marks")
	table.show_decisions({})
	t.check(table.decision_of(0) == S.NONE and table.decision_of(1) == S.NONE, "and none clears them")
	table.free()


func _test_the_game_screen_online(t) -> void:
	t.section("picks online: the game screen frames your pick and marks who has picked")

	var net := LoopbackNet.new(Lobby.new(SeededRng.new(7)))
	var remote := _started_table(net, 60)
	var screen: GameController = GAME_SCENE.instantiate()
	screen.join_online(remote)
	_readier.make_ready(screen)
	var table: TableView = screen.get_node("%Table")
	_readier.make_ready(table)
	t.check(table.decision_of(0) == S.CHOOSING and table.decision_of(1) == S.CHOOSING,
		"at the start, both people are choosing")
	t.check(table.decision_of(2) == S.NONE, "the AI has no mark")

	var sale := _remote_sale(remote, 0)
	table.hand().choose(_offered(table.hand(), sale))
	t.check(table.hand().pick() != null and RemoteMatch.is_same_pick(table.hand().pick(), sale),
		"once you pick, the hand shows your pick at once")
	t.check(_framed(table.hand()).size() == 1, "framed")
	t.check(table.decision_of(0) == S.PICKED, "and your board says you have picked")
	screen._process(0.0)
	t.check(table.decision_of(0) == S.PICKED and table.decision_of(1) == S.CHOOSING
			and RemoteMatch.is_same_pick(table.hand().pick(), sale),
		"still, once the server's view has come")

	var guest: LoopbackNet.Client = net.client(2)
	var view := _latest_view(guest)
	guest.send(Protocol.move_message(_sale_in(view.options), view))
	screen._process(0.0)
	t.check(remote.turn() == 2 and table.hand().pick() == null and _framed(table.hand()).is_empty(),
		"the turn plays: a new hand, nothing picked")
	t.check(table.decision_of(0) == S.CHOOSING and table.decision_of(1) == S.CHOOSING,
		"and everyone is choosing again")
	screen.free()


func _test_alone_against_the_ai_nothing_shows(t) -> void:
	t.section("picks: alone against the AI, no marks and no pick to change")

	UiFixtures.fresh_settings()
	var setup := MatchSetup.new()
	setup.player_count = 4
	setup.seed_value = 5
	var screen: GameController = GAME_SCENE.instantiate()
	screen.configure(setup)
	_readier.make_ready(screen)
	var table: TableView = screen.get_node("%Table")
	_readier.make_ready(table)
	var marked := false
	for seat in 4:
		marked = marked or table.decision_of(seat) != DecisionMark.State.NONE
	t.check(not marked, "no seat is marked")
	var game := screen.game()
	table.hand().choose(_offered(table.hand(), _sale(game, Match.THE_HUMAN, 0)))
	t.check(game.turn() == 2 and table.hand().pick() == null, "the pick plays the turn; nothing is left to change")
	screen.free()


func _test_the_picked_look(t) -> void:
	t.section("theme: the picked card's frame")

	t.check(THEME.get_type_variation_base(&"PickedArtButton") == &"ArtButton",
		"a variation of a card's own look, so it keeps the dim")
	var normal := THEME.get_stylebox(&"normal", &"ArtButton") as StyleBoxFlat
	for state: StringName in [&"normal", &"pressed", &"hover", &"hover_pressed", &"disabled"]:
		var box := THEME.get_stylebox(state, &"PickedArtButton") as StyleBoxFlat
		t.check(box != null and normal != null and box.expand_margin_left > normal.expand_margin_left
				and box.border_width_left > normal.border_width_left
				and box.border_color.get_luminance() >= normal.border_color.get_luminance()
				and box.expand_margin_left > box.border_width_left and box.get_minimum_size() == Vector2.ZERO,
			"%s: wider and as bright or brighter, the dark line kept, no layout moved" % state)
	t.check(THEME.has_icon(&"choosing", &"GameIcons") and THEME.has_icon(&"picked", &"GameIcons"),
		"the marks' icons")
	var card: CardView = load("res://Scenes/Components/card.tscn").instantiate()
	card.set_picked(true)
	t.check(card.is_picked() and card.theme_type_variation == CardView.PICKED_VARIATION, "a card takes it")
	card.set_picked(false)
	t.check(not card.is_picked() and card.theme_type_variation == CardView.VARIATION, "and gives it back")
	card.free()


# --- helpers ------------------------------------------------------------------

func _levels(count: int) -> Array:
	var levels := []
	for seat in count:
		levels.append(MEDIUM)
	return levels


## Selling the card at `index` of `seat`'s hand: always legal.
func _sale(game: Match, seat: int, index: int) -> Move:
	var sales: Array[Move] = []
	for option in game.human_options(seat):
		if option.action == Enums.ActionType.DISCARD_FOR_COINS:
			sales.append(option)
	return sales[index] if index < sales.size() else null


func _remote_sale(remote: RemoteMatch, index: int) -> Move:
	var sales: Array[Move] = []
	for option in remote.human_options():
		if option.action == Enums.ActionType.DISCARD_FOR_COINS:
			sales.append(option)
	return sales[index] if index < sales.size() else null


func _sale_in(options: Array[Move]) -> Move:
	for option in options:
		if option.action == Enums.ActionType.DISCARD_FOR_COINS:
			return option
	return null


## The hand's own copy of `move`: `choose()` plays only a move it was offered.
func _offered(hand: HandView, move: Move) -> Move:
	for option in hand.options():
		if RemoteMatch.is_same_pick(option, move):
			return option
	return null


## The indexes of the hand's framed cards.
func _framed(hand: HandView) -> Array[int]:
	var framed: Array[int] = []
	var cards := hand.get_node("%Cards")
	for index in cards.get_child_count():
		if (cards.get_child(index) as CardView).is_picked():
			framed.append(index)
	return framed


func _prompt(hand: HandView) -> String:
	return (hand.get_node("%Prompt") as Label).text


## A 3-seat table on `net`: client 1 hosts at seat 0, client 2 joins at seat
## 1, an Easy AI at seat 2; started, and client 1's game handed over.
func _started_table(net: LoopbackNet, timer: int) -> RemoteMatch:
	var host: LoopbackNet.Client = net.client(1)
	var guest: LoopbackNet.Client = net.client(2)
	host.send(TableProtocol.create_message("Hieu", 3, timer, ["open", "EASY"] as Array[String]))
	var code := ""
	for received in host.poll():
		if received.type == TableProtocol.TYPE_TABLE:
			code = received.table["code"]
	guest.send(TableProtocol.join_message(code, "Lan"))
	host.send(TableProtocol.start_message())
	var table := {}
	var first: Protocol.Received = null
	for received in host.poll():
		if received.type == TableProtocol.TYPE_TABLE:
			table = received.table
		elif received.type == Protocol.TYPE_VIEW and first == null:
			first = received
	return RemoteMatch.joined(host, first.view, table, first.seconds_left, 0.0)


func _latest_view(client: LoopbackNet.Client) -> SeatView:
	var latest: SeatView = null
	for received in client.poll():
		if received.type == Protocol.TYPE_VIEW:
			latest = received.view
	return latest


func _only_game(net: LoopbackNet) -> Match:
	var lobby: Lobby = net._lobby
	for code: String in lobby._tables:
		return (lobby._tables[code] as Table).game()
	return null
