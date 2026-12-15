class_name CityTest
extends RefCounted

## A city is append-only and maintains its derived values as cards arrive,
## so the things worth testing are that the derived values stay in step and
## that a clone is genuinely independent.


func run(t) -> void:
	_test_empty(t)
	_test_adding(t)
	_test_duplicates(t)
	_test_colors(t)
	_test_chains(t)
	_test_shields(t)
	_test_clone(t)
	_test_feeds_the_cost_resolver(t)


func _test_empty(t) -> void:
	t.section("city: empty")
	var city := City.new()
	t.check(city.size() == 0, "a new city holds nothing")
	t.check(city.card_effects().is_empty(), "and has no effects")
	t.check(not city.has_structure(&"lumber_yard"), "and holds no structure")
	t.check(city.card_shields() == 0, "and no shields")
	for color in range(7):
		t.check(city.count_of_color(color) == 0, "and no cards of colour %d" % color)


func _test_adding(t) -> void:
	t.section("city: adding structures")
	var city := City.new()
	var lumber := _card("age1/lumber_yard")
	var stockade := _card("age1/stockade")
	if lumber == null or stockade == null:
		t.check(false, "test cards load")
		return

	city.add(lumber)
	t.check(city.size() == 1, "one card added")
	t.check(city.has_structure(&"lumber_yard"), "it is findable by id")
	t.check(city.structures[0] == lumber, "build order is kept")

	city.add(stockade)
	t.check(city.size() == 2, "two cards added")
	t.check(city.card_effects().size()
			== lumber.effects.size() + stockade.effects.size(),
		"effects accumulate across cards")


func _test_duplicates(t) -> void:
	t.section("city: the no-duplicates rule")
	var city := City.new()
	var lumber := _card("age1/lumber_yard")
	if lumber == null:
		return
	city.add(lumber)

	t.check(city.has_structure(&"lumber_yard"),
		"a built structure blocks a second copy by name")
	t.check(not city.has_structure(&"sawmill"), "an unbuilt one does not")

	# Loom, Glassworks and Press exist in both Age I and Age II as genuinely
	# different cards with distinct ids. Owning one must not block the other,
	# or the deck builder and this rule both misbehave.
	var loom_1 := _card("age1/loom_1")
	var loom_2 := _card("age2/loom_2")
	if loom_1 == null or loom_2 == null:
		t.check(false, "both Looms load")
		return
	var looms := City.new()
	looms.add(loom_1)
	t.check(looms.has_structure(&"loom_1"), "the Age I Loom is built")
	t.check(not looms.has_structure(&"loom_2"),
		"which does not block the Age II Loom -- they are different cards")


func _test_colors(t) -> void:
	t.section("city: counting by colour")
	var city := City.new()
	var brown := _card("age1/lumber_yard")
	var red := _card("age1/stockade")
	var blue := _card("age1/altar")
	if brown == null or red == null or blue == null:
		t.check(false, "coloured test cards load")
		return

	city.add(brown)
	city.add(brown)
	city.add(red)
	city.add(blue)
	t.check(city.count_of_color(Enums.CardColor.BROWN) == 2, "two brown cards")
	t.check(city.count_of_color(Enums.CardColor.RED) == 1, "one red card")
	t.check(city.count_of_color(Enums.CardColor.BLUE) == 1, "one blue card")
	t.check(city.count_of_color(Enums.CardColor.PURPLE) == 0, "no guilds")

	# Guild scoring reads these counts for neighbours as well as self, so the
	# total has to reconcile with the structure list.
	var total := 0
	for color in range(7):
		total += city.count_of_color(color)
	t.check(total == city.size(), "colour counts sum to the number of structures")


