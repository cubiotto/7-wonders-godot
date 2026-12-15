class_name GameVersion
extends RefCounted

## The game's version: the one place it is written (2026-09-28, the owner:
## "this will be our first version of this game"). The settings screen shows
## it; `tools/android.sh` and `tools/windows.sh` read it from this file to
## stamp the builds and name them; `CHANGELOG.md`, at the repository root,
## says what each version changed.
##
## MAJOR.MINOR.PATCH: PATCH for fixes, MINOR for anything new a player
## notices, MAJOR for a change that breaks what came before -- a save or an
## online game an older build cannot follow. Raise it, add the changelog
## entry, and build, in that order.
##
## Separate from `Protocol.VERSION`, which counts changes to the online
## messages only: two builds may differ in version and still play together.

const VERSION := "3.0.0"
## The day this version was built for players.
const RELEASED := "2026-11-01"


## "Version 1.0.0 (2026-09-28)", as the settings screen shows it.
static func text() -> String:
	return "Version %s (%s)" % [VERSION, RELEASED]


## The whole number Android needs to tell a newer build from an older one:
## 1.2.3 is 10203. Each part must stay under 100.
static func code() -> int:
	return code_of(VERSION)


## `code()` for any version: "1.2.3" is 10203.
static func code_of(version: String) -> int:
	var parts := version.split(".")
	return int(parts[0]) * 10000 + int(parts[1]) * 100 + int(parts[2])
