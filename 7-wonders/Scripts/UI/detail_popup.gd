class_name DetailPopup
extends Control

## The large view of one thing on the table, over everything else. A card
## tapped in hand opens here with its actions; a card tapped in a city opens
## here with none. (V2 showed a board here too; since V3 a board opens the
## seat view, `SeatPopup`, instead.)
##
## It closes the way `SeatPopup` does, and for the same reasons: a tap outside
## the panel, the Close button, or `ui_cancel` -- never the pointer moving
## away, which a touchscreen does not have. Closing without pressing an
## action plays nothing: that is how a player backs out of a card. The
## tap-outside rule is mouse filters, not geometry -- the root STOPs, the
## centring container IGNOREs, the panel STOPs.
##
## It sits after the seat popup in the table, so it draws over it: a card
## opened from inside an opened seat stacks on top, and a tap outside it
## closes only it. `ui_cancel` likewise reaches this popup first, because
## `_input` runs from the last node in the tree backwards, and it marks the
## event handled.
##
## Pressing an action closes the popup and then passes the move on: the move
## resolves a turn and redraws the table, and a popup still open over the new
## hand would be showing a card that is gone.

signal move_chosen(move: Move)
signal closed

@onready var _close: Button = %Close
@onready var _card_view: CardDetailView = %Card


func _ready() -> void:
	_close.pressed.connect(close)
	_card_view.move_chosen.connect(_on_move_chosen)


## Opens on `card`, with a button for each of `moves` -- none to only look.
## Opening while open replaces what is shown. `trade` words whom a move
## pays -- `CardDetailView.show_card()`.
func open_card(card: CardData, moves: Array[Move] = [], trade: TradeChoices = null) -> void:
	_card_view.show_card(card, moves, trade)
	visible = true


## Opens on a leader, to look at (LD8b).
func open_leader(leader: LeaderData) -> void:
	_card_view.show_leader(leader)
	visible = true


## Idempotent: `closed` is emitted once per close.
func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func is_open() -> bool:
	return visible


## The card on show, or null.
func card() -> CardData:
	return _card_view.card() if visible else null


## The leader on show, or null.
func leader() -> LeaderData:
	return _card_view.leader() if visible else null


## A press that reached the root missed the panel: close -- a real press only,
## never a mouse-wheel turn. See `SeatPopup.is_tap()`.
func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button != null and button.pressed and SeatPopup.is_tap(button):
		close()
		accept_event()


func _input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		var viewport := get_viewport()
		if viewport != null:
			viewport.set_input_as_handled()


func _on_move_chosen(move: Move) -> void:
	close()
	move_chosen.emit(move)
