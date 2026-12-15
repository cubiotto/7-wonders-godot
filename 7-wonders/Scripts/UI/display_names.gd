class_name DisplayNames
extends RefCounted

## Words for the enums the table puts on screen.
##
## Grey-box text. Session W is expected to replace most of these with colour
## chips and icons, at which point this becomes the fallback and the tooltip
## text rather than the display.
##
## Resource names are not here. `CardView` had them first and `WonderBoardView`
## already reads them from there; they move here if a third caller appears.
##
## Every table is indexed by its enum and checked against it entry by entry in
## the tests, because the enums' order is load-bearing in Core and a table that
## drifted would mislabel the screen without failing anywhere else.

## Indexed by `Enums.CardColor`.
const COLOR_NAMES: PackedStringArray = [
	"Brown", "Grey", "Blue", "Yellow", "Red", "Green", "Purple",
]

## Indexed by `Enums.ScienceSymbol`.
const SCIENCE_NAMES: PackedStringArray = ["Tablet", "Compass", "Gear"]

## A science symbol that can be any of the three, chosen at scoring time: the
## Scientists Guild, and Babylon's science stage.
const WILDCARD_NAME := "Any"

## Card titles by id, read once from the card data on first use.
static var _titles: Dictionary = {}


static func color_name(color: Enums.CardColor) -> String:
	return _lookup(COLOR_NAMES, color)


static func science_name(symbol: Enums.ScienceSymbol) -> String:
	return _lookup(SCIENCE_NAMES, symbol)


## A card's printed name, from its id: "altar" -> "Altar". For the chains a
## card lists by id. An id no card has comes back as itself rather than as
## nothing, so a data slip shows on screen instead of hiding.
static func card_title(id: StringName) -> String:
	if _titles.is_empty():
		for card: CardData in DeckBuilder.load_all_cards():
			_titles[card.id] = card.title
	return _titles.get(id, String(id))


## What a list of effects does, one line per distinct sentence, in order. A
## card or stage with several effects stores the whole sentence on each --
## Rhodes B's stages carry theirs three times -- so each is shown once.
static func effect_lines(effects: Array[CardEffect]) -> PackedStringArray:
	var lines := PackedStringArray()
	for effect: CardEffect in effects:
		if not effect.description.is_empty() and not lines.has(effect.description):
			lines.append(effect.description)
	return lines


## "1 coin", "5 coins". Singular matters more than it looks: "1 coins" is the
## kind of thing that makes a finished game feel unfinished.
static func count_text(count: int, singular: String, plural: String) -> String:
	return "%d %s" % [count, singular if count == 1 else plural]


## A seat's points so far, as its counter's tooltip: "23 points if the game
## ended now". Said that way because they are not final -- war is fought at
## each age's end, and the cards still to come score too.
static func points_words(points: int) -> String:
	return count_text(points, "point", "points") + " if the game ended now"


## The seven columns of a score, in the score screen's order and words:
## "Military 3, Treasury 2, Wonder 3, ...". Military may be negative. Leaders
## points, when there are any, are the eighth (LD8b).
static func score_columns_text(score: ScoreBreakdown) -> String:
	var with_leaders := score.leaders != 0
	var values := ScoreView.row_values(score, with_leaders)
	var titles := ScoreView.titles(with_leaders)
	var parts := PackedStringArray()
	# The score screen's titles, less its place and city in front and its
	# total behind.
	for index in values.size() - 1:
		parts.append("%s %d" % [titles[index + 2], values[index]])
	return ", ".join(parts)


static func _lookup(table: PackedStringArray, index: int) -> String:
	if index < 0 or index >= table.size():
		return "?"
	return table[index]
