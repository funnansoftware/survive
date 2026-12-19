extends Node
## The autoload owns transport across field reloads. A lost client remains a
## client even after Godot replaces its peer with an offline authority.
signal clock_received(hours: float)
signal failed(reason: String)

enum Mode { SOLO, SERVER, HOST, CLIENT }
const Launch := preload("res://network/launch.gd")
const DEFAULT_PORT := Launch.DEFAULT_PORT
const CONNECT_TIMEOUT_MS := 10000

var mode := Mode.SOLO
var failure := ""
var clock_hours := -1.0
var _peer: WebSocketMultiplayerPeer
var _deadline := 0
var _stopped := false


func _ready() -> void:
	set_process(false)
	var options := Launch.read()
	if options.has("error"):
		if OS.has_feature("web"):
			mode = Mode.CLIENT
		_fail(options.error)
		return
	var port: int = options.get("port", DEFAULT_PORT)
	var bind_address: String = options.get("bind", "*")
	var result := OK
	if options.has("server"):
		mode = Mode.SERVER
		if OS.has_feature("web") or OS.has_feature("mobile"):
			_fail("A dedicated server requires a desktop build")
			return
		if DisplayServer.get_name() != "headless":
			# The engine selects its display driver before autoloads run.
			var args := PackedStringArray(["--headless"])
			if OS.has_feature("editor"):
				args.append_array(["--path", ProjectSettings.globalize_path("res://")])
			if Engine.max_fps:
				args.append_array(["--max-fps", str(Engine.max_fps)])
			args.append_array(["--", "--server", "--port", str(port), "--bind", bind_address])
			OS.set_restart_on_exit(true, args)
			_stopped = true
			get_tree().quit()
			return
		if OS.has_environment("SURVIVE_CI_SMOKE") and not options.has("port"):
			port = 0 # The eight-frame smoke test must not compete with a running server.
			bind_address = "127.0.0.1"
		result = _listen(port, bind_address)
	elif options.has("host"):
		result = host(port, bind_address)
	elif options.has("join"):
		mode = Mode.CLIENT
		result = _join(options.join, port)
	if result != OK:
		_fail("Session startup failed. " + error_string(result))


func is_authority() -> bool:
	return mode != Mode.CLIENT and failure.is_empty() and not _stopped


func has_local_player() -> bool:
	return is_authority() and mode in [Mode.SOLO, Mode.HOST]


# Promote a running desktop game without reloading the field or its checkpoint.
func host(port := DEFAULT_PORT, bind_address := "*") -> Error:
	if OS.has_feature("web") or OS.has_feature("mobile"):
		return ERR_UNAVAILABLE
	if mode != Mode.SOLO or not is_authority():
		return ERR_ALREADY_IN_USE
	if port < 1 or port > 65535:
		return ERR_INVALID_PARAMETER
	var result := _listen(port, bind_address)
	if result == OK:
		mode = Mode.HOST
		if clock_hours >= 0:
			_report_ready()
	return result


func stop_host() -> void:
	if mode == Mode.HOST:
		_close_peer()
		mode = Mode.SOLO


func _listen(port: int, bind_address: String) -> Error:
	if bind_address != "*" and not bind_address.is_valid_ip_address():
		return ERR_INVALID_PARAMETER
	var socket := WebSocketMultiplayerPeer.new()
	var result := socket.create_server(port, bind_address)
	if result != OK:
		return result
	_peer = socket
	multiplayer.server_relay = false
	multiplayer.peer_connected.connect(_peer_joined)
	multiplayer.multiplayer_peer = socket
	return OK


func _join(address: String, port: int) -> Error:
	var url := Launch.endpoint(address, port)
	if url.is_empty():
		return ERR_INVALID_PARAMETER
	var socket := WebSocketMultiplayerPeer.new()
	var result := socket.create_client(url)
	if result != OK:
		return result
	_peer = socket
	multiplayer.connection_failed.connect(_connection_failed)
	multiplayer.server_disconnected.connect(_server_disconnected)
	multiplayer.multiplayer_peer = socket
	_deadline = Time.get_ticks_msec() + CONNECT_TIMEOUT_MS
	set_process(true)
	return OK


func _process(_delta: float) -> void:
	if Time.get_ticks_msec() >= _deadline:
		_fail("Connection timed out")


func _connection_failed() -> void:
	_fail("Connection failed")


func _server_disconnected() -> void:
	_fail("Server disconnected")


func _peer_joined(id: int) -> void:
	if clock_hours >= 0:
		_receive_clock.rpc_id(id, clock_hours)


# The first clock update also confirms that the peer reached the real world.
func publish_clock(hours: float) -> void:
	if not is_authority():
		return
	var first := clock_hours < 0
	var changed := floori(clock_hours * 60) != floori(hours * 60)
	clock_hours = hours
	if first:
		_report_ready()
	if changed and _peer and not multiplayer.get_peers().is_empty():
		_receive_clock.rpc(hours)


@rpc("authority", "call_remote", "reliable")
func _receive_clock(hours: float) -> void:
	if mode != Mode.CLIENT or not failure.is_empty() or _stopped:
		return
	if not is_finite(hours) or hours < 0 or hours > 24000000:
		_fail("Invalid world clock")
		return
	if clock_hours < 0:
		set_process(false)
		_report_ready()
	clock_hours = hours
	clock_received.emit(hours)


func _report_ready() -> void:
	print("SESSION ready mode=", Mode.keys()[mode].to_lower(), " authority=", is_authority())


func _fail(reason: String) -> void:
	if not failure.is_empty() or _stopped:
		return
	failure = reason
	set_process(false)
	print("SESSION failed ", reason)
	failed.emit(reason)
	# Connection signals can arrive inside MultiplayerAPI.poll().
	shutdown.call_deferred()
	if DisplayServer.get_name() == "headless" or mode != Mode.CLIENT:
		get_tree().quit(1)


func shutdown() -> void:
	if _stopped:
		return
	_stopped = true
	set_process(false)
	_close_peer()
	print("SESSION stopped")


func _close_peer() -> void:
	if not _peer:
		return
	if mode == Mode.CLIENT:
		multiplayer.connection_failed.disconnect(_connection_failed)
		multiplayer.server_disconnected.disconnect(_server_disconnected)
	else:
		multiplayer.peer_connected.disconnect(_peer_joined)
	_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	multiplayer.server_relay = true
	_peer = null


func _exit_tree() -> void:
	shutdown()
