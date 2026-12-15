class_name Match
extends RefCounted

## One game in progress: one or more human seats among AI seats.
##
## This is the turn loop from docs/14 turned inside out. `AiArena` runs a whole
## game in one call, which is right for measuring the AI and wrong for a
## person: a person has to be asked, and the loop has to stop and wait. So the
## loop is a state machine that stops wherever a human owes a decision and
## carries on when it gets one.
##
## It is a `RefCounted`, not a node, for the same reason Core is: everything
## here can be played through headless, and is. The node that puts it on screen
## is `GameController`, which holds one of these and nothing of its own.
##
## ## The turn, in the order Core requires it
##
##   1. `GameState.begin_turn()` -- done when a turn *starts*, before the humans
##      are asked, because their options are read off the budget it opens.
##   2. Every human seat picks, in any order, and may pick again until the
##      last pick is in; then every AI seat calls `AiPlayer.choose()`.
##   3. `TurnResolver.resolve()`.
##   4. Any dig through the discard pile. An AI seat settles its own at once;
##      a human's stops the loop until `complete_dig()`.
##   5. Advance the turn. After the sixth: Babylon Night's seventh card, as a
##      turn of its own (`begin_turn()`, then `TurnResolver.resolve_seventh()`;
##      a human's stops the loop until `complete_seventh()`), then
##      `ConflictResolver.resolve_age()` and the next age's deal; after Age
##      III, the game is over.
##
## Steps 1 and 4 are the two a naive loop gets wrong: the first because it
## looks like setup and is a rule, the second because the turn *looks*
## finished when it is not.
##
## ## Replaying
##
## Built exactly like `AiArena` -- the same board draw, the same deal from
## `GameState.rng`, the same per-seat generator for each AI -- and the tests
## hold it to that: a Match whose human seat is played by an AI reproduces
## `AiArena.play()` for the same seed, move for move. A game is therefore fully
## described by its seed and the humans' choices, which is what the log keeps.
##
## ## Several humans (session ON1)
##
## Every function a human calls takes the seat last, and leaves it out --
## `THE_HUMAN` -- only when there is one human, as in single-player. On a table
## of several humans a call without a seat is refused, so a forgotten argument
## can never show one player another's hand.

## The last four belong to the Leaders expansion (LD7a): the selection draft,
## the recruitment turn at each age's start, Roma Night's extra recruit and
## Abu Simbel's burial. Added at the end, so the others keep their numbers.
enum Phase { AWAITING_MOVE, AWAITING_SEVENTH, AWAITING_DIG, FINISHED,
	AWAITING_DRAFT, AWAITING_RECRUIT, AWAITING_EXTRA_RECRUIT, AWAITING_BURIAL }

## What follows once the decisions owed after a turn are settled: the next
## turn (or the age's end), or -- after a recruitment turn -- the age's first.
enum After { CLOSE_TURN, START_PLAY }

## How `act_for()` decides for a seat: the turn timer ran out, or the AI is
## standing in for a player who dropped.
enum Proxy { TIMEOUT, STAND_IN }

const LAST_AGE := 3

## Every board side, by id -- the draw in `wonders_for()`, and the only ids
## `ViewCodec` will look a board up by.
const WONDER_IDS: Array[String] = ["alexandria_a", "alexandria_b", "babylon_a", "babylon_b",
	"ephesos_a", "ephesos_b", "gizah_a", "gizah_b", "halikarnassos_a",
	"halikarnassos_b", "olympia_a", "olympia_b", "rhodos_a", "rhodos_b"]

## The Leaders expansion's boards, drawn only in a Leaders game, as the arena
## draws them.
const LEADERS_WONDER_IDS: Array[String] = ["roma_a", "roma_b", "abusimbel_a", "abusimbel_b"]

## The seat argument's default: the only human seat.
const THE_HUMAN := -1

## The stand-in plays a dropped seat at Medium, so its player comes back to a
## fair position -- neither thrown away nor played better than they would.
const STAND_IN_LEVEL := AiPlayer.Difficulty.MEDIUM

