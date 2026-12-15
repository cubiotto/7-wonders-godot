class_name Enums
extends RefCounted

## Shared vocabulary for card and wonder data.
## Every other script refers to these rather than to raw strings.

enum CardColor { BROWN, GREY, BLUE, YELLOW, RED, GREEN, PURPLE }

## The source dataset calls CLAY "brick"; the rulebook calls it Clay.
## We follow the rulebook everywhere the player can see it.
enum ResourceType { CLAY, ORE, STONE, WOOD, GLASS, PAPYRUS, TEXTILE }

enum ScienceSymbol { TABLET, COMPASS, GEAR }

enum WonderSide { A, B }

enum ActionType { BUILD_STRUCTURE, BUILD_WONDER_STAGE, DISCARD_FOR_COINS }

enum Neighbour { LEFT, RIGHT }

## Which cities an effect looks at when it scores.
enum Scope { SELF, NEIGHBOURS, SELF_AND_NEIGHBOURS }

const RAW_MATERIALS: Array[ResourceType] = [
	ResourceType.CLAY, ResourceType.ORE, ResourceType.STONE, ResourceType.WOOD,
]

const MANUFACTURED_GOODS: Array[ResourceType] = [
	ResourceType.GLASS, ResourceType.PAPYRUS, ResourceType.TEXTILE,
]

const MIN_PLAYERS := 3
const MAX_PLAYERS := 7
const TURNS_PER_AGE := 6
const HAND_SIZE := 7
const COINS_PER_VICTORY_POINT := 3
const DISCARD_COIN_REWARD := 3
## "Each player begins the game with 3 value 1 coins" -- rulebook, Game Set-up.
const STARTING_COINS := 3
## With the Leaders expansion "each player receives 6 Coins at the beginning of
## the game (instead of 3)" -- Leaders rulebook, Setup.
const LEADERS_STARTING_COINS := 6
## Age III keeps only (players + 2) of the 10 guilds. Stated outright in the
## rulebook: 3 players 5 guilds, rising to 7 players 9 guilds.
const GUILDS_ABOVE_PLAYER_COUNT := 2

static func is_raw_material(type: ResourceType) -> bool:
	return type in RAW_MATERIALS


static func is_manufactured_good(type: ResourceType) -> bool:
	return type in MANUFACTURED_GOODS
