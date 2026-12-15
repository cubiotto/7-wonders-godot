class_name TurnResolver
extends RefCounted

## Resolves one turn: every seat's choice, applied simultaneously.
##
## ## The caller's half
##
## `GameState.begin_turn()` must be called **before** choices are collected,
## not here. That is what opens each seat's budget, and the validators the
## players and the AI use read it while choosing. Calling it here would
## re-open the budget after the choosing was done.
##
## Advancing the turn and the age is also the caller's job; this resolves the
## turn the state says it is on.
##
## ## Order of operations, which is not negotiable
##
##   1. Validate every choice, against the state as it stands. Nothing is
##      applied unless all of them pass — a half-resolved simultaneous turn
##      is not a position the rules describe.
##   2. Take the cards out of hand and apply the builds. No money moves.
##   3. Every payer pays. Only then does any receiver receive.
##   4. Income lands: discard rewards, and coins earned by what was built.
##   5. On the sixth turn, the leftover card is discarded for nothing --
##      except by a seat that may play it (Babylon Night), which keeps it.
##      Otherwise hands pass.
##   6. Free builds earned this turn are reported, for the caller to settle.
##
## Babylon Night's kept card is then played as **its own turn**, after
## everyone's sixth card and after the sixth turn's digs, by
## `resolve_seventh()` -- "this card is considered a new turn and is played
## after all other players have played their last card".
##
## Step 3 is the coin-timing rule. Paying seat by seat, settling each one
## before the next, would let a player spend coins that arrived this turn.
## The rulebook's own example turns on exactly that, and it would be a quiet
## bug: the game keeps running, just slightly too generously.
##
## Step 4 has a second simultaneity rule of its own. The Vineyard and the Bazar
## pay per card in their neighbours' cities too, and the rulebook says those
## neighbours' cards count *even if played on this very turn*: "The brown cards
## built in the neighboring cities on the same turn as the Vineyard are
## counted." So the whole turn is built before any of it is paid for. Folding
## the payment into the build loop would pay seat 0 for a board that seats 1
## and 2 had not played onto yet — the same position worth different money
## depending on where you sit.

const NO_SEAT := -1


static func resolve(state: GameState, choices: Dictionary) -> TurnResult:
	var validated := {}
	var errors := _validate(state, choices, validated)
	if not errors.is_empty():
		return TurnResult.rejected(errors)

	var result := TurnResult.new()

	# --- 2. builds, and what they will cost ---------------------------
	var to_bank := {}      # seat -> coins
	var to_neighbour := {} # "payer:receiver" -> coins
	var income := {}       # seat -> coins

	for seat in range(state.player_count()):
		var move: Move = validated[seat]
		_apply_build(state, seat, move, result.events)
		record_cost(state, seat, move, to_bank, to_neighbour)
		if move.action == Enums.ActionType.DISCARD_FOR_COINS:
			income[seat] = int(income.get(seat, 0)) + Enums.DISCARD_COIN_REWARD

	# Only now that every seat has built. A conditional payer counts the cards
	# its neighbours played this same turn, so no seat may be paid until all
	# of them are down. See the note on simultaneity at the top of this file.
	for seat in range(state.player_count()):
		income[seat] = int(income.get(seat, 0)) \
			+ immediate_coins(validated[seat], state, seat)

	settle(state, to_bank, to_neighbour, result.events)
	pay_income(state, income, result.events)

	# --- 5. the sixth turn ends the age; otherwise hands travel -------
	if state.turn >= Enums.TURNS_PER_AGE:
		_discard_leftovers(state, result.events)
	else:
		_pass_hands(state)

	# --- 6. free builds, last of all ----------------------------------
	# Halicarnassus digs through the discard pile "at the end of the turn in
	# which this stage is built", and the rulebook is explicit that cards
	# discarded on this very turn count — including the sixth turn's leftovers,
	# which were only added a few lines above. Offering the choice any earlier
	# would hide exactly the cards it means to include.
	offer_free_builds(state, result)
	LeaderStages.apply(state, result)   # Roma Night's stages (LD5d)

	return result


