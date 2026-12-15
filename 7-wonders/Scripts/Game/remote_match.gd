class_name RemoteMatch
extends Match

## A game played on the server, seen from one seat (session ON5): a `Match`
## the game screen can hold exactly as it holds a local one, whose state is
## the latest `SeatView` the server sent.
##
## ## Why a Match
##
## `GameController` and everything it draws read a `Match`: the table, the
## hand, the ways to pay, the prompts, the standings. Answering those same
## questions from the view means the screens built for single-player play a
## network game unchanged -- nothing is drawn twice, and nothing drifts. Every
## question the screen asks is answered here; the local rules engine
## underneath is never touched (`state()` is null).
##
## ## What changes: the answer comes later
##
## A local `submit()` resolves the turn before it returns. Here it sends the
## pick and returns at once, `ok` with no events; the result comes back when
## the server's next view arrives, as `updated(report)` -- the same kind of
## `TurnReport` a local step returns, so the screen handles both alike.
## `refused` and `closed` carry the rest: a pick the server refused, and the
## table or the connection gone.
##
## `poll(now)` reads the connection, from the game screen's `_process()`.
##
## ## A dropped connection (ON6)
##
## Given `rejoin_with()`, a connection that closes by itself is not the end:
## a `Reconnector` tries again and asks for the seat back, and the first view
## on the new connection carries on. Meanwhile `is_reconnecting()` is true and
## a pick is refused. `closed` comes only when it gives up, or the server
## turns the rejoin away.

signal updated(report: TurnReport)
signal refused(reason: String)
signal table_changed(table: Dictionary)
signal closed(reason: String)

## Null while reconnecting and no new connection has opened yet.
var _client: NetClient = null
var _reconnector: Reconnector = null
var _view: SeatView = null
## The pick sent and not yet seen in a view, so the hand shows it the moment
## it is made rather than a round trip later. See `_settle_sending()`.
var _sending: Move = null
## A leader pick on its way (LD8c): the question it answered, as
## `_leader_question()` put it, so the prompt stays shut until the server moves
## on. Empty when none is.
var _leader_sent := []
var _table := {}
var _seconds_left := -1
var _seconds_at := 0.0
var _is_closed := false


## The game the lobby screen just saw start: its connection, the first view,
## the table as last told, and the clock.
static func joined(client: NetClient, view: SeatView, table: Dictionary, seconds_left: int,
		now: float) -> RemoteMatch:
	var remote := RemoteMatch.new()
	remote._client = client
	remote._table = table
	remote._take(view, seconds_left, now)
	return remote


# --- the connection -----------------------------------------------------------

## Reads everything the server sent since the last call.
func poll(now: float) -> void:
	if _is_closed:
		return
	if is_reconnecting():
		if _client == null:
			_client = _reconnector.poll(now)
		if _reconnector.has_given_up(now):
			_reconnector.done()
			_close("the connection to the server was lost")
			return
		if _client == null:
			return
	for received in _client.poll():
		if not received.is_ok():
			refused.emit("a message from the server could not be read: " + received.reason)
			continue
		match received.type:
			Protocol.TYPE_VIEW:
				var rejoined := is_reconnecting()
				if rejoined:
					_reconnector.done()
				var before := _view.phase
				var turn_before: Array[int] = [_view.age, _view.turn, _view.phase]
				_take(received.view, received.seconds_left, now)
				_settle_sending(rejoined, turn_before)
				updated.emit(_report(received, before))
			TableProtocol.TYPE_TABLE:
				_table = received.table
				_name_seats()
				table_changed.emit(_table)
			Protocol.TYPE_REFUSED:
				if is_reconnecting():
					# The rejoin was turned away: the table is gone, or the
					# versions differ. Trying again would not change that.
					_reconnector.done()
					_close(received.refusal)
					return
				# Whatever was refused, a pick on its way is not one the
				# server holds.
				_sending = null
				_leader_sent = []
				refused.emit(received.refusal)
			TableProtocol.TYPE_CLOSED:
				_close(received.refusal)
	if not _is_closed and _client.is_closed():
		if _reconnector == null:
			_close("the connection to the server was lost")
			return
		if not _reconnector.is_trying():
			_reconnector.start(now)
		_client = null


