extends SceneTree

## The online screens over real sockets, in a real tree (session ON5): what
## the suite cannot run -- the screen's own frame loop, its connecting, and
## its hand-over to the game screen.
##
##   "D:/Godot/Godot Engine/Godot_v4.7.2-stable_win64_console.exe" --headless \
##       --path "D:/Godot/Godot Projects/7 Wonders/7-wonders" \
##       --script "D:/Godot/Godot Projects/7 Wonders/tools/online_probe.gd"
##
## A server on 127.0.0.1. The online screen, as a player would use it: it
## connects by itself (to the server set in Settings, as to the built-in
## one), then *Create a table*. A second client joins
## by the code; the host sets the last seat to an AI in the lobby and presses
## *Start*. The probe passes when the game screen is the current scene,
## holding a `RemoteMatch` at that table with the host's hand drawn, and the
## host plays a whole game through it -- ages, score and all. Settings go to
## a scratch file, never the player's.

const TIME_LIMIT := 90.0

var _server: NetServer
var _guest := NetClient.new()
var _guest_view: SeatView = null
var _screen: OnlineScreen = null
var _stage := "connect"
var _started_at := 0.0
var _failures := 0
var _code := ""


func _initialize() -> void:
	Settings.use_file("user://test_scratch/online_probe_settings.cfg")
	Settings.current().player_name = "Host"
	_server = NetServer.new(Lobby.new(SeededRng.new(11)))
	if _server.listen(0, "127.0.0.1") != OK:
		_check(false, "the server listens")
		quit(1)
		return
	# The server the screen goes to by itself, as it goes to the built-in one (ON7b).
	Settings.current().online_address = "127.0.0.1:%d" % _server.port()
	_screen = load("res://Scenes/Main/online.tscn").instantiate()
	root.add_child(_screen)
	current_scene = _screen
	_started_at = _now()


func _process(_delta: float) -> bool:
	var now := _now()
	_server.poll(now)
	for received in _guest.poll():
		if received.type == Protocol.TYPE_VIEW:
			_guest_view = received.view
	match _stage:
		"connect":
			_check(_screen.stage() == OnlineScreen.Stage.CONNECTING, "Play Online started connecting by itself")
			_stage = "connecting"
		"connecting":
			if _screen.stage() == OnlineScreen.Stage.CHOOSE:
				_check(true, "the screen connected to the server")
				_screen.get_node("%Players").select(0)
				_screen.get_node("%Create").pressed.emit()
				_stage = "created"
		"created":
			if _screen.stage() == OnlineScreen.Stage.LOBBY:
				_code = _screen.get_node("%Title").text.trim_prefix("Table ")
				_check(TableProtocol.is_code(_code), "a table was made, code %s" % _code)
				_guest.connect_to("ws://127.0.0.1:%d" % _server.port())
				_stage = "guest"
		"guest":
			if _guest.is_open():
				_guest.send(TableProtocol.join_message(_code, "Guest"))
				_stage = "joined"
		"joined":
			var seats: VBoxContainer = _screen.get_node("%Seats")
			if seats.get_child_count() == 3 and seats.get_child(1).get_child(1) is Label:
				(seats.get_child(2).get_child(1) as OptionButton).item_selected.emit(2)
				_stage = "seated"
		"seated":
			var start: Button = _screen.get_node("%Start")
			if not start.disabled:
				_check(true, "the guest joined and the host filled the last seat with an AI")
				start.pressed.emit()
				_stage = "starting"
		"starting":
			if current_scene is GameController:
				var game := (current_scene as GameController).game()
				_check(game is RemoteMatch and (game as RemoteMatch).code() == _code,
					"the game screen took over, holding the table's game")
				_check((current_scene.get_node("%Table") as TableView).hand().get_node("%Cards").get_child_count() == 7,
					"with the host's seven cards drawn")
				_stage = "playing"
		"playing":
			return _play(now)
	if now - _started_at > TIME_LIMIT:
		_check(false, "reached the end within %d s (stuck at '%s')" % [TIME_LIMIT, _stage])
		return _finish()
	return false


