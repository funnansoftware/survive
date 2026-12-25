extends RefCounted
## Pack recipes, site selection and resting use the pack's pixel grid and palette.
const Regions := preload("res://world/regions.gd")
const Camp := preload("res://world/camp.gd")
const Fire := Camp.Campfire
const Pack := Camp.Pack
const DICE := preload("res://world/roll_display.gd")
const Fighter := preload("res://rules/fighter.gd")
const DIM := Color("a5a59a")
const TimeHUD := preload("res://world/time_hud.gd")
const CRAFTS := [Pack.Item.AXE, -1, Pack.Item.CLOAK]

var hud: Node2D
var camp: Camp
var craft_index := 0
var product: int:
	get: return CRAFTS[craft_index]
var fire_recipe: bool:
	get: return product == -1
var cooking := false
var at_bed := false
var meal := Pack.Item.ROAST
var _cooked := false
var _preview: Fire
var _reason := ""
var _focus := 0
var _spend := false


func _init(pack: Node2D, camps: Camp) -> void:
	hud = pack
	camp = camps


func recipe_tab(fire: bool) -> Rect2:
	return Rect2(hud._panel().position + Vector2(78 if fire else 15, 42), Vector2(60, 42))


func cloak_tab() -> Rect2:
	return Rect2(hud._panel().position + Vector2(141, 42), Vector2(60, 42))


func _craft_tabs() -> Array[Rect2]:
	return [recipe_tab(false), recipe_tab(true), cloak_tab()]


func tap_recipe(point: Vector2) -> void:
	var tabs := _craft_tabs()
	for i in tabs.size():
		if tabs[i].grow(1).has_point(point):
			craft_index = i
			hud.queue_redraw()
			return


func draw_recipes(p: Vector2) -> void:
	var tabs := _craft_tabs()
	for i in tabs.size():
		var tab := tabs[i]
		var item: int = CRAFTS[i]
		var active := i == craft_index
		hud._box(tab, hud.Frame.SELECTED if active else hud.Frame.POCKET)
		var center := tab.get_center() - Vector2(0, 7)
		if item < 0:
			Fire.draw_icon(hud, Rect2(center - Vector2(8, 8), Vector2(16, 16)))
		else:
			hud._image(item, center, true)
		var title: String = "Campfire" if item < 0 else Pack.NAMES[item]
		hud._center(Rect2(tab.position + Vector2(0, 25), Vector2(60, 11)), title,
			hud._colors.accent if active else hud.PAPER)
	var pack = hud._field.pack
	var note: String = "Cook meals or rest by the fire." if fire_recipe else Pack.NOTES[product]
	_center_line(p, 89, note, hud._colors.body)
	var recipe: Dictionary = Pack.CAMP_RECIPE if fire_recipe else Pack.RECIPES[product]
	var x := 48 if fire_recipe else 15
	for item in recipe:
		var have: int = pack.count(item)
		var need: int = recipe[item]
		var card := Rect2(p + Vector2(x, 104), Vector2(54, 58))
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


func _fire_rect(point: Vector2) -> Rect2:
	if camp.nearest == Regions.HEARTH:
		return Rect2(point - Vector2(30, 86), Vector2(60, 90))
	return Rect2(point - Vector2(18, 29), Vector2(36, 36))


func _prompt() -> Rect2:
	var point: Vector2 = (_canvas() * camp.nearest).round()
	var width := 44 if hud._device == hud.Device.TOUCH else 56
	var view: Rect2 = hud.get_viewport_rect().grow(-2)
	var feet: Vector2 = _canvas() * hud.encounter._player.position
	# Leave the column above the player clear for floating loot, even
	# before it appears, so the tap target stays put during a harvest.
	var avoid := [Rect2(feet - Vector2(18, 90), Vector2(36, 94)), hud._portrait().grow_individual(0, 0, 0, 22),
		hud._bag_button(), hud._sneak_rect(), hud._settings_button(), hud._clock_rect().grow(8)]
	if hud._goal_visible():
		avoid.append(hud._goal_rect())
	if camp.nearest == Regions.HEARTH:
		avoid.append(_fire_rect(point))
	# Prefer an overhead label, but never cover the traveller's face when
	# approaching from the north. Reuse exactly this rectangle for taps.
	var x := clampf(point.x - width / 2, 2, view.end.x - width)
	var box := Rect2(x, point.y - 54, width, 20)
	var side := feet.x - 18 - width if point.x <= feet.x else feet.x + 18
	for at: Vector2 in [box.position, Vector2(side, point.y - 54), Vector2(x, point.y + 11),
			point + Vector2(21, -22), point - Vector2(width + 21, 22),
			point + Vector2(32, -55), point - Vector2(width + 32, 55)]:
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
	hud._center(prompt, label + "Camp", hud._colors.accent)


