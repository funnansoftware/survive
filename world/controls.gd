extends Node2D
## A floating stick under the first finger, also usable with a mouse.
signal mute_changed(muted: bool)

const RADIUS := 30.0
const MOUSE := -2
const FREE := -1
@onready var hud := $"../Pack"
var finger := FREE
var origin := Vector2.ZERO
var stick := Vector2.ZERO
var muted := false
var touch_device := false


func _ready() -> void:
	touch_device = DisplayServer.is_touchscreen_available()
	get_viewport().size_changed.connect(queue_redraw)
	# Keep gameplay bindings independent of GUI navigation.
	_bind("west", KEY_A, KEY_LEFT, JOY_BUTTON_DPAD_LEFT, JOY_AXIS_LEFT_X, -1.0)
	_bind("east", KEY_D, KEY_RIGHT, JOY_BUTTON_DPAD_RIGHT, JOY_AXIS_LEFT_X, 1.0)
	_bind("north", KEY_W, KEY_UP, JOY_BUTTON_DPAD_UP, JOY_AXIS_LEFT_Y, -1.0)
	_bind("south", KEY_S, KEY_DOWN, JOY_BUTTON_DPAD_DOWN, JOY_AXIS_LEFT_Y, 1.0)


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


func _speaker() -> Vector2:
	return Vector2(get_viewport_rect().size.x - 21, 19)


func _toggle() -> void:
	muted = not muted
	mute_changed.emit(muted)
	queue_redraw()


func _input(event: InputEvent) -> void:
	if hud.handle(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M:
		_toggle()
	elif event is InputEventScreenTouch:
		_contact(event.index, event.position, event.pressed and not event.canceled)
	elif event is InputEventScreenDrag and finger == event.index:
		_drag(event.position)
	elif event is InputEventMouse and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			_contact(MOUSE, event.position, event.pressed)
		elif event is InputEventMouseMotion and finger == MOUSE:
			_drag(event.position)


func _contact(id: int, point: Vector2, pressed: bool) -> void:
	if pressed and point.distance_to(_speaker()) < 17:
		_toggle()
	elif pressed and finger == FREE:
		finger = id
		origin = point
		stick = Vector2.ZERO
	elif not pressed and finger == id:
		_release()
	queue_redraw()


func _drag(point: Vector2) -> void:
	var offset := point - origin
	# Moving the thumb beyond the radius carries the stick with it.
	if offset.length() > RADIUS:
		origin = point - offset.limit_length(RADIUS)
	stick = offset.normalized() * clampf((offset.length() - 3.0) / (RADIUS - 3.0), 0.0, 1.0)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_PAUSED:
		_release()


func _release() -> void:
	finger = FREE
	stick = Vector2.ZERO
	queue_redraw()


func _draw() -> void:
	var p := _speaker()
	var ink := Color("f2efd4cb")
	draw_circle(p, 11, Color("10202175"))
	draw_rect(Rect2(p + Vector2(-5, -2), Vector2(3, 5)), ink)
	for i in 3:
		draw_rect(Rect2(p + Vector2(-3+i, -2-i), Vector2(1, 5+2*i)), ink)
	if muted:
		for i in range(-2, 3):
			draw_rect(Rect2(p + Vector2(4 + i, i), Vector2.ONE), ink)
			draw_rect(Rect2(p + Vector2(4 + i, -i), Vector2.ONE), ink)
	else:
		draw_rect(Rect2(p + Vector2(3, -1), Vector2(1, 3)), ink)
		draw_rect(Rect2(p + Vector2(6, -2), Vector2(1, 5)), ink)
		for side in [-1, 1]:
			draw_rect(Rect2(p + Vector2(2, 2 * side), Vector2.ONE), ink)
			draw_rect(Rect2(p + Vector2(5, 3 * side), Vector2.ONE), ink)
			draw_rect(Rect2(p + Vector2(4, 4 * side), Vector2.ONE), ink)
	if touch_device or finger != FREE:
		var center := origin.round() if finger != FREE else Vector2(54, get_viewport_rect().size.y - 53)
		var strength := 1.0 if finger != FREE else 0.48
		draw_circle(center, RADIUS, Color(0.04, 0.09, 0.1, 0.32 * strength))
		draw_arc(center, RADIUS, 0, TAU, 48, Color(1, 1, 0.95, 0.48 * strength))
		draw_circle(center + (stick * RADIUS).round(), 11, Color(1, 0.96, 0.83, 0.59 * strength))
