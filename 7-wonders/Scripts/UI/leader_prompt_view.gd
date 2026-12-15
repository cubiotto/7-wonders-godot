class_name LeaderPromptView
extends Control

## The Leaders expansion's four questions to a player (LD8a, docs/19), in one
## prompt over the table, built like `DigPromptView`: the leaders as art in a
## row, a tap selects one, its effect in words above, and the buttons below.
##
##   DRAFT    keep one leader of the draft hand            -> leader_chosen
##   RECRUIT  one leader, then Recruit, Wonder stage, Sell -> recruit_chosen
##   EXTRA    Roma Night's extra recruit, or nobody        -> leader_chosen (null declines)
##   BURIAL   Abu Simbel buries one recruited leader       -> leader_chosen
##   LOOK     only a look at the leaders still in your hand -> nothing; Close shuts it
##
## Every option `Match` refuses is still shown, its button disabled with the
## reason, as the hand shows a card it cannot build.
##
## *Look at the table* (every question, not LOOK; 2026-11-02, the owner's ask)
## hides the prompt and says so; `show_again()` brings it back as it was.

signal leader_chosen(leader: LeaderData)
signal recruit_chosen(move: LeaderMove)
signal table_requested

enum Mode { DRAFT, RECRUIT, EXTRA, BURIAL, LOOK }

## Four leaders across at 80% of their faces' 300x465, the size a draft deals
## (2026-11-01, after the owner's screenshot: 140 wide was too small to read).
const CARD_SIZE := Vector2(240, 372)
const BUTTON_MIN_SIZE := Vector2(200, 56)
const FACE_GAP := 24

@onready var _prompt: Label = %Prompt
@onready var _room: MarginContainer = %Room
@onready var _cards: HBoxContainer = %Cards
@onready var _buttons: HBoxContainer = %Buttons
@onready var _view_table: Button = %ViewTable

var _mode: Mode = Mode.DRAFT
var _leaders: Array[LeaderData] = []
var _options: Array[LeaderMove] = []
var _selected := -1


func _ready() -> void:
	# A face's gilt frame is drawn outside it, so the faces stand apart and
	# clear of the scroll's edge, which would clip it (2026-11-01).
	_cards.add_theme_constant_override(&"separation", FACE_GAP)
	for side in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		_room.add_theme_constant_override(side, FACE_GAP / 2)
	_view_table.pressed.connect(_on_view_table_pressed)
	_refresh()


## `leaders` to choose among. For RECRUIT, `options` holds every leader against
## every action (`Match.recruit_options()`); for EXTRA, every leader as a
## recruit (`Match.extra_recruit_options()`). Those two read their leaders
## from `options`. Opened again on the same question while it is still open
## (every redraw does, online on each other seat's pick), the selected leader
## stays selected, its words on the prompt line (2026-11-29, the owner's report).
## The very same question changes nothing, so a tap landing mid-redraw still
## lands on the button it pressed.
func open(mode: Mode, leaders: Array[LeaderData], options: Array[LeaderMove] = []) -> void:
	if visible and mode == _mode and option_keys(options) == option_keys(_options) \
			and (mode in [Mode.RECRUIT, Mode.EXTRA] or leaders == _leaders):
		return
	var kept: LeaderData = selected_leader() if visible and mode == _mode else null
	_mode = mode
	_options = options.duplicate()
	_leaders = leaders.duplicate()
	if mode in [Mode.RECRUIT, Mode.EXTRA]:
		_leaders.clear()
		for move in options:
			if not move.leader in _leaders:
				_leaders.append(move.leader)
	_selected = 0 if _leaders.size() == 1 else _leaders.find(kept)
	visible = true
	_refresh()


func close() -> void:
	visible = false


## Back from *Look at the table*: the same question, the same leader selected.
func show_again() -> void:
	visible = true


## The *Look at the table* button, for the tests.
func view_table_button() -> Button:
	return _view_table


func is_open() -> bool:
	return visible


func mode() -> Mode:
	return _mode


func leaders() -> Array[LeaderData]:
	return _leaders.duplicate()


func selected_leader() -> LeaderData:
	return _leaders[_selected] if _selected >= 0 and _selected < _leaders.size() else null


func select(index: int) -> void:
	_selected = index if index >= 0 and index < _leaders.size() else -1
	_refresh_choice()


## The buttons now shown, for the tests: their text and whether pressable.
func buttons() -> Array[Button]:
	var out: Array[Button] = []
	if _buttons != null:
		for child in _buttons.get_children():
			if child is Button and not child.is_queued_for_deletion():
				out.append(child)
	return out


