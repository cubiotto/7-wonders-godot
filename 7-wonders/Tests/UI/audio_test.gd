class_name AudioTest
extends RefCounted

## PL5: the sounds -- which files play for what (`SoundSet`), what a turn
## sounds like and when (`SoundPlan`, pure), and the `AudioBus` autoload doing
## nothing out of the running game. The music and the players are checked in a
## real tree: nothing here makes a sound.

const Audio := preload("res://Scripts/Autoload/audio_bus.gd")
const SOUNDS := preload("res://Resources/Audio/sound_set.tres")
const Speed := Settings.AnimationSpeed


func run(t) -> void:
	_test_the_sound_set(t)
	_test_the_licences(t)
	_test_your_moves(t)
	_test_the_speeds(t)
	_test_the_others_and_the_war(t)
	_test_a_real_turn(t)
	_test_the_autoload(t)


func _test_the_sound_set(t) -> void:
	t.section("audio: every cue has sounds, and there is music")
	var empty: Array[String] = []
	for cue: StringName in SoundPlan.CUES:
		var streams := SOUNDS.streams(cue)
		if streams.is_empty() or not streams.all(func(s: Variant) -> bool: return s is AudioStream):
			empty.append(String(cue))
	t.check(empty.is_empty(), "each of the %d cues has sounds%s" % [SoundPlan.CUES.size(),
		"" if empty.is_empty() else " -- not " + ", ".join(empty)])
	t.check(SOUNDS.cues.size() == SoundPlan.CUES.size(), "and no cue nothing asks for")
	t.check(SOUNDS.music is AudioStreamMP3 and SOUNDS.music.resource_path.begins_with("res://Assets/Audio/Music/"),
		"the music is the owner's track")
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var seen := {}
	for i in 40:
		seen[SOUNDS.pick(SoundPlan.CARD_SLIDE, rng)] = true
	t.check(seen.size() > 1 and seen.keys().all(func(s: Variant) -> bool: return SOUNDS.streams(SoundPlan.CARD_SLIDE).has(s)),
		"a cue picks among its own sounds, not always the same one")
	t.check(SOUNDS.pick(&"no_such_cue", rng) == null, "and a cue it does not have is nothing")


func _test_the_licences(t) -> void:
	t.section("audio: every sound is from a CC0 pack, licence beside it")
	var outside: Array[String] = []
	for cue: StringName in SOUNDS.cues:
		for stream: AudioStream in SOUNDS.streams(cue):
			var path := stream.resource_path
			var pack := path.get_base_dir().get_base_dir()
			var licence := FileAccess.get_file_as_string(pack.path_join("License.txt"))
			if not path.begins_with("res://Assets/Audio/kenney_") or not licence.contains("CC0"):
				outside.append(path)
	t.check(outside.is_empty(), "all of them%s" % ("" if outside.is_empty() else " -- not " + ", ".join(outside)))


func _test_your_moves(t) -> void:
	t.section("audio: your card slides out and lands in time with its flight")
	var altar := _card(&"altar")
	var built := SoundPlan.cues([GameEvent.card_built(0, altar)] as Array[GameEvent], 0, false, Speed.NORMAL)
	t.check(_heard(built) == ["card_slide@0.00", "card_place@0.50"], "a build: slide, then placed as it lands")
	var stage := SoundPlan.cues([GameEvent.wonder_stage_built(0, altar, 1)] as Array[GameEvent], 0, false, Speed.NORMAL)
	t.check(_heard(stage) == ["card_slide@0.00", "stage@0.50"], "a wonder stage: slide, then the stage's thud")
	var sold := SoundPlan.cues([GameEvent.card_discarded(0, altar, 3)] as Array[GameEvent], 0, true, Speed.NORMAL)
	t.check(_heard(sold) == ["sell@0.00", "coins@0.50"], "a sale: the shove, then coins as the card reaches them")
	var paid := SoundPlan.cues([GameEvent.coins_paid(0, 1, 2)] as Array[GameEvent], 0, true, Speed.NORMAL)
	t.check(_heard(paid) == ["coins@0.00"], "coins that change without a sale: at once")
	t.check(SoundPlan.cues([] as Array[GameEvent], 0, false, Speed.NORMAL).is_empty(), "nothing happened, nothing heard")
	t.check(built.all(func(c: SoundPlan.Cue) -> bool: return c.volume_db == 0.0), "your own sounds at full volume")


func _test_the_speeds(t) -> void:
	t.section("audio: sound keeps time at every speed, and is not turned off with animation")
	var altar := _card(&"altar")
	var fast := SoundPlan.cues([GameEvent.card_built(0, altar)] as Array[GameEvent], 0, false, Speed.FAST)
	t.check(_heard(fast) == ["card_slide@0.00", "card_place@0.25"], "Fast: placed as the faster flight lands")
	var off := SoundPlan.cues([GameEvent.card_built(0, altar)] as Array[GameEvent], 0, false, Speed.OFF)
	t.check(_heard(off) == ["card_place@0.00"], "Off: nothing flies, so no slide -- only the card placed, at once")
	var off_sale := SoundPlan.cues([GameEvent.card_discarded(0, altar, 3)] as Array[GameEvent], 0, true, Speed.OFF)
	t.check(_heard(off_sale) == ["sell@0.00", "coins@0.00"], "and a sale's coins at once")


