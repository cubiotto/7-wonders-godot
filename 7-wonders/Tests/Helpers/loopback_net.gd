class_name LoopbackNet
extends RefCounted

## Clients wired straight to a `Lobby`, with no socket between (session ON5):
## what a client sends is handed to `Lobby.receive()` at once, and every
## message it answers lands, as text read by `Protocol.read_server()`, in
## the inbox of the client it is for. So a whole online game -- screens,
## `RemoteMatch`, lobby and all -- plays in the suite, which never opens a
## port. The real sockets are the loopback probe's (tools/net_probe.gd).

var _lobby: Lobby
var _clients := {}


func _init(lobby: Lobby) -> void:
	_lobby = lobby


## The client known to the lobby as `number`, made on first asking.
func client(number: int) -> Client:
	if not _clients.has(number):
		_clients[number] = Client.new(self, number)
	return _clients[number]


func deliver(out: Array[Dictionary]) -> void:
	for message in out:
		var to: Client = _clients.get(message["to"])
		if to != null and not to.closed:
			to.inbox.append(Protocol.read_server(message["text"]))


## A `NetClient` whose other end is the lobby.
class Client extends NetClient:
	var inbox: Array[Protocol.Received] = []
	var closed := false
	var sent: Array[String] = []
	var _net: LoopbackNet
	var _number := 0

	func _init(net: LoopbackNet, number: int) -> void:
		_net = net
		_number = number

	func connect_to(_url: String) -> Error:
		return OK

	func is_open() -> bool:
		return not closed

	func is_closed() -> bool:
		return closed

	func send(text: String) -> bool:
		if closed:
			return false
		sent.append(text)
		_net.deliver(_net._lobby.receive(_number, text, 0.0))
		return true

	func poll() -> Array[Protocol.Received]:
		var arrived := inbox
		inbox = []
		return arrived

	func close() -> void:
		if not closed:
			closed = true
			_net.deliver(_net._lobby.disconnected(_number, 0.0))
