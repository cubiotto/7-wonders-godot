class_name TableStore
extends RefCounted

## The server's started tables on disk, one file each (session ON6), so a
## restart -- the PC rebooted, the window closed -- picks every game up where
## it was. `user://server/tables/KPRT.json` on the owner's PC.
##
## A file is `Table.to_dict()`: the seats, names, device keys and levels, and
## the game as a `SavedGame` (the seed and every decision, about 2 KB). The
## `Lobby` writes a table's file whenever its game makes a decision, and
## removes it when the game ends or the table is dropped.
##
## **Never half a file**, as `SaveStore`: written beside and renamed over.
## **A file that does not read is set aside**, renamed `.bad`, so it is
## reported once and never stops the server starting.
##
## The folder is handed in, so the tests work in a scratch folder.

const DEFAULT_DIR := "user://server/tables"
const EXTENSION := ".json"
const TEMP_SUFFIX := ".tmp"
const BAD_SUFFIX := ".bad"

var dir := DEFAULT_DIR
## What the last `read_all()` set aside, and why: one line per file.
var problems: Array[String] = []
## Why the last `from_dict()` gave null.
var error := ""


func _init(p_dir := DEFAULT_DIR) -> void:
	dir = p_dir


func path(code: String) -> String:
	return dir.path_join(code + EXTENSION)


## Writes `table`'s file. False, and the old file untouched, if anything fails.
func write(table: Table) -> bool:
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		return false
	var temp := path(table.code) + TEMP_SUFFIX
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(table.to_dict()))
	file.close()
	return DirAccess.rename_absolute(temp, path(table.code)) == OK


func delete(code: String) -> void:
	if FileAccess.file_exists(path(code)):
		DirAccess.remove_absolute(path(code))


## Every table on disk, rebuilt, each person away until they rejoin. A file
## that does not read, or whose game does not replay, is renamed `.bad` and
## its reason added to `problems`.
func read_all(now: float) -> Array[Table]:
	problems.clear()
	var tables: Array[Table] = []
	if not DirAccess.dir_exists_absolute(dir):
		return tables
	for file_name in DirAccess.get_files_at(dir):
		if not file_name.ends_with(EXTENSION):
			continue
		var file_path := dir.path_join(file_name)
		var json := JSON.new()
		var table: Table = null
		var why := ""
		if json.parse(FileAccess.get_file_as_string(file_path)) != OK:
			why = "not JSON"
		else:
			table = from_dict(json.data, now)
			why = error
		if table == null or table.code + EXTENSION != file_name:
			problems.append("%s: %s" % [file_name, why if why != "" else "named for another table"])
			DirAccess.rename_absolute(file_path, file_path + BAD_SUFFIX)
			continue
		tables.append(table)
	return tables



## A table from `to_dict()`'s data, checked field by field, or null with the
## reason in `error`. Nothing in the file is trusted: it is read, never run.
func from_dict(data: Variant, now: float) -> Table:
	error = ""
	if not data is Dictionary:
		return _no("not an object")
	var d: Dictionary = data
	if not TableProtocol.is_code(d.get("code")):
		return _no("no room code")
	if not (d.get("timer") is float or d.get("timer") is int) or not TableProtocol.TIMERS.has(int(d["timer"])):
		return _no("no timer")
	for key: String in ["kinds", "names", "levels", "keys"]:
		if not d.get(key) is Array:
			return _no("no %s" % key)
	var count: int = (d["kinds"] as Array).size()
	if count < Enums.MIN_PLAYERS or count > Enums.MAX_PLAYERS:
		return _no("%d seats" % count)
	for key: String in ["names", "levels", "keys"]:
		if (d[key] as Array).size() != count:
			return _no("%s for %d seats, not %d" % [key, (d[key] as Array).size(), count])
	var kinds: Array[Table.Kind] = []
	var names: Array[String] = []
	var levels: Array[int] = []
	var keys: Array[String] = []
	var humans: Array[int] = []
	for seat in count:
		var kind: Variant = d["kinds"][seat]
		if not kind in ["HUMAN", "AI"]:
			return _no("seat %d is %s" % [seat, kind])
		kinds.append(Table.Kind[kind])
		if kind == "HUMAN":
			humans.append(seat)
			if TableProtocol.name_problem(d["names"][seat]) != "":
				return _no("seat %d has no name" % seat)
		var level: Variant = d["levels"][seat]
		if not (level is float or level is int) or not AiPlayer.Difficulty.values().has(int(level)):
			return _no("seat %d has no level" % seat)
		var key: Variant = d["keys"][seat]
		if not (key is String and (key == "" or TableProtocol.is_key(key))):
			return _no("seat %d's key is not one" % seat)
		names.append(str(d["names"][seat]))
		levels.append(int(level))
		keys.append(key)
	var saved := SavedGame.from_dict(d.get("game"))
	if saved == null:
		return _no("the game is not a save")
	if saved.player_count != count or saved.human_seats != humans or saved.levels != levels:
		return _no("the game's seats are not the table's")
	var game := saved.restore()
	if game == null:
		return _no("the game does not replay: " + saved.error)
	return Table.restored(d["code"], int(d["timer"]), kinds, names, levels, keys, game, now)


func _no(why: String) -> Table:
	error = why
	return null
