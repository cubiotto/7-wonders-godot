class_name PendingFreeBuild
extends RefCounted

## A free build a seat has earned but not yet chosen, reported by
## `TurnResolver.resolve()` and settled by `TurnResolver.complete_free_build()`.
##
## ## Why the turn has to stop and ask
##
## Every other choice in this engine is submitted before the turn resolves.
## This one cannot be. The rulebook puts Halicarnassus' dig at the **end** of
## the turn its stage was built, and says so precisely: "this special ability
## takes place at the end of the turn in which this stage is built. If players
## discard cards this turn (as in the case of the 6th turn of an age), the
## player can also choose from among them."
##
## So the list of cards to choose between does not exist until the turn's
## discards have already happened. A choice submitted up front would be a
## choice made blind, and on the sixth turn it would miss exactly the cards
## the rulebook goes out of its way to include.
##
## Core stays pure: it reports the pending choice and returns. It never calls
## back out to ask.

var seat: int
var source: FreeBuildEffect.Source

## The cards this seat may pick from, already filtered to what it can legally
## build — the cost is waived, the no-duplicates rule is not.
var options: Array[CardData] = []


func _init(p_seat: int = -1,
		p_source: FreeBuildEffect.Source = FreeBuildEffect.Source.DISCARD_PILE,
		p_options: Array[CardData] = []) -> void:
	seat = p_seat
	source = p_source
	options = p_options


## A pending build with nothing to pick is not reported at all, so this should
## never be true of anything the resolver hands back. It exists for callers
## that build one by hand.
func is_empty() -> bool:
	return options.is_empty()


func describe() -> String:
	var names: Array[String] = []
	for card in options:
		names.append(String(card.id))
	return "seat %d may build one of %d cards free: %s" \
		% [seat, options.size(), ", ".join(names)]
