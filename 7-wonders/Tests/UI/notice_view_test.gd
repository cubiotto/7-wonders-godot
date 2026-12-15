class_name NoticeViewTest
extends RefCounted

## `NoticeView` -- a message the player reads before choosing, and Olympia
## Night's free first and sixth turn, which is what it is for.

const VIEW_SCENE := preload("res://Scenes/UI/notice.tscn")
const MEDIUM := AiPlayer.Difficulty.MEDIUM


func run(t) -> void:
	_test_open_and_dismiss(t)
	_test_the_match_asks_for_it(t)


func _test_open_and_dismiss(t) -> void:
	t.section("notice: it opens on its words and OK dismisses it")
	var view: NoticeView = VIEW_SCENE.instantiate()
	# Opened before it is ready, as the game screen may do.
	view.open("A free build this turn", "Olympia builds your card for free.")
	UiReady.new().make_ready(view)
	t.check(view.is_open(), "it opens")
	t.check(view.get_node("%Title").text == "A free build this turn", "with its heading")
	t.check(view.get_node("%Body").text == "Olympia builds your card for free.",
		"and its words, set before it was ready")
	var heard := [0]
	view.dismissed.connect(func() -> void: heard[0] += 1)
	(view.get_node("%Ok") as Button).pressed.emit()
	t.check(not view.is_open(), "OK closes it")
	t.check(heard[0] == 1, "and says so once")
	view.free()


func _test_the_match_asks_for_it(t) -> void:
	t.section("notice: the match asks for it on Olympia Night's free turns only")
	var game := _olympia_night_game()
	t.check(game != null, "a table with the human at Olympia Night was found")
	if game == null:
		return
	var state := game.state()
	var olympia := state.seat_at(game.human_seat())
	t.check(game.free_build_notice().is_empty(), "nothing to say before any stage is built")

	# Stages are put up directly: the notice reads what is built, not how.
	olympia.wonder.build_next()
	state.age = 2
	t.check(game.turn() == 1 and game.free_build_notice().contains("first turn"),
		"with stage 1 up, turn 1 of an age says the card is free")
	t.check(game.free_build_notice().contains("gives that up"),
		"and that a wonder stage or a sale forfeits it")
	state.turn = 3
	t.check(game.free_build_notice().is_empty(), "turn 3 says nothing")
	state.turn = Enums.TURNS_PER_AGE
	t.check(game.free_build_notice().is_empty(), "nor does turn 6 before stage 2")
	olympia.wonder.build_next()
	t.check(game.free_build_notice().contains("last turn"), "which then says so")


## A 4-player game whose human sits at Olympia Night, found by seed.
func _olympia_night_game() -> Match:
	for seed_value in range(1, 120):
		var boards := Match.wonders_for(4, seed_value)
		for seat in 4:
			if boards[seat].id == &"olympia_b":
				return Match.create(4, seat, [MEDIUM, MEDIUM, MEDIUM, MEDIUM], seed_value)
	return null
