extends Node2D
## A floating stick under the first finger, also usable with a mouse.
signal interact_requested

const RADIUS := 30.0
const DEAD_ZONE := 3.0
const TAP_MS := 400
const MOUSE := -2
const FREE := -1
@onready var hud := $"../Pack"
var finger := FREE
var origin := Vector2.ZERO
var stick := Vector2.ZERO
var touch_device := false
# The steering finger can stay down while another finger taps.
var _tap_id := FREE
var _tap_start := Vector2.ZERO
var _tap_deadline := 0


func _ready() -> void:
	touch_device = OS.has_feature("mobile") or DisplayServer.is_touchscreen_available()
	get_viewport().size_changed.connect(queue_redraw)
	# Keep gameplay bindings independent of GUI navigation.
	_bind("west", KEY_A, KEY_LEFT, JOY_BUTTON_DPAD_LEFT, JOY_AXIS_LEFT_X, -1.0)
	_bind("east", KEY_D, KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT, JOY_AXIS_LEFT_X, 1.0)
	_bind("north", KEY_W, KEY_UP, JOY_BUTTON_DPAD_UP, JOY_AXIS_LEFT_Y, -1.0)
	_bind("south", KEY_S, KEY_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_AXIS_LEFT_Y, 1.0)
	# Accept and cancel can be keyboard-only even when the D-pad is mapped.
	for action in ["ui_accept", "ui_cancel"]:
		var event := InputEventJoypadButton.new()
		event.button_index = JOY_BUTTON_A if action == "ui_accept" else JOY_BUTTON_B
		if not InputMap.action_has_event(action, event):
			InputMap.action_add_event(action, event)


func _bind(action: String, letter: Key, arrow: Key, button: JoyButton, axis: JoyAxis, sign_value: float) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.16)
	for code in [letter, arrow]:
		var key := InputEventKey.new()
		key.physical_keycode = code
		InputMap.action_add_event(action, key)
	var pad := InputEventJoypadButton.new()
	pad.button_index = button
	InputMap.action_add_event(action, pad)
	var motion := InputEventJoypadMotion.new()
	motion.axis = axis
	motion.axis_value = sign_value
	InputMap.action_add_event(action, motion)


func movement() -> Vector2:
	if finger != FREE:
		return stick
	return Input.get_vector("west", "east", "north", "south")


func stick_home() -> Vector2:
	var view := get_viewport_rect().size
	return Vector2(view.x - 54 if hud.left_handed else 54, view.y - 53)


func _input(event: InputEvent) -> void:
	# A browser may report touch support only after the first touch.
	if event is InputEventScreenTouch and not touch_device and event.device != InputEvent.DEVICE_ID_EMULATION:
		touch_device = true
		queue_redraw()
		hud.queue_redraw()
	if hud.handle(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_E, KEY_SPACE]:
			interact_requested.emit()
			get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_A:
		interact_requested.emit()
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch:
		_contact(event.index, event.position, event.pressed, event.canceled)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position)
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_contact(MOUSE, event.position, event.pressed, event.canceled)
		elif event is InputEventMouseMotion and finger == MOUSE:
			_drag(MOUSE, event.position)


func _contact(id: int, point: Vector2, pressed: bool, canceled := false) -> void:
	if not pressed or canceled:
		var tapped := (id == _tap_id and not canceled and Time.get_ticks_msec() <= _tap_deadline
			and point.distance_to(_tap_start) <= DEAD_ZONE)
		_release(id)
		if tapped:
			interact_requested.emit()
			get_viewport().set_input_as_handled()
		return
	_tap_id = id
	_tap_start = point
	_tap_deadline = Time.get_ticks_msec() + TAP_MS
	if finger == FREE:
		finger = id
		origin = point
		stick = Vector2.ZERO


func _drag(id: int, point: Vector2) -> void:
	# Once movement starts, returning to the origin cannot turn it into a tap.
	if id == _tap_id and point.distance_to(_tap_start) > DEAD_ZONE:
		_tap_id = FREE
	if id != finger:
		return
	var offset := point - origin
	# Moving the thumb beyond the radius carries the stick with it.
	if offset.length() > RADIUS:
		origin = point - offset.limit_length(RADIUS)
	stick = offset.normalized() * clampf((offset.length() - DEAD_ZONE) / (RADIUS - DEAD_ZONE), 0.0, 1.0)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_PAUSED:
		_release()


func _release(id := FREE) -> void:
	if id == FREE or id == _tap_id:
		_tap_id = FREE
	if id == FREE or id == finger:
		finger = FREE
		stick = Vector2.ZERO
		queue_redraw()


func _draw() -> void:
	if hud.open or (hud.encounter and hud.encounter.active):
		return
	# Keep the stick in its resting place until a drag actually starts.
	var steering := finger != FREE and finger != _tap_id
	if touch_device or steering:
		var center := origin.round() if steering else stick_home()
		var strength := 1.0 if steering else 0.48
		draw_circle(center, RADIUS, Color(0.04, 0.09, 0.1, 0.32 * strength))
		draw_arc(center, RADIUS, 0, TAU, 48, Color(1, 1, 0.95, 0.48 * strength))
		draw_circle(center + (stick * RADIUS).round(), 11, Color(1, 0.96, 0.83, 0.59 * strength))