var _state: GameState = null
## The human seats, lowest first.
var _humans: Array[int] = []
## One per seat: an `AiPlayer`, or null for a human.
var _players: Array = []
## One per human seat: the `AiPlayer` that `act_for(seat, STAND_IN)` asks.
var _stand_ins := {}
var _catalogue: Array[CardData] = []
var _phase: Phase = Phase.AWAITING_MOVE
var _pending_dig: PendingFreeBuild = null
var _seed := 0

## This turn's picks so far, human seat to `Move`. A seat may pick again until
## the last is in; the turn resolves then.
var _picks := {}
var _seventh_card: CardData = null
var _seventh_seat := -1
var _seventh_options: Array[Move] = []

## Every seat's difficulty, as created; and the humans' decisions so far, in
## the form `SavedGame` stores them. Together with the seed they are the game.
var _levels: Array = []
var _decisions: Array[Dictionary] = []

## The Leaders expansion's part (LD7a); null in a game without it.
var _leaders: MatchLeaders = null
## The decisions owed after a turn, in the arena's order -- digs, Roma's extra
## recruits, Abu Simbel's burials -- each {"kind", "seat"} and a dig's
## "pending". An AI's is settled at once; a human's stops the loop.
var _queue: Array[Dictionary] = []
var _after: After = After.CLOSE_TURN


## A new game with one human seat, dealt and waiting for its first move.
## `levels` holds a difficulty for every seat; the human's entry is ignored.
## Returns null for a table the rules do not allow.
static func create(count: int, human_seat: int, levels: Array, seed_value: int) -> Match:
	return create_table(count, [human_seat], levels, seed_value)


## A new game with any set of human seats, at least one; the humans' entries
## in `levels` are ignored. Returns null for a table the rules do not allow,
## an empty set, a seat named twice or a seat off the table. With
## `leaders_on` it is a Leaders game, which starts in the draft (LD7a).
static func create_table(count: int, human_seats: Array, levels: Array, seed_value: int,
		leaders_on: bool = false) -> Match:
	if count < Enums.MIN_PLAYERS or count > Enums.MAX_PLAYERS or levels.size() != count:
		return null
	if human_seats.is_empty():
		return null
	var humans: Array[int] = []
	for seat: Variant in human_seats:
		if not seat is int or seat < 0 or seat >= count or humans.has(seat):
			return null
		humans.append(seat)
	humans.sort()

	# Not `match`: that is a GDScript keyword.
	var game := Match.new()
	game._seed = seed_value
	game._humans = humans
	game._levels = levels.duplicate()
	game._catalogue = DeckBuilder.load_all_cards()
	game._state = GameState.create(wonders_for(count, seed_value, leaders_on),
		SeededRng.new(seed_value), leaders_on)
	var leader_ais: Array = []
	var leader_stand_ins := {}
	for seat in count:
		# Each seat its own generator, derived as the arena derives it, so a
		# difficulty can change without changing what anybody is dealt. A
		# human seat's goes to its stand-in, so a game every human sits out at
		# Medium is the arena's. A seat's LeaderAi shares it, as the arena's.
		var rng := SeededRng.new(seed_value * 1000 + seat)
		if humans.has(seat):
			game._players.append(null)
			game._stand_ins[seat] = AiPlayer.new(AiWeights.default(), STAND_IN_LEVEL, rng)
			leader_ais.append(null)
			leader_stand_ins[seat] = LeaderAi.new(AiWeights.default(), STAND_IN_LEVEL, rng)
		else:
			var level := int(levels[seat]) as AiPlayer.Difficulty
			game._players.append(AiPlayer.new(AiWeights.default(), level, rng))
			leader_ais.append(LeaderAi.new(AiWeights.default(), level, rng))
	if leaders_on:
		game._leaders = MatchLeaders.new(leader_ais, leader_stand_ins)
		LeaderDeal.deal(game._state, LeaderDeal.load_standard())
		game._phase = Phase.AWAITING_DRAFT
		return game
	game._start_age(1)
	return game


## One board per seat: all fourteen sides shuffled on the seed, never two faces
## of one city -- with the Leaders boards too in a Leaders game. The arena's
## draw, kept identical so that a seed means the same table in both.
static func wonders_for(count: int, seed_value: int, leaders_on: bool = false) -> Array[WonderData]:
	var ids := WONDER_IDS.duplicate()
	if leaders_on:
		ids.append_array(LEADERS_WONDER_IDS)
	SeededRng.new(seed_value).shuffle(ids)
	var chosen: Array[WonderData] = []
	var used := {}
	for id: String in ids:
		if chosen.size() >= count:
			break
		var city := id.substr(0, id.rfind("_"))
		if used.has(city):
			continue
		used[city] = true
		chosen.append(load("res://Data/Wonders/%s.tres" % id))
	return chosen


