class_name TableView
extends Control

## The table: your own seat in full along the bottom, everyone else across the
## top, in the order they actually sit.
##
## ## Where each seat goes
##
## Across the top, left to right, is the order you would see sitting at a real
## table. Seating runs clockwise, so your left neighbour sits at your left
## hand -- the left edge of the screen -- and walking on round the table from
## there passes the far side and ends with your right neighbour at the right
## edge. The walk follows `SeatSnapshot.left_seat`, which is Core's own
## `GameState.left_of()`, so the screen cannot disagree with the rules about
## who your neighbours are.
##
## ## Full or compact
##
## `mode_for()` is the whole policy, in one pure function:
##
##   * your own seat is always full
##   * at phone density every other seat is a compact strip
##   * otherwise your two neighbours are full -- they are the players you
##     trade with and fight, so they are never reduced to a strip
##   * other seats are full at three or four players and compact at five to
##     seven
##
## That reconciles two lines in docs/14 that pull against each other -- "a
## compact strip per player" at five to seven, and "the seat on your left
## cannot" be a strip -- in favour of the more specific one. It is an
## assumption, flagged there, and changing it means changing this one
## function and its table test.
##
## ## Density is told, not measured
##
## Canvas width cannot tell a phone from a desktop here: with `canvas_items`
## stretch and `expand` aspect it never drops below the 1920 base, and a 20:9
## phone gives the *widest* canvas of all. So the table is handed a `Density`
## and does not work one out. Measuring it from the device is session X.

enum Mode { FULL, COMPACT }
enum Density { DESKTOP, TABLET, PHONE }
enum Relation { OWN, LEFT, RIGHT, DISTANT }

## At or below this many players, seats other than your neighbours are shown
## in full as well.
const FULL_TABLE_MAX_PLAYERS := 4

const AREA_SCENE := preload("res://Scenes/Game/player_area.tscn")
const STRIP_SCENE := preload("res://Scenes/Game/player_strip.tscn")

@onready var _opponents: HBoxContainer = %Opponents
@onready var _own: PlayerAreaView = %Own
@onready var _popup: SeatPopup = %Popup
@onready var _hand: HandView = %Hand
@onready var _detail: DetailPopup = %Detail
@onready var _fold: CityFoldView = %Fold

var _seats: Array[SeatSnapshot] = []
var _by_seat: Dictionary = {}
## What draws each seat this redraw: a PlayerAreaView, or a PlayerStripView.
var _nodes: Dictionary = {}
var _own_seat := -1
var _decisions: Dictionary = {}          # seat -> DecisionMark.State
var _density: Density = Density.DESKTOP
## Whom the hand's moves pay, for the card view (PL2b). Set by the controller.
var _trade: TradeChoices = null


func _ready() -> void:
	_hand.card_opened.connect(_on_card_opened)
	_detail.move_chosen.connect(_hand.choose)
	_own.seat_opened.connect(_on_seat_opened)
	_own.card_opened.connect(_on_city_card_opened)
	_own.leader_opened.connect(_on_leader_opened)
	_own.fold_opened.connect(_on_fold_opened)
	_fold.card_opened.connect(_on_city_card_opened)
	_popup.card_opened.connect(_on_city_card_opened)
	_popup.leader_opened.connect(_on_leader_opened)
	_refresh()


## Lays the table out afresh. Called whenever a turn resolves, so it replaces
## everything it drew last time. An open popup stays open and is refreshed with
## its seat's new snapshot.
func show_table(seats: Array[SeatSnapshot], own_seat: int) -> void:
	_seats = seats.duplicate()
	_by_seat.clear()
	for snapshot: SeatSnapshot in _seats:
		_by_seat[snapshot.seat] = snapshot
	_own_seat = own_seat
	_refresh()


func set_density(density: Density) -> void:
	if density == _density:
		return
	_density = density
	_refresh()


func density() -> Density:
	return _density


func own_seat() -> int:
	return _own_seat


## The seat view: a seat, large, over most of the screen. Opened by a tap on
## any wonder board and by a tap on a compact strip.
func seat_view() -> SeatPopup:
	return _popup


