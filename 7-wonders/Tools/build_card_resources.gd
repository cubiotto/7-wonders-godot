extends SceneTree

## Generates Data/Cards/*.tres and Data/Wonders/*.tres from the authoring JSON
## in Data/source/. Run headless:
##
##   godot --headless --path <project> --script res://Tools/build_card_resources.gd
##
## The JSON is the 2nd edition (2020). It began as a 1st edition dataset
## (docs/08) and was rewritten in migration session E2 from the E1
## transcription in docs/12: costs, player counts, chains, names, and every
## card and wonder stage that changed. Edit the JSON, never the `.tres`.
##
## Regular cards (brown, grey, green, red, blue) have perfectly uniform effect
## text and are parsed. Yellow and purple are irregular English, so their
## effects are written out by hand below — 23 cards, and a mis-parsed guild is
## the kind of bug that only shows up in final scoring. Same split for wonder
## stages: plain "Grants N VP." is parsed, everything else is explicit.

const CARDS_JSON := "res://Data/source/base_cards.json"
const WONDERS_JSON := "res://Data/source/base_wonders.json"
const CARDS_OUT := "res://Data/Cards"
const WONDERS_OUT := "res://Data/Wonders"

const RESOURCE_BY_NAME := {
	"brick": Enums.ResourceType.CLAY,   # the dataset's name for Clay
	"clay": Enums.ResourceType.CLAY,
	"ore": Enums.ResourceType.ORE,
	"stone": Enums.ResourceType.STONE,
	"wood": Enums.ResourceType.WOOD,
	"glass": Enums.ResourceType.GLASS,
	"papyrus": Enums.ResourceType.PAPYRUS,
	"textile": Enums.ResourceType.TEXTILE,
}

const COLOR_BY_NAME := {
	"brown": Enums.CardColor.BROWN,
	"grey": Enums.CardColor.GREY,
	"gray": Enums.CardColor.GREY,
	"blue": Enums.CardColor.BLUE,
	"yellow": Enums.CardColor.YELLOW,
	"red": Enums.CardColor.RED,
	"green": Enums.CardColor.GREEN,
	"purple": Enums.CardColor.PURPLE,
}

const SYMBOL_BY_NAME := {
	"tablet": Enums.ScienceSymbol.TABLET,
	"compass": Enums.ScienceSymbol.COMPASS,
	"cog": Enums.ScienceSymbol.GEAR,
}

## Effect sentences the source dataset gets wrong, replaced before parsing.
##
## Deliberate divergences, each verified against the printed card face in
## `Assets/`. Correcting the text rather than the parsed result means the
## card's `description` ends up right too, so nothing downstream displays a
## number the card does not have.
const SOURCE_EFFECT_CORRECTIONS := {
	# Still a gear in the 2nd edition (its List of cards and chains).
	# The Laboratory's card face shows a COG. The dataset says "Grants 1
	# tablet." Three things agree it is wrong: the art, the science chain
	# (Workshop cog -> Laboratory -> Observatory cog, and 7 Wonders chains
	# science cards of the same symbol), and the totals — as supplied the
	# game holds 5 tablets, 4 compasses and 3 cogs instead of the 4/4/4 the
	# base game ships. Backlog O11.
	&"laboratory": "Grants 1 cog.",
}

