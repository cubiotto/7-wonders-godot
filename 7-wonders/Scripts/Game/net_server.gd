class_name NetServer
extends RefCounted

## The server's end of the connection (session ON4): WebSocket over TCP,
## every message handed to the `Lobby` and every reply sent back.
##
## `TCPServer` accepts a connection, `WebSocketPeer.accept_stream()` turns it
## into a WebSocket, and each connection gets a client number the lobby knows
## it by. Nothing here reads a message: that is `Protocol`'s and
## `TableProtocol`'s job, behind `Lobby.receive()`. What this class does is
## keep the connection layer from being the weak point:
##
##   * a message larger than `INBOUND_BYTES` closes its connection -- the
##     WebSocket refuses to buffer it -- and `Protocol` refuses anything over
##     its own 1 KB before parsing;
##   * a binary message is refused: the game speaks text;
##   * a connection sending faster than `RateLimit` allows is refused, and
##     one that keeps it up is closed;
##   * a connection that never finishes its handshake is dropped;
##   * past `MAX_CLIENTS`, a new connection is closed at once.
##
## Driven by `poll(now)` from a node's `_process()` (`ServerMain`) or a
## probe's loop; the time is handed in, as everywhere on the server.

const Log := preload("res://Scripts/Autoload/logger.gd")

const MAX_CLIENTS := 64
## A device's message is at most `Protocol.MAX_PICK_BYTES` (1 KB).
const INBOUND_BYTES := 4096
## A view can reach `Protocol.MAX_VIEW_BYTES`; room for a few.
const OUTBOUND_BYTES := 1 << 20
const MAX_QUEUED_PACKETS := 64
const HANDSHAKE_SECONDS := 5.0

var _tcp := TCPServer.new()
var _lobby: Lobby
## Client number to `_Peer`.
var _peers := {}
var _next_client := 1


class _Peer:
	var socket := WebSocketPeer.new()
	var since := 0.0
	var rate: RateLimit
	var is_open := false


func _init(lobby: Lobby) -> void:
	_lobby = lobby


## Starts listening. Port 0 lets the system choose (see `port()`).
func listen(port: int, bind_address := "*") -> Error:
	var error := _tcp.listen(port, bind_address)
	if error == OK:
		Log.info("net: listening on port %d" % _tcp.get_local_port())
	return error


func port() -> int:
	return _tcp.get_local_port()


func is_listening() -> bool:
	return _tcp.is_listening()


func client_count() -> int:
	return _peers.size()


func stop() -> void:
	for client: int in _peers:
		(_peers[client] as _Peer).socket.close()
	_peers.clear()
	_tcp.stop()


## Accepts, reads, replies, and runs the lobby's clock, once.
func poll(now: float) -> void:
	_accept(now)
	for client: int in _peers.keys():
		var peer: _Peer = _peers[client]
		peer.socket.poll()
		match peer.socket.get_ready_state():
			WebSocketPeer.STATE_CONNECTING:
				if now - peer.since > HANDSHAKE_SECONDS:
					Log.info("net: client %d never finished its handshake" % client)
					peer.socket.close()
					_peers.erase(client)
			WebSocketPeer.STATE_OPEN:
				if not peer.is_open:
					peer.is_open = true
					Log.info("net: client %d connected from %s" % [client, peer.socket.get_connected_host()])
				_read(client, peer, now)
			WebSocketPeer.STATE_CLOSED:
				_peers.erase(client)
				Log.info("net: client %d left (%d)" % [client, peer.socket.get_close_code()])
				if peer.is_open:
					_send(_lobby.disconnected(client, now))
	_send(_lobby.tick(now))


func _accept(now: float) -> void:
	while _tcp.is_connection_available():
		var stream := _tcp.take_connection()
		if _peers.size() >= MAX_CLIENTS:
			Log.warn("net: full at %d clients; a connection was turned away" % MAX_CLIENTS)
			stream.disconnect_from_host()
			continue
		var peer := _Peer.new()
		peer.socket.inbound_buffer_size = INBOUND_BYTES
		peer.socket.outbound_buffer_size = OUTBOUND_BYTES
		peer.socket.max_queued_packets = MAX_QUEUED_PACKETS
		if peer.socket.accept_stream(stream) != OK:
			continue
		peer.since = now
		peer.rate = RateLimit.new(20.0, 10.0, now)
		_peers[_next_client] = peer
		_next_client += 1


func _read(client: int, peer: _Peer, now: float) -> void:
	while peer.socket.get_available_packet_count() > 0:
		var packet := peer.socket.get_packet()
		# Of the packet just taken, so asked after `get_packet()`.
		if not peer.socket.was_string_packet():
			_send([{"to": client, "text": Protocol.refusal_message("messages are text")}])
			continue
		match peer.rate.check(now):
			RateLimit.Verdict.CUT_OFF:
				Log.warn("net: client %d kept sending too fast; closed" % client)
				peer.socket.close(1008, "too many messages")
				return
			RateLimit.Verdict.SLOW_DOWN:
				_send([{"to": client, "text": Protocol.refusal_message("too many messages; slow down")}])
				continue
		_send(_lobby.receive(client, packet.get_string_from_utf8(), now))


func _send(out: Array[Dictionary]) -> void:
	for message in out:
		var peer: _Peer = _peers.get(message["to"])
		if peer != null and peer.socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
			peer.socket.send_text(message["text"])