## Checks every seat has submitted exactly one legal choice. Fills
## `validated` with freshly checked Moves, whose plans are computed against
## the state as it stands rather than whenever the caller decided. A submitted
## plan says only whom the seat chose to pay (PL2b): it is honoured when it is
## one of the ways on offer now, and the move refused when not -- what is paid
## is always a plan computed here, never the one handed in.
static func _validate(state: GameState, choices: Dictionary,
		validated: Dictionary) -> Array[String]:
	var errors: Array[String] = []

	for seat in range(state.player_count()):
		if not choices.has(seat):
			errors.append("seat %d did not choose" % seat)
			continue
		var submitted: Move = choices[seat]
		if submitted == null:
			errors.append("seat %d submitted nothing" % seat)
			continue
		var move := MoveValidator.new(state, seat).check(submitted.card, submitted.action, submitted.plan)
		if not move.is_legal():
			errors.append("seat %d: %s" % [seat, move.describe()])
			continue
		validated[seat] = move

	for seat in choices:
		if seat < 0 or seat >= state.player_count():
			errors.append("no such seat: %s" % seat)

	return errors


## Babylon Night stage 1: the seat may play the card it would discard at the
## end of each age, as a turn of its own. See `resolve_seventh()`.
static func can_play_seventh_card(player: PlayerState) -> bool:
	for effect in player.wonder.built_effects():
		if effect is PlaySeventhCardEffect:
			return true
	return false


## The seat holding a card to play once the sixth turn has resolved, or
## `NO_SEAT`: a seat that may play one, with exactly one card left in hand.
## Every other seat's leftover went to the pile. There is one Babylon board,
## so there is at most one such seat.
static func seventh_card_seat(state: GameState) -> int:
	if state.turn < Enums.TURNS_PER_AGE:
		return NO_SEAT
	for player in state.seats:
		if player.hand.size() == 1 and can_play_seventh_card(player):
			return player.seat
	return NO_SEAT


## Babylon Night's extra turn: the card it kept from the sixth turn, played
## "following the normal rules" -- built, put under the wonder, or sold -- as a
## new turn, after everyone's sixth card and after the sixth turn's digs.
##
## Being a new turn, the caller calls `GameState.begin_turn()` first, as for
## any turn: that opens a budget holding the sixth turn's income, and lets the
## seat buy from what its neighbours built on the sixth. `move` null leaves
## the card, which is then discarded for nothing, as it would have been
## without the stage -- after the digs, so no dig this age can take it.
static func resolve_seventh(state: GameState, seat: int, move: Move) -> TurnResult:
	if seat < 0 or seat >= state.player_count():
		return TurnResult.rejected(["no such seat: %d" % seat])
	var player := state.seat_at(seat)
	if seventh_card_seat(state) != seat:
		return TurnResult.rejected(["seat %d has no seventh card to play" % seat])

	var result := TurnResult.new()
	if move == null:
		_discard_leftovers(state, result.events, true)
		return result

	var checked := MoveValidator.new(state, seat).check(move.card, move.action, move.plan)
	if not checked.is_legal():
		return TurnResult.rejected(["seat %d: %s" % [seat, checked.describe()]])

	var to_bank := {}
	var to_neighbour := {}
	var income := {}
	_apply_build(state, seat, checked, result.events)
	record_cost(state, seat, checked, to_bank, to_neighbour)
	if checked.action == Enums.ActionType.DISCARD_FOR_COINS:
		income[seat] = Enums.DISCARD_COIN_REWARD
	income[seat] = int(income.get(seat, 0)) + immediate_coins(checked, state, seat)
	settle(state, to_bank, to_neighbour, result.events)
	pay_income(state, income, result.events)
	return result


static func _apply_build(state: GameState, seat: int, move: Move,
		events: Array[GameEvent]) -> void:
	var player := state.seat_at(seat)
	player.hand.erase(move.card)

	match move.action:
		Enums.ActionType.BUILD_STRUCTURE:
			player.build_structure(move.card)
			events.append(GameEvent.card_built(seat, move.card))
		Enums.ActionType.BUILD_WONDER_STAGE:
			player.build_wonder_stage()
			events.append(GameEvent.wonder_stage_built(seat, move.card,
				player.wonder.built_count))
		Enums.ActionType.DISCARD_FOR_COINS:
			state.discard_pile.append(move.card)
			events.append(GameEvent.card_discarded(seat, move.card,
				Enums.DISCARD_COIN_REWARD))


## `record_cost`, `settle`, `pay_income` and `offer_free_builds` are public so
## the Leaders recruitment turn (RecruitResolver) pays in exactly this order
## rather than a copy of it. They apply nothing a turn has not validated.
static func record_cost(state: GameState, seat: int, move: Move,
		to_bank: Dictionary, to_neighbour: Dictionary) -> void:
	if move.plan == null:
		return
	if move.plan.coins_to_bank > 0:
		to_bank[seat] = int(to_bank.get(seat, 0)) + move.plan.coins_to_bank
	for side in [Enums.Neighbour.LEFT, Enums.Neighbour.RIGHT]:
		var amount := move.plan.coins_to(side)
		if amount <= 0:
			continue
		var key := "%d:%d" % [seat, state.neighbour_of(seat, side)]
		to_neighbour[key] = int(to_neighbour.get(key, 0)) + amount