# --- what the controller reads ------------------------------------------------

func phase() -> Phase:
	return _phase


## The only human seat, for single-player; -1 on a table of several.
func human_seat() -> int:
	return _humans[0] if _humans.size() == 1 else -1


func human_seats() -> Array[int]:
	return _humans.duplicate()


## The human seats that owe a decision now, lowest first: while a move is
## awaited, those that have not picked; while a dig or a seventh card is, its
## seat; none once the game is over.
func waiting_on() -> Array[int]:
	var seats: Array[int] = []
	match _phase:
		Phase.AWAITING_MOVE:
			for seat in _humans:
				if not _picks.has(seat):
					seats.append(seat)
		Phase.AWAITING_DIG:
			seats.append(_pending_dig.seat)
		Phase.AWAITING_SEVENTH:
			seats.append(_seventh_seat)
		Phase.AWAITING_DRAFT:
			for seat in _humans:
				if not _leaders.picks.has(seat):
					seats.append(seat)
		Phase.AWAITING_RECRUIT:
			for seat in _humans:
				if not _leaders.picks.has(seat) and not _state.seat_at(seat).leader_hand.is_empty():
					seats.append(seat)
		Phase.AWAITING_EXTRA_RECRUIT, Phase.AWAITING_BURIAL:
			seats.append(int(_queue[0]["seat"]))
	return seats


# --- the Leaders expansion, what the controller reads (LD7a) -------------------

func leaders_on() -> bool:
	return _leaders != null


## A human seat's draft hand while AWAITING_DRAFT, in order; empty otherwise.
func draft_hand(seat := THE_HUMAN) -> Array[LeaderData]:
	var who := _seat_of(seat)
	if _phase != Phase.AWAITING_DRAFT or who < 0:
		return [] as Array[LeaderData]
	return MatchLeaders.draft_hand(_state, who)


## Every leader in a human seat's hand against every action, legal or not,
## while AWAITING_RECRUIT; empty otherwise.
func recruit_options(seat := THE_HUMAN) -> Array[LeaderMove]:
	var who := _seat_of(seat)
	if _phase != Phase.AWAITING_RECRUIT or who < 0:
		return [] as Array[LeaderMove]
	return MatchLeaders.recruit_options(_state, who)


## Roma Night's extra recruit (LD8a): each leader in the waiting seat's hand,
## checked as a recruit -- refused ones carry why, as `recruit_options()`.
## Empty when that seat owes no extra recruit now.
func extra_recruit_options(seat := THE_HUMAN) -> Array[LeaderMove]:
	var who := _seat_of(seat)
	if _phase != Phase.AWAITING_EXTRA_RECRUIT or who < 0 or int(_queue[0]["seat"]) != who:
		return [] as Array[LeaderMove]
	var options: Array[LeaderMove] = []
	for leader in _state.seat_at(who).leader_hand:
		options.append(RecruitResolver.check(_state, who, leader, LeaderMove.Action.RECRUIT))
	return options


## The move a human seat has picked this turn and may still change
## (2026-10-25, the owner: show who has picked, and let them change it); null
## before it picks, once the turn resolves, and outside a move. Refused like
## every other seat's question: an AI seat, or no seat on a table of several,
## gets null.
func pick_of(seat := THE_HUMAN) -> Move:
	var who := _seat_of(seat)
	if _phase != Phase.AWAITING_MOVE or who < 0:
		return null
	return _picks.get(who)


func player_count() -> int:
	return _state.player_count()


func levels() -> Array:
	return _levels.duplicate()


## How many decisions `decisions()` would give, without copying them (ON6:
## the server checks it after every message to know when to save a table).
func decision_count() -> int:
	return _decisions.size()


## Every human seat's decisions so far, oldest first -- only the ones that
## were accepted, a turn's moves once it resolves, in seat order.
## `SavedGame.of()` reads them; see there for their shape.
func decisions() -> Array[Dictionary]:
	return _decisions.duplicate(true)


