extends RefCounted
## Input and painting share a single virtual pixel layout in both orientations.
const Encounter := preload("res://world/encounter.gd")
const Pack := preload("res://world/inventory.gd")
const Initiative := preload("res://world/initiative_hud.gd")
const FIGHTER := Encounter.Duel.Actor.FIGHTER
const ACTIONS := ["Attack", "Dodge", "Wind", "End turn", "Flee"]
const ICONS := [1, 3, 2, 4, 5]
var hud: Node2D
var encounter: Encounter


func _init(pack, fight: Encounter) -> void:
	hud = pack
	encounter = fight


static func action_area(view: Vector2) -> Rect2:
	# Always use the full screen here, even when the map edge shifts the grid.
	var width := minf(view.x - 14, 304)
	var height := 58
	return Rect2(floorf((view.x - width) / 2), view.y - height - 2, width, height)


func _area() -> Rect2:
	return action_area(hud.get_viewport_rect().size)


func button(index: int) -> Rect2:
	var rect := _area()
	var step := floorf((rect.size.x - 8) / ACTIONS.size())
	var x := floorf((rect.size.x - step * ACTIONS.size()) / 2)
	var h := 38
	return Rect2(rect.position + Vector2(x + index * step + 1, rect.size.y - h - 5), Vector2(step - 2, h))


func back() -> void:
	if encounter.locked:
		return
	encounter.cursor = Encounter.NO_CELL
	encounter.selected = Encounter.Action.END
	encounter.hint = "Choose Flee to disengage and leave."


func _focused() -> int:
	if encounter.selected >= 0:
		return encounter.selected
	if not encounter.duel.action:
		return Encounter.Action.END
	return 0


func _tap_board(point: Vector2) -> void:
	var cell := encounter.cell_at(point)
	# Sprites extend into the row above their feet. Where they overlap, use
	# the closest body center. Leave a pending movement confirmation tappable.
	if cell != encounter.cursor:
		var best := INF
		for enemy in encounter.duel.enemies.values():
			var center := encounter.point(enemy) - Vector2(0, 12)
			var offset := (point - center).abs()
			if offset.x <= 17 and offset.y <= 12 and offset.length_squared() < best:
				cell = enemy
				best = offset.length_squared()
	encounter.move_to(cell)


func _tap_initiative(point: Vector2) -> bool:
	var frame := encounter.hud_frame()
	var order := Initiative.display_order(encounter.duel, encounter.preparing)
	for i in order.size():
		var active := not encounter.preparing and i == encounter.duel.turn_index
		if Initiative.slot(frame, i, order.size(), active).grow(2).has_point(point):
			encounter.camera_actor = order[i]
			if order[i] != FIGHTER:
				encounter.select_target(order[i])
			return true
	return false


func handle(event: InputEvent, key: Key, pad: JoyButton, tapped: bool) -> void:
	# Looking around is safe even while a roll or an enemy turn locks actions.
	if tapped and _tap_initiative(event.position):
		return
	if encounter.locked:
		return
	if tapped or key != KEY_NONE or pad != JOY_BUTTON_INVALID:
		encounter.camera_actor = -1
	if tapped:
		for i in ACTIONS.size():
			if button(i).grow(1).has_point(event.position):
				encounter.act(i)
				return
		if not _area().has_point(event.position) and event.position.y > Initiative.bottom(encounter.hud_frame()):
			_tap_board(encounter.get_global_transform_with_canvas().affine_inverse() * event.position)
		return
	if key == KEY_TAB or pad == JOY_BUTTON_LEFT_SHOULDER:
		encounter.cycle_target()
		return
	if key == KEY_ESCAPE or pad == JOY_BUTTON_B:
		back()
		return
	if key >= KEY_1 and key < KEY_1 + ACTIONS.size():
		encounter.act(key - KEY_1)
		return
	if key == KEY_Q or pad == JOY_BUTTON_X:
		encounter.act(Encounter.Action.ATTACK)
		return
	if key == KEY_H or pad == JOY_BUTTON_Y:
		encounter.act(Encounter.Action.WIND)
		return
	if key == KEY_SPACE or pad == JOY_BUTTON_RIGHT_SHOULDER:
		encounter.act(Encounter.Action.END)
		return
	if key in [KEY_ENTER, KEY_E, KEY_SPACE] or pad == JOY_BUTTON_A:
		if encounter.cursor != Encounter.NO_CELL:
			encounter.move_to(encounter.cursor)
		else:
			encounter.act(_focused())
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
	if (encounter.cursor != Encounter.NO_CELL or dir.y < 0):
		var cell := encounter.duel.player if encounter.cursor == Encounter.NO_CELL else encounter.cursor + dir
		if cell.y < Encounter.Grid.SIZE.y:
			encounter.cursor = cell.clamp(Vector2i.ZERO, Encounter.Grid.SIZE - Vector2i.ONE)
			encounter.selected = -1
			return
		encounter.cursor = Encounter.NO_CELL
		encounter.selected = 0
	else:
		var inc := dir.x if dir.x else dir.y
		encounter.selected = posmod(_focused() + inc, ACTIONS.size())


func _middle(rect: Rect2, text: String, color: Color) -> void:
	var size: Vector2 = hud.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11)
	hud._panel_text(rect.get_center() - size * 0.5, text, color)


func _enemy_rolling() -> bool:
	for id in encounter.duel.enemies:
		if encounter.dice_for(id).rolling:
			return true
	return false


