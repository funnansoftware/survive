extends RefCounted
## Input and painting share a single virtual pixel layout in both orientations.
const Encounter := preload("res://world/encounter.gd")
const Boar := preload("res://art/actors/boar.png")
const CHOICES := ["Fight", "Sneak", "Back away"]
const ACTIONS := ["Attack", "Dodge", "Wind", "End turn", "Flee"]
const ICONS := [1, 3, 2, 4, 5]
const OUTCOME := ["Continue", "Try again"]
var hud: Node2D
var trail: Encounter


func _init(pack, encounter: Encounter) -> void:
	hud = pack
	trail = encounter


func _buttons() -> Array:
	match trail.mode:
		Encounter.Mode.TRAIL: return CHOICES
		Encounter.Mode.FIGHT: return ACTIONS
	return OUTCOME


func _area() -> Rect2:
	var view := hud.get_viewport_rect().size
	var fight := trail.mode == Encounter.Mode.FIGHT
	var width := minf(view.x - 14, 304) if fight else 246.0
	var height := 58 if fight else 69
	return Rect2(floorf((view.x - width) / 2), view.y - height - 5, width, height)


func button(index: int) -> Rect2:
	var rect := _area()
	var step := floorf((rect.size.x - 8) / _buttons().size())
	var x := floorf((rect.size.x - step * _buttons().size()) / 2)
	var h := 38 if trail.mode == Encounter.Mode.FIGHT else 29
	return Rect2(rect.position + Vector2(x + index * step + 1, rect.size.y - h - 5), Vector2(step - 2, h))


func back() -> void:
	if trail.locked:
		return
	match trail.mode:
		Encounter.Mode.TRAIL:
			trail.choose(Encounter.Choice.LEAVE)
		Encounter.Mode.RESULT:
			trail.resolve(false)
		Encounter.Mode.FIGHT:
			trail.cursor = Encounter.NO_CELL
			trail.selected = Encounter.Action.END
			trail.hint = "Choose Flee to disengage and leave."


func _activate(index: int) -> void:
	match trail.mode:
		Encounter.Mode.TRAIL: trail.choose(index)
		Encounter.Mode.FIGHT: trail.act(index)
		Encounter.Mode.RESULT: trail.resolve(index == 1)


func _focused() -> int:
	if trail.selected >= 0:
		return trail.selected
	if trail.mode == Encounter.Mode.FIGHT and not trail.duel.action:
		return Encounter.Action.END
	return 0


func handle(event: InputEvent, key: Key, pad: JoyButton, tapped: bool) -> void:
	if trail.locked:
		return
	var fight := trail.mode == Encounter.Mode.FIGHT
	var sheet_key := key == KEY_F or pad == JOY_BUTTON_BACK
	if fight and (sheet_key or (tapped and Rect2(_area().position.x, 4, 84, 32).has_point(event.position))):
		hud.toggle(hud.Menu.SHEET)
		return
	if tapped:
		for i in _buttons().size():
			if button(i).grow(1).has_point(event.position):
				_activate(i)
				return
		if fight and not _area().has_point(event.position) and event.position.y > 58:
			var point: Vector2 = trail.get_global_transform_with_canvas().affine_inverse() * event.position
			var cell := Encounter.cell_at(point)
			# The upper part of the boar extends beyond its ground tile.
			var body := Rect2(Encounter.point(trail.duel.boar) - Vector2(17, 24), Vector2(34, 25))
			if body.has_point(point) and cell != trail.cursor:
				cell = trail.duel.boar
			trail.move_to(cell)
		return
	if key == KEY_ESCAPE or pad == JOY_BUTTON_B:
		back()
		return
	if key >= KEY_1 and key < KEY_1 + _buttons().size():
		_activate(key - KEY_1)
		return
	if fight:
		if key == KEY_Q or pad == JOY_BUTTON_X:
			trail.act(Encounter.Action.ATTACK)
			return
		if key == KEY_H or pad == JOY_BUTTON_Y:
			trail.act(Encounter.Action.WIND)
			return
		if key == KEY_SPACE or pad == JOY_BUTTON_RIGHT_SHOULDER:
			trail.act(Encounter.Action.END)
			return
	if key in [KEY_ENTER, KEY_E, KEY_SPACE] or pad == JOY_BUTTON_A:
		if fight and trail.cursor != Encounter.NO_CELL:
			trail.move_to(trail.cursor)
		else:
			_activate(_focused())
		return
	var dir := Vector2i.ZERO
	if key in [KEY_LEFT, KEY_A] or pad == JOY_BUTTON_DPAD_LEFT:
		dir.x = -1
	elif key in [KEY_RIGHT, KEY_D] or pad == JOY_BUTTON_DPAD_RIGHT:
		dir.x = 1
	elif key in [KEY_UP, KEY_W] or pad == JOY_BUTTON_DPAD_UP:
		dir.y = -1
	elif key in [KEY_DOWN, KEY_S] or pad == JOY_BUTTON_DPAD_DOWN:
		dir.y = 1
	else:
		return
	if fight and (trail.cursor != Encounter.NO_CELL or dir.y < 0):
		var cell := trail.duel.player if trail.cursor == Encounter.NO_CELL else trail.cursor + dir
		if cell.y < Encounter.Grid.SIZE.y:
			trail.cursor = cell.clamp(Vector2i.ZERO, Encounter.Grid.SIZE - Vector2i.ONE)
			trail.selected = -1
			return
		trail.cursor = Encounter.NO_CELL
		trail.selected = 0
	else:
		var inc := dir.x if dir.x else dir.y
		trail.selected = posmod(_focused() + inc, _buttons().size())


