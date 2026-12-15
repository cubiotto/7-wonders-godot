class_name CardViewTest
extends RefCounted

## `CardView` -- one card as the player sees it: its art and nothing else.
##
## What the face used to say in words -- the name, the cost, why it cannot be
## built -- is now said by `CardDetailView`, and tested in its suite. What is
## left here is what the face still does: show the right art, dim it when the
## card cannot be built, and never refuse a tap.
##
## Scenes are exercised by instantiating and then notifying, never by adding to
## the root: a `--script` run is still inside `_initialize()`, so the SceneTree
## root has not entered the tree and readiness is not propagated. See
## docs/15-ui-api.md.

const CARD_SCENE := preload("res://Scenes/Components/card.tscn")
const THEME := preload("res://Resources/Themes/parchment_gold.tres")


func run(t) -> void:
	_test_it_shows_what_it_is_told(t)
	_test_the_face_carries_no_words(t)
	_test_cost_text(t)
	_test_resource_names_match_the_enum(t)
	_test_an_unplayable_card_is_dimmed(t)
	_test_an_unplayable_card_can_still_be_picked(t)
	_test_every_refusal_has_words(t)
	_test_it_can_be_filled_before_it_is_ready(t)
	_test_touch_target(t)


func _test_it_shows_what_it_is_told(t) -> void:
	t.section("card view: it shows what it is told")

	var card := _card("age1/lumber_yard")
	var view := _view()
	view.show_card(card)

	t.check(view.card() == card, "it remembers the card it was given")
	t.check(_art(view).texture == card.art, "the art is the card's art")
	t.check(view.is_playable(), "a card is playable until told otherwise")

	# Showing a second card must replace the first, not add to it.
	var second := _card("age3/pantheon")
	view.show_card(second)
	t.check(view.card() == second, "showing another card replaces the first")
	t.check(_art(view).texture == second.art, "and redraws the art")
	t.check(view.get_child_count() == 1, "without adding anything")

	view.free()


func _test_the_face_carries_no_words(t) -> void:
	t.section("card view: the face is art, and every word is a tap away")

	var view := _view()
	view.show_card(_card("age3/pantheon"))
	view.set_playable(false, Move.Status.RESOURCES_SHORT)
	t.check(view.find_children("*", "Label", true, false).is_empty(),
		"no label anywhere on the face, even for a refused card")
	t.check(view.text.is_empty(), "and the button itself says nothing")
	t.check(_art(view).expand_mode == TextureRect.EXPAND_IGNORE_SIZE,
		"the art sizes to the card, not the card to the art")
	t.check(_art(view).stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED,
		"and is never stretched out of shape")
	t.check(_art(view).mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"and lets a tap through to the button")
	view.free()


func _test_cost_text(t) -> void:
	t.section("card view: cost reads as words")

	t.check(CardView.cost_text(null) == "Free", "no cost at all reads Free")

	var free_cost := CostData.new()
	t.check(CardView.cost_text(free_cost) == "Free", "an empty cost reads Free")

	var coins := CostData.new()
	coins.coins = 1
	t.check(CardView.cost_text(coins) == "1 coin", "one coin is singular")
	coins.coins = 2
	t.check(CardView.cost_text(coins) == "2 coins", "two coins are plural")

	var goods := CostData.new()
	var two: Array[ResourceAmount] = [ResourceAmount.new(Enums.ResourceType.WOOD, 1),
		ResourceAmount.new(Enums.ResourceType.ORE, 2)]
	goods.resources = two
	t.check(CardView.cost_text(goods) == "1 Wood, 2 Ore", "resources are listed in order")

	var both := CostData.new()
	both.coins = 1
	var one: Array[ResourceAmount] = [ResourceAmount.new(Enums.ResourceType.STONE, 3)]
	both.resources = one
	t.check(CardView.cost_text(both) == "1 coin, 3 Stone", "coins come before goods")

	# A real card, so the text is not only tested against hand-built data.
	var tree_farm := _card("age1/tree_farm")
	t.check(CardView.cost_text(tree_farm.cost) == "1 coin",
		"the Tree Farm costs one coin")


func _test_resource_names_match_the_enum(t) -> void:
	t.section("card view: the display names line up with Enums.ResourceType")

	# `ResourceType` ordering is load-bearing in Core -- several
	# PackedInt32Array buffers are indexed by it -- so a table that drifts out
	# of step would mislabel every cost on screen without failing anywhere else.
	t.check(CardView.RESOURCE_NAMES.size() == 7, "there is a name for all seven types")
	t.check(CardView.resource_name(Enums.ResourceType.CLAY) == "Clay", "CLAY is first")
	t.check(CardView.resource_name(Enums.ResourceType.ORE) == "Ore", "ORE is second")
	t.check(CardView.resource_name(Enums.ResourceType.STONE) == "Stone", "STONE is third")
	t.check(CardView.resource_name(Enums.ResourceType.WOOD) == "Wood", "WOOD is fourth")
	t.check(CardView.resource_name(Enums.ResourceType.GLASS) == "Glass", "GLASS is fifth")
	t.check(CardView.resource_name(Enums.ResourceType.PAPYRUS) == "Papyrus", "PAPYRUS is sixth")
	t.check(CardView.resource_name(Enums.ResourceType.TEXTILE) == "Textile", "TEXTILE is last")
	t.check(CardView.resource_name(-1) == "?", "a type off the end does not crash")
	t.check(CardView.resource_name(99) == "?", "nor does one past the end")