## What the player reads, replacing the source sentence after every effect is
## built. Display only: it runs after parsing, so it cannot change what a card
## does — that is `SOURCE_EFFECT_CORRECTIONS`' job. Keyed by the source
## sentence, because many cards share one. Worded from the rulebook's own card
## descriptions (pp. 11–12), with the project's names: Clay not brick, grey not
## gray, Gear not cog, and resources capitalised as `CardView.cost_text()` does.
## Sentences not listed here are already right and are kept as supplied.
const DISPLAY_TEXT := {
	# Production.
	"Produces 1 brick.": "Produces 1 Clay.",
	"Produces 1 ore.": "Produces 1 Ore.",
	"Produces 1 stone.": "Produces 1 Stone.",
	"Produces 1 wood.": "Produces 1 Wood.",
	"Produces 1 glass.": "Produces 1 Glass.",
	"Produces 1 papyrus.": "Produces 1 Papyrus.",
	"Produces 1 textile.": "Produces 1 Textile.",
	"Produces 1 brick or 1 ore.": "Produces 1 Clay or 1 Ore each turn, not both.",
	"Produces 1 stone or 1 brick.": "Produces 1 Stone or 1 Clay each turn, not both.",
	"Produces 1 stone or 1 ore.": "Produces 1 Stone or 1 Ore each turn, not both.",
	"Produces 1 stone or 1 wood.": "Produces 1 Stone or 1 Wood each turn, not both.",
	"Produces 1 wood or 1 brick.": "Produces 1 Wood or 1 Clay each turn, not both.",
	"Produces 1 wood or 1 ore.": "Produces 1 Wood or 1 Ore each turn, not both.",
	"Produces 2 bricks.": "Produces 2 Clay.",
	"Produces 2 ores.": "Produces 2 Ore.",
	"Produces 2 stones.": "Produces 2 Stone.",
	"Produces 2 woods.": "Produces 2 Wood.",
	"Produces 1 raw material.": "Produces 1 Clay, Ore, Stone or Wood each turn, your choice. Neighbours cannot buy it.",
	"Grants 1 Raw Resource per turn.": "Produces 1 Clay, Ore, Stone or Wood each turn, your choice. Neighbours cannot buy it.",
	"The player gains a resource of their choice from the 4 Raw material types (Stone, Clay, Wood, Ore) every turn.": "Produces 1 Clay, Ore, Stone or Wood each turn, your choice. Neighbours cannot buy it.",
	"Produces 1 manufactured good.": "Produces 1 Glass, Papyrus or Textile each turn, your choice. Neighbours cannot buy it.",
	"Grants 1 Manufactured Good per turn.": "Produces 1 Glass, Papyrus or Textile each turn, your choice. Neighbours cannot buy it.",
	# Science.
	"Grants 1 tablet.": "Grants 1 Tablet.",
	"Grants 1 compass.": "Grants 1 Compass.",
	"Grants 1 cog.": "Grants 1 Gear.",
	"Grants 1 compass or tablet or cog.": "Grants 1 science symbol of your choice — Tablet, Compass or Gear — chosen at the end of the game.",
	"At the end of the game, the player gains an extra scientific symbol of their choice.": "Grants 1 science symbol of your choice — Tablet, Compass or Gear — chosen at the end of the game.",
	# Military.
	"The player adds 2 Shields to their total in each conflict resolution.": "Grants 2 military shields.",
	"Grants 1 Military shield, 3 VP and 3 coins (once).": "Grants 1 military shield, 3 VP, and 3 coins once.",
	"Grants 1 Military shield, 4 VP and 4 coins (once).": "Grants 1 military shield, 4 VP, and 4 coins once.",
	# Commerce.
	"Reduces raw materials costs by 1 from the city on the left.": "Buy raw materials from your left neighbour for 1 coin instead of 2.",
	"Reduces raw materials costs by 1 from the city on the right.": "Buy raw materials from your right neighbour for 1 coin instead of 2.",
	"Reduces manufactured goods cost by 1 from both neighboring cities.": "Buy manufactured goods from either neighbour for 1 coin instead of 2.",
	"Grants 1 coin per Brown card owned by you and neighboring cities.": "When built, grants 1 coin per brown card in your city and your two neighbours'.",
	"Grants 2 coins per grey card by you and neighboring cities.": "When built, grants 2 coins per grey card in your city and your two neighbours'.",
	"Grants 1 coin and 1 VP per Brown card you own.": "When built, grants 1 coin per brown card in your city. At the end of the game, 1 VP per brown card.",
	"Grants 1 coin and 1 VP per Yellow card you own.": "When built, grants 1 coin per yellow card in your city, this one included. At the end of the game, 1 VP per yellow card.",
	"Grants 2 coins and 2 VP per grey card you own.": "When built, grants 2 coins per grey card in your city. At the end of the game, 2 VP per grey card.",
	"Grants 3 coins and 1 VP per built Wonders.": "When built, grants 3 coins per wonder stage you have built. At the end of the game, 1 VP per wonder stage.",
	"The player takes 9 coins from the bank once.": "Grants 9 coins once.",
	# Guilds.
	"Grants 1 VP per Brown card of neighboring cities.": "Grants 1 VP per brown card in your two neighbours' cities.",
	"Grants 2 VP per grey card of neighboring cities.": "Grants 2 VP per grey card in your two neighbours' cities.",
	"Grants 1 VP per Yellow card of neighboring cities.": "Grants 1 VP per yellow card in your two neighbours' cities.",
	"Grants 1 VP per Green card of neighboring cities.": "Grants 1 VP per green card in your two neighbours' cities.",
	"Grants 1 VP per Red card of neighboring cities.": "Grants 1 VP per red card in your two neighbours' cities.",
	"Grants 1 VP per Blue card of neighboring cities.": "Grants 1 VP per blue card in your two neighbours' cities.",
	"Grants 1 VP per brown, gray and purple card.": "Grants 1 VP per brown, grey and purple card in your city, this one included.",
	"Grants 1 VP per build Wonder by you and neighboring cities.": "Grants 1 VP per wonder stage built by you and your two neighbours.",
	# Wonder abilities.
	"Play must play the last card of each age.": "You may play the seventh card of each age instead of discarding it, as an extra turn after everyone's sixth: build it, use it for a wonder stage, or sell it for 3 coins.",
	"Player may choose one discarded card and play it for free now.": "At the end of this turn, build one card of your choice from the discard pile for free.",
	"Grants 1 VP and player may choose one discarded card and play it for free now.": "Grants 1 VP. At the end of this turn, build one card of your choice from the discard pile for free.",
	"Grants 2 VP and player may choose one discarded card and play it for free now.": "Grants 2 VP. At the end of this turn, build one card of your choice from the discard pile for free.",
}

