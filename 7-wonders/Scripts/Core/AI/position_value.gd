class_name PositionValue
extends RefCounted

## How good one seat's position is, as a single number. Higher is better.
##
## This is the AI's entire judgement. The search that will sit on top of it in
## session O does nothing clever -- it tries each legal move and keeps the one
## with the highest value -- so everything the AI knows about 7 Wonders is
## here, in one file, expressed as things to count and weights to count them
## with.
##
## ## Why the score on its own is not enough
##
## The obvious evaluation is `Scorer.score_seat()`. It is exact, it is already
## written, and on its own it produces a terrible player: **the whole first age
## scores almost nothing.** Brown and grey cards -- the ones that make the
## resources everything else is built from -- are worth zero victory points. An
## AI that maximises its current score never builds them, and then cannot
## afford anything in Age III.
##
## So the value is the real score **plus** terms for what the score cannot yet
## see. Each term below earns its place by being something a good player reads
## off the table and the scorer does not:
##
##   coins       flexibility, beyond the point-per-three already scored,
##               fading with the turns left to spend them in
##   production  what the city can make, which is worth nothing until it is
##               spent on something
##   shields     the conflict that has not happened yet
##   chains      a free card later, which is worth what it would have cost
##   abilities   what a built wonder stage will still grant: free builds and
##               extra turns (backlog A1)
##
## ## What is deliberately not here
##
## **Science.** `Scorer` already values symbols exactly, including the n²
## curve and the set bonus, so a separate term would count them twice. The
## third compass really is worth 5 more points than the second, and the
## scorer already says so.
##
## **Wonder stages left to build.** Every candidate move faces the same
## unbuilt stages, so the term cancels; and when a move *does* build one, the
## scorer counts its points and the terms above count whatever it granted.
## Rewarding stages left would teach the AI to avoid building them.
##
## ## Approximations, stated plainly
##
## An open chain is counted even when its target belongs to an age already
## past, because `chains_to` holds ids and not ages, and looking each one up
## in the catalogue would cost more than the term is worth. The conflict
## projection assumes neither neighbour builds another shield this age, which
## is why its weight is below 1.0.

## A second unit of a resource the city already makes, relative to the first.
## Sharply less: the first Stone is the difference between buying and not
## buying, the second is only depth.
const REPEAT_UNIT_VALUE := 0.35

## A card that produces one of several resources -- the Caravansery, the
## Forum, Alexandria's stages. Counted as a full unit, because flexibility is
## worth about as much as a type the city does not have yet.
const CHOICE_UNIT_VALUE := 1.0

## The third age is the last. An ability's payouts are counted up to it.
const LAST_AGE := 3


## The seat's position, in victory points and fractions of one.
##
## Reads `state` and nothing else, and reads only what a player at that seat
## could actually see -- **never another seat's hand.** In 7 Wonders you see
## the hand you were passed, never the hand your neighbour is holding now, and
## `GameState` cannot enforce that because it holds every hand. A test pins it:
## changing a neighbour's hand must not change this number.
static func of(state: GameState, seat: int, weights: AiWeights) -> float:
	var player := state.seat_at(seat)
	var value := float(Scorer.score_seat(state, seat).total()) * weights.victory_point
	value += float(player.coins) * weights.coin * _share_of_game_left(state)
	value += _production_value(player) * weights.production
	value += float(_projected_conflict(state, seat)) * weights.shield
	value += float(_open_chains(player)) * weights.chain
	value += float(_free_builds_ahead(state, player)) * weights.free_build
	value += float(_extra_turns_ahead(state, player)) * weights.extra_turn
	value += float(_standing_leaders(player)) * weights.standing_leader * _share_of_game_left(state)
	return value


## How much of the game is still to be played after this turn: 1.0 on the
## first turn, 0.0 on the last, falling evenly in between. It scales the
## coins' flexibility and nothing else -- a coin's points are the scorer's.
static func _share_of_game_left(state: GameState) -> float:
	var turns_after := (LAST_AGE - state.age) * Enums.TURNS_PER_AGE \
		+ Enums.TURNS_PER_AGE - state.turn
	return clampf(float(turns_after) / float(LAST_AGE * Enums.TURNS_PER_AGE - 1), 0.0, 1.0)