## The human's hand, beside their own seat. The table holds it because the
## table is the screen; what goes in it is the controller's business.
func hand() -> HandView:
	return _hand


## Words for whom the hand's moves pay, shown in the card view under each
## action (PL2b). The controller sets it once it has a game.
func set_trade(trade: TradeChoices) -> void:
	_trade = trade


## The large view of a card, over everything. A card tapped in the hand
## opens here with its actions, and what an action does is the hand's. A
## card tapped in a city -- which since V3 lives in the seat view -- opens
## here with none, to be read, over the seat view.
func detail() -> DetailPopup:
	return _detail


## How a seat is currently shown.
func mode_of(seat: int) -> Mode:
	var own: SeatSnapshot = _by_seat.get(_own_seat)
	if own == null:
		return Mode.FULL
	return mode_for(relation_of(seat, own), _seats.size(), _density)


## Every seat but `own_seat`, left to right as they sit: your left neighbour
## first, your right neighbour last. Walks `left_seat` links rather than doing
## arithmetic on seat numbers, so the direction is Core's and not a guess.
static func opponents_in_order(seats: Array[SeatSnapshot], own_seat: int) -> Array[int]:
	var by_seat := {}
	for snapshot: SeatSnapshot in seats:
		by_seat[snapshot.seat] = snapshot
	var order: Array[int] = []
	if not by_seat.has(own_seat):
		return order
	var current: int = (by_seat[own_seat] as SeatSnapshot).left_seat
	# Bounded by the seat count, so a malformed ring cannot loop forever.
	while current != own_seat and by_seat.has(current) and order.size() < seats.size():
		order.append(current)
		current = (by_seat[current] as SeatSnapshot).left_seat
	return order


static func relation_of(seat: int, own: SeatSnapshot) -> Relation:
	if seat == own.seat:
		return Relation.OWN
	if seat == own.left_seat:
		return Relation.LEFT
	if seat == own.right_seat:
		return Relation.RIGHT
	return Relation.DISTANT


## The whole layout policy. See the class comment.
static func mode_for(relation: Relation, player_count: int, density: Density) -> Mode:
	if relation == Relation.OWN:
		return Mode.FULL
	if density == Density.PHONE:
		return Mode.COMPACT
	if relation == Relation.LEFT or relation == Relation.RIGHT:
		return Mode.FULL
	return Mode.FULL if player_count <= FULL_TABLE_MAX_PLAYERS else Mode.COMPACT


static func caption_for(relation: Relation) -> String:
	match relation:
		Relation.OWN: return "You"
		Relation.LEFT: return "Left neighbour"
		Relation.RIGHT: return "Right neighbour"
	return ""


func _refresh() -> void:
	# The @onready reference is the guard, not `is_node_ready()`. docs/15.
	if _opponents == null:
		return

	# The fold hangs off a button this redraw replaces, so it closes; the
	# seat view below is refreshed instead, having no such anchor.
	_fold.close()

	# Freed outright rather than queued: `queue_free()` needs a running tree,
	# and this is redrawn in tests that never have one.
	_nodes.clear()
	for child: Node in _opponents.get_children():
		_opponents.remove_child(child)
		child.free()

	var own: SeatSnapshot = _by_seat.get(_own_seat)
	if own == null:
		_own.show_seat(null)
		return
	_own.show_seat(own, caption_for(Relation.OWN))
	_nodes[_own_seat] = _own

	# Consecutive compact seats share one column, so at five to seven the
	# distant players stack up between two full neighbours.
	var strip_column: VBoxContainer = null
	for seat: int in opponents_in_order(_seats, _own_seat):
		var snapshot: SeatSnapshot = _by_seat[seat]
		var relation := relation_of(seat, own)
		var caption := caption_for(relation)
		if mode_for(relation, _seats.size(), _density) == Mode.FULL:
			strip_column = null
			var area: PlayerAreaView = AREA_SCENE.instantiate()
			area.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_opponents.add_child(area)
			area.seat_opened.connect(_on_seat_opened)
			area.card_opened.connect(_on_city_card_opened)
			area.leader_opened.connect(_on_leader_opened)
			area.fold_opened.connect(_on_fold_opened)
			area.show_seat(snapshot, caption)
			_nodes[seat] = area
		else:
			if strip_column == null:
				strip_column = VBoxContainer.new()
				strip_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				_opponents.add_child(strip_column)
			var strip: PlayerStripView = STRIP_SCENE.instantiate()
			strip_column.add_child(strip)
			strip.show_seat(snapshot, caption)
			_nodes[seat] = strip
			strip.seat_opened.connect(_on_seat_opened)

	_mark_decisions()

	if _popup.is_open() and _by_seat.has(_popup.seat()):
		_on_seat_opened(_popup.seat())


