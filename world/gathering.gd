extends Node2D
## Targets are anchored at ground level, like the player's feet. Keep them out
## of the physics world so passing through a plant never triggers a pickup.

signal notice(message: String, icon: int)
signal collected(item: int, amount: int, feet: Vector2)
signal focus_changed

const Pack := preload("res://world/inventory.gd")
const ATLAS := preload("res://art/forage/items.png")
const HAMMER := 6
const REACH := 28.0
const PICKUP_TIME := 0.55
const REPAIR_TIME := 0.95
const CONTACT := 0.55
const PATCHES := {
	Pack.Item.STICK: [
		Vector2(699, 459), Vector2(649, 443), Vector2(600, 419), Vector2(736, 387),
		Vector2(826, 416), Vector2(547, 480), Vector2(750, 556), Vector2(915, 536),
		Vector2(664, 289), Vector2(510, 270), Vector2(366, 413), Vector2(245, 474),
		Vector2(201, 651), Vector2(322, 790), Vector2(619, 748), Vector2(915, 770),
		Vector2(1166, 664), Vector2(1130, 460), Vector2(1254, 352), Vector2(1083, 185),
		Vector2(838, 196), Vector2(505, 96), Vector2(282, 150), Vector2(181, 324),
	],
	Pack.Item.STONE: [
		Vector2(755, 509), Vector2(535, 490), Vector2(867, 402), Vector2(694, 380),
		Vector2(662, 637), Vector2(537, 582), Vector2(234, 436), Vector2(145, 596),
		Vector2(296, 167), Vector2(588, 81), Vector2(849, 245), Vector2(1102, 203),
		Vector2(1248, 492), Vector2(1119, 652), Vector2(744, 749), Vector2(936, 433),
	],
	Pack.Item.MUSHROOM: [
		Vector2(657, 388), Vector2(585, 533), Vector2(526, 434), Vector2(847, 511),
		Vector2(831, 343), Vector2(363, 377), Vector2(207, 536), Vector2(459, 629),
		Vector2(798, 780), Vector2(1001, 746), Vector2(1101, 530), Vector2(1077, 297),
		Vector2(664, 183), Vector2(459, 145), Vector2(257, 285), Vector2(1367, 616),
	],
	Pack.Item.BERRIES: [
		Vector2(674, 524), Vector2(567, 446), Vector2(791, 350), Vector2(893, 465),
		Vector2(597, 599), Vector2(352, 546), Vector2(183, 369), Vector2(349, 114),
		Vector2(618, 245), Vector2(944, 290), Vector2(1165, 345), Vector2(1301, 547),
		Vector2(1180, 643), Vector2(855, 683), Vector2(281, 742), Vector2(460, 800),
	],
}

class Spot:
	var item: int
	var sprite: Node2D
	var amount := 1
	var dropped := false

	func _init(kind: int, node: Node2D) -> void:
		item = kind
		sprite = node

var pack := Pack.new()
var repaired := false
var target: Spot
var busy := false
var progress := 0.0
var _sites: Array[Spot] = []
var _actors: Node2D
var _player: CharacterBody2D
var _scenery: Node2D
var _audio: Node
var _direction := Vector2.ZERO
var _duration := PICKUP_TIME
var _bounds: Vector2
var _last_feet := Vector2.INF
var _clock := 0.0
var _burst := Vector2.ZERO
var _age := 1.0


func setup(actors: Node2D, scenery, audio: Node, bounds: Vector2) -> void:
	_actors = actors
	_bounds = bounds
	_player = actors.get_node("Player")
	_scenery = scenery
	_audio = audio
	for kind in PATCHES:
		for point in PATCHES[kind]:
			var sprite := _sprite(kind, 1, point)
			scenery.shadow(scenery, point, 11, 3)
			_sites.append(Spot.new(kind, sprite))
	for plant in scenery.cattails:
		_sites.append(Spot.new(Pack.Item.CATTAIL, plant))
	_sites.append(Spot.new(HAMMER, scenery.west_fence))
	_find_target()


