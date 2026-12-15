class_name SeventhPromptViewTest
extends RefCounted

## `SeventhPromptView` -- Babylon B's seventh card.
##
## The prompt only shows what it is told, so it is tested with moves built by
## hand. Whether what it is told is *true* -- judged where the resolver judges
## it -- is `match_test`'s business, and is tested there against the resolver.

const PROMPT_SCENE := preload("res://Scenes/UI/seventh_prompt.tscn")


func run(t) -> void:
	_test_it_shows_the_card_and_its_actions(t)
	_test_a_refused_action_says_why(t)
	_test_choosing(t)
	_test_leaving_it(t)


func _test_it_shows_the_card_and_its_actions(t) -> void:
	t.section("seventh prompt: the card, large, with its words and what can be done with it")

	var prompt := _prompt()
	prompt.open(_options())
	var detail := _detail(prompt)
	t.check(prompt.is_open(), "it opens")
	t.check(detail.card() == _card(), "showing the card -- there is only one")
	# The face carries no words since session V2, so the prompt must: the
	# player is choosing what to do with a card they may not have looked at.
	t.check((detail.get_node("%Title") as Label).text == _card().title, "by name")
	t.check(detail.get_node("%Effects").get_child_count() > 0, "with what it does")
	t.check(_actions(prompt).size() == 3, "and a button per action")
	prompt.open(_options().slice(2, 3))
	t.check(_actions(prompt).size() == 1, "opening again replaces the offer")
	prompt.close()
	t.check(not prompt.is_open(), "and it closes")
	prompt.free()


func _test_a_refused_action_says_why(t) -> void:
	t.section("seventh prompt: a refused action is shown, disabled, with its reason")

	var prompt := _prompt()
	prompt.open(_options())
	var wonder: Button = _actions(prompt)[1]
	t.check(wonder.disabled, "the refused wonder stage cannot be pressed")
	t.check(wonder.text.ends_with(CardView.reason_text(Move.Status.COINS_SHORT)), "and says why")
	prompt.free()


func _test_choosing(t) -> void:
	t.section("seventh prompt: pressing an action chooses that move")

	var prompt := _prompt()
	var options := _options()
	prompt.open(options)
	var chosen := _listen(prompt)
	var build: Button = _actions(prompt)[0]
	build.pressed.emit()
	t.check(chosen.size() == 1 and chosen[0] == options[0], "Build chooses the build move")
	prompt.free()


func _test_leaving_it(t) -> void:
	t.section("seventh prompt: leaving the card is offered, and says what it costs")

	var prompt := _prompt()
	prompt.open(_options())
	var chosen := _listen(prompt)
	var leave: Button = prompt.get_node("%Leave")
	t.check(leave.text.contains("no coins"),
		"the button says the card earns nothing -- selling it would pay three")
	t.check(leave.custom_minimum_size.y >= 48.0 and leave.custom_minimum_size.x >= 48.0,
		"and is big enough to hit")
	leave.pressed.emit()
	t.check(chosen.size() == 1 and chosen[0] == null, "leaving it answers with nothing")
	t.check(prompt.mouse_filter == Control.MOUSE_FILTER_STOP, "modal: the table under it is out of reach")
	prompt.free()


# --- helpers ------------------------------------------------------------------

func _prompt() -> SeventhPromptView:
	var prompt: SeventhPromptView = PROMPT_SCENE.instantiate()
	UiReady.new().make_ready(prompt)
	return prompt


func _card() -> CardData:
	return load("res://Data/Cards/age2/aqueduct.tres")


## Build legal, wonder refused for coins, discard legal -- the shape
## `Match.seventh_options()` returns, paid build first.
func _options() -> Array[Move]:
	var options: Array[Move] = [
		Move.legal(_card(), Enums.ActionType.BUILD_STRUCTURE, CostPlan.no_cost()),
		Move.illegal(_card(), Enums.ActionType.BUILD_WONDER_STAGE, Move.Status.COINS_SHORT),
		Move.legal(_card(), Enums.ActionType.DISCARD_FOR_COINS, CostPlan.no_cost()),
	]
	return options


func _listen(prompt: SeventhPromptView) -> Array:
	var chosen := []
	prompt.seventh_chosen.connect(func(move: Move) -> void: chosen.append(move))
	return chosen


func _detail(prompt: SeventhPromptView) -> CardDetailView:
	return prompt.get_node("%Detail")


func _actions(prompt: SeventhPromptView) -> Array[Node]:
	return _detail(prompt).get_node("%Actions").get_children()
