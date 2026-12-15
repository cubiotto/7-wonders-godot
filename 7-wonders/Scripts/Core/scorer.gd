class_name Scorer
extends RefCounted

## Final scoring. Runs **once**, at the end of Age III — nothing in 7 Wonders
## is scored as it goes.
##
## All seven categories are scored. Ranking the results and settling ties is
## `Standings`, which calls this.
##
## ## Why the categories are computed separately
##
## Each reads a different thing, and two of them read the same effect classes
## as each other. `commercial` and `guilds` are told apart by the **colour of
## the card the effect sits on**, nothing else: an Age III yellow card and a
## purple guild carry the same classes at the same rates. A scorer keyed off
## the effect type would file guild points under commercial and still produce
## the right total, which is exactly why the breakdown is kept in columns.
##
## ## The one guild that looks at the wonder
##
## The Decorators Guild scores 7 only if every stage of its owner's wonder is
## built. It is purple, so it lands in `guilds`, read like the others.

const NOT_SCORED := 0


static func score(state: GameState) -> Array[ScoreBreakdown]:
	var results: Array[ScoreBreakdown] = []
	for seat in range(state.player_count()):
		results.append(score_seat(state, seat))
	return results


## The seat's final score, column by column.
static func score_seat(state: GameState, seat: int) -> ScoreBreakdown:
	var player := state.seat_at(seat)
	var breakdown := ScoreBreakdown.new(seat)

	breakdown.military = player.military_score()
	breakdown.treasury = treasury_points(player.coins)
	breakdown.wonders = _wonder_points(player)
	breakdown.civilian = _civilian_points(player)
	_score_science(player, breakdown)
	breakdown.commercial = _colour_score(state, seat, Enums.CardColor.YELLOW)
	breakdown.guilds = _colour_score(state, seat, Enums.CardColor.PURPLE)
	breakdown.leaders += _leader_points(state, seat)   # += : Aristotle's share is in already

	return breakdown


## 1 victory point per **three** coins. The remainder scores nothing at all:
## 5 coins is 1 point, 8 coins is 2.
##
## Integer division happens to do exactly this, which is precisely why it is
## written out rather than left implicit — the next reader should be able to
## tell "we wanted truncation" from "we forgot to round".
static func treasury_points(coins: int) -> int:
	@warning_ignore("integer_division")
	var whole_sets := coins / Enums.COINS_PER_VICTORY_POINT
	return whole_sets


## Victory points printed on the wonder stages this seat actually built.
## Unbuilt stages score nothing, however much of the board they cover.
static func _wonder_points(player: PlayerState) -> int:
	return _sum_victory_points(player.wonder.built_effects()) + _burial_points(player)


## Abu Simbel (LD5e): each buried leader scores its PRINTED cost times the
## stage's multiplier (owner's ruling, docs/04), or a flat value when its cost
## depends on the age. On the wonders line: it is the wonder's own effect.
static func _burial_points(player: PlayerState) -> int:
	if player.buried.is_empty():
		return 0
	var bury: BuryLeaderEffect = null
	for effect in player.wonder.built_effects():
		if effect is BuryLeaderEffect:
			bury = effect as BuryLeaderEffect
	if bury == null:
		return 0
	var total := 0
	for leader in player.buried:
		total += bury.points_for_age_cost if leader.cost_by_age else bury.cost_multiplier * leader.cost
	return total


## Victory points printed on **blue** cards.
##
## The filter is the card's colour, not the effect. Today every card carrying
## a `VictoryPointEffect` happens to be blue, so summing the effect alone
## would give the same answer — and would quietly break the first time a card
## from any other category prints a flat point value.
static func _civilian_points(player: PlayerState) -> int:
	var total := 0
	for card in player.city.structures:
		if card.color != Enums.CardColor.BLUE:
			continue
		total += _sum_victory_points(card.effects)
	return total


## Science symbols from **everywhere** — green cards, wonder stages, and the
## Scientists Guild. `ScienceScorer` does the arithmetic.
##
## Note where the Scientists Guild lands. It is a purple card, but what it
## grants is a science symbol, and a symbol only ever scores through the
## science formulas. So it feeds this column and contributes **nothing** to
## the guilds column — it is the one guild that does not score as a guild.
## Adding it to both would double-count it.
static func _score_science(player: PlayerState, breakdown: ScoreBreakdown) -> void:
	var tablets := 0
	var compasses := 0
	var gears := 0
	var wildcards := 0

	for effect in player.all_effects():
		if not (effect is ScienceEffect):
			continue
		var science := effect as ScienceEffect
		if science.wildcard:
			wildcards += 1
			continue
		match science.symbol:
			Enums.ScienceSymbol.TABLET:
				tablets += 1
			Enums.ScienceSymbol.COMPASS:
				compasses += 1
			Enums.ScienceSymbol.GEAR:
				gears += 1

	# Aristotle: each set is worth more, so the symbols of choice are spent
	# for science and his bonus together. The science line keeps the usual 7
	# a set; his extra goes on the leaders line (`_leader_points`).
	var bonus := science_set_bonus(player)
	var split := ScienceScorer.best_wildcards(tablets, compasses, gears, wildcards,
		ScienceScorer.SET_BONUS + bonus)
	breakdown.science_choices = split
	var t := tablets + split[0]
	var c := compasses + split[1]
	var g := gears + split[2]
	breakdown.science = ScienceScorer.score_fixed(t, c, g)
	breakdown.leaders += bonus * mini(t, mini(c, g))