func tap_fire(point: Vector2) -> bool:
	if not camp.nearest.is_finite() or hud._field.busy:
		return false
	var screen := _canvas() * camp.nearest
	if _prompt().grow(2).has_point(point) or _fire_rect(screen).has_point(point):
		open_rest()
		return true
	return false


func open_rest(bed := false) -> void:
	var error := camp.rest_error(bed)
	if error:
		hud.encounter._notify(error)
		return
	_focus = 0
	at_bed = bed
	cooking = false
	_choose_meal(Pack.Item.ROAST)
	_spend = _can_spend()
	hud.toggle(hud.Menu.REST)


func _can_spend() -> bool:
	var rules = hud.encounter.rules
	return rules.hp < Fighter.MAX_HP and rules.hit_dice > 0


func camp_tab(cook: bool) -> Rect2:
	return hud._pack_tab(cook)


func rest_button(index: int) -> Rect2:
	return Rect2(hud._panel().position + Vector2(15, [91, 132, 164][index]),
		Vector2(186, 29 if index == 1 else 38))


func meal_button(item: int) -> Rect2:
	return Rect2(hud._panel().position + Vector2(15, 111 if item == Pack.Item.STEW else 62),
		Vector2(186, 45))


func cook_button() -> Rect2:
	return hud._craft_button()


func _choose_meal(item: int) -> void:
	meal = item
	_cooked = false


func choose_rest(event: InputEvent, key: Key, pad: JoyButton, tapped: bool) -> void:
	if key in [KEY_ESCAPE, KEY_I, KEY_TAB] or pad in [JOY_BUTTON_B, JOY_BUTTON_Y] \
			or (tapped and hud._dismiss_at(event.position)):
		hud.toggle()
		return
	var change := key in [KEY_R, KEY_A, KEY_LEFT, KEY_D, KEY_RIGHT] or pad in [
		JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]
	var vertical := key in [KEY_W, KEY_UP, KEY_S, KEY_DOWN] or pad in [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_DOWN]
	var confirm := key in [KEY_ENTER, KEY_SPACE, KEY_E] or pad == JOY_BUTTON_A
	if not at_bed and (change or (tapped and camp_tab(not cooking).grow(2).has_point(event.position))):
		cooking = not cooking
		_cooked = false
	elif cooking:
		if confirm or (tapped and cook_button().has_point(event.position)):
			_cooked = camp.cook(meal)
		elif vertical:
			_choose_meal(Pack.Item.STEW if meal == Pack.Item.ROAST else Pack.Item.ROAST)
		elif tapped:
			for item in Pack.COOKING:
				if meal_button(item).has_point(event.position):
					_choose_meal(item)
	elif tapped:
		for i in 3:
			if rest_button(i).has_point(event.position):
				_focus = i
				_confirm()
				break
	elif vertical:
		var up := key in [KEY_W, KEY_UP] or pad == JOY_BUTTON_DPAD_UP
		_focus = posmod(_focus + (-1 if up else 1), 3)
	elif confirm:
		_confirm()
	hud.queue_redraw()


func _confirm() -> void:
	if _focus == 1:
		if _can_spend():
			_spend = not _spend
	elif camp.rest(_focus == 2, _spend and _focus == 0, at_bed):
		hud.toggle()


func _center_line(p: Vector2, y: int, value: String, color: Color) -> void:
	var width: float = hud.FONT.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	hud._panel_text(p + Vector2(floorf((hud.PANEL.x - width) / 2), y), value, color)


func _draw_cooking(p: Vector2) -> void:
	var pack = hud._field.pack
	var colors: Dictionary = hud._colors
	hud._food_meter(p + Vector2(15, 41))
	for item: int in Pack.COOKING:
		var rect := meal_button(item)
		var r := rect.position
		var active := item == meal
		hud._box(rect, hud.Frame.SELECTED if active else hud.Frame.POCKET)
		hud._image(item, r + Vector2(20, 22))
		hud._text(r + Vector2(38, 10), Pack.NAMES[item], colors.accent if active else hud.PAPER)
		hud._text(r + Vector2(38, 25), "+%dh food" % Pack.FOOD[item])
		hud.draw_rect(Rect2(r + Vector2(92, 8), Vector2(1, 29)), colors.line)
		var recipe: Dictionary = Pack.COOKING[item]
		var x := 120 if recipe.size() == 1 else 101
		for ingredient: int in recipe:
			var have: int = pack.count(ingredient)
			var need: int = recipe[ingredient]
			hud._image(ingredient, r + Vector2(x + 8, 22), true)
			hud._text(r + Vector2(x + 17, 17), "%d/%d" % [have, need], hud.PAPER if have >= need else Color("ff9986"))
			x += 40
	var hint := "Eat cooked meals from your pack."
	var ready := camp.can_cook(meal)
	if _cooked:
		hint = "%s in pack  •  %d" % [Pack.NAMES[meal], pack.count(meal)]
	elif not pack.count(Pack.Item.MEAT):
		hint = "Gather raw meat after a hunt."
	elif meal == Pack.Item.STEW and not pack.count(Pack.Item.MUSHROOM):
		hint = "Gather a mushroom for stew."
	elif not ready:
		hint = "Free a slot in your pack."
	_center_line(p, 168, hint, colors.ready if _cooked else colors.muted)
	var title := "Cook " + String(Pack.NAMES[meal]).to_lower()
	hud._box(cook_button(), hud.Frame.SELECTED if ready else hud.Frame.POCKET)
	hud._center(cook_button(), (hud._hint("E  ", "A  ") if ready else "") + title, colors.accent if ready else DIM)


