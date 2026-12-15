class_name TradeChoices
extends RefCounted

## Whom the human buys resources from: the ways to pay for a move, and the
## words for them (session PL2b, asked for by the owner 2026-09-24).
##
## The rulebook lets a buyer choose whom to pay. Until PL2b the engine chose
## the cheapest for them. Now:
##
##   * **one way to pay** -- one seller, or one split -- the card view says so
##     under the button: "You will pay 2 coins to Rhodes (left)". No extra tap.
##   * **two or more** -- both neighbours sell -- the button says a choice
##     follows, and pressing it opens `TradePromptView`, a way per button.
##
## One per game screen, reading the live `Match`, so it is never stale: the
## ways are worked out when asked for, against the position as it stands.

## Under a button whose move has more than one way to pay.
const CHOICE_NOTICE := "Both neighbours sell what you need: you choose whom to pay next."

var _game: Match
var _left_name := ""
var _right_name := ""


func _init(game: Match) -> void:
	_game = game
	var seats := game.snapshots()
	var own := seats[game.human_seat()]
	_left_name = seats[own.left_seat].display_name()
	_right_name = seats[own.right_seat].display_name()


## Every way to pay for `move`, most to the left first: `Match.ways_to_pay()`.
func ways(move: Move) -> Array[Move]:
	return _game.ways_to_pay(move)


## Whether pressing `move`'s button should ask whom to pay.
func has_choice(move: Move) -> bool:
	return ways(move).size() >= 2


## The line under `move`'s button, or "" when there is nothing to say --
## nothing bought, or the move refused.
func notice(move: Move) -> String:
	if move == null or not move.is_legal() or move.plan == null or move.plan.is_trade_free():
		return ""
	var found := ways(move)
	if found.size() >= 2:
		return CHOICE_NOTICE
	if found.size() == 1:
		return "You will pay " + payees_text(found[0].plan) + "."
	return ""


## "2 coins to Rhodes (left)", "2 coins to Rhodes (left) and 1 coin to Gizah
## (right)". Neighbours only: what the card costs the bank is on the button.
func payees_text(plan: CostPlan) -> String:
	var parts := PackedStringArray()
	for side: Enums.Neighbour in [Enums.Neighbour.LEFT, Enums.Neighbour.RIGHT]:
		var coins := plan.coins_to(side)
		if coins > 0:
			parts.append("%s to %s" % [DisplayNames.count_text(coins, "coin", "coins"), side_name(side)])
	return " and ".join(parts)


## One way to pay as a choice's text, a line per neighbour paid --
## "2 coins to Rhodes (left), for 1 Wood" -- and one for the bank, if the
## card itself costs coins.
func way_text(way: Move) -> String:
	var lines := PackedStringArray()
	for side: Enums.Neighbour in [Enums.Neighbour.LEFT, Enums.Neighbour.RIGHT]:
		var coins := way.plan.coins_to(side)
		if coins <= 0:
			continue
		var bought := PackedStringArray()
		for purchase: ResourcePurchase in way.plan.purchases:
			if purchase.side == side:
				bought.append("%d %s" % [purchase.units, CardView.resource_name(purchase.type)])
		lines.append("%s to %s, for %s" % [DisplayNames.count_text(coins, "coin", "coins"),
			side_name(side), ", ".join(bought)])
	if way.plan.coins_to_bank > 0:
		lines.append("and %s to the bank" % DisplayNames.count_text(way.plan.coins_to_bank, "coin", "coins"))
	return "\n".join(lines)


## "Rhodes (left)".
func side_name(side: Enums.Neighbour) -> String:
	if side == Enums.Neighbour.LEFT:
		return "%s (left)" % _left_name
	return "%s (right)" % _right_name
