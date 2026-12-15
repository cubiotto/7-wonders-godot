class_name TokenRowView
extends HBoxContainer

## A seat's conflict tokens: one mark per token won or lost, and the total.
##
## Tokens are plain ints on `PlayerState.conflict_tokens` -- +1, +3 or +5 for a
## victory by age, -1 for a defeat -- so there is nothing to look up and no
## token resource to load. `Data/Tokens/` is empty on purpose.
##
## The total can be negative, and is shown signed. A seat that lost every
## fight is at -6, and hiding that behind an unsigned number would misreport
## the one thing this row exists to say.
##
## Since session W the total is an `IconCount` beside a laurel -- the wreath
## the game's victory tokens show -- with the words as its tooltip.

@onready var _marks: HBoxContainer = %Marks
@onready var _total: IconCount = %Total

var _tokens: Array[int] = []


func _ready() -> void:
	_refresh()


## Replaces what is shown. Called every age end, so the old marks have to go --
## appending would leave a row that only ever grows.
func show_tokens(tokens: Array[int]) -> void:
	_tokens = tokens.duplicate()
	_refresh()


func tokens() -> Array[int]:
	return _tokens.duplicate()


func total() -> int:
	var sum := 0
	for value: int in _tokens:
		sum += value
	return sum


## "+3", "-1", "0". Always signed, because an unsigned defeat reads as a win.
static func token_text(value: int) -> String:
	return "+%d" % value if value > 0 else str(value)


func _refresh() -> void:
	# See CardView._refresh(): `is_node_ready()` is set by the tree, not by a
	# hand-sent NOTIFICATION_READY, so the @onready reference is the test.
	if _marks == null:
		return
	# Removed and freed outright, not queued. `queue_free()` needs a running
	# SceneTree to drain the queue, and this row is built and redrawn in tests
	# that never add it to one.
	for mark: Node in _marks.get_children():
		_marks.remove_child(mark)
		mark.free()
	for value: int in _tokens:
		var mark := Label.new()
		mark.text = token_text(value)
		_marks.add_child(mark)
	_total.show_value(token_text(total()), "Conflict tokens: %s" % token_text(total()))
