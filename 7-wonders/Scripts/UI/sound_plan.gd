class_name SoundPlan
extends RefCounted

## What a turn sounds like, worked out from its events (PL5): which cue, when,
## and how loud. Pure -- no nodes, no players -- so the suite checks every
## sound a game would make, as it checks `AnimationPlan`.
##
## **Sounds keep time with the animations**: your card slides as it leaves the
## hand and is placed as it lands, `AnimationPlan.FLIGHT` later at your speed.
## At *Off* there is no flight to wait for, so each sound plays at once and
## only the landing is heard -- the sound is not animation, and is not turned
## off with it. Sound volumes are `Settings`', on the Sound bus.

const CARD_SLIDE := &"card_slide"
const CARD_PLACE := &"card_place"
const STAGE := &"stage"
const SELL := &"sell"
const COINS := &"coins"
const AGE_END := &"age_end"
const CLICK := &"click"
## Every cue `SoundSet` must have a sound for.
const CUES: Array[StringName] = [CARD_SLIDE, CARD_PLACE, STAGE, SELL, COINS, AGE_END, CLICK]

## The opponents' building is heard once a turn, and quieter than yours.
const OTHERS_VOLUME_DB := -8.0


class Cue:
	extends RefCounted
	var sound: StringName
	var delay := 0.0
	var volume_db := 0.0

	func describe() -> String:
		return "%s at %.2f%s" % [sound, delay, (" %.0f dB" % volume_db) if volume_db != 0.0 else ""]


## The cues for one turn. `coins_changed`: whether your coin count moved, from
## the snapshots either side, as the animation's tick is decided.
static func cues(events: Array[GameEvent], own_seat: int, coins_changed: bool,
		speed: Settings.AnimationSpeed) -> Array[Cue]:
	var plan: Array[Cue] = []
	var flies := speed != Settings.AnimationSpeed.OFF
	var landing := AnimationPlan.scaled(AnimationPlan.FLIGHT, speed)
	var sold := false
	var others_built := false
	for event: GameEvent in events:
		var own := event.seat == own_seat
		match event.kind:
			GameEvent.Kind.CARD_BUILT, GameEvent.Kind.WONDER_STAGE_BUILT:
				if not own:
					others_built = true
					continue
				if flies:
					plan.append(_cue(CARD_SLIDE, 0.0))
				plan.append(_cue(CARD_PLACE if event.kind == GameEvent.Kind.CARD_BUILT else STAGE, landing))
			GameEvent.Kind.CARD_DISCARDED:
				if own:
					sold = true
					plan.append(_cue(SELL, 0.0))
			GameEvent.Kind.AGE_ENDED:
				plan.append(_cue(AGE_END, landing))
	if coins_changed:
		plan.append(_cue(COINS, landing if sold else 0.0))
	if others_built:
		plan.append(_cue(CARD_PLACE, 0.0, OTHERS_VOLUME_DB))
	return plan


static func _cue(sound: StringName, delay: float, volume_db: float = 0.0) -> Cue:
	var cue := Cue.new()
	cue.sound = sound
	cue.delay = delay
	cue.volume_db = volume_db
	return cue
