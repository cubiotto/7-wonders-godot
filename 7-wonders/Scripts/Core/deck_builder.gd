class_name DeckBuilder
extends RefCounted

## Builds one age's deck for a given player count, from a seed.
##
## Two rules shape a deck, and both are quiet when broken -- the deck simply
## comes out the wrong size and nothing in the game complains:
##
##   * Only the cards matching the player count are used. A card carries the
##     counts at which each copy enters (CardData.copies_at_player_counts).
##   * Age III keeps only **player count + 2** of the 10 Guilds, drawn at
##     random and in secret. The rulebook gives this as a table (3 players 5
##     Guilds, up to 7 players 9) and again in words.
##
## Done right, every age deals exactly 7 cards per player.

const CARDS_DIR := "res://Data/Cards"


## Every card in the game, sorted by id.
##
## The sort is not cosmetic. Directory listing order is not guaranteed to be
## stable across machines or Godot versions, and an unsorted catalogue makes
## a seed meaningless: the same seed would deal different games.
static func load_all_cards() -> Array[CardData]:
	var cards: Array[CardData] = []
	for age in [1, 2, 3]:
		var dir := "%s/age%d" % [CARDS_DIR, age]
		for file in ResourceLoader.list_directory(dir):
			if not file.ends_with(".tres"):
				continue
			var card: CardData = load("%s/%s" % [dir, file])
			if card != null:
				cards.append(card)
	# StringName comparison is converted explicitly rather than relied upon.
	cards.sort_custom(func(a: CardData, b: CardData) -> bool:
		return String(a.id) < String(b.id))
	return cards


## How many of the 10 Guilds enter the Age III deck.
static func guilds_kept(player_count: int) -> int:
	return player_count + Enums.GUILDS_ABOVE_PLAYER_COUNT


## What a correctly built deck must total, for any age.
static func expected_size(player_count: int) -> int:
	return Enums.HAND_SIZE * player_count


## `catalogue` must be sorted -- use load_all_cards(). Cards are shared, so
## the same CardData appears several times in a deck when it has several
## copies; nothing may mutate them.
static func build_age(age: int, player_count: int, catalogue: Array[CardData],
		rng: SeededRng) -> Array[CardData]:
	var deck: Array[CardData] = []
	var guilds: Array[CardData] = []

	for card in catalogue:
		if card.age != age:
			continue
		if card.color == Enums.CardColor.PURPLE:
			guilds.append(card)
			continue
		for copy in range(card.copies_for(player_count)):
			deck.append(card)

	# Guilds are drawn before the deck is shuffled so that the draw consumes
	# the generator in a fixed order and the result stays reproducible.
	if not guilds.is_empty():
		rng.shuffle(guilds)
		var keep := mini(guilds_kept(player_count), guilds.size())
		for index in range(keep):
			deck.append(guilds[index])

	rng.shuffle(deck)
	return deck
