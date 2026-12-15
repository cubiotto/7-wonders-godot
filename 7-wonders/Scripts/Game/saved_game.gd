class_name SavedGame
extends RefCounted

## A game in progress, as the few things that determine it: the table, the
## seed, and the humans' decisions. `restore()` replays them into a `Match`.
##
## ## Why not a snapshot of the table
##
## `Match` reproduces `AiArena` move for move: the same seed and the same human
## decisions always give the same game, every AI move included (docs/15,
## *Match*). So replaying the decisions rebuilds the position exactly, and the
## save is a few hundred bytes. A snapshot would have to follow every field
## Core ever grows, and would be wrong the first time one was missed.
##
## ## A decision
##
## One `Dictionary` per accepted decision, oldest first, built by the three
## static functions below and nowhere else, each naming the seat that made it:
##
##   move     {kind: "move", seat: n, card: id, action: "BUILD_STRUCTURE", free: bool,
##             pay: [to left, to right] -- only when resources were bought}
##   seventh  {kind: "seventh", seat: n, card: id, action: name, or "" for left, pay: as above}
##   dig      {kind: "dig", seat: n, card: id, or "" for declined}
##
## A turn's moves are recorded when it resolves, in seat order, whatever order
## the picks came in -- so one game always saves the same way, and a pick in a
## turn that has not resolved is not saved: its seat is asked again.
##
## A card is stored by id, not by its place in the hand. Two copies of a card
## in one hand are one `CardData` (docs/15, *Match*), and playing either gives
## the same game, so the id with the action and the free-build flag is exact.
## Actions are stored by name, so reordering `Enums.ActionType` cannot turn a
## build into a sale. `pay` is whom the human chose to buy from (PL2b), as the
## coins each neighbour got -- all a choice of seller changes; without it the
## move was paid the one way there was.
##
## ## A save that no longer replays is refused
##
## A change to the rules, the data or the AI can make the same seed play
## differently -- backlog A1 was one -- and then the stored decisions no longer
## fit the game they are replayed into. `restore()` checks every step: the
## phase, the card, that the move is still on offer and legal, that the match
## accepts it. The first mismatch returns null and says why in `error`.
## `FORMAT` is bumped when a change is known to break replay, so an old file is
## turned away without replaying at all.

## The shape of a save and the rules it replays under. Bump it whenever a
## change could make an old save replay differently. 2 since PL2b: a format 1
## save does not say whom it paid. 3 since ON1: any set of human seats, and
## every decision names its seat. A format 2 save is still read -- one human,
## every decision theirs -- because single-player replays exactly as before.
## 4 since LD7b: the Leaders flag, and the four leader decisions
## (`LeaderDecisions`). A format 3 save is still read, as a game without
## Leaders, which is what every format 3 game was.
const FORMAT := 4
const NO_LEADERS_FORMAT := 3
const ONE_HUMAN_FORMAT := 2

const KIND_MOVE := "move"
const KIND_SEVENTH := "seventh"
const KIND_DIG := "dig"

var format := FORMAT
var player_count := 0
var human_seats: Array[int] = []
var levels: Array = []
var seed_value := 0
var decisions: Array[Dictionary] = []
## The Leaders expansion is in play (LD7b).
var leaders_on := false

## Why the last `restore()` or `from_dict()` failed, for the log. "" if it did not.
var error := ""


## The game as it stands.
static func of(game: Match) -> SavedGame:
	var saved := SavedGame.new()
	saved.player_count = game.player_count()
	saved.human_seats = game.human_seats()
	saved.levels = game.levels()
	saved.seed_value = game.seed_value()
	saved.decisions = game.decisions()
	saved.leaders_on = game.leaders_on()
	return saved


static func move_decision(seat: int, move: Move) -> Dictionary:
	return _with_payment({"kind": KIND_MOVE, "seat": seat, "card": String(move.card.id),
		"action": Enums.ActionType.find_key(move.action), "free": move.uses_free_build}, move)


## `move` is null when the card was left to be discarded.
static func seventh_decision(seat: int, card: CardData, move: Move) -> Dictionary:
	return _with_payment({"kind": KIND_SEVENTH, "seat": seat, "card": String(card.id),
		"action": Enums.ActionType.find_key(move.action) if move != null else ""}, move)