## Words the source uses that the player must never read. A description still
## holding one after `DISPLAY_TEXT` is a sentence it missed.
const DISPLAY_BANNED_WORDS: PackedStringArray = ["brick", "gray", "cog", "neighboring", "Play must"]

var _errors: Array[String] = []
var _title_to_id: Dictionary = {}
var _display_texts_used: Dictionary = {}


func _initialize() -> void:
	var cards: Array = _load_json(CARDS_JSON)
	var wonders: Array = _load_json(WONDERS_JSON)
	if cards.is_empty() or wonders.is_empty():
		_finish()
		return

	for entry in cards:
		var title: String = entry["title"]
		if _title_to_id.has(title):
			_title_to_id[title] = "" # ambiguous across ages, resolve explicitly
		else:
			_title_to_id[title] = entry["id"]

	var built_cards := _build_cards(cards)
	var built_wonders := _build_wonders(wonders)
	for source: String in DISPLAY_TEXT:
		if not _display_texts_used.has(source):
			_errors.append("DISPLAY_TEXT never matched: %s" % source)

	print("")
	print("cards written:   %d / %d" % [built_cards, cards.size()])
	print("wonders written: %d / %d" % [built_wonders, wonders.size()])
	_finish()


func _finish() -> void:
	if _errors.is_empty():
		print("no errors")
	else:
		print("")
		print("ERRORS (%d):" % _errors.size())
		for e in _errors:
			print("  " + e)
	quit(0 if _errors.is_empty() else 1)


func _load_json(path: String) -> Array:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_errors.append("cannot open %s" % path)
		return []
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Array:
		_errors.append("%s is not a JSON array" % path)
		return []
	return parsed


# --- cards ------------------------------------------------------------------

func _build_cards(entries: Array) -> int:
	for age in [1, 2, 3]:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("%s/age%d" % [CARDS_OUT, age]))

	var written := 0
	for entry in entries:
		var card := CardData.new()
		card.id = StringName(entry["id"])
		card.title = entry["title"]
		card.age = int(entry["age"])
		card.color = COLOR_BY_NAME.get(entry["color"], Enums.CardColor.BROWN)
		card.cost = _parse_cost(entry["cost"], card.id)
		card.copies_at_player_counts = _parse_players(entry["players"])
		card.chain_from = _resolve_chain(entry["chain_from"])
		card.chains_to = _resolve_chain(entry["chain_to"])
		card.effects = _card_effects(card, entry["effect"])
		_apply_display_text(card.effects, card.id)

		var art_path: String = entry["art"]
		if ResourceLoader.exists(art_path):
			card.art = load(art_path)
		else:
			_errors.append("%s: missing art %s" % [card.id, art_path])

		var out := "%s/age%d/%s.tres" % [CARDS_OUT, card.age, card.id]
		var err := ResourceSaver.save(card, out)
		if err != OK:
			_errors.append("%s: save failed (%d)" % [card.id, err])
		else:
			written += 1
	return written


