class_name PlayerAreaView
extends PanelContainer

## One seat on the table: whose it is, its coins, shields and points so far
## (`SeatSnapshot.score`, beside a crown), its wonder board
## as large as the slot allows, and its city as tiles -- one per card, the
## effect cut from its own face (`CityTiles`): since PL3c the resources in a
## row above the board and the rest over its art, as Board Game Arena lays
## them out (the owner's choice).
##
## Used for your own seat at every table size, for every seat at three or four
## players, and for your two neighbours at five to seven.
##
## **The city as art is the seat view's**, since V3: the stacks of whole
## cards, and since PL3b the totals the table used to show -- what the city
## makes each turn, and its science. A tap on the board asks for that view --
## `seat_opened`, the same signal a compact strip sends -- and the table opens
## it. A tile asks for its own card, `card_opened`, and the fold for the whole
## city's tiles, `fold_opened`.
##
## Production is per turn because that is how 7 Wonders works: resources are
## never stockpiled, and every producer makes its resource again each turn.
## It is the seat's own-use production, copied out of Core by `SeatSnapshot`,
## so it is what the cost resolver will let this seat build with.

signal seat_opened(seat: int)
signal card_opened(card: CardData)
signal fold_opened(seat: int, from: Control, by_hover: bool)
## A recruited leader's tile was tapped (LD8b).
signal leader_opened(leader: LeaderData)

@onready var _caption: Label = %Caption
@onready var _name: Label = %Name
@onready var _coins: IconCount = %Coins
@onready var _shields: IconCount = %Shields
@onready var _points: IconCount = %Points
@onready var _decision: DecisionMark = %Decision
@onready var _board: WonderBoardView = %Board
@onready var _resources: CityTiles = %Resources
@onready var _leaders: HBoxContainer = %Leaders

var _snapshot: SeatSnapshot = null
var _caption_text := ""
var _decision_state := DecisionMark.State.NONE
## The tiles over the board's art: every colour but the resources. Made here
## and laid on the board's overlay, which is the board's own node.
var _tiles := CityTiles.new()

## How tall the tiles on the table are at most, in both rows.
const TABLE_TILE_HEIGHT := 36.0


func _ready() -> void:
	_board.wonder_chosen.connect(_on_wonder_chosen)
	_tiles.colours = CityTiles.OTHER_COLOURS
	# As tall as the resources row's: BGA's size, and the art still shows.
	_tiles.max_height = TABLE_TILE_HEIGHT
	_board.overlay().add_child(_tiles)
	for row: CityTiles in [_resources, _tiles]:
		row.card_opened.connect(card_opened.emit)
		row.fold_opened.connect(_on_fold_opened)
	_refresh()
	_decision.show_state(_decision_state)


## `caption` says whose seat this is -- "You", "Left neighbour" -- and is
## hidden when empty. Safe before the node is ready.
func show_seat(snapshot: SeatSnapshot, caption: String = "") -> void:
	_snapshot = snapshot
	_caption_text = caption
	_refresh()


func snapshot() -> SeatSnapshot:
	return _snapshot


func caption() -> String:
	return _caption_text


## "Wood 2, Stone 1, Clay/Ore 1" -- every fixed unit by resource, then each
## either-or producer by what it offers, like ones counted together. Resources
## in `Enums.ResourceType` order, so two seats read the same way.
static func production_text(production: PackedInt32Array, choices: Array[PackedInt32Array]) -> String:
	var parts := PackedStringArray()
	for type: int in Enums.ResourceType.values():
		var units := production[type] if type < production.size() else 0
		if units > 0:
			parts.append("%s %d" % [CardView.resource_name(type), units])
	var order := PackedStringArray()
	var counts := {}
	for options: PackedInt32Array in choices:
		var names := PackedStringArray()
		for type: int in options:
			names.append(CardView.resource_name(type))
		var key := "/".join(names)
		if not counts.has(key):
			order.append(key)
			counts[key] = 0
		counts[key] += 1
	for key: String in order:
		parts.append("%s %d" % [key, counts[key]])
	return ", ".join(parts) if not parts.is_empty() else "Nothing"


