class_name CostPlan
extends RefCounted

## The answer to "can this seat build that, and what does it pay?"
##
## Returned by CostResolver. Carries the cheapest way to pay, split by who
## receives the money, because coins paid for resources go to the neighbour
## and coins printed on the card go to the bank. The two are scored
## differently and animated differently.
##
## A plan that is not affordable still carries its purchases where it can, so
## the UI can say "this needs 5 coins, you have 3" rather than only "no".

enum Status {
	AFFORDABLE,       ## legal and paid for
	RESOURCES_SHORT,  ## not enough production exists, at any price
	COINS_SHORT,      ## the resources are buyable, the coins are not there
}

var status: Status = Status.AFFORDABLE
## Coins printed on the card or wonder stage. Paid to the bank.
var coins_to_bank: int = 0
var purchases: Array[ResourcePurchase] = []
## On a RESOURCES_SHORT plan, what the cost wants beyond everything this
## seat and both neighbours could supply of that resource alone -- every
## either-or card counted towards it. Empty when each resource is reachable
## alone but not all at once (two needs competing for one either-or card):
## then there is no single resource to name, and none is claimed. Empty on
## any other plan.
var shortfall: Array[ResourceAmount] = []


## Nothing to pay. For the callers that bypass the resolver entirely: a chain,
## Olympia A's free build, Halicarnassus digging through the discards.
static func no_cost() -> CostPlan:
	return CostPlan.new()


func is_affordable() -> bool:
	return status == Status.AFFORDABLE


## Coins handed to one neighbour.
func coins_to(side: Enums.Neighbour) -> int:
	var total := 0
	for purchase in purchases:
		if purchase.side == side:
			total += purchase.total()
	return total


## Everything that leaves the player's treasury.
func total_coins() -> int:
	return coins_to_bank + coins_to(Enums.Neighbour.LEFT) + coins_to(Enums.Neighbour.RIGHT)


func is_trade_free() -> bool:
	return purchases.is_empty()


## Whether `other` pays the bank and each neighbour exactly what this does.
## That is all a plan changes in the game: resources bought are used, not
## handed over, so two plans that pay alike are one way to pay (PL2b).
func same_payment(other: CostPlan) -> bool:
	return other != null and coins_to_bank == other.coins_to_bank \
		and coins_to(Enums.Neighbour.LEFT) == other.coins_to(Enums.Neighbour.LEFT) \
		and coins_to(Enums.Neighbour.RIGHT) == other.coins_to(Enums.Neighbour.RIGHT)


## One-line summary for the event log. Not parsed anywhere.
func describe() -> String:
	if status == Status.RESOURCES_SHORT:
		return "unaffordable: not enough production"
	if status == Status.COINS_SHORT:
		return "unaffordable: needs %d coins" % total_coins()
	if total_coins() == 0:
		return "free"
	var parts: Array[String] = []
	if coins_to_bank > 0:
		parts.append("%d to bank" % coins_to_bank)
	var left := coins_to(Enums.Neighbour.LEFT)
	if left > 0:
		parts.append("%d to left" % left)
	var right := coins_to(Enums.Neighbour.RIGHT)
	if right > 0:
		parts.append("%d to right" % right)
	return ", ".join(parts)
