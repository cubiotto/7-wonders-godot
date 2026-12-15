class_name ScoreBreakdown
extends RefCounted

## One seat's final score, kept in the rulebook's seven categories rather than
## summed as it goes.
##
## The categories stay apart on purpose. 7 Wonders scores the same card in
## different columns depending on its colour, not its effect — an Age III
## yellow card and a purple guild can carry the *identical* effect object and
## still belong to different categories. A scorer that keyed off the effect
## would put guild points in the commercial column and the **total would still
## be right**, so a single number can never catch that mistake. A breakdown
## can.
##
## Military is the only category that can go negative: a seat that lost every
## conflict holds six -1 tokens and scores -6. Every other category floors at
## zero.

var seat: int

var military: int = 0
var treasury: int = 0
var wonders: int = 0
var civilian: int = 0
var science: int = 0
var commercial: int = 0
var guilds: int = 0
## Leaders expansion: the points recruited leaders score, the rulebook's own
## score line (LD5a). 0 without Leaders, so a base game totals as before.
var leaders: int = 0
## How the seat's science symbols of its choice (the Scientists Guild, Babylon's
## stage) were counted, by `Enums.ScienceSymbol` -- the split that scored
## best. All zero for a seat with none. Not a category: it explains `science`.
var science_choices := PackedInt32Array([0, 0, 0])


func _init(p_seat: int = -1) -> void:
	seat = p_seat


func total() -> int:
	return military + treasury + wonders + civilian + science + commercial + guilds + leaders


## For the log. Never parsed.
func describe() -> String:
	return "seat %d: %d = military %d, treasury %d, wonders %d, civilian %d, science %d, commercial %d, guilds %d, leaders %d" \
		% [seat, total(), military, treasury, wonders, civilian, science,
			commercial, guilds, leaders]
