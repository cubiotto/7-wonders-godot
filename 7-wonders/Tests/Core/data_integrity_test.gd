class_name DataIntegrityTest
extends RefCounted

## Checks the generated Data/ resources against the rulebook.
##
## Data bugs are quiet and they poison everything downstream, so this runs
## before any rules-engine work is trusted. See docs/05-data-model.md.

const CARDS_DIR := "res://Data/Cards"
const WONDERS_DIR := "res://Data/Wonders"
## Every face is cut to this size (migration session E6, docs/12).
const FACE_SIZE := Vector2i(300, 465)

var _cards: Array[CardData] = []
var _wonders: Array[WonderData] = []
var _by_id: Dictionary = {}


func run(t) -> void:
	_load_all()

	# 2nd edition numbers, pinned from the rulebook and its List of cards and
	# chains (docs/12) — not from what the generator happens to produce.
	t.section("data: loading")
	t.check(_cards.size() == 80, "expected 80 cards, got %d" % _cards.size())
	# 14 base sides, plus Roma and Abu Simbel from the Leaders expansion (LD2),
	# which leader_data_test checks in full.
	t.check(_wonders.size() == 18, "expected 18 wonder sides, got %d" % _wonders.size())
	var per_age := {1: 0, 2: 0, 3: 0}
	for card in _cards:
		per_age[card.age] = int(per_age.get(card.age, 0)) + 1
	t.check(per_age[1] == 27, "expected 27 Age I cards, got %d" % per_age[1])
	t.check(per_age[2] == 23, "expected 23 Age II cards, got %d" % per_age[2])
	t.check(per_age[3] == 30, "expected 30 Age III cards, got %d" % per_age[3])
	t.check(not _by_id.has(&"pawnshop"), "the Pawnshop is 1st edition only")
	t.check(not _by_id.has(&"strategists_guild"), "the Strategists Guild is 1st edition only")

	t.section("data: identity")
	t.check(_by_id.size() == _cards.size(), "card ids are unique")
	var wrong_size: Array[String] = []
	var face_owner: Dictionary = {}
	var shared: Array[String] = []
	for card in _cards:
		t.check(card.id != &"", "card has an id (%s)" % card.title)
		t.check(card.art != null, "%s has art" % card.id)
		if card.art != null:
			if Vector2i(card.art.get_size()) != FACE_SIZE:
				wrong_size.append("%s %s" % [card.id, card.art.get_size()])
			var path := card.art.resource_path
			if face_owner.has(path):
				shared.append("%s and %s" % [face_owner[path], card.id])
			face_owner[path] = card.id
		t.check(card.age >= 1 and card.age <= 3, "%s has a valid age" % card.id)
		t.check(not card.effects.is_empty(), "%s has at least one effect" % card.id)
		t.check(card.cost != null, "%s has a cost object" % card.id)
	t.check(wrong_size.is_empty(), "every face is %s: %s" % [FACE_SIZE, ", ".join(wrong_size)])
	t.check(shared.is_empty(), "no two cards share a face: %s" % ", ".join(shared))

	t.section("data: chains")
	for card in _cards:
		for other_id in card.chain_from:
			t.check(_by_id.has(other_id), "%s chains from unknown '%s'" % [card.id, other_id])
			if _by_id.has(other_id):
				var source: CardData = _by_id[other_id]
				t.check(source.age < card.age,
					"%s chains from %s, which must be an earlier age" % [card.id, other_id])
		for other_id in card.chains_to:
			t.check(_by_id.has(other_id), "%s chains to unknown '%s'" % [card.id, other_id])
	# Both ends of every chain agree. The 1st edition data listed one target
	# where Apothecary, Workshop and Scriptorium each open two (O15).
	for card in _cards:
		for other_id in card.chain_from:
			var source: CardData = _by_id.get(other_id)
			t.check(source != null and card.id in source.chains_to,
				"%s chains from %s, which does not list it in chains_to" % [card.id, other_id])
		for other_id in card.chains_to:
			var target: CardData = _by_id.get(other_id)
			t.check(target != null and card.id in target.chain_from,
				"%s chains to %s, which does not list it in chain_from" % [card.id, other_id])

	t.section("data: deck size is 7 x player count per age")
	for players in range(Enums.MIN_PLAYERS, Enums.MAX_PLAYERS + 1):
		var expected := Enums.HAND_SIZE * players
		for age in [1, 2, 3]:
			var total := 0
			var guilds := 0
			for card in _cards:
				if card.age != age:
					continue
				var copies := card.copies_for(players)
				total += copies
				if card.color == Enums.CardColor.PURPLE:
					guilds += copies
			if age == 3:
				# Age III is dealt as the non-guild cards plus exactly
				# (players + 2) guilds drawn at random from the 10.
				var non_guild := total - guilds
				t.check(non_guild + players + 2 == expected,
					"age III at %d players: %d non-guild + %d guilds != %d"
						% [players, non_guild, players + 2, expected])
			else:
				t.check(total == expected,
					"age %d at %d players: %d cards, expected %d"
						% [age, players, total, expected])

	t.section("data: physical cards per age")
	# "148 Age cards: 49 Age I cards, 49 Age II cards, and 50 Age III cards."
	# At 7 players every copy is in play, so that deal is the whole box, and
	# all 10 guilds sit in Age III beside it.
	var physical := {1: 0, 2: 0, 3: 0}
	for card in _cards:
		if card.color == Enums.CardColor.PURPLE:
			physical[3] = int(physical[3]) + 1
		else:
			physical[card.age] = int(physical[card.age]) + card.copies_for(Enums.MAX_PLAYERS)
	t.check(physical[1] == 49, "Age I holds %d physical cards, expected 49" % physical[1])
	t.check(physical[2] == 49, "Age II holds %d physical cards, expected 49" % physical[2])
	t.check(physical[3] == 50, "Age III holds %d physical cards, expected 50" % physical[3])

	t.section("data: player-count thresholds")
	for card in _cards:
		if card.color == Enums.CardColor.PURPLE:
			continue
		t.check(not card.copies_at_player_counts.is_empty(),
			"%s has no player-count thresholds" % card.id)
		for threshold in card.copies_at_player_counts:
			t.check(threshold >= Enums.MIN_PLAYERS and threshold <= Enums.MAX_PLAYERS,
				"%s has out-of-range threshold %d" % [card.id, threshold])

	t.section("data: guilds")
	var guild_count := 0
	for card in _cards:
		if card.color == Enums.CardColor.PURPLE:
			guild_count += 1
	t.check(guild_count == 10, "expected 10 base guilds, got %d" % guild_count)

	t.section("data: wonders")
	var sides_by_city: Dictionary = {}
	for wonder in _wonders:
		t.check(wonder.art != null, "%s has art" % wonder.id)
		t.check(wonder.stages.size() >= 2 and wonder.stages.size() <= 4,
			"%s has %d stages, expected 2-4" % [wonder.id, wonder.stages.size()])
		for stage in wonder.stages:
			t.check(stage.cost != null, "%s has a cost on every stage" % wonder.id)
			t.check(not stage.effects.is_empty(), "%s has an effect on every stage" % wonder.id)
		sides_by_city[wonder.asset_name] = int(sides_by_city.get(wonder.asset_name, 0)) + 1
	t.check(sides_by_city.size() == 9, "expected 7 base cities + 2 Leaders cities, got %d" % sides_by_city.size())
	for city: String in sides_by_city:
		t.check(sides_by_city[city] == 2, "%s should have exactly 2 sides" % city)

	t.section("data: known rulebook values")
	_expect_stages(t, &"gizah_b", 4)
	_expect_stages(t, &"rhodos_b", 2)
	_expect_stages(t, &"gizah_a", 3)
	_expect_stages(t, &"babylon_b", 2)
	_expect_resource(t, &"gizah_a", Enums.ResourceType.STONE)
	_expect_resource(t, &"alexandria_a", Enums.ResourceType.GLASS)
	# The two starting resources the 2nd edition swapped.
	_expect_resource(t, &"babylon_a", Enums.ResourceType.WOOD)
	_expect_resource(t, &"babylon_b", Enums.ResourceType.WOOD)
	_expect_resource(t, &"olympia_a", Enums.ResourceType.CLAY)
	_expect_resource(t, &"olympia_b", Enums.ResourceType.CLAY)
	_expect_shields(t, &"stockade", 1)
	_expect_shields(t, &"walls", 2)
	_expect_shields(t, &"circus", 3)
	_expect_shields(t, &"castrum", 3)
	_expect_points(t, &"pantheon", 7)
	_expect_points(t, &"palace", 8)
	# Blue values the 2nd edition changed, and the Theater, which the 1st
	# edition data had wrong (O14).
	_expect_points(t, &"altar", 3)
	_expect_points(t, &"theater", 3)
	_expect_points(t, &"temple", 4)
	_expect_points(t, &"well", 3)

	t.section("data: 2nd edition changes")
	_expect_cost(t, &"fortifications", {Enums.ResourceType.ORE: 3, Enums.ResourceType.CLAY: 1})
	_expect_cost(t, &"builders_guild",
		{Enums.ResourceType.STONE: 3, Enums.ResourceType.CLAY: 2, Enums.ResourceType.GLASS: 1})
	_expect_cost(t, &"spies_guild", {Enums.ResourceType.CLAY: 2, Enums.ResourceType.GLASS: 1})
	_expect_copies(t, &"townhall", [3, 6])
	_expect_copies(t, &"arena", [3, 5])
	_expect_copies(t, &"circus", [4, 6])
	_expect_copies(t, &"arsenal", [3, 5])
	_expect_chain_from(t, &"pantheon", [&"altar"])
	_expect_chain_from(t, &"gardens", [&"theater"])
	_expect_chain_from(t, &"statue", [&"well"])
	_expect_chain_from(t, &"temple", [])
	_expect_per_card(t, &"ludus", 1, Enums.Scope.SELF)
	var ludus: PerCardScoreEffect = _effect_of(_by_id.get(&"ludus"), "PerCardScoreEffect") as PerCardScoreEffect
	t.check(ludus != null and ludus.coins_per_card == 3 and Array(ludus.colors) == [Enums.CardColor.RED],
		"the Ludus pays 3 coins per red card")
	var decorators: CompleteWonderScoreEffect = _effect_of(_by_id.get(&"decorators_guild"),
		"CompleteWonderScoreEffect") as CompleteWonderScoreEffect
	t.check(decorators != null and decorators.points == 7,
		"the Decorators Guild scores 7 VP for a complete wonder")
	_expect_stage_effect(t, &"babylon_b", 0, "PlaySeventhCardEffect")
	_expect_stage_effect(t, &"babylon_b", 1, "ScienceEffect")
	_expect_stage_effect(t, &"olympia_a", 1, "FirstOfColourFreeEffect")
	var first: AgeTurnFreeBuildEffect = _stage_effect(&"olympia_b", 0, "AgeTurnFreeBuildEffect") as AgeTurnFreeBuildEffect
	t.check(first != null and first.turn == AgeTurnFreeBuildEffect.Turn.FIRST,
		"olympia_b stage 1 frees the first turn's card")
	var last: AgeTurnFreeBuildEffect = _stage_effect(&"olympia_b", 1, "AgeTurnFreeBuildEffect") as AgeTurnFreeBuildEffect
	t.check(last != null and last.turn == AgeTurnFreeBuildEffect.Turn.LAST,
		"olympia_b stage 2 frees the sixth turn's card")

	# The one value where the generator deliberately overrides the supplied
	# dataset, which says 1. The rulebook's guild appendix says 2, and the
	# Craftsmens Guild is the only guild whose rate is not 1. Pinned here so
	# that regenerating from the source data cannot quietly undo it. O9.
	_expect_per_card(t, &"craftsmens_guild", 2, Enums.Scope.NEIGHBOURS)
	# Its neighbours, to show 2 is the exception and not a blanket change.
	_expect_per_card(t, &"workers_guild", 1, Enums.Scope.NEIGHBOURS)
	_expect_per_card(t, &"magistrates_guild", 1, Enums.Scope.NEIGHBOURS)
	# "1 victory point for each brown, gray and purple card in YOUR city."
	_expect_per_card(t, &"shipowners_guild", 1, Enums.Scope.SELF)

	t.section("data: science symbols are evenly split")
	# The structural check, and the one that matters most: the base game
	# ships **four green cards of each symbol**. The supplied dataset had the
	# Laboratory as a tablet when its card face shows a cog, which made the
	# split 5/4/3 — invisible in every other test, and it would have skewed
	# every science score in the game. The generator corrects it (O11); this
	# is what notices if any symbol is ever wrong again.
	var symbols := {Enums.ScienceSymbol.TABLET: 0,
		Enums.ScienceSymbol.COMPASS: 0, Enums.ScienceSymbol.GEAR: 0}
	var wildcards := 0
	for card in _cards:
		for effect in card.effects:
			if not (effect is ScienceEffect):
				continue
			if (effect as ScienceEffect).wildcard:
				wildcards += 1
			else:
				var symbol := (effect as ScienceEffect).symbol
				symbols[symbol] = int(symbols[symbol]) + 1
	for symbol: int in symbols:
		t.check(symbols[symbol] == 4,
			"symbol %d should appear on 4 green cards, found %d"
				% [symbol, symbols[symbol]])
	t.check(wildcards == 1,
		"exactly one card grants a wildcard symbol (the Scientists Guild), found %d"
			% wildcards)
	_expect_science(t, &"laboratory", Enums.ScienceSymbol.GEAR)
	_expect_science(t, &"workshop", Enums.ScienceSymbol.GEAR)
	_expect_science(t, &"scriptorium", Enums.ScienceSymbol.TABLET)
	_expect_science(t, &"apothecary", Enums.ScienceSymbol.COMPASS)


