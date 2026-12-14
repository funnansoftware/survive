extends Node2D
## Screen coordinates are virtual pixels, shared by drawing and the hit tests.
const Gathering := preload("res://world/gathering.gd")
const Pack := preload("res://world/inventory.gd")
const FONT := preload("res://art/ui/field.fnt")
const ICONS := preload("res://art/ui/supplies.png")
const FRAMES := preload("res://art/ui/frames.png")
const RISE := 38.0
const LIFETIME := 1.08
const PAPER := Color("fff3cc")
const GOLD := Color("ffd47c")
const FADED := Color("c3c7ac")
const MINT := Color("adeda1")
const INK := Color("14191f")
const BAG := 5
const PANEL := Vector2(216, 208)
const GOAL := Rect2(8, 8, 110, 39)

enum Device { TOUCH, KEYS, PAD }
enum Frame { PANEL, BUTTON, POCKET, SELECTED, CLOSE }

class Pickup:
	var item: int
	var amount: int
	var origin: Vector2
	var age := 0.0

	func _init(kind: int, count: int, point: Vector2) -> void:
		item = kind
		amount = count
		origin = point

	func opacity() -> float:
		return 1.0 - smoothstep(0.25, 1.0, age / LIFETIME)

	func position(camera: Transform2D, width: float) -> Vector2:
		var point := camera * origin - Vector2(0, RISE * age / LIFETIME)
		point.x = clampf(point.x, 18, width - 18)
		return point.round()

var open := false
var selected := 0
var _field: Gathering
var _controls: Node2D
var _device := Device.KEYS
var _message := ""
var _icon := -1
var _seconds := 0.0
var _back_quits := true
var _pickups: Array[Pickup] = []
var _frames: Array[StyleBoxTexture] = []


func setup(gathering: Gathering, controls) -> void:
	# Tile the edges and center at one texel per world pixel, even on odd widths.
	for i in Frame.size():
		var frame := StyleBoxTexture.new()
		frame.texture = FRAMES
		frame.region_rect = Rect2(32 * i, 0, 32, 32)
		frame.set_texture_margin_all(6)
		frame.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		frame.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		_frames.append(frame)
	_field = gathering
	_controls = controls
	_device = Device.TOUCH if controls.touch_device else Device.KEYS
	gathering.notice.connect(_notify)
	gathering.collected.connect(_collected)
	gathering.focus_changed.connect(queue_redraw)
	gathering.pack.changed.connect(queue_redraw)
	get_viewport().size_changed.connect(queue_redraw)
	queue_redraw()


func _notify(message: String, icon: int) -> void:
	_message = message
	_icon = icon
	_seconds = 2.4
	queue_redraw()


func _collected(item: int, amount: int, feet: Vector2) -> void:
	_seconds = 0.0
	# Anchor each reward where it was picked up. Near the north edge let
	# it rise from below the boots so it clears the top row of controls.
	var screen := _field.get_global_transform_with_canvas() * feet
	var under_controls := (not _field.repaired and screen.x < GOAL.end.x + 18) or (
		screen.x > _bag_button().position.x - 18)
	var headroom := 44 + RISE + 10 + (GOAL.end.y if under_controls else 0.0)
	var offset := -44 if screen.y >= headroom else 54
	_pickups.append(Pickup.new(item, amount, feet + Vector2(0, offset)))
	queue_redraw()


func _process(delta: float) -> void:
	if not _pickups.is_empty():
		for pickup in _pickups:
			pickup.age += delta
		while not _pickups.is_empty() and _pickups.front().age >= LIFETIME:
			_pickups.pop_front()
		queue_redraw()
	if _seconds > 0.0:
		_seconds -= delta
		if _seconds <= 0.0:
			queue_redraw()


func _bag_button() -> Rect2:
	return Rect2(get_viewport_rect().size.x - 79, 6, 35, 35)


func _action_button() -> Rect2:
	return Rect2(get_viewport_rect().size - Vector2(113, 65), Vector2(99, 40))


func _panel() -> Rect2:
	return Rect2(((get_viewport_rect().size - PANEL) / 2).floor(), PANEL)


func _slot(index: int) -> Rect2:
	return Rect2(_panel().position + Vector2(15 + index % 4 * 48, 41 + (index >> 2) * 47), Vector2(42, 42))


func _drop_button() -> Rect2:
	return Rect2(_panel().position + Vector2(106, 169), Vector2(96, 27))


func toggle() -> void:
	if _field.busy:
		return
	open = not open
	if open:
		_back_quits = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false if open else _back_quits
	_controls._release()
	_seconds = 0
	_pickups.clear()
	if open and not _field.pack.slots[selected]:
		for i in Pack.CAPACITY:
			if _field.pack.slots[i]:
				selected = i
				break
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and open:
		toggle()
	elif what == NOTIFICATION_EXIT_TREE and open:
		get_tree().quit_on_go_back = _back_quits


