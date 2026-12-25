extends RefCounted
## One continuous grid. The first two rows are the pack, the last two the chest.
const Pack := preload("res://world/inventory.gd")
const SLOTS := Pack.CAPACITY * 2
const COLUMNS := 4

var hud: Node2D
var chest: Pack
var selected := 0
var _receipt := ""


func _init(panel: Node2D, storage: Pack) -> void:
	hud = panel
	chest = storage


func _owner(index: int) -> Pack:
	return hud._field.pack if index < Pack.CAPACITY else chest


func begin() -> void:
	selected = 0
	_receipt = ""
	for i in SLOTS:
		if _owner(i).slots[i % Pack.CAPACITY]:
			selected = i
			break
	hud.toggle(hud.Menu.CHEST)


func slot(index: int) -> Rect2:
	var y := 39 if index < Pack.CAPACITY else 123
	var at := Vector2(15 + index % COLUMNS * 48, y + ((index % Pack.CAPACITY) >> 2) * 34)
	return Rect2(hud._panel().position + at, Vector2(42, 30))


func button() -> Rect2:
	return hud._craft_button()


func _other() -> int:
	return (selected + Pack.CAPACITY) % SLOTS


func _describe(stack: Pack.Stack) -> String:
	var item := String(Pack.NAMES[stack.item]).to_lower()
	return item if stack.count == 1 else "%s ×%d" % [item, stack.count]


func _move() -> void:
	var source := _owner(selected)
	var index := selected % Pack.CAPACITY
	var stack := source.slots[index]
	if source.transfer_to(_owner(_other()), index):
		# Leave focus on the empty slot so a double tap cannot move a second stack.
		_receipt = ("Took " if source == chest else "Stored ") + _describe(stack)


func handle(event: InputEvent, key: Key, pad: JoyButton, tapped: bool) -> void:
	if key in [KEY_ESCAPE, KEY_I, KEY_TAB] or pad in [JOY_BUTTON_B, JOY_BUTTON_Y] \
			or (tapped and hud._dismiss_at(event.position)):
		hud.toggle()
		return
	var previous := selected
	if key in [KEY_E, KEY_ENTER, KEY_SPACE] or pad == JOY_BUTTON_A or (tapped and button().has_point(event.position)):
		_move()
	elif tapped:
		for i in SLOTS:
			if slot(i).grow(2).has_point(event.position):
				selected = i
				break
	elif key == KEY_R or pad in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		selected = _other()
	elif key in [KEY_A, KEY_LEFT] or pad == JOY_BUTTON_DPAD_LEFT:
		selected = posmod(selected - 1, SLOTS)
	elif key in [KEY_D, KEY_RIGHT] or pad == JOY_BUTTON_DPAD_RIGHT:
		selected = (selected + 1) % SLOTS
	elif key in [KEY_W, KEY_UP] or pad == JOY_BUTTON_DPAD_UP:
		selected = posmod(selected - COLUMNS, SLOTS)
	elif key in [KEY_S, KEY_DOWN] or pad == JOY_BUTTON_DPAD_DOWN:
		selected = (selected + COLUMNS) % SLOTS
	else:
		return
	if selected != previous:
		_receipt = ""
	hud.queue_redraw()


func _chest_icon(p: Vector2) -> void:
	hud.draw_rect(Rect2(p, Vector2(15, 12)), hud.INK)
	hud.draw_rect(Rect2(p + Vector2.ONE, Vector2(13, 10)), Color("9a4f2b"))
	hud.draw_rect(Rect2(p + Vector2.ONE, Vector2(13, 3)), Color("de9142"))
	for x in [2, 11]:
		hud.draw_rect(Rect2(p + Vector2(x, 1), Vector2(2, 10)), Color("edb455"))
	hud.draw_rect(Rect2(p + Vector2(1, 5), Vector2(13, 1)), hud.INK)
	hud.draw_rect(Rect2(p + Vector2(5, 4), Vector2(5, 5)), hud.INK)
	hud.draw_rect(Rect2(p + Vector2(6, 5), Vector2(3, 3)), hud.GOLD)


func _action() -> void:
	var source := _owner(selected)
	var target := _owner(_other())
	var stack := source.slots[selected % Pack.CAPACITY]
	var label := _receipt if _receipt else "Select an item to move"
	var enabled := false
	if stack:
		var item := _describe(stack)
		var place := "chest" if target == chest else "pack"
		enabled = target.can_add(stack.item, stack.count)
		if enabled:
			var verb := "Take " if source == chest else "Store "
			if source.is_equipped(stack.item):
				verb = "Unequip & store "
			label = hud._hint("E  ", "A  ") + verb + item
		elif stack.item in Pack.UNIQUE and target.count(stack.item):
			label = "%s already in %s" % [Pack.NAMES[stack.item], place]
		else:
			label = "No room in %s for %s" % [place, item]
	hud._box(button(), hud.Frame.SELECTED if enabled else hud.Frame.POCKET)
	hud._center(button(), label, hud._colors.accent if enabled else hud.PAPER)


func draw(p: Vector2) -> void:
	var colors: Dictionary = hud._colors
	hud._image(hud.Gathering.BAG, p + Vector2(23, 19), true)
	_chest_icon(p + Vector2(16, 107))
	for start in [0, Pack.CAPACITY]:
		var owner := _owner(start)
		var y := 14 if start == 0 else 108
		var name := "Pack" if start == 0 else "Chest"
		var filled := Pack.CAPACITY - owner.slots.count(null)
		var active := owner == _owner(selected)
		hud._panel_text(p + Vector2(38, y), "%s   %d/%d" % [name, filled, Pack.CAPACITY],
			colors.heading if active else colors.body)
		if not active:
			hud._panel_text(p + Vector2(117, y), hud._hint("R  Switch", "RB  Switch"), colors.muted)
	for i in SLOTS:
		var rect := slot(i)
		var owner := _owner(i)
		var stack := owner.slots[i % Pack.CAPACITY]
		hud._box(rect, hud.Frame.SELECTED if i == selected else hud.Frame.POCKET)
		if not stack:
			hud.draw_rect(Rect2(rect.get_center() - Vector2.ONE, Vector2(2, 2)), colors.line)
			continue
		hud._image(stack.item, rect.get_center() - Vector2(3, 0))
		if owner.is_equipped(stack.item):
			hud._checkmark(rect.end - Vector2(13, 7))
		elif stack.item not in Pack.UNIQUE:
			hud._text(rect.end - Vector2(11, 13), str(stack.count))
	_action()