## `decision`, with `pay` when `move` bought resources.
static func _with_payment(decision: Dictionary, move: Move) -> Dictionary:
	if move != null and move.plan != null and not move.plan.is_trade_free():
		decision["pay"] = [move.plan.coins_to(Enums.Neighbour.LEFT),
			move.plan.coins_to(Enums.Neighbour.RIGHT)]
	return decision


## `card` is null when the dig was declined.
static func dig_decision(seat: int, card: CardData) -> Dictionary:
	return {"kind": KIND_DIG, "seat": seat, "card": String(card.id) if card != null else ""}


## Always written as the current format.
func to_dict() -> Dictionary:
	return {"format": FORMAT, "player_count": player_count, "human_seats": human_seats.duplicate(),
		"levels": levels.duplicate(), "seed": seed_value, "decisions": decisions.duplicate(true),
		"leaders": leaders_on}


## A save read back, or null when the data is not one -- a missing field, a
## wrong type, or a format this build does not replay. A JSON round trip turns
## every number into a float, so whole numbers are accepted as either. A
## format 2 save comes back as format 3: its one human seat as the list, and
## that seat on every decision.
static func from_dict(data: Variant) -> SavedGame:
	var saved := SavedGame.new()
	if not data is Dictionary:
		return null
	var d: Dictionary = data
	if not _is_whole(d.get("format")) or not int(d["format"]) in [FORMAT, NO_LEADERS_FORMAT, ONE_HUMAN_FORMAT]:
		return null
	saved.format = int(d["format"])
	var is_old := saved.format == ONE_HUMAN_FORMAT
	var seats_key := "human_seat" if is_old else "human_seats"
	for key: String in ["player_count", seats_key, "levels", "seed", "decisions"]:
		if not d.has(key):
			return null
	if not _is_whole(d["player_count"]) or not _is_whole(d["seed"]):
		return null
	if not d["levels"] is Array or not d["decisions"] is Array:
		return null
	var seats: Variant = [d[seats_key]] if is_old else d[seats_key]
	if not seats is Array:
		return null
	for seat: Variant in seats:
		if not _is_whole(seat):
			return null
		saved.human_seats.append(int(seat))
	saved.player_count = int(d["player_count"])
	saved.seed_value = int(d["seed"])
	if saved.format == FORMAT:
		if not d.get("leaders") is bool:
			return null
		saved.leaders_on = d["leaders"]
	for level: Variant in d["levels"]:
		if not _is_whole(level):
			return null
		saved.levels.append(int(level))
	for entry: Variant in d["decisions"]:
		if not entry is Dictionary:
			return null
		var decision: Dictionary = (entry as Dictionary).duplicate(true)
		if is_old:
			decision["seat"] = saved.human_seats[0]
		saved.decisions.append(decision)
	return saved


## The game, replayed to where it was saved; null if it does not replay, with
## the reason in `error`.
func restore() -> Match:
	error = ""
	var game := Match.create_table(player_count, human_seats, levels, seed_value, leaders_on)
	if game == null:
		error = "a %d-player table with humans at seats %s cannot be set up" % [player_count, human_seats]
		return null
	for step in decisions.size():
		var why := apply(game, decisions[step])
		if why != "":
			error = "decision %d of %d: %s" % [step + 1, decisions.size(), why]
			return null
	return game


## Plays one decision into `game`, or says why it cannot be played -- a
## save's replay and a pick received over the network (ON2) alike, so the two
## are checked by one path: the kind, the seat, the phase, the card, that the
## move is still on offer and legal, the payment, and that the match accepts
## it. The decision is data from outside: nothing in it is trusted, run or
## used to name a file. `play()` hands back the step's report, with its
## events (ON3's tables send them on); `apply()` only whether it played.
static func apply(game: Match, decision: Dictionary) -> String:
	var report := play(game, decision)
	return "" if report.ok else "; ".join(report.errors)