func _sprite(item: int, row: int, point: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = ATLAS
	sprite.region_enabled = true
	sprite.region_rect = Rect2(item * 24, row * 24, 24, 24)
	sprite.offset.y = -12
	if row != 0:
		# Let the gold focus highlight stand out from the rain-darkened ground.
		sprite.modulate = Color("c2c9c0")
		if item in [Pack.Item.MUSHROOM, Pack.Item.STONE]:
			sprite.scale = Vector2(0.75, 0.75)
	sprite.position = point
	_actors.add_child(sprite)
	return sprite


func _find_target() -> void:
	_last_feet = _player.position
	var closest: Spot
	var best := INF
	for site in _sites:
		var d := _player.position.distance_squared_to(site.sprite.position)
		var reach := 36.0 if site.item == HAMMER else REACH
		if d <= reach * reach and d < best:
			best = d
			closest = site
	_focus(closest)


func _focus(site: Spot) -> void:
	if site == target:
		return
	if target and is_instance_valid(target.sprite):
		target.sprite.self_modulate = Color.WHITE
	target = site
	queue_redraw()
	if target:
		target.sprite.self_modulate = Color(1.32, 1.23, 1.08)
	focus_changed.emit()


func interact() -> void:
	if busy or not target:
		return
	var diff := target.sprite.position - _player.position
	if target.item == HAMMER:
		if not pack.has_materials(Pack.REPAIR):
			notice.emit("Need 3 sticks and 2 cattails", HAMMER)
			return
		# Don't close the new collision shape around the player's feet.
		if absf(diff.y) < 9.0:
			notice.emit("Stand above or below the gap", HAMMER)
			return
	elif not pack.can_add(target.item, target.amount):
		notice.emit("Pack full. Put down a stack.", 5)
		return
	_direction = diff.normalized()
	progress = 0.0
	_duration = REPAIR_TIME if target.item == HAMMER else PICKUP_TIME
	busy = true
	focus_changed.emit()


func drop(index: int) -> void:
	if busy:
		return
	var point := _drop_point()
	if not point.is_finite():
		notice.emit("Move to a clear spot first", 5)
		return
	var stack := pack.take_slot(index)
	if not stack:
		return
	var site := Spot.new(stack.item, _sprite(stack.item, 0, point))
	site.amount = stack.count
	site.dropped = true
	_sites.append(site)
	_find_target()


func _drop_point() -> Vector2:
	# Look for a free spot within reach before removing anything from the pack.
	# Keep separate stacks visible and independently selectable.
	for i in 8:
		var point := (_player.position + Vector2.DOWN.rotated(i * TAU / 8) * 25).round()
		if not Rect2(Vector2(12, 24), _bounds - Vector2(24, 25)).has_point(point):
			continue
		var clear := true
		for site in _sites:
			if point.distance_squared_to(site.sprite.position) < 18 * 18:
				clear = false
				break
		if clear:
			return point
	return Vector2.INF


func _apply() -> void:
	var item := target.item
	var point := target.sprite.position
	if item == HAMMER:
		if not pack.consume(Pack.REPAIR):
			return
		_scenery.mend_fence()
		repaired = true
		_audio.repair()
		notice.emit("West fence repaired", HAMMER)
	else:
		if not pack.add(item, target.amount):
			return
		if not target.dropped:
			_sprite(item, 2, point)
		if item == Pack.Item.CATTAIL and not target.dropped:
			target.sprite.hide()
		else:
			target.sprite.queue_free()
		_audio.collect(item)
		collected.emit(item, target.amount, _player.position)
	_sites.erase(target)
	_burst = point - Vector2(0, 10)
	_age = 0.0
	_focus(null)


func advance(delta: float, hero, reflection) -> void:
	_clock += delta
	_age += delta
	if busy:
		var before := progress
		progress += delta / _duration
		hero.gather(_direction, progress)
		reflection.gather(_direction, progress)
		if before < CONTACT and progress >= CONTACT:
			_apply()
		if progress >= 1.0:
			busy = false
			_find_target()
	elif _player.position != _last_feet:
		_find_target()
	if target or _age < 0.5:
		queue_redraw()


func _draw() -> void:
	if target and not busy:
		var height := 32 if target.item == Pack.Item.CATTAIL else 26
		if target.item == HAMMER:
			height = 21
		var p := target.sprite.position + Vector2(0, -height + roundf(sin(_clock * 4) * 1.5))
		for y in 4:
			var w := 4 - y
			draw_rect(Rect2(p.x-w-1, p.y+y-1, 2*w+3, 3), Color("33211d"))
		for y in 4:
			draw_rect(Rect2(p.x-4+y, p.y+y, 9-2*y, 1), Color("ffe38c"))
	if _age < 0.44:
		var t := _age / 0.44
		for i in 9:
			var v := Vector2.from_angle(i * 2.4) * (11 + i % 4 * 3)
			var p := _burst + v * t + Vector2(0, -32*t + 23*t*t)
			var color := Color("ffe491") if i % 2 else Color("fff5d1")
			color.a = 1.0 - t * t
			draw_rect(Rect2(p.round(), Vector2(2, 2) if t < 0.45 else Vector2.ONE), color)
