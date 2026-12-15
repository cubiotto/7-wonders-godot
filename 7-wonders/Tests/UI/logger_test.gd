class_name LoggerTest
extends RefCounted

## The Logger is reached here through its script, not through the `Logger`
## autoload name, and that is not a convenience -- it is the only thing that
## works. A script started with `--script`, which is how this suite runs, is
## compiled before autoload names become identifiers: the autoload node does
## get created under the root, but `Logger.info()` in this file would fail with
## "Identifier not found: Logger". Verified against 4.7.2.
##
## Because every member of the Logger is static, the state reached this way is
## the same state the autoload instance uses. There is no second copy, and
## nothing here is a stand-in for what the game does.

const Log := preload("res://Scripts/Autoload/logger.gd")

## Sessions written by these tests. Never `user://logs` -- pruning deletes
## files, and a test has no business deleting a real session.
const TEST_DIR := "user://test_logs"
const PRUNE_DIR := "user://test_logs_prune"


func run(t) -> void:
	var echo_before: bool = Log.is_echoing()
	var level_before: int = Log.min_level()
	Log.set_echo(false)
	Log.set_min_level(Log.Level.DEBUG)

	_test_levels(t)
	_test_formatting(t)
	_test_session_lifecycle(t)
	_test_entries_reach_the_file(t)
	_test_min_level_filters(t)
	_test_lazy_open(t)
	_test_session_names_are_unique_and_ordered(t)
	_test_prune(t)
	_test_sessions_are_capped(t)
	_test_missing_directory_is_created(t)
	_test_core_does_not_log(t)

	Log.close_session()
	_erase_dir(TEST_DIR)
	_erase_dir(PRUNE_DIR)
	Log.set_echo(echo_before)
	Log.set_min_level(level_before)


func _test_levels(t) -> void:
	t.section("logger: levels")

	# Filtering is a `<` on the enum, so the declared order is load-bearing.
	t.check(Log.Level.DEBUG < Log.Level.INFO, "DEBUG sorts below INFO")
	t.check(Log.Level.INFO < Log.Level.WARN, "INFO sorts below WARN")
	t.check(Log.Level.WARN < Log.Level.ERROR, "WARN sorts below ERROR")

	t.check(Log.level_name(Log.Level.DEBUG) == "DEBUG", "DEBUG is named")
	t.check(Log.level_name(Log.Level.INFO) == "INFO", "INFO is named")
	t.check(Log.level_name(Log.Level.WARN) == "WARN", "WARN is named")
	t.check(Log.level_name(Log.Level.ERROR) == "ERROR", "ERROR is named")
	t.check(Log.level_name(-1) == "?", "a level below the enum does not crash")
	t.check(Log.level_name(99) == "?", "a level above the enum does not crash")


func _test_formatting(t) -> void:
	t.section("logger: entry format")

	t.check(Log.format_entry(Log.Level.INFO, "built lumber_yard", "14:03:11")
			== "[14:03:11] INFO   built lumber_yard",
		"an INFO entry is stamp, padded level, message")
	t.check(Log.format_entry(Log.Level.ERROR, "no such card", "00:00:00")
			== "[00:00:00] ERROR  no such card",
		"the level column is the same width at every level")
	t.check(Log.format_entry(Log.Level.WARN, "x", "23:59:59").begins_with("[23:59:59]"),
		"the stamp is used verbatim")
	t.check(Log.format_entry(Log.Level.DEBUG, "a %s b", "01:02:03").ends_with("a %s b"),
		"a message is not re-formatted, so a stray %s is safe")


func _test_session_lifecycle(t) -> void:
	t.section("logger: opening and closing a session")

	_erase_dir(TEST_DIR)
	t.check(Log.open_session(TEST_DIR), "a session opens")
	t.check(Log.is_open(), "the session reports itself open")
	t.check(Log.session_path().begins_with(TEST_DIR), "it writes inside the directory it was given")
	t.check(Log.session_path().ends_with(".log"), "the session file is a .log")
	t.check(Log.log_dir() == TEST_DIR, "the directory is remembered")
	t.check(FileAccess.file_exists(Log.session_path()), "the file exists on disk at once")

	Log.close_session()
	t.check(not Log.is_open(), "a closed session reports itself closed")
	t.check(Log.session_path() == "", "a closed session has no path")