func _parse_cost(tokens: Array, id: StringName) -> CostData:
	var cost := CostData.new()
	var counts: Dictionary = {}
	for raw in tokens:
		var token := String(raw)
		if token == "free":
			continue
		if token.ends_with("coin"):
			cost.coins = int(token.trim_suffix("coin"))
			continue
		if RESOURCE_BY_NAME.has(token):
			var type: int = RESOURCE_BY_NAME[token]
			counts[type] = int(counts.get(type, 0)) + 1
			continue
		_errors.append("%s: unknown cost token '%s'" % [id, token])

	var resources: Array[ResourceAmount] = []
	for type: int in counts:
		resources.append(ResourceAmount.new(type, counts[type]))
	cost.resources = resources
	return cost


## "3+" means one copy enters the deck from 3 players on.
func _parse_players(tokens: Array) -> Array[int]:
	var thresholds: Array[int] = []
	for raw in tokens:
		thresholds.append(int(String(raw).trim_suffix("+")))
	thresholds.sort()
	return thresholds


## A chain field may name several cards ("Lodge, Arena") — a card can unlock
## more than one later structure.
func _resolve_chain(field: String) -> Array[StringName]:
	var ids: Array[StringName] = []
	if field.is_empty():
		return ids
	for raw in field.split(",", false):
		var name := raw.strip_edges()
		if name.is_empty():
			continue
		# Forum chains from EITHER Trading Post; the dataset collapses both into
		# one generic name, so expand it back out here.
		if name == "Trading Post":
			ids.append(&"east_trading_post")
			ids.append(&"west_trading_post")
			continue
		var resolved: String = _title_to_id.get(name, "")
		if resolved.is_empty():
			_errors.append("unresolved chain name '%s'" % name)
		else:
			ids.append(StringName(resolved))
	return ids


## Replaces each built effect's description with its `DISPLAY_TEXT` wording.
## Touches `description` and nothing else.
func _apply_display_text(effects: Array[CardEffect], id: StringName) -> void:
	for effect in effects:
		if DISPLAY_TEXT.has(effect.description):
			_display_texts_used[effect.description] = true
			effect.description = DISPLAY_TEXT[effect.description]
		for word in DISPLAY_BANNED_WORDS:
			if effect.description.contains(word):
				_errors.append("%s: description still says \"%s\": %s" % [id, word, effect.description])


func _card_effects(card: CardData, text: String) -> Array[CardEffect]:
	var effect_text: String = SOURCE_EFFECT_CORRECTIONS.get(card.id, text)
	match card.color:
		Enums.CardColor.YELLOW, Enums.CardColor.PURPLE:
			return _explicit_card_effects(card, effect_text)
		_:
			return _parse_regular_effect(card, effect_text)


## Resource name from an effect sentence. The text pluralises ("2 stones"), but
## "glass" and "papyrus" already end in s, so try the whole word first and only
## then strip a trailing plural. Returns -1 when the word is not a resource.
func _resource_from_word(word: String) -> int:
	if RESOURCE_BY_NAME.has(word):
		return RESOURCE_BY_NAME[word]
	if word.ends_with("s"):
		var singular := word.substr(0, word.length() - 1)
		if RESOURCE_BY_NAME.has(singular):
			return RESOURCE_BY_NAME[singular]
	return -1