func seed_value() -> int:
	return _seed


func age() -> int:
	return _state.age


func turn() -> int:
	return _state.turn


## Every seat, frozen, for the table to draw.
func snapshots() -> Array[SeatSnapshot]:
	return SeatSnapshot.of_all(_state)


## A copy of any seat's hand, in hand order. `SeatView` decides who may see
## it; everything else about a hand is only offered to its own seat.
func hand_of(seat: int) -> Array[CardData]:
	return _state.seat_at(seat).hand.duplicate()


## A copy of any seat's leader hand and its buried leaders, both face down.
## `SeatView` decides who may see them (LD7c).
func leader_hand_of(seat: int) -> Array[LeaderData]:
	return _state.seat_at(seat).leader_hand.duplicate()


func buried_of(seat: int) -> Array[LeaderData]:
	return _state.seat_at(seat).buried.duplicate()


## Every card in a human seat's hand against every action, legal or not, in
## hand order -- the refused ones carry their reason, which is what the hand
## shows. A build Olympia waives is simply free, flagged `uses_free_build`.
## Empty when that seat is not being asked for a move; offered still after
## it has picked, since it may pick again until the turn resolves.
##
## The order is a contract: each card's **build comes first**, because
## `HandView` groups the options by card held -- two copies of one card are
## one `CardData` -- by starting a new group at each build.
func human_options(seat := THE_HUMAN) -> Array[Move]:
	var options: Array[Move] = []
	var who := _seat_of(seat)
	if _phase != Phase.AWAITING_MOVE or who < 0:
		return options
	var validator := MoveValidator.new(_state, who)
	for card: CardData in _state.seat_at(who).hand:
		for action: Enums.ActionType in MoveValidator.ALL_ACTIONS:
			options.append(validator.check(card, action))
	return options


## Every way a human seat may pay for one of its options -- from
## `human_options()` or `seventh_options()` -- each a legal move to hand back
## to `submit()` or `complete_seventh()`, most to the left first (PL2b). One
## when there is nothing to choose: nothing bought, or one way to buy it.
## None for a refused move, or when that seat is not being asked about it.
func ways_to_pay(move: Move, seat := THE_HUMAN) -> Array[Move]:
	var none: Array[Move] = []
	var who := _seat_of(seat)
	if move == null or who < 0:
		return none
	match _phase:
		Phase.AWAITING_MOVE:
			pass
		Phase.AWAITING_SEVENTH:
			if who != _seventh_seat or move.card != _seventh_card:
				return none
		_:
			return none
	return MoveValidator.new(_state, who).ways_to_pay(move.card, move.action)


## What a human seat must be told before choosing, or "" for nothing: Olympia
## Night's first- or sixth-turn free build. The owner asked for a notice
## because nothing else on the table shows it, and because the ruling makes
## it use-or-lose -- a wonder stage or a sale that turn gives it up.
func free_build_notice(seat := THE_HUMAN) -> String:
	var who := _seat_of(seat)
	if _phase != Phase.AWAITING_MOVE or who < 0:
		return ""
	if not MoveValidator.new(_state, who).waives_this_turn():
		return ""
	var which := "first" if _state.turn == 1 else "last"
	return ("This is the %s turn of the age: Olympia builds the card you build this "
		+ "turn for free, with no resources needed. Using the card for a Wonder "
		+ "stage, or selling it, gives that up.") % which


## The dig on offer while the phase is AWAITING_DIG, else null.
func pending_dig() -> PendingFreeBuild:
	return _pending_dig


## The result, once the game is over; null before.
func standings() -> Standings:
	return Standings.of(_state) if _phase == Phase.FINISHED else null


## The live state. For tests and diagnostics: the table is drawn from
## `snapshots()`, and nothing outside this class may change what this returns.
func state() -> GameState:
	return _state


# --- what the controller does -------------------------------------------------

