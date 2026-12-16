extends RefCounted
## Pack recipes, site selection and resting use the pack's pixel grid and palette.
const Camp := preload("res://world/camp.gd")
const Fire := Camp.Campfire
const Pack := Camp.Pack
const DICE := preload("res://world/roll_display.gd")
const Fighter := preload("res://rules/fighter.gd")
const DIM := Color("a5a59a")
const SUN := [
	".......o.......",
	"...o...y...o...",
	"....y.....y....",
	"......ooo......",
	".o..ooyyyoo..o.",
	"..y.oywwwyo.y..",
	"...oywwwywyo...",
	"oy.oywwyyyyo.yo",
	"...oywyyyoyo...",
	"..y.oyyyooo.y..",
	".o..ooyoooo..o.",
	"......ooo......",
	"....y.....y....",
	"...o...y...o...",
	".......o.......",
]
const MOON := [
	".....pp........",
	"...pwwb....w...",
	"..pwwb....pwp..",
	".pwwwb.....w...",
	".pwwpb.........",
	"pwwwpb.........",
	"pwwwppb.......p",
	"pwwwwppb.....pw",
	"pwwwwwppbbbbbwp",
	".pwwwwwwppwwwp.",
	".ppwwwwwwwwwpb.",
	"..bppwwwwwppb..",
	"...bbpppppbb...",
	".....bbbbb.....",
]
var hud: Node2D
var camp: Camp
var fire_recipe := false
var _preview: Fire
var _reason := ""
var _focus := 0
var _spend := false


func _init(pack: Node2D, camps: Camp) -> void:
	hud = pack
	camp = camps


func recipe_tab(fire: bool) -> Rect2:
	return Rect2(hud._panel().position + Vector2(111 if fire else 15, 43), Vector2(90, 31))


func draw_recipes(p: Vector2) -> void:
	for fire: bool in [false, true]:
		var tab := recipe_tab(fire)
		var active := fire == fire_recipe
		hud._box(tab, hud.Frame.SELECTED if active else hud.Frame.POCKET)
		if fire:
			Fire.draw_icon(hud, Rect2(tab.position + Vector2(7, 7), Vector2(16, 16)))
		else:
			hud._image(Pack.Item.AXE, tab.position + Vector2(15, 15), true)
		hud._center(tab.grow_individual(-18, 0, 0, 0), "Campfire" if fire else "Stone axe",
			hud._colors.accent if active else hud.PAPER)
	var pack = hud._field.pack
	var note: String = "Set up camp to rest and recover." if fire_recipe else Pack.NOTES[Pack.Item.AXE]
	var width: float = hud.FONT.get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	hud._panel_text(p + Vector2(floorf((hud.PANEL.x - width) / 2), 81), note, hud._colors.body)
	var recipe: Dictionary = Pack.CAMP_RECIPE if fire_recipe else Pack.AXE_RECIPE
	var x := 48 if fire_recipe else 15
	for item in recipe:
		var have: int = pack.count(item)
		var need: int = recipe[item]
		var card := Rect2(p + Vector2(x, 101), Vector2(54, 60))
		hud._box(card, hud.Frame.POCKET)
		hud._center(Rect2(card.position + Vector2(0, 6), Vector2(54, 11)), Pack.NAMES[item])
		hud._image(item, card.get_center())
		var counts := "%d/%d" % [have, need]
		hud._center(Rect2(card.position + Vector2(0, 43), Vector2(54, 11)), counts,
			hud._colors.accent if have >= need else hud.PAPER)
		if have >= need:
			hud._checkmark(card.end - Vector2(13, 9))
		x += 66


func begin() -> void:
	if not hud._field.pack.has_materials(Pack.CAMP_RECIPE):
		return
	hud._menu = hud.Menu.PLACE
	_preview = Fire.new()
	_preview.preview = true
	_preview.z_index = 3
	hud._field.add_child(_preview)
	_aim(camp.suggested_site())