## Brown, grey, green, red and blue use four fixed sentence shapes.
func _parse_regular_effect(card: CardData, text: String) -> Array[CardEffect]:
	var effects: Array[CardEffect] = []
	var lower := text.to_lower()

	var produces := RegEx.create_from_string(r"^produces (\d+) (\w+)\.$")
	var produces_choice := RegEx.create_from_string(r"^produces 1 (\w+) or 1 (\w+)\.$")
	var shields := RegEx.create_from_string(r"^grants (\d+) military shields?\.$")
	var symbol := RegEx.create_from_string(r"^grants 1 (tablet|compass|cog)\.$")
	var points := RegEx.create_from_string(r"^grants (\d+) vp at the end of the game\.$")

	var m := produces_choice.search(lower)
	if m:
		var effect := ProduceEffect.new()
		effect.mode = ProduceEffect.Mode.CHOICE
		effect.description = text
		var list: Array[ResourceAmount] = []
		list.append(ResourceAmount.new(_resource_from_word(m.get_string(1)), 1))
		list.append(ResourceAmount.new(_resource_from_word(m.get_string(2)), 1))
		effect.resources = list
		effects.append(effect)
		return effects

	m = produces.search(lower)
	if m and _resource_from_word(m.get_string(2)) >= 0:
		var effect := ProduceEffect.new()
		effect.mode = ProduceEffect.Mode.FIXED
		effect.description = text
		var list: Array[ResourceAmount] = []
		list.append(ResourceAmount.new(_resource_from_word(m.get_string(2)), int(m.get_string(1))))
		effect.resources = list
		effects.append(effect)
		return effects

	m = shields.search(lower)
	if m:
		var effect := ShieldEffect.new()
		effect.shields = int(m.get_string(1))
		effect.description = text
		effects.append(effect)
		return effects

	m = symbol.search(lower)
	if m:
		var effect := ScienceEffect.new()
		effect.symbol = SYMBOL_BY_NAME[m.get_string(1)]
		effect.description = text
		effects.append(effect)
		return effects

	m = points.search(lower)
	if m:
		var effect := VictoryPointEffect.new()
		effect.points = int(m.get_string(1))
		effect.description = text
		effects.append(effect)
		return effects

	_errors.append("%s: unparsed effect '%s'" % [card.id, text])
	return effects


## Yellow and purple, written out rather than parsed. Cross-checked against
## docs/04-game-rules-reference.md and the CloudNineMeeple icon reference.
func _explicit_card_effects(card: CardData, text: String) -> Array[CardEffect]:
	var effects: Array[CardEffect] = []
	match String(card.id):
		"tavern":
			effects.append(_coins(5, text))
		"east_trading_post":
			effects.append(_discount(TradeDiscountEffect.Family.RAW_MATERIALS, false, true, text))
		"west_trading_post":
			effects.append(_discount(TradeDiscountEffect.Family.RAW_MATERIALS, true, false, text))
		"marketplace":
			effects.append(_discount(TradeDiscountEffect.Family.MANUFACTURED_GOODS, true, true, text))
		"caravansary":
			effects.append(_produce_family(Enums.RAW_MATERIALS, text))
		"forum":
			effects.append(_produce_family(Enums.MANUFACTURED_GOODS, text))
		"vineyard":
			effects.append(_per_card([Enums.CardColor.BROWN], Enums.Scope.SELF_AND_NEIGHBOURS, 1, 0, text))
		"bazar":
			effects.append(_per_card([Enums.CardColor.GREY], Enums.Scope.SELF_AND_NEIGHBOURS, 2, 0, text))
		"haven":
			effects.append(_per_card([Enums.CardColor.BROWN], Enums.Scope.SELF, 1, 1, text))
		"lighthouse":
			effects.append(_per_card([Enums.CardColor.YELLOW], Enums.Scope.SELF, 1, 1, text))
		"chamber_of_commerce":
			effects.append(_per_card([Enums.CardColor.GREY], Enums.Scope.SELF, 2, 2, text))
		"ludus":
			effects.append(_per_card([Enums.CardColor.RED], Enums.Scope.SELF, 3, 1, text))
		"arena":
			effects.append(_per_stage(Enums.Scope.SELF, 3, 1, text))
		"workers_guild":
			effects.append(_per_card([Enums.CardColor.BROWN], Enums.Scope.NEIGHBOURS, 0, 1, text))
		"craftsmens_guild":
			# 2 VP, not 1 — a deliberate divergence from the source dataset,
			# which says 1. The 1st edition's guild appendix reads "2 Craftmans
			# Guild: 2 victory points for each gray card present in the
			# neighboring cities" (7-wonders-rule.pdf, Guilds), and the 2nd
			# edition's List of cards and chains prints 2 as well. It is the only
			# guild with an asymmetric value, because grey cards are scarce.
			# The source's own effect text is overridden with it, so nothing
			# downstream displays the wrong number. Backlog O9.
			effects.append(_per_card([Enums.CardColor.GREY], Enums.Scope.NEIGHBOURS, 0, 2,
				"Grants 2 VP per grey card of neighboring cities."))
		"magistrates_guild":
			effects.append(_per_card([Enums.CardColor.BLUE], Enums.Scope.NEIGHBOURS, 0, 1, text))
		"philosophers_guild":
			effects.append(_per_card([Enums.CardColor.GREEN], Enums.Scope.NEIGHBOURS, 0, 1, text))
		"spies_guild":
			effects.append(_per_card([Enums.CardColor.RED], Enums.Scope.NEIGHBOURS, 0, 1, text))
		"traders_guild":
			effects.append(_per_card([Enums.CardColor.YELLOW], Enums.Scope.NEIGHBOURS, 0, 1, text))
		"shipowners_guild":
			effects.append(_per_card(
				[Enums.CardColor.BROWN, Enums.CardColor.GREY, Enums.CardColor.PURPLE],
				Enums.Scope.SELF, 0, 1, text))
		"builders_guild":
			effects.append(_per_stage(Enums.Scope.SELF_AND_NEIGHBOURS, 0, 1, text))
		"decorators_guild":
			var effect := CompleteWonderScoreEffect.new()
			effect.points = 7
			effect.description = text
			effects.append(effect)
		"scientists_guild":
			var effect := ScienceEffect.new()
			effect.wildcard = true
			effect.description = text
			effects.append(effect)
		_:
			_errors.append("%s: no explicit effect defined ('%s')" % [card.id, text])
	return effects


