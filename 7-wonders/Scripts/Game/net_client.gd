class_name NetClient
extends RefCounted

## The device's end of the connection (session ON4): a WebSocket to the
## server, every message read with `Protocol.read_server()`.
##
## Driven by `poll()` from the screen that holds it (ON5), or a probe's loop.
## A message the device cannot read comes back as a refused `Received` with
## the reason, never dropped silently.

## A late 7-player view is about 30 KB and `Protocol.MAX_VIEW_BYTES` 256 KB;
## the buffer holds the largest with room to spare.
const INBOUND_BYTES := 1 << 19

var _socket := WebSocketPeer.new()


func _init() -> void:
	_socket.inbound_buffer_size = INBOUND_BYTES


## Starts connecting to `url` (`ws://host:port`). `poll()` finishes it.
func connect_to(url: String) -> Error:
	return _socket.connect_to_url(url)


func is_open() -> bool:
	return _socket.get_ready_state() == WebSocketPeer.STATE_OPEN


func is_closed() -> bool:
	return _socket.get_ready_state() == WebSocketPeer.STATE_CLOSED


## Sends one message; false if the connection is not open.
func send(text: String) -> bool:
	return is_open() and _socket.send_text(text) == OK


## Sends raw bytes as a binary message -- the game never does; the probe
## does, to see the server refuse it.
func send_binary(bytes: PackedByteArray) -> bool:
	return is_open() and _socket.send(bytes) == OK


## Every message that arrived since the last poll, read.
func poll() -> Array[Protocol.Received]:
	_socket.poll()
	var received: Array[Protocol.Received] = []
	while _socket.get_available_packet_count() > 0:
		received.append(Protocol.read_server(_socket.get_packet().get_string_from_utf8()))
	return received


func close() -> void:
	_socket.close()
