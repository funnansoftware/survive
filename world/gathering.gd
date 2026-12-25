extends Node2D
## Targets are anchored at ground level, like the player's feet. Keep them out
## of the physics world so passing through a plant never triggers a pickup.

signal disturbance(point: Vector2, radius: float)
signal notice(message: String, icon: int)
signal collected(item: int, amount: int, feet: Vector2)

const Pack := preload("res://world/inventory.gd")
const FieldTree := preload("res://world/tree.gd")
const Fighter := preload("res://rules/fighter.gd")
const ATLAS := preload("res://art/forage/items.png")
const Animal := preload("res://world/field_animal.gd")
const Sight := preload("res://rules/sight.gd")
const HUNT := preload("res://art/forage/hunt.png")
const WOODCRAFT := preload("res://art/forage/woodcraft.png")
# Non-item notices have their own IDs outside the item catalogue.
const BAG := -2
const HAMMER := -3
enum Action { PICKUP, MEND, CHOP, HARVEST, TRAIL }
const REACH := 28.0
const HARVEST_REACH := 39.0
const DURATION := {Action.PICKUP: 0.55, Action.MEND: 0.95, Action.CHOP: 0.68, Action.HARVEST: 0.94, Action.TRAIL: 1.12}
const CONTACT := 0.55
const PATCHES := {
	Pack.Item.STICK: [
		Vector2(699, 459), Vector2(649, 443), Vector2(600, 419), Vector2(736, 387),
		Vector2(826, 416), Vector2(547, 480), Vector2(750, 556), Vector2(915, 536),
		Vector2(664, 289), Vector2(510, 270), Vector2(366, 413), Vector2(245, 474),
		Vector2(201, 651), Vector2(322, 790), Vector2(619, 748), Vector2(915, 770),
		Vector2(1166, 664), Vector2(1130, 460), Vector2(1254, 352), Vector2(1083, 185),
		Vector2(838, 196), Vector2(505, 96), Vector2(282, 150), Vector2(181, 324),
		Vector2(1590, 334), Vector2(2043, 431), Vector2(2173, 378), Vector2(1470, 728),
		Vector2(1737, 78), Vector2(1790, 276), Vector2(1985, 182), Vector2(1873, 689),
		Vector2(1869, 805), Vector2(2090, 772), Vector2(2581, 598), Vector2(2933, 712),
	],
	Pack.Item.STONE: [
		Vector2(755, 509), Vector2(535, 490), Vector2(867, 402), Vector2(694, 380),
		Vector2(662, 637), Vector2(537, 582), Vector2(234, 436), Vector2(145, 596),
		Vector2(296, 167), Vector2(588, 81), Vector2(849, 245), Vector2(1102, 203),
		Vector2(1248, 492), Vector2(1119, 652), Vector2(744, 749), Vector2(936, 433),
		Vector2(1939, 474), Vector2(2152, 425), Vector2(1641, 299), Vector2(2695, 431),
		Vector2(1513, 560), Vector2(1537, 164), Vector2(1660, 816), Vector2(2224, 234),
		Vector2(2298, 625), Vector2(2731, 218), Vector2(2110, 81), Vector2(2799, 871),
	],
	Pack.Item.MUSHROOM: [
		Vector2(657, 388), Vector2(585, 533), Vector2(526, 434), Vector2(847, 511),
		Vector2(831, 343), Vector2(363, 377), Vector2(207, 536), Vector2(459, 629),
		Vector2(798, 780), Vector2(1001, 746), Vector2(1101, 530), Vector2(1077, 297),
		Vector2(664, 183), Vector2(459, 145), Vector2(257, 285), Vector2(1367, 616),
		Vector2(1800, 405), Vector2(1902, 443), Vector2(2096, 369), Vector2(1521, 126),
		Vector2(1597, 511), Vector2(1756, 600), Vector2(1975, 680), Vector2(2040, 167),
		Vector2(2102, 828), Vector2(2285, 121), Vector2(2320, 735), Vector2(2620, 321),
		Vector2(2834, 659), Vector2(2858, 181), Vector2(2453, 158), Vector2(2188, 603),
	],
	Pack.Item.BERRIES: [
		Vector2(674, 524), Vector2(567, 446), Vector2(791, 350), Vector2(893, 465),
		Vector2(597, 599), Vector2(352, 546), Vector2(183, 369), Vector2(349, 114),
		Vector2(618, 245), Vector2(944, 290), Vector2(1165, 345), Vector2(1301, 547),
		Vector2(1180, 643), Vector2(855, 683), Vector2(281, 742), Vector2(460, 800),
		Vector2(1518, 325), Vector2(1695, 372), Vector2(1960, 400), Vector2(2300, 428),
		Vector2(1555, 216), Vector2(1589, 714), Vector2(1839, 137), Vector2(1930, 817),
		Vector2(2140, 203), Vector2(2057, 567), Vector2(2210, 724), Vector2(2887, 431),
		Vector2(2756, 844), Vector2(2735, 580), Vector2(2827, 154), Vector2(2918, 532),
	],
}

