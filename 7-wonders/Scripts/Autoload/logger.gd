extends Node

## Session log for the Game and UI layers.
##
## Registered as the `Logger` autoload (Project Settings -> Globals), so any
## scene script can call `Logger.info("...")`. Entries go to `user://logs/`,
## one file per session, with the oldest sessions pruned.
##
## Core does not call this. `Scripts/Core/` returns an event list and the Game
## layer logs it -- that is what keeps a whole game replayable from its log and
## keeps Core testable with no engine around it. See CLAUDE.md section 11.
##
## Two deliberate shapes, both forced by the engine rather than chosen:
##
## There is no `class_name`. A global class and an autoload of the same name is
## a parse error in 4.7 -- "Class "Logger" hides an autoload singleton" -- and
## the autoload name is the one the game calls.
##
## Every member is static. A script started with `--script`, which is how the
## test suite runs, never gets autoload *names* registered as identifiers: the
## autoload node is created under the root, but `Logger.info()` will not
## compile there. Statics let the suite reach this code through `preload()`
## instead, and because static state belongs to the script rather than to any
## instance, what the tests exercise is exactly what the running game uses.

enum Level { DEBUG, INFO, WARN, ERROR }

## Where sessions are written. Never inside `res://` -- anything there is baked
## into the exported game.
const LOG_DIR := "user://logs"

## How many session files survive. Older ones are deleted as each new session
## opens, so the folder cannot grow without bound.
const SESSIONS_KEPT := 10

## Every session file starts with this, and pruning neither counts nor deletes
## a file that does not. That is not tidiness: Godot keeps its own `godot.log`
## in `user://logs/` as well, so a prune that went by extension alone would let
## a file we did not write take a slot from a session we did -- and would
## delete any foreign log that happened to sort before ours.
const SESSION_PREFIX := "7-wonders_"

const LEVEL_NAMES: PackedStringArray = ["DEBUG", "INFO", "WARN", "ERROR"]

static var _file: FileAccess = null
static var _path := ""
static var _dir := LOG_DIR
static var _min_level: Level = Level.DEBUG
static var _echo := true
static var _open_failed := false


# --- the calls the Game layer makes -------------------------------------------

static func debug(message: String) -> void:
	write(Level.DEBUG, message)


static func info(message: String) -> void:
	write(Level.INFO, message)


static func warn(message: String) -> void:
	write(Level.WARN, message)


static func error(message: String) -> void:
	write(Level.ERROR, message)


## The one that does the work. Opens a session on first use, so an entry
## written before `_ready()` -- or in a test, or in a tool script, where no
## autoload ever runs -- is still recorded rather than lost.
static func write(level: Level, message: String) -> void:
	if level < _min_level:
		return
	var entry := format_entry(level, message, _stamp())
	if _echo:
		print(entry)
	if _file == null and not _open_failed:
		# Re-opens wherever the last session was told to go, so a caller that
		# chose a directory keeps it.
		open_session(_dir)
	if _file != null:
		_file.store_line(entry)
		_file.flush()


# --- session lifecycle --------------------------------------------------------

## Starts a new session file and prunes old ones. Returns whether the file
## opened; a failure is reported once and then stops being retried, so a
## read-only filesystem cannot turn every log call into an error storm.
static func open_session(dir: String = LOG_DIR) -> bool:
	close_session()
	_dir = dir
	_open_failed = false
	if not DirAccess.dir_exists_absolute(dir):
		var made := DirAccess.make_dir_recursive_absolute(dir)
		if made != OK:
			_fail("could not create %s (error %d)" % [dir, made])
			return false
	_path = _next_free_path(dir)
	_file = FileAccess.open(_path, FileAccess.WRITE)
	if _file == null:
		_fail("could not open %s (error %d)" % [_path, FileAccess.get_open_error()])
		return false
	# Straight to the file rather than through write(), so opening a session is
	# silent on the console.
	_file.store_line("=== session started %s ===" % _stamp_date())
	_file.flush()
	prune(dir, SESSIONS_KEPT)
	return true


static func close_session() -> void:
	if _file != null:
		_file.close()
		_file = null