func finish() -> void:
	if _preview:
		_preview.hide()
		_preview.queue_free()
		_preview = null


func _aim(point: Vector2) -> void:
	var feet: Vector2 = hud.encounter._player.position
	var proposed := feet + (point - feet).limit_length(Camp.BUILD_RANGE - 0.75)
	_preview.position = proposed.round()
	_reason = camp.site_error(_preview.position)
	_preview.self_modulate = Color("ffffffcf") if _reason.is_empty() else Color("ff6d60bb")
	hud.queue_redraw()


func _canvas() -> Transform2D:
	return hud._field.get_global_transform_with_canvas()


func site_button(build: bool) -> Rect2:
	var size := hud.get_viewport_rect().size
	var bottom := size.y - 43.0
	if (_canvas() * hud.encounter._player.position).y > size.y - 108:
		bottom = 8.0
	return Rect2(floorf(size.x / 2) + (3 if build else -106), bottom, 103, 35)


func placement(event: InputEvent, key: Key, pad: JoyButton, tapped: bool) -> void:
	if key in [KEY_ESCAPE, KEY_I, KEY_TAB] or pad in [JOY_BUTTON_B, JOY_BUTTON_Y] \
			or (tapped and site_button(false).has_point(event.position)):
		hud.toggle()
		return
	if key in [KEY_E, KEY_ENTER, KEY_SPACE] or pad == JOY_BUTTON_A \
			or (tapped and site_button(true).has_point(event.position)):
		if camp.build(_preview.position):
			hud.toggle()
			camp.update_nearest()
			hud.encounter._notify("Campfire lit")
		return
	if tapped or event is InputEventScreenDrag or (event is InputEventMouseMotion \
			and event.button_mask & MOUSE_BUTTON_MASK_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION):
		_aim(_canvas().affine_inverse() * event.position)
	elif key in [KEY_W, KEY_UP] or pad == JOY_BUTTON_DPAD_UP:
		_aim(_preview.position + Vector2.UP * 8)
	elif key in [KEY_A, KEY_LEFT] or pad == JOY_BUTTON_DPAD_LEFT:
		_aim(_preview.position + Vector2.LEFT * 8)
	elif key in [KEY_D, KEY_RIGHT] or pad == JOY_BUTTON_DPAD_RIGHT:
		_aim(_preview.position + Vector2.RIGHT * 8)
	elif key in [KEY_S, KEY_DOWN] or pad == JOY_BUTTON_DPAD_DOWN:
		_aim(_preview.position + Vector2.DOWN * 8)


func draw_placement() -> void:
	var point: Vector2 = (_canvas() * _preview.position).round()
	var valid := _reason.is_empty()
	var color := Color("c2ff94") if valid else Color("ff9181")
	for x in [-1, 1]:
		for y in [-1, 1]:
			var corner := point + Vector2(x * 19, y * 10 - 2)
			for size in [Vector2(-7 * x, -y), Vector2(-x, -5 * y)]:
				var rect := Rect2(corner, size).abs()
				hud.draw_rect(rect.grow(1), hud.INK)
				hud.draw_rect(rect, color)
	var cancel := site_button(false)
	var build := site_button(true)
	var label := "Tap to position the fire" if valid else _reason
	if valid and hud._device != hud.Device.TOUCH:
		label = hud._hint("Click or use arrows to move", "Move with the D-pad")
	var strip := Rect2(cancel.position + Vector2(0, -23 if cancel.position.y > 10 else 36), Vector2(212, 22))
	hud._box(strip, hud.Frame.POCKET)
	hud._center(strip, label, color)
	hud._box(cancel, hud.Frame.BUTTON)
	hud._center(cancel, hud._hint("Esc  ", "B  ") + "Cancel")
	hud._box(build, hud.Frame.SELECTED if valid else hud.Frame.POCKET)
	Fire.draw_icon(hud, Rect2(build.position + Vector2(11, 9), Vector2(16, 16)))
	hud._center(build.grow_individual(-18, 0, 0, 0), hud._hint("E  ", "A  ") + "Build",
		hud._colors.accent if valid else DIM)


