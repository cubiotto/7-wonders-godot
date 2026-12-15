class_name OnlineScreen
extends Control

## *Play online* (session ON5): connect to the server, make a table or join
## one by its code, wait in the lobby, and start. When the game starts the
## screen hands its connection to a `RemoteMatch` and the game screen takes
## over, exactly as the new-game screen hands over a local game.
##
## Three boxes, one shown at a time:
##
##   * **Connect** -- skipped when there is a server to go to: the built-in one
##     or the one set in Settings (`ServerAddress`, ON7b); otherwise the server's
##     address, remembered, and the name chosen at
##     first launch (`Settings.online_address`, `player_name`; the name is changed in Settings).
##   * **Choose** -- make a table (players, turn timer) or join by code.
##   * **Lobby** -- the room code to tell your friends, every seat, and for
##     the host a choice per seat (open, or an AI at a level) and *Start*.
##
## Everything the server says comes through `take()`, which the tests call
## directly with messages -- the screen is checked without a socket.

const Log := preload("res://Scripts/Autoload/logger.gd")
const GAME_SCENE := preload("res://Scenes/Game/game.tscn")
const MAIN_MENU_PATH := "res://Scenes/Main/main_menu.tscn"

## How long to wait for the server to answer before saying it cannot be reached.
const CONNECT_SECONDS := 8.0
const TIMER_CHOICES: Array[int] = [60, 120, 0]
const SEAT_CHOICES: PackedStringArray = ["open", "EASY", "MEDIUM", "HARD"]
const SEAT_NAMES: PackedStringArray = ["Open", "Easy AI", "Medium AI", "Hard AI"]

enum Stage { CONNECT, CONNECTING, CHOOSE, LOBBY }

## The game this screen handed over, once one started -- for the tests.
var started: RemoteMatch = null

## The last message sent, for the log and the tests.
var last_sent := ""

var _client: NetClient = null
## The server's WebSocket address, for reconnecting during the game (ON6).
var _url := ""
var _stage := Stage.CONNECT
var _connect_started := 0.0
var _table := {}

@onready var _title: Label = %Title
@onready var _connect_box: Control = %ConnectBox
@onready var _choose_box: Control = %ChooseBox
@onready var _lobby_box: Control = %LobbyBox
@onready var _address: LineEdit = %Address
@onready var _playing_as: Label = %PlayingAs
@onready var _players: OptionButton = %Players
@onready var _timer: OptionButton = %Timer
@onready var _leaders: CheckButton = %Leaders
@onready var _code: LineEdit = %Code
@onready var _table_code: Label = %TableCode
@onready var _seats: VBoxContainer = %Seats
@onready var _start: Button = %Start
@onready var _message: Label = %Message


func _ready() -> void:
	var remembered := Settings.current()
	_address.text = ServerAddress.chosen(remembered.online_address)
	_playing_as.text = "Playing as %s -- change it in Settings" % remembered.player_name
	# The last table played, so rejoining after the app was closed is one tap (ON6).
	_code.text = remembered.online_table
	for count in range(Enums.MIN_PLAYERS, Enums.MAX_PLAYERS + 1):
		_players.add_item("%d players" % count, count)
	_players.select(_players.get_item_index(4))
	for seconds in TIMER_CHOICES:
		_timer.add_item("%d s a turn" % seconds if seconds > 0 else "No time limit", seconds)
	# A table with Leaders (LD8c), on if the last game made here had them.
	_leaders.button_pressed = remembered.leaders
	%Connect.pressed.connect(_on_connect)
	%Back.pressed.connect(_on_back)
	%Create.pressed.connect(_on_create)
	%Join.pressed.connect(_on_join)
	%Disconnect.pressed.connect(_on_disconnect)
	%Leave.pressed.connect(_on_leave)
	_start.pressed.connect(func() -> void: _send(TableProtocol.start_message()))
	_code.text_changed.connect(func(text: String) -> void:
		_code.text = text.to_upper()
		_code.caret_column = _code.text.length())
	_show(Stage.CONNECT)
	# Straight to the server (ON7b): the connect box shows only if that fails,
	# or there is no server to go to.
	if not ServerAddress.url_for(_address.text).is_empty():
		_on_connect()


