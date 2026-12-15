class_name LeaderDataTest
extends RefCounted

## Checks the generated Leaders expansion data (Data/Leaders/, and Roma and
## Abu Simbel in Data/Wonders/) against the LD1 transcription in docs/19,
## which was read from the card faces and the effects sheet.
##
## The expected values are typed here from docs/19, not read from the JSON the
## generator uses, so a slip in the JSON fails instead of agreeing with itself.
## Each effect is rendered as one short string by `_render`, so every field
## the transcription gives is compared.

const LEADERS_DIR := "res://Data/Leaders"
const WONDERS_DIR := "res://Data/Wonders"

## id -> [printed cost, rendered effects]. Standard leaders only (docs/19).
const EXPECTED := {
	&"alexander": [3, "per_victory_token 1"],
	&"amytis": [4, "per_stage self 2"],
	&"archimedes": [4, "discount green 1"],
	&"aristotle": [3, "science_set 3"],
	&"bilkis": [4, "bank_resource 1x1"],
	&"caesar": [5, "shields 2"],
	&"cleopatra": [4, "points 5"],
	&"croesus": [1, "coins 6"],
	&"euclid": [5, "science compass"],
	&"hammurabi": [2, "discount blue 1"],
	&"hannibal": [2, "shields 1"],
	&"hiram": [3, "per_card self purple 2"],
	&"hypatia": [4, "per_card self green 1"],
	&"imhotep": [3, "discount wonder 1"],
	&"justinian": [3, "colour_set blue+red+green 3"],
	&"leonidas": [2, "discount red 1"],
	&"maecenas": [1, "leader_cost free"],
	&"midas": [3, "coins_score 1/3"],
	&"nebuchadnezzar": [4, "per_card self blue 1"],
	&"nefertiti": [3, "points 4"],
	&"nero": [1, "coin_trigger victory 2"],
	&"pericles": [6, "per_card self red 2"],
	&"phidias": [3, "per_card self brown 1"],
	&"plato": [4, "colour_set brown+grey+blue+yellow+red+green+purple 7"],
	&"praxiteles": [3, "per_card self grey 2"],
	&"ptolemy": [5, "science tablet"],
	&"pythagoras": [5, "science gear"],
	&"ramses": [5, "free_colour purple"],
	&"sappho": [1, "points 2"],
	&"solomon": [3, "dig"],
	&"varro": [3, "per_card self yellow 1"],
	&"vitruvius": [1, "coin_trigger chain 2"],
	&"xenophon": [2, "coin_trigger yellow 2"],
	&"zenobia": [2, "points 3"],
}

## id -> [produces, starting resource or -1, board effects, stage costs, stage effects].
const EXPECTED_WONDERS := {
	&"roma_a": [false, -1, "leader_cost free",
		["clay+ore+wood", "clay+stone2+textile"],
		["points 4", "points 6"]],
	&"roma_b": [false, -1, "leader_cost own 2, neighbours 1; keep_leaders",
		["clay+wood", "clay+stone+glass", "stone2+papyrus"],
		["coins 5; draw_leaders 4", "extra_recruit; points 3", "extra_recruit; points 3"]],
	&"abusimbel_a": [true, Enums.ResourceType.PAPYRUS, "",
		["clay+stone", "ore+wood", "stone2+glass+textile"],
		["points 3", "points 5", "bury x2 or 6"]],
	&"abusimbel_b": [true, Enums.ResourceType.PAPYRUS, "",
		["clay2+textile", "wood2+glass"],
		["bury x2 or 6", "bury x2 or 6"]],
}

const COLOUR_NAMES := ["brown", "grey", "blue", "yellow", "red", "green", "purple"]
const RESOURCE_NAMES := ["clay", "ore", "stone", "wood", "glass", "papyrus", "textile"]
const SYMBOL_NAMES := ["tablet", "compass", "gear"]


