class_name PlayerStripView
extends Button

## One seat in a single row: city, wonder progress, coins, shields, science
## and cards by colour. Used for distant seats at five to seven players, and
## for every opponent at phone density, where a full area does not fit.
##
## Tapping it asks for the seat's full board. It emits the seat index and
## nothing more; the table decides what opening means. That is the only way
## to reach the detail a strip leaves out, and it is a tap on purpose -- hover
## does not exist on a touchscreen, and nothing may be reachable by hover
## alone. See docs/14.

signal seat_opened(seat: int)

## Thumb-sized: the milestone's floor is 48, and a row that is also a button
## gets a little more.
const MIN_HEIGHT := 56.0

@onready var _content: Control = %Content
@onready var _name: Label = %Name
@onready var _stages: Label = %Stages
@onready var _coins: IconCount = %Coins
@onready var _shields: IconCount = %Shields
@onready var _points: IconCount = %Points
@onready var _decision: DecisionMark = %Decision
@onready var _science: Label = %Science
@onready var _colors: Label = %Colors

var _snapshot: SeatSnapshot = null
var _caption_text := ""
var _decision_state := DecisionMark.State.NONE


func _ready() -> void:
	pressed.connect(_on_pressed)
	_decision.show_state(_decision_state)
	_refresh()


## `caption` goes in front of the city name -- "Left neighbour" -- and is
## left out when empty. Safe before the node is ready.
func show_seat(snapshot: SeatSnapshot, caption: String = "") -> void:
	_snapshot = snapshot
	_caption_text = caption
	_refresh()


func snapshot() -> SeatSnapshot:
	return _snapshot


func seat() -> int:
	return _snapshot.seat if _snapshot != null else -1


## "Wonder 2/3". The denominator is the board's own stage count -- two, three
## or four -- never an assumed three.
static func stages_text(built: int, total: int) -> String:
	return "Wonder %d/%d" % [built, total]


## "Tablet 2, Compass 0, Gear 1, Any 1". Every symbol is listed even at zero,
## because a science race is read by the gaps. Wildcards only when there are
## some, since most seats never have one.
static func science_text(counts: PackedInt32Array, wildcards: int) -> String:
	var parts := PackedStringArray()
	for symbol: int in Enums.ScienceSymbol.values():
		var count := counts[symbol] if symbol < counts.size() else 0
		parts.append("%s %d" % [DisplayNames.science_name(symbol), count])
	if wildcards > 0:
		parts.append("%s %d" % [DisplayNames.WILDCARD_NAME, wildcards])
	return ", ".join(parts)


## "Brown 3, Grey 1, Red 2". Only the colours the seat has; an empty city
## says so rather than showing nothing.
static func colors_text(counts: PackedInt32Array) -> String:
	var parts := PackedStringArray()
	for color: int in Enums.CardColor.values():
		var count := counts[color] if color < counts.size() else 0
		if count > 0:
			parts.append("%s %d" % [DisplayNames.color_name(color), count])
	return ", ".join(parts) if not parts.is_empty() else "No cards"


func _refresh() -> void:
	# The @onready reference is the guard, not `is_node_ready()`. docs/15.
	if _name == null:
		return
	if _snapshot == null:
		for count: IconCount in [_coins, _shields, _points]:
			count.show_value("", "")
		for label: Label in [_name, _stages, _science, _colors]:
			label.text = ""
		return

	var city := _snapshot.name_and_city()
	_name.text = city if _caption_text.is_empty() else "%s: %s" % [_caption_text, city]
	_stages.text = stages_text(_snapshot.stages_built,
		_snapshot.wonder.stage_count() if _snapshot.wonder != null else 0)
	_coins.show_value(str(_snapshot.coins), DisplayNames.count_text(_snapshot.coins, "coin", "coins"))
	_shields.show_value(str(_snapshot.shields), DisplayNames.count_text(_snapshot.shields, "shield", "shields"))
	PlayerAreaView.show_points(_points, _snapshot)
	_science.text = science_text(_snapshot.science, _snapshot.science_wildcards)
	_colors.text = colors_text(_snapshot.color_counts)
	_fit_to_content()


## A Button is not a Container, so the rows laid out inside it never count
## towards its minimum size. Left alone, the strip reports 8px across -- found
## by laying out a real seven-player table -- and the table is free to squeeze
## it until its text runs out over the neighbours on either side.
##
## Overriding `_get_minimum_size()` does not help: on a Button, 4.7.2 ignores a
## script's override of it. So the content's width is copied into
## `custom_minimum_size` whenever the text changes. The labels that may be cut
## short -- the name and the colour counts -- carry an ellipsis and report
## almost no width, so what this asks for is only what cannot be cut.
func _fit_to_content() -> void:
	var needed := _content.get_combined_minimum_size()
	custom_minimum_size = Vector2(needed.x, maxf(MIN_HEIGHT, needed.y))


## Whether this seat's person has picked this turn (`DecisionMark`).
func show_decision(state: DecisionMark.State) -> void:
	_decision_state = state
	if _decision != null:
		_decision.show_state(state)
		_fit_to_content()


## The state last shown, whether or not the node is ready yet.
func decision_state() -> DecisionMark.State:
	return _decision_state


func decision() -> DecisionMark:
	return _decision


func _on_pressed() -> void:
	if _snapshot != null:
		seat_opened.emit(_snapshot.seat)