class Spot:
	var action: Action
	var item: int
	var sprite: Node2D
	var amount := 1
	var dropped := false
	var harvested := false
	var animal: Animal
	var hardness := 0
	var cut := 0

	func _init(kind: int, node: Node2D, verb := Action.PICKUP) -> void:
		item = kind
		sprite = node
		action = verb

var pack := Pack.new()
var camp_sites: Array[Vector2] = []
var repaired := false
var target: Spot
var busy := false
var progress := 0.0
var _sites: Array[Spot] = []
# The source key is (ground x, ground y, item). Moving a dropped stack or
# inserting a new pickup never changes the identity of an existing plant.
var _sources: Dictionary[Vector3i, Spot] = {}
var _fence: Spot
var _renewable: Array[Spot] = []
var _actors: Node2D
var _player: CharacterBody2D
var _scenery: Node2D
var _audio: Node
var _direction := Vector2.ZERO
var _action := Action.PICKUP
var _falling: Spot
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
			var site := Spot.new(kind, sprite)
			_sites.append(site)
			if kind in [Pack.Item.MUSHROOM, Pack.Item.BERRIES]:
				_renewable.append(site)
	for plant in scenery.cattails:
		_sites.append(Spot.new(Pack.Item.CATTAIL, plant))
	_fence = Spot.new(-1, scenery.west_fence, Action.MEND)
	_sites.append(_fence)
	for tree: Sprite2D in scenery.trees:
		var site := Spot.new(Pack.Item.TIMBER, tree, Action.CHOP)
		site.amount = 2 if tree.position in scenery.SPARSE else 3
		site.hardness = site.amount * 6
		_sites.append(site)
	for site in _sites:
		if site != _fence:
			var point := site.sprite.position
			_sources[Vector3i(point.x, point.y, site.item)] = site
	pack.changed.connect(_pack_changed)
	_find_target()


# Landmarks have a single shared quest stage rather than a harvested item key.
func add_landmark(node: Sprite2D) -> void:
	_sites.append(Spot.new(-1, node, Action.TRAIL))


func clear_landmark(node: Sprite2D) -> void:
	for site in _sites:
		if site.action == Action.TRAIL and site.sprite == node:
			_sites.erase(site)
			return


func snapshot() -> Dictionary:
	var harvested := []
	var cuts := {}
	var drops := []
	for key in _sources:
		var site := _sources[key]
		if site.harvested:
			harvested.append(key)
		elif site.cut > 0:
			cuts[key] = {progress=site.cut, side=(site.sprite as FieldTree).cut_side()}
	for site in _sites:
		if site.dropped:
			drops.append({point=site.sprite.position, item=site.item, count=site.amount})
	return {pack=pack.snapshot(), repaired=repaired, harvested=harvested, cuts=cuts, drops=drops}


func valid_snapshot(data: Dictionary) -> bool:
	if not data.get("pack") is Dictionary or not Pack.valid_snapshot(data.pack) \
			or not data.get("repaired") is bool or not data.get("harvested") is Array \
			or not data.get("cuts") is Dictionary or not data.get("drops") is Array:
		return false
	var seen := {}
	for key in data.harvested:
		if not key is Vector3i or not _sources.has(key) or _sources[key].action != Action.PICKUP \
				or seen.has(key):
			return false
		seen[key] = true
	for key in data.cuts:
		if not key is Vector3i or not _sources.has(key) or _sources[key].action != Action.CHOP:
			return false
		var cut = data.cuts[key]
		if not cut is Dictionary or not cut.get("progress") is int \
				or cut.progress <= 0 or cut.progress > _sources[key].hardness \
				or not cut.get("side") is int or cut.side not in [-1, 1]:
			return false
	# Bound the checkpoint even when a player drops renewable supplies.
	if data.drops.size() > _sources.size() * Pack.LIMIT:
		return false
	for stack in data.drops:
		if not stack is Dictionary or not Pack.valid_stack(stack) \
				or not stack.get("point") is Vector2 or not stack.point.is_finite() \
				or not Rect2(Vector2.ZERO, _bounds).has_point(stack.point):
			return false
	return true


