class_name SeatView
extends RefCounted

## What one seat may know of a game in progress (session ON2): the only thing
## the server sends a device, turned into text by `ViewCodec` and `Protocol`.
##
## ## What a seat may know
##
## Everything on the table: every board, its stages, coins, tokens and city,
## which seats are people, and which of them still owe a decision. Of its
## own: its hand, what it may do with each card and every way to pay, the
## Olympia notice, and the seventh card or the dig when they are its own.
## Once the game is over, the standings.
##
## And nothing else. Never another seat's hand, never the discard pile --
## except the cards a digging Halicarnassus seat may take, and only to it --
## and never the seed, which would rebuild every hand. The seed is not even a
## field here, so nothing downstream can leak it by accident.
##
## ## Face down is face down
##
## The rulebook plays three kinds of card face down: a card sold, the sixth
## turn's leftover, and the card tucked under a board for a wonder stage
## (2nd edition rulebook, *Overview of an Age*). `events_for()` blanks which card it was in any
## other seat's events; the seat itself still sees its own.
##
## A view is built on the server from the live `Match` and is read-only data
## after that: nothing in it refers back into the game.

var seat := 0
var player_count := 0
var humans: Array[int] = []
var age := 0
var turn := 0
var phase: Match.Phase = Match.Phase.AWAITING_MOVE
var waiting_on: Array[int] = []

## Every seat's board, public to everyone, in seat order.
var seats: Array[SeatSnapshot] = []

## This seat's own hand, in hand order.
var hand: Array[CardData] = []

## While this seat owes a move: `Match.human_options()` -- every card against
## every action, refused ones with their reason, in the order `HandView`
## groups by. `ways` runs beside it: for each option, every way to pay it
## (`Match.ways_to_pay()`), empty for a refused one.
var options: Array[Move] = []
var ways: Array = []
var notice := ""

## This seat's own pick for the turn, which it may still change
## (`Match.pick_of()`); null before it picks. Never another seat's: who else
## has picked is `waiting_on`, and what they picked is face down until the
## turn plays.
var pick: Move = null

## While this seat holds Babylon Night's seventh card, else null and empty.
var seventh_card: CardData = null
var seventh_options: Array[Move] = []
var seventh_ways: Array = []

## While this seat is digging: the cards on offer from the discard pile.
var dig: Array[CardData] = []

## Once the game is over, else null.
var standings: Standings = null

## Leaders expansion (LD7c). Recruited leaders are public, on each board's
## snapshot; everything here is this seat's own and face down to the others.
var leaders_on := false
## Its leader hand, always; its draft hand while drafting; its options while
## recruiting -- every leader against every action, refused ones with why.
var leader_hand: Array[LeaderData] = []
var draft_hand: Array[LeaderData] = []
var recruit_options: Array[LeaderMove] = []
## While it owes Roma Night's extra recruit: each hand leader as a recruit,
## refused ones with why (LD8c), so a device can price them without the game.
var extra_recruit_options: Array[LeaderMove] = []
## Whether it owes Roma Night's extra recruit (from `leader_hand`) or Abu
## Simbel's burial (from its recruited leaders) now.
var owes_extra_recruit := false
var owes_burial := false
## The leaders it buried. Others see only how many (`SeatSnapshot.buried_count`).
var buried: Array[LeaderData] = []


## `for_seat`'s view of `game` as it stands.
static func of(game: Match, for_seat: int) -> SeatView:
	var view := SeatView.new()
	view.seat = for_seat
	view.player_count = game.player_count()
	view.humans = game.human_seats()
	view.age = game.age()
	view.turn = game.turn()
	view.phase = game.phase()
	view.waiting_on = game.waiting_on()
	view.seats = game.snapshots()
	view.hand = game.hand_of(for_seat)
	view.standings = game.standings()
	# An AI seat is offered nothing: `Match` refuses it every option, notice
	# and prompt, so no check of its own is needed here.
	view.options = game.human_options(for_seat)
	view.ways = _ways(game, view.options, for_seat)
	view.notice = game.free_build_notice(for_seat)
	view.pick = game.pick_of(for_seat)
	# `seventh_options()` and `pending_dig()` answer anyone who asks, so the
	# seat is checked here.
	if game.seventh_seat() == for_seat:
		view.seventh_card = game.seventh_card()
		view.seventh_options = game.seventh_options()
		view.seventh_ways = _ways(game, view.seventh_options, for_seat)
	var pending := game.pending_dig()
	if game.phase() == Match.Phase.AWAITING_DIG and pending.seat == for_seat:
		view.dig = pending.options.duplicate()
	if game.leaders_on():
		view.leaders_on = true
		view.leader_hand = game.leader_hand_of(for_seat)
		view.buried = game.buried_of(for_seat)
		# `Match` offers these to a human seat only, so an AI seat gets none.
		view.draft_hand = game.draft_hand(for_seat)
		view.recruit_options = game.recruit_options(for_seat)
		view.extra_recruit_options = game.extra_recruit_options(for_seat)
		var owes := game.waiting_on().has(for_seat)
		view.owes_extra_recruit = owes and game.phase() == Match.Phase.AWAITING_EXTRA_RECRUIT
		view.owes_burial = owes and game.phase() == Match.Phase.AWAITING_BURIAL
	return view


## `events` as `for_seat` may see them: the same events in the same order,
## with the card blanked (null) wherever another seat sold a card, dropped
## its leftover or tucked one under its board.
static func events_for(for_seat: int, events: Array[GameEvent]) -> Array[GameEvent]:
	var seen: Array[GameEvent] = []
	for event: GameEvent in events:
		# A leader sold, returned to the box, or tucked under a board is face
		# down too (LD7c). Checked first: these events carry no card, so the
		# rule below would pass them through untouched.
		if event.seat != for_seat and event.leader != null and event.kind in [GameEvent.Kind.LEADER_SOLD,
				GameEvent.Kind.LEADER_RETURNED, GameEvent.Kind.WONDER_STAGE_BUILT]:
			var blank := GameEvent.new()
			blank.kind = event.kind
			blank.seat = event.seat
			blank.other_seat = event.other_seat
			blank.amount = event.amount
			seen.append(blank)
			continue
		if event.seat == for_seat or event.card == null:
			seen.append(event)
		elif event.kind == GameEvent.Kind.CARD_DISCARDED:
			seen.append(GameEvent.card_discarded(event.seat, null, event.amount))
		elif event.kind == GameEvent.Kind.WONDER_STAGE_BUILT:
			seen.append(GameEvent.wonder_stage_built(event.seat, null, event.amount))
		else:
			seen.append(event)
	return seen


## For each option, every way to pay it; none for a refused one.
static func _ways(game: Match, moves: Array[Move], for_seat: int) -> Array:
	var all := []
	for move: Move in moves:
		if move.is_legal():
			all.append(game.ways_to_pay(move, for_seat))
		else:
			all.append([] as Array[Move])
	return all
