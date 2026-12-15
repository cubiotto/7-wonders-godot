class_name TableAnimator
extends Control

## Plays a turn's `AnimationPlan` over the table (PL4).
##
## **Drawn over the table, never a second copy of it.** The table is redrawn
## from the snapshots first, as it always was, and is the truth; an animation
## is a picture laid over it for half a second and then removed. A flying card
## is a `TextureRect` of its art on this layer; a tile waiting for its card is
## only made transparent until the card lands; a coin count is shown counting
## up to the value the snapshot already set. Skipping, or a redraw, lands
## everything where the table already has it.
##
## **A tap skips, and nothing waits.** This layer ignores the pointer, so the
## table under it works during an animation; any press or key finishes every
## animation at once and still reaches whatever it was aimed at. Nothing in
## the game waits for an animation to end.
##
## **Out of a tree nothing is made** -- a `Tween` needs a running tree -- which
## is how every test's game screen runs. What would be played is
## `AnimationPlan`'s, and is tested there; the playing is checked in a real
## tree.
##
## Positions: where each card *was* is captured before the redraw
## (`capture()`); where it *goes* is asked of the table after it, a frame
## later, once the new tiles are laid out.

const GLOW_COLOR := &"glow"
const GLOW_TYPE := &"ArtButton"
## A tile waiting for its card reappears over this long once the card lands.
const LAND := 0.15
## How far a coin change ("+3") rises as it fades.
const FLOAT_RISE := 28.0

var _hand_rects: Dictionary = {}     # card id -> global Rect2, before the redraw
var _coins_before := 0
var _tweens: Array[Tween] = []
var _overlays: Array[Control] = []
var _restores: Array[Callable] = []   # run on finishing: modulates back, coins final
var _playing := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)


## Before a turn is applied and the table redrawn: where every card in the
## hand is, and your coins. Finishes anything still playing first, so what is
## captured is the table at rest.
func capture(table: TableView) -> void:
	finish()
	_hand_rects = table.hand_card_rects()
	var own := table.own_snapshot()
	_coins_before = own.coins if own != null else 0


func coins_before() -> int:
	return _coins_before


func is_playing() -> bool:
	return _playing


## Plays `plan` on `table`, which has just been redrawn. Returns at once; the
## animations run on their own.
func play(plan: Array[AnimationPlan.Step], table: TableView) -> void:
	if plan.is_empty() or not is_inside_tree():
		return
	_playing = true
	# The new tiles are laid out on the next frame, not before.
	await get_tree().process_frame
	if not is_inside_tree() or not _playing:
		return
	for step: AnimationPlan.Step in plan:
		match step.kind:
			AnimationPlan.Kind.FLY_TO_TILE:
				_fly(step, table.tile_for(step.seat, step.card), true)
			AnimationPlan.Kind.FLY_TO_STAGE:
				_fly(step, table.stage_marker(step.seat, step.stage), false)
			AnimationPlan.Kind.FLY_TO_COINS:
				_fly(step, table.coins_of(step.seat), false)
			AnimationPlan.Kind.TICK_COINS:
				_tick(step, table.coins_of(step.seat))
			AnimationPlan.Kind.GLOW_CARD:
				_glow(step, table.tile_for(step.seat, step.card))
			AnimationPlan.Kind.GLOW_STAGE:
				_glow(step, table.stage_marker(step.seat, step.stage))
	var end := AnimationPlan.length_of(plan) + LAND
	var done := create_tween()
	done.tween_interval(end)
	done.tween_callback(finish)
	_tweens.append(done)


## The age-end screen's rows appearing one after another -- the war tokens.
func reveal(rows: Array, speed: Settings.AnimationSpeed) -> void:
	var delays := AnimationPlan.row_delays(rows.size(), speed)
	if delays.is_empty() or not is_inside_tree():
		return
	_playing = true
	var fade := AnimationPlan.scaled(AnimationPlan.TICK, speed)
	for index in rows.size():
		for cell: Control in rows[index]:
			cell.modulate.a = 0.0
			_restores.append(_opaque.bind(cell))
			var tween := create_tween()
			tween.tween_interval(delays[index])
			tween.tween_property(cell, "modulate:a", 1.0, fade)
			_tweens.append(tween)
	var done := create_tween()
	done.tween_interval(delays[delays.size() - 1] + fade)
	done.tween_callback(finish)
	_tweens.append(done)


## Everything to where the table already has it, at once.
func finish() -> void:
	for tween: Tween in _tweens:
		if tween.is_valid():
			tween.kill()
	_tweens.clear()
	for restore: Callable in _restores:
		if restore.is_valid():
			restore.call()
	_restores.clear()
	for overlay: Control in _overlays:
		if is_instance_valid(overlay):
			overlay.queue_free()
	_overlays.clear()
	_playing = false