func _test_the_others_and_the_war(t) -> void:
	t.section("audio: the others' building once and quieter; a sword at an age's end")
	var baths := _card(&"baths")
	var plan := SoundPlan.cues([GameEvent.card_built(1, baths), GameEvent.wonder_stage_built(2, baths, 1),
		GameEvent.card_built(3, baths), GameEvent.card_discarded(4, baths, 3)] as Array[GameEvent], 0, false, Speed.NORMAL)
	t.check(_heard(plan) == ["card_place@0.00"], "three opponents built: one card placed, not three; a sale unheard")
	t.check(plan[0].volume_db == SoundPlan.OTHERS_VOLUME_DB and SoundPlan.OTHERS_VOLUME_DB < 0.0, "and quieter than yours")
	var war := SoundPlan.cues([GameEvent.age_ended(1)] as Array[GameEvent], 0, false, Speed.NORMAL)
	t.check(_heard(war) == ["age_end@0.50"], "an age's end: the sword, after your last card lands")


func _test_a_real_turn(t) -> void:
	t.section("audio: a real turn's report")
	var game := Match.create(4, 0, [AiPlayer.Difficulty.MEDIUM, AiPlayer.Difficulty.MEDIUM,
		AiPlayer.Difficulty.MEDIUM, AiPlayer.Difficulty.MEDIUM], 11)
	var before := game.snapshots()[0].coins
	var move: Move = null
	for option: Move in game.human_options():
		if option.is_legal() and option.action == Enums.ActionType.BUILD_STRUCTURE:
			move = option
			break
	var report := game.submit(move)
	var plan := SoundPlan.cues(report.events, 0, game.snapshots()[0].coins != before, Speed.NORMAL)
	var heard := _heard(plan)
	t.check(heard.has("card_slide@0.00") and heard.has("card_place@0.50"), "your build heard: " + ", ".join(heard))
	var others := report.events.any(func(e: GameEvent) -> bool: return e.seat != 0 \
		and e.kind in [GameEvent.Kind.CARD_BUILT, GameEvent.Kind.WONDER_STAGE_BUILT])
	t.check(heard.count("card_place@0.00") == (1 if others else 0), "and the others' building, once")
	t.check(plan.all(func(c: SoundPlan.Cue) -> bool: return SoundPlan.CUES.has(c.sound)), "every cue one the sound set has")


func _test_the_autoload(t) -> void:
	t.section("audio: the AudioBus autoload, registered, and silent in the suite")
	var registered := String(ProjectSettings.get_setting("autoload/AudioBus", ""))
	var path := ResourceUID.get_id_path(ResourceUID.text_to_id(registered.trim_prefix("*"))) \
		if registered.begins_with("*uid://") else registered.trim_prefix("*")
	t.check(path == "res://Scripts/Autoload/audio_bus.gd" and registered.begins_with("*"),
		"registered as AudioBus, a node, on its script (%s)" % path)
	t.check(not Audio.is_active(), "not running in the suite: no test makes a sound")
	var played := [Audio.play(SoundPlan.COINS), Audio.play(SoundPlan.COINS, 0.5)]
	Audio.play_cues(SoundPlan.cues([GameEvent.card_built(0, _card(&"altar"))] as Array[GameEvent], 0, true, Speed.NORMAL))
	Audio.play_music(SOUNDS.music)
	Audio.stop_music()
	t.check(not Audio.is_active() and played == [false, false], "and every call is harmless without it, playing nothing")

	var button := Button.new()
	Audio.click_on_press(button)
	Audio.click_on_press(button)
	t.check(button.pressed.get_connections().size() == 1, "a button entering the tree is joined to the click, once")
	var label := Label.new()
	var before := _connections(label)
	Audio.click_on_press(label)
	t.check(_connections(label) == before, "and anything that is not a button is left alone")
	button.free()
	label.free()


## How many connections `node` has, over all its signals.
func _connections(node: Object) -> int:
	var count := 0
	for s: Dictionary in node.get_signal_list():
		count += node.get_signal_connection_list(s.name).size()
	return count


## Each cue as "sound@delay".
func _heard(plan: Array[SoundPlan.Cue]) -> Array[String]:
	var heard: Array[String] = []
	for cue: SoundPlan.Cue in plan:
		heard.append("%s@%.2f" % [cue.sound, cue.delay])
	return heard


func _card(id: StringName) -> CardData:
	for card: CardData in DeckBuilder.load_all_cards():
		if card.id == id:
			return card
	return null