## Extra points per science set from recruited leaders (Aristotle).
static func science_set_bonus(player: PlayerState) -> int:
	var total := 0
	for effect in player.leader_effects():
		if effect is ScienceSetBonusEffect:
			total += (effect as ScienceSetBonusEffect).points_per_set
	return total


## Conditional victory points from every card of one colour in this seat's
## city. **The colour is the only thing separating commercial from guilds** —
## an Age III yellow card and a purple guild carry the very same effect
## classes, at the same rates, over the same scopes. The Chamber of Commerce
## (yellow, 2 VP per grey card at home) and the Craftsmens Guild (purple, 2 VP
## per grey card next door) differ by colour and scope, nothing else.
##
## This is why the two columns are computed by one function taking a colour
## rather than by two functions keyed off effect type. Keying off the effect
## would put guild points in the commercial column, and the total would still
## come out right.
static func _colour_score(state: GameState, seat: int,
		colour: Enums.CardColor) -> int:
	var total := 0
	for card in state.seat_at(seat).city.structures:
		if card.color != colour:
			continue
		total += _conditional_points(state, seat, card.effects)
	return total


## The conditional scoring effects, counted through `ScopeCounter` so
## that a guild and the commercial card beside it count cities the same way.
##
## Only the **point** rates are read here. The coin rates on the same objects
## were already paid when the card was built, by `TurnResolver`, and the two
## are frequently different — the Arena pays 3 coins but scores 1 point per
## wonder stage. Reading the wrong field is the mistake this invites.
##
## `ScienceEffect` is deliberately absent: the Scientists Guild is purple, but
## what it grants is a symbol, and a symbol only ever scores through the
## science formulas. It is counted in `_score_science()` and must not be
## counted again here.
static func _conditional_points(state: GameState, seat: int,
		effects: Array[CardEffect]) -> int:
	var total := 0
	for effect in effects:
		if effect is PerCardScoreEffect:
			var per_card := effect as PerCardScoreEffect
			total += per_card.points_per_card * ScopeCounter.count_colors(
				state, seat, per_card.colors, per_card.scope)
		elif effect is PerWonderStageScoreEffect:
			var per_stage := effect as PerWonderStageScoreEffect
			total += per_stage.points_per_stage * ScopeCounter.count_stages(
				state, seat, per_stage.scope)
		elif effect is CompleteWonderScoreEffect:
			# The owner's own wonder, whatever its stage count: 2, 3 or 4.
			if state.seat_at(seat).wonder.is_complete():
				total += (effect as CompleteWonderScoreEffect).points
	return total


## Recruited leaders' points: flat VP, per card, per stage. Leaders are not
## coloured cards (ruling L1), so a per-card scorer counts the city's Age cards
## only -- ScopeCounter never sees a leader. Science and shields reach the
## score through `all_effects()`, not here.
static func _leader_points(state: GameState, seat: int) -> int:
	var player := state.seat_at(seat)
	var effects := player.leader_effects()
	var total := _sum_victory_points(effects) + _conditional_points(state, seat, effects)
	for effect in effects:
		if effect is PerVictoryTokenScoreEffect:   # Alexander
			var victories := player.conflict_tokens.filter(func(token: int) -> bool: return token > 0)
			total += (effect as PerVictoryTokenScoreEffect).points_per_token * victories.size()
		elif effect is CoinsScoreEffect:           # Midas
			var midas := effect as CoinsScoreEffect
			@warning_ignore("integer_division")
			total += midas.points_per_step * (player.coins / midas.coins_per_step)
		elif effect is ColourSetScoreEffect:       # Justinian, Plato
			var sets := effect as ColourSetScoreEffect
			var complete := 99
			for colour in sets.colors:
				complete = mini(complete, player.city.count_of_color(colour))
			total += sets.points_per_set * (complete if not sets.colors.is_empty() else 0)
	return total


static func _sum_victory_points(effects: Array[CardEffect]) -> int:
	var total := 0
	for effect in effects:
		if effect is VictoryPointEffect:
			total += (effect as VictoryPointEffect).points
	return total