func _process(_delta: float) -> void:
	if _client == null:
		return
	var now := Time.get_ticks_msec() / 1000.0
	var messages := _client.poll()
	if _stage == Stage.CONNECTING:
		if _client.is_open():
			_show(Stage.CHOOSE)
		elif _client.is_closed() or now - _connect_started > CONNECT_SECONDS:
			_hang_up("The server at %s did not answer. Is it running, and the address right?" % _address.text)
			return
	elif _client.is_closed():
		_hang_up("The connection to the server was lost.")
		return
	for received in messages:
		if take(received, now):
			return


## One message from the server. True when it started the game and this
## screen has handed over.
func take(received: Protocol.Received, now: float) -> bool:
	if not received.is_ok():
		_say("A message from the server could not be read: " + received.reason)
		return false
	match received.type:
		TableProtocol.TYPE_TABLE:
			_table = received.table
			_show_lobby()
		TableProtocol.TYPE_CLOSED:
			_table = {}
			_show(Stage.CHOOSE)
			_say(GameController.sentence(received.refusal) + ".")
		Protocol.TYPE_REFUSED:
			_say(GameController.sentence(received.refusal) + ".")
		Protocol.TYPE_VIEW:
			_begin(received, now)
			return true
	return false


func stage() -> Stage:
	return _stage


# --- the buttons --------------------------------------------------------------

func _on_connect() -> void:
	var url := ServerAddress.url_for(_address.text)
	if url.is_empty():
		_say("That is not a server address. Try something like 192.168.1.5 or 192.168.1.5:7777.")
		return
	if TableProtocol.name_problem(_player_name()) != "":
		_say("Choose your name in Settings first.")
		return
	var remembered := Settings.current()
	var typed := _address.text.strip_edges()
	# The built-in server is not an override: kept as "", it follows the game's own.
	remembered.online_address = "" if typed == ServerAddress.built_in else typed
	remembered.save()
	_url = url
	_client = NetClient.new()
	if _client.connect_to(url) != OK:
		_hang_up("Could not start connecting to %s." % url)
		return
	Log.info("online: connecting to %s" % url)
	_connect_started = Time.get_ticks_msec() / 1000.0
	_show(Stage.CONNECTING)


func _on_create() -> void:
	var seats: Array[String] = []
	for index in _players.get_selected_id() - 1:
		seats.append(TableProtocol.OPEN)
	_send(TableProtocol.create_message(_player_name(), _players.get_selected_id(),
		_timer.get_selected_id(), seats, Settings.current().device_key(), _leaders.button_pressed))


func _on_join() -> void:
	if not TableProtocol.is_code(_code.text):
		_say("A room code is four letters, like KPRT.")
		return
	_send(TableProtocol.join_message(_code.text, _player_name(), Settings.current().device_key()))


func _on_leave() -> void:
	_send(TableProtocol.leave_message())
	_table = {}
	_show(Stage.CHOOSE)


func _on_disconnect() -> void:
	_hang_up("")


func _on_back() -> void:
	if _client != null:
		_client.close()
	get_tree().change_scene_to_packed.call_deferred(load(MAIN_MENU_PATH))


# --- drawing ------------------------------------------------------------------

func _show(next: Stage) -> void:
	_stage = next
	_connect_box.visible = next == Stage.CONNECT or next == Stage.CONNECTING
	_choose_box.visible = next == Stage.CHOOSE
	_lobby_box.visible = next == Stage.LOBBY
	%Connect.disabled = next == Stage.CONNECTING
	_title.text = "Play online" if next != Stage.LOBBY else "Table %s" % _table.get("code", "")
	_say("Connecting..." if next == Stage.CONNECTING else "")


