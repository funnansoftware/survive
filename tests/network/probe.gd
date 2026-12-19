extends Node2D
## Opt-in transport experiment. The field never shares a peer or a save with it.
const Motion := preload("motion.gd")
const FONT := preload("res://art/ui/field.fnt")
const INTERVAL := 1.0 / 20
const MAX_PLAYERS := 4

var options := launch_options()
var simulation: Motion
var positions := {}
var _local_id := 0
var _until_send := 0.0
var _status := "Connecting..."
var _moved := {}


static func launch_options() -> Dictionary:
	var arguments := OS.get_cmdline_user_args()
	var host := "ws://127.0.0.1"
	if OS.has_feature("web"):
		var location = JavaScriptBridge.get_interface("window").location
		arguments = str(location.search).trim_prefix("?").split("&", false)
		host = ("wss://" if location.protocol == "https:" else "ws://") + str(location.hostname)
	var args := {}
	for arg in arguments:
		var pair := arg.trim_prefix("--").split("=", true, 1)
		if pair.size() == 2:
			args[pair[0]] = pair[1]
	# A Web link can only connect back to the page's host.
	if OS.has_feature("web"):
		return {mode=args.get("net_probe", "solo"), host=host, port=args.get("port", "17850")}
	return {
		mode=args.get("net-probe", "server" if OS.has_feature("dedicated_server") else "solo"),
		port=args.get("port", "17850"), bind=args.get("bind", "127.0.0.1"), host=args.get("host", host)
	}


func _ready() -> void:
	if options.mode == "solo":
		simulation = Motion.new()
		_local_id = 1
		simulation.join(_local_id)
		_status = "Solo"
		print("NET_PROBE ready mode=solo")
		return
	if not options.port.is_valid_int() or int(options.port) < 1 or int(options.port) > 65535:
		_fail("Invalid port")
		return
	var peer := WebSocketMultiplayerPeer.new()
	var error: Error
	if options.mode == "server" and not OS.has_feature("web"):
		simulation = Motion.new()
		multiplayer.server_relay = false
		multiplayer.peer_connected.connect(_join)
		multiplayer.peer_disconnected.connect(simulation.leave)
		# The export smoke check needs only an ephemeral listener.
		var port := 0 if OS.has_environment("SURVIVE_CI_SMOKE") else int(options.port)
		error = peer.create_server(port, options.bind)
	elif options.mode == "join":
		multiplayer.connection_failed.connect(_fail.bind("Connection failed"))
		multiplayer.server_disconnected.connect(_fail.bind("Server disconnected"))
		error = peer.create_client("%s:%s" % [options.host, options.port])
	else:
		_fail("Expected server, join or solo")
		return
	if error != OK:
		_fail(error_string(error))
		return
	multiplayer.multiplayer_peer = peer
	if simulation:
		_status = "Server"
		print("NET_PROBE ready mode=server")


func _join(id: int) -> void:
	if simulation.positions.size() >= MAX_PLAYERS:
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	simulation.join(id)
	print("NET_PROBE joined id=", id)


func _fail(reason: String) -> void:
	set_physics_process(false)
	positions.clear()
	_status = reason
	print("NET_PROBE failed ", reason)
	queue_redraw()
	if DisplayServer.get_name() == "headless":
		get_tree().quit(1)


func _exit_tree() -> void:
	if multiplayer.multiplayer_peer is WebSocketMultiplayerPeer:
		multiplayer.multiplayer_peer.close()


func _physics_process(delta: float) -> void:
	_until_send -= delta
	var send := _until_send <= 0
	if send:
		_until_send += INTERVAL
	if _local_id:
		var direction := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		if simulation:
			simulation.steer(_local_id, direction)
		elif send:
			_steer.rpc_id(1, direction)
	if simulation:
		simulation.advance(delta)
		if _local_id:
			_show_positions(simulation.positions)
		elif send and not simulation.positions.is_empty():
			_snapshot.rpc(simulation.positions)


@rpc("any_peer", "call_remote", "reliable")
func _steer(direction: Vector2) -> void:
	if multiplayer.is_server():
		simulation.steer(multiplayer.get_remote_sender_id(), direction)


@rpc("authority", "call_remote", "reliable")
func _snapshot(state: Dictionary) -> void:
	if not _local_id and state.has(multiplayer.get_unique_id()):
		_local_id = multiplayer.get_unique_id()
		_status = "Connected"
		print("NET_PROBE ready mode=client id=", _local_id)
	_show_positions(state)


func _show_positions(state: Dictionary) -> void:
	if state.size() != positions.size():
		print("NET_PROBE peers=", state.size())
	for id in _moved.keys():
		if not state.has(id):
			_moved.erase(id)
	for id in state:
		if positions.has(id) and state[id] != positions[id] and not _moved.has(id):
			print("NET_PROBE moved id=", id, " position=", state[id])
			_moved[id] = true
	positions = state.duplicate()
	queue_redraw()


func _draw() -> void:
	var view := get_viewport_rect().size
	var scale_factor := minf((view.x - 48) / Motion.SIZE.x, (view.y - 70) / Motion.SIZE.y)
	var board := Rect2((view - Motion.SIZE * scale_factor) / 2, Motion.SIZE * scale_factor)
	draw_rect(Rect2(Vector2.ZERO, view), Color("14191f"))
	draw_rect(board.grow(10), Color("b78c53"), false)
	draw_rect(board.grow(9), Color("233432"))
	var players := positions.keys()
	if positions.has(_local_id):
		players.erase(_local_id)
		players.append(_local_id)
	for id in players:
		var center: Vector2 = board.position + positions[id] * scale_factor
		var color := Color("ffd47c") if id == _local_id else Color("81d5cd")
		draw_rect(Rect2(center.round() - Vector2(6, 6), Vector2(12, 12)), color)
	var title := "Network probe    %s    %d/%d" % [_status, positions.size(), MAX_PLAYERS]
	draw_string(FONT, Vector2(0, 18), title, HORIZONTAL_ALIGNMENT_CENTER, view.x, 11, Color("fff3cc"))
	draw_string(FONT, Vector2(0, view.y - 10), "Arrow keys move the gold square",
		HORIZONTAL_ALIGNMENT_CENTER, view.x, 11, Color("ffd47c"))