func run(t) -> void:
	var leaders := _load_leaders()

	t.section("leaders: the set")
	# "Standard (34 cards)" — the rulebook's contents list.
	t.check(leaders.size() == 34, "expected 34 Standard leaders, got %d" % leaders.size())
	var missing: Array[String] = []
	for id: StringName in EXPECTED:
		if not leaders.has(id):
			missing.append(String(id))
	t.check(missing.is_empty(), "every transcribed leader exists: missing %s" % ", ".join(missing))
	var unknown: Array[String] = []
	for id: StringName in leaders:
		if not EXPECTED.has(id):
			unknown.append(String(id))
	t.check(unknown.is_empty(), "no leader beyond the transcription: %s" % ", ".join(unknown))

	t.section("leaders: every field against docs/19")
	var cost_total := 0
	for id: StringName in EXPECTED:
		var leader: LeaderData = leaders.get(id)
		if leader == null:
			continue
		var want: Array = EXPECTED[id]
		t.check(leader.deck == LeaderData.Deck.STANDARD, "%s is a Standard leader" % id)
		t.check(not leader.cost_by_age, "%s has a printed cost, not A" % id)
		t.check(leader.cost == want[0], "%s costs %d, found %d" % [id, want[0], leader.cost])
		t.check(leader.title.to_lower() == String(id), "%s is titled %s" % [id, leader.title])
		var got := _render_all(leader.effects)
		t.check(got == want[1], "%s: expected '%s', found '%s'" % [id, want[1], got])
		for effect in leader.effects:
			t.check(effect.description != "", "%s has a description on every effect" % id)
		cost_total += leader.cost
	# The 34 printed costs summed, from the docs/19 table: a second, independent
	# way for a mistyped cost in EXPECTED itself to show.
	t.check(cost_total == 107, "the Standard costs sum to 107, found %d" % cost_total)

	t.section("leaders: art (LD3)")
	# The same bar as the Age cards since E6: every face exists, is the card's
	# own file, is 300x465, and no two leaders share one.
	var no_art: Array[String] = []
	var wrong: Array[String] = []
	var owner := {}
	var shared: Array[String] = []
	for id: StringName in leaders:
		var leader: LeaderData = leaders[id]
		if leader.art == null:
			no_art.append(String(id))
			continue
		var path := leader.art.resource_path
		if Vector2i(leader.art.get_size()) != Vector2i(300, 465) \
				or path != "res://Assets/Cards/Leaders/%s.jpg" % leader.title.to_upper():
			wrong.append("%s %s %s" % [id, path, leader.art.get_size()])
		if owner.has(path):
			shared.append("%s and %s" % [owner[path], id])
		owner[path] = id
	t.check(no_art.is_empty(), "every leader has art: missing %s" % ", ".join(no_art))
	t.check(wrong.is_empty(), "every face is its own 300x465 file: %s" % ", ".join(wrong))
	t.check(shared.is_empty(), "no two leaders share a face: %s" % ", ".join(shared))

	t.section("leaders: printed cost by age")
	var by_age := LeaderData.new()
	by_age.cost_by_age = true
	by_age.cost = 9
	t.check(by_age.printed_cost(1) == 1 and by_age.printed_cost(2) == 2 and by_age.printed_cost(3) == 3,
		"an A leader costs the age")
	t.check((leaders.get(&"pericles") as LeaderData).printed_cost(3) == 6, "a printed cost ignores the age")

	t.section("leaders: Roma and Abu Simbel")
	for id: StringName in EXPECTED_WONDERS:
		var path := "%s/%s.tres" % [WONDERS_DIR, id]
		var wonder: WonderData = load(path) if ResourceLoader.exists(path) else null
		t.check(wonder != null, "%s exists" % id)
		if wonder == null:
			continue
		var want: Array = EXPECTED_WONDERS[id]
		t.check(wonder.art != null, "%s has art" % id)
		t.check(wonder.produces_resource == want[0], "%s produces a resource: %s" % [id, want[0]])
		if want[0]:
			t.check(wonder.starting_resource == want[1], "%s produces Papyrus" % id)
		t.check(_render_all(wonder.board_effects) == want[2],
			"%s board: expected '%s', found '%s'" % [id, want[2], _render_all(wonder.board_effects)])
		t.check(wonder.stages.size() == want[3].size(),
			"%s has %d stages, found %d" % [id, want[3].size(), wonder.stages.size()])
		for i in mini(wonder.stages.size(), want[3].size()):
			var cost := _render_cost(wonder.stages[i].cost)
			t.check(cost == want[3][i], "%s stage %d costs %s, found %s" % [id, i + 1, want[3][i], cost])
			var effects := _render_all(wonder.stages[i].effects)
			t.check(effects == want[4][i],
				"%s stage %d: expected '%s', found '%s'" % [id, i + 1, want[4][i], effects])