func _status(area: Rect2) -> void:
	var row := Rect2(area.position + Vector2(8, 2), Vector2(area.size.x - 16, 14))
	var duel := encounter.duel
	# Keep results with the action buttons, leaving the field above the grid open.
	if encounter.preparing or encounter.show_result:
		var line := encounter.log_line
		if encounter.preparing and encounter.fighter_dice.rolling and not _enemy_rolling():
			line = "Stealth    DC %d" % encounter.last_stealth_dc
		_middle(row, line, hud._colors.body)
		return
	var hint := encounter.hint
	if encounter.cursor != Encounter.NO_CELL and encounter.reach.has(encounter.cursor) and encounter.cursor != encounter._warning:
		hint = "Move %d ft   •   Confirm to move" % encounter.reach[encounter.cursor]
	var budget := "Round %d   •   %d ft" % [duel.round_number, duel.feet]
	var size: float = hud.FONT.get_string_size(budget, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var hint_size: float = hud.FONT.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	if size + 12 + hint_size > row.size.x:
		budget = "R%d  •  %d ft" % [duel.round_number, duel.feet]
		size = hud.FONT.get_string_size(budget, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	if size + 12 + hint_size <= row.size.x:
		_middle(Rect2(row.position, Vector2(size, row.size.y)), budget, hud._colors.heading)
		hud.draw_rect(Rect2(row.position + Vector2(size + 6, 3), Vector2(1, 8)), hud._colors.line)
		row.position.x += size + 12
		row.size.x -= size + 12
	_middle(row, hint, hud._colors.body)


func draw() -> void:
	Initiative.draw(hud, encounter.hud_frame(), encounter.duel, encounter.preparing)
	var area := _area()
	hud._box(area)
	_status(area)
	for i in ACTIONS.size():
		var r := button(i)
		var enabled := encounter.can_use(i)
		var focus: bool = (encounter.selected == i and hud._device != hud.Device.TOUCH)
		if encounter.selected < 0 and encounter.cursor == Encounter.NO_CELL and not encounter.locked:
			focus = i == _focused()
		hud._box(r, hud.Frame.SELECTED if focus else (hud.Frame.BUTTON if enabled else hud.Frame.POCKET))
		var ink: Color = hud._colors.accent if focus else hud.PAPER
		var center := r.get_center() - Vector2(0, 6)
		if i == Encounter.Action.ATTACK and encounter.rules.wielding_axe:
			hud._image(Pack.Item.AXE, center, true)
		else:
			hud._fighter_icon(ICONS[i], center)
		if i == Encounter.Action.WIND:
			hud._text(r.position + Vector2(r.size.x - 11, 5), str(encounter.rules.winds), hud.PAPER)
		r.position.y += 9
		hud._center(r, ACTIONS[i], ink if enabled else Color("acada1"))


func _dice_rect(id: int, view: Vector2, top: float, avoid: Array[Rect2]) -> Rect2:
	var dice := encounter.dice_for(id)
	var feet := encounter.body_for(id).get_global_transform_with_canvas().origin
	var height := 36 if id == FIGHTER and not encounter.sneaking else 31
	var box := dice.bounds(feet, height, view, top)
	# Reserve the full bounce above each head so a roll never changes sides
	# midair. Try the closest free interval between heads, cards and other dice.
	var bottom := maxf(top, roundf(feet.y - height - dice.CELL)) + dice.CELL
	var y := maxf(top, bottom - dice.CELL - dice.RISE)
	var arc := Rect2(box.position.x, y, box.size.x, bottom - y)
	var candidates := [box.position.x, 2.0, view.x - box.size.x - 2]
	var row: Array[Rect2] = []
	for obstacle in avoid:
		if obstacle.end.y > arc.position.y and obstacle.position.y < arc.end.y:
			row.append(obstacle)
			candidates.append(obstacle.position.x - box.size.x)
			candidates.append(obstacle.end.x)
	var origin := box.position.x
	var best := INF
	for x: float in candidates:
		if x < 2 or x + box.size.x > view.x - 2:
			continue
		var score := absf(x - origin)
		arc.position.x = x
		for other in row:
			score += arc.intersection(other).get_area() * view.x
		if score < best:
			best = score
			box.position.x = x
		if best == 0:
			break
	arc.position.x = box.position.x
	avoid.append(arc)
	return box


func draw_rolls() -> void:
	if not encounter.active and not encounter.fighter_dice.visible:
		return
	var view := hud.get_viewport_rect().size
	var top := Initiative.bottom(encounter.hud_frame()) if encounter.active else 72.0
	var avoid: Array[Rect2] = [hud._portrait()]
	var boxes: Array[Rect2] = []
	var ids := [FIGHTER]
	if encounter.active:
		ids.append_array(encounter.duel.enemies.keys())
	for id in ids:
		var feet := encounter.body_for(id).get_global_transform_with_canvas().origin.round()
		var height := 31 if id == FIGHTER else 25
		avoid.append(Rect2(feet - Vector2(14, height), Vector2(28, height + 1)))
	for id in ids:
		var dice := encounter.dice_for(id)
		if dice.visible:
			var box := _dice_rect(id, view, top, avoid)
			boxes.append(box)
			dice.draw(hud, box)
	if encounter.active and encounter.float_age < 0.92:
		var k := encounter.float_age / 0.92
		var pos := encounter.get_global_transform_with_canvas() * encounter.float_origin
		pos.y = maxf(Initiative.bottom(encounter.hud_frame()) + 6, pos.y - 37 - 20 * k)
		for box in boxes:
			if box.has_area() and box.grow_individual(14, 7, 14, 7).has_point(pos):
				pos.x = box.position.x - 14 if pos.x < box.get_center().x else box.end.x + 14
		pos.x = clampf(pos.x, 20, view.x - 20)
		var tint := Color(encounter.float_color, 1.0 - smoothstep(0.55, 1.0, k))
		hud._text(pos - Vector2(8, 6), encounter.float_text, tint, Color(hud.INK, tint.a))
