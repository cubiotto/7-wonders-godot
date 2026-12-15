class_name SaveStore
extends RefCounted

## The one saved game on disk: `user://saves/current.json` (session PL2).
##
## One game at a time, by the owner's choice: the game saves itself after
## every decision, the menu offers *Continue* while the file exists, and the
## file goes when the game ends.
##
## **Never half a save.** A save is written beside the old one and renamed
## over it, so a crash mid-write leaves the previous turn's file whole.
## Verified on 4.7.2 on Windows: `DirAccess.rename_absolute()` replaces an
## existing file and leaves no temporary behind.
##
## Every function takes the folder, defaulting to the real one, so the tests
## work in a scratch folder and can never touch the player's game.

const DEFAULT_DIR := "user://saves"
const FILE_NAME := "current.json"
const TEMP_SUFFIX := ".tmp"


static func path(dir := DEFAULT_DIR) -> String:
	return dir.path_join(FILE_NAME)


static func exists(dir := DEFAULT_DIR) -> bool:
	return FileAccess.file_exists(path(dir))


## Writes `saved` as the one save. False, and the old file untouched, if
## anything fails.
static func write(saved: SavedGame, dir := DEFAULT_DIR) -> bool:
	if DirAccess.make_dir_recursive_absolute(dir) != OK:
		return false
	var temp := path(dir) + TEMP_SUFFIX
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(saved.to_dict(), "\t"))
	file.close()
	return DirAccess.rename_absolute(temp, path(dir)) == OK


## The save on disk, or null when there is none or it is not one -- damaged,
## hand-edited, or of a format this build does not read. Whether it still
## *replays* is `SavedGame.restore()`'s question.
static func read(dir := DEFAULT_DIR) -> SavedGame:
	if not exists(dir):
		return null
	# `JSON.parse()` rather than `parse_string()`: the same result, but a
	# damaged file is an error code here rather than an engine error printed
	# on every launch.
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path(dir))) != OK:
		return null
	return SavedGame.from_dict(json.data)


## Removes the save, if there is one.
static func delete(dir := DEFAULT_DIR) -> void:
	if exists(dir):
		DirAccess.remove_absolute(path(dir))