## A human seat's move for this turn, replacing any it picked before. Until
## every human seat has picked, that is all it does: the report is `ok` with
## no events, and `waiting_on()` says who is left. The last pick resolves the
## whole turn -- every AI seat chooses then -- and carries on as far as it
## can: to the next turn, to a human's dig or seventh card, or to the end.
##
## A refused move changes nothing, and the seat is simply asked again. It is
## checked on arrival, against the seat's own hand and coins, so one seat's
## bad move can never undo the others' picks.
func submit(move: Move, seat := THE_HUMAN) -> TurnReport:
	if _phase != Phase.AWAITING_MOVE:
		return TurnReport.rejected(["not waiting for a move"])
	var who := _seat_of(seat)
	if who < 0:
		return TurnReport.rejected(["that is not a human seat"])
	if move == null or not move.is_legal():
		return TurnReport.rejected(["that move is not legal"])
	var checked := MoveValidator.new(_state, who).check(move.card, move.action, move.plan)
	if not checked.is_legal():
		return TurnReport.rejected(["that move is not legal: " + checked.describe()])

	_picks[who] = move
	if not waiting_on().is_empty():
		return TurnReport.new()
	var choices := {}
	for other in player_count():
		choices[other] = _picks[other] if _picks.has(other) \
			else (_players[other] as AiPlayer).choose(_state, other)
	var picked := _picks
	_picks = {}
	var report := _resolve(choices)
	if report.ok:
		for human in _humans:
			_decisions.append(SavedGame.move_decision(human, picked[human]))
	return report


## What its seat may do with Babylon Night's seventh card, while
## AWAITING_SEVENTH: every action, the refused ones with their reason.
##
## The card is played as a turn of its own, after the sixth has resolved and
## its digs are settled, and that turn has begun -- so these are judged against
## the very position `complete_seventh()` resolves against, with the sixth
## turn's income spendable and the neighbours' sixth-turn builds for sale.
func seventh_options() -> Array[Move]:
	if _phase != Phase.AWAITING_SEVENTH:
		return [] as Array[Move]
	return _seventh_options.duplicate()


## The card the seventh-card choice is about, while AWAITING_SEVENTH.
func seventh_card() -> CardData:
	return _seventh_card if _phase == Phase.AWAITING_SEVENTH else null


## The human seat holding the seventh card while AWAITING_SEVENTH, else -1.
func seventh_seat() -> int:
	return _seventh_seat if _phase == Phase.AWAITING_SEVENTH else -1


## What to do with the seventh card, or null to leave it -- it is then
## discarded for nothing, as it would have been without the stage. Then the
## age ends. Refused from any seat but the one holding it; a move the position
## does not allow is refused too, and the seat is asked again.
func complete_seventh(move: Move, seat := THE_HUMAN) -> TurnReport:
	if _phase != Phase.AWAITING_SEVENTH:
		return TurnReport.rejected(["no seventh card is waiting"])
	if _seat_of(seat) != _seventh_seat:
		return TurnReport.rejected(["the seventh card is not that seat's"])
	if move != null and move.card != _seventh_card:
		return TurnReport.rejected(["that is not the seventh card"])
	var result := TurnResolver.resolve_seventh(_state, _seventh_seat, move)
	if not result.ok:
		return TurnReport.rejected(result.errors)
	_decisions.append(SavedGame.seventh_decision(_seventh_seat, _seventh_card, move))
	_seventh_card = null
	_seventh_seat = -1
	_seventh_options = []
	var report := TurnReport.new()
	report.events.append_array(result.events)
	_end_age(report)
	return report


## Settles a human seat's dig: one of `pending_dig().options`, or null to
## decline, which the rulebook allows. Refused from any seat but the digger's.
## Then the turn closes as `submit()` would have.
func complete_dig(card: CardData, seat := THE_HUMAN) -> TurnReport:
	if _phase != Phase.AWAITING_DIG:
		return TurnReport.rejected(["no dig is waiting"])
	var who := _pending_dig.seat
	if _seat_of(seat) != who:
		return TurnReport.rejected(["the dig is not that seat's"])
	if card != null and not _pending_dig.options.has(card):
		return TurnReport.rejected(["that card is not on offer"])
	var result := TurnResolver.complete_free_build(_state, who, card)
	if not result.ok:
		return TurnReport.rejected(result.errors)
	_decisions.append(SavedGame.dig_decision(who, card))
	var report := TurnReport.new()
	report.events.append_array(result.events)
	_pending_dig = null
	_queue.pop_front()
	_run_queue(report)
	return report


