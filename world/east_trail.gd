extends "res://world/regions.gd"
## The east road is always traversable. Repairing its washed-out span
## supplies a dry crossing and lets the Fighter signal that the way is safe.
const Pack := preload("res://world/inventory.gd")
const Gathering := preload("res://world/gathering.gd")
const Beacon := preload("res://world/fen_flame.gd")
const SIGN := preload("res://art/props/fen_sign.png")
const BRIDGE := preload("res://art/props/fen_bridge.png")
const DECK := Rect2(2400, 383, 256, 44)
const GAP := Rect2(2496, 383, 64, 44)
const RECIPE := {Pack.Item.TIMBER: 2}
enum Stage { BROKEN, REPAIRED, LIT }

var stage := Stage.BROKEN
var repaired: bool:
	get: return stage >= Stage.REPAIRED
var lit: bool:
	get: return stage == Stage.LIT

var _field: Node2D
var _bridge := Sprite2D.new()
var _beacon := Beacon.new()
var _region := 0
var _arrival := 0.0


func _init(field: Node2D) -> void:
	_field = field
	var scenery := field.get_node("Scenery")
	for point in [Vector2(1495, 268), Vector2(2285, 378)]:
		scenery._prop(SIGN, point, Vector2(7, 6))
		scenery.shadow(scenery, point, 14, 4)
	# Planks cover the reflections below them. The gap reveals the moving water.
	_bridge.texture = BRIDGE
	_bridge.vframes = 2
	_bridge.frame = 1
	_bridge.position = CROSSING
	scenery.add_child(_bridge)
	_beacon.position = HEARTH
	field.get_node("Actors").add_child(_beacon)
	scenery._block(_beacon, Vector2(48, 12), Vector2.ZERO)
	scenery.shadow(scenery, HEARTH, 35, 8)
	field.gathering.add_landmark(_bridge)
	field.gathering.add_landmark(_beacon)


func eastern() -> bool:
	return _field.player.position.x >= WOOD or _field.gathering.repaired


func advance(delta: float) -> void:
	var region := region_at(_field.player.position)
	if region != _region:
		_region = region
		_arrival = 2.6
	if _arrival > 0 and not _field.hud.open and not _field.encounter.active:
		_arrival = maxf(0, _arrival - delta)
		_field.hud.queue_redraw()
	# World-space prompts must track a moving camera even after releasing the stick.
	var target = _field.gathering.target
	if target and target.action == Gathering.Action.TRAIL:
		_field.hud.queue_redraw()


static func reserved(point: Vector2) -> bool:
	return DECK.grow(12).has_point(point) or HEARTH.distance_to(point) < 45


func on_deck(point: Vector2) -> bool:
	return DECK.has_point(point) and (repaired or not GAP.has_point(point))


func pace(point: Vector2) -> float:
	if point.x < FEN or on_deck(point):
		return 1.0
	if _field.rain.is_wet(point):
		return 0.5
	return 0.7 if _field.tracks.is_mud(point) else 1.0


func restore(value: int) -> void:
	stage = value
	_bridge.frame = 0 if repaired else 1
	_beacon.lit = lit
	if repaired:
		_field.gathering.clear_landmark(_bridge)
	if lit:
		_field.gathering.clear_landmark(_beacon)
		_field.daylight.refresh()


func within_reach(node: Node2D, feet: Vector2) -> bool:
	if node == _bridge:
		return GAP.grow(25).has_point(feet)
	return HEARTH.distance_to(feet) <= _field.camp.REACH


func ready(node: Node2D) -> bool:
	if not within_reach(node, _field.player.position):
		return false
	if node == _bridge:
		if not _field.gathering.pack.has_materials(RECIPE):
			_field.encounter._notify("Chop a tree for 2 timber")
			return false
		return not repaired
	if not repaired:
		_field.encounter._notify("Mend the crossing to the west")
	return repaired and not lit


func complete(node: Node2D) -> void:
	if not ready(node):
		return
	if node == _bridge:
		if not _field.gathering.pack.consume(RECIPE):
			return
		restore(Stage.REPAIRED)
		_field.get_node("Audio").repair()
		_field.encounter._notify("Crossing mended. Follow the road east.")
	else:
		restore(Stage.LIT)
		_field.get_node("Audio").cue("beacon")
		_field.camp.update_nearest(true)
		_field.encounter._notify("Beacon lit. Rest and cook here.")
	_field.save.request()
	_field.hud.queue_redraw()


func draw_goal(hud) -> void:
	if lit:
		return
	var box: Rect2 = hud._goal_rect()
	hud._box(box)
	hud._vines(box, hud.GOAL_VINES)
	var p := box.position
	if not repaired:
		var wood: int = _field.gathering.pack.count(Pack.Item.TIMBER)
		var color: Color = hud._colors.ready if wood >= 2 else hud._colors.heading
		hud._image(Gathering.HAMMER, p + Vector2(14, 12), true)
		hud._panel_text(p + Vector2(25, 7), "Mend crossing", color)
		hud._image(Pack.Item.TIMBER, p + Vector2(14, 26), true)
		hud._panel_text(p + Vector2(25, 21), "%d/2   Timber" % mini(2, wood), color)
	else:
		hud._panel_text(p + Vector2(11, 7), "Light the beacon", hud._colors.ready)
		hud._panel_text(p + Vector2(11, 21), "Lantern Fen", hud._colors.body)


func draw_overlay(hud) -> void:
	var view: Vector2 = hud.get_viewport_rect().size
	if _arrival > 0 and hud._seconds <= 0 and _field.encounter.notice_time <= 0:
		var title: String = REGIONS[_region]
		var alpha := smoothstep(0.0, 0.6, _arrival) * smoothstep(0.0, 0.35, 2.6 - _arrival)
		var width: float = hud.FONT.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var center := Vector2(floorf(view.x / 2), 69)
		var edge := floorf(width / 2)
		hud._outlined_text(center - Vector2(edge, 0), title, Color("ffedaf", alpha))
		for side in [-1, 1]:
			var tip := center + Vector2(side * (edge + 8), -3)
			hud.draw_rect(Rect2(tip - Vector2.ONE, Vector2(3, 3)), Color("ffd276", alpha))
			hud.draw_line(tip, tip + Vector2(18 * side, 0), Color("e6ac56", alpha))
	var target = _field.gathering.target
	if not target or target.action != Gathering.Action.TRAIL or _field.camp.resting > 0:
		return
	var bridge: bool = target.sprite == _bridge
	var pos: Vector2 = target.sprite.get_global_transform_with_canvas().origin.round()
	var label := "Mend" if bridge else "Light"
	if not bridge and not repaired:
		label = "Unlit"
	var y := pos.y - 63 if bridge else pos.y + 18
	if not bridge and _field.player.position.y > HEARTH.y:
		y = maxf(54, pos.y - 98)
	var box := Rect2(clampf(pos.x - 32, 2, view.x - 66), y, 64, 19)
	hud._box(box, hud.Frame.BUTTON)
	if _field.gathering.busy:
		var done := minf(_field.gathering.progress / Gathering.CONTACT, 1.0)
		hud.draw_rect(Rect2(box.position + Vector2(5, 8), Vector2(roundf(54 * done), 3)), hud._colors.accent)
	else:
		hud._center(box, hud._hint("E  ", "A  ") + label, hud._colors.accent)