func _test_entries_reach_the_file(t) -> void:
	t.section("logger: entries reach the file, in order")

	_erase_dir(TEST_DIR)
	Log.open_session(TEST_DIR)
	var path: String = Log.session_path()
	Log.info("alpha")
	Log.warn("beta")
	Log.error("gamma")
	Log.close_session()

	var lines := _lines(path)
	t.check(lines.size() == 4, "a header and three entries were written")
	t.check(lines[0].begins_with("=== session started"), "the file opens with a session header")
	t.check(lines[1].contains("INFO") and lines[1].contains("alpha"), "the INFO entry is there")
	t.check(lines[2].contains("WARN") and lines[2].contains("beta"), "the WARN entry is there")
	t.check(lines[3].contains("ERROR") and lines[3].contains("gamma"), "the ERROR entry is there")

	# Every entry is flushed as it is written, so a crash keeps what came
	# before it. Reading the file while the session is still open proves it.
	Log.open_session(TEST_DIR)
	var live_path: String = Log.session_path()
	Log.info("written but not closed")
	t.check(_read(live_path).contains("written but not closed"),
		"an entry is on disk before the session closes")
	Log.close_session()


func _test_min_level_filters(t) -> void:
	t.section("logger: the minimum level filters")

	_erase_dir(TEST_DIR)
	Log.open_session(TEST_DIR)
	var path: String = Log.session_path()
	Log.set_min_level(Log.Level.WARN)
	t.check(Log.min_level() == Log.Level.WARN, "the minimum level reads back")
	Log.debug("dropped debug")
	Log.info("dropped info")
	Log.warn("kept warn")
	Log.error("kept error")
	Log.close_session()

	var text := _read(path)
	t.check(not text.contains("dropped debug"), "a DEBUG entry below the minimum is dropped")
	t.check(not text.contains("dropped info"), "an INFO entry below the minimum is dropped")
	t.check(text.contains("kept warn"), "a WARN entry at the minimum is kept")
	t.check(text.contains("kept error"), "an ERROR entry above the minimum is kept")

	Log.set_min_level(Log.Level.DEBUG)
	Log.open_session(TEST_DIR)
	var second: String = Log.session_path()
	Log.debug("now kept")
	Log.close_session()
	t.check(_read(second).contains("now kept"), "lowering the minimum lets DEBUG through again")


func _test_lazy_open(t) -> void:
	t.section("logger: logging with no session open starts one")

	_erase_dir(TEST_DIR)
	Log.open_session(TEST_DIR)
	Log.close_session()
	t.check(not Log.is_open(), "no session is open")

	Log.info("opened on demand")
	t.check(Log.is_open(), "writing opened a session")
	t.check(Log.log_dir() == TEST_DIR, "it reopened in the directory last chosen, not the default")
	var path: String = Log.session_path()
	Log.close_session()
	t.check(_read(path).contains("opened on demand"), "the entry that triggered the open was kept")


func _test_session_names_are_unique_and_ordered(t) -> void:
	t.section("logger: session files do not collide")

	_erase_dir(TEST_DIR)
	var paths: Array[String] = []
	# Well inside one second, which is the resolution of the name stamp, so
	# every one of these collides on the timestamp alone.
	for i in 4:
		Log.open_session(TEST_DIR)
		paths.append(Log.session_path())
	Log.close_session()

	var unique := {}
	for path: String in paths:
		unique[path] = true
	t.check(unique.size() == paths.size(), "four sessions in one second got four distinct names")

	var sorted_copy := paths.duplicate()
	sorted_copy.sort()
	t.check(sorted_copy == paths,
		"the names sort into the order they were created, which is what prune relies on")
	t.check(_log_count(TEST_DIR) == 4, "all four files are on disk")


func _test_prune(t) -> void:
	t.section("logger: pruning keeps the newest sessions")

	_erase_dir(PRUNE_DIR)
	DirAccess.make_dir_recursive_absolute(PRUNE_DIR)
	for letter: String in ["a", "b", "c", "d", "e"]:
		_touch(PRUNE_DIR.path_join("%s%s.log" % [Log.SESSION_PREFIX, letter]))
	_touch(PRUNE_DIR.path_join("notes.txt"))
	# Godot's own log lands in `user://logs/` too, so pruning must not see it.
	# It is joined here by a log that sorts *before* the session prefix,
	# because `godot.log` alone proves nothing: 'g' sorts after '7', so it
	# survives as the newest file even when it is wrongly counted. A foreign
	# log at the front of the order is the one that gets deleted.
	_touch(PRUNE_DIR.path_join("godot.log"))
	_touch(PRUNE_DIR.path_join("0000-not-ours.log"))

	t.check(Log.prune(PRUNE_DIR, 3) == 2, "pruning five to three deleted two")
	var left := _session_names(PRUNE_DIR)
	t.check(left == PackedStringArray([
			Log.SESSION_PREFIX + "c.log",
			Log.SESSION_PREFIX + "d.log",
			Log.SESSION_PREFIX + "e.log"]),
		"the three newest survived and the two oldest went")
	t.check(FileAccess.file_exists(PRUNE_DIR.path_join("notes.txt")),
		"a file that is not a .log is left alone")
	t.check(FileAccess.file_exists(PRUNE_DIR.path_join("godot.log")),
		"Godot's own godot.log is left alone")
	t.check(FileAccess.file_exists(PRUNE_DIR.path_join("0000-not-ours.log")),
		"a foreign .log at the front of the sort order is not deleted either")

	t.check(Log.prune(PRUNE_DIR, 10) == 0, "pruning below the count deletes nothing")
	t.check(_log_count(PRUNE_DIR) == 3, "and leaves every file in place")

	t.check(Log.prune(PRUNE_DIR, 0) == 3, "pruning to zero deletes them all")
	t.check(_log_count(PRUNE_DIR) == 0, "nothing is left")


