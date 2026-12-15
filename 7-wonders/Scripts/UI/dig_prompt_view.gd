class_name DigPromptView
extends Control

## Halicarnassus: build one card from the discard pile, for free.
##
## Told the cards on offer -- `PendingFreeBuild.options`, which Core has
## already filtered to what may legally be built, cost waived -- and emits the
## one picked, or null for none. The rulebook says the player *may* build one,
## so taking nothing is always there.
##
## Modal, and not dismissed by a tap outside. Unlike the seat popup this is a
## question the game is waiting on, so a stray tap must not answer it. Picking
## is a card, then Build: the pile can be long, and one mis-tap on a phone
## should not spend the stage.

signal dig_chosen(card: CardData)

const CARD_SCENE := preload("res://Scenes/Components/card.tscn")
const BUTTON_MIN_SIZE := Vector2(200, 56)

## The row scrolls, so its cards cannot size themselves from the space the
## way a hand does -- the space is as long as the pile. They take the row's
## height instead, at the card's shape: the scroll is 240 tall, less room for its bar.
const CARD_SIZE := Vector2(140, 217)

@onready var _prompt: Label = %Prompt
@onready var _cards: HBoxContainer = %Cards
@onready var _build: Button = %Build
@onready var _decline: Button = %Decline

var _options: Array[CardData] = []
var _selected := -1


func _ready() -> void:
	_build.pressed.connect(_on_build_pressed)
	_decline.pressed.connect(_on_decline_pressed)
	_refresh()


## Shows the offer and opens. Safe before the node is ready.
func open(options: Array[CardData]) -> void:
	_options = options.duplicate()
	_selected = -1
	visible = true
	_refresh()


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


func options() -> Array[CardData]:
	return _options.duplicate()


func selected_card() -> CardData:
	return _options[_selected] if _selected >= 0 and _selected < _options.size() else null


## What tapping the card at `index` does. Only the prompt and the Build button
## change -- the card tapped is still emitting, and is not replaced.
func select(index: int) -> void:
	_selected = index if index >= 0 and index < _options.size() else -1
	_refresh_choice()


func _refresh() -> void:
	# The @onready reference is the guard, not `is_node_ready()`. docs/15.
	if _cards == null:
		return
	# Removed now and freed at the frame's end, as HandView does: this can be
	# redrawn from inside a button's own signal. docs/15.
	for child: Node in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	for index in _options.size():
		var view: CardView = CARD_SCENE.instantiate()
		_cards.add_child(view)
		view.custom_minimum_size = CARD_SIZE
		view.show_card(_options[index])
		view.card_chosen.connect(_on_card_chosen.bind(index))
	_refresh_choice()


func _refresh_choice() -> void:
	if _build == null:
		return
	var card := selected_card()
	_build.disabled = card == null
	if _options.is_empty():
		_prompt.text = "Nothing in the discard pile can be built."
	elif card == null:
		_prompt.text = "Halicarnassus: pick a discarded card to build for free."
	else:
		# The face carries no words, so the one question the player must answer
		# -- what does this card do? -- is answered here.
		_prompt.text = prompt_for(card)
	_build.text = "Build it" if card == null else "Build %s" % card.title


## "Build Temple for free? Grants 3 VP at the end of the game."
static func prompt_for(card: CardData) -> String:
	var words := "Build %s for free?" % card.title
	var lines := CardDetailView.effect_lines(card)
	return words if lines.is_empty() else words + " " + " ".join(lines)


func _on_card_chosen(_card: CardData, index: int) -> void:
	select(index)


func _on_build_pressed() -> void:
	var card := selected_card()
	if card != null:
		dig_chosen.emit(card)


func _on_decline_pressed() -> void:
	dig_chosen.emit(null)
