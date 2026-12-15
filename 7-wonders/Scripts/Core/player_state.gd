class_name PlayerState
extends RefCounted

## One seat: its city, its wonder, its money, its hand and its war record.
##
## The city holds cards and the wonder holds stages; this is the only place
## the two are combined, because almost every rule that reads production,
## effects or shields needs both.

var seat: int
var city: City
var wonder: WonderProgress
var coins: int = Enums.STARTING_COINS

## This turn's budget, and the only figure a cost may be checked against.
##
## `begin_turn()` sets it to the whole treasury; every `pay()` during the
## turn reduces it; `receive()` does **not** raise it. That is the
## coin-timing rule in one field: money arriving during a turn cannot be
## spent until the next one begins. Babylon Night's seventh card is a turn of
## its own, so `begin_turn()` reopens the budget for it, sixth-turn income
## included.
var spendable_coins: int = Enums.STARTING_COINS

var hand: Array[CardData] = []

## Leaders expansion (docs/19). All three stay empty in a game without it.
##
## `draft_hand` is the selection phase's hand in transit: dealt 4, passed on
## after each pick. `leader_hand` holds the leaders kept, face down, until a
## recruitment turn plays one. `leaders` are the recruited, face up beside the
## board. Leaders are never in `hand`, which holds Age cards only.
var draft_hand: Array[LeaderData] = []
var leader_hand: Array[LeaderData] = []
var leaders: Array[LeaderData] = []
## Leaders buried under Abu Simbel (LD5e): face down, their effects ended,
## scored at game end. Never also in `leaders`.
var buried: Array[LeaderData] = []

## Conflict token values, +1 / +3 / +5 for victories and -1 for defeats.
## Kept as individual tokens, as the rulebook hands them out, rather than as
## a running total.
var conflict_tokens: Array[int] = []


func _init(p_seat: int, p_wonder: WonderData) -> void:
	seat = p_seat
	city = City.new()
	wonder = WonderProgress.new(p_wonder)


## Opens this turn's budget at the full treasury. Called for every seat at
## the top of every turn -- see TurnResolver. Skipping it silently breaks the
## coin-timing rule.
func begin_turn() -> void:
	spendable_coins = coins


func board_resource() -> Enums.ResourceType:
	return wonder.data.starting_resource


## Everything this seat's built cards, built wonder stages and recruited
## leaders do. A leader is not a card of any colour (ruling L1), but its
## science symbols, shields and the rest count like any card's (LD5a).
func all_effects() -> Array[CardEffect]:
	var effects: Array[CardEffect] = []
	effects.append_array(city.card_effects())
	effects.append_array(wonder.built_effects())
	effects.append_array(leader_effects())
	return effects


## What the recruited leaders do. Empty without the Leaders expansion.
func leader_effects() -> Array[CardEffect]:
	var effects: Array[CardEffect] = []
	for leader in leaders:
		effects.append_array(leader.effects)
	return effects


func production_own() -> ProductionPool:
	return ProductionPool.for_own_use(_board_production(), all_effects())


## What the neighbours may buy. Strictly less than production_own(): yellow
## commercial cards and the Alexandria stages are reserved to their owner.
func production_for_sale() -> ProductionPool:
	return ProductionPool.for_sale(_board_production(), all_effects())


func trade_rates() -> TradeRates:
	return TradeRates.from_effects(all_effects())


## The seat's real military strength: cards plus wonder stages. Rhodes grants
## shields from its board, which is why City.card_shields() is not enough.
func shields() -> int:
	var total := city.card_shields()
	for effect in wonder.built_effects() + leader_effects():
		if effect is ShieldEffect:
			total += (effect as ShieldEffect).shields
	return total


## Sum of every conflict token. May be negative.
func military_score() -> int:
	var total := 0
	for value in conflict_tokens:
		total += value
	return total


func add_conflict_token(value: int) -> void:
	conflict_tokens.append(value)


func build_structure(card: CardData) -> void:
	city.add(card)


func build_wonder_stage() -> WonderStage:
	return wonder.build_next()


## Spends from the treasury and from this turn's budget together.
func pay(amount: int) -> void:
	coins -= amount
	spendable_coins -= amount
	assert(coins >= 0, "seat %d paid more than it held" % seat)
	assert(spendable_coins >= 0, "seat %d paid more than this turn allowed" % seat)


## Income. Deliberately does not raise `spendable_coins` -- see there.
func receive(amount: int) -> void:
	coins += amount


func clone() -> PlayerState:
	var copy := PlayerState.new(seat, wonder.data)
	copy.city = city.clone()
	copy.wonder = wonder.clone()
	copy.coins = coins
	copy.spendable_coins = spendable_coins
	copy.hand = hand.duplicate()
	copy.draft_hand = draft_hand.duplicate()
	copy.leader_hand = leader_hand.duplicate()
	copy.leaders = leaders.duplicate()
	copy.buried = buried.duplicate()
	copy.conflict_tokens = conflict_tokens.duplicate()
	return copy


## What the board puts into production: its resource, or nothing for a board
## that produces none (Roma, Leaders expansion, LD5d).
func _board_production() -> int:
	if not wonder.data.produces_resource:
		return ProductionPool.NO_RESOURCE
	return wonder.data.starting_resource