## The selected leader's moves, while recruiting.
func moves_for(leader: LeaderData) -> Array[LeaderMove]:
	var out: Array[LeaderMove] = []
	for move in _options:
		if move.leader == leader:
			out.append(move)
	return out


static func title_for(mode: Mode) -> String:
	match mode:
		Mode.DRAFT:
			return "Choose a leader to keep. The rest pass to your right."
		Mode.RECRUIT:
			return "Choose a leader to play this age."
		Mode.EXTRA:
			return "Roma: you may recruit one more leader, paying its cost."
		Mode.BURIAL:
			return "Abu Simbel: choose a recruited leader to bury. It scores twice its cost."
	return "Your leaders, kept for the ages to come. Nobody else sees them. Tap one to read it."


## What each option is, as plain values: two lists with equal keys offer the
## same choices, whichever objects carry them.
static func option_keys(options: Array[LeaderMove]) -> Array:
	var keys := []
	for move in options:
		keys.append([move.leader.id, move.action, move.status, move.coins,
			move.plan.total_coins() if move.plan != null else 0])
	return keys


## What a leader does, in its own words.
static func effect_text(leader: LeaderData) -> String:
	return leader.effects[0].description if not leader.effects.is_empty() else ""


## The words on a recruitment button: what it does, and why not when refused.
static func action_label(move: LeaderMove) -> String:
	var words := ""
	match move.action:
		LeaderMove.Action.RECRUIT:
			words = "Recruit (%d coin%s)" % [move.coins, "" if move.coins == 1 else "s"]
		LeaderMove.Action.BUILD_WONDER_STAGE:
			words = "Wonder stage"
			if move.plan != null and move.plan.total_coins() > 0:
				words += " (%d coins)" % move.plan.total_coins()
		LeaderMove.Action.SELL:
			words = "Sell for %d coins" % RecruitResolver.SALE_COINS
	if not move.is_legal():
		words += " -- " + CardView.reason_text(move.status)
	return words


func _refresh() -> void:
	# The @onready reference is the guard, not `is_node_ready()`. docs/15.
	if _cards == null:
		return
	# Removed now and freed at the frame's end: this can be redrawn from inside
	# a button's own signal (docs/15, HandView).
	for child: Node in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	for index in _leaders.size():
		var face := Button.new()
		face.custom_minimum_size = CARD_SIZE
		face.theme_type_variation = CardView.VARIATION
		face.expand_icon = true
		face.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		face.icon = _leaders[index].art
		face.tooltip_text = _leaders[index].title
		face.pressed.connect(select.bind(index))
		_cards.add_child(face)
	_refresh_choice()


func _refresh_choice() -> void:
	if _buttons == null:
		return
	for child: Node in _buttons.get_children():
		_buttons.remove_child(child)
		child.queue_free()
	_view_table.visible = _mode != Mode.LOOK
	# The chosen leader wears the hand's picked-card frame.
	for index in _cards.get_child_count():
		(_cards.get_child(index) as Button).theme_type_variation = \
			CardView.PICKED_VARIATION if index == _selected else CardView.VARIATION
	var leader := selected_leader()
	_prompt.text = title_for(_mode) if leader == null \
		else "%s: %s" % [leader.title, effect_text(leader)]
	match _mode:
		Mode.RECRUIT:
			if leader != null:
				for move in moves_for(leader):
					_add_button(action_label(move), not move.is_legal(), recruit_chosen.emit.bind(move))
		Mode.EXTRA:
			_add_button("Recruit nobody", false, leader_chosen.emit.bind(null), false)
			var moves := moves_for(leader)
			if moves.is_empty():
				_add_button("Recruit", true, _emit_selected)
			else:
				_add_button(action_label(moves[0]), not moves[0].is_legal(), _emit_selected)
		Mode.DRAFT:
			_add_button("Keep %s" % leader.title if leader != null else "Keep", leader == null, _emit_selected)
		Mode.BURIAL:
			_add_button("Bury %s" % leader.title if leader != null else "Bury", leader == null, _emit_selected)
		Mode.LOOK:
			_add_button("Close", false, close, false)


func _add_button(text: String, disabled: bool, on_press: Callable, primary := true) -> void:
	var button := Button.new()
	button.text = text
	button.disabled = disabled
	button.custom_minimum_size = BUTTON_MIN_SIZE
	if primary:
		button.theme_type_variation = &"PrimaryButton"
	button.pressed.connect(on_press)
	_buttons.add_child(button)


func _on_view_table_pressed() -> void:
	close()
	table_requested.emit()


func _emit_selected() -> void:
	var leader := selected_leader()
	if leader != null:
		leader_chosen.emit(leader)