## A human seat's draft pick for this round, replacing any before. The last
## human pick resolves the round, every AI seat choosing then; after the
## fourth, Age I begins with its recruitment turn.
func draft_pick(leader: LeaderData, seat := THE_HUMAN) -> TurnReport:
	if _phase != Phase.AWAITING_DRAFT:
		return TurnReport.rejected(["not drafting"])
	var who := _seat_of(seat)
	if who < 0:
		return TurnReport.rejected(["that is not a human seat"])
	if leader == null or not leader in _state.seat_at(who).draft_hand:
		return TurnReport.rejected(["that leader is not in the hand"])
	_leaders.picks[who] = leader
	if not waiting_on().is_empty():
		return TurnReport.new()
	var picked := _leaders.picks
	var result := _leaders.resolve_draft_round(_state)
	_leaders.picks = {}
	if not result.ok:
		return TurnReport.rejected(result.errors)
	for human in _humans:
		_decisions.append(LeaderDecisions.draft(human, picked[human]))
	var report := TurnReport.new()
	if LeaderDraft.is_done(_state):
		_start_age(1, report)
	return report


## A human seat's leader for the recruitment turn, replacing any before. The
## last human pick resolves the turn, every AI seat choosing then; what it
## owes is settled, and the age's first turn begins.
func recruit(move: LeaderMove, seat := THE_HUMAN) -> TurnReport:
	if _phase != Phase.AWAITING_RECRUIT:
		return TurnReport.rejected(["not recruiting"])
	var who := _seat_of(seat)
	if who < 0 or not waiting_on().has(who) and not _leaders.picks.has(who):
		return TurnReport.rejected(["that seat has no leader to play"])
	if move == null:
		return TurnReport.rejected(["no leader chosen"])
	var checked := RecruitResolver.check(_state, who, move.leader, move.action, move.plan)
	if not checked.is_legal():
		return TurnReport.rejected(["that is not legal: " + checked.describe()])
	_leaders.picks[who] = checked
	if not waiting_on().is_empty():
		return TurnReport.new()
	var report := TurnReport.new()
	if not _resolve_recruitment(report):
		return TurnReport.rejected(report.errors)
	return report


## Roma Night's extra recruit for its human seat: a leader from its hand, or
## null to decline. Refused from any other seat, and when it cannot be paid.
func complete_extra_recruit(leader: LeaderData, seat := THE_HUMAN) -> TurnReport:
	if _phase != Phase.AWAITING_EXTRA_RECRUIT:
		return TurnReport.rejected(["no extra recruit is waiting"])
	var who := int(_queue[0]["seat"])
	if _seat_of(seat) != who:
		return TurnReport.rejected(["the extra recruit is not that seat's"])
	var result := LeaderStages.complete_extra_recruit(_state, who, leader)
	if not result.ok:
		return TurnReport.rejected(result.errors)
	_decisions.append(LeaderDecisions.extra_recruit(who, leader))
	var report := TurnReport.new()
	report.events.append_array(result.events)
	_queue.pop_front()
	_queue_digs_first(result)
	_run_queue(report)
	return report


## Abu Simbel's burial for its human seat: one of its recruited leaders.
## Required, so null is refused, as is any other seat.
func complete_burial(leader: LeaderData, seat := THE_HUMAN) -> TurnReport:
	if _phase != Phase.AWAITING_BURIAL:
		return TurnReport.rejected(["no burial is waiting"])
	var who := int(_queue[0]["seat"])
	if _seat_of(seat) != who:
		return TurnReport.rejected(["the burial is not that seat's"])
	var result := LeaderStages.complete_burial(_state, who, leader)
	if not result.ok:
		return TurnReport.rejected(result.errors)
	_decisions.append(LeaderDecisions.burial(who, leader))
	var report := TurnReport.new()
	_queue.pop_front()
	_run_queue(report)
	return report