## Asks to play again at this table, once the game is over (2026-10-26).
## The server answers with the table, marking who has asked; when all still
## here have, the new game's first view comes like any other. False when
## not sent.
func ask_rematch() -> bool:
	if _client == null or _view.phase != Phase.FINISHED:
		return false
	return _client.send(TableProtocol.rematch_message())


## From now on a lost connection is rejoined: `connect` makes a new one
## (a `NetClient` already connecting), and `name` and `key` ask for this
## seat back at this table.
func rejoin_with(connect: Callable, name: String, key: String) -> void:
	_reconnector = Reconnector.new(connect, code(), name, key)


func is_reconnecting() -> bool:
	return _reconnector != null and _reconnector.is_trying()


## Leaves the table and hangs up. Never reconnects.
func leave() -> void:
	if _client != null:
		_client.send(TableProtocol.leave_message())
		_client.close()
	if _reconnector != null:
		_reconnector.done()
	_is_closed = true


func is_closed() -> bool:
	return _is_closed


func code() -> String:
	return str(_table.get("code", ""))


## The table as the server last described it: names, AI levels, who is away.
func table_info() -> Dictionary:
	return _table.duplicate(true)


## Whole seconds this seat has left to decide, counted down since the view
## came; -1 with no limit, or when nothing is owed.
func seconds_left(now: float) -> int:
	if _seconds_left < 0:
		return -1
	return maxi(0, _seconds_left - floori(now - _seconds_at))


## How many other people the table is waiting on, once this seat has decided.
## 0 while this seat still owes something.
func waiting_for() -> int:
	var seats := waiting_on()
	if seats.has(_view.seat):
		return 0
	return seats.size()


# --- the Match surface the screen reads ---------------------------------------

func phase() -> Phase:
	return _view.phase


func human_seat() -> int:
	return _view.seat


func human_seats() -> Array[int]:
	return _view.humans.duplicate()


## The view's, less this seat while its pick is on its way: the pick shows at
## once in the hand, so this seat's mark and the status line say so too.
func waiting_on() -> Array[int]:
	var seats := _view.waiting_on.duplicate()
	if _sending != null and _view.phase == Phase.AWAITING_MOVE:
		seats.erase(_view.seat)
	if not _leader_sent.is_empty() and _leader_sent == _leader_question():
		seats.erase(_view.seat)
	return seats


func player_count() -> int:
	return _view.player_count


func levels() -> Array:
	return []


## The seat's decisions live on the server; none are kept here.
func decisions() -> Array[Dictionary]:
	return [] as Array[Dictionary]


## The seed never leaves the server.
func seed_value() -> int:
	return -1


func age() -> int:
	return _view.age


func turn() -> int:
	return _view.turn


func snapshots() -> Array[SeatSnapshot]:
	return _view.seats.duplicate()


func hand_of(seat: int) -> Array[CardData]:
	return _view.hand.duplicate() if seat == _view.seat else [] as Array[CardData]


func human_options(seat := THE_HUMAN) -> Array[Move]:
	if not _is_own(seat):
		return [] as Array[Move]
	return _view.options.duplicate()


func ways_to_pay(move: Move, seat := THE_HUMAN) -> Array[Move]:
	if move == null or not _is_own(seat):
		return [] as Array[Move]
	var found := _ways_in(_view.options, _view.ways, move)
	return found if not found.is_empty() else _ways_in(_view.seventh_options, _view.seventh_ways, move)


func free_build_notice(seat := THE_HUMAN) -> String:
	return _view.notice if _is_own(seat) else ""


func seventh_card() -> CardData:
	return _view.seventh_card


func seventh_seat() -> int:
	return _view.seat if _view.seventh_card != null else -1


func seventh_options() -> Array[Move]:
	return _view.seventh_options.duplicate()