static func play(game: Match, decision: Dictionary) -> TurnReport:
	var card_id: String = str(decision.get("card", ""))
	var kind := str(decision.get("kind", ""))
	if not kind in [KIND_MOVE, KIND_SEVENTH, KIND_DIG] and not kind in LeaderDecisions.KINDS:
		return _no("an unknown kind of decision")
	if not _is_whole(decision.get("seat")):
		return _no("a decision that names no seat")
	var seat := int(decision["seat"])
	# A pick from the network names the turn it answers (ON4); a save's
	# decisions do not, and are in order by construction.
	if decision.has("age") and (decision["age"] != game.age() or decision.get("turn") != game.turn()):
		return _no("that pick was for an earlier turn")
	if kind in LeaderDecisions.KINDS:
		return LeaderDecisions.play(game, decision, seat)
	match kind:
		KIND_MOVE:
			if game.phase() != Match.Phase.AWAITING_MOVE:
				return _no("the game is not waiting for a move")
			# Any person at the table, not only one still owed: a seat that
			# has picked may pick again until the turn plays, and the last
			# pick counts (2026-10-25; `Match.submit()` replaces it). Until
			# then a second pick was refused here, so online a pick could
			# never be changed. A save holds only the pick that was played.
			if not game.human_seats().has(seat):
				return _no("seat %d is not a person's seat" % seat)
			var action: Variant = Enums.ActionType.get(str(decision.get("action", "")))
			var free: bool = decision.get("free", false) == true
			for option in game.human_options(seat):
				if String(option.card.id) == card_id and option.action == action \
						and option.uses_free_build == free and option.is_legal():
					var paid := _paid(game, seat, option, decision)
					if paid == null:
						return _no("%s cannot be paid as it was" % card_id)
					return _or(game.submit(paid, seat), "%s was refused" % card_id)
			return _no("%s is not a legal move here" % card_id)
		KIND_SEVENTH:
			if game.phase() != Match.Phase.AWAITING_SEVENTH:
				return _no("no seventh card is waiting")
			if game.seventh_seat() != seat:
				return _no("the seventh card is seat %d's, not seat %d's" % [game.seventh_seat(), seat])
			if String(game.seventh_card().id) != card_id:
				return _no("the seventh card is %s, not %s" % [game.seventh_card().id, card_id])
			var name := str(decision.get("action", ""))
			if name == "":
				return _or(game.complete_seventh(null, seat), "leaving the seventh card was refused")
			var action: Variant = Enums.ActionType.get(name)
			for option in game.seventh_options():
				if option.action == action and option.is_legal():
					var paid := _paid(game, seat, option, decision)
					if paid == null:
						return _no("the seventh card cannot be paid as it was")
					return _or(game.complete_seventh(paid, seat), "the seventh card was refused")
			return _no("%s on the seventh card is not legal here" % name)
	# KIND_DIG
	if game.phase() != Match.Phase.AWAITING_DIG:
		return _no("no dig is waiting")
	if game.pending_dig().seat != seat:
		return _no("the dig is seat %d's, not seat %d's" % [game.pending_dig().seat, seat])
	if card_id == "":
		return _or(game.complete_dig(null, seat), "declining the dig was refused")
	for option in game.pending_dig().options:
		if String(option.id) == card_id:
			return _or(game.complete_dig(option, seat), "digging %s was refused" % card_id)
	return _no("%s is not in the discard pile" % card_id)


static func _no(why: String) -> TurnReport:
	return TurnReport.rejected([why] as Array[String])


## `report` when the match took the decision; refused, with `why`, when not.
static func _or(report: TurnReport, why: String) -> TurnReport:
	return report if report.ok else _no(why)


## `option` paid as `decision` says: itself when nothing was bought, else the
## way to pay that gave each neighbour what the save records. Null when no
## way on offer does.
static func _paid(game: Match, seat: int, option: Move, decision: Dictionary) -> Move:
	if not decision.has("pay"):
		return option
	var pay: Variant = decision["pay"]
	if not pay is Array or (pay as Array).size() != 2 \
			or not _is_whole(pay[0]) or not _is_whole(pay[1]):
		return null
	for way: Move in game.ways_to_pay(option, seat):
		if way.plan.coins_to(Enums.Neighbour.LEFT) == int(pay[0]) \
				and way.plan.coins_to(Enums.Neighbour.RIGHT) == int(pay[1]):
			return way
	return null


static func _is_whole(value: Variant) -> bool:
	return (value is int) or (value is float and is_equal_approx(value, roundf(value)))