func _load_all() -> void:
	for age in [1, 2, 3]:
		var dir := "%s/age%d" % [CARDS_DIR, age]
		for file in ResourceLoader.list_directory(dir):
			if not file.ends_with(".tres"):
				continue
			var card: CardData = load("%s/%s" % [dir, file])
			if card != null:
				_cards.append(card)
				_by_id[card.id] = card
	for file in ResourceLoader.list_directory(WONDERS_DIR):
		if not file.ends_with(".tres"):
			continue
		var wonder: WonderData = load("%s/%s" % [WONDERS_DIR, file])
		if wonder != null:
			_wonders.append(wonder)


func _wonder(id: StringName) -> WonderData:
	for wonder in _wonders:
		if wonder.id == id:
			return wonder
	return null


func _expect_stages(t, id: StringName, count: int) -> void:
	var wonder := _wonder(id)
	t.check(wonder != null and wonder.stages.size() == count,
		"%s should have %d stages" % [id, count])


func _expect_resource(t, id: StringName, type: Enums.ResourceType) -> void:
	var wonder := _wonder(id)
	t.check(wonder != null and wonder.starting_resource == type,
		"%s should start with resource %d" % [id, type])


func _expect_shields(t, id: StringName, count: int) -> void:
	var card: CardData = _by_id.get(id)
	var found := 0
	if card != null:
		for effect in card.effects:
			if effect is ShieldEffect:
				found = (effect as ShieldEffect).shields
	t.check(found == count, "%s should grant %d shields, found %d" % [id, count, found])


