extends RefCounted
## Exercise Godot focus, activation and cancellation through the live field.
const SessionType := preload("res://network/session.gd")


static func _press(tree: SceneTree, button: JoyButton) -> void:
	for pressed in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = pressed
		tree.root.push_input(event, true)


static func run(tree: SceneTree, check: Callable) -> void:
	var session: SessionType = tree.root.get_node("Session")
	session.return_to_menu()
	var field = load("res://world/field.tscn").instantiate()
	tree.root.add_child(field)
	await tree.process_frame
	var menu = field.get_node("Interface/MainMenu")
	# Intercept exit and scene replacement, keeping the test runner alive.
	menu.quit_requested.disconnect(field._quit)
	menu.start_requested.disconnect(field._reload_field)
	var choices := []
	menu.quit_requested.connect(func(): choices.append("quit"))
	menu.start_requested.connect(func(): choices.append(session.mode))
	check.call(field.save_path.is_empty() and not field.player.visible and not field.controls.can_process()
		and session.clock_hours < 0, "The backdrop runs without a local character, save or authority.")
	check.call(tree.root.gui_get_focus_owner() == menu.get_node("Solo"), "Focus Play solo on launch.")
	_press(tree, JOY_BUTTON_DPAD_UP)
	_press(tree, JOY_BUTTON_A)
	check.call(choices == ["quit"], "Controller focus wraps to Quit and requests an exit.")
	_press(tree, JOY_BUTTON_DPAD_DOWN)
	for value in [0.65, 0.95, 0.0]:
		var tilt := InputEventJoypadMotion.new()
		tilt.axis = JOY_AXIS_LEFT_Y
		tilt.axis_value = value
		tree.root.push_input(tilt, true)
	check.call(tree.root.gui_get_focus_owner() == menu.get_node("Join"), "One stick tilt moves focus one row.")
	_press(tree, JOY_BUTTON_A)
	check.call(tree.root.gui_get_focus_owner() == menu._address, "Join focuses the address.")
	_press(tree, JOY_BUTTON_DPAD_DOWN)
	_press(tree, JOY_BUTTON_DPAD_RIGHT)
	check.call(menu._port.text.to_int() == SessionType.DEFAULT_PORT + 1,
		"A controller can change the port without a keyboard.")
	_press(tree, JOY_BUTTON_DPAD_DOWN)
	menu._port.text = "0"
	_press(tree, JOY_BUTTON_A)
	check.call(session.mode == SessionType.Mode.MENU and not menu._validation.text.is_empty(),
		"Show a bad port on the form before opening a socket.")
	_press(tree, JOY_BUTTON_B)
	check.call(not menu._form.visible and tree.root.gui_get_focus_owner() == menu.get_node("Join"),
		"Cancel returns to Join without starting a game.")

	# A listening socket that never completes a WebSocket handshake.
	var listener := TCPServer.new()
	if listener.listen(0, "127.0.0.1") == OK:
		_press(tree, JOY_BUTTON_A)
		menu.preferences = "user://menu-test-%d.cfg" % OS.get_process_id()
		menu._address.text = "ws://127.0.0.1"
		menu._port.text = str(listener.get_local_port())
		_press(tree, JOY_BUTTON_DPAD_DOWN)
		_press(tree, JOY_BUTTON_DPAD_DOWN)
		_press(tree, JOY_BUTTON_A)
		check.call(session.mode == SessionType.Mode.CLIENT and menu._waiting and not session.is_authority(),
			"Join waits for the authoritative clock with a working Cancel button.")
		_press(tree, JOY_BUTTON_B)
		check.call(session.mode == SessionType.Mode.MENU and menu._form.visible and not menu._waiting
			and session.multiplayer.multiplayer_peer is OfflineMultiplayerPeer, "Cancel closes a pending join.")
		menu._address.text = ""
		menu._port.text = ""
		menu._load_address()
		check.call(menu._address.text == "ws://127.0.0.1" and menu._port.text.to_int() == listener.get_local_port(),
			"Restore the last server and port from the menu preferences.")
		menu._try_join()
		session._deadline = 0
		for i in 4:
			await tree.process_frame
		check.call(session.mode == SessionType.Mode.MENU and session.multiplayer.multiplayer_peer is OfflineMultiplayerPeer
			and menu._message.visible and "timed out" in menu._message.text and not menu._form.visible,
			"Timeout closes the connection and shows a retryable error on the main menu.")
		listener.stop()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(menu.preferences))
	else:
		check.call(false, "Could not reserve the local join test port.")
	menu.get_node("Solo").grab_focus()
	_press(tree, JOY_BUTTON_A)
	check.call(choices == ["quit", SessionType.Mode.SOLO] and session.has_local_player(),
		"Play solo works after an unsuccessful join.")
	field.free()
