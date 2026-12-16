extends RefCounted
## Input and painting share a single virtual pixel layout in both orientations.
const Encounter := preload("res://world/encounter.gd")
const Pack := preload("res://world/inventory.gd")
const Initiative := preload("res://world/initiative_hud.gd")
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


func handle(event: InputEvent, key: Key, pad: JoyButton, tapped: bool) -> void:
	if encounter.locked:
		return
	if tapped:
		for i in ACTIONS.size():
			if button(i).grow(1).has_point(event.position):
				encounter.act(i)
				return
		var duel := encounter.duel
		var index := duel.turn_order.find(Encounter.Duel.Actor.FIGHTER)
		var frame := encounter.hud_frame()
		var slot := Initiative.slot(frame, index, duel.turn_order.size(), duel.player_turn)
		if slot.has_point(event.position):
			hud.toggle(hud.Menu.SHEET, 0)
			return
		if not _area().has_point(event.position) and event.position.y > Initiative.bottom(frame):
			var point: Vector2 = encounter.get_global_transform_with_canvas().affine_inverse() * event.position
			var cell := encounter.cell_at(point)
			# The upper part of the boar extends beyond its ground tile.
			var body := Rect2(encounter.point(encounter.duel.boar) - Vector2(17, 24), Vector2(34, 25))
			if body.has_point(point) and cell != encounter.cursor:
				cell = encounter.duel.boar
			encounter.move_to(cell)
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


func _status(area: Rect2) -> void:
	var row := Rect2(area.position + Vector2(8, 2), Vector2(area.size.x - 16, 14))
	var duel := encounter.duel
	# Keep results with the action buttons, leaving the field above the grid open.
	if encounter.preparing or encounter.show_result:
		var line := encounter.log_line
		if encounter.preparing and encounter.fighter_dice.rolling and not encounter.boar_dice.rolling:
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


func _dice_rect(pc: bool, view: Vector2) -> Rect2:
	var dice := encounter.fighter_dice if pc else encounter.boar_dice
	if not dice.visible:
		return Rect2()
	var actor := encounter._player if pc else encounter._animal
	var other := encounter._animal if pc else encounter._player
	var feet := actor.get_global_transform_with_canvas().origin
	var height := 36 if pc and not encounter.sneaking else 31
	var top := Initiative.bottom(encounter.hud_frame()) if encounter.active else 72.0
	var box := dice.bounds(feet, height, view, top)
	# At the top row, or with the two actors in a column, there may be
	# another head or the status bar directly above the roller.
	var other_feet := other.get_global_transform_with_canvas().origin
	# Check the entire arc, independent of the current frame.
	var overhead := feet.y - other_feet.y
	var crowded := overhead > 0 and overhead < height + dice.CELL + dice.RISE + 2
	var same_column := absf(other_feet.x - box.get_center().x) < box.size.x / 2 + 12
	if top + dice.CELL > feet.y - height + 3 or (crowded and same_column):
		var offset := box.size.x + 17
		var left := feet.x < other_feet.x if not is_equal_approx(feet.x, other_feet.x) else pc
		if feet.x + offset > view.x - 2:
			left = true
		elif feet.x - offset < 2:
			left = false
		box.position.x = roundf(feet.x - offset if left else feet.x + 17)
	return box


func draw_rolls() -> void:
	if not encounter.fighter_dice.visible and not encounter.boar_dice.visible and encounter.float_age >= 0.92:
		return
	var view := hud.get_viewport_rect().size
	var fighter := _dice_rect(true, view)
	var boar := _dice_rect(false, view)
	if fighter.has_area():
		encounter.fighter_dice.draw(hud, fighter)
	if boar.has_area():
		encounter.boar_dice.draw(hud, boar)
	if encounter.active and encounter.float_age < 0.92:
		var k := encounter.float_age / 0.92
		var pos := encounter.get_global_transform_with_canvas() * encounter.float_origin
		pos.y = maxf(Initiative.bottom(encounter.hud_frame()) + 6, pos.y - 37 - 20 * k)
		for box in [fighter, boar]:
			if box.has_area() and box.grow_individual(14, 7, 14, 7).has_point(pos):
				pos.x = box.position.x - 14 if pos.x < box.get_center().x else box.end.x + 14
		pos.x = clampf(pos.x, 20, view.x - 20)
		var tint := Color(encounter.float_color, 1.0 - smoothstep(0.55, 1.0, k))
		hud._text(pos - Vector2(8, 6), encounter.float_text, tint, Color(hud.INK, tint.a))