## Pins both halves of a per-card scorer: how much it scores, and whose cards
## it looks at. The scope matters as much as the rate — a guild silently
## switched to SELF would still score, just for the wrong city.
func _expect_per_card(t, id: StringName, points: int, scope: Enums.Scope) -> void:
	var card: CardData = _by_id.get(id)
	var found := -1
	var found_scope := -1
	if card != null:
		for effect in card.effects:
			if effect is PerCardScoreEffect:
				found = (effect as PerCardScoreEffect).points_per_card
				found_scope = (effect as PerCardScoreEffect).scope
	t.check(found == points,
		"%s should score %d VP per card, found %d" % [id, points, found])
	t.check(found_scope == scope,
		"%s should score over scope %d, found %d" % [id, scope, found_scope])


func _expect_science(t, id: StringName, symbol: Enums.ScienceSymbol) -> void:
	var card: CardData = _by_id.get(id)
	var found := -1
	if card != null:
		for effect in card.effects:
			if effect is ScienceEffect and not (effect as ScienceEffect).wildcard:
				found = (effect as ScienceEffect).symbol
	t.check(found == symbol,
		"%s should grant symbol %d, found %d" % [id, symbol, found])


## The first effect on `card` whose class is named `type`, or null.
func _effect_of(card: CardData, type: String) -> CardEffect:
	if card == null:
		return null
	for effect in card.effects:
		if effect.get_script().get_global_name() == type:
			return effect
	return null


