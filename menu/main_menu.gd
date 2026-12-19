extends Control
## The field supplies the animated backdrop. Only a successful choice starts play.
signal start_requested
signal quit_requested

const Art := preload("res://menu/art.gd")
const SessionType := preload("res://network/session.gd")
const FONT := preload("res://art/ui/field.fnt")
const GOLD := Color("ffdd86")
const PAPER := Color("fff3cc")
const JOIN_SIZE := Vector2(218, 178)

@onready var session: SessionType = get_node("/root/Session")
var preferences := "" if DisplayServer.get_name() == "headless" else "user://multiplayer.cfg"
var _options: Array[Control] = []
var _form := Panel.new()
var _address := LineEdit.new()
var _port := LineEdit.new()
var _message := Label.new()
var _validation := Label.new()
var _connect := Button.new()
var _back := Button.new()
var _waiting := false
var _title_position: Vector2
var _previous_back: bool
var _stick := Vector2i.ZERO
var _held := 0.0
var _repeat_at := 0.45


static func leave_button() -> Button:
	var button := Button.new()
	button.text = "Leave game"
	button.add_theme_font_override("font", FONT)
	button.add_theme_font_size_override("font_size", 11)
	button.add_theme_stylebox_override("normal", Art.frame(1))
	for state in ["hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, Art.frame(3))
	button.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	button.offset_left = -45
	button.offset_right = 45
	button.offset_top = -38
	button.offset_bottom = -9
	return button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = Theme.new()
	theme.default_font = FONT
	theme.default_font_size = 11
	theme.set_stylebox("normal", "Button", Art.frame(1))
	theme.set_stylebox("pressed", "Button", Art.frame(3))
	theme.set_stylebox("hover", "Button", Art.frame(3))
	theme.set_stylebox("focus", "Button", Art.frame(3))
	theme.set_stylebox("normal", "LineEdit", Art.frame(2))
	theme.set_stylebox("focus", "LineEdit", Art.frame(3))
	for type in ["Button", "Label", "LineEdit"]:
		theme.set_color("font_color", type, PAPER)
		theme.set_color("font_focus_color", type, GOLD)
		theme.set_color("font_hover_color", type, GOLD)
		theme.set_color("font_pressed_color", type, Color.WHITE)
		theme.set_color("font_shadow_color", type, Color("14191f"))
	theme.set_color("selection_color", "LineEdit", Color("356268"))
	theme.set_color("caret_color", "LineEdit", PAPER)
	_option("Solo", "Play solo", _solo)
	_option("Join", "Join", _open_join)
	if session.can_host():
		_option("Host", "Host", _host)
	if session.can_quit():
		_option("Quit", "Quit", quit_requested.emit)
	add_child(_message)
	_message.add_theme_stylebox_override("normal", Art.frame(0))
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_build_form()
	_load_address()
	_previous_back = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	session.failed.connect(_main)
	session.clock_received.connect(_joined)
	resized.connect(_layout)
	_main(session.failure)


func _exit_tree() -> void:
	get_tree().quit_on_go_back = _previous_back


func _option(id: String, caption: String, action: Callable) -> void:
	var button := Button.new()
	button.name = id
	button.text = caption
	button.pressed.connect(action)
	button.draw.connect(Art.draw_option.bind(button))
	add_child(button)
	_options.append(button)


func _build_form() -> void:
	_form.name = "JoinForm"
	_form.size = JOIN_SIZE
	_form.add_theme_stylebox_override("panel", Art.frame(0))
	add_child(_form)
	_label("Join a game", Vector2(0, 12), true)
	_label("Server address", Vector2(14, 33))
	_label("Port", Vector2(14, 82))
	_address.name = "Address"
	_address.max_length = 260
	_address.placeholder_text = "IP address or hostname"
	_address.text_submitted.connect(func(_text: String): _port.grab_focus())
	_place(_address, Rect2(13, 46, 192, 29))
	_port.name = "Port"
	_port.max_length = 5
	_port.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	_port.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_port.text_submitted.connect(func(_text: String): _connect.grab_focus())
	_place(_port, Rect2(48, 95, 122, 29))
	for step in [-1, 1]:
		var button := Button.new()
		button.text = "–" if step < 0 else "+"
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_step_port.bind(step))
		_place(button, Rect2(13 if step < 0 else 174, 95, 31, 29))
	for edit in [_address, _port]:
		edit.select_all_on_focus = true
		edit.text_changed.connect(func(_text: String): _validation.text = "")
	_validation.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_validation.add_theme_color_override("font_color", Color("ffad93"))
	_place(_validation, Rect2(4, 126, 210, 11))
	_connect.name = "Connect"
	_connect.text = "Connect"
	_connect.pressed.connect(_try_join)
	_place(_connect, Rect2(13, 138, 99, 29))
	_back.name = "Back"
	_back.text = "Back"
	_back.pressed.connect(_cancel)
	_place(_back, Rect2(116, 138, 89, 29))


func _label(caption: String, point: Vector2, centered := false) -> void:
	var label := Label.new()
	label.text = caption
	if centered:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.add_theme_color_override("font_color", GOLD)
	_place(label, Rect2(point, Vector2(JOIN_SIZE.x - point.x * 2, 11)))


func _place(control: Control, rect: Rect2) -> void:
	_form.add_child(control)
	control.position = rect.position
	control.size = rect.size


