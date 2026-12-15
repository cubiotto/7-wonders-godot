class_name CardView
extends Button

## One card, as the player sees it: its art and nothing else. Used in a hand,
## in a city and in the discard-pile picker.
##
## **The art is the information.** The card images are the printed faces --
## cost down the top-left edge beside the card it chains from, the effect
## along the top band, the name up the lower-left edge -- so drawn big enough
## they already say what a label would. Every word about the card is one tap
## away, in `CardDetailView`. What this view does with a tap is emit it; the
## hand, the city or the picker decides what opening means.
##
## It is *told* three things -- which card, whether that card is playable, and
## why not if not -- and it computes none of them. `MoveValidator` already
## decided, with the seat's production pools, trade rates and coins in hand; a
## second opinion here would be a second set of rules to keep in step.
##
## Unplayable does **not** mean unpickable, and the button is deliberately not
## disabled. Every card in hand can always be discarded for three coins, and
## most can go under the wonder, so "cannot be built" is information, not a
## veto. An unplayable card is dimmed -- its art, not the button -- and stays
## as live as any other.
##
## Its size comes from its slot: a `CardStack` fits it at its shape into whatever
## room there is. The only fixed size is the floor below.

signal card_chosen(card: CardData)

## Width over height of every printed card: 300x465 in the art, the real
## card's 65x100 mm (migration session E6).
const ASPECT := 20.0 / 31.0

## The touch floor. No card is narrower, and no card in a stack shows less of
## itself than this along the stack.
const TOUCH_FLOOR := 48.0

## The art files' own size. No card is drawn larger: past it the art goes
## soft, and the owner chose sharp at the file's size over filling a row (V4).
const NATIVE_SIZE := Vector2(300, 465)

## The smallest a card is ever drawn: the touch floor across, at the card's shape.
const MIN_SIZE := Vector2(TOUCH_FLOOR, TOUCH_FLOOR / ASPECT)

## How an unplayable card's art is tinted is the theme's `dim` colour on
## `ArtButton`, this node's variation -- darkened, not faded, so it still reads
## as a card (V2). It moved out of this script in session W so the theme
## decides every colour on screen; the name is kept here to look it up by.
const DIM_COLOR := &"dim"

## The card's look, and the picked card's (2026-10-25). The second is a
## variation of the first, so a picked card keeps the dim.
const VARIATION := &"ArtButton"
const PICKED_VARIATION := &"PickedArtButton"

## Display names, indexed by `Enums.ResourceType`. Its order is load-bearing
## across Core, so this table is checked against it in the tests rather than
## trusted.
const RESOURCE_NAMES: PackedStringArray = [
	"Clay", "Ore", "Stone", "Wood", "Glass", "Papyrus", "Textile",
]

@onready var _art: TextureRect = %Art

var _card: CardData = null
var _playable := true
var _reason_status: Move.Status = Move.Status.LEGAL


func _ready() -> void:
	pressed.connect(_on_pressed)
	_refresh()


func _notification(what: int) -> void:
	# The dim comes from the theme, which a node only fully sees once it is
	# in a themed tree, so a card dimmed before that is redrawn on arrival.
	if what == NOTIFICATION_THEME_CHANGED:
		_refresh()


## The card to show. Safe before the node is ready -- a parent that
## instantiates and fills in one breath is the normal case, not the exception.
func show_card(card: CardData) -> void:
	_card = card
	_refresh()


## Whether this card can be built as a structure right now, and why not.
## `reason` is ignored when `playable` is true.
func set_playable(playable: bool, reason: Move.Status = Move.Status.LEGAL) -> void:
	_playable = playable
	_reason_status = Move.Status.LEGAL if playable else reason
	_refresh()


## Whether this is the card picked this turn, which may still be changed
## (2026-10-25): it takes the theme's wider, brighter frame. A look, so it is
## only a switch of `theme_type_variation` -- never a colour set here.
func set_picked(picked: bool) -> void:
	theme_type_variation = PICKED_VARIATION if picked else VARIATION


func is_picked() -> bool:
	return theme_type_variation == PICKED_VARIATION


func card() -> CardData:
	return _card


func is_playable() -> bool:
	return _playable


func reason() -> Move.Status:
	return _reason_status


## Why a move was refused, in words. Empty for a legal move, so a caller can
## show it unconditionally and get nothing when there is nothing to say.
static func reason_text(status: Move.Status) -> String:
	match status:
		Move.Status.LEGAL: return ""
		Move.Status.NOT_IN_HAND: return "Not in your hand"
		Move.Status.DUPLICATE_STRUCTURE: return "Already built"
		Move.Status.WONDER_COMPLETE: return "Wonder finished"
		Move.Status.RESOURCES_SHORT: return "Not enough resources"
		Move.Status.COINS_SHORT: return "Not enough coins"
		Move.Status.PAYMENT_NOT_OFFERED: return "Not a way to pay on offer"
		Move.Status.NO_LEADER_TO_BURY: return "No leader to bury"
	return ""


## What a card asks for, as a line of text: "Free", "2 coins", "1 Wood, 1 Ore".
## The coins go to the bank; what a neighbour charges is not part of a card's
## printed cost and is not shown here.
static func cost_text(cost: CostData) -> String:
	if cost == null or cost.is_free():
		return "Free"
	var parts := PackedStringArray()
	if cost.coins > 0:
		parts.append("%d %s" % [cost.coins, "coin" if cost.coins == 1 else "coins"])
	for entry: ResourceAmount in cost.resources:
		parts.append("%d %s" % [entry.amount, resource_name(entry.type)])
	return ", ".join(parts)


static func resource_name(type: Enums.ResourceType) -> String:
	if type < 0 or type >= RESOURCE_NAMES.size():
		return "?"
	return RESOURCE_NAMES[type]


func _refresh() -> void:
	# Guarded on the reference itself, not on `is_node_ready()`. That flag is
	# set by the tree when it propagates readiness, so it stays false for a
	# node whose `_ready()` was run by hand -- which is how every test here
	# reaches it. What matters is only whether the @onready references exist.
	if _art == null:
		return
	_art.texture = _card.art if _card != null else null
	_art.modulate = Color.WHITE if _playable else dim_color()


func _on_pressed() -> void:
	card_chosen.emit(_card)


## The theme's dim for an unplayable card (`ArtButton`'s `dim`).
func dim_color() -> Color:
	return get_theme_color(DIM_COLOR)
