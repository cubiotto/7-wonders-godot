class_name Reconnector
extends RefCounted

## Getting back to a table after the connection dropped (session ON6): a
## tablet's Wi-Fi blinking, the app sent to the background, the server
## restarted. `RemoteMatch` holds one and hands over when its connection
## closes; this tries a new connection every `RETRY_SECONDS` and, once one
## opens, asks for the seat back -- a join with the table's code, the name and
## the device key, which the server knows as that seat's. It gives up after
## `GIVE_UP_SECONDS`.
##
## How a connection is made is handed in (`connect`, returning a `NetClient`
## already connecting), so the suite reconnects over `LoopbackNet` and the
## game over a real socket.

const RETRY_SECONDS := 2.0
const GIVE_UP_SECONDS := 60.0

var _connect: Callable
var _code := ""
var _name := ""
var _key := ""
var _client: NetClient = null
var _lost_at := -1.0
var _next_try := 0.0


func _init(connect: Callable, code: String, name: String, key: String) -> void:
	_connect = connect
	_code = code
	_name = name
	_key = key


## The connection was lost at `now`: start trying.
func start(now: float) -> void:
	_lost_at = now
	_next_try = now
	_client = null


func is_trying() -> bool:
	return _lost_at >= 0.0


## Back at the table: stop.
func done() -> void:
	_lost_at = -1.0
	if _client != null:
		_client.close()
		_client = null


func has_given_up(now: float) -> bool:
	return is_trying() and now - _lost_at >= GIVE_UP_SECONDS


## A connection once it has opened and asked for the seat back; null while
## still trying. The table's answer comes on that connection.
func poll(now: float) -> NetClient:
	if not is_trying():
		return null
	if _client != null and not _client.is_open() and not _client.is_closed():
		# A WebSocket only moves through its handshake when polled. Nothing
		# can have arrived before it opened, so nothing is lost here.
		_client.poll()
	if _client != null and _client.is_open():
		_client.send(TableProtocol.join_message(_code, _name, _key))
		var opened := _client
		_client = null
		return opened
	if (_client == null or _client.is_closed()) and now >= _next_try:
		_next_try = now + RETRY_SECONDS
		_client = _connect.call()
	return null