func restore(data: Dictionary) -> void:
	# Apply validated changes to a freshly populated field, before its first
	# frame. The encounter refreshes its sight geometry once after the load.
	_focus(null)
	for key in data.harvested:
		_exhaust(_sources[key])
	if data.repaired:
		_exhaust(_fence)
	for key in data.cuts:
		var site := _sources[key]
		site.cut = data.cuts[key].progress
		var felled := site.cut == site.hardness
		var strikes := ceili(float(site.cut) / Fighter.chop_power())
		(site.sprite as FieldTree).restore_cut(data.cuts[key].side, strikes, felled)
		if felled:
			_scenery.trees.erase(site.sprite)
			_sites.erase(site)
	for stack in data.drops:
		_loose_stack(stack.item, stack.count, stack.point)
	pack.restore(data.pack)
	_find_target()


func _pack_changed() -> void:
	if not busy and visible:
		_find_target()
		queue_redraw()


func craft(item: int) -> bool:
	if busy or not pack.craft(item):
		return false
	_audio.cue("craft")
	return true


func fence_recipe() -> Dictionary:
	return Pack.TIMBER_REPAIR if pack.count(Pack.Item.TIMBER) else Pack.REPAIR


func _sprite(item: int, row: int, point: Vector2) -> Sprite2D:
	var sprite := Sprite2D.new()
	var crafted := item in [Pack.Item.AXE, Pack.Item.TIMBER]
	sprite.texture = WOODCRAFT if crafted else ATLAS
	sprite.region_enabled = true
	var column := item - Pack.Item.AXE if crafted else item
	if item >= Pack.Item.MEAT:
		sprite.texture = HUNT
		column = item - Pack.Item.MEAT
	sprite.region_rect = Rect2(column * 24, row * 24, 24, 24)
	sprite.offset.y = -12
	if row != 0:
		# Let the gold focus highlight stand out from the rain-darkened ground.
		sprite.modulate = Color("c2c9c0")
		if item in [Pack.Item.MUSHROOM, Pack.Item.STONE]:
			sprite.scale = Vector2(0.75, 0.75)
	sprite.position = point
	_actors.add_child(sprite)
	return sprite


func offer_carcass(animal: Animal) -> void:
	animal.body.visible = not animal.loot.is_empty()
	animal.reflection.visible = animal.body.visible
	if not animal.body.visible:
		return
	for site in _sites:
		if site.animal == animal:
			return
	var site := Spot.new(Pack.Item.MEAT, animal.body, Action.HARVEST)
	site.animal = animal
	_sites.append(site)


func _in_reach(site: Spot) -> bool:
	var at := site.sprite.position
	return _player.position.distance_to(at) <= HARVEST_REACH and not Sight.obstructed(
		_player.position, at, get_parent().encounter._obstacles)


func tap_carcass(point: Vector2) -> bool:
	for site in _sites:
		if site.action != Action.HARVEST:
			continue
		var hit := Rect2(site.sprite.position - Vector2(21, 21), Vector2(42, 26))
		var on_marker := site == target and _marker_center(site).distance_to(point) <= 12
		if not on_marker and not hit.has_point(point):
			continue
		if not _in_reach(site):
			notice.emit("Move closer to harvest", Pack.Item.MEAT)
		else:
			_focus(site)
			interact()
		return true
	return false


# The clock can cross dawn during either kind of rest. A fire built on
# an empty patch keeps that patch clear. Never replenish dropped stacks.
func regrow() -> void:
	for site in _renewable:
		if not site.harvested:
			continue
		var point := site.sprite.position
		if camp_sites.any(func(fire: Vector2): return fire.distance_to(point) < 22):
			continue
		site.harvested = false
		site.sprite.region_rect.position.y = 24
		_sites.append(site)
	if not busy and visible:
		_find_target()


func _find_target() -> void:
	_last_feet = _player.position
	var closest: Spot
	var best := INF
	for site in _sites:
		var d := _player.position.distance_squared_to(site.sprite.position)
		var reach := 36.0 if site.action == Action.MEND else REACH
		if site.action == Action.TRAIL:
			if not get_parent().trail.within_reach(site.sprite, _player.position):
				continue
		elif site.action == Action.HARVEST:
			if d > HARVEST_REACH * HARVEST_REACH or not _in_reach(site):
				continue
		elif d > reach * reach:
			continue
		# Never hide a reachable pickup behind a tree we cannot cut.
		if site.action == Action.CHOP and pack.equipped != Pack.Item.AXE:
			d += reach * reach
		if d < best:
			best = d
			closest = site
	_focus(closest)