func _test_an_unplayable_card_is_dimmed(t) -> void:
	t.section("card view: a card that cannot be built is dimmed")

	var view := _view()
	view.show_card(_card("age1/lumber_yard"))
	t.check(_art(view).modulate == Color.WHITE, "a playable card is drawn as printed")

	view.set_playable(false, Move.Status.RESOURCES_SHORT)
	t.check(not view.is_playable(), "it reports itself unplayable")
	t.check(view.reason() == Move.Status.RESOURCES_SHORT, "and remembers why")
	t.check(_art(view).modulate == _dim(), "its art is dimmed")
	t.check(view.modulate == Color.WHITE, "the art, not the button")
	t.check(_dim().a == 1.0 and _dim().v < 0.75, "darkened, not faded")
	t.check(view.dim_color() == _dim(), "and the dim is the theme's, not the script's (W)")

	view.set_playable(true)
	t.check(view.is_playable(), "it can be made playable again")
	t.check(view.reason() == Move.Status.LEGAL, "which clears the stale reason")
	t.check(_art(view).modulate == Color.WHITE, "and the dimming")

	# A card dimmed before its theme reaches it -- made, filled, then added to
	# a themed tree -- must redraw when it arrives. A theme with a different
	# dim proves the redraw happened.
	var other: Theme = THEME.duplicate()
	other.set_color(&"dim", &"ArtButton", Color(0.2, 0.2, 0.2, 1.0))
	view.set_playable(false, Move.Status.RESOURCES_SHORT)
	view.theme = other
	view.notification(Control.NOTIFICATION_THEME_CHANGED)   # a tree sends it; see icon_count_test
	t.check(_art(view).modulate == Color(0.2, 0.2, 0.2, 1.0),
		"a new theme redraws the dim (W)")

	view.free()


func _test_an_unplayable_card_can_still_be_picked(t) -> void:
	t.section("card view: unplayable is not unpickable")

	# The rule this protects: every card in hand can be discarded for three
	# coins, and most can go under the wonder. Disabling the button on "cannot
	# be built" would make those moves unreachable.
	var card := _card("age3/pantheon")
	var view := _view()
	view.show_card(card)
	view.set_playable(false, Move.Status.COINS_SHORT)

	# This is the assertion that carries the rule. `disabled` is what stops a
	# real press from ever reaching `pressed`, so it is the thing that must
	# stay false; the emit below cannot stand in for it, because emitting a
	# signal by hand bypasses `disabled` and would pass either way.
	t.check(not view.disabled, "being unplayable does not disable the button")

	var caught: Array[CardData] = []
	view.card_chosen.connect(func(chosen: CardData) -> void: caught.append(chosen))
	view.pressed.emit()

	t.check(caught.size() == 1, "a press turns into exactly one card_chosen")
	t.check(caught[0] == card, "carrying the card that was pressed")

	view.free()


func _test_every_refusal_has_words(t) -> void:
	t.section("card view: every Move.Status has words")

	# If Core gains a status, this fails rather than silently showing nothing.
	for status: int in Move.Status.values():
		var words := CardView.reason_text(status)
		if status == Move.Status.LEGAL:
			t.check(words.is_empty(), "a legal move has nothing to explain")
		else:
			t.check(not words.is_empty(),
				"status %s has words" % Move.Status.find_key(status))


func _test_it_can_be_filled_before_it_is_ready(t) -> void:
	t.section("card view: it survives being filled before it is ready")

	# A parent that instantiates and fills in one breath is the normal case.
	# The @onready references do not exist yet at that point.
	var card := _card("age2/aqueduct")
	var view: CardView = CARD_SCENE.instantiate()
	view.theme = THEME
	view.show_card(card)
	view.set_playable(false, Move.Status.DUPLICATE_STRUCTURE)
	view.notification(Node.NOTIFICATION_READY)

	t.check(_art(view).texture == card.art, "the art arrives once ready")
	t.check(_art(view).modulate == _dim(), "and so does the dimming")
	t.check(view.reason() == Move.Status.DUPLICATE_STRUCTURE, "with its reason")

	view.free()


func _test_touch_target(t) -> void:
	t.section("card view: big enough to hit, and shaped like a card")

	var view := _view()
	t.check(CardView.MIN_SIZE.x >= 48.0 and CardView.MIN_SIZE.y >= 48.0,
		"the smallest a card is drawn is at least 48x48")
	t.check(is_equal_approx(CardView.MIN_SIZE.x / CardView.MIN_SIZE.y, CardView.ASPECT),
		"and is still card-shaped")
	t.check(is_equal_approx(CardView.ASPECT, 300.0 / 465.0), "the shape of the printed card")
	t.check(view.custom_minimum_size.is_equal_approx(CardView.MIN_SIZE),
		"and the scene matches the size the script declares")
	view.free()


# --- helpers ------------------------------------------------------------------

func _view() -> CardView:
	var view: CardView = CARD_SCENE.instantiate()
	view.theme = THEME
	view.notification(Node.NOTIFICATION_READY)
	return view


func _art(view: CardView) -> TextureRect:
	return view.get_node("%Art")


func _card(path: String) -> CardData:
	return load("res://Data/Cards/%s.tres" % path)


## An unplayable card's dim, as the theme defines it. The views here carry
## the theme themselves, so this suite does not depend on the project setting.
func _dim() -> Color:
	return THEME.get_color(&"dim", &"ArtButton")
