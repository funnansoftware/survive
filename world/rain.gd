extends Node2D
## A drop has a world-space landing point. Its streak and the ripple it makes
## share this point, so they stay connected while the camera moves.

class Drop:
	var landing: Vector2
	var age: float
	var speed: float
	var bright: float
	var wet: bool

class Splash:
	var point: Vector2
	var age := 0.0
	var seeds := PackedVector2Array()

const FALL_TIME := 0.27
const RING_TIME := 0.52
var _water: Image
var _drops: Array[Drop] = []
var _splashes: Array[Splash] = []
var _rings := Node2D.new()
var _air := Node2D.new()
var _rng := RandomNumberGenerator.new()
var _spawn := 0.0


func setup(mask: Texture2D) -> void:
	_water = mask.get_image()
	var material_water := ShaderMaterial.new()
	material_water.shader = preload("res://world/rings.gdshader")
	material_water.set_shader_parameter("water", mask)
	_rings.material = material_water
	add_child(_rings)
	_rings.draw.connect(_draw_rings)
	_air.z_index = 2
	add_child(_air)
	_air.draw.connect(_draw_air)


func is_wet(point: Vector2) -> bool:
	if get_parent().trail.on_deck(point):
		return false
	return Rect2(Vector2.ZERO, _water.get_size()).has_point(point) and _water.get_pixel(
		floori(point.x), floori(point.y)).r > 0.5


func splash(point: Vector2, direction: Vector2) -> void:
	var step := Splash.new()
	step.point = point
	for i in 9:
		var impulse := Vector2(_rng.randf_range(-57,57), _rng.randf_range(-85,-35))
		step.seeds.append(impulse - direction * 10.0)
	_splashes.append(step)


func _add_drop(view: Rect2, age: float) -> void:
	var drop := Drop.new()
	drop.age = age
	drop.landing = Vector2(_rng.randf_range(view.position.x, view.end.x),
		_rng.randf_range(view.position.y, view.end.y))
	drop.speed = _rng.randf_range(180.0, 380.0)
	drop.bright = _rng.randf_range(0.21, 0.56)
	drop.wet = is_wet(drop.landing)
	_drops.append(drop)


func advance(delta: float, view: Rect2) -> void:
	var region := view.grow_individual(45, 20, 30, 105)
	var rate := region.get_area() * 0.0034
	if _drops.is_empty():
		for i in int(rate * (FALL_TIME + RING_TIME)):
			_add_drop(region, _rng.randf_range(-FALL_TIME, RING_TIME))
	for i in range(_drops.size()-1, -1, -1):
		var drop := _drops[i]
		drop.age += delta
		if drop.age > (RING_TIME if drop.wet else 0.085):
			_drops.remove_at(i)
	_spawn += delta * rate
	while _spawn >= 1.0:
		_spawn -= 1.0
		_add_drop(region, -FALL_TIME + _spawn / rate)
	for i in range(_splashes.size()-1, -1, -1):
		var step := _splashes[i]
		step.age += delta
		if step.age > 0.72:
			_splashes.remove_at(i)
	queue_redraw()
	_air.queue_redraw()
	_rings.queue_redraw()


func _draw() -> void:
	var home = get_parent().home
	for drop in _drops:
		if drop.age > 0 and not drop.wet and not home.sheltered(drop.landing):
			draw_rect(Rect2(drop.landing, Vector2(2,1)), Color(0.81,0.87,0.91,drop.bright*0.65))


func _draw_air() -> void:
	var home = get_parent().home
	var indoors: bool = home.sheltered(get_parent().player.position)
	var interior: Rect2 = home.SITE.grow_individual(5, 30, 5, 10)
	for drop in _drops:
		if drop.age >= 0:
			continue
		var velocity := Vector2(-0.29, 1.0) * drop.speed
		var tip := drop.landing + velocity * drop.age
		if indoors and interior.has_point(tip):
			continue
		_air.draw_line(tip, tip-velocity*0.032, Color(0.79,0.88,0.97,drop.bright))
	for step in _splashes:
		var t := step.age
		for impulse in step.seeds:
			var offset := impulse*t + Vector2(0, 178*t*t)
			if offset.y > 0:
				continue
			var pixel := (step.point + offset).round()
			_air.draw_rect(Rect2(pixel, Vector2(1,2)), Color("cde3e9"))
			_air.draw_rect(Rect2(pixel + Vector2(0,2), Vector2(1,1)), Color("6c9aad"))


func _draw_rings() -> void:
	_rings.draw_set_transform(Vector2.ZERO, 0.0, Vector2(1,0.5))
	for drop in _drops:
		if drop.wet and drop.age >= 0:
			_ring(drop.landing, drop.age / RING_TIME, 7.0, drop.bright+0.24)
	for step in _splashes:
		_ring(step.point, step.age / 0.72, 21.0, 0.98)
		if step.age > 0.1:
			_ring(step.point, (step.age-0.1) / 0.62, 13.0, 0.74)


func _ring(point: Vector2, age: float, radius: float, brightness: float) -> void:
	var center := point * Vector2(1,2)
	var size := 1.0 + radius * (1.0 - pow(1.0-age, 1.7))
	var alpha := brightness * (1.0-age)
	_rings.draw_arc(center+Vector2(0,2), size, 0.2, 2.98, 16, Color(0.12,0.23,0.29,alpha))
	_rings.draw_arc(center, size, 0.0, TAU, 24, Color(0.86,0.97,1.0,alpha))
