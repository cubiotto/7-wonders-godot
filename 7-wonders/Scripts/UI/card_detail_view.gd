class_name CardDetailView
extends HBoxContainer

## One card, large, with every word about it: the art at a little over its
## printed size, its name, its cost, the chains in and out, what it does --
## and, when it is handed moves, a button for each thing that can be done
## with it.
##
## The words the card faces no longer carry live here. One scene serves both
## uses: information only, for a card in a city, and a choice, for a card in
## hand or Babylon's seventh card. The action column exists only when there
## are moves.
##
## Told the moves -- `Match.human_options()` for one card -- and computes
## nothing. A refused move is shown, disabled, with its reason, because "why
## can't I?" is the question a greyed-out button always raises.

signal move_chosen(move: Move)

## The art, at 1.2x the printed card. Fits 1080 tall with the popup's Close
## row above it.
const ART_SIZE := Vector2(360, 558)

## Under the actions whenever one is refused for a named resource: "short"
## is a claim about the whole neighbourhood, and the player should know it
## is not about coins. Found in the owner's playtest, 2026-09-23.
const SHORT_NOTE := "Short means neither you nor your two neighbours make enough of it, so no coins can buy it."

## Thumb-sized, as everywhere else.
const ACTION_MIN_SIZE := Vector2(160, 56)

@onready var _art: TextureRect = %Art
@onready var _title: Label = %Title
@onready var _cost: Label = %Cost
@onready var _chain: Label = %Chain
@onready var _leads: Label = %Leads
@onready var _effects: VBoxContainer = %Effects
@onready var _actions: VBoxContainer = %Actions
@onready var _note: Label = %Note

var _card: CardData = null
## A leader on show instead of a card (LD8b); never both.
var _leader: LeaderData = null
var _moves: Array[Move] = []
## Words for whom each move pays (PL2b); null says nothing about it.
var _trade: TradeChoices = null


func _ready() -> void:
	_refresh()


## Shows `card`, and a button for each of `moves` -- none for information
## only. With `trade`, a move that buys resources says under its button whom
## it pays, or that a choice of seller follows. Safe before the node is ready.
func show_card(card: CardData, moves: Array[Move] = [], trade: TradeChoices = null) -> void:
	_card = card
	_leader = null
	_moves = moves.duplicate()
	_trade = trade
	_refresh()


func card() -> CardData:
	return _card


## Shows a leader (LD8b): its face, name, cost and what it does. Information
## only -- a leader is chosen in `LeaderPromptView`, never here.
func show_leader(leader: LeaderData) -> void:
	_leader = leader
	_card = null
	_moves.clear()
	_trade = null
	_refresh()


func leader() -> LeaderData:
	return _leader


## "Cost: 4 coins", or for a leader marked A, by the age.
static func leader_cost_text(leader: LeaderData) -> String:
	if leader.cost_by_age:
		return "Cost: 1 coin in Age I, 2 in Age II, 3 in Age III"
	return "Cost: " + DisplayNames.count_text(leader.cost, "coin", "coins")


func moves() -> Array[Move]:
	return _moves.duplicate()


## "Build (pay 2)", "Build for free", "Wonder stage", "Discard for 3 coins",
## and for a refused move, why: "Wonder stage: Not enough coins", or, when Core
## can name what is missing, "Wonder stage: short of 2 Papyrus".
static func action_label(move: Move) -> String:
	var label := ""
	match move.action:
		Enums.ActionType.BUILD_STRUCTURE:
			label = "Build for free" if move.uses_free_build else "Build"
		Enums.ActionType.BUILD_WONDER_STAGE:
			label = "Wonder stage"
		Enums.ActionType.DISCARD_FOR_COINS:
			label = "Discard for %d coins" % Enums.DISCARD_COIN_REWARD
	if not move.is_legal():
		if move.status == Move.Status.RESOURCES_SHORT and move.plan != null \
				and not move.plan.shortfall.is_empty():
			return "%s: short of %s" % [label, shortfall_text(move.plan.shortfall)]
		return "%s: %s" % [label, CardView.reason_text(move.status)]
	if move.action != Enums.ActionType.DISCARD_FOR_COINS and move.plan != null \
			and move.plan.total_coins() > 0:
		label += " (pay %d)" % move.plan.total_coins()
	return label


