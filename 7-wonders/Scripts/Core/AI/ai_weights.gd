class_name AiWeights
extends RefCounted

## What the AI cares about, as numbers in one place.
##
## Every judgement the AI makes comes out of `PositionValue`, and every
## judgement `PositionValue` makes is one of these numbers times something it
## counted. Keeping them here rather than as literals scattered through the
## evaluation is what makes tuning a measurement instead of an argument: a
## session can change one number, replay the same seeds, and read the win rate.
##
## The values below are **starting guesses**, not measured truth. Session Q is
## what says whether they are right -- see docs/13-milestone-4-plan.md.
##
## The unit is a victory point. A weight of 1.0 means "one of these is worth
## one point at the end of the game".

## Multiplier on the seat's real score, as `Scorer` computes it. There is no
## reason for this to be anything but 1.0 -- it is a weight at all so that the
## other terms can be read as "worth this much of a victory point".
var victory_point: float = 1.0

## Per coin held, **on top of** the point-per-three-coins the scorer already
## counts. This is the value of flexibility, not of the coins themselves:
## money in hand is the difference between building the card you want and
## discarding it. Double-counting the scoring value here would make the AI
## hoard.
##
## This is the weight on the **first** turn. Flexibility is only worth the
## turns left to spend it in, so `PositionValue` fades it in step with them,
## to nothing on the last turn -- where a coin is worth exactly its third of a
## point. Measured in backlog A1: at full weight to the end the AI sold its
## last-age cards rather than pay 4 coins for a 3-point stage, and fading it
## gained Hard about 2 points a seat against itself.
var coin: float = 0.15

## Per weighted unit of production -- see `PositionValue._production_value()`
## for what a unit is. This is the single most important weight in the set,
## because production is exactly what the scorer is blind to: brown and grey
## cards are worth zero points and win games anyway.
##
## It has to clear a specific bar: **discarding a card is worth about 1.45**
## -- three coins, which is a treasury point plus this file's coin weight
## three times -- so anything below that makes an AI that sells its whole hand
## rather than building the production it will need in Age III. Measured in
## session O over three games at 1.2, 1.8, 2.5, 3.5 and 5.0: 1.2 built 27
## structures and discarded 135 cards, and everything from 1.8 up built around
## 135 and discarded around 15. This sits in the middle of that plateau rather
## than at its edge.
var production: float = 2.5

## Multiplier on the conflict this age would produce if it were resolved now.
## Below 1.0 on purpose: the age is not over, and both neighbours may still
## build shields, so a projected win is worth less than a won one.
var shield: float = 0.6

## Per chain this city has opened and not yet used. A chained card is free,
## which is worth roughly what it would otherwise have cost.
var chain: float = 0.8

## Per free build a wonder ability will still grant: a card whose cost is
## waived, from Olympia's two sides or Halicarnassus' dig. Worth what the card
## would otherwise have cost, and more when the city could not have afforded
## it at all. Without this term an ability stage is worth nothing, and selling
## the card beats building it (backlog A1).
var free_build: float = 1.5

## Per extra turn a wonder ability will still grant: Babylon Night's seventh
## card, played instead of thrown away. A whole card played, so at least what
## selling one is worth and usually what building one is.
var extra_turn: float = 2.5

## Per recruited leader whose worth is not points but a standing rule or a
## trigger -- a discount, free purple cards, Bilkis, Maecenas, Xenophon --
## over the whole game, fading to nothing by its end (Leaders, LD6a). Points,
## symbols and shields from leaders reach the score already and are not here.
##
## 3.0, measured in LD6b (docs/19): over 300 head-to-head games, Hard seats
## choosing their leaders beat Hard seats choosing at random by +1.6 to +1.8
## points a seat at every value tried from 0 to 6 -- 3.0 the best of them, but
## within noise. At 0 the AI recruited no more often than random play did.
var standing_leader: float = 3.0


## The tuned set. Everything asks for weights explicitly rather than falling
## back to a default, so that a position is never evaluated by accident with
## numbers nobody chose.
static func default() -> AiWeights:
	return AiWeights.new()
