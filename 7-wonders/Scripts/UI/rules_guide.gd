class_name RulesGuide
extends RefCounted

## The rules book's *How to play* page (asked for by the owner, 2026-10-11):
## the base game in a few short sections, written for this game rather than
## copied from the rulebook. Every rule here is one `docs/04` states and the
## engine plays; if the two ever disagree, the rulebook wins and this is
## fixed with docs/04.
##
## Text only. The *Chains* page is not here: it is read from the cards
## (`ChainList`), so it cannot drift from them. The *Leaders* page's words are
## (LD8b2); its leaders are read from their data, as the chains are.

## [heading, body] in reading order. Bullets are "- " lines.
const SECTIONS: Array = [
	["The goal",
		"Lead one of the seven great cities of the ancient world. Over three ages you raise "
		+ "buildings and the stages of your wonder. When Age III ends, the most victory points "
		+ "wins. On a tie, the most coins wins; if that is equal too, the tied players share the win."],
	["A turn",
		"Each age you are dealt seven cards. Every turn, everyone picks one card from their hand "
		+ "at the same time and does one thing with it:\n"
		+ "- Build it: pay its cost and add it to your city.\n"
		+ "- Build a wonder stage: pay the cost printed on your board, not the card's. The card "
		+ "goes under the board, face down.\n"
		+ "- Sell it: discard it face down and take 3 coins. You can always do this.\n"
		+ "Then the hands are passed on: to the left in Ages I and III, to the right in Age II. "
		+ "On the sixth turn you hold two cards; you play one and the other is discarded, for "
		+ "nothing (Babylon's Night side may play it instead).\n"
		+ "Your city can never hold two cards of the same name. Wonder stages are built in order, "
		+ "left to right, in any age you like, or not at all."],
	["Paying for a card",
		"Some cards are free and some cost coins, paid to the bank. Most cost resources.\n"
		+ "Resources are never spent. Whatever your city makes, it makes again every turn: your "
		+ "board's own resource, your brown and grey cards, and some yellow cards and wonder "
		+ "stages. Building only asks whether your city makes enough this turn, and each symbol "
		+ "counts once per turn. A card showing two resources split by a slash makes one of "
		+ "them, your choice each turn.\n"
		+ "A card can also be free through a chain: see the Chains page."],
	["Buying from your neighbours",
		"If your city is short of a resource, buy it from a neighbour, the player directly on "
		+ "your left or right: 2 coins a resource, paid to that player. They lose nothing and "
		+ "can still use it.\n"
		+ "You may buy what their board makes and what their brown and grey cards make, never "
		+ "what their yellow cards or wonder stages make. Some yellow cards cut the price to 1 "
		+ "coin. Coins a neighbour pays you cannot be spent on the same turn.\n"
		+ "When there is more than one way to pay, the game asks whom to buy from."],
	["War",
		"At the end of each age, your shields (red cards, and some wonder stages) are compared "
		+ "with each neighbour's, one at a time:\n"
		+ "- More than theirs: a victory token, worth 1 point in Age I, 3 in Age II, 5 in Age III.\n"
		+ "- Fewer: a defeat token, worth -1 in every age.\n"
		+ "- Equal: nothing."],
	["Scoring",
		"At the end of Age III, points come from seven places:\n"
		+ "- Military: your victory and defeat tokens.\n"
		+ "- Treasury: 1 point for every 3 coins.\n"
		+ "- Wonder: the points on the stages you built.\n"
		+ "- Civilian: the points on your blue cards.\n"
		+ "- Science: your green cards, below.\n"
		+ "- Commercial: what your yellow cards of Age III score.\n"
		+ "- Guilds: what your purple cards score, often counting your neighbours' cities.\n"
		+ "The crown beside each player's coins and shields is their score if the game ended "
		+ "right now, counted the same way. Open a player's board to see it column by column."],
	["Science",
		"Green cards carry one of three symbols: the tablet, the compass and the gear. They "
		+ "score two ways, added together:\n"
		+ "- Each kind of symbol scores its count multiplied by itself: 1, 4, 9, 16 ...\n"
		+ "- Each set of all three different symbols scores 7 more.\n"
		+ "Three tablets, two compasses and a gear score 9 + 4 + 1 + 7 = 21. A symbol of your "
		+ "choice (the Scientists Guild, Babylon's wonder) is counted as whichever scores best."],
	["The colours of the cards",
		"- Brown: raw materials (wood, stone, clay, ore).\n"
		+ "- Grey: manufactured goods (glass, cloth, papyrus).\n"
		+ "- Blue: victory points.\n"
		+ "- Yellow: coins, resources for your own use, cheaper trading, and in Age III points.\n"
		+ "- Red: shields, for war.\n"
		+ "- Green: science.\n"
		+ "- Purple: the guilds, Age III only, scoring points by what you and your neighbours "
		+ "built."],
]

## The *Chains* page's opening words, above the list.
const CHAINS_INTRO := "If your city already holds the card on the left, you may build the card " \
	+ "on the right for free: no resources and no coins. You can still pay its cost instead. A " \
	+ "chain may skip an age, so an Age I card can make an Age III card free, and some cards open " \
	+ "two chains. A chain never lets you build a card you already have."


## The *Leaders* page's sections (LD8b): the expansion in short, from docs/04.
const LEADERS_SECTIONS: Array = [
	["Leaders", "An expansion, switched on when a game is made. Everyone starts with 6 coins "
		+ "instead of 3, and each of you leads your city with famous people from history. "
		+ "A leader is paid for in coins only, never in resources."],
	["Choosing your leaders", "Before Age I, everyone is dealt 4 leaders. Keep one and pass "
		+ "the rest to your right, until each of you holds 4. Nobody sees another's."],
	["Recruiting", "At the start of each age, choose one of your leaders and:\n"
		+ "- recruit it, paying its cost: it joins your city face up and works from then on;\n"
		+ "- build a wonder stage with it, as with any card; or\n"
		+ "- sell it for 3 coins.\n"
		+ "In Age III you have two left: play one, and the other goes back in the box."],
	["Scoring", "Leaders add a line to the score: the points your recruited leaders give. "
		+ "A leader is no colour: Caesar's shields count, but he is not a red card."],
	["Roma and Abu Simbel", "Two wonders that come only with Leaders. Roma produces nothing, "
		+ "but makes leaders cheap -- free on its Day side -- and on its Night side lets you "
		+ "draw and recruit more of them. Abu Simbel buries a recruited leader face down: its "
		+ "effect ends, and it scores twice its printed cost at the end of the game."],
]

## Above every leader on the page.
const LEADERS_INTRO := "Every leader in the game, with its cost and what it does."


static func heading(index: int) -> String:
	return SECTIONS[index][0] as String


static func body(index: int) -> String:
	return SECTIONS[index][1] as String


static func section_count() -> int:
	return SECTIONS.size()


static func leaders_heading(index: int) -> String:
	return LEADERS_SECTIONS[index][0] as String


static func leaders_body(index: int) -> String:
	return LEADERS_SECTIONS[index][1] as String


static func leaders_section_count() -> int:
	return LEADERS_SECTIONS.size()
