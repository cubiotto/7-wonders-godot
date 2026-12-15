class_name ScoreView
extends Control

## The end of the game: every seat's seven scoring columns, ranked, and who
## won.
##
## The columns run in the rulebook's own order -- military, treasury, wonders,
## civilian, science, commercial, guilds -- which is also `ScoreBreakdown`'s,
## and the rows in `Standings`' order, best first. Nothing is added up here:
## the total is `ScoreBreakdown.total()`, and the winners are
## `Standings.winners`, which already applies the tie-break -- most coins --
## and reports a shared win when the coins tie too rather than inventing a
## third rule. See docs/04.

signal menu_requested
## *Look at the table*: the score has closed, and the table is to be seen.
signal table_requested
## *Play again* or *Rematch* was pressed (2026-10-26).
signal again_requested

## The look of the header row: a theme variation name, not a style (W).
const HEADER_VARIATION := &"ColumnHeader"

## The button once this player has asked for a rematch and waits for the rest.
const REMATCH_ASKED := "Asked for a rematch"
const COLUMN_TITLES: PackedStringArray = ["", "City", "Military", "Treasury", "Wonder",
	"Civilian", "Science", "Commercial", "Guilds", "Total"]
## A game with Leaders adds the rulebook's eighth line, before the total (LD8b).
const LEADERS_TITLE := "Leaders"

@onready var _headline: Label = %Headline
@onready var _grid: GridContainer = %Grid
@onready var _menu: Button = %Menu
@onready var _view_table: Button = %ViewTable
@onready var _again: Button = %Again
@onready var _rematch: Label = %Rematch
@onready var _choices: Label = %Choices

var _standings: Standings = null
var _seats: Array[SeatSnapshot] = []
var _human := -1
var _with_leaders := false


func _ready() -> void:
	_menu.pressed.connect(_on_menu_pressed)
	_view_table.pressed.connect(_on_view_table_pressed)
	_again.pressed.connect(_on_again_pressed)
	_refresh()


## Puts the score away, leaving the finished table to look at (2026-10-26,
## the owner: "let players review the board after the game is finish").
## The game screen's *Scores* button opens it again, as it was.
func close() -> void:
	visible = false


func _on_view_table_pressed() -> void:
	close()
	table_requested.emit()


## Opens on the final result; `with_leaders` adds the Leaders column. Safe
## before the node is ready.
func open(standings: Standings, seats: Array[SeatSnapshot], human: int, with_leaders := false) -> void:
	_standings = standings
	_with_leaders = with_leaders
	_seats = seats.duplicate()
	_human = human
	visible = true
	_refresh()


func is_open() -> bool:
	return visible


## "You win!", "You share the win!", or who won.
static func headline(standings: Standings, seats: Array[SeatSnapshot], human: int) -> String:
	if standings == null or standings.winners.is_empty():
		return "Game over"
	var shared := standings.is_shared_win()
	if standings.winners.has(human):
		return "You share the win!" if shared else "You win!"
	var names := PackedStringArray()
	for seat: int in standings.winners:
		names.append(seats[seat].display_name())
	return ("%s share the win" if shared else "%s wins") % " and ".join(names)


## What each seat's science symbols of its choice were counted as -- the
## Scientists Guild, Babylon's stage -- one line a seat that has any, in the
## table's order; "" when none does. The engine picks the best split when
## scoring (docs/04), so this is the player's only way to see the pick.
static func choices_text(standings: Standings, seats: Array[SeatSnapshot], human: int) -> String:
	var lines := PackedStringArray()
	if standings == null:
		return ""
	for score: ScoreBreakdown in standings.ranked:
		var split := score.science_choices
		var count := split[0] + split[1] + split[2]
		if count == 0:
			continue
		var parts := PackedStringArray()
		for symbol: int in Enums.ScienceSymbol.values():
			if split[symbol] > 0:
				parts.append(symbol_count_text(split[symbol], symbol))
		var whose := "Your" if score.seat == human else seats[score.seat].display_name() + "'s"
		var what := "symbol of choice" if count == 1 else "%d symbols of choice" % count
		lines.append("%s %s counted as %s." % [whose, what, " and ".join(parts)])
	return "