func _refresh() -> void:
	# The @onready reference is the guard, not `is_node_ready()`: that flag is
	# set by the tree, not by a hand-sent NOTIFICATION_READY. docs/15.
	if _resources == null:
		return
	_caption.text = caption_line(_caption_text, _snapshot)
	_caption.visible = not _caption.text.is_empty()
	if _snapshot == null:
		for count: IconCount in [_coins, _shields, _points]:
			count.show_value("", "")
		_name.text = ""
		for row: CityTiles in [_resources, _tiles]:
			row.show_cards([] as Array[CardData])
		_board.show_wonder(null, 0)
		_show_leaders([] as Array[LeaderData])
		return
	_name.text = _snapshot.display_name()
	_coins.show_value(str(_snapshot.coins), DisplayNames.count_text(_snapshot.coins, "coin", "coins"))
	_shields.show_value(str(_snapshot.shields), DisplayNames.count_text(_snapshot.shields, "shield", "shields"))
	show_points(_points, _snapshot)
	_board.show_wonder(_snapshot.wonder, _snapshot.stages_built)
	for row: CityTiles in [_resources, _tiles]:
		row.show_cards(_snapshot.structures)
	_show_leaders(_snapshot.leaders)


## A seat's points so far beside a crown, in a board's heading, a strip and
## the seat view alike; empty for a snapshot without a score.
static func show_points(counter: IconCount, snapshot: SeatSnapshot) -> void:
	if snapshot.score == null:
		counter.show_value("", "")
		return
	counter.show_value(str(snapshot.points()), DisplayNames.points_words(snapshot.points()))


func _on_wonder_chosen(_wonder: WonderData) -> void:
	if _snapshot != null:
		seat_opened.emit(_snapshot.seat)


## The tiles over the board: every colour but brown and grey.
func tiles() -> CityTiles:
	return _tiles


## The row above the board: brown and grey, the resources.
func resources() -> CityTiles:
	return _resources


## Where `card` of this city is seen, in whichever row holds it: its tile, or
## the fold hiding it. Null for a card not built here.
func tile_for(card: CardData) -> Control:
	for row: CityTiles in [_resources, _tiles]:
		var found := row.tile_for(card)
		if found != null:
			return found
	return null


func _on_fold_opened(from: Control, by_hover: bool) -> void:
	if _snapshot != null:
		fold_opened.emit(_snapshot.seat, from, by_hover)


## Whether this seat's person has picked this turn (`DecisionMark`). Kept
## across `show_seat()`, which a turn's redraw calls on its own.
func show_decision(state: DecisionMark.State) -> void:
	_decision_state = state
	if _decision != null:
		_decision.show_state(state)


## The state last shown, whether or not the node is ready yet.
func decision_state() -> DecisionMark.State:
	return _decision_state


func decision() -> DecisionMark:
	return _decision


func coins() -> IconCount:
	return _coins


func board() -> WonderBoardView:
	return _board


## The small line over a board's heading: whose seat ("Left neighbour"), and
## online -- where the heading is the player's name -- the city after it:
## "Left neighbour -- The Colossus of Rhodes" (ON5).
static func caption_line(caption: String, snapshot: SeatSnapshot) -> String:
	if snapshot == null or snapshot.player_name.is_empty():
		return caption
	return snapshot.city_name() if caption.is_empty() else "%s -- %s" % [caption, snapshot.city_name()]


## The recruited leaders' tiles, in the order recruited (LD8b).
func leader_tiles() -> Array[LeaderTile]:
	var out: Array[LeaderTile] = []
	if _leaders != null:
		for child in _leaders.get_children():
			if child is LeaderTile and not child.is_queued_for_deletion():
				out.append(child)
	return out


## A row of the seat's recruited leaders, under its name, as tall as the city's
## tiles; hidden while it has none, so a game without Leaders looks as before.
## Settled in LD8b (docs/19): the owner may overrule.
func _show_leaders(leaders: Array[LeaderData]) -> void:
	for child: Node in _leaders.get_children():
		_leaders.remove_child(child)
		child.queue_free()
	for leader in leaders:
		var tile := LeaderTile.new()
		tile.custom_minimum_size = Vector2(LeaderTile.aspect() * TABLE_TILE_HEIGHT, TABLE_TILE_HEIGHT)
		tile.show_leader(leader)
		tile.leader_chosen.connect(leader_opened.emit)
		_leaders.add_child(tile)
	_leaders.visible = not leaders.is_empty()