func focused() -> bool:
	if not camp.nearest.is_finite() or hud._field.busy:
		return false
	var target = hud._field.target
	if not target:
		return true
	var feet: Vector2 = hud.encounter._player.position
	return feet.distance_to(camp.nearest) < feet.distance_to(target.sprite.position)


func _prompt() -> Rect2:
	var point: Vector2 = (_canvas() * camp.nearest).round()
	var width := 44 if hud._device == hud.Device.TOUCH else 56
	var view: Rect2 = hud.get_viewport_rect().grow(-2)
	var feet: Vector2 = _canvas() * hud.encounter._player.position
	var avoid := [Rect2(feet - Vector2(18, 36), Vector2(36, 40)), hud._portrait(),
		hud._bag_button(), hud._sneak_rect(), hud._settings_button()]
	if not hud._field.repaired:
		avoid.append(hud._goal_rect())
	# Prefer an overhead label, but never cover the traveller's face when
	# approaching from the north. Reuse exactly this rectangle for taps.
	var x := clampf(point.x - width / 2, 2, view.end.x - width)
	var box := Rect2(x, point.y - 54, width, 20)
	for at: Vector2 in [box.position, Vector2(x, point.y + 11),
			point + Vector2(21, -22), point - Vector2(width + 21, 22)]:
		box.position = at
		if not view.encloses(box):
			continue
		var clear := true
		for other: Rect2 in avoid:
			if box.intersects(other):
				clear = false
				break
		if clear:
			return box
	box.position = Vector2(x, maxf(2, minf(feet.y - 60, point.y - 54)))
	return box



func draw_prompt() -> void:
	if not camp.nearest.is_finite() or hud._field.busy or camp.resting > 0.0:
		return
	var prompt := _prompt()
	var label: String = hud._hint("E  ", "A  ") if focused() else ""
	hud._box(prompt, hud.Frame.BUTTON)
	hud._center(prompt, label + "Rest", hud._colors.accent)


func tap_fire(point: Vector2) -> bool:
	if not camp.nearest.is_finite() or hud._field.busy:
		return false
	var screen := _canvas() * camp.nearest
	if _prompt().grow(2).has_point(point) or Rect2(screen - Vector2(18, 29), Vector2(36, 36)).has_point(point):
		open_rest()
		return true
	return false


func open_rest() -> void:
	var error := camp.rest_error()
	if error:
		hud.encounter._notify(error)
		return
	_focus = 0
	_spend = _can_spend()
	hud.toggle(hud.Menu.REST)


func _can_spend() -> bool:
	var rules = hud.encounter.rules
	return rules.hp < Fighter.MAX_HP and rules.hit_dice > 0


func rest_button(index: int) -> Rect2:
	return Rect2(hud._panel().position + Vector2(15, [86, 133, 176][index]),
		Vector2(186, 34 if index == 1 else 44))


func choose_rest(event: InputEvent, key: Key, pad: JoyButton, tapped: bool) -> void:
	if key in [KEY_ESCAPE, KEY_I, KEY_TAB] or pad in [JOY_BUTTON_B, JOY_BUTTON_Y] \
			or (tapped and hud._dismiss_at(event.position)):
		hud.toggle()
		return
	if tapped:
		for i in 3:
			if rest_button(i).has_point(event.position):
				_focus = i
				_confirm()
				break
	elif key in [KEY_W, KEY_UP, KEY_S, KEY_DOWN] or pad in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]:
		var up := key in [KEY_W, KEY_UP] or pad == JOY_BUTTON_DPAD_UP
		_focus = posmod(_focus + (-1 if up else 1), 3)
	elif key in [KEY_ENTER, KEY_SPACE, KEY_E] or pad == JOY_BUTTON_A:
		_confirm()
	hud.queue_redraw()