func _focus(site: Spot) -> void:
	if site == target:
		return
	if target and target.action not in [Action.CHOP, Action.TRAIL] and is_instance_valid(target.sprite):
		target.sprite.self_modulate = Color.WHITE
	target = site
	queue_redraw()
	if target and target.action not in [Action.CHOP, Action.TRAIL]:
		target.sprite.self_modulate = Color(1.32, 1.23, 1.08)


func interact() -> void:
	if busy or not target:
		return
	var diff := target.sprite.position - _player.position
	match target.action:
		Action.TRAIL:
			if not get_parent().trail.ready(target.sprite):
				return
		Action.CHOP:
			if pack.equipped != Pack.Item.AXE:
				var hint := "Equip your axe in the pack" if pack.count(Pack.Item.AXE) else "Craft a stone axe in the pack"
				notice.emit(hint, Pack.Item.AXE)
				return
		Action.MEND:
			if not pack.has_materials(fence_recipe()):
				var wood := "1 timber" if pack.count(Pack.Item.TIMBER) else "3 sticks"
				notice.emit("Need %s and 2 cattails" % wood, HAMMER)
				return
			# Don't close the new collision shape around the player's feet.
			if absf(diff.y) < 9.0:
				notice.emit("Stand above or below the gap", HAMMER)
				return
		Action.HARVEST:
			if not _in_reach(target):
				_find_target()
				return
			if not target.animal.loot.keys().any(func(kind): return pack.can_add(kind, 1)):
				notice.emit("Pack full. Loot stays here.", BAG)
				return
		Action.PICKUP:
			if target.item in Pack.UNIQUE and pack.count(target.item):
				notice.emit("Already carrying a " + Pack.NAMES[target.item].to_lower(), target.item)
				return
			if not pack.can_add(target.item, target.amount):
				notice.emit("Pack full. Put down a stack.", BAG)
				return
	_direction = diff.normalized()
	progress = 0.0
	_action = target.action
	busy = true


func drop(index: int) -> void:
	if busy:
		return
	if _sites.size() >= _sources.size() * Pack.LIMIT:
		notice.emit("Collect loose supplies first", BAG)
		return
	var point := _drop_point()
	if not point.is_finite():
		notice.emit("Move to a clear spot first", BAG)
		return
	var stack := pack.take_slot(index)
	if not stack:
		return
	_loose_stack(stack.item, stack.count, point)
	_find_target()


func _loose_stack(item: int, amount: int, point: Vector2) -> void:
	var site := Spot.new(item, _sprite(item, 0, point))
	site.amount = amount
	site.dropped = true
	_sites.append(site)


func _drop_point() -> Vector2:
	# Look for a free spot within reach before removing anything from the pack.
	# Keep separate stacks visible and independently selectable.
	for i in 8:
		var point := (_player.position + Vector2.DOWN.rotated(i * TAU / 8) * 25).round()
		if not Rect2(Vector2(12, 24), _bounds - Vector2(24, 25)).has_point(point):
			continue
		if get_parent().trail.reserved(point) or get_parent().home.SITE.grow(6).has_point(point):
			continue
		var clear := true
		for fire in camp_sites:
			if point.distance_squared_to(fire) < 24 * 24:
				clear = false
				break
		if not clear:
			continue
		for site in _sites:
			if point.distance_squared_to(site.sprite.position) < 18 * 18:
				clear = false
				break
		if clear:
			return point
	return Vector2.INF


func _exhaust(site: Spot) -> void:
	_sites.erase(site)
	if site.action == Action.MEND:
		_scenery.mend_fence()
		repaired = true
		return
	if not site.dropped:
		site.harvested = true
		if site in _renewable:
			site.sprite.region_rect.position.y = 48
			return
		_sprite(site.item, 2, site.sprite.position)
	if site.item == Pack.Item.CATTAIL and not site.dropped:
		site.sprite.hide()
	else:
		site.sprite.queue_free()


func _harvest(site: Spot) -> void:
	var animal := site.animal
	for kind: int in animal.loot.keys():
		var amount: int = animal.loot[kind]
		while amount > 0 and not pack.can_add(kind, amount):
			amount -= 1
		if not amount or not pack.add(kind, amount):
			continue
		animal.loot[kind] -= amount
		if animal.loot[kind] == 0:
			animal.loot.erase(kind)
		collected.emit(kind, amount, _player.position)
	if animal.loot.is_empty():
		_sites.erase(site)
		animal.body.hide()
		animal.reflection.hide()
	_audio.cue("harvest")