## "2 Papyrus", "1 Stone, 1 Glass" -- what a refused move is short of.
static func shortfall_text(amounts: Array[ResourceAmount]) -> String:
	var parts := PackedStringArray()
	for entry: ResourceAmount in amounts:
		parts.append("%d %s" % [entry.amount, CardView.resource_name(entry.type)])
	return ", ".join(parts)


## Whether any of `moves` was refused for a resource Core could name.
static func names_a_shortfall(moves: Array[Move]) -> bool:
	for move: Move in moves:
		if not move.is_legal() and move.plan != null and not move.plan.shortfall.is_empty():
			return true
	return false


## What a card does, one line per distinct sentence, in order.
static func effect_lines(card: CardData) -> PackedStringArray:
	return DisplayNames.effect_lines(card.effects) if card != null else PackedStringArray()


## "Free if you have built Altar", or empty when nothing chains into it.
static func chain_text(chain_from: Array[StringName]) -> String:
	if chain_from.is_empty():
		return ""
	return "Free if you have built " + " or ".join(_titles(chain_from))


## "Makes free later: Library, Courthouse", or empty.
static func leads_text(chains_to: Array[StringName]) -> String:
	if chains_to.is_empty():
		return ""
	return "Makes free later: " + ", ".join(_titles(chains_to))


static func _titles(ids: Array[StringName]) -> PackedStringArray:
	var titles := PackedStringArray()
	for id: StringName in ids:
		titles.append(DisplayNames.card_title(id))
	return titles


func _refresh() -> void:
	# The @onready reference is the guard, not `is_node_ready()`. docs/15.
	if _actions == null:
		return
	_clear(_effects)
	_clear(_actions)
	if _leader != null:
		_show_leader_words()
		return
	_art.texture = _card.art if _card != null else null
	_title.text = _card.title if _card != null else ""
	_cost.text = ("Cost: " + CardView.cost_text(_card.cost)) if _card != null else ""
	_chain.text = chain_text(_card.chain_from) if _card != null else ""
	_chain.visible = not _chain.text.is_empty()
	_leads.text = leads_text(_card.chains_to) if _card != null else ""
	_leads.visible = not _leads.text.is_empty()
	for line in effect_lines(_card):
		var label := Label.new()
		label.text = line
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_effects.add_child(label)
	for move: Move in _moves:
		var button := Button.new()
		button.text = action_label(move)
		button.custom_minimum_size = ACTION_MIN_SIZE
		button.disabled = not move.is_legal()
		button.pressed.connect(_on_action_pressed.bind(move))
		_actions.add_child(button)
		# Whom this move pays, under its button, before it is pressed (PL2b).
		var paying := _trade.notice(move) if _trade != null else ""
		if not paying.is_empty():
			var line := Label.new()
			line.theme_type_variation = &"Caption"
			line.text = paying
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			_actions.add_child(line)
	_actions.visible = not _moves.is_empty()
	_note.text = SHORT_NOTE
	_note.visible = names_a_shortfall(_moves)


## Removed at once, freed at the end of the frame: an action's press can
## redraw this view while that button is still emitting, and Godot will not
## free an object mid-emission. The `HandView` defect in docs/15.
func _clear(holder: Node) -> void:
	for child: Node in holder.get_children():
		holder.remove_child(child)
		child.queue_free()


func _on_action_pressed(move: Move) -> void:
	move_chosen.emit(move)


func _show_leader_words() -> void:
	_art.texture = _leader.art
	_title.text = _leader.title
	_cost.text = leader_cost_text(_leader)
	_chain.visible = false
	_leads.visible = false
	for line in DisplayNames.effect_lines(_leader.effects):
		var label := Label.new()
		label.text = line
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_effects.add_child(label)
	_actions.visible = false
	_note.visible = false