func _drop() -> void:
	if _field.pack.slots[selected]:
		toggle()
		_field.drop(selected)


func _tap(point: Vector2) -> bool:
	if open:
		var panel := _panel()
		if not panel.has_point(point) or Rect2(panel.position + Vector2(181, 2), Vector2(34, 34)).has_point(point):
			toggle()
		elif _drop_button().has_point(point):
			_drop()
		else:
			for i in Pack.CAPACITY:
				if _slot(i).grow(2).has_point(point):
					selected = i
					queue_redraw()
					break
		return true
	if _field.busy and _action_button().grow(3).has_point(point):
		return true
	if _bag_button().grow(2).has_point(point):
		toggle()
	elif not _field.repaired and GOAL.has_point(point):
		if _field.pack.has_materials(Pack.REPAIR):
			_notify("Mend the gap by the west sign", Gathering.HAMMER)
		elif _field.pack.count(Pack.Item.STICK) < Pack.REPAIR[Pack.Item.STICK]:
			_notify("Follow the path west for sticks", Pack.Item.STICK)
		else:
			_notify("Cut cattails along the banks", Pack.Item.CATTAIL)
	elif _field.target and (_action_button().grow(3).has_point(point) or
			point.distance_to(_field.target.sprite.get_global_transform_with_canvas().origin - Vector2(0, 10)) < 15):
		_field.interact()
	else:
		return false
	return true


func handle(event: InputEvent) -> bool:
	if not _field:
		return false
	var key := KEY_NONE
	var pad := JOY_BUTTON_INVALID
	var device := _device
	var tapped := false
	if event is InputEventScreenTouch and event.pressed and not event.canceled:
		device = Device.TOUCH
		tapped = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.device != InputEvent.DEVICE_ID_EMULATION:
		device = Device.KEYS
		tapped = true
	elif event is InputEventKey and event.pressed and not event.echo:
		key = event.keycode
		device = Device.KEYS
	elif event is InputEventJoypadButton and event.pressed:
		pad = event.button_index
		device = Device.PAD
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.3:
		device = Device.PAD
	if device != _device:
		_device = device
		queue_redraw()
	if tapped:
		return _tap(event.position)
	if key in [KEY_I, KEY_TAB] or pad == JOY_BUTTON_Y:
		toggle()
		return true
	if open:
		if key == KEY_ESCAPE or pad == JOY_BUTTON_B:
			toggle()
		elif key == KEY_Q or pad == JOY_BUTTON_X:
			_drop()
		elif key in [KEY_A, KEY_LEFT] or pad == JOY_BUTTON_DPAD_LEFT:
			selected = posmod(selected - 1, Pack.CAPACITY)
		elif key in [KEY_D, KEY_RIGHT] or pad == JOY_BUTTON_DPAD_RIGHT:
			selected = (selected + 1) % Pack.CAPACITY
		elif key in [KEY_W, KEY_UP, KEY_S, KEY_DOWN] or pad in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
			selected = (selected + 4) % Pack.CAPACITY
		else:
			return true
		queue_redraw()
		return true
	if key in [KEY_E, KEY_SPACE] or pad == JOY_BUTTON_A:
		_field.interact()
		return true
	return false


func _text(point: Vector2, value: String, color := PAPER) -> void:
	var baseline := point.round() + Vector2(0, 8)
	draw_string(FONT, baseline + Vector2.DOWN, value, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, INK)
	draw_string(FONT, baseline, value, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, color)


func _center(rect: Rect2, value: String, color := PAPER) -> void:
	var size := FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	_text(rect.get_center() - size / 2, value, color)


func _image(item: int, center: Vector2, small := false, tint := Color.WHITE) -> void:
	# Both sheets have a native drawing size. Never resample an inventory icon.
	var sheet := ICONS if small else Gathering.ATLAS
	var side := 16 if small else 24
	var size := Vector2(side, side)
	draw_texture_rect_region(sheet, Rect2((center - size / 2).round(), size),
		Rect2(Vector2(item * side, 0), size), tint)


func _draw_pickups() -> void:
	var camera := _field.get_global_transform_with_canvas()
	for pickup in _pickups:
		var center := pickup.position(camera, get_viewport_rect().size.x)
		var label := "+%d" % pickup.amount
		var alpha := pickup.opacity()
		var baseline := center + Vector2(-15, 3)
		for offset in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			draw_string(FONT, baseline + offset, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(INK, alpha))
		draw_string(FONT, baseline, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(PAPER, alpha))
		_image(pickup.item, center + Vector2(7, 0), true, Color(Color.WHITE, alpha))


