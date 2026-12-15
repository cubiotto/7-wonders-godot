class_name HostingTest
extends RefCounted

## ON7b: the game's built-in server (the owner's choice, 2026-09-26). *Play
## Online* connects to it by itself; Settings' *Server* overrides it. The
## built-in address is stood in by a test's own, `127.0.0.1:9` -- a port
## nothing listens on, so the screen starts connecting and nothing answers.
## No port is opened.

const ONLINE_SCENE := preload("res://Scenes/Main/online.tscn")
const SETTINGS_SCENE := preload("res://Scenes/UI/settings.tscn")
const STAND_IN := "127.0.0.1:9"

var _readier := UiReady.new()


func run(t) -> void:
	_test_which_server(t)
	_test_play_online_connects_by_itself(t)
	_test_without_a_server_it_asks(t)
	_test_the_settings_field(t)
	_test_popups_fit_a_phone(t)
	_test_the_board_fits_a_phone(t)
	ServerAddress.built_in = ""
	UiFixtures.fresh_settings()


func _test_which_server(t) -> void:
	t.section("hosting: which server Play Online goes to")
	t.check(ServerAddress.built_in == "", "the suite never reaches the owner's real server: no built-in one while it runs")
	t.check(ServerAddress.url_for(ServerAddress.BUILT_IN).begins_with("wss://") and ServerAddress.BUILT_IN.ends_with(".ts.net"),
		"the game's own is an encrypted Tailscale address: %s" % ServerAddress.BUILT_IN)
	ServerAddress.built_in = STAND_IN
	t.check(ServerAddress.chosen("") == STAND_IN, "the built-in one, with nothing set")
	t.check(ServerAddress.chosen("  ") == STAND_IN, "or only spaces")
	t.check(ServerAddress.chosen(" 192.168.1.5 ") == "192.168.1.5", "one set in Settings wins, trimmed")
	ServerAddress.built_in = ""
	t.check(ServerAddress.chosen("") == "", "neither: none")

	t.section("hosting: encrypted addresses, as Tailscale Funnel serves them")
	var cases := {
		"wss://pc.tail1234.ts.net": "wss://pc.tail1234.ts.net:443",
		"https://pc.tail1234.ts.net/": "wss://pc.tail1234.ts.net:443",
		" https://pc.tail1234.ts.net ": "wss://pc.tail1234.ts.net:443",
		"wss://pc.tail1234.ts.net:8443": "wss://pc.tail1234.ts.net:8443",
		"https://pc.tail1234.ts.net/game": "",
		"wss://": "",
		"wss://host:0": "",
		"192.168.1.5/": "ws://192.168.1.5:7777",
	}
	var wrong := PackedStringArray()
	for typed: String in cases:
		if ServerAddress.url_for(typed) != cases[typed]:
			wrong.append("'%s' -> '%s'" % [typed, ServerAddress.url_for(typed)])
	t.check(wrong.is_empty(), "%d read as expected: %s" % [cases.size(), ", ".join(wrong)])


func _test_play_online_connects_by_itself(t) -> void:
	t.section("hosting: Play Online connects to the built-in server by itself")
	UiFixtures.fresh_settings()
	Settings.current().player_name = "Hieu"
	ServerAddress.built_in = STAND_IN
	var screen: OnlineScreen = ONLINE_SCENE.instantiate()
	_readier.make_ready(screen)
	t.check(screen.stage() == OnlineScreen.Stage.CONNECTING, "connecting as soon as it opens, nothing typed")
	t.check((screen.get_node("%Address") as LineEdit).text == STAND_IN, "to the built-in server")
	t.check(Settings.current().online_address == "", "which is not saved as a server of the player's own")
	screen.free()

	Settings.current().online_address = "192.168.1.5"
	screen = ONLINE_SCENE.instantiate()
	_readier.make_ready(screen)
	t.check((screen.get_node("%Address") as LineEdit).text == "192.168.1.5"
			and screen.stage() == OnlineScreen.Stage.CONNECTING, "a server set in Settings is used instead")
	screen.free()


