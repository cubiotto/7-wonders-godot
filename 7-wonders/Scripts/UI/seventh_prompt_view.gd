class_name SeventhPromptView
extends Control

## Babylon Night: play the card kept from the sixth turn, as a turn of its own.
##
## Told what may be done with the card -- `Match.seventh_options()`, judged on
## that extra turn's own position -- and emits the move picked, or null to
## leave the card, which is then discarded for nothing.
##
## Leaving it is offered because the stage says the player *may* play it. It
## is never the better choice while selling the card for three coins is on
## the table, and the button says so rather than letting it look neutral.
##
## It shows the one card large, through a `CardDetailView` -- the art, what
## the card does, and its actions -- so a refused action looks and explains
## itself exactly as it does for a card in hand. Modal: a tap outside does
## not answer it.

signal seventh_chosen(move: Move)

@onready var _detail: CardDetailView = %Detail
@onready var _leave: Button = %Leave

var _options: Array[Move] = []
var _trade: TradeChoices = null


func _ready() -> void:
	_detail.move_chosen.connect(_on_move_chosen)
	_leave.pressed.connect(_on_leave_pressed)
	_refresh()


## Shows the offer and opens; `trade` words whom each action pays (PL2b).
## Safe before the node is ready.
func open(options: Array[Move], trade: TradeChoices = null) -> void:
	_options = options.duplicate()
	_trade = trade
	visible = true
	_refresh()


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


func options() -> Array[Move]:
	return _options.duplicate()


func _refresh() -> void:
	# The @onready reference is the guard, not `is_node_ready()`. docs/15.
	if _detail == null:
		return
	# Every option is for the one card, so the card is the first option's.
	_detail.show_card(_options[0].card if not _options.is_empty() else null, _options, _trade)


func _on_move_chosen(move: Move) -> void:
	seventh_chosen.emit(move)


func _on_leave_pressed() -> void:
	seventh_chosen.emit(null)