static func is_open() -> bool:
	return _file != null


## The file this session is writing to, or "" when none is open.
static func session_path() -> String:
	return _path if _file != null else ""


## The directory sessions are being written to.
static func log_dir() -> String:
	return _dir


# --- configuration ------------------------------------------------------------

static func set_min_level(level: Level) -> void:
	_min_level = level


static func min_level() -> Level:
	return _min_level


## Whether entries are also printed to Godot's output. On for a running game;
## the test suite turns it off so a run stays greppable.
static func set_echo(enabled: bool) -> void:
	_echo = enabled


static func is_echoing() -> bool:
	return _echo


# --- formatting, kept pure so it can be tested without touching a disk ---------

static func level_name(level: Level) -> String:
	if level < 0 or level >= LEVEL_NAMES.size():
		return "?"
	return LEVEL_NAMES[level]


## `[14:03:11] INFO   built lumber_yard`. The date is in the file name, so the
## line carries only the time.
static func format_entry(level: Level, message: String, stamp: String) -> String:
	return "[%s] %-6s %s" % [stamp, level_name(level), message]


## Deletes the oldest session files until at most `keep` remain. Only files
## this Logger wrote are considered, and only they are ever deleted. Names
## carry a sortable timestamp, so sorting by name sorts by age. Returns how
## many were deleted.
static func prune(dir: String, keep: int) -> int:
	var logs: Array[String] = []
	for file_name: String in DirAccess.get_files_at(dir):
		if file_name.begins_with(SESSION_PREFIX) and file_name.ends_with(".log"):
			logs.append(file_name)
	logs.sort()
	var deleted := 0
	while logs.size() > maxi(keep, 0):
		if DirAccess.remove_absolute(dir.path_join(logs[0])) == OK:
			deleted += 1
		logs.remove_at(0)
	return deleted


# --- autoload lifecycle -------------------------------------------------------

func _ready() -> void:
	open_session()


func _exit_tree() -> void:
	close_session()


# --- internals ----------------------------------------------------------------

## A session per file means the name has to be unique. Two runs can start in
## the same second -- the test suite does it deliberately -- so a taken name
## gets a counter rather than clobbering the earlier session.
##
## The counter is `_002`, zero padded, for one reason: `prune()` finds the
## oldest files by sorting names, so name order has to match creation order.
## `_` sorts after `.`, which puts the uncountered first file before its
## successors, and the padding keeps `_002` before `_010`. An unpadded `-2`
## would sort after `-10` and prune would delete the wrong session.
##
## The counter continues past the highest name already taken rather than
## filling the first gap. Pruning frees old names, and reusing one would put a
## brand new session at the front of the sort order -- where the next prune
## would delete it as the oldest.
static func _next_free_path(dir: String) -> String:
	var stem := SESSION_PREFIX + _stamp_file()
	var highest := 0
	for file_name: String in DirAccess.get_files_at(dir):
		if not file_name.begins_with(stem) or not file_name.ends_with(".log"):
			continue
		var tail := file_name.substr(stem.length(), file_name.length() - stem.length() - 4)
		highest = maxi(highest, 1 if tail.is_empty() else tail.trim_prefix("_").to_int())
	if highest == 0:
		return dir.path_join(stem + ".log")
	return dir.path_join("%s_%03d.log" % [stem, highest + 1])


static func _stamp() -> String:
	var now := Time.get_datetime_dict_from_system()
	return "%02d:%02d:%02d" % [now.hour, now.minute, now.second]


static func _stamp_date() -> String:
	var now := Time.get_datetime_dict_from_system()
	return "%04d-%02d-%02d %02d:%02d:%02d" % [
		now.year, now.month, now.day, now.hour, now.minute, now.second]


static func _stamp_file() -> String:
	var now := Time.get_datetime_dict_from_system()
	return "%04d-%02d-%02d_%02d-%02d-%02d" % [
		now.year, now.month, now.day, now.hour, now.minute, now.second]


static func _fail(reason: String) -> void:
	_open_failed = true
	_file = null
	_path = ""
	push_error("Logger: " + reason)
