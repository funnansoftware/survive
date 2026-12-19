extends RefCounted
## Use separate multiplayer roots so both clients go through real WebSockets.
const Probe := preload("res://tests/network/probe.tscn")
const Motion := preload("res://tests/network/motion.gd")


static func _motion(check: Callable) -> void:
	var world := Motion.new()
	world.join(5)
	var start := world.positions[5]
	world.steer(6, Vector2.RIGHT)
	world.steer(5, Vector2(INF, NAN))
	world.steer(5, Vector2(8, 0))
	world.advance(1.0)
	check.call(world.positions.size() == 1 and world.positions[5] == start,
		"Unknown peers and invalid directions cannot move a player.")
	for i in 100:
		world.steer(5, Vector2.ONE)
	world.advance(0.1)
	check.call(is_equal_approx(world.positions[5].distance_to(start), Motion.SPEED * 0.1),
		"Diagonal input and repeated packets cannot increase movement speed.")
	world.advance(2.0)
	check.call(is_equal_approx(world.positions[5].distance_to(start), Motion.SPEED * Motion.INPUT_LIFETIME),
		"Movement expires even if a hidden tab never sends a stop.")
	for i in 12:
		world.steer(5, Vector2.UP)
		world.advance(0.2)
	check.call(world.positions[5].y == 0, "Movement stops at the edge of the board.")


static func _open(tree: SceneTree, mode: String, port: int):
	var branch := Node.new()
	tree.root.add_child(branch, true)
	tree.set_multiplayer(SceneMultiplayer.new(), branch.get_path())
	var probe = Probe.instantiate()
	probe.options = {mode=mode, port=str(port), bind="127.0.0.1", host="ws://127.0.0.1"}
	branch.add_child(probe)
	return probe


static func _close(tree: SceneTree, probe) -> void:
	var branch: Node = probe.get_parent()
	var path := branch.get_path()
	branch.free()
	tree.set_multiplayer(null, path)


static func _wait(tree: SceneTree, condition: Callable) -> bool:
	var deadline := Time.get_ticks_msec() + 4000
	while not condition.call():
		if Time.get_ticks_msec() >= deadline:
			return false
		await tree.process_frame
	return true


static func run(tree: SceneTree, check: Callable) -> void:
	_motion(check)
	var solo = _open(tree, "solo", 0)
	Input.action_press("ui_right")
	await tree.physics_frame
	await tree.physics_frame
	Input.action_release("ui_right")
	check.call(solo.multiplayer.multiplayer_peer is OfflineMultiplayerPeer
		and solo.positions[1].x > Motion.SIZE.x / 2, "Solo runs the authority without a socket.")
	_close(tree, solo)

	# Ask the OS for a free loopback port instead of assuming a fixed CI port.
	var listener := TCPServer.new()
	if listener.listen(0, "127.0.0.1") != OK:
		check.call(false, "Could not reserve a local port for the network probe.")
		return
	var port := listener.get_local_port()
	listener.stop()
	var server = _open(tree, "server", port)
	var player = _open(tree, "join", port)
	var observer = _open(tree, "join", port)
	var joined := await _wait(tree, func(): return player.positions.size() == 2 and observer.positions.size() == 2)
	check.call(joined, "Both clients receive both squares.")
	if joined:
		var id: int = player.multiplayer.get_unique_id()
		var other: int = observer.multiplayer.get_unique_id()
		var initial: Vector2 = player.positions[id]
		var stationary: Vector2 = observer.positions[other]
		observer.set_physics_process(false) # Both clients share this test process's keyboard.
		Input.action_press("ui_right")
		var moved := await _wait(tree, func(): return observer.positions[id].x > initial.x)
		Input.action_release("ui_right")
		check.call(moved and server.simulation.positions[id].x > initial.x
			and observer.positions[other] == stationary, "Only the sender moves, as seen by the other client.")
	_close(tree, player)
	check.call(await _wait(tree, func(): return observer.positions.size() == 1),
		"Disconnecting removes the square on the remaining client.")
	_close(tree, observer)
	_close(tree, server)