## The host plays by pressing the screen; the guest picks from its own views.
func _play(now: float) -> bool:
	var screen := current_scene as GameController
	if (screen.get_node("%Score") as Control).visible:
		_check(screen.get_node("%Status").text == "Game over", "a whole game played through the screens, to the score")
		return _finish()
	for name in ["%AgeEnd", "%Notice"]:
		var shown: Control = screen.get_node(name)
		if shown.visible:
			(shown.get_node("%Continue" if name == "%AgeEnd" else "%Ok") as Button).pressed.emit()
			return false
	# Whom to pay finishes a tap already made, so it is answered whenever open.
	var paying: TradePromptView = screen.get_node("%TradePrompt")
	if paying.visible:
		(paying.get_node("%Ways").get_child(0) as Button).pressed.emit()
		return false
	var remote := screen.game() as RemoteMatch
	var host_key := "%d/%d/%d" % [remote.age(), remote.turn(), remote.phase()]
	if remote.waiting_on().has(remote.human_seat()) and _host_key != host_key:
		_host_picks(screen)
		_host_key = host_key
	if _guest_view != null and _guest_view.waiting_on.has(_guest_view.seat) and _guest_key != _key(_guest_view):
		_guest_key = _key(_guest_view)
		_guest.send(_guest_pick(_guest_view))
	if now - _started_at > TIME_LIMIT:
		_check(false, "the game finished within %d s" % TIME_LIMIT)
		print("  stuck: age %d turn %d phase %s waiting %s host answered %s trade %s seventh %s dig %s detail %s guest %s" % [remote.age(), remote.turn(), Match.Phase.find_key(remote.phase()), remote.waiting_on(), _host_key, (screen.get_node("%TradePrompt") as Control).visible, (screen.get_node("%SeventhPrompt") as Control).visible, (screen.get_node("%DigPrompt") as Control).visible, (screen.get_node("%Table") as TableView).detail().is_open(), _guest_key])
		return _finish()
	return false


## The decision (age/turn/phase) each side last answered: one pick per
## decision, as a device must (ON4), not one per fresh view of it.
var _host_key := ""
var _guest_key := ""


func _host_picks(screen: GameController) -> void:
	var dig: DigPromptView = screen.get_node("%DigPrompt")
	if dig.visible:
		(dig.get_node("%Decline") as Button).pressed.emit()
		return
	var trade: TradePromptView = screen.get_node("%TradePrompt")
	if trade.visible:
		(trade.get_node("%Ways").get_child(0) as Button).pressed.emit()
		return
	var seventh: SeventhPromptView = screen.get_node("%SeventhPrompt")
	if seventh.visible:
		_press_first_live(seventh.get_node("%Detail"))
		return
	var table: TableView = screen.get_node("%Table")
	var cards := table.hand().get_node("%Cards")
	for index in cards.get_child_count():
		# A redrawn hand's old cards linger to the end of the frame; no finger
		# is that fast, so the probe must not be either.
		if cards.get_child(index).is_queued_for_deletion():
			continue
		(cards.get_child(index) as CardView).pressed.emit()
		if _press_first_live(table.detail().get_node("%Card")):
			return
	table.detail().close()


func _press_first_live(detail: CardDetailView) -> bool:
	for button: Node in detail.get_node("%Actions").get_children():
		if button is Button and not (button as Button).disabled:
			(button as Button).pressed.emit()
			return true
	return false


func _guest_pick(view: SeatView) -> String:
	match view.phase:
		Match.Phase.AWAITING_DIG:
			return Protocol.dig_message(null, view)
		Match.Phase.AWAITING_SEVENTH:
			return Protocol.seventh_message(view.seventh_card, null, view)
	for index in view.options.size():
		if view.options[index].is_legal():
			return Protocol.move_message(view.ways[index][0], view)
	return ""


func _key(view: SeatView) -> String:
	return "%d/%d/%d" % [view.age, view.turn, view.phase]


func _finish() -> bool:
	_guest.close()
	_server.stop()
	print("%s: %d failed" % ["PASS" if _failures == 0 else "FAIL", _failures])
	quit(0 if _failures == 0 else 1)
	return true


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _check(ok: bool, what: String) -> void:
	print("  %s  %s" % ["ok  " if ok else "FAIL", what])
	if not ok:
		_failures += 1
