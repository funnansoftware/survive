extends RefCounted
## The field remains visible while the player inspects each repair.
const Home := preload("res://world/homestead.gd")
const Pack := Home.Pack
const Map := preload("res://world/trail_map.gd")
const LABELS := ["", "Build", "Chest", "Rest"]

var hud: Node2D
var home: Home
var right := false


func _init(panel: Node2D, cottage: Home) -> void:
	hud = panel
	home = cottage


func _screen(point: Vector2) -> Vector2:
	return (hud._field.get_global_transform_with_canvas() * point).round()


func _available() -> bool:
	return not hud.open and not hud._field.busy and not hud.encounter.active and hud.campsite.camp.resting <= 0


func focused() -> bool:
	var action := home.action()
	if not _available() or action == Home.Action.NONE:
		return false
	var feet: Vector2 = hud.encounter._player.position
	var distance := feet.distance_to(home.anchor(action))
	if hud._field.target and feet.distance_to(hud._field.target.sprite.position) <= distance:
		return false
	return feet.distance_to(hud.campsite.camp.nearest) > distance


func interact() -> void:
	if not _available():
		return
	match home.action():
		Home.Action.BUILD:
			right = home.chest_right
			hud.toggle(hud.Menu.HOME)
			home.preview(true, right)
		Home.Action.STORE:
			hud.storage.begin()
		Home.Action.REST:
			hud.campsite.open_rest(true)


func prompt() -> Rect2:
	var feet := _screen(hud.encounter._player.position)
	var at := _screen(home.anchor(home.action()))
	var size := Vector2(64, 25)
	var view := hud.get_viewport_rect().size
	var x := clampf(at.x - size.x / 2, 3, view.x - size.x - 3)
	return Rect2(Vector2(x, minf(view.y - 28, maxf(feet.y + 12, at.y + 24))), size)


func tap(point: Vector2) -> bool:
	if not _available() or home.action() == Home.Action.NONE:
		return false
	var anchor := _screen(home.anchor(home.action()))
	if not prompt().grow(2).has_point(point) and not Rect2(anchor - Vector2(17, 22), Vector2(34, 40)).has_point(point):
		return false
	interact()
	return true


func draw_prompt() -> void:
	if not _available():
		return
	var verb := home.action()
	if verb == Home.Action.NONE:
		return
	var rect := prompt()
	var key: String = hud._hint("E  ", "A  ") if focused() else ""
	hud._box(rect, hud.Frame.BUTTON)
	hud._center(rect, key + LABELS[verb], hud._colors.accent)


func draw_goal() -> void:
	var r: Rect2 = hud._goal_rect()
	hud._box(r)
	hud._vines(r, hud.GOAL_VINES)
	Map._stamp(hud, "house", r.position + Vector2(14, 13))
	hud._panel_text(r.position + Vector2(25, 7), "Homestead", hud._colors.heading)
	var nearby := Home.SITE.grow(95).has_point(hud.encounter._player.position)
	var text: String = Home.WORK[home.stage].title if nearby else "Rainfield  •  North"
	hud._panel_text(r.position + Vector2(10, 21), text, hud._colors.body)


func _origin() -> Vector2:
	var view := hud.get_viewport_rect().size
	return Vector2(floorf(view.x / 2) - 120, view.y - 94)


func button(confirm: bool) -> Rect2:
	var swap := home.stage == Home.Stage.ROOF
	var width := 77 if swap else 118
	return Rect2(_origin() + Vector2(240 - width if confirm else 0, 53), Vector2(width, 35))


func swap_button() -> Rect2:
	return Rect2(_origin() + Vector2(81, 53), Vector2(78, 35))


func handle(event: InputEvent, key: Key, pad: JoyButton, tapped: bool) -> void:
	if key in [KEY_ESCAPE, KEY_I, KEY_TAB] or pad in [JOY_BUTTON_B, JOY_BUTTON_Y] \
			or (tapped and button(false).has_point(event.position)):
		hud.toggle()
		return
	if home.stage == Home.Stage.ROOF:
		if key in [KEY_R, KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT] or pad in [JOY_BUTTON_X,
				JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT] or (tapped and swap_button().has_point(event.position)):
			right = not right
			home.preview(true, right)
			hud.queue_redraw()
			return
	if key in [KEY_E, KEY_ENTER, KEY_SPACE] or pad == JOY_BUTTON_A \
			or (tapped and button(true).has_point(event.position)):
		var name: String = Home.WORK[home.stage].title
		if home.build(right):
			hud.toggle()
			var message := name + " complete"
			if home.complete:
				message = "Homestead restored"
			elif home.stage == Home.Stage.ROOF:
				message = "Roof complete. Step inside for shelter."
			hud.encounter._notify(message, Color("baff9a"))


func draw() -> void:
	var p := _origin()
	var task: Dictionary = Home.WORK[home.stage]
	var error := home.build_error(right)
	var colors: Dictionary = hud._colors
	var box := Rect2(p, Vector2(240, 50))
	hud._box(box)
	hud._vines(Rect2(p, Vector2(16, 26)), hud.LEFT_VINES)
	hud._vines(Rect2(box.end - Vector2(16, 26), Vector2(16, 26)), hud.RIGHT_VINES)
	hud._panel_text(p + Vector2(13, 9), task.title, colors.heading)
	for i in Home.WORK.size():
		var tint: Color = colors.ready if i < home.stage else (colors.heading if i == home.stage else colors.line)
		hud.draw_rect(Rect2(p + Vector2(14 + 13 * i, 22), Vector2(10, 2)), tint)
	var x := 109 if task.cost.size() == 2 else 169
	for item: int in task.cost:
		var have: int = hud._field.pack.count(item)
		var need: int = task.cost[item]
		hud._image(item, p + Vector2(x, 15), true)
		hud._panel_text(p + Vector2(x + 10, 10), "%d/%d" % [have, need], colors.ready if have >= need else colors.heading)
		x += 60
	var note: String = task.hint
	if error:
		var missing := PackedStringArray()
		for item: int in task.cost:
			var need: int = task.cost[item] - hud._field.pack.count(item)
			if need > 0:
				var plural := "s" if need > 1 and item != Pack.Item.TIMBER else ""
				missing.append("%d %s%s" % [need, Pack.NAMES[item].to_lower(), plural])
		note = "Need " + " and ".join(missing) if not missing.is_empty() else error
	hud._panel_text(p + Vector2(13, 31), note, colors.body)
	hud._box(button(false), hud.Frame.BUTTON)
	hud._center(button(false), hud._hint("Esc  ", "B  ") + "Cancel")
	if home.stage == Home.Stage.ROOF:
		hud._box(swap_button(), hud.Frame.BUTTON)
		hud._center(swap_button(), hud._hint("R  ", "X  ") + "Swap")
	var verb := "Place" if home.stage >= Home.Stage.ROOF else "Build"
	hud._box(button(true), hud.Frame.POCKET if error else hud.Frame.SELECTED)
	hud._center(button(true), verb if error else hud._hint("E  ", "A  ") + verb,
		Color("a5a59a") if error else colors.accent)