## The lobby, from `_table`: the code, and a row per seat -- yours marked,
## people by name, and for the host a choice on every seat but a person's.
func _show_lobby() -> void:
	if _stage != Stage.LOBBY:
		_show(Stage.LOBBY)
	_title.text = "Table %s" % _table["code"]
	var timer: int = _table["timer"]
	_table_code.text = "Tell your friends the code %s.   %s%s" % [_table["code"],
		"%d s a turn" % timer if timer > 0 else "No time limit",
		"   With Leaders" if _table.get("leaders", false) else ""]
	for child in _seats.get_children():
		_seats.remove_child(child)
		child.free()
	var is_host: bool = _table["you"] == 0
	var any_open := false
	for index in (_table["seats"] as Array).size():
		var seat: Dictionary = _table["seats"][index]
		any_open = any_open or seat["kind"] == TableProtocol.KIND_OPEN
		_seats.add_child(_seat_row(index, seat, is_host))
	_start.visible = is_host
	_start.disabled = any_open
	if is_host and any_open:
		_say("Waiting for players. Set an empty seat to an AI to fill it.")
	elif not is_host:
		_say("Waiting for the host to start.")
	else:
		_say("")


func _seat_row(index: int, seat: Dictionary, is_host: bool) -> Control:
	var row := HBoxContainer.new()
	var number := Label.new()
	number.custom_minimum_size = Vector2(120, 0)
	number.text = "Seat %d" % (index + 1)
	row.add_child(number)
	if seat["kind"] == TableProtocol.KIND_HUMAN or not is_host:
		var who := Label.new()
		who.text = _seat_text(index, seat)
		row.add_child(who)
		return row
	var choice := OptionButton.new()
	choice.custom_minimum_size = Vector2(240, 48)
	for item in SEAT_NAMES.size():
		choice.add_item(SEAT_NAMES[item], item)
	var current: String = TableProtocol.OPEN if seat["kind"] == TableProtocol.KIND_OPEN else seat["level"]
	choice.select(SEAT_CHOICES.find(current))
	choice.item_selected.connect(func(item: int) -> void:
		_send(TableProtocol.seat_message(index, SEAT_CHOICES[item])))
	row.add_child(choice)
	return row


func _seat_text(index: int, seat: Dictionary) -> String:
	match seat["kind"]:
		TableProtocol.KIND_HUMAN:
			var text: String = seat["name"]
			if index == _table["you"]:
				text += " (you)"
			if index == 0:
				text += " -- host"
			return text + (" -- away" if seat["away"] else "")
		TableProtocol.KIND_AI:
			return SEAT_NAMES[SEAT_CHOICES.find(seat["level"])]
	return "Open"


func _say(text: String) -> void:
	_message.text = text


# --- handing over ---------------------------------------------------------------

func _send(text: String) -> void:
	last_sent = text
	if _client != null:
		_client.send(text)


func _hang_up(why: String) -> void:
	if _client != null:
		_client.close()
	_client = null
	_table = {}
	_show(Stage.CONNECT)
	_say(why)


## The game has started: its first view came. The connection goes with the
## game; this screen goes.
func _begin(received: Protocol.Received, now: float) -> void:
	var remote := RemoteMatch.joined(_client, received.view, _table, received.seconds_left, now)
	started = remote
	_client = null
	# If the connection drops mid-game, the game rejoins by itself (ON6).
	var url := _url
	var settings := Settings.current()
	remote.rejoin_with(func() -> NetClient: return connection_to(url), _player_name(), settings.device_key())
	settings.online_table = remote.code()
	settings.save()
	Log.info("online: the game at table %s started" % remote.code())
	var game: GameController = GAME_SCENE.instantiate()
	game.join_online(remote)
	if is_inside_tree():
		_switch_to.call_deferred(game)
	else:
		game.free()


## A new connection to `url`, already connecting; the reconnecting game's
## way to the server.
static func connection_to(url: String) -> NetClient:
	var client := NetClient.new()
	client.connect_to(url)
	return client


func _switch_to(next: Node) -> void:
	var tree := get_tree()
	tree.root.add_child(next)
	tree.current_scene = next
	queue_free()


func _player_name() -> String:
	return Settings.current().player_name.strip_edges()
