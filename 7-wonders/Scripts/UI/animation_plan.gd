class_name AnimationPlan
extends RefCounted

## What to animate after a turn, worked out from the turn's events alone (PL4).
##
## Pure: no nodes, no tree, no positions. It says *what* moves and *when*;
## `TableAnimator` finds *where* on the table as it plays, because the table
## has just been redrawn and only it knows where the new tile landed. That
## split is what lets the suite check every animation a game would play
## without a tree, the way `CityTiles.fit()` is checked.
##
## The owner's choices (docs/16, *PL4*): your card flies from your hand onto
## its new tile, or onto the wonder stage it built, or to your coins when sold;
## your coins tick to their new count; an opponent's new card glows on their
## board, or their strip glows at five to seven players. Nothing for the war
## tokens here -- they appear on the age-end screen, which `TableAnimator`
## reveals row by row.
##
## **At `OFF` the plan is empty**, so nothing is ever created. The suite's game
## screens are never in a tree either, and the animator makes nothing out of
## one, so no test waits on an animation.

enum Kind {
	FLY_TO_TILE,     # your card, hand -> its new tile
	FLY_TO_STAGE,    # your card, hand -> the wonder stage it built
	FLY_TO_COINS,    # your card, hand -> your coin count, sold
	TICK_COINS,      # your coin count, counting to its new value
	GLOW_CARD,       # an opponent's new tile, or their strip
	GLOW_STAGE,      # an opponent's new wonder stage, or their strip
}

## Seconds at *Normal*. *Fast* halves them.
const FLIGHT := 0.5
const TICK := 0.5
const GLOW := 1.0
## Between one age-end row appearing and the next.
const ROW_STAGGER := 0.15
const FAST_SHARE := 0.5


class Step:
	extends RefCounted
	var kind: Kind
	var seat := -1
	var card: CardData = null
	var stage := 0             # 1-based, for the stage kinds
	var delay := 0.0
	var duration := 0.0
	var from_value := 0        # TICK_COINS
	var to_value := 0

	func describe() -> String:
		return "%s seat %d%s%s at %.2f for %.2f" % [Kind.find_key(kind), seat,
			(" " + String(card.id)) if card != null else "",
			(" stage %d" % stage) if stage > 0 else "", delay, duration]


## How long an animation of `seconds` at *Normal* lasts at `speed`; 0 at `OFF`.
static func scaled(seconds: float, speed: Settings.AnimationSpeed) -> float:
	match speed:
		Settings.AnimationSpeed.OFF: return 0.0
		Settings.AnimationSpeed.FAST: return seconds * FAST_SHARE
	return seconds


## The steps for one turn. `coins_before` and `coins_after` are your coins as
## the table showed them either side of it -- counted from the snapshots, not
## the events, because a turn moves coins in several events (buying, selling,
## a Tavern, a neighbour buying from you) and the count is what ticks.
static func steps(events: Array[GameEvent], own_seat: int, coins_before: int,
		coins_after: int, speed: Settings.AnimationSpeed) -> Array[Step]:
	var plan: Array[Step] = []
	if speed == Settings.AnimationSpeed.OFF:
		return plan
	var flight := scaled(FLIGHT, speed)
	var sold := false
	for event: GameEvent in events:
		var own := event.seat == own_seat
		match event.kind:
			GameEvent.Kind.CARD_BUILT:
				plan.append(_step(Kind.FLY_TO_TILE if own else Kind.GLOW_CARD, event.seat,
					event.card, 0, 0.0, flight if own else scaled(GLOW, speed)))
			GameEvent.Kind.WONDER_STAGE_BUILT:
				plan.append(_step(Kind.FLY_TO_STAGE if own else Kind.GLOW_STAGE, event.seat,
					event.card, event.amount, 0.0, flight if own else scaled(GLOW, speed)))
			GameEvent.Kind.CARD_DISCARDED:
				if own:
					sold = true
					plan.append(_step(Kind.FLY_TO_COINS, event.seat, event.card, 0, 0.0, flight))
	if coins_after != coins_before:
		# A sale's coins tick as the card arrives, not before it leaves.
		var tick := _step(Kind.TICK_COINS, own_seat, null, 0, flight if sold else 0.0, scaled(TICK, speed))
		tick.from_value = coins_before
		tick.to_value = coins_after
		plan.append(tick)
	return plan


## When each age-end row appears, for `rows` rows at `speed`: [] at `OFF`.
static func row_delays(rows: int, speed: Settings.AnimationSpeed) -> Array[float]:
	var delays: Array[float] = []
	if speed == Settings.AnimationSpeed.OFF:
		return delays
	for row in rows:
		delays.append(row * scaled(ROW_STAGGER, speed))
	return delays


## The last moment anything in `plan` is still moving.
static func length_of(plan: Array[Step]) -> float:
	var end := 0.0
	for step: Step in plan:
		end = maxf(end, step.delay + step.duration)
	return end


static func _step(kind: Kind, seat: int, card: CardData, stage: int, delay: float,
		duration: float) -> Step:
	var step := Step.new()
	step.kind = kind
	step.seat = seat
	step.card = card
	step.stage = stage
	step.delay = delay
	step.duration = duration
	return step
