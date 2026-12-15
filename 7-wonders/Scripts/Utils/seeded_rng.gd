class_name SeededRng
extends RefCounted

## The only source of randomness the rules engine may use.
##
## Determinism is the point: the same seed and the same inputs must always
## produce an identical game. That is what makes a bug report reducible to a
## seed, and what lets the AI evaluate a position without the act of
## evaluating it changing the game.
##
## Never call the global `randi()`, `randf()` or `Array.shuffle()` inside
## Core. They draw on a process-wide generator that nothing here controls.

var _rng := RandomNumberGenerator.new()


func _init(rng_seed: int = 0) -> void:
	_rng.seed = rng_seed


func seed_value() -> int:
	return _rng.seed


## Both ends inclusive, as Godot's own randi_range is.
func randi_range(from: int, to: int) -> int:
	return _rng.randi_range(from, to)


## Fisher-Yates, in place. Written out rather than calling Array.shuffle(),
## which ignores this generator entirely and uses the global one.
func shuffle(array: Array) -> void:
	for i in range(array.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var swapped: Variant = array[i]
		array[i] = array[j]
		array[j] = swapped


## A generator that continues the same stream from this exact point, without
## advancing this one. The AI clones a position and rolls forward from it.
func clone() -> SeededRng:
	var copy := SeededRng.new()
	# Order matters: assigning `seed` resets `state`, so seed first.
	# Verified against 4.7.2 -- see docs/02-godot-conventions.md.
	copy._rng.seed = _rng.seed
	copy._rng.state = _rng.state
	return copy
