extends RefCounted

const Launch := preload("res://network/launch.gd")
const SessionType := preload("res://network/session.gd")


static func run(field: Node2D, check: Callable) -> void:
	check.call(Launch.parse([], true).has("server"), "Dedicated exports boot a server without switches.")
	check.call(Launch.parse(["--server", "--port", "19001"], false).port == 19001,
		"Native servers accept a custom port.")
	check.call(Launch.parse(["--join=localhost", "--host"], false).has("error")
		and Launch.parse(["--solo"], true).has("error"), "Reject conflicting roles.")
	for port in ["0", "-1", "65536", "abc", ""]:
		check.call(Launch.parse(["--host", "--port=" + port], false).has("error"),
			"Reject invalid listener ports.")
	check.call(Launch.endpoint("::1", 8000) == "ws://[::1]:8000"
		and Launch.endpoint("ws://localhost:9000", 8000).is_empty(), "Use a single port per endpoint.")
	check.call(Launch.web_options("?port=other", "example.org", true).is_empty(),
		"Web play stays offline without a join parameter.")
	var web := Launch.web_options("?join=example.org&port=443", "example.org", true)
	check.call(Launch.endpoint(web.join, web.port) == "wss://example.org:443"
		and Launch.web_options("?join=other.org", "example.org", true).has("error"),
		"HTTPS links can join the page's host over WSS.")

	var session: SessionType = field.get_node("/root/Session")
	check.call(session.mode == SessionType.Mode.SOLO and session.is_authority()
		and session.has_local_player() and session.multiplayer.multiplayer_peer is OfflineMultiplayerPeer,
		"The main field starts a socket-free solo authority.")
	check.call(session.host(0) == ERR_INVALID_PARAMETER and session.mode == SessionType.Mode.SOLO,
		"Invalid host options leave the current game intact.")
	var listener := TCPServer.new()
	if listener.listen(0, "127.0.0.1") != OK:
		check.call(false, "Could not reserve a port for the host test.")
		return
	var port := listener.get_local_port()
	listener.stop()
	var checkpoint = field.save
	var hours: float = field.daylight.total_hours
	check.call(session.host(port, "127.0.0.1") == OK and session.mode == SessionType.Mode.HOST
		and session.is_authority() and session.has_local_player()
		and session.multiplayer.multiplayer_peer is WebSocketMultiplayerPeer,
		"A desktop solo session can listen without losing authority.")
	check.call(session.host(port) == ERR_ALREADY_IN_USE, "Hosting twice must leave the listener intact.")
	session.stop_host()
	check.call(session.mode == SessionType.Mode.SOLO and session.multiplayer.multiplayer_peer is OfflineMultiplayerPeer
		and field.save == checkpoint and field.daylight.total_hours == hours
		and listener.listen(port, "127.0.0.1") == OK, "Stopping hosting releases the port and preserves the field.")
	listener.stop()
