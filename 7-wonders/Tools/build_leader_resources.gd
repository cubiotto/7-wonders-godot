extends SceneTree

## Generates Data/Leaders/*.tres and the Leaders expansion's wonders
## (Data/Wonders/roma_*.tres, abusimbel_*.tres) from Data/source/leaders.json.
## Run headless:
##
##   godot --headless --path <project> --script res://Tools/build_leader_resources.gd
##
## The base game's generator, build_card_resources.gd, parses English effect
## sentences. Leaders are written as explicit effect records instead: every
## leader's effect is one of a few kinds, transcribed from its card face in LD1
## (docs/19), and a record cannot be mis-parsed. Edit the JSON, never the .tres.
##
## Each leader's face is a 300x465 JPEG in Assets/Cards/Leaders/, cut from the
## mod's sheet in LD3 (Assets/Cards/Leaders/README.txt).

const Base := preload("res://Tools/build_card_resources.gd")

const SOURCE_JSON := "res://Data/source/leaders.json"
const LEADERS_OUT := "res://Data/Leaders"
const WONDERS_OUT := "res://Data/Wonders"

const SYMBOL_BY_NAME := {
	"tablet": Enums.ScienceSymbol.TABLET,
	"compass": Enums.ScienceSymbol.COMPASS,
	"gear": Enums.ScienceSymbol.GEAR,
}

const TRIGGER_BY_NAME := {
	"colour": CoinTriggerEffect.Trigger.BUILD_COLOUR,
	"chain": CoinTriggerEffect.Trigger.CHAIN_BUILD,
	"victory": CoinTriggerEffect.Trigger.VICTORY_TOKEN,
}

var _errors: Array[String] = []


func _initialize() -> void:
	var file := FileAccess.open(SOURCE_JSON, FileAccess.READ)
	if file == null:
		_errors.append("cannot open %s" % SOURCE_JSON)
		_finish()
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if not parsed is Dictionary:
		_errors.append("%s is not a JSON object" % SOURCE_JSON)
		_finish()
		return
	var leaders: Array = parsed.get("leaders", [])
	var wonders: Array = parsed.get("wonders", [])
	print("leaders written: %d / %d" % [_build_leaders(leaders), leaders.size()])
	print("wonders written: %d / %d" % [_build_wonders(wonders), wonders.size()])
	_finish()


func _finish() -> void:
	if _errors.is_empty():
		print("no errors")
	else:
		print("ERRORS (%d):" % _errors.size())
		for e in _errors:
			print("  " + e)
	quit(0 if _errors.is_empty() else 1)


# --- leaders ----------------------------------------------------------------

func _build_leaders(entries: Array) -> int:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(LEADERS_OUT))
	var written := 0
	for entry: Dictionary in entries:
		var leader := LeaderData.new()
		leader.id = StringName(entry["id"])
		leader.title = entry["title"]
		leader.deck = LeaderData.Deck.STANDARD
		var art_path: String = entry["art"]
		if ResourceLoader.exists(art_path):
			leader.art = load(art_path)
		else:
			_errors.append("%s: missing art %s" % [leader.id, art_path])
		var cost: Variant = entry["cost"]
		if cost is String and cost == "A":
			leader.cost_by_age = true
		else:
			leader.cost = int(cost)
		leader.effects = _effects(entry["effects"], entry["text"], leader.id)
		if leader.effects.is_empty():
			_errors.append("%s: no effects" % leader.id)
		written += _save(leader, "%s/%s.tres" % [LEADERS_OUT, leader.id], leader.id)
	return written


# --- wonders ----------------------------------------------------------------

func _build_wonders(entries: Array) -> int:
	var written := 0
	for entry: Dictionary in entries:
		var wonder := WonderData.new()
		wonder.id = StringName(entry["id"])
		wonder.asset_name = entry["asset_name"]
		wonder.city_name = entry["city_name"]
		wonder.side = Enums.WonderSide.A if entry["side"] == "A" else Enums.WonderSide.B
		var resource: String = entry["resource"]
		if resource == "none":
			wonder.produces_resource = false
		elif Base.RESOURCE_BY_NAME.has(resource):
			wonder.starting_resource = Base.RESOURCE_BY_NAME[resource]
		else:
			_errors.append("%s: unknown resource '%s'" % [wonder.id, resource])

		var art_path: String = entry["art"]
		if ResourceLoader.exists(art_path):
			wonder.art = load(art_path)
		else:
			_errors.append("%s: missing art %s" % [wonder.id, art_path])

		if entry.has("board"):
			wonder.board_effects = _effects(entry["board"]["effects"], entry["board"]["text"], wonder.id)

		var stages: Array[WonderStage] = []
		for raw_stage: Dictionary in entry["stages"]:
			var stage := WonderStage.new()
			stage.cost = _cost(raw_stage["price"], wonder.id)
			stage.effects = _effects(raw_stage["effects"], raw_stage["text"], wonder.id)
			stages.append(stage)
		wonder.stages = stages
		written += _save(wonder, "%s/%s.tres" % [WONDERS_OUT, wonder.id], wonder.id)
	return written