## Makes the decision a human seat owes on its behalf, through the call the
## seat would have made, so it is checked and recorded like the seat's own.
## `TIMEOUT` sells the leftmost card in the hand as the hand shows it, sells
## the seventh card, and declines a dig -- the same rule as a pick, and a dig
## is optional. `STAND_IN` asks the seat's Medium AI. Refused when the seat
## owes nothing.
func act_for(seat: int, how: Proxy) -> TurnReport:
	var who := _seat_of(seat)
	if who < 0 or not waiting_on().has(who):
		return TurnReport.rejected(["that seat owes no decision"])
	var stand_in: AiPlayer = _stand_ins[who]
	var standing := how == Proxy.STAND_IN
	match _phase:
		Phase.AWAITING_DRAFT:
			return draft_pick(_leaders.draft_for(_state, who, standing), who)
		Phase.AWAITING_RECRUIT:
			return recruit(_leaders.recruit_for(_state, who, standing), who)
		Phase.AWAITING_EXTRA_RECRUIT:
			return complete_extra_recruit(_leaders.extra_recruit_for(_state, who, standing), who)
		Phase.AWAITING_BURIAL:
			return complete_burial(_leaders.burial_for(_state, who, standing), who)
		Phase.AWAITING_DIG:
			var card: CardData = null
			if how == Proxy.STAND_IN:
				card = stand_in.choose_free_build(_state, who, _pending_dig)
			return complete_dig(card, who)
		Phase.AWAITING_SEVENTH:
			if how == Proxy.STAND_IN:
				return complete_seventh(stand_in.choose(_state, who), who)
			return complete_seventh(_sale(who, _seventh_card), who)
	if how == Proxy.STAND_IN:
		return submit(stand_in.choose(_state, who), who)
	return submit(_sale(who, _state.seat_at(who).hand[0]), who)


# --- the loop -----------------------------------------------------------------

## A seat's own seat number, or `seat` itself if it is a human's; -1 for an
## AI seat, a seat off the table, or `THE_HUMAN` when there are several.
func _seat_of(seat: int) -> int:
	if seat == THE_HUMAN:
		return human_seat()
	return seat if _humans.has(seat) else -1


## Selling `card`, which is always allowed.
func _sale(seat: int, card: CardData) -> Move:
	return MoveValidator.new(_state, seat).check(card, Enums.ActionType.DISCARD_FOR_COINS)


## Resolves the turn from every seat's choice, settles the AI digs, and
## carries on to a human's dig or to the next turn.
func _resolve(choices: Dictionary) -> TurnReport:
	var result := TurnResolver.resolve(_state, choices)
	if not result.ok:
		# Nothing was applied, so every human seat is simply asked again.
		_phase = Phase.AWAITING_MOVE
		return TurnReport.rejected(result.errors)

	var report := TurnReport.new()
	report.events.append_array(result.events)
	_settle(result, report, After.CLOSE_TURN)
	return report


## Queues what a resolved turn owes, in the arena's order -- every dig, then
## Roma's extra recruits, then Abu Simbel's burials -- and works through it.
func _settle(result: TurnResult, report: TurnReport, after: After) -> void:
	_queue.clear()
	for pending: PendingFreeBuild in result.pending_free_builds:
		_queue.append({"kind": "dig", "seat": pending.seat, "pending": pending})
	for seat in result.pending_recruits:
		_queue.append({"kind": "recruit", "seat": seat})
	for seat in result.pending_burials:
		_queue.append({"kind": "burial", "seat": seat})
	_after = after
	_run_queue(report)


## Settles the queue from the front: an AI seat's at once, a human's by
## stopping until it answers. Once empty, the game moves on.
func _run_queue(report: TurnReport) -> void:
	while not _queue.is_empty():
		var item: Dictionary = _queue[0]
		var seat := int(item["seat"])
		var is_human := _humans.has(seat)
		match String(item["kind"]):
			"dig":
				var pending: PendingFreeBuild = item["pending"]
				if is_human and not pending.is_empty():
					_pending_dig = pending
					_phase = Phase.AWAITING_DIG
					report.is_awaiting_dig = true
					return
				var card: CardData = null
				if not is_human:
					card = (_players[seat] as AiPlayer).choose_free_build(_state, seat, pending)
				_queue.pop_front()
				report.events.append_array(TurnResolver.complete_free_build(_state, seat, card).events)
			"recruit":
				if is_human:
					_phase = Phase.AWAITING_EXTRA_RECRUIT
					return
				_queue.pop_front()
				var extra := LeaderStages.complete_extra_recruit(_state, seat,
					_leaders.ai_extra_recruit(_state, seat))
				report.events.append_array(extra.events)
				_queue_digs_first(extra)
			"burial":
				if is_human:
					_phase = Phase.AWAITING_BURIAL
					return
				_queue.pop_front()
				LeaderStages.complete_burial(_state, seat, _leaders.ai_burial(_state, seat))
	if _after == After.START_PLAY:
		_start_turn(1)
	else:
		_close_turn(report)