func _test_without_a_server_it_asks(t) -> void:
	t.section("hosting: with no server to go to, the connect box asks for one")
	UiFixtures.fresh_settings()
	Settings.current().player_name = "Hieu"
	ServerAddress.built_in = ""
	var screen: OnlineScreen = ONLINE_SCENE.instantiate()
	_readier.make_ready(screen)
	t.check(screen.stage() == OnlineScreen.Stage.CONNECT and screen.get_node("%ConnectBox").visible,
		"the connect box, waiting for an address")
	(screen.get_node("%Address") as LineEdit).text = "192.168.1.7:7777"
	screen.get_node("%Connect").pressed.emit()
	t.check(screen.stage() == OnlineScreen.Stage.CONNECTING and Settings.current().online_address == "192.168.1.7:7777",
		"an address typed there is used, and remembered for next time")
	screen.free()


func _test_the_settings_field(t) -> void:
	t.section("settings: the Server field overrides the built-in server")
	UiFixtures.fresh_settings()
	ServerAddress.built_in = STAND_IN
	var view: SettingsView = SETTINGS_SCENE.instantiate()
	_readier.make_ready(view)
	view.open()
	var box: LineEdit = view.get_node("%Server")
	t.check(box.text == "" and box.placeholder_text == "The game's own server",
		"empty, which is the game's own server: %s" % box.placeholder_text)
	_type(box, " 192.168.100.208 ")
	t.check(Settings.current().online_address == "192.168.100.208"
			and Settings.load_from(Settings.file()).online_address == "192.168.100.208", "an address typed is saved")
	_type(box, "not an address")
	t.check(Settings.current().online_address == "192.168.100.208", "something that is not one is not")
	_type(box, "")
	t.check(Settings.current().online_address == "", "emptied, back to the built-in server")
	Settings.current().online_address = "10.0.0.2"
	view.open()
	t.check(box.text == "10.0.0.2", "reopened, it shows the server in use")
	view.free()
	ServerAddress.built_in = ""
	view = SETTINGS_SCENE.instantiate()
	_readier.make_ready(view)
	t.check((view.get_node("%Server") as LineEdit).placeholder_text.contains("192.168"),
		"with no built-in server, it hints at an address")
	view.free()


func _test_popups_fit_a_phone(t) -> void:
	t.section("phone: a popup larger than the screen is drawn smaller, whole")
	var phone := Vector2(1046, 483)
	t.check(FitPanel.scale_for(Vector2(600, 300), phone) == 1.0, "one that fits is left alone")
	t.check(is_equal_approx(FitPanel.scale_for(Vector2(852, 678), phone), 483.0 * FitPanel.MARGIN / 678.0),
		"the card view, too tall for a phone, shrinks to its height: %.3f" % FitPanel.scale_for(Vector2(852, 678), phone))
	t.check(is_equal_approx(FitPanel.scale_for(Vector2(2000, 300), phone), 1046.0 * FitPanel.MARGIN / 2000.0),
		"one too wide, to its width")
	t.check(FitPanel.scale_for(Vector2(852, 678), Vector2(1920, 1080)) == 1.0, "and on a desktop nothing changes")
	t.check(FitPanel.scale_for(Vector2.ZERO, phone) == 1.0, "an empty panel is left alone")


func _test_the_board_fits_a_phone(t) -> void:
	t.section("phone: the seat view draws the board to fit")
	var board := Vector2(1000, 485)
	t.check(WonderDetailView.art_size(board, Vector2.ZERO) == board, "no limit: the file's own size, as on a desktop")
	t.check(WonderDetailView.art_size(board, Vector2(2000, 2000)) == board, "a limit larger than the board never enlarges it")
	var limit := SeatPopup.phone_board_limit(Vector2(1046, 483))
	var drawn := WonderDetailView.art_size(board, limit)
	t.check(drawn.x <= 1046.0 * SeatPopup.SCREEN_SHARE and drawn.y <= 483.0 * SeatPopup.PHONE_BOARD_HEIGHT_SHARE + 0.01,
		"on an S25 Ultra it fits the panel and the first view: %s" % drawn)
	t.check(is_equal_approx(drawn.x / drawn.y, board.x / board.y), "keeping the board's shape")
	t.check(WonderDetailView.art_size(board, Vector2(300, 1000)) == Vector2(300, 145.5), "a narrow limit fits by width")


func _type(box: LineEdit, text: String) -> void:
	box.text = text
	box.text_changed.emit(box.text)