## A press or a key while anything plays: skip it all. Not consumed -- the
## press still does what it was aimed at.
func _input(event: InputEvent) -> void:
	if not _playing:
		return
	var press := event as InputEventMouseButton
	var touch := event as InputEventScreenTouch
	var key := event as InputEventKey
	if (press != null and press.pressed) or (touch != null and touch.pressed) \
			or (key != null and key.pressed):
		finish()


## Your card from where it sat in your hand to `target`. `hide_target`: the
## target is its new tile, which waits unseen until the card arrives.
func _fly(step: AnimationPlan.Step, target: Control, hide_target: bool) -> void:
	if step.card == null or target == null or not _hand_rects.has(step.card.id):
		# Not from the hand -- a dig, a seventh card -- so nothing flies; it
		# is simply there, and glows.
		_glow(step, target)
		return
	var from: Rect2 = _hand_rects[step.card.id]
	var to := landing(from.size, target.get_global_rect())
	var card := TextureRect.new()
	card.texture = step.card.art
	card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card.stretch_mode = TextureRect.STRETCH_SCALE
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	card.global_position = from.position
	card.size = from.size
	_overlays.append(card)
	var waits := hide_target and target is CardTile
	if waits:
		target.modulate.a = 0.0
		_restores.append(_opaque.bind(target))
	var tween := create_tween().set_parallel(true)
	tween.tween_property(card, "global_position", to.position, step.duration) \
		.set_delay(step.delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(card, "size", to.size, step.duration) \
		.set_delay(step.delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(card, "modulate:a", 0.0, LAND).set_delay(step.delay + step.duration)
	if waits:
		tween.tween_property(target, "modulate:a", 1.0, LAND).set_delay(step.delay + step.duration)
	_tweens.append(tween)


## Where a card of `card_size` lands on `target`: its own shape, as tall as the
## target, centred on it -- a card does not squash into a tile's band.
static func landing(card_size: Vector2, target: Rect2) -> Rect2:
	if card_size.y <= 0.0:
		return Rect2(target.get_center(), Vector2.ZERO)
	var height := target.size.y
	var size := Vector2(card_size.x * height / card_size.y, height)
	return Rect2(target.get_center() - size / 2.0, size)


## `target` lit up and fading back to normal: an opponent's new card, or a
## card of yours that did not come from the hand.
func _glow(step: AnimationPlan.Step, target: Control) -> void:
	if target == null:
		return
	var glow := target.get_theme_color(GLOW_COLOR, GLOW_TYPE)
	var resting := target.modulate
	target.modulate = glow
	_restores.append(_set_modulate.bind(target, resting))
	var tween := create_tween()
	tween.tween_property(target, "modulate", resting, step.duration) \
		.set_delay(step.delay).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	_tweens.append(tween)


## "+3", "−2": the change, as it floats up from the coin count. A true minus
## sign, not a hyphen, and nothing for no change.
static func coin_change_text(change: int) -> String:
	if change > 0:
		return "+%d" % change
	return "−%d" % -change if change < 0 else ""


## Your coin count, counting from what it said to what it says now, with the
## change floating up from it (the owner asked, 2026-09-25).
func _tick(step: AnimationPlan.Step, coins: IconCount) -> void:
	if coins == null:
		return
	var final_words := coins.words()
	var final_value := coins.value()
	_restores.append(coins.show_value.bind(final_value, final_words))
	coins.show_value(str(step.from_value), final_words)
	var tween := create_tween()
	tween.tween_interval(step.delay)
	tween.tween_method(func(at: float) -> void: coins.show_value(str(roundi(at)), final_words),
		float(step.from_value), float(step.to_value), step.duration)
	_tweens.append(tween)
	_float(coin_change_text(step.to_value - step.from_value), coins.get_global_rect(),
		step.delay, step.duration + LAND * 2.0)


static func _opaque(node: Control) -> void:
	if is_instance_valid(node):
		node.modulate.a = 1.0


static func _set_modulate(node: Control, color: Color) -> void:
	if is_instance_valid(node):
		node.modulate = color



## `text` just above `over`, rising and fading over `duration`.
func _float(text: String, over: Rect2, delay: float, duration: float) -> void:
	if text.is_empty():
		return
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"Heading"
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.modulate.a = 0.0
	add_child(label)
	label.reset_size()
	var start := Vector2(over.get_center().x - label.size.x / 2.0, over.position.y - label.size.y)
	label.global_position = start
	_overlays.append(label)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(label, "modulate:a", 1.0, LAND).set_delay(delay)
	tween.tween_property(label, "global_position:y", start.y - FLOAT_RISE, duration) \
		.set_delay(delay).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, duration * 0.4).set_delay(delay + duration * 0.6)
	_tweens.append(tween)
