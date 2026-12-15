class_name DigPromptViewTest
extends RefCounted

## `DigPromptView` -- Halicarnassus' free build from the discard pile.

const PROMPT_SCENE := preload("res://Scenes/UI/dig_prompt.tscn")


func run(t) -> void:
	_test_it_offers_the_cards(t)
	_test_picking_then_building(t)
	_test_taking_nothing(t)
	_test_build_needs_a_pick(t)
	_test_an_empty_offer(t)
	_test_it_is_modal_and_thumb_sized(t)


func _test_it_offers_the_cards(t) -> void:
	t.section("dig prompt: it offers exactly the cards it is given")

	var prompt := _prompt()
	var offer := _offer()
	prompt.open(offer)
	t.check(prompt.is_open(), "it opens")
	t.check(_cards(prompt).size() == offer.size(), "one card per card on offer")
	var same := true
	for index in offer.size():
		same = same and (_cards(prompt)[index] as CardView).card() == offer[index]
	t.check(same, "in the order given")
	t.check(prompt.selected_card() == null, "none is picked to begin with")
	# The row scrolls, so its cards are given a size rather than fitted to it.
	t.check((_cards(prompt)[0] as Control).custom_minimum_size == DigPromptView.CARD_SIZE,
		"each card at the size declared")
	t.check(is_equal_approx(DigPromptView.CARD_SIZE.x / DigPromptView.CARD_SIZE.y, CardView.ASPECT),
		"which is the card's shape")
	var scroll: Control = prompt.get_node("%Cards").get_parent()
	t.check(DigPromptView.CARD_SIZE.y <= scroll.custom_minimum_size.y, "and fits the row's height")

	prompt.open(offer.slice(0, 1))
	t.check(_cards(prompt).size() == 1, "opening again replaces the offer")
	prompt.close()
	t.check(not prompt.is_open(), "and it closes")
	prompt.free()


func _test_picking_then_building(t) -> void:
	t.section("dig prompt: a card, then Build")

	var prompt := _prompt()
	var offer := _offer()
	prompt.open(offer)
	var chosen := _listen(prompt)
	var build: Button = prompt.get_node("%Build")
	var second := _cards(prompt)[1]

	prompt.select(1)
	t.check(prompt.selected_card() == offer[1], "the second card is picked")
	t.check(not build.disabled, "Build is live")
	t.check(build.text.contains(offer[1].title), "and names the card")
	# The card face has no words, so the prompt says what the card does.
	var words: String = prompt.get_node("%Prompt").text
	t.check(words == DigPromptView.prompt_for(offer[1]), "the prompt describes the pick")
	t.check(words.begins_with("Build %s for free?" % offer[1].title)
			and words.contains(offer[1].effects[0].description),
		"by name, and by what it does")
	t.check(_cards(prompt)[1] == second, "picking does not replace the cards")
	build.pressed.emit()
	t.check(chosen.size() == 1 and chosen[0] == offer[1], "Build chooses the card picked")
	prompt.free()


func _test_taking_nothing(t) -> void:
	t.section("dig prompt: taking nothing is always there")

	var prompt := _prompt()
	prompt.open(_offer())
	var chosen := _listen(prompt)
	var decline: Button = prompt.get_node("%Decline")
	t.check(not decline.disabled, "Take nothing is live")
	decline.pressed.emit()
	t.check(chosen.size() == 1 and chosen[0] == null, "and answers with nothing")
	prompt.free()


func _test_build_needs_a_pick(t) -> void:
	t.section("dig prompt: Build does nothing until a card is picked")

	var prompt := _prompt()
	prompt.open(_offer())
	var chosen := _listen(prompt)
	var build: Button = prompt.get_node("%Build")
	t.check(build.disabled, "Build starts disabled")
	# `disabled` stops a real tap; a hand-emitted press gets past it, so the
	# handler must refuse on its own too.
	build.pressed.emit()
	t.check(chosen.is_empty(), "and even a press that gets through chooses nothing")
	prompt.free()


func _test_an_empty_offer(t) -> void:
	t.section("dig prompt: an empty discard pile")

	var prompt := _prompt()
	var none: Array[CardData] = []
	prompt.open(none)
	t.check(_cards(prompt).is_empty(), "no cards")
	t.check(prompt.get_node("%Prompt").text.begins_with("Nothing"), "it says there is nothing")
	t.check((prompt.get_node("%Build") as Button).disabled, "Build stays disabled")
	t.check(not (prompt.get_node("%Decline") as Button).disabled, "and Take nothing is the way out")
	prompt.free()


func _test_it_is_modal_and_thumb_sized(t) -> void:
	t.section("dig prompt: modal, and big enough to hit")

	var prompt := _prompt()
	t.check(prompt.mouse_filter == Control.MOUSE_FILTER_STOP,
		"it covers the table, so nothing under it can be touched")
	# `has_method()` would say yes for any Control -- `_gui_input` is a native
	# virtual -- so it is the script's own methods that are looked at.
	var own_methods := PackedStringArray()
	for method: Dictionary in (prompt.get_script() as GDScript).get_script_method_list():
		own_methods.append(method["name"])
	t.check(not own_methods.has("_gui_input") and not own_methods.has("_input"),
		"and nothing closes it on a tap outside -- it is a question the game is waiting on")
	for name: String in ["%Build", "%Decline"]:
		var button := prompt.get_node(name) as Button
		t.check(button.custom_minimum_size.x >= 48.0 and button.custom_minimum_size.y >= 48.0,
			"%s is at least 48x48" % name)
	prompt.free()


# --- helpers ------------------------------------------------------------------

func _prompt() -> DigPromptView:
	var prompt: DigPromptView = PROMPT_SCENE.instantiate()
	UiReady.new().make_ready(prompt)
	return prompt


func _offer() -> Array[CardData]:
	var cards: Array[CardData] = []
	for path: String in ["age1/lumber_yard", "age2/aqueduct", "age3/pantheon"]:
		cards.append(load("res://Data/Cards/%s.tres" % path))
	return cards


func _cards(prompt: DigPromptView) -> Array[Node]:
	return prompt.get_node("%Cards").get_children()


func _listen(prompt: DigPromptView) -> Array:
	var chosen := []
	prompt.dig_chosen.connect(func(card: CardData) -> void: chosen.append(card))
	return chosen