# --- effect helpers ---------------------------------------------------------

func _coins(amount: int, text: String) -> CoinEffect:
	var effect := CoinEffect.new()
	effect.coins = amount
	effect.description = text
	return effect


func _discount(family: int, left: bool, right: bool, text: String) -> TradeDiscountEffect:
	var effect := TradeDiscountEffect.new()
	effect.family = family
	effect.affects_left = left
	effect.affects_right = right
	effect.discounted_price = 1
	effect.description = text
	return effect


## Yellow-card and wonder production is reserved to its owner: neighbours
## cannot buy it.
func _produce_family(family: Array, text: String) -> ProduceEffect:
	var effect := ProduceEffect.new()
	effect.mode = ProduceEffect.Mode.CHOICE
	effect.sellable = false
	effect.description = text
	var list: Array[ResourceAmount] = []
	for type: int in family:
		list.append(ResourceAmount.new(type, 1))
	effect.resources = list
	return effect


func _per_card(colors: Array, scope: int, coins: int, points: int, text: String) -> PerCardScoreEffect:
	var effect := PerCardScoreEffect.new()
	var typed: Array[Enums.CardColor] = []
	for c: int in colors:
		typed.append(c)
	effect.colors = typed
	effect.scope = scope
	effect.coins_per_card = coins
	effect.points_per_card = points
	effect.description = text
	return effect


func _per_stage(scope: int, coins: int, points: int, text: String) -> PerWonderStageScoreEffect:
	var effect := PerWonderStageScoreEffect.new()
	effect.scope = scope
	effect.coins_per_stage = coins
	effect.points_per_stage = points
	effect.description = text
	return effect


# --- wonders ----------------------------------------------------------------

func _build_wonders(entries: Array) -> int:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(WONDERS_OUT))
	var written := 0
	for entry in entries:
		var wonder := WonderData.new()
		wonder.id = StringName(entry["id"])
		wonder.asset_name = entry["asset_name"]
		wonder.city_name = entry["city_name"]
		wonder.side = Enums.WonderSide.A if entry["side"] == "A" else Enums.WonderSide.B
		wonder.starting_resource = RESOURCE_BY_NAME.get(entry["resource"], Enums.ResourceType.CLAY)

		var art_path: String = entry["art"]
		if ResourceLoader.exists(art_path):
			wonder.art = load(art_path)
		else:
			_errors.append("%s: missing art %s" % [wonder.id, art_path])

		var stages: Array[WonderStage] = []
		var index := 0
		for raw_stage in entry["stages"]:
			var stage := WonderStage.new()
			stage.cost = _parse_cost(raw_stage["price"], wonder.id)
			stage.effects = _wonder_stage_effects(wonder.id, index, raw_stage["effect"])
			_apply_display_text(stage.effects, wonder.id)
			stages.append(stage)
			index += 1
		wonder.stages = stages

		var err := ResourceSaver.save(wonder, "%s/%s.tres" % [WONDERS_OUT, wonder.id])
		if err != OK:
			_errors.append("%s: save failed (%d)" % [wonder.id, err])
		else:
			written += 1
	return written