func _stage_effect(id: StringName, index: int, type: String) -> CardEffect:
	var wonder := _wonder(id)
	if wonder == null or index >= wonder.stages.size():
		return null
	for effect in wonder.stages[index].effects:
		if effect.get_script().get_global_name() == type:
			return effect
	return null


func _expect_stage_effect(t, id: StringName, index: int, type: String) -> void:
	t.check(_stage_effect(id, index, type) != null,
		"%s stage %d should carry a %s" % [id, index + 1, type])


## Exact resource cost: every listed type at its count, and nothing else.
func _expect_cost(t, id: StringName, want: Dictionary) -> void:
	var card: CardData = _by_id.get(id)
	var found := {}
	if card != null:
		for amount in card.cost.resources:
			found[amount.type] = int(found.get(amount.type, 0)) + amount.amount
	t.check(found == want, "%s should cost %s, found %s" % [id, want, found])


func _expect_copies(t, id: StringName, want: Array) -> void:
	var card: CardData = _by_id.get(id)
	var found: Array = [] if card == null else Array(card.copies_at_player_counts)
	t.check(found == want, "%s should enter at %s players, found %s" % [id, want, found])


func _expect_chain_from(t, id: StringName, want: Array) -> void:
	var card: CardData = _by_id.get(id)
	var found: Array = [] if card == null else Array(card.chain_from)
	t.check(card != null and found == want,
		"%s should chain from %s, found %s" % [id, want, found])


func _expect_points(t, id: StringName, count: int) -> void:
	var card: CardData = _by_id.get(id)
	var found := 0
	if card != null:
		for effect in card.effects:
			if effect is VictoryPointEffect:
				found = (effect as VictoryPointEffect).points
	t.check(found == count, "%s should grant %d VP, found %d" % [id, count, found])