## Solomon recruited as an extra recruit digs at once, before anything else
## owed -- as the arena settles him.
func _queue_digs_first(result: TurnResult) -> void:
	var digs: Array[Dictionary] = []
	for pending: PendingFreeBuild in result.pending_free_builds:
		digs.append({"kind": "dig", "seat": pending.seat, "pending": pending})
	for i in range(digs.size() - 1, -1, -1):
		_queue.push_front(digs[i])


## The recruitment turn, once every human holding a leader has picked: the AI
## seats choose, it resolves, and what it owes is settled before the age's
## first turn. False, with the reasons in `report.errors`, if refused.
func _resolve_recruitment(report: TurnReport) -> bool:
	var picked := _leaders.picks
	var result := _leaders.resolve_recruitment(_state)
	_leaders.picks = {}
	if not result.ok:
		report.errors = result.errors
		return false
	for human in _humans:
		if picked.has(human):
			_decisions.append(LeaderDecisions.recruit(human, picked[human]))
	report.events.append_array(result.events)
	_settle(result, report, After.START_PLAY)
	return true


## Babylon Night's extra turn, once the sixth turn and its digs are done.
## Returns false when it is a human's, and the loop waits for
## `complete_seventh()`.
func _play_extra_turn(report: TurnReport) -> bool:
	var seat := TurnResolver.seventh_card_seat(_state)
	if seat == TurnResolver.NO_SEAT:
		return true
	# A new turn: its budget holds the sixth turn's income.
	_state.begin_turn()
	if _humans.has(seat):
		_seventh_seat = seat
		_seventh_card = _state.seat_at(seat).hand[0]
		_seventh_options = []
		var validator := MoveValidator.new(_state, seat)
		for action: Enums.ActionType in MoveValidator.ALL_ACTIONS:
			_seventh_options.append(validator.check(_seventh_card, action))
		_phase = Phase.AWAITING_SEVENTH
		report.is_awaiting_seventh = true
		return false
	var move := (_players[seat] as AiPlayer).choose(_state, seat)
	report.events.append_array(TurnResolver.resolve_seventh(_state, seat, move).events)
	return true


## Deals the age, then -- in a Leaders game -- its recruitment turn first, as
## the arena plays it: turn 1's budget opened for it, then opened again for
## the turn itself. A recruitment turn no human holds a leader for is played
## at once.
func _start_age(age_number: int, report: TurnReport = null) -> void:
	_state.age = age_number
	var deck := DeckBuilder.build_age(age_number, player_count(), _catalogue, _state.rng)
	for seat in player_count():
		var hand: Array[CardData] = []
		for offset in Enums.HAND_SIZE:
			hand.append(deck[seat * Enums.HAND_SIZE + offset])
		_state.seat_at(seat).hand = hand
	if _leaders == null:
		_start_turn(1)
		return
	_state.turn = 1
	_state.begin_turn()
	_phase = Phase.AWAITING_RECRUIT
	if waiting_on().is_empty():
		_resolve_recruitment(report if report != null else TurnReport.new())


## Opening the budget is a rule, not setup: the humans' options are read off
## it, so it happens before they are asked.
func _start_turn(turn_number: int) -> void:
	_state.turn = turn_number
	_state.begin_turn()
	_phase = Phase.AWAITING_MOVE


func _close_turn(report: TurnReport) -> void:
	if _state.turn < Enums.TURNS_PER_AGE:
		_start_turn(_state.turn + 1)
		return
	if _play_extra_turn(report):
		_end_age(report)


func _end_age(report: TurnReport) -> void:
	report.events.append_array(ConflictResolver.resolve_age(_state, _state.age))
	report.age_ended = _state.age
	if _state.age < LAST_AGE:
		_start_age(_state.age + 1, report)
		return
	_phase = Phase.FINISHED
	report.is_finished = true