func _layout() -> void:
	var center := (size / 2).floor()
	var step := 42 if size.y > size.x else 36
	var height := 59 + (int(JOIN_SIZE.y) if _form.visible else step * _options.size())
	var top := center.y - floorf(height * 0.5)
	_title_position = Vector2(center.x - 99, top)
	_form.position = Vector2(center.x - JOIN_SIZE.x / 2, top + 59)
	var width := 156 if size.y > size.x else 138
	for i in _options.size():
		_options[i].position = Vector2(center.x - width / 2, top + 59 + i * step)
		_options[i].size = Vector2(width, step - 5)
	_message.size = Vector2(236, 24)
	_message.position = Vector2(center.x - 118, top + height + 3)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("05122454"))
	draw_texture(Art.title(), _title_position)
	for side in [0, 1]:
		var corner := _title_position + Vector2(-20 if side == 0 else 181, -12)
		draw_texture_rect_region(Art.VINES, Rect2(corner, Vector2(37, 34)), Rect2(207 * side, 0, 37, 34))


func _main(reason := "") -> void:
	_waiting = false
	_form.hide()
	for option in _options:
		option.show()
	match reason:
		"Connection failed":
			_message.text = "Connection failed. Check address and port."
		"Connection timed out":
			_message.text = "Connection timed out. Check the server."
		_:
			_message.text = reason
	_message.visible = not reason.is_empty()
	_layout()
	_options[0 if reason.is_empty() else 1].grab_focus()
	print("MENU ready host=", has_node("Host"), " quit=", has_node("Quit"))


func _open_join() -> void:
	for option in _options:
		option.hide()
	_message.hide()
	_form.show()
	_waiting = false
	_address.editable = true
	_port.editable = true
	_validation.text = ""
	_connect.text = "Connect"
	_connect.disabled = false
	_back.text = "Back"
	_layout()
	_address.grab_focus()


func _solo() -> void:
	if session.play_solo() == OK:
		start_requested.emit()


func _host() -> void:
	if session.host() == OK:
		start_requested.emit()
	else:
		_main("Could not host on port %d" % SessionType.DEFAULT_PORT)
		get_node("Host").grab_focus()


func _load_address() -> void:
	var prefs := ConfigFile.new()
	if not preferences.is_empty() and FileAccess.file_exists(preferences):
		prefs.load(preferences)
	_address.text = str(prefs.get_value("server", "address", "127.0.0.1"))
	_port.text = str(prefs.get_value("server", "port", SessionType.DEFAULT_PORT))


func _try_join() -> void:
	var address := _address.text.strip_edges()
	var port := _port.text.to_int()
	if not _port.text.is_valid_int() or port < 1 or port > 65535:
		_port.grab_focus()
		_validation.text = "Enter a port from 1 to 65535"
		return
	var result := session.join(address, port)
	if result == ERR_INVALID_PARAMETER:
		_address.grab_focus()
		_validation.text = "Enter a hostname or IP address"
		return
	if result != OK:
		_main("Connection failed. Check the address.")
		return
	if not preferences.is_empty():
		var prefs := ConfigFile.new()
		prefs.set_value("server", "address", address)
		prefs.set_value("server", "port", port)
		if prefs.save(preferences) != OK:
			push_warning("Could not save the last server address.")
	_waiting = true
	_address.editable = false
	_port.editable = false
	_validation.text = ""
	_connect.disabled = true
	_connect.text = "Connecting..."
	_back.text = "Cancel"
	_back.grab_focus()


func _joined(_hours: float) -> void:
	if _waiting:
		_waiting = false
		start_requested.emit()


func _step_port(step: int) -> void:
	if _waiting:
		return
	_port.text = str(clampi(_port.text.to_int() + step, 1, 65535))
	_port.select_all()
	_validation.text = ""


func _process(delta: float) -> void:
	# Holding a direction traverses the full port range without typing.
	var direction := int(Input.is_action_pressed("ui_right")) - int(Input.is_action_pressed("ui_left"))
	if _waiting or not _port.has_focus() or direction == 0:
		_held = 0
		_repeat_at = 0.45
		return
	_held += delta
	if _held >= _repeat_at:
		var step: int = [1, 10, 100, 1000][mini(3, floori(_held))]
		_step_port(step * direction)
		_repeat_at += 0.075


func _cancel() -> void:
	if _waiting:
		session.return_to_menu()
		_open_join()
	elif _form.visible:
		_main()
		_options[1].grab_focus()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		if _form.visible:
			_cancel()
		elif session.can_quit():
			quit_requested.emit()


func _input(event: InputEvent) -> void:
	# One focus change per stick tilt, even when the axis sends many samples.
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y]:
		if absf(event.axis_value) <= 0.3:
			_stick[event.axis] = 0
		elif absf(event.axis_value) < 0.5 or _stick[event.axis] == int(signf(event.axis_value)):
			get_viewport().set_input_as_handled()
			return
		else:
			_stick[event.axis] = int(signf(event.axis_value))
	if event.is_action_pressed("ui_cancel") and _form.visible:
		_cancel()
	elif _waiting:
		return
	elif event.is_action_pressed("ui_up") or event.is_action_pressed("ui_down"):
		# Keep the address and port in the same focus loop as the buttons.
		var items := [_address, _port, _connect, _back] if _form.visible else _options
		var index := items.find(get_viewport().gui_get_focus_owner())
		var direction := -1 if event.is_action_pressed("ui_up") else 1
		items[posmod(index + direction, items.size())].grab_focus()
	elif _port.has_focus() and (event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right")):
		_step_port(-1 if event.is_action_pressed("ui_left") else 1)
	else:
		return
	get_viewport().set_input_as_handled()
