class_name ServerMain
extends Node

## The game started as a server (session ON4): no window worth drawing, no
## menu, just a `Lobby` behind a `NetServer`, polled every frame.
##
##   godot --headless --path 7-wonders -- --server [--port=7777]
##
## `Boot` hands over here when it sees `--server`, the same user-argument
## route X1's `--screen` takes. The owner's launcher (ON7b) will run exactly
## that line.
##
## Started games are kept in `user://server/tables/` (`TableStore`) and
## picked up again when the server next starts (ON6).

const Log := preload("res://Scripts/Autoload/logger.gd")

const SERVER_ARG := "--server"
const PORT_ARG_PREFIX := "--port="
const DEFAULT_PORT := 7777
## A server has nothing to draw; 30 polls a second answers any tap in time
## and keeps an idle server from spinning a CPU core.
const POLLS_PER_SECOND := 30

var _server: NetServer = null


## Whether the command line asks for the server.
static func wants_server(args: PackedStringArray) -> bool:
	return args.has(SERVER_ARG)


## The `--port=N` asked for, `DEFAULT_PORT` without one, or -1 when it is
## not a port.
static func port_from(args: PackedStringArray) -> int:
	for arg in args:
		if arg.begins_with(PORT_ARG_PREFIX):
			var text := arg.trim_prefix(PORT_ARG_PREFIX)
			if not text.is_valid_int() or int(text) < 1 or int(text) > 65535:
				return -1
			return int(text)
	return DEFAULT_PORT


func _ready() -> void:
	Engine.max_fps = POLLS_PER_SECOND
	var port := port_from(OS.get_cmdline_user_args())
	if port < 0:
		Log.error("server: %s must be a port from 1 to 65535" % PORT_ARG_PREFIX)
		get_tree().quit(1)
		return
	# The room codes and every game's seed; random here, in the Game layer.
	var lobby := Lobby.new(SeededRng.new(randi()))
	_restore(lobby, Time.get_ticks_msec() / 1000.0)
	_server = NetServer.new(lobby)
	var error := _server.listen(port)
	if error != OK:
		Log.error("server: cannot listen on port %d (%s)%s" % [port, error_string(error),
			" -- is a server already running?" if error == ERR_ALREADY_IN_USE else ""])
		get_tree().quit(1)
		return
	Log.info("server: ready on port %d" % port)


## The games the server was running when it last stopped (ON6), each
## waiting for its players to rejoin; from here on every started table is
## kept in `TableStore.DEFAULT_DIR`.
static func _restore(lobby: Lobby, now: float) -> void:
	var store := TableStore.new()
	var tables := store.read_all(now)
	for problem in store.problems:
		Log.warn("server: a saved table was set aside (%s)" % problem)
	for table in tables:
		Log.info("server: table %s restored at age %d, turn %d; waiting for its players"
			% [table.code, table.game().age(), table.game().turn()])
	lobby.restore(tables)
	lobby.store = store


func _process(_delta: float) -> void:
	if _server != null:
		_server.poll(Time.get_ticks_msec() / 1000.0)


func _exit_tree() -> void:
	if _server != null:
		_server.stop()
		Log.info("server: stopped")
