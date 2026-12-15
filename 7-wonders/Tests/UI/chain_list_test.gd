class_name ChainListTest
extends RefCounted

## `ChainList` -- every chain in the game, for the rules book.
##
## The list is read from the cards, so what matters is that nothing is lost
## or invented on the way: every `chain_from` on every card is one entry in
## one link, and nothing else is. Checked against the data in both
## directions, then against chains the rulebook prints.


func run(t) -> void:
	_test_every_chain_is_listed_once(t)
	_test_chains_run_forward(t)
	_test_the_book_s_own_chains(t)
	_test_the_order(t)
	_test_by_age(t)


func _test_every_chain_is_listed_once(t) -> void:
	t.section("chain list: every chain on every card, and nothing else")

	var cards := DeckBuilder.load_all_cards()
	var links := ChainList.links(cards)
	var expected := {}
	for card: CardData in cards:
		for source: StringName in card.chain_from:
			expected["%s>%s" % [source, card.id]] = true
	var listed := {}
	var repeated := PackedStringArray()
	for link: ChainList.Link in links:
		for card: CardData in link.to:
			var key := "%s>%s" % [link.from.id, card.id]
			if listed.has(key):
				repeated.append(key)
			listed[key] = true
	t.check(not expected.is_empty(), "the cards hold chains at all (%d)" % expected.size())
	t.check(repeated.is_empty(), "no chain is listed twice: %s" % ", ".join(repeated))
	var missing := PackedStringArray()
	for key: String in expected:
		if not listed.has(key):
			missing.append(key)
	t.check(missing.is_empty(), "every card's chain_from is listed: %s" % ", ".join(missing))
	var invented := PackedStringArray()
	for key: String in listed:
		if not expected.has(key):
			invented.append(key)
	t.check(invented.is_empty(), "and nothing a card does not say: %s" % ", ".join(invented))
	var sources := {}
	for link: ChainList.Link in links:
		sources[link.from.id] = sources.get(link.from.id, 0) + 1
	t.check(sources.values().all(func(count: int) -> bool: return count == 1),
		"each opening card is one link, however many chains it opens")
	t.check(ChainList.all().size() == links.size(), "all() is the same list, from every card")


func _test_chains_run_forward(t) -> void:
	t.section("chain list: a chain always leads to a later age")

	var backwards := PackedStringArray()
	for link: ChainList.Link in ChainList.all():
		for card: CardData in link.to:
			if card.age <= link.from.age:
				backwards.append(ChainList.link_text(link))
	t.check(backwards.is_empty(), "no chain stays in its age or goes back: %s" % ", ".join(backwards))


func _test_the_book_s_own_chains(t) -> void:
	t.section("chain list: the chains the rulebook names")

	var by_from := {}
	for link: ChainList.Link in ChainList.all():
		by_from[link.from.id] = link
	var apothecary: ChainList.Link = by_from.get(&"apothecary")
	t.check(apothecary != null and ChainList.link_text(apothecary) == "Apothecary: Dispensary, Stables",
		"a card that opens two chains is one link with both, by name: %s"
			% (ChainList.link_text(apothecary) if apothecary != null else "none"))
	var theater: ChainList.Link = by_from.get(&"theater")
	t.check(theater != null and theater.to.size() == 1 and theater.to[0].id == &"gardens"
			and theater.to[0].age == 3,
		"the rulebook's own example: the Theater of Age I makes the Gardens of Age III free")
	var east: ChainList.Link = by_from.get(&"east_trading_post")
	var west: ChainList.Link = by_from.get(&"west_trading_post")
	t.check(east != null and west != null and east.to.size() == 1 and west.to.size() == 1
			and east.to[0].id == &"forum" and west.to[0] == east.to[0],
		"two cards that open the same chain each have it: either Trading Post, the Forum")


func _test_the_order(t) -> void:
	t.section("chain list: in age order, then by name")

	var links := ChainList.all()
	var in_order := true
	for index in range(1, links.size()):
		in_order = in_order and ChainList.comes_before(links[index - 1].from, links[index].from)
	t.check(in_order, "the opening cards")
	var targets_in_order := true
	for link: ChainList.Link in links:
		for index in range(1, link.to.size()):
			targets_in_order = targets_in_order and ChainList.comes_before(link.to[index - 1], link.to[index])
	t.check(targets_in_order, "and the cards each opens")

	var early := CardData.new()
	early.age = 1
	early.title = "Well"
	var late := CardData.new()
	late.age = 2
	late.title = "Aqueduct"
	t.check(ChainList.comes_before(early, late) and not ChainList.comes_before(late, early),
		"age comes before the alphabet")


func _test_by_age(t) -> void:
	t.section("chain list: by the age of the opening card")

	var every := ChainList.all()
	var first := ChainList.from_age(every, 1)
	var second := ChainList.from_age(every, 2)
	t.check(not first.is_empty() and not second.is_empty(), "Age I and Age II both open chains")
	t.check(ChainList.from_age(every, 3).is_empty(), "Age III opens none: no age comes after it")
	t.check(first.size() + second.size() == every.size(), "and the two ages hold every link")
	t.check(first.all(func(link: ChainList.Link) -> bool: return link.from.age == 1)
			and second.all(func(link: ChainList.Link) -> bool: return link.from.age == 2),
		"each only its own age's")