func _cost(tokens: Array, id: StringName) -> CostData:
	var counts: Dictionary = {}
	for token: String in tokens:
		if not Base.RESOURCE_BY_NAME.has(token):
			_errors.append("%s: unknown cost token '%s'" % [id, token])
			continue
		var type: int = Base.RESOURCE_BY_NAME[token]
		counts[type] = int(counts.get(type, 0)) + 1
	var resources: Array[ResourceAmount] = []
	for type: int in counts:
		resources.append(ResourceAmount.new(type, counts[type]))
	var cost := CostData.new()
	cost.resources = resources
	return cost


# --- effects ----------------------------------------------------------------

## One effect per record. `text` is the player-facing sentence, repeated on
## each effect as the base generator does.
func _effects(records: Array, text: String, id: StringName) -> Array[CardEffect]:
	var effects: Array[CardEffect] = []
	for record: Dictionary in records:
		var effect := _effect(record, id)
		if effect != null:
			effect.description = text
			effects.append(effect)
	return effects


func _effect(r: Dictionary, id: StringName) -> CardEffect:
	match String(r.get("kind", "")):
		"points":
			var e := VictoryPointEffect.new()
			e.points = int(r["amount"])
			return e
		"coins":
			var e := CoinEffect.new()
			e.coins = int(r["amount"])
			return e
		"shields":
			var e := ShieldEffect.new()
			e.shields = int(r["amount"])
			return e
		"science":
			var e := ScienceEffect.new()
			e.symbol = SYMBOL_BY_NAME[r["symbol"]]
			return e
		"per_card":
			var e := PerCardScoreEffect.new()
			e.colors = [_colour(r["color"], id)] as Array[Enums.CardColor]
			e.scope = Enums.Scope.SELF
			e.points_per_card = int(r["points"])
			return e
		"per_stage":
			var e := PerWonderStageScoreEffect.new()
			e.scope = Enums.Scope.SELF
			e.points_per_stage = int(r["points"])
			return e
		"dig":
			var e := FreeBuildEffect.new()
			e.source = FreeBuildEffect.Source.DISCARD_PILE
			return e
		"discount":
			var e := ResourceDiscountEffect.new()
			if r["color"] == "wonder":
				e.target = ResourceDiscountEffect.Target.WONDER_STAGES
			else:
				e.color = _colour(r["color"], id)
			return e
		"free_colour":
			var e := FreeColourEffect.new()
			e.color = _colour(r["color"], id)
			return e
		"leader_cost":
			var e := LeaderCostEffect.new()
			e.is_free = bool(r.get("free", false))
			e.own_discount = int(r.get("own", 0))
			e.neighbour_discount = int(r.get("neighbours", 0))
			return e
		"bank_resource":
			var e := BankResourceEffect.new()
			e.price = int(r["price"])
			return e
		"coin_trigger":
			var e := CoinTriggerEffect.new()
			e.trigger = TRIGGER_BY_NAME[r["on"]]
			if r.has("color"):
				e.color = _colour(r["color"], id)
			e.coins = int(r["coins"])
			return e
		"per_victory_token":
			var e := PerVictoryTokenScoreEffect.new()
			e.points_per_token = int(r["points"])
			return e
		"science_set":
			var e := ScienceSetBonusEffect.new()
			e.points_per_set = int(r["points"])
			return e
		"coins_score":
			var e := CoinsScoreEffect.new()
			e.coins_per_step = int(r["per"])
			e.points_per_step = int(r["points"])
			return e
		"colour_set":
			var e := ColourSetScoreEffect.new()
			var colors: Array[Enums.CardColor] = []
			for name: String in r["colors"]:
				colors.append(_colour(name, id))
			e.colors = colors
			e.points_per_set = int(r["points"])
			return e
		"draw_leaders":
			var e := DrawLeadersEffect.new()
			e.count = int(r["count"])
			return e
		"extra_recruit":
			return ExtraRecruitEffect.new()
		"keep_leaders":
			return KeepLeadersEffect.new()
		"bury":
			return BuryLeaderEffect.new()
	_errors.append("%s: unknown effect kind '%s'" % [id, r.get("kind", "")])
	return null


func _colour(name: String, id: StringName) -> Enums.CardColor:
	if not Base.COLOR_BY_NAME.has(name):
		_errors.append("%s: unknown colour '%s'" % [id, name])
		return Enums.CardColor.BROWN
	return Base.COLOR_BY_NAME[name]


func _save(resource: Resource, path: String, id: StringName) -> int:
	var err := ResourceSaver.save(resource, path)
	if err != OK:
		_errors.append("%s: save failed (%d)" % [id, err])
		return 0
	return 1