func _apply() -> void:
	var item := target.item
	var point := target.sprite.position
	if target.action == Action.TRAIL:
		get_parent().trail.complete(target.sprite)
	elif target.action == Action.HARVEST:
		_harvest(target)
	elif target.action == Action.MEND:
		if not pack.consume(fence_recipe()):
			return
		_exhaust(target)
		_audio.repair()
		notice.emit("West fence repaired", HAMMER)
	else:
		if not pack.add(item, target.amount):
			return
		_exhaust(target)
		_audio.collect(item)
		collected.emit(item, target.amount, _player.position)
	_burst = point - Vector2(0, 10)
	_age = 0.0
	_focus(null)


func _strike() -> void:
	target.cut = mini(target.hardness, target.cut + Fighter.chop_power())
	var felled := target.cut == target.hardness
	_audio.cue("chop")
	# Emit from the near side so the struck trunk doesn't mute its own sound.
	disturbance.emit(_player.position, 148.0)
	_scenery.hit_tree(target.sprite, _direction, felled)
	if felled:
		_audio.cue("fell")
		_falling = target
		_sites.erase(target)
		_focus(null)


func _land() -> void:
	if pack.add(_falling.item, _falling.amount):
		collected.emit(_falling.item, _falling.amount, _player.position)
	else:
		_loose_stack(_falling.item, _falling.amount, _falling.sprite.position + Vector2(0, 5))
		notice.emit("Pack full. Timber by the stump.", BAG)
	_falling = null


func advance(delta: float, hero, reflection, moving := false) -> void:
	_clock += delta
	_age += delta
	if busy:
		var before := progress
		var duration: float = DURATION[_action]
		progress += delta / duration
		if _action == Action.CHOP:
			hero.chop(_direction, minf(progress, 1.0))
			reflection.chop(_direction, minf(progress, 1.0))
			if before < 0.30 and progress >= 0.30:
				_audio.cue("swing")
			if before < CONTACT and progress >= CONTACT:
				_strike()
			if _falling:
				if (progress - CONTACT) * duration < FieldTree.IMPACT:
					return
				_land()
			elif progress >= 1.0 and not moving:
				# One tap keeps chopping. Moving between swings saves the cut.
				progress = 0.0
		else:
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
	if target and target.action == Action.CHOP:
		_tree_marker()
	elif target and target.action == Action.HARVEST:
		_harvest_marker()
	elif target and not busy and target.action != Action.TRAIL:
		var height := 32 if target.item == Pack.Item.CATTAIL else 26
		if target.action == Action.MEND:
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


func _tree_marker() -> void:
	var trunk := target.sprite.position
	# Keep the marker on the side away from the traveller's hood.
	var side := -1 if _player.position.x > trunk.x else 1
	var center := trunk + Vector2(side * 12, -28)
	if not busy:
		var p := center + Vector2(0, roundf(sin(_clock * 4) * 1.5))
		var ready := pack.equipped == Pack.Item.AXE
		var tint := Color.WHITE if ready else Color("c6c0b7ce")
		draw_texture_rect_region(WOODCRAFT, Rect2(p - Vector2(8, 8), Vector2(16, 16)),
			Rect2(0, 24, 16, 16), tint)
	if target.cut > 0 or busy:
		var start := center + Vector2(-11, 10)
		draw_rect(Rect2(start, Vector2(22, 5)), Color("211821"))
		draw_rect(Rect2(start + Vector2.ONE, Vector2(20, 3)), Color("734a34"))
		var fill := roundi(20.0 * target.cut / target.hardness)
		draw_rect(Rect2(start + Vector2.ONE, Vector2(fill, 3)), Color("ffd77a"))


func _marker_center(site: Spot) -> Vector2:
	var point := site.sprite.position
	var side := -1 if _player.position.x > point.x else 1
	return (point + Vector2(side * 13, -27 + sin(_clock * 4))).round()


func _harvest_marker() -> void:
	var center := _marker_center(target)
	var kind: int = target.animal.loot.keys()[0]
	draw_texture_rect_region(HUNT, Rect2(center - Vector2(8, 8), Vector2(16, 16)),
		Rect2((kind - Pack.Item.MEAT) * 16, 24, 16, 16))
	if busy:
		var p := center + Vector2(-11, 9)
		draw_rect(Rect2(p, Vector2(22, 4)), Color("33211d"))
		draw_rect(Rect2(p + Vector2.ONE, Vector2(roundi(20 * minf(progress / CONTACT, 1.0)), 2)),
			Color("ffe38c"))
	else:
		for y in 3:
			var w := 3 - y
			draw_rect(Rect2(center + Vector2(-w, y + 9), Vector2(2 * w - 1, 2)), Color("33211d"))
			draw_rect(Rect2(center + Vector2(-w, y + 9), Vector2(2 * w - 1, 1)), Color("ffe38c"))
