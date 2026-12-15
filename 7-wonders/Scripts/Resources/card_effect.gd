class_name CardEffect
extends Resource

## Base class for everything a card or wonder stage does.
##
## Subclasses carry data only. They are interpreted by Scripts/Core/ — an effect
## never acts on the game itself, so that the whole rules engine stays pure and
## testable. See docs/03-architecture.md.

## Short human-readable description, carried over from the source dataset.
## For display and debugging only; never parse this at runtime.
@export_multiline var description: String = ""
