class_name GameEvent
extends RefCounted

## One thing that happened, as a plain record.
##
## Core never logs and never signals the scene. It **returns** a list of
## these, and the Game layer animates them and hands them to the Logger.
## Two things fall out of that for free: a whole game replays from its event
## log, and the AI can resolve a hypothetical turn and discard the events.
##
## Built through the static constructors below rather than by filling fields,
## because `amount` means something different per kind:
##
## | Kind | seat | other_seat | card | amount |
## |---|---|---|---|---|
## | CARD_BUILT | builder | — | the card | — |
## | WONDER_STAGE_BUILT | builder | — | card spent as the marker | stage number, 1-based |
## | CARD_DISCARDED | discarder | — | the card | coins gained, 0 on the 6th turn |
## | COINS_PAID | payer | paid | — | coins |
## | COINS_TO_BANK | payer | — | — | coins |
## | COINS_FROM_BANK | receiver | — | — | coins |
## | CONFLICT_RESOLVED | seat | compared against | — | token value: +1/+3/+5 or -1 |
## | AGE_ENDED | — | — | — | the age that ended |
##
## Leaders expansion (LD4c). These carry `leader`, never `card`:
##
## | Kind | seat | leader | amount |
## |---|---|---|---|
## | LEADER_RECRUITED | recruiter | the leader | coins it cost |
## | LEADER_SOLD | seller | the leader | coins gained |
## | LEADER_RETURNED | its holder | the leader | — (Age III's unplayed one, back in the box) |
##
## A stage built with a leader is a WONDER_STAGE_BUILT with no `card` and the
## leader in `leader`.

enum Kind {
	CARD_BUILT,
	WONDER_STAGE_BUILT,
	CARD_DISCARDED,
	COINS_PAID,
	COINS_TO_BANK,
	COINS_FROM_BANK,
	CONFLICT_RESOLVED,
	AGE_ENDED,
	LEADER_RECRUITED,
	LEADER_SOLD,
	LEADER_RETURNED,
}

const NO_SEAT := -1

var kind: Kind = Kind.CARD_BUILT
var seat: int = NO_SEAT
var other_seat: int = NO_SEAT
var card: CardData
var amount: int = 0
var leader: LeaderData


static func _make(p_kind: Kind, p_seat: int, p_other: int, p_card: CardData,
		p_amount: int) -> GameEvent:
	var event := GameEvent.new()
	event.kind = p_kind
	event.seat = p_seat
	event.other_seat = p_other
	event.card = p_card
	event.amount = p_amount
	return event


static func card_built(seat: int, card: CardData) -> GameEvent:
	return _make(Kind.CARD_BUILT, seat, NO_SEAT, card, 0)


## `stage_number` is 1-based, as a player would count it off the board.
static func wonder_stage_built(seat: int, marker: CardData,
		stage_number: int) -> GameEvent:
	return _make(Kind.WONDER_STAGE_BUILT, seat, NO_SEAT, marker, stage_number)


## `coins_gained` is 0 for the 6th turn's leftover card, which earns nothing.
static func card_discarded(seat: int, card: CardData, coins_gained: int) -> GameEvent:
	return _make(Kind.CARD_DISCARDED, seat, NO_SEAT, card, coins_gained)


## Commerce. This money goes to a neighbour, not to the bank.
static func coins_paid(seat: int, to_seat: int, amount: int) -> GameEvent:
	return _make(Kind.COINS_PAID, seat, to_seat, null, amount)


static func coins_to_bank(seat: int, amount: int) -> GameEvent:
	return _make(Kind.COINS_TO_BANK, seat, NO_SEAT, null, amount)


static func coins_from_bank(seat: int, amount: int) -> GameEvent:
	return _make(Kind.COINS_FROM_BANK, seat, NO_SEAT, null, amount)


## One side of one comparison. A seat fights both neighbours separately, so
## an age produces up to two of these per seat.
static func conflict_resolved(seat: int, against_seat: int, token: int) -> GameEvent:
	return _make(Kind.CONFLICT_RESOLVED, seat, against_seat, null, token)


static func age_ended(age: int) -> GameEvent:
	return _make(Kind.AGE_ENDED, NO_SEAT, NO_SEAT, null, age)


static func leader_recruited(seat: int, p_leader: LeaderData, cost: int) -> GameEvent:
	return _with_leader(_make(Kind.LEADER_RECRUITED, seat, NO_SEAT, null, cost), p_leader)


static func leader_sold(seat: int, p_leader: LeaderData, coins_gained: int) -> GameEvent:
	return _with_leader(_make(Kind.LEADER_SOLD, seat, NO_SEAT, null, coins_gained), p_leader)


static func leader_returned(seat: int, p_leader: LeaderData) -> GameEvent:
	return _with_leader(_make(Kind.LEADER_RETURNED, seat, NO_SEAT, null, 0), p_leader)


static func stage_built_with_leader(seat: int, p_leader: LeaderData,
		stage_number: int) -> GameEvent:
	return _with_leader(_make(Kind.WONDER_STAGE_BUILT, seat, NO_SEAT, null, stage_number), p_leader)


static func _with_leader(event: GameEvent, p_leader: LeaderData) -> GameEvent:
	event.leader = p_leader
	return event


## For the log. Never parsed -- nothing should read a game back out of this.
func describe() -> String:
	match kind:
		Kind.CARD_BUILT:
			return "seat %d built %s" % [seat, _card_name()]
		Kind.WONDER_STAGE_BUILT:
			return "seat %d built wonder stage %d, spending %s" % [seat, amount, _card_name()]
		Kind.CARD_DISCARDED:
			if amount == 0:
				return "seat %d discarded %s for nothing" % [seat, _card_name()]
			return "seat %d discarded %s for %d coins" % [seat, _card_name(), amount]
		Kind.COINS_PAID:
			return "seat %d paid %d coins to seat %d" % [seat, amount, other_seat]
		Kind.COINS_TO_BANK:
			return "seat %d paid %d coins to the bank" % [seat, amount]
		Kind.COINS_FROM_BANK:
			return "seat %d took %d coins from the bank" % [seat, amount]
		Kind.CONFLICT_RESOLVED:
			if amount > 0:
				return "seat %d beat seat %d, +%d" % [seat, other_seat, amount]
			if amount < 0:
				return "seat %d lost to seat %d, %d" % [seat, other_seat, amount]
			return "seat %d drew with seat %d" % [seat, other_seat]
		Kind.AGE_ENDED:
			return "age %d ended" % amount
		Kind.LEADER_RECRUITED:
			return "seat %d recruited %s for %d coins" % [seat, _leader_name(), amount]
		Kind.LEADER_SOLD:
			return "seat %d sold %s for %d coins" % [seat, _leader_name(), amount]
		Kind.LEADER_RETURNED:
			return "seat %d returned %s to the box" % [seat, _leader_name()]
	return "unknown event"


func _card_name() -> String:
	if card == null and leader != null:
		return _leader_name()
	return card.title if card != null else "a card"


func _leader_name() -> String:
	return leader.title if leader != null else "a leader"