## Everyone pays, and only then does anyone receive. See the note on order
## at the top of this file.
static func settle(state: GameState, to_bank: Dictionary,
		to_neighbour: Dictionary, events: Array[GameEvent]) -> void:
	var owed := {}
	for seat: int in to_bank:
		owed[seat] = int(owed.get(seat, 0)) + int(to_bank[seat])
	for key: String in to_neighbour:
		var payer := int(key.split(":")[0])
		owed[payer] = int(owed.get(payer, 0)) + int(to_neighbour[key])

	var payers := owed.keys()
	payers.sort()
	for seat: int in payers:
		state.seat_at(seat).pay(int(owed[seat]))

	for seat: int in _sorted_keys(to_bank):
		events.append(GameEvent.coins_to_bank(seat, int(to_bank[seat])))

	var transfers := to_neighbour.keys()
	transfers.sort()
	for key: String in transfers:
		var parts := key.split(":")
		var payer := int(parts[0])
		var receiver := int(parts[1])
		var amount := int(to_neighbour[key])
		state.seat_at(receiver).receive(amount)
		events.append(GameEvent.coins_paid(payer, receiver, amount))


static func pay_income(state: GameState, income: Dictionary,
		events: Array[GameEvent]) -> void:
	for seat: int in _sorted_keys(income):
		var amount := int(income[seat])
		if amount <= 0:
			continue
		state.seat_at(seat).receive(amount)
		events.append(GameEvent.coins_from_bank(seat, amount))


## Coins earned by what was just built, taken from the bank immediately.
##
## Three kinds, and the conditional two are the Age III commercial cards plus
## the Vineyard and the Bazar:
##
##   CoinEffect                 a flat sum — the Tavern's 5, Ephesus' stages
##   PerCardScoreEffect         per card of a colour: Haven, Lighthouse,
##                              Chamber of Commerce, Vineyard, Bazar
##   PerWonderStageScoreEffect  per stage built: the Arena
##
## The same two classes also carry victory points, counted at the end of the
## game instead. The coin rate and the point rate are separate fields and are
## often different — the Chamber of Commerce pays 2 coins *and* scores 2 points
## per grey card, the guilds pay 0 coins and score points only — so each is
## read on its own and a zero rate simply pays nothing.
##
## **The card is already in the city when this runs**, which is what makes the
## Lighthouse count itself: "1 coin per yellow card in the player's city,
## itself included". The Shipowners Guild counts itself for the same reason.
## Moving this above `_apply_build()` would silently cost a coin.
##
## **Public because the AI needs it**, and it is safe to expose: it asks a
## question and changes nothing. What the AI must not reach is the *applying*
## of a turn, which is all or nothing by design -- see `resolve()`.
static func immediate_coins(move: Move, state: GameState, seat: int) -> int:
	var effects: Array[CardEffect] = []
	match move.action:
		Enums.ActionType.BUILD_STRUCTURE:
			effects = move.card.effects
		Enums.ActionType.BUILD_WONDER_STAGE:
			var progress := state.seat_at(seat).wonder
			if progress.built_count > 0:
				effects = progress.data.stages[progress.built_count - 1].effects
	var total := 0
	for effect in effects:
		if effect is CoinEffect:
			total += (effect as CoinEffect).coins
		elif effect is PerCardScoreEffect:
			var per_card := effect as PerCardScoreEffect
			total += per_card.coins_per_card * ScopeCounter.count_colors(
				state, seat, per_card.colors, per_card.scope)
		elif effect is PerWonderStageScoreEffect:
			var per_stage := effect as PerWonderStageScoreEffect
			total += per_stage.coins_per_stage * ScopeCounter.count_stages(
				state, seat, per_stage.scope)
	if move.action == Enums.ActionType.BUILD_STRUCTURE:
		total += _trigger_coins(move, state.seat_at(seat))
	return total


## Leaders that pay when a card is built (LD5c): Xenophon for a yellow card,
## Vitruvius for a card built free through a chain.
static func _trigger_coins(move: Move, player: PlayerState) -> int:
	var total := 0
	for effect in player.leader_effects():
		if not (effect is CoinTriggerEffect):
			continue
		var trigger := effect as CoinTriggerEffect
		match trigger.trigger:
			CoinTriggerEffect.Trigger.BUILD_COLOUR:
				if move.card.color == trigger.color:
					total += trigger.coins
			CoinTriggerEffect.Trigger.CHAIN_BUILD:
				if move.by_chain:
					total += trigger.coins
	return total