func _wonder_stage_effects(id: StringName, index: int, text: String) -> Array[CardEffect]:
	var effects: Array[CardEffect] = []
	var key := "%s:%d" % [id, index]

	# Plain victory-point stages are uniform enough to parse.
	var points := RegEx.create_from_string(r"^Grants (\d+) VP\.$")
	var m := points.search(text)
	if m:
		var effect := VictoryPointEffect.new()
		effect.points = int(m.get_string(1))
		effect.description = text
		effects.append(effect)
		return effects

	match key:
		"alexandria_a:1", "alexandria_b:0":
			effects.append(_produce_family(Enums.RAW_MATERIALS, text))
		"alexandria_b:1":
			effects.append(_produce_family(Enums.MANUFACTURED_GOODS, text))
		"babylon_a:1", "babylon_b:1":
			var science := ScienceEffect.new()
			science.wildcard = true
			science.description = text
			effects.append(science)
		"babylon_b:0":
			var seventh := PlaySeventhCardEffect.new()
			seventh.description = text
			effects.append(seventh)
		"ephesos_a:1":
			effects.append(_coins(9, text))
		"ephesos_b:0":
			effects.append(_points(2, text))
			effects.append(_coins(4, text))
		"ephesos_b:1":
			effects.append(_points(3, text))
			effects.append(_coins(4, text))
		"ephesos_b:2":
			effects.append(_points(5, text))
			effects.append(_coins(4, text))
		"halikarnassos_a:1", "halikarnassos_b:2":
			effects.append(_free_build(FreeBuildEffect.Source.DISCARD_PILE, false, text))
		"halikarnassos_b:0":
			effects.append(_points(2, text))
			effects.append(_free_build(FreeBuildEffect.Source.DISCARD_PILE, false, text))
		"halikarnassos_b:1":
			effects.append(_points(1, text))
			effects.append(_free_build(FreeBuildEffect.Source.DISCARD_PILE, false, text))
		"olympia_a:1":
			var waiver := FirstOfColourFreeEffect.new()
			waiver.description = text
			effects.append(waiver)
		"olympia_b:0":
			effects.append(_points(2, text))
			effects.append(_age_turn_free(AgeTurnFreeBuildEffect.Turn.FIRST, text))
		"olympia_b:1":
			effects.append(_points(3, text))
			effects.append(_age_turn_free(AgeTurnFreeBuildEffect.Turn.LAST, text))
		"rhodos_a:1":
			var shield := ShieldEffect.new()
			shield.shields = 2
			shield.description = text
			effects.append(shield)
		"rhodos_b:0":
			effects.append(_shield(1, text))
			effects.append(_points(3, text))
			effects.append(_coins(3, text))
		"rhodos_b:1":
			effects.append(_shield(1, text))
			effects.append(_points(4, text))
			effects.append(_coins(4, text))
		_:
			_errors.append("wonder %s stage %d: unhandled effect '%s'" % [id, index, text])
	return effects


func _points(amount: int, text: String) -> VictoryPointEffect:
	var effect := VictoryPointEffect.new()
	effect.points = amount
	effect.description = text
	return effect


func _shield(amount: int, text: String) -> ShieldEffect:
	var effect := ShieldEffect.new()
	effect.shields = amount
	effect.description = text
	return effect


func _age_turn_free(turn: int, text: String) -> AgeTurnFreeBuildEffect:
	var effect := AgeTurnFreeBuildEffect.new()
	effect.turn = turn
	effect.description = text
	return effect


func _free_build(source: int, once_per_age: bool, text: String) -> FreeBuildEffect:
	var effect := FreeBuildEffect.new()
	effect.source = source
	effect.once_per_age = once_per_age
	effect.uses = 1
	effect.description = text
	return effect
