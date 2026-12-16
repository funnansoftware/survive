extends RefCounted
## One persistent inhabitant of the field. The same body and dice are used in
## exploration, during a turn and after disengaging.
const Item := preload("res://world/inventory.gd").Item
const Boar := preload("res://actors/boar.gd")
const Wolf := preload("res://actors/wolf.gd")
const Fighter := preload("res://rules/fighter.gd")
const Sight := preload("res://rules/sight.gd")
const RollDisplay := preload("res://world/roll_display.gd")
const Wildlife := preload("res://world/wildlife.gd")
const Daylight := preload("res://world/daylight.gd")
const BOAR := Fighter.Actor.BOAR
const BOAR_RANGE := 130.0
const BOAR_HEARING := 32.0
const HEARING_DC := 9
const STEALTH_DC := 15

var id: int
var loot: Dictionary
var body := CharacterBody2D.new()
var sprite: Sprite2D
var reflection: Sprite2D
var brain: Wildlife
var dice := RollDisplay.new()
var sight: Sight
var hearing: Sight
var radius: float
var earshot: float
var total := 0
var disengaged := false
var hearing_dc: int:
	get: return HEARING_DC if id == BOAR else 11
var _source := Vector2.INF
var _direction := Vector2.ZERO
var _night := false


func _init(actor: int, home: Vector2) -> void:
	id = actor
	loot = yield_for(actor)
	body.position = home
	brain = Wildlife.new(id, home, body)
	sprite = Boar.new() if id == BOAR else Wolf.new(id == Fighter.Actor.DUSK)
	reflection = Boar.new() if id == BOAR else Wolf.new(id == Fighter.Actor.DUSK)
	_ranges(false)


# A body is a persistent source. Taking what fits leaves the rest on it.
static func yield_for(actor: int) -> Dictionary:
	return {Item.MEAT: 2 if actor == BOAR else 1, Item.HIDE: 1, Item.BONE: 1}


static func valid_loot(actor: int, alive: bool, contents: Dictionary) -> bool:
	var maximum := yield_for(actor)
	if alive:
		return contents == maximum
	for item in contents:
		if not item is int or not maximum.has(item):
			return false
		var count = contents[item]
		if not count is int or count < 1 or count > maximum[item]:
			return false
	return true


func setup(field, mirror: ShaderMaterial) -> void:
	var hit := CollisionShape2D.new()
	var shape := CapsuleShape2D.new()
	shape.radius = 5
	shape.height = 26
	hit.shape = shape
	hit.rotation = PI / 2
	body.add_child(hit)
	field.get_node("Actors").add_child(body)
	field.get_node("Scenery").shadow(body, Vector2.ZERO, 16, 4)
	body.add_child(sprite)
	reflection.material = mirror
	reflection.scale.y = -0.84
	field.get_node("Reflections").add_child(reflection)


func _ranges(night: bool) -> void:
	_night = night
	radius = BOAR_RANGE if id == BOAR else (140.0 if night else 116.0)
	earshot = BOAR_HEARING if id == BOAR else (72.0 if night else 44.0)
	sight = Sight.new(radius, deg_to_rad(38.0 if id == BOAR else 43.0))
	hearing = Sight.new(earshot, PI)


func observe(night: bool, alive: bool, obstacles: Array[Rect2], force := false) -> bool:
	var direction := brain.facing if alive and not brain.fleeing and not brain.sleeping else Vector2.ZERO
	if night != _night and id != BOAR:
		_ranges(night)
		force = true
	if not force and _source == body.position and _direction == direction:
		return false
	_source = body.position
	_direction = direction
	sight.update(_source, direction, obstacles)
	hearing.update(_source, direction, obstacles)
	return true


func difficulty(point: Vector2, exposure: int, obstacles: Array[Rect2]) -> int:
	match exposure:
		Daylight.Exposure.DARK:
			if body.position.distance_squared_to(point) > earshot * earshot:
				return 0
			return 0 if Sight.obstructed(body.position, point, obstacles) else hearing_dc
		Daylight.Exposure.SHADE, Daylight.Exposure.GRASS, Daylight.Exposure.DIM:
			return STEALTH_DC - 5
		_:
			return STEALTH_DC


# Unlit ground inside the cone preserves an existing roll. Only an actual
# exit (-1) rearms that observer. Hearing is independent of facing.
func risk(point: Vector2, exposure: int, obstacles: Array[Rect2]) -> int:
	if brain.fleeing or brain.sleeping:
		return -1
	if sight.contains(point):
		return difficulty(point, exposure, obstacles)
	if exposure == Daylight.Exposure.DARK and difficulty(point, exposure, obstacles) == hearing_dc:
		return hearing_dc
	return -1


func pose(direction: Vector2, clock: float, action: String, progress: float) -> void:
	reflection.position = body.position
	for node in [sprite, reflection]:
		node.pose(direction, brain.stride, clock, action, progress)


func draw_preview(canvas: Node2D) -> void:
	if sight.polygon.size() < 3:
		return
	var cone := sight.polygon.duplicate()
	var colors := PackedColorArray()
	for vertex in cone:
		var t := vertex.distance_to(body.position) / radius
		colors.append(Color("ea1a2d75").lerp(Color("fe3e3748"), t))
	canvas.draw_polygon(cone, colors)
	cone.append(cone[0])
	canvas.draw_polyline(cone, Color("ff706296"), 1.0)
	if hearing.polygon.size() > 3:
		var ring := hearing.polygon.slice(1, hearing.polygon.size() - 1)
		canvas.draw_colored_polygon(ring, Color("7fafff40"))
		ring.append(ring[0])
		canvas.draw_polyline(ring, Color("adcffff0"), 1.0)
