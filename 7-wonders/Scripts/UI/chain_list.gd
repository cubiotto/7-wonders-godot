class_name ChainList
extends RefCounted

## Every chain in the game, for the rules book's *Chains* page (asked for by
## the owner, 2026-10-11): each card that opens a chain, with the cards it
## makes free.
##
## Read from the cards themselves, never written out by hand, so the book
## cannot disagree with the game. It reads `chain_from` -- "owning any of these
## makes this free" -- which is the field the rules engine reads, not
## `chains_to`, which is for hinting only (`data_integrity_test` checks that
## the two mirror each other).
##
## A card may open two chains (the Apothecary: the Stables and the
## Dispensary), and two cards may open the same one (either Trading Post: the
## Forum), so a link is a card and every card it opens, and the Forum is in
## two links.


## One card and the cards owning it makes free.
class Link:
	extends RefCounted
	var from: CardData = null
	var to: Array[CardData] = []


## Every chain among `cards`, the opening cards in age order and by name
## within an age, the cards each opens likewise.
static func links(cards: Array[CardData]) -> Array[Link]:
	var by_id := {}
	for card: CardData in cards:
		by_id[card.id] = card
	var found := {}
	for card: CardData in cards:
		for source_id: StringName in card.chain_from:
			var source: CardData = by_id.get(source_id)
			if source == null:
				continue
			if not found.has(source_id):
				var link := Link.new()
				link.from = source
				found[source_id] = link
			(found[source_id] as Link).to.append(card)
	var result: Array[Link] = []
	for link: Link in found.values():
		link.to.sort_custom(comes_before)
		result.append(link)
	result.sort_custom(func(a: Link, b: Link) -> bool: return comes_before(a.from, b.from))
	return result


## Every chain in the game.
static func all() -> Array[Link]:
	return links(DeckBuilder.load_all_cards())


## The links whose opening card is of `age`.
static func from_age(every: Array[Link], age: int) -> Array[Link]:
	var result: Array[Link] = []
	for link: Link in every:
		if link.from.age == age:
			result.append(link)
	return result


## "Apothecary: Dispensary, Stables" -- a link in words, for the log and tests.
static func link_text(link: Link) -> String:
	var names := PackedStringArray()
	for card: CardData in link.to:
		names.append(card.title)
	return "%s: %s" % [link.from.title, ", ".join(names)]


## Age first, then name: the order the book lists cards in.
static func comes_before(a: CardData, b: CardData) -> bool:
	if a.age != b.age:
		return a.age < b.age
	return a.title < b.title