## Who has picked this turn, by seat (`DecisionMark.states_for()`): drawn on
## each board and strip, and kept for every redraw after. A seat left out is
## NONE.
func show_decisions(states: Dictionary) -> void:
	_decisions = states.duplicate()
	_mark_decisions()


## `seat`'s mark as drawn: NONE for a seat not on the table.
func decision_of(seat: int) -> DecisionMark.State:
	var node: Control = _nodes.get(seat)
	if node is PlayerAreaView:
		return (node as PlayerAreaView).decision_state()
	if node is PlayerStripView:
		return (node as PlayerStripView).decision_state()
	return DecisionMark.State.NONE


func _mark_decisions() -> void:
	for seat: int in _nodes:
		var state: DecisionMark.State = _decisions.get(seat, DecisionMark.State.NONE)
		var node: Control = _nodes[seat]
		if node is PlayerAreaView:
			(node as PlayerAreaView).show_decision(state)
		elif node is PlayerStripView:
			(node as PlayerStripView).show_decision(state)


func _on_seat_opened(seat: int) -> void:
	var own: SeatSnapshot = _by_seat.get(_own_seat)
	var snapshot: SeatSnapshot = _by_seat.get(seat)
	if own == null or snapshot == null:
		return
	_popup.open(snapshot, caption_for(relation_of(seat, own)))


func _on_card_opened(card: CardData, moves: Array[Move]) -> void:
	_detail.open_card(card, moves, _trade)


func _on_city_card_opened(card: CardData) -> void:
	_detail.open_card(card)


## A recruited leader, from a board or the seat view (LD8b).
func _on_leader_opened(leader: LeaderData) -> void:
	_detail.open_leader(leader)


## A seat's "+N ▸": the whole city's tiles, beside the button (PL3b).
func _on_fold_opened(seat: int, from: Control, by_hover: bool) -> void:
	var snapshot: SeatSnapshot = _by_seat.get(seat)
	if snapshot != null:
		_fold.open(snapshot, from, by_hover)


func fold() -> CityFoldView:
	return _fold


# --- where things are, for PL4's animations -----------------------------------

## Your seat as the table last drew it.
func own_snapshot() -> SeatSnapshot:
	return _by_seat.get(_own_seat)


## Where each card of your hand is drawn, by card id.
func hand_card_rects() -> Dictionary:
	return _hand.card_rects() if _hand != null else {}


## Where `card` of `seat`'s city is seen: its tile, the fold hiding it, or --
## for a seat drawn as a strip -- the strip. Null for a seat or card not there.
func tile_for(seat: int, card: CardData) -> Control:
	var node: Control = _nodes.get(seat)
	if node is PlayerAreaView:
		return (node as PlayerAreaView).tile_for(card)
	if node is PlayerStripView and card != null and (node as PlayerStripView).snapshot().structures.has(card):
		return node
	return null


## The marker of `seat`'s wonder stage `stage` (1-based), or its strip.
func stage_marker(seat: int, stage: int) -> Control:
	var node: Control = _nodes.get(seat)
	if node is PlayerAreaView:
		return (node as PlayerAreaView).board().stage_marker(stage)
	return node as PlayerStripView


## `seat`'s coin count, where it is drawn in full; null for a strip.
func coins_of(seat: int) -> IconCount:
	var node: Control = _nodes.get(seat)
	return (node as PlayerAreaView).coins() if node is PlayerAreaView else null