func _confirm() -> void:
	if _focus == 1:
		if _can_spend():
			_spend = not _spend
	elif camp.rest(_focus == 2, _spend and _focus == 0):
		hud.toggle()


func _symbol(origin: Vector2, moon: bool, enabled: bool) -> void:
	var rows := MOON if moon else SUN
	var colors := {p=Color("adbef7"), w=Color("fffadd"), b=Color("6170b6"), o=Color("f98b33"), y=Color("ffd54c")}
	for y in rows.size():
		for x in rows[y].length():
			var pixel: String = rows[y][x]
			if pixel != ".":
				hud.draw_rect(Rect2(origin + Vector2(x, y), Vector2.ONE), colors[pixel] if enabled else DIM)


func draw_rest(p: Vector2) -> void:
	var rules = hud.encounter.rules
	var colors: Dictionary = hud._colors
	Fire.draw_icon(hud, Rect2(p + Vector2(15, 12), Vector2(16, 16)))
	hud._panel_text(p + Vector2(38, 14), "Rest by the fire", colors.heading)
	for y in [35, 78]:
		hud.draw_rect(Rect2(p + Vector2(15, y), Vector2(186, 1)), colors.line)
	hud._fighter_icon(0, p + Vector2(28, 57))
	hud._panel_text(p + Vector2(45, 43), "HP  %d/%d" % [rules.hp, Fighter.MAX_HP], colors.body)
	hud._panel_text(p + Vector2(45, 60), "Second Wind  %d/%d" % [rules.winds, Fighter.MAX_WINDS], colors.body)
	var die := Rect2(0, DICE.ROW[Fighter.HIT_DIE] * DICE.CELL, DICE.CELL, DICE.CELL)
	hud.draw_texture_rect_region(DICE.SHEET, Rect2(p + Vector2(132, 40), die.size), die)
	hud._panel_text(p + Vector2(160, 43), "Hit Die", colors.heading)
	hud._panel_text(p + Vector2(160, 60), "%d/%d" % [rules.hit_dice, Fighter.LEVEL], colors.body)
	for i in 3:
		var r := rest_button(i)
		var active: bool = hud._device != hud.Device.TOUCH and _focus == i
		var enabled: bool = i == 0 or (i == 1 and _can_spend()) or (i == 2 and rules.hours_until_long_rest <= 0)
		hud._box(r, hud.Frame.SELECTED if active else (hud.Frame.BUTTON if enabled and i != 1 else hud.Frame.POCKET))
		if i == 1:
			var spot := Rect2(r.position + Vector2(11, 9), Vector2(16, 16))
			hud._box(spot, hud.Frame.POCKET)
			if _spend:
				hud._checkmark(spot.position + Vector2(4, 10))
			var label := "Spend Hit Die   •   1d10 + 2 HP"
			if not _can_spend():
				label = "Health full" if rules.hp == Fighter.MAX_HP else "No Hit Die left"
			hud._text(r.position + Vector2(34, 12), label, hud.PAPER if enabled else DIM)
			continue
		_symbol(r.position + Vector2(12, 14), i == 2, enabled)
		var name := "Short Rest" if i == 0 else "Long Rest"
		var time := "1 hour" if i == 0 else "8 hours"
		hud._text(r.position + Vector2(35, 9), name, colors.accent if enabled else DIM)
		hud._text(r.position + Vector2(131, 9), time, hud.PAPER if enabled else DIM)
		var info := "Recover 1 Second Wind" if i == 0 else "Restore HP, Hit Die and Wind"
		if not enabled:
			var minutes := ceili(rules.hours_until_long_rest * 60.0)
			info = "Ready in %dh %02dm" % [minutes / 60, minutes % 60]
		hud._text(r.position + Vector2(35, 24), info, hud.PAPER if enabled else DIM)
