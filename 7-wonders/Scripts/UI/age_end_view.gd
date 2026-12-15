class_name AgeEndView
extends Control

## The end of an age: who fought whom, and what each seat won and lost.
##
## Every seat fights both neighbours, separately -- two results per seat, not
## one per pair -- so a seat can lose on one side and win on the other in the
## same age, which is the rulebook's own example. The table shows exactly
## that: one row per seat, its result against the left and against the right,
## and the tokens it now holds in all.
##
## Told the age's `CONFLICT_RESOLVED` events and the seats as they stand after
## them, and works nothing out: a token of 0 is a draw, a positive token a
## win of that many points, -1 a defeat, all as Core reported them.

signal dismissed

## The look of the header row: a theme variation name, not a style (W).
const HEADER_VARIATION := &"ColumnHeader"

## Header, then one row per seat.
const COLUMN_TITLES: PackedStringArray = ["City", "Against left", "Against right", "Tokens"]
const ROMAN: PackedStringArray = ["", "I", "II", "III"]

@onready var _title: Label = %Title
@onready var _grid: GridContainer = %Grid
@onready var _continue: Button = %Continue

var _age := 0
var _conflicts: Array[GameEvent] = []
var _seats: Array[SeatSnapshot] = []
var _human := -1


func _ready() -> void:
	_continue.pressed.connect(_on_continue_pressed)
	_refresh()


## Opens on `age`'s results. Safe before the node is ready. Events of any
## other kind are ignored, so a whole turn's report can be passed as it is.
func open(age: int, events: Array[GameEvent], seats: Array[SeatSnapshot], human: int) -> void:
	_age = age
	_conflicts = conflicts_of(events)
	_seats = seats.duplicate()
	_human = human
	visible = true
	_refresh()


func close() -> void:
	visible = false


func is_open() -> bool:
	return visible


static func conflicts_of(events: Array[GameEvent]) -> Array[GameEvent]:
	var found: Array[GameEvent] = []
	for event: GameEvent in events:
		if event.kind == GameEvent.Kind.CONFLICT_RESOLVED:
			found.append(event)
	return found


## The token `seat` took against `other`, or null if they did not fight --
## which, for two neighbours at the end of an age, would be a bug upstream.
static func token_between(conflicts: Array[GameEvent], seat: int, other: int) -> Variant:
	for event: GameEvent in conflicts:
		if event.seat == seat and event.other_seat == other:
			return event.amount
	return null


## "Won +3", "Lost -1", "Draw". A missing result says so rather than
## pretending to be a draw.
static func outcome_text(token: Variant) -> String:
	if token == null:
		return "?"
	if int(token) > 0:
		return "Won +%d" % int(token)
	if int(token) < 0:
		return "Lost %d" % int(token)
	return "Draw"


func _refresh() -> void:
	# The @onready reference is the guard, not `is_node_ready()`. docs/15.
	if _grid == null:
		return
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_title.text = "End of Age %s" % (ROMAN[_age] if _age >= 0 and _age < ROMAN.size() else str(_age))
	_grid.columns = COLUMN_TITLES.size()
	for title: String in COLUMN_TITLES:
		_add_cell(title, HEADER_VARIATION)
	for snapshot: SeatSnapshot in _seats:
		var name := snapshot.display_name() + (" (you)" if snapshot.seat == _human else "")
		_add_cell(name)
		_add_cell(outcome_text(token_between(_conflicts, snapshot.seat, snapshot.left_seat)))
		_add_cell(outcome_text(token_between(_conflicts, snapshot.seat, snapshot.right_seat)))
		_add_cell(TokenRowView.token_text(_total(snapshot.conflict_tokens)))


func _add_cell(text: String, variation := &"") -> void:
	var cell := Label.new()
	cell.text = text
	cell.theme_type_variation = variation
	_grid.add_child(cell)


func _total(tokens: Array[int]) -> int:
	var sum := 0
	for value: int in tokens:
		sum += value
	return sum


func _on_continue_pressed() -> void:
	dismissed.emit()


## Each seat's row as drawn -- its two results and its tokens, not its name --
## for PL4 to reveal one row after another: the war tokens appearing.
func result_rows() -> Array:
	var rows: Array = []
	if _grid == null:
		return rows
	var columns := COLUMN_TITLES.size()
	var cells := _grid.get_children()
	for row in range(1, cells.size() / columns):
		rows.append(cells.slice(row * columns + 1, (row + 1) * columns))
	return rows