".join(lines)


## "a Gear", "2 Compasses".
static func symbol_count_text(count: int, symbol: Enums.ScienceSymbol) -> String:
	var name := DisplayNames.science_name(symbol)
	if count == 1:
		return "a " + name
	return "%d %s" % [count, name + ("es" if name.ends_with("s") else "s")]


## The seven columns -- eight with Leaders -- and the total, in the order the
## grid shows them.
static func row_values(score: ScoreBreakdown, with_leaders := false) -> Array[int]:
	var values: Array[int] = [score.military, score.treasury, score.wonders, score.civilian,
		score.science, score.commercial, score.guilds]
	if with_leaders:
		values.append(score.leaders)
	values.append(score.total())
	return values


## The header row: `COLUMN_TITLES`, with Leaders before the total in a Leaders game.
static func titles(with_leaders := false) -> PackedStringArray:
	var out := COLUMN_TITLES.duplicate()
	if with_leaders:
		out.insert(out.size() - 1, LEADERS_TITLE)
	return out


func _refresh() -> void:
	# The @onready reference is the guard, not `is_node_ready()`. docs/15.
	if _grid == null:
		return
	for child: Node in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_headline.text = headline(_standings, _seats, _human)
	_choices.text = choices_text(_standings, _seats, _human)
	_choices.visible = not _choices.text.is_empty()
	if _standings == null:
		return
	var header := titles(_with_leaders)
	_grid.columns = header.size()
	for title: String in header:
		_add_cell(title, HEADER_VARIATION)
	for place in _standings.ranked.size():
		var score: ScoreBreakdown = _standings.ranked[place]
		var winner := _standings.winners.has(score.seat)
		_add_cell("%d%s" % [place + 1, " *" if winner else ""])
		_add_cell(_seats[score.seat].display_name() + (" (you)" if score.seat == _human else ""))
		for value: int in row_values(score, _with_leaders):
			_add_cell(str(value))


func _add_cell(text: String, variation := &"") -> void:
	var cell := Label.new()
	cell.text = text
	cell.theme_type_variation = variation
	_grid.add_child(cell)


func _on_menu_pressed() -> void:
	menu_requested.emit()


## The quick way to play again (2026-10-26): `label` is "Play again" alone,
## "Rematch" online; "" hides it. `waiting` greys it out once this player
## has asked for a rematch and the others have not yet.
func offer_again(label: String, waiting := false) -> void:
	_again.text = REMATCH_ASKED if waiting else label
	_again.visible = not label.is_empty()
	_again.disabled = waiting


func again_button() -> Button:
	return _again


## Who at an online table has asked for a rematch, in a line; "" hides it.
func show_rematch(text: String) -> void:
	_rematch.text = text
	_rematch.visible = not text.is_empty()


func _on_again_pressed() -> void:
	again_requested.emit()


## "Ready for a rematch: you, Lan. Waiting for Minh. An AI takes Kai's
## seat." from a table message's seats (`TableProtocol.read_table()`); ""
## until someone has asked. `own` is this device's seat, said as "you". A
## person who left is waited for by no one: an AI takes their seat.
static func rematch_text(seats: Array, own: int) -> String:
	var ready := PackedStringArray()
	var waiting := PackedStringArray()
	var left := PackedStringArray()
	for index in seats.size():
		var seat: Dictionary = seats[index]
		if seat.get("kind") != TableProtocol.KIND_HUMAN:
			continue
		var name := "you" if index == own else str(seat.get("name", ""))
		if seat.get("away", false):
			left.append(name)
		elif seat.get("rematch", false):
			ready.append(name)
		else:
			waiting.append(name)
	if ready.is_empty():
		return ""
	var text := "Ready for a rematch: %s." % ", ".join(ready)
	if not waiting.is_empty():
		text += " Waiting for %s." % ", ".join(waiting)
	for name: String in left:
		text += " An AI takes %s's seat." % name
	return text
