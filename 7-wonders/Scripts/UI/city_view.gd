class_name CityView
extends HBoxContainer

## A seat's city: one stack of card art per colour, in `Enums.CardColor`
## order -- brown and grey first, the way the physical game is laid out,
## because production is what a neighbour looks at before buying from you.
##
## Each stack is a vertical `CardStack`: the cards overlap so only each one's
## top band shows -- where the effect and the cost are printed -- and the last
## is whole, with the colour's count above it. Colours with no cards are left
## out. The stacks share the width equally and fit their cards into it at the card's shape,
## so a narrow slot draws smaller cards rather than a wider screen.
##
## Built in session V2 inside `PlayerAreaView`; moved out whole in V3, when the
## city left the table for the seat view.
##
## Every card opens large on a tap: `card_opened`. What opening means is the
## table's business.

signal card_opened(card: CardData)

const CARD_SCENE := preload("res://Scenes/Components/card.tscn")

## How much of each card in a stack shows: the top quarter, where every card
## prints its name and effect -- about 116px of the 465 in the 2nd edition
## art, checked on the Academy and the Decorators Guild. `CardStack` keeps even that
## at least 48px, so a card is never too thin to tap.
const CITY_BAND := 0.25

## Stacks as tall as it takes for their cards to be as wide as their column,
## for a page that scrolls -- the seat view (V4). Off, they fit the height given.
@export var grow_to_width := false

var _snapshot: SeatSnapshot = null


## The seat whose city to draw, or null for none. Safe at any time: it holds
## no @onready references.
func show_city(snapshot: SeatSnapshot) -> void:
	_snapshot = snapshot
	_refresh()


func snapshot() -> SeatSnapshot:
	return _snapshot


## What heads a colour's stack: its count, "3 cards". The colour itself is
## the art's, and a name would not fit a stack at seven colours.
static func stack_title(count: int) -> String:
	return DisplayNames.count_text(count, "card", "cards")


func _refresh() -> void:
	# Freed outright rather than queued, because `queue_free()` needs a running
	# tree and this is redrawn in tests that never have one. Nothing here is
	# redrawn from inside one of its own cards' signals.
	for column: Node in get_children():
		remove_child(column)
		column.free()
	if _snapshot == null:
		return
	for color: int in Enums.CardColor.values():
		var cards := _snapshot.structures_of(color)
		if cards.is_empty():
			continue
		var column := VBoxContainer.new()
		column.name = DisplayNames.color_name(color)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title := Label.new()
		title.text = stack_title(cards.size())
		title.theme_type_variation = &"Caption"
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		column.add_child(title)
		var stack := CardStack.new()
		stack.name = "Stack"
		stack.vertical = true
		stack.visible_fraction = CITY_BAND
		stack.gap = 0.0
		stack.centered = false
		stack.grow_to_width = grow_to_width
		stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.add_child(stack)
		for card: CardData in cards:
			var view: CardView = CARD_SCENE.instantiate()
			stack.add_child(view)
			view.show_card(card)
			view.card_chosen.connect(_on_card_chosen)
		add_child(column)


func _on_card_chosen(card: CardData) -> void:
	card_opened.emit(card)