func pending_dig() -> PendingFreeBuild:
	if _view.phase != Phase.AWAITING_DIG or _view.dig.is_empty():
		return null
	return PendingFreeBuild.new(_view.seat, FreeBuildEffect.Source.DISCARD_PILE, _view.dig.duplicate())


func standings() -> Standings:
	return _view.standings


## Nothing of the rules engine lives here.
func state() -> GameState:
	return null


# --- the Leaders expansion (LD8c): the view's own leader fields ----------------

func leaders_on() -> bool:
	return _view.leaders_on


func draft_hand(seat := THE_HUMAN) -> Array[LeaderData]:
	return _view.draft_hand.duplicate() if _is_own(seat) else [] as Array[LeaderData]


func recruit_options(seat := THE_HUMAN) -> Array[LeaderMove]:
	return _view.recruit_options.duplicate() if _is_own(seat) else [] as Array[LeaderMove]


func extra_recruit_options(seat := THE_HUMAN) -> Array[LeaderMove]:
	return _view.extra_recruit_options.duplicate() if _is_own(seat) else [] as Array[LeaderMove]


## Only this seat's own leaders are known here; another's are face down.
func leader_hand_of(seat: int) -> Array[LeaderData]:
	return _view.leader_hand.duplicate() if _is_own(seat) else [] as Array[LeaderData]


func buried_of(seat: int) -> Array[LeaderData]:
	return _view.buried.duplicate() if _is_own(seat) else [] as Array[LeaderData]


func draft_pick(leader: LeaderData, seat := THE_HUMAN) -> TurnReport:
	if _view.phase != Phase.AWAITING_DRAFT or not _is_own(seat):
		return TurnReport.rejected(["not drafting"] as Array[String])
	return _sent_leader(LeaderProtocol.draft_message(leader, _view))


func recruit(move: LeaderMove, seat := THE_HUMAN) -> TurnReport:
	if _view.phase != Phase.AWAITING_RECRUIT or move == null or not _is_own(seat):
		return TurnReport.rejected(["not recruiting"] as Array[String])
	return _sent_leader(LeaderProtocol.recruit_message(move, _view))


func complete_extra_recruit(leader: LeaderData, seat := THE_HUMAN) -> TurnReport:
	if not _view.owes_extra_recruit or not _is_own(seat):
		return TurnReport.rejected(["no extra recruit is waiting"] as Array[String])
	return _sent_leader(LeaderProtocol.extra_recruit_message(leader, _view))


func complete_burial(leader: LeaderData, seat := THE_HUMAN) -> TurnReport:
	if not _view.owes_burial or not _is_own(seat):
		return TurnReport.rejected(["no burial is waiting"] as Array[String])
	return _sent_leader(LeaderProtocol.burial_message(leader, _view))


# --- deciding: sent now, answered by the next view ------------------------------

func submit(move: Move, seat := THE_HUMAN) -> TurnReport:
	if move == null or not _is_own(seat):
		return TurnReport.rejected(["that move is not this seat's"] as Array[String])
	var report := _sent(Protocol.move_message(move, _view))
	if report.ok:
		_sending = move
	return report


## This seat's pick for the turn: the one just sent, until the server's view
## has it, then the server's. Null before a pick, and outside a move.
func pick_of(seat := THE_HUMAN) -> Move:
	if not _is_own(seat) or _view.phase != Phase.AWAITING_MOVE:
		return null
	return _sending if _sending != null else _view.pick


func complete_seventh(move: Move, seat := THE_HUMAN) -> TurnReport:
	if _view.seventh_card == null or not _is_own(seat):
		return TurnReport.rejected(["no seventh card is waiting"] as Array[String])
	return _sent(Protocol.seventh_message(_view.seventh_card, move, _view))


func complete_dig(card: CardData, seat := THE_HUMAN) -> TurnReport:
	if pending_dig() == null or not _is_own(seat):
		return TurnReport.rejected(["no dig is waiting"] as Array[String])
	return _sent(Protocol.dig_message(card, _view))


