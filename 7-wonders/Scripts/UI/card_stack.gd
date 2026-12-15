class_name CardStack
extends Container

## Cards at their printed shape, as large as the space allows, in a row or in an
## overlapping stack.
##
## A hand is a row: every card whole, a gap between. A colour in a city is a
## stack, the way the physical game is laid out: each card overlaps the one
## before it, so only its top band shows -- the band where the effect and the
## cost are printed -- and the last card is whole.
##
## **The size comes from the space, not from a constant.** The container is
## given a rect by its parent and fits its cards into it at their shape; a slot twice
## the size draws cards twice the size. That is what lets session X scale the
## densities rather than rebuild them. The only fixed number is the touch
## floor: every card shows at least `CardView.TOUCH_FLOOR` pixels of itself
## along the axis, so each one can be tapped on its own. In a small stack that
## means more than the printed band shows; the stack grows rather than
## letting a card become too thin to hit.
##
## The arithmetic is a pure static function, `card_rects()`, so it is tested
## without a tree. Laying the children out is only applying its answer.
##
## Children are laid out in order, later ones on top: in a stack a tap on a
## band reaches the card that band belongs to, because the card after it
## starts below the band.

## True for a stack running downwards, false for a row running across.
@export var vertical := false

## How much of each card but the last shows along the axis, as a share of the
## card's length there. 1.0 for a row of whole cards; the printed band for a
## stack.
@export_range(0.0, 1.0) var visible_fraction := 1.0

## Added to each card's step: the space between whole cards in a row.
@export var gap := 8.0

## A vertical stack on a page that scrolls: ask for the height that lets the
## cards be as wide as the column, since height is free there and width is
## not. The seat view's city (V4). Off, a stack fits the height it is given.
@export var grow_to_width := false

## Whether the cards sit in the middle of the axis or at its start.
@export var centered := true


func _get_minimum_size() -> Vector2:
	var count := _cards().size()
	if count == 0:
		return Vector2.ZERO
	var card := CardView.MIN_SIZE
	if vertical and grow_to_width and size.x > card.x:
		var width := minf(size.x, CardView.NATIVE_SIZE.x)
		card = Vector2(width, width / CardView.ASPECT)
	var length := card.y if vertical else card.x
	var along := length + (count - 1) * step_for(length, visible_fraction, gap)
	# Only the height grows: a minimum width taken from the current width would
	# stop the column from ever narrowing again.
	return Vector2(CardView.MIN_SIZE.x, along) if vertical else Vector2(along, card.y)


func _notification(what: int) -> void:
	# A stack that grows to its width asks for a new height when the width
	# changes. The width comes from the row it sits in, never from this
	# height, so asking cannot feed back into itself.
	if what == NOTIFICATION_RESIZED and grow_to_width:
		update_minimum_size()
		return
	if what != NOTIFICATION_SORT_CHILDREN:
		return
	var cards := _cards()
	var rects := card_rects(cards.size(), size, vertical, visible_fraction, gap, centered)
	for index in cards.size():
		fit_child_in_rect(cards[index], rects[index])


## The distance from one card to the next along the axis. Never under the
## touch floor, so every card keeps a strip of itself that can be hit.
static func step_for(card_length: float, fraction: float, spacing: float) -> float:
	return maxf(card_length * fraction + spacing, CardView.TOUCH_FLOOR)


## Where each of `count` cards goes in `space`. Every rect is card-shaped, all the
## same size, and as large as fits both ways -- never smaller than
## `CardView.MIN_SIZE`, which the minimum size keeps room for.
static func card_rects(count: int, space: Vector2, is_vertical: bool, fraction: float,
		spacing: float, is_centered: bool) -> Array[Rect2]:
	var rects: Array[Rect2] = []
	if count <= 0:
		return rects
	var along_space := space.y if is_vertical else space.x
	var cross_space := space.x if is_vertical else space.y

	# The longest card, along the axis, that fits `count` of them. The total
	# is card + (count - 1) * step, and the step is either the visible share
	# plus the gap or the touch floor, whichever is larger; try the first and
	# fall back to the floor if the share would come out under it.
	var along_limit := along_space
	if count > 1:
		along_limit = (along_space - (count - 1) * spacing) / (1.0 + (count - 1) * fraction)
		if along_limit * fraction + spacing < CardView.TOUCH_FLOOR:
			along_limit = along_space - (count - 1) * CardView.TOUCH_FLOOR

	# Everything below is in card width, the one number a card of fixed shape needs.
	var width_from_along := along_limit * CardView.ASPECT if is_vertical else along_limit
	var width_from_cross := cross_space if is_vertical else cross_space * CardView.ASPECT
	# Never past the art's own size, however much room there is.
	var width := maxf(minf(minf(width_from_along, width_from_cross), CardView.NATIVE_SIZE.x),
		CardView.MIN_SIZE.x)
	var card := Vector2(width, width / CardView.ASPECT)

	var length := card.y if is_vertical else card.x
	var step := step_for(length, fraction, spacing)
	var total := length + (count - 1) * step
	var start := maxf((along_space - total) / 2.0, 0.0) if is_centered else 0.0
	var cross := maxf(((space.x - card.x) if is_vertical else (space.y - card.y)) / 2.0, 0.0)
	for index in count:
		var offset := start + index * step
		var at := Vector2(cross, offset) if is_vertical else Vector2(offset, cross)
		rects.append(Rect2(at, card))
	return rects


func _cards() -> Array[Control]:
	var cards: Array[Control] = []
	for child: Node in get_children():
		var control := child as Control
		if control != null and control.visible:
			cards.append(control)
	return cards