func _box(rect: Rect2, frame := Frame.PANEL) -> void:
	draw_style_box(_frames[frame], rect)


func _hint(keys: String, pad: String) -> String:
	return [ "", keys, pad ][_device]


func _draw() -> void:
	if not _field:
		return
	if open:
		_draw_pack()
		return
	if not _pickups.is_empty():
		_draw_pickups()
	if not _field.repaired:
		_draw_goal()
	var bag := _bag_button().grow(-2)
	_box(bag)
	_image(BAG, bag.get_center())
	var shortcut := _hint("I", "Y")
	if shortcut:
		var keycap := Rect2(bag.end - Vector2(9, 9), Vector2(14, 14))
		_box(keycap, Frame.POCKET)
		_center(keycap, shortcut, GOLD)
	if _field.target and not _field.busy:
		_draw_action()
	if _seconds > 0:
		var width := FONT.get_string_size(_message, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 36
		var r := Rect2(floorf((get_viewport_rect().size.x - width) / 2), 54, width, 26)
		_box(r)
		_image(_icon, r.position + Vector2(14, 13), true)
		_text(r.position + Vector2(26, 8), _message, MINT)


func _draw_goal() -> void:
	var ready := _field.pack.has_materials(Pack.REPAIR)
	_box(GOAL)
	var p := GOAL.position
	_image(Gathering.HAMMER, p + Vector2(14, 12), true)
	_text(p + Vector2(25, 7), "Mend west fence", MINT if ready else GOLD)
	var x := 17
	for item in Pack.REPAIR:
		var n := _field.pack.count(item)
		var needed: int = Pack.REPAIR[item]
		_image(item, p + Vector2(x, 26), true)
		_text(p + Vector2(x + 12, 21), "%d/%d" % [mini(n, needed), needed], MINT if n >= needed else PAPER)
		x += 49


func _draw_action() -> void:
	var r := _action_button().grow_individual(-5, -3, -5, -3)
	var item := _field.target.item
	var repair := item == Gathering.HAMMER
	var verb := "Mend" if repair else ("Pick up" if _field.target.dropped else "Gather")
	var label: String = "Fence" if repair else Pack.NAMES[item]
	if _field.target.dropped:
		label += " ×%d" % _field.target.amount
	var key := _hint("E  ", "A  ")
	_box(r, Frame.BUTTON)
	_image(item, r.position + Vector2(14, 17), true)
	_text(r.position + Vector2(25, 6), key + verb, GOLD)
	_text(r.position + Vector2(25, 18), label)


func _draw_pack() -> void:
	draw_rect(get_viewport_rect(), Color("0a1019a6"))
	var panel := _panel()
	var p := panel.position
	_box(panel)
	_image(BAG, p + Vector2(21, 18))
	_text(p + Vector2(39, 13), "Field pack", GOLD)
	var filled := Pack.CAPACITY - _field.pack.slots.count(null)
	_text(p + Vector2(128, 13), "%d / %d" % [filled, Pack.CAPACITY], FADED)
	_box(Rect2(p + Vector2(184, 8), Vector2(22, 21)), Frame.CLOSE)
	_center(Rect2(p + Vector2(184, 8), Vector2(22, 21)), "B" if _device == Device.PAD else "X")
	for i in Pack.CAPACITY:
		var r := _slot(i)
		var slot := _field.pack.slots[i]
		_box(r, Frame.SELECTED if i == selected else Frame.POCKET)
		if slot:
			_image(slot.item, r.get_center() - Vector2(1, 3))
			_text(r.end - Vector2(11, 13), str(slot.count))
		else:
			draw_rect(Rect2(r.get_center() - Vector2.ONE, Vector2(2, 2)), Color("51635d"))
	draw_rect(Rect2(p + Vector2(15, 136), Vector2(186, 1)), Color("6f6951"))
	var stack := _field.pack.slots[selected]
	if stack:
		_text(p + Vector2(16, 143), Pack.NAMES[stack.item], GOLD)
		_text(p + Vector2(165, 143), "%d / %d" % [stack.count, Pack.LIMIT], FADED)
		_text(p + Vector2(16, 155), Pack.NOTES[stack.item], FADED)
		_box(_drop_button(), Frame.BUTTON)
		_center(_drop_button(), _hint("Q  ", "X  ") + "Put down")
	else:
		_text(p + Vector2(16, 145), "Empty slot", FADED)
		_text(p + Vector2(16, 159), "Gather items out in the field.", FADED)
	_text(p + Vector2(16, 178), _hint("Esc  Close", "B  Close"), FADED)