func _bar(origin: Vector2, width: int, value: int, maximum: int) -> void:
	var fill := roundi((width - 2.0) * value / maximum)
	hud.draw_rect(Rect2(origin, Vector2(width, 7)), hud.INK)
	hud.draw_rect(Rect2(origin + Vector2.ONE, Vector2(width - 2, 5)), Color("562637"))
	if fill > 0:
		hud.draw_rect(Rect2(origin + Vector2.ONE, Vector2(fill, 5)), Color("ba3740"))
		hud.draw_rect(Rect2(origin + Vector2.ONE, Vector2(fill, 2)), Color("ff8265"))


func portrait(rect: Rect2, hp: int, limit: int) -> void:
	var p := rect.position
	hud._fighter_icon(0, p + Vector2(14, 21))
	var label := "Fighter"
	if hud._device == hud.Device.KEYS:
		label = "Fighter  F"
	hud._text(p + Vector2(30, 9), label, hud.PAPER)
	_bar(p + Vector2(30, 23), 48, hp, limit)


func _middle(rect: Rect2, text: String, color: Color) -> void:
	var size: Vector2 = hud.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	hud._panel_text(rect.get_center() - size * 0.5, text, color)


func _health(top: Rect2) -> void:
	var rules := trail.rules
	var duel := trail.duel
	var p := top.position
	var right := Vector2(top.end.x - 86, p.y)
	hud._fighter_icon(0, p + Vector2(18, 17))
	hud._panel_text(p + Vector2(35, 6), "HP %d/%d" % [rules.hp, rules.MAX_HP], hud._colors.body)
	_bar(p + Vector2(35, 20), 48, rules.hp, rules.MAX_HP)
	hud.draw_texture_rect_region(Boar, Rect2(right + Vector2(46, 1), Vector2(-38, 30)), Rect2(5, 2, 38, 30))
	hud._panel_text(right + Vector2(1, 6), "HP %d/%d" % [rules.boar_hp, rules.BOAR_HP], hud._colors.body)
	_bar(right + Vector2(1, 20), 46, rules.boar_hp, rules.BOAR_HP)
	var status := "Your turn" if duel.player_turn else "Boar's turn"
	var detail := "R%d   %d ft" % [duel.round_number, duel.feet]
	var middle := Rect2(p + Vector2(85, 4), Vector2(top.size.x - 170, 12))
	_middle(middle, status, hud._colors.heading)
	middle.position.y += 12
	_middle(middle, detail, hud._colors.muted)


func draw() -> void:
	var fight := trail.mode == Encounter.Mode.FIGHT
	var view := hud.get_viewport_rect().size
	var area := _area()
	var top := Rect2(area.position.x, 4, area.size.x, 52)
	hud._box(top)
	if fight:
		_health(top)
	else:
		var title := "Wild boar   •   West fence" if trail.mode == Encounter.Mode.TRAIL else trail.result
		hud._fighter_icon(6 if trail.mode == Encounter.Mode.TRAIL else 0, top.position + Vector2(21, 16))
		_middle(Rect2(top.position + Vector2(0, 5), Vector2(top.size.x, 21)), title, hud._colors.heading)
	hud.draw_rect(Rect2(top.position + Vector2(10, 31), Vector2(top.size.x - 20, 1)), hud._colors.line)
	hud._fighter_icon(7, top.position + Vector2(17, 41))
	_middle(Rect2(top.position + Vector2(21, 32), Vector2(top.size.x - 30, 17)), trail.log_line, hud._colors.body)
	hud._box(area)
	var hint := trail.hint
	if fight and trail.cursor != Encounter.NO_CELL and trail.reach.has(trail.cursor) and trail.cursor != trail._warning:
		hint = "Move %d ft   •   Confirm to move" % trail.reach[trail.cursor]
	if not fight:
		var label := "Stealth DC 15   •   +%d bonus" % trail.rules.skill_bonus("Stealth") if trail.mode == Encounter.Mode.TRAIL else "West fence"
		_middle(Rect2(area.position + Vector2(0, 4), Vector2(area.size.x, 13)), label, hud._colors.heading)
	var row := Rect2(area.position + Vector2(0, 2 if fight else 17), Vector2(area.size.x, 14))
	_middle(row, hint, hud._colors.body)
	var buttons := _buttons()
	for i in buttons.size():
		var r := button(i)
		var enabled := not fight or trail.can_use(i)
		var focus: bool = (trail.selected == i and hud._device != hud.Device.TOUCH)
		if fight and trail.selected < 0 and trail.cursor == Encounter.NO_CELL and not trail.locked:
			focus = i == _focused()
		hud._box(r, hud.Frame.SELECTED if focus else (hud.Frame.BUTTON if enabled else hud.Frame.POCKET))
		var ink: Color = hud._colors.accent if focus else hud.PAPER
		if fight:
			hud._fighter_icon(ICONS[i], r.get_center() - Vector2(0, 6))
			if i == Encounter.Action.WIND:
				hud._text(r.position + Vector2(r.size.x - 11, 5), str(trail.rules.winds), hud.PAPER)
			r.position.y += 9
		hud._center(r, buttons[i], ink if enabled else Color("acada1"))
	if trail.float_age < 0.92:
		var k := trail.float_age / 0.92
		var pos := trail.get_global_transform_with_canvas() * trail.float_origin
		pos.y = maxf(64.0, pos.y - 37 - 20 * k)
		pos.x = clampf(pos.x, 20, view.x - 20)
		var tint := Color(trail.float_color, 1.0 - smoothstep(0.55, 1.0, k))
		hud._text(pos - Vector2(8, 6), trail.float_text, tint, Color(hud.INK, tint.a))