## Only the server decides for a seat.
func act_for(_seat: int, _how: Proxy) -> TurnReport:
	return TurnReport.rejected(["only the server decides for a seat"] as Array[String])


# --- inside -------------------------------------------------------------------

func _take(view: SeatView, seconds_left: int, now: float) -> void:
	_view = view
	_seconds_left = seconds_left
	_seconds_at = now
	_name_seats()


## A local step's report, from a view message. A prompt is flagged only when
## the game has just come to it -- a later view of the same prompt, sent
## because the table changed, does not open it again.
func _report(received: Protocol.Received, phase_before: Phase) -> TurnReport:
	var report := TurnReport.new()
	report.events = received.events
	report.age_ended = received.age_ended
	report.is_finished = _view.phase == Phase.FINISHED and phase_before != Phase.FINISHED
	report.is_awaiting_dig = pending_dig() != null and phase_before != Phase.AWAITING_DIG
	report.is_awaiting_seventh = _view.seventh_card != null and phase_before != Phase.AWAITING_SEVENTH
	return report


## Whether the pick on its way is still owed a word from the server. It is
## done with when the view holds it, when the turn has moved on, and when the
## view is the first after a rejoin -- then the server's word is the only one,
## since a pick sent as the connection dropped may never have arrived. A view
## sent for someone else's pick, made before this one reached the server,
## leaves it be.
func _settle_sending(rejoined: bool, turn_before: Array[int]) -> void:
	if _sending == null:
		return
	var turn_now: Array[int] = [_view.age, _view.turn, _view.phase]
	if rejoined or turn_now != turn_before or is_same_pick(_view.pick, _sending):
		_sending = null


## The same card, played the same way. The payment is not compared: a pick
## changed only in whom it pays is shown the same either way.
static func is_same_pick(a: Move, b: Move) -> bool:
	return a != null and b != null and a.card == b.card and a.action == b.action \
		and a.uses_free_build == b.uses_free_build


func _sent(text: String) -> TurnReport:
	if _client == null or not _client.send(text):
		return TurnReport.rejected(["not connected to the server"] as Array[String])
	return TurnReport.new()


func _close(reason: String) -> void:
	_is_closed = true
	closed.emit(reason)


func _is_own(seat: int) -> bool:
	return seat == THE_HUMAN or seat == _view.seat


func _ways_in(options: Array[Move], ways: Array, move: Move) -> Array[Move]:
	for index in options.size():
		var option := options[index]
		if option.card == move.card and option.action == move.action \
				and option.uses_free_build == move.uses_free_build:
			var found: Array[Move] = []
			found.assign(ways[index])
			return found
	return [] as Array[Move]


## Each seat's board named for who sits there, from the table's seat list:
## a person by name, an AI as "Medium AI" (the owner's decision, 2026-09-26).
func _name_seats() -> void:
	var seats: Array = _table.get("seats", [])
	for snapshot: SeatSnapshot in _view.seats:
		if snapshot.seat < seats.size():
			snapshot.player_name = seat_label(seats[snapshot.seat])


## What a seat of the table message is called at the table.
static func seat_label(seat: Dictionary) -> String:
	match seat.get("kind"):
		TableProtocol.KIND_HUMAN:
			return str(seat.get("name", ""))
		TableProtocol.KIND_AI:
			return "%s AI" % str(seat.get("level", "")).capitalize()
	return ""


## Sends a leader pick, and remembers which question it answered.
func _sent_leader(text: String) -> TurnReport:
	var report := _sent(text)
	if report.ok:
		_leader_sent = _leader_question()
	return report


## Which leader question the view asks this seat now. A later view of the
## same question -- sent because another seat picked -- reads the same, and a
## pick on its way still answers it; the next round or turn reads otherwise.
func _leader_question() -> Array:
	return [_view.phase, _view.age, _view.turn, _view.draft_hand.size(), _view.leader_hand.size(),
		_view.seats[_view.seat].leaders.size() if _view.seat < _view.seats.size() else 0]