func _test_chains(t) -> void:
	t.section("city: chains")
	var forum := _card("age2/forum")
	var east := _card("age1/east_trading_post")
	var west := _card("age1/west_trading_post")
	var marketplace := _card("age1/marketplace")
	if forum == null or east == null or west == null or marketplace == null:
		t.check(false, "chain test cards load")
		return

	var empty := City.new()
	t.check(not empty.has_chain_to(forum), "an empty city chains to nothing")

	var wrong := City.new()
	wrong.add(marketplace)
	t.check(not wrong.has_chain_to(forum),
		"an unrelated card does not unlock the Forum")

	# The Forum is the reason chain_from is an array: either Trading Post
	# does it, and they are separate cards.
	var with_east := City.new()
	with_east.add(east)
	t.check(with_east.has_chain_to(forum), "the East Trading Post unlocks the Forum")

	var with_west := City.new()
	with_west.add(west)
	t.check(with_west.has_chain_to(forum), "so does the West Trading Post")

	var with_both := City.new()
	with_both.add(east)
	with_both.add(west)
	t.check(with_both.has_chain_to(forum), "holding both is still just a chain")

	# A chain waives cost, not legality: it must not imply the card is
	# buildable if it would duplicate something.
	var already := City.new()
	already.add(east)
	already.add(forum)
	t.check(already.has_chain_to(forum) and already.has_structure(&"forum"),
		"a chain and a duplicate can be true at once -- the caller checks both")


func _test_shields(t) -> void:
	t.section("city: shields from cards")
	var city := City.new()
	t.check(city.card_shields() == 0, "no cards, no shields")

	var stockade := _card("age1/stockade")
	var walls := _card("age2/walls")
	var circus := _card("age3/circus")
	if stockade == null or walls == null or circus == null:
		t.check(false, "military cards load")
		return

	city.add(stockade)
	t.check(city.card_shields() == 1, "Stockade is 1 shield")
	city.add(walls)
	t.check(city.card_shields() == 3, "plus Walls at 2 makes 3")
	city.add(circus)
	t.check(city.card_shields() == 6, "plus Circus at 3 makes 6")

	var altar := _card("age1/altar")
	if altar != null:
		city.add(altar)
		t.check(city.card_shields() == 6, "a civilian card adds no shields")


func _test_clone(t) -> void:
	t.section("city: cloning")
	var lumber := _card("age1/lumber_yard")
	var stockade := _card("age1/stockade")
	if lumber == null or stockade == null:
		return

	var original := City.new()
	original.add(lumber)
	var copy := original.clone()

	t.check(copy.size() == 1, "a clone carries the structures across")
	t.check(copy.has_structure(&"lumber_yard"), "and the id index")
	t.check(copy.structures[0] == original.structures[0],
		"sharing the immutable CardData rather than copying it")

	# The AI clones a position and plays it forward. If any derived value is
	# shared by reference, that corrupts the real game silently.
	copy.add(stockade)
	t.check(original.size() == 1, "building on a clone does not touch the original")
	t.check(not original.has_structure(&"stockade"), "nor its id index")
	t.check(original.card_shields() == 0, "nor its shield count")
	t.check(original.count_of_color(Enums.CardColor.RED) == 0, "nor its colour counts")
	t.check(original.card_effects().size() == lumber.effects.size(),
		"nor its effect list")

	original.add(stockade)
	t.check(copy.size() == 2 and original.size() == 2,
		"and the independence holds in both directions")


func _test_feeds_the_cost_resolver(t) -> void:
	t.section("city: drives production and trade rates")

	var ore := _card("age1/ore_vein")
	var east := _card("age1/east_trading_post")
	if ore == null or east == null:
		t.check(false, "production test cards load")
		return

	var city := City.new()
	city.add(ore)
	city.add(east)

	# Giza starts on Stone. City + board is what a seat can actually spend.
	var pool := ProductionPool.for_own_use(Enums.ResourceType.STONE, city.card_effects())
	t.check(pool.fixed[Enums.ResourceType.ORE] == 1, "the Ore Vein produces ore")
	t.check(pool.fixed[Enums.ResourceType.STONE] == 1, "the board still produces stone")

	var rates := TradeRates.from_effects(city.card_effects())
	t.check(rates.price(Enums.Neighbour.RIGHT, Enums.ResourceType.ORE) == 1,
		"the East Trading Post discounts raw materials on the right")
	t.check(rates.price(Enums.Neighbour.LEFT, Enums.ResourceType.ORE) == 2,
		"and leaves the left alone")

	# End to end: a city of two cards can pay for something real.
	var resolver := CostResolver.new(pool, ProductionPool.empty(),
		ProductionPool.empty(), rates, 0)
	var apothecary := _card("age1/apothecary")
	if apothecary != null:
		t.check(resolver.resolve(apothecary.cost).status == CostPlan.Status.RESOURCES_SHORT,
			"the Apothecary needs textile, which this city has no way to get")


# --- helpers ---------------------------------------------------------------

func _card(path: String) -> CardData:
	return load("res://Data/Cards/%s.tres" % path)