## Reports any free build earned this turn.
##
## Reads the event list rather than re-deriving what happened — it is already
## this turn's record of what was built.
static func offer_free_builds(state: GameState, result: TurnResult) -> void:
	for event in result.events:
		if event.kind != GameEvent.Kind.WONDER_STAGE_BUILT:
			continue
		var player := state.seat_at(event.seat)
		# `amount` is the 1-based stage number for this kind of event.
		var stage: WonderStage = player.wonder.data.stages[event.amount - 1]
		for effect in stage.effects:
			if not (effect is FreeBuildEffect):
				continue
			var free := effect as FreeBuildEffect
			if free.source != FreeBuildEffect.Source.DISCARD_PILE:
				continue
			var options := buildable_from(state.discard_pile, player)
			if options.is_empty():
				continue
			result.pending_free_builds.append(
				PendingFreeBuild.new(event.seat, free.source, options))


## What a seat could legally take from a pile. The cost is waived; the
## no-duplicates rule is not — a free build is still a construction.
##
## Two copies of one card in the pile collapse to a single option, because
## choosing between them is not a choice. `complete_free_build()` removes one
## copy, so the other stays available to a later dig.
static func buildable_from(pile: Array[CardData],
		player: PlayerState) -> Array[CardData]:
	var options: Array[CardData] = []
	var seen := {}
	for card in pile:
		if seen.has(card.id) or player.city.has_structure(card.id):
			continue
		seen[card.id] = true
		options.append(card)
	return options


## Settles a free build reported by `resolve()`. Passing `null` declines it —
## the rulebook says the player *may* build one, so lapsing is legal and is
## not an error.
##
## The card leaves the discard pile and enters the city, so the game's card
## count is unchanged. Its own effects then apply as they would for any other
## construction: a Lighthouse dug out of the pile pays its coins, because it
## has been built.
static func complete_free_build(state: GameState, seat: int,
		card: CardData) -> TurnResult:
	var result := TurnResult.new()
	if card == null:
		return result

	if seat < 0 or seat >= state.player_count():
		return TurnResult.rejected(["no such seat: %d" % seat])

	var player := state.seat_at(seat)
	if player.city.has_structure(card.id):
		return TurnResult.rejected(
			["seat %d has already built %s" % [seat, card.id]])

	var index := _index_in_pile(state.discard_pile, card.id)
	if index < 0:
		return TurnResult.rejected(
			["%s is not in the discard pile" % card.id])

	state.discard_pile.remove_at(index)
	player.build_structure(card)
	result.events.append(GameEvent.card_built(seat, card))

	var income := immediate_coins(
		Move.legal(card, Enums.ActionType.BUILD_STRUCTURE, CostPlan.no_cost()),
		state, seat)
	if income > 0:
		player.receive(income)
		result.events.append(GameEvent.coins_from_bank(seat, income))

	return result


## By id, not by object. Two copies of a card may or may not be the same
## instance depending on how the deck was built, and the caller may hand back
## a card it loaded itself.
static func _index_in_pile(pile: Array[CardData], id: StringName) -> int:
	for index in range(pile.size()):
		if pile[index].id == id:
			return index
	return -1


## The sixth turn: one card is left over and goes face down to the discard
## pile. **No coins are gained for it** -- that is the rulebook's own wording
## and the reason this is not just another discard.
##
## A seat that may play it (Babylon Night) keeps it for its extra turn,
## unless `everyone` -- the extra turn leaving it after all.
static func _discard_leftovers(state: GameState, events: Array[GameEvent],
		everyone: bool = false) -> void:
	for player in state.seats:
		if not everyone and can_play_seventh_card(player):
			continue
		for card in player.hand:
			state.discard_pile.append(card)
			events.append(GameEvent.card_discarded(player.seat, card, 0))
		player.hand.clear()


static func _pass_hands(state: GameState) -> void:
	var direction := state.pass_direction()
	var moving := {}
	for player in state.seats:
		moving[player.seat] = player.hand
	for seat in range(state.player_count()):
		var hand: Array[CardData] = moving[seat]
		state.seat_at(state.neighbour_of(seat, direction)).hand = hand


static func _sorted_keys(source: Dictionary) -> Array:
	var keys := source.keys()
	keys.sort()
	return keys