func _draw_tabs() -> void:
	var colors: Dictionary = hud._colors
	for cook: bool in [false, true]:
		var tab := camp_tab(cook)
		var active := cooking == cook
		hud._box(tab, hud.Frame.SELECTED if active else hud.Frame.BUTTON)
		if cook:
			hud._image(Pack.Item.STEW, tab.position + Vector2(15, 14), true)
		else:
			Fire.draw_icon(hud, Rect2(tab.position + Vector2(7, 6), Vector2(16, 16)))
		var label := "Cook" if cook else "Rest"
		if not active:
			label = hud._hint("R  ", "RB  ") + label
		hud._center(tab.grow_individual(-18, 0, 0, 0), label, colors.accent if active else hud.PAPER)


func draw_rest(p: Vector2) -> void:
	var rules = hud.encounter.rules
	var colors: Dictionary = hud._colors
	if at_bed:
		hud._panel_text(p + Vector2(16, 14), "Homestead   •   Rest", colors.heading)
	else:
		_draw_tabs()
	if cooking:
		_draw_cooking(p)
		return
	var hour: float = hud.encounter.get_parent().daylight.hour
	hud._fighter_icon(0, p + Vector2(28, 54))
	hud._panel_text(p + Vector2(45, 41), "HP  %d/%d" % [rules.hp, Fighter.MAX_HP], colors.body)
	hud._panel_text(p + Vector2(45, 56), "Second Wind  %d/%d" % [rules.winds, Fighter.MAX_WINDS], colors.body)
	var die := Rect2(0, DICE.ROW[Fighter.HIT_DIE] * DICE.CELL, DICE.CELL, DICE.CELL)
	hud.draw_texture_rect_region(DICE.SHEET, Rect2(p + Vector2(132, 40), die.size), die)
	hud._panel_text(p + Vector2(160, 41), "Hit Die", colors.heading)
	hud._panel_text(p + Vector2(160, 56), "%d/%d" % [rules.hit_dice, Fighter.LEVEL], colors.body)
	hud._food_meter(p + Vector2(15, 70), true)
	var note := "Enough food for a Long Rest."
	if rules.food_hours <= Fighter.LONG_REST_HOURS:
		note = "Eat first to avoid exhaustion."
	elif rules.exhaustion > 0:
		note = "A Long Rest eases exhaustion."
	_center_line(p, 211, note, colors.muted)
	for i in 3:
		var r := rest_button(i)
		var active: bool = hud._device != hud.Device.TOUCH and _focus == i
		var enabled: bool = i == 0 or (i == 1 and _can_spend()) or (i == 2 and rules.hours_until_long_rest <= 0)
		hud._box(r, hud.Frame.SELECTED if active else (hud.Frame.BUTTON if enabled and i != 1 else hud.Frame.POCKET))
		if i == 1:
			var spot := Rect2(r.position + Vector2(11, 6), Vector2(16, 16))
			hud._box(spot, hud.Frame.POCKET)
			if _spend:
				hud._checkmark(spot.position + Vector2(4, 10))
			var label := "Spend Hit Die   •   1d10 + 2 HP"
			if not _can_spend():
				label = "Health full" if rules.hp == Fighter.MAX_HP else "No Hit Die left"
			hud._text(r.position + Vector2(34, 9), label, hud.PAPER if enabled else DIM)
			continue
		var hours := Fighter.SHORT_REST_HOURS if i == 0 else Fighter.LONG_REST_HOURS
		var wake := hour + hours
		TimeHUD.symbol(hud, r.position + Vector2(12, 11), wake, Color.WHITE if enabled else DIM)
		var name := "Short Rest" if i == 0 else "Long Rest"
		hud._text(r.position + Vector2(35, 7), "%s  •  %dh" % [name, hours], colors.accent if enabled else DIM)
		if enabled:
			hud._text(r.position + Vector2(121, 7), "Wake " + TimeHUD.time_text(wake))
		var info := "Recover 1 Second Wind" if i == 0 else "Restore HP, Hit Die and Wind"
		if not enabled:
			var minutes := ceili(rules.hours_until_long_rest * 60.0)
			info = "Ready in %dh %02dm" % [minutes / 60, minutes % 60]
		hud._text(r.position + Vector2(35, 21), info, hud.PAPER if enabled else DIM)