func _load_leaders() -> Dictionary:
	var leaders := {}
	for file in ResourceLoader.list_directory(LEADERS_DIR):
		if file.ends_with(".tres"):
			var leader: LeaderData = load("%s/%s" % [LEADERS_DIR, file])
			if leader != null:
				leaders[leader.id] = leader
	return leaders


func _render_all(effects: Array[CardEffect]) -> String:
	var parts: Array[String] = []
	for effect in effects:
		parts.append(_render(effect))
	return "; ".join(parts)


## One effect as a short string holding every field the transcription gives.
func _render(e) -> String:
	if e is VictoryPointEffect:
		return "points %d" % e.points
	if e is CoinEffect:
		return "coins %d" % e.coins
	if e is ShieldEffect:
		return "shields %d" % e.shields
	if e is ScienceEffect:
		return "science %s%s" % [SYMBOL_NAMES[e.symbol], " wild" if e.wildcard else ""]
	if e is PerCardScoreEffect:
		var colours: Array[String] = []
		for c in e.colors:
			colours.append(COLOUR_NAMES[c])
		return "per_card %s %s %d%s" % [_scope(e.scope), "+".join(colours), e.points_per_card,
			"" if e.coins_per_card == 0 else " coins %d" % e.coins_per_card]
	if e is PerWonderStageScoreEffect:
		return "per_stage %s %d%s" % [_scope(e.scope), e.points_per_stage,
			"" if e.coins_per_stage == 0 else " coins %d" % e.coins_per_stage]
	if e is FreeBuildEffect:
		return "dig" if e.source == FreeBuildEffect.Source.DISCARD_PILE and e.uses == 1 and not e.once_per_age \
			else "free_build?"
	if e is ResourceDiscountEffect:
		var what: String = "wonder" if e.target == ResourceDiscountEffect.Target.WONDER_STAGES else COLOUR_NAMES[e.color]
		return "discount %s %d" % [what, e.amount]
	if e is FreeColourEffect:
		return "free_colour %s" % COLOUR_NAMES[e.color]
	if e is LeaderCostEffect:
		if e.is_free:
			return "leader_cost free" if e.own_discount == 0 and e.neighbour_discount == 0 else "leader_cost free?"
		return "leader_cost own %d, neighbours %d" % [e.own_discount, e.neighbour_discount]
	if e is BankResourceEffect:
		return "bank_resource %dx%d" % [e.price, e.uses_per_turn]
	if e is CoinTriggerEffect:
		match e.trigger:
			CoinTriggerEffect.Trigger.BUILD_COLOUR:
				return "coin_trigger %s %d" % [COLOUR_NAMES[e.color], e.coins]
			CoinTriggerEffect.Trigger.CHAIN_BUILD:
				return "coin_trigger chain %d" % e.coins
			_:
				return "coin_trigger victory %d" % e.coins
	if e is PerVictoryTokenScoreEffect:
		return "per_victory_token %d" % e.points_per_token
	if e is ScienceSetBonusEffect:
		return "science_set %d" % e.points_per_set
	if e is CoinsScoreEffect:
		return "coins_score %d/%d" % [e.points_per_step, e.coins_per_step]
	if e is ColourSetScoreEffect:
		var colours: Array[String] = []
		for c in e.colors:
			colours.append(COLOUR_NAMES[c])
		return "colour_set %s %d" % ["+".join(colours), e.points_per_set]
	if e is DrawLeadersEffect:
		return "draw_leaders %d" % e.count
	if e is ExtraRecruitEffect:
		return "extra_recruit"
	if e is KeepLeadersEffect:
		return "keep_leaders"
	if e is BuryLeaderEffect:
		return "bury x%d or %d" % [e.cost_multiplier, e.points_for_age_cost]
	return "unknown %s" % e.get_script().get_global_name()


func _scope(scope: Enums.Scope) -> String:
	return ["self", "neighbours", "self+neighbours"][scope]


## Resources sorted by type, a count after any repeated one: "stone2+glass".
func _render_cost(cost: CostData) -> String:
	var counts := {}
	for amount in cost.resources:
		counts[amount.type] = int(counts.get(amount.type, 0)) + amount.amount
	var parts: Array[String] = []
	for type in range(RESOURCE_NAMES.size()):
		if counts.has(type):
			parts.append(RESOURCE_NAMES[type] + ("" if counts[type] == 1 else str(counts[type])))
	if cost.coins > 0:
		parts.append("%dcoin" % cost.coins)
	return "+".join(parts)