## What this city can put on the table, valued with diminishing returns.
##
## The first unit of a resource type is worth a full unit and every further
## one of the same type is worth `REPEAT_UNIT_VALUE`, because a city that
## makes one of everything can build almost anything while a city that makes
## four Wood still has to buy the rest. This is production for the seat's
## **own** use, so Alexandria's unsellable stages and the yellow commercial
## cards count: they cannot be sold, but they can be built with.
static func _production_value(player: PlayerState) -> float:
	var pool := player.production_own()
	var value := 0.0
	for type in range(pool.fixed.size()):
		var units := pool.fixed[type]
		if units <= 0:
			continue
		value += 1.0 + float(units - 1) * REPEAT_UNIT_VALUE
	value += float(pool.choices.size()) * CHOICE_UNIT_VALUE
	return value


## The conflict tokens this seat would take if the age ended right now.
##
## Each side is fought separately -- that is the rulebook's rule, not a
## simplification -- so a seat can be projected to win on one side and lose on
## the other, and the two are added. Tokens already won in earlier ages are not
## counted here: they are in `Scorer`'s military column already.
static func _projected_conflict(state: GameState, seat: int) -> int:
	var shields := state.seat_at(seat).shields()
	var projected := 0
	for side in [Enums.Neighbour.LEFT, Enums.Neighbour.RIGHT]:
		var other := state.seat_at(state.neighbour_of(seat, side))
		if shields > other.shields():
			projected += ConflictResolver.victory_token(state.age)
		elif shields < other.shields():
			projected += ConflictResolver.DEFEAT_TOKEN
	return projected


## Chains this city has opened and not yet spent: a built card names a later
## card that can then be built for free, and that later card is not built yet.
##
## Counted by target id rather than by card, so two cards opening the same
## chain are one opportunity, which is what they are -- the target can only be
## built once.
static func _open_chains(player: PlayerState) -> int:
	var open := {}
	for card in player.city.structures:
		for id in card.chains_to:
			if not player.city.has_structure(id):
				open[id] = true
	return open.size()


## Free builds this seat's wonder will still grant.
##
## **Counted from the calendar, never from the city.** Each ability pays out on
## turns still to come, and how many is a fact about the age and the turn. If
## the count fell when the AI used an ability -- a colour built, say -- then
## using it would lower the value and the AI would learn not to. Olympia Day
## is the approximation here: about one first-of-a-colour card an age, rather
## than the colours actually still missing, for exactly that reason.
##
## Halicarnassus' dig is taken the turn its stage is built. Counting it for
## the rest of the game changes nothing: it is the same for every move after,
## so only the turn the stage goes up sees a difference.
static func _free_builds_ahead(state: GameState, player: PlayerState) -> int:
	var ahead := 0
	var ages_left := LAST_AGE - state.age
	for effect in player.wonder.built_effects():
		if effect is FirstOfColourFreeEffect:
			ahead += ages_left + 1
		elif effect is AgeTurnFreeBuildEffect:
			ahead += ages_left
			if (effect as AgeTurnFreeBuildEffect).turn == AgeTurnFreeBuildEffect.Turn.LAST \
					and state.turn < Enums.TURNS_PER_AGE:
				ahead += 1
		elif effect is FreeBuildEffect:
			ahead += (effect as FreeBuildEffect).uses
	return ahead


## Extra turns this seat's wonder will still grant: Babylon Night's seventh
## card, played at the end of this age and of every age after it.
static func _extra_turns_ahead(state: GameState, player: PlayerState) -> int:
	var ahead := 0
	for effect in player.wonder.built_effects():
		if effect is PlaySeventhCardEffect:
			ahead += LAST_AGE - state.age + 1
	return ahead


## Recruited leaders worth a standing rule or a trigger rather than points
## (LD6a). Scaled by the game left, so recruiting one late is worth less, and
## using it never lowers the count.
static func _standing_leaders(player: PlayerState) -> int:
	var count := 0
	for leader in player.leaders:
		for effect in leader.effects:
			if effect is ResourceDiscountEffect or effect is FreeColourEffect \
					or effect is BankResourceEffect or effect is LeaderCostEffect \
					or effect is CoinTriggerEffect:
				count += 1
				break
	return count
