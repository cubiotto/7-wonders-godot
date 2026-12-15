class_name HandView
extends VBoxContainer

## The human's hand: one card per card held, drawn as art, as large as the
## row allows.
##
## Told every card against every action -- `Match.human_options()` -- and
## computes nothing. A card is shown playable when one of its builds is
## legal, and dimmed when none is.
##
## Picking is two taps, card then action, and never one. Every card can at
## least be discarded, so a single tap on a card could not know what was
## meant; and on a touchscreen a mis-tap that played a card at once could not
## be taken back. The first tap opens the card large with its actions --
## `card_opened`, which the table answers with its `DetailPopup` -- so the
## words the face no longer carries come free on the way. The second is an
## action there, which comes back through `choose()` and leaves as
## `move_chosen`, exactly as it did when the actions lived in this row.
##
## ## How the options are grouped
##
## One group per card *held*, not per distinct card: at higher player counts a
## hand can hold two copies of one card, which are one `CardData` and must
## still be two cards on screen. The options arrive in hand order with each
## card's paid build first (see `Match.human_options()`), so a paid build
## starts a new group.

signal move_chosen(move: Move)

## A card was tapped: show it with everything it can do.
signal card_opened(card: CardData, moves: Array[Move])

const CARD_SCENE := preload("res://Scenes/Components/card.tscn")

@onready var _prompt: Label = %Prompt
@onready var _cards: CardStack = %Cards

var _options: Array[Move] = []
var _groups: Array = []            # of Array[Move], one per card held
var _selected := -1                # index into _groups
var _pick: Move = null             # the move picked this turn, still changeable


func _ready() -> void:
	_refresh_cards()


## Replaces the hand. An empty list means the human is not being asked, and
## the hand shows nothing to pick. `pick` is the move already picked this
## turn, at a table still waiting on others (2026-10-25): its card is framed
## as the pick, and any card may be picked again in its place.
##
## The same hand again -- online, every other seat's pick redraws the screen
## with options decoded afresh -- changes nothing (2026-11-29, the owner's
## report): rebuilt, a card open large held moves this hand no longer had, so
## `choose()` ignored its buttons, and a tap landing mid-rebuild was lost.
func show_options(options: Array[Move], pick: Move = null) -> void:
	if same_moves(options, _options) and same_moves([pick], [_pick]):
		return
	_options = options.duplicate()
	_groups = group_by_card(_options)
	_pick = pick
	_selected = -1
	_refresh_cards()


func options() -> Array[Move]:
	return _options.duplicate()


## The pick shown, or null.
func pick() -> Move:
	return _pick


## What the hand says above the cards: nothing to pick, the pick and that it
## can change, or the ask. "Your pick: Altar, Build (pay 2) -- tap a card to
## change it".
static func prompt_text(has_cards: bool, pick: Move) -> String:
	if not has_cards:
		return "Waiting for the other players"
	if pick != null and pick.card != null:
		return "Your pick: %s, %s -- tap a card to change it" % [pick.card.title,
			CardDetailView.action_label(pick)]
	return "Choose a card"


## The group the pick was made from: the first holding its card. Two copies
## of one card are one `CardData`, so the first copy is the one framed. -1
## without a pick, or when no card held is the picked one.
static func picked_group(groups: Array, pick: Move) -> int:
	if pick == null:
		return -1
	for index in groups.size():
		if (groups[index][0] as Move).card == pick.card:
			return index
	return -1


## The card last tapped, or null.
func selected_card() -> CardData:
	if _selected < 0 or _selected >= _groups.size():
		return null
	return (_groups[_selected][0] as Move).card


## Everything the card last tapped can do, or nothing.
func selected_moves() -> Array[Move]:
	var moves: Array[Move] = []
	if _selected >= 0 and _selected < _groups.size():
		moves.assign(_groups[_selected])
	return moves


## What tapping the card at `index` does: remembers it and asks for it to be
## opened with its moves. Nothing here is redrawn -- the card that was tapped
## is still emitting its signal, and must not be freed from under it.
func select(index: int) -> void:
	_selected = index if index >= 0 and index < _groups.size() else -1
	if _selected >= 0:
		card_opened.emit(selected_card(), selected_moves())


## Plays `move`, if it is one this hand was offered. Anything else -- a move
## from an older hand, or from nowhere -- is ignored, so a stale popup cannot
## play a card that is no longer held.
func choose(move: Move) -> void:
	if move != null and _options.has(move):
		move_chosen.emit(move)


## Whether two lists offer the same moves, in order: the same decision (card,
## action, payment) with the same standing. Nulls match only nulls.
static func same_moves(a: Array, b: Array) -> bool:
	if a.size() != b.size():
		return false
	for index in a.size():
		var x: Move = a[index]
		var y: Move = b[index]
		if x == null or y == null:
			if x != y:
				return false
		elif x.status != y.status or SavedGame.move_decision(0, x) != SavedGame.move_decision(0, y):
			return false
	return true


## One group per card held. Each card's build opens a new group.
static func group_by_card(options: Array[Move]) -> Array:
	var groups: Array = []
	for move: Move in options:
		var opens := move.action == Enums.ActionType.BUILD_STRUCTURE
		if opens or groups.is_empty():
			var group: Array[Move] = []
			groups.append(group)
		(groups[groups.size() - 1] as Array).append(move)
	return groups


## Whether a card can be built at all this turn, and the reason to show when
## not: its one build move, legal or refused.
static func build_standing(group: Array) -> Move:
	for move: Move in group:
		if move.action == Enums.ActionType.BUILD_STRUCTURE:
			return move
	return null


func _refresh_cards() -> void:
	# The @onready reference is the guard, not `is_node_ready()`. docs/15.
	if _cards == null:
		return
	_clear(_cards)
	_prompt.text = prompt_text(not _groups.is_empty(), _pick)
	var picked := picked_group(_groups, _pick)
	for index in _groups.size():
		var group: Array = _groups[index]
		var view: CardView = CARD_SCENE.instantiate()
		_cards.add_child(view)
		view.show_card((group[0] as Move).card)
		var standing := build_standing(group)
		view.set_playable(standing != null and standing.is_legal(),
			standing.status if standing != null else Move.Status.LEGAL)
		view.set_picked(index == picked)
		view.card_chosen.connect(_on_card_chosen.bind(index))


## Removed at once, freed at the end of the frame. Not freed at once, as most
## components do: playing a card makes the controller redraw the hand while a
## signal is still being emitted, and Godot refuses to free an object
## mid-emission -- "Attempted to free a locked object". Found by playing a
## real game in a real tree; headless tests, which emit signals by hand,
## never hit it. Removing first means the old children are gone from the
## container straight away either way.
func _clear(holder: Node) -> void:
	for child: Node in holder.get_children():
		holder.remove_child(child)
		child.queue_free()


func _on_card_chosen(_card: CardData, index: int) -> void:
	select(index)


## Where each card of the hand is drawn, by card id, in screen coordinates --
## read before a move redraws the hand, so PL4 knows where a card flew from.
func card_rects() -> Dictionary:
	var rects := {}
	if _cards == null:
		return rects
	for child: Node in _cards.get_children():
		var view := child as CardView
		if view != null and view.card() != null:
			rects[view.card().id] = view.get_global_rect()
	return rects
