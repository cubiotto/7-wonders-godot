class_name ServerAddress
extends RefCounted

## Where *Play Online* connects (session ON7b), in a class that loads nothing:
## both the online screen and the settings screen read it, and the online
## screen preloads the game scene, which holds the settings screen -- so the
## settings screen reaching into the online screen made a preload loop.

## The owner's server, as friends reach it through Tailscale Funnel (the
## owner's choice, 2026-09-26, after playit.gg's free tunnels and port
## forwarding both failed): *Play Online* connects to it by itself, so a
## player never types an address. Its address, set 2026-09-27; before the
## Funnel existed it was "". Settings' *Server* overrides
## it (`Settings.online_address`), for testing against a PC on the home network.
const BUILT_IN := "wss://your-pc.your-tailnet.ts.net"

## An encrypted address's port when none is given: HTTPS's.
const SECURE_PORT := 443

## `BUILT_IN` unless a test stands in its own.
static var built_in := BUILT_IN


## The server *Play Online* goes to: the one set in Settings, else the
## built-in one. "" when there is neither.
static func chosen(override: String) -> String:
	return override.strip_edges() if not override.strip_edges().is_empty() else built_in


## The WebSocket address for what was typed; "" when it is not an address.
##   "192.168.1.5", "host:7777", "ws://host:7777"  -> plain, port 7777 unless given
##   "wss://host", "https://host/"                  -> encrypted, port 443 unless given
## Encrypted is what Tailscale Funnel serves (ON7b): it takes the connection
## over TLS and hands it to the server on the PC as a plain one, so the
## server itself never changes. "https://" is accepted because that is how
## Tailscale shows the address.
static func url_for(typed: String) -> String:
	var text := typed.strip_edges()
	var secure := false
	for prefix: String in ["wss://", "https://"]:
		if text.begins_with(prefix):
			secure = true
			text = text.trim_prefix(prefix)
	if text.begins_with("ws://"):
		text = text.trim_prefix("ws://")
	# The address as Tailscale shows it ends with a slash.
	text = text.trim_suffix("/")
	if text.is_empty() or text.contains(" ") or text.contains("/") or text.contains("://"):
		return ""
	var host := text
	var port := SECURE_PORT if secure else ServerMain.DEFAULT_PORT
	if text.contains(":"):
		host = text.get_slice(":", 0)
		var port_text := text.get_slice(":", 1)
		if not port_text.is_valid_int() or int(port_text) < 1 or int(port_text) > 65535:
			return ""
		port = int(port_text)
	if host.is_empty():
		return ""
	return "%s://%s:%d" % ["wss" if secure else "ws", host, port]
