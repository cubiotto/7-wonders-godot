class_name SeatSnapshot
extends RefCounted

## One seat, frozen, in the shape the table draws it.
##
## This is the bridge the layer rule asks for. Scene scripts are never handed
## a `GameState` or a `PlayerState` -- both are live, and the AI clones and
## rolls them forward -- so the Game layer copies out what a seat looks like
## and hands the UI that instead. Nothing here is a reference into Core state:
## every array is copied, and the only shared objects are `CardData` and
## `WonderData`, which are immutable and shared by every game anyway.
##
## It reads Core and decides nothing. Where a number already has an owner in
## Core -- shields, colour counts, who sits on which side -- it is taken from
## that owner rather than recomputed, so the table cannot disagree with the
## rules about what a seat has.

var seat := -1

## Taken from `GameState.left_of()` / `right_of()`, never re-derived. Seating
## runs clockwise, so a seat's left neighbour is the next index *up*, and a
## table that got that backwards would put the player you trade with on the
## wrong side of the screen. Reading Core's answer is the only way to be sure
## the two agree.
var left_seat := -1
var right_seat := -1

var wonder: WonderData = null
var stages_built := 0
var coins := 0

## `PlayerState.shields()`: cards and wonder stages both.
var shields := 0

var conflict_tokens: Array[int] = []

## The city in build order.
var structures: Array[CardData] = []
## The player at this seat, at an online table: a person's name, or "Easy AI"
## and the like (ON5). "" in single-player, where seats go by their city.
var player_name := ""

## Indexed by `Enums.CardColor`. From `City.count_of_color()`, so it counts
## cards, never production.
var color_counts := PackedInt32Array()

## Indexed by `Enums.ScienceSymbol`. Fixed symbols only; see
## `science_wildcards`.
var science := PackedInt32Array()

## Symbols that can be any of the three, from the Scientists Guild or
## Babylon's science stage. Kept apart because they are assigned only when the
## game is scored.
var science_wildcards := 0

## What the seat makes every turn -- resources are never stockpiled; each
## producer makes its resource again each turn. Indexed by
## `Enums.ResourceType`, from `PlayerState.production_own()`: the board's own
## resource, brown and grey cards, and the yellow cards and wonder stages
## that make one for their owner only.
var production := PackedInt32Array()

## The either-or producers, each the resources one of them may make -- one of
## them per turn. Clay Pit is [CLAY, ORE]; the Caravansary all four raw.
var production_choices: Array[PackedInt32Array] = []

## What the seat would score if the game ended now, column by column -- the
## points shown on every board while the game is played (asked for by the
## owner, 2026-10-11). `Scorer.score_seat()`'s own answer, so it is the final
## score once Age III is over and the scorer's rules at every turn before:
## war counts the tokens taken so far, and a symbol of choice the best way.
## Null on a snapshot made by hand.
var score: ScoreBreakdown = null

## Leaders expansion (LD7c): the seat's recruited leaders, face up and public;
## and how many it has buried under Abu Simbel -- face down, so only how many.
var leaders: Array[LeaderData] = []
var buried_count := 0


static func of(state: GameState, seat_index: int) -> SeatSnapshot:
	var player := state.seat_at(seat_index)
	var snapshot := SeatSnapshot.new()
	snapshot.seat = seat_index
	snapshot.left_seat = state.left_of(seat_index)
	snapshot.right_seat = state.right_of(seat_index)
	snapshot.wonder = player.wonder.data
	snapshot.stages_built = player.wonder.built_count
	snapshot.coins = player.coins
	snapshot.shields = player.shields()
	snapshot.conflict_tokens = player.conflict_tokens.duplicate()
	snapshot.structures = player.city.structures.duplicate()
	snapshot.leaders = player.leaders.duplicate()
	snapshot.buried_count = player.buried.size()

	snapshot.color_counts.resize(Enums.CardColor.size())
	for color: int in Enums.CardColor.values():
		snapshot.color_counts[color] = player.city.count_of_color(color)

	# Symbols come from the wonder as well as from green cards -- Babylon's
	# science stage grants one -- which is why this reads every effect the
	# seat has rather than only its cards.
	snapshot.science.resize(Enums.ScienceSymbol.size())
	for effect: CardEffect in player.all_effects():
		if effect is ScienceEffect:
			var symbol := effect as ScienceEffect
			if symbol.wildcard:
				snapshot.science_wildcards += 1
			else:
				snapshot.science[symbol.symbol] += 1

	# Copied from Core's own pool, so the summary cannot disagree with what the
	# cost resolver will let this seat build.
	var pool := player.production_own()
	snapshot.production = pool.fixed.duplicate()
	for effect: ProduceEffect in pool.choices:
		var options := PackedInt32Array()
		for entry: ResourceAmount in effect.resources:
			options.append(entry.type)
		snapshot.production_choices.append(options)
	snapshot.score = Scorer.score_seat(state, seat_index)
	return snapshot


## Every seat, in seat order.
static func of_all(state: GameState) -> Array[SeatSnapshot]:
	var all: Array[SeatSnapshot] = []
	for index in state.player_count():
		all.append(of(state, index))
	return all


func city_name() -> String:
	return wonder.city_name if wonder != null else ""


## Who sits here, as the table names them: the player's name at an online
## table (ON5, the owner's decision 2026-09-26), else the city.
func display_name() -> String:
	return player_name if not player_name.is_empty() else city_name()


## The name with the city after it, for a board's heading and the seat view:
## "Lan (Rhodes)" online, "Rhodes" in single-player.
func name_and_city() -> String:
	return "%s (%s)" % [player_name, city_name()] if not player_name.is_empty() else city_name()


## The points if the game ended now; 0 without a score.
func points() -> int:
	return score.total() if score != null else 0


func card_count() -> int:
	return structures.size()


## The seat's cards of one colour, in build order.
func structures_of(color: Enums.CardColor) -> Array[CardData]:
	var found: Array[CardData] = []
	for card: CardData in structures:
		if card.color == color:
			found.append(card)
	return found
