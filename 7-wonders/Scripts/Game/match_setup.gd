class_name MatchSetup
extends RefCounted

## What the new-game screen asks for, handed to the game when it starts.
##
## One difficulty for every AI seat for now. docs/14 asks for one per seat,
## which `Match` already supports -- `levels()` is the only thing that would
## change -- and the screen that sets it can grow into that later.

var player_count := 4
var human_seat := 0
var difficulty: AiPlayer.Difficulty = AiPlayer.Difficulty.MEDIUM
## Played with the Leaders expansion (LD8a).
var leaders := false

## -1 picks one when the game starts. Whatever is picked is kept, and logged,
## because a seed and the human's moves are a complete record of a game.
var seed_value := -1


## A difficulty for every seat. The human's entry is ignored by `Match`.
func levels() -> Array:
	var all := []
	for seat in player_count:
		all.append(difficulty)
	return all


## The seed this game uses, choosing one the first time if none was given.
## Random here, in the Game layer, and never in Core: Core is handed the seed
## and is deterministic from there.
func resolved_seed() -> int:
	if seed_value < 0:
		seed_value = randi() % 1_000_000
	return seed_value


func create() -> Match:
	return Match.create_table(player_count, [human_seat], levels(), resolved_seed(), leaders)