func _test_sessions_are_capped(t) -> void:
	t.section("logger: opening sessions cannot fill the disk")

	_erase_dir(TEST_DIR)
	var opens: int = Log.SESSIONS_KEPT + 4
	for i in opens:
		Log.open_session(TEST_DIR)
	Log.close_session()
	t.check(_log_count(TEST_DIR) == Log.SESSIONS_KEPT,
		"%d sessions left exactly SESSIONS_KEPT files" % opens)


func _test_missing_directory_is_created(t) -> void:
	t.section("logger: a missing log directory is created")

	var nested := TEST_DIR.path_join("nested/deeper")
	_erase_dir(nested)
	t.check(not DirAccess.dir_exists_absolute(nested), "the directory is not there to begin with")
	t.check(Log.open_session(nested), "a session opens anyway")
	t.check(DirAccess.dir_exists_absolute(nested), "the directory was created")
	Log.close_session()
	_erase_dir(nested)


func _test_core_does_not_log(t) -> void:
	t.section("logger: Core does not log")

	# CLAUDE.md section 11: the rules engine returns an event list and the Game
	# layer logs it. A Logger call inside Core would tie the engine to an
	# autoload and to a filesystem, and both are things Core is pure to avoid.
	var offenders: Array[String] = []
	for path: String in _scripts_under("res://Scripts/Core"):
		var code := _without_comments(FileAccess.get_file_as_string(path))
		if code.contains("Logger") or code.contains("logger.gd"):
			offenders.append(path)
	t.check(offenders.is_empty(), "no Core script mentions the Logger: " + ", ".join(offenders))
	t.check(_scripts_under("res://Scripts/Core").size() > 0,
		"and the scan actually found Core scripts to look at")


# --- helpers ------------------------------------------------------------------

func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path)


## Drops everything from the first `#` on each line. Core is allowed to talk
## about the Logger in a doc comment -- game_event.gd does, and should -- so
## the scan has to look at code rather than at prose. Crude about a `#` inside
## a string literal, which Core does not have and would only over-report.
func _without_comments(source: String) -> String:
	var kept := PackedStringArray()
	for line: String in source.split("\n"):
		var hash_at := line.find("#")
		kept.append(line if hash_at == -1 else line.substr(0, hash_at))
	return "\n".join(kept)


func _lines(path: String) -> PackedStringArray:
	var text := _read(path)
	return text.strip_edges().split("\n") if not text.strip_edges().is_empty() else PackedStringArray()


func _touch(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_line("x")
		file.close()


## Session files only -- deliberately not every `.log`, so a stray `godot.log`
## cannot make a count look right.
func _session_names(dir: String) -> PackedStringArray:
	var found := PackedStringArray()
	for name: String in DirAccess.get_files_at(dir):
		if name.begins_with(Log.SESSION_PREFIX) and name.ends_with(".log"):
			found.append(name)
	found.sort()
	return found


func _log_count(dir: String) -> int:
	return _session_names(dir).size()


func _erase_dir(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for name: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(name))
	for sub: String in DirAccess.get_directories_at(dir):
		_erase_dir(dir.path_join(sub))
	DirAccess.remove_absolute(dir)


func _scripts_under(dir_path: String) -> PackedStringArray:
	var found := PackedStringArray()
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return found
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		var full := dir_path.path_join(entry)
		if dir.current_is_dir():
			found.append_array(_scripts_under(full))
		elif entry.ends_with(".gd"):
			found.append(full)
		entry = dir.get_next()
	dir.list_dir_end()
	return found
