extends RefCounted
## One world pixel per sample. Animals, sneak hint and preview read the same
## map. Flicker, wind and the tree fade over the hero never change a roll.
enum Exposure { BRIGHT, SHADE, GRASS, DIM, DARK, LIT }
const NAMES := ["Bright", "Shade", "Grass", "Dim", "Dark", "Lit"]
const Campfire := preload("res://world/campfire.gd")
const START_HOUR := 14.0
const NIGHT := Color("7089c3")
const SKY := {
	0.0: NIGHT, 4.8: NIGHT, 5.6: Color("ba899f"), 6.6: Color("ffcd9e"),
	9.0: Color.WHITE, 15.5: Color.WHITE, 17.9: Color("ffb574"),
	18.8: Color("c07c87"), 19.6: Color("7d79ab"), 20.2: NIGHT, 24.0: NIGHT,
}

var total_hours := START_HOUR
var hour: float:
	get: return fposmod(_shown, 24.0)
var day: int:
	get: return 1 + floori(_shown / 24.0)

var _shown := START_HOUR
var _bedtime := START_HOUR
var _field: Node2D
var _scenery: Node2D
var _sky := Gradient.new()
var _light := CanvasModulate.new()
var _map: Image
var _stamps := {}
var _texture: ImageTexture
var _upload := false
var _dirty := true
var _sun := Vector2i.ZERO
var _last_minute := -1
var _ambient := Exposure.BRIGHT


func _init(field: Node2D) -> void:
	_field = field
	_scenery = field.get_node("Scenery")
	_sky.offsets = PackedFloat32Array(SKY.keys())
	_sky.colors = PackedColorArray(SKY.values())
	_field.add_child(_light)
	_map = Image.create(int(field.size.x), int(field.size.y), false, Image.FORMAT_LA8)
	_scenery.tree_felled.connect(refresh)
	for plant in _scenery.cattails:
		plant.visibility_changed.connect(refresh)
	set_time(START_HOUR)


func set_time(value: float) -> void:
	total_hours = value
	_last_minute = -1
	_show(value)
	refresh()


func advance(hours: float) -> void:
	total_hours += hours
	_show(total_hours)


# Commit the wake time together with the healing. Only the sky and clock
# interpolate, so suspending the phone during the animation is safe.
func begin_rest(hours: float) -> void:
	_bedtime = total_hours
	total_hours += hours


func animate_rest(progress: float) -> void:
	_show(lerpf(_bedtime, total_hours, smoothstep(0.0, 1.0, progress)))


func _show(value: float) -> void:
	_shown = value
	var time := hour
	var minute := floori(value * 60)
	if minute == _last_minute:
		return
	_last_minute = minute
	_light.color = _sky.sample(time)
	var strength := smoothstep(17.0, 19.0, time) + 1.0 - smoothstep(6.0, 8.0, time)
	_scenery.set_lamps(strength)
	# Keep silhouettes readable on a phone without casting light at the feet.
	var moon := 1.0 - smoothstep(0.42, 0.97, _light.color.r)
	_field.hero.self_modulate = Color.WHITE.lerp(Color(1.43, 1.25, 1.12), moon)
	for animal in _field.encounter.animals.values():
		var dark_fur: bool = animal.id == _field.encounter.Actor.DUSK
		var tint := Color(1.9, 1.65, 1.22) if dark_fur else Color(1.32, 1.24, 1.1)
		animal.sprite.self_modulate = Color.WHITE.lerp(tint, moon)
	var level := Exposure.BRIGHT
	if time < 5.0 or time >= 20.0:
		level = Exposure.DARK
	elif time < 7.0 or time >= 18.0:
		level = Exposure.DIM
	var angle := clampf((time - 12.5) / 6.5, -1.0, 1.0)
	var sun := smoothstep(5.0, 7.0, time) * (1.0 - smoothstep(18.0, 20.0, time))
	var offset := Vector2i(roundi(49 * angle * sun), roundi((9 + 10 * absf(angle)) * sun))
	if offset != _sun:
		_sun = offset
		for tree in _scenery.trees:
			var shadow: Sprite2D = tree.crown_shadow
			var width := 35 if tree.position in _scenery.SPARSE else 47
			shadow.position = tree.position + Vector2(offset)
			shadow.scale = Vector2(width + 0.35 * absi(offset.x), 13 + offset.y * 0.7) / 32.0
			shadow.modulate.a = lerpf(0.32, 0.9, sun)
		if level == Exposure.BRIGHT:
			refresh()
	if level != _ambient:
		_ambient = level
		refresh()


func refresh() -> void:
	# Coalesce changes during checkpoint loads until someone needs the map.
	_dirty = true
	if _field.encounter.sneaking:
		_field.encounter.queue_redraw()


func _ellipse(center: Vector2, radius: Vector2i, kind: Exposure) -> void:
	var key := Vector3i(radius.x, radius.y, kind)
	if not _stamps.has(key):
		var stamp := Image.create(2 * radius.x + 1, 2 * radius.y + 1, false, Image.FORMAT_LA8)
		for y in range(-radius.y, radius.y + 1):
			var x := floori(radius.x * sqrt(1.0 - pow(float(y) / radius.y, 2)))
			stamp.fill_rect(Rect2i(radius.x - x, radius.y + y, 2 * x + 1, 1), Color8(kind, kind, kind))
		_stamps[key] = stamp
	var shape: Image = _stamps[key]
	_map.blit_rect_mask(shape, shape, Rect2i(Vector2i.ZERO, shape.get_size()), Vector2i(center.round()) - radius)


func _rebuild() -> void:
	var night := _ambient == Exposure.DARK
	var base := Color8(_ambient, _ambient, _ambient, 0 if night else 255)
	_map.fill(base)
	if _ambient == Exposure.BRIGHT:
		for tree in _scenery.trees:
			var shadow: Sprite2D = tree.crown_shadow
			_ellipse(shadow.position, Vector2i(shadow.scale * 25), Exposure.SHADE)
	# Paint all penumbras before any cores so overlapping fires never dim one another.
	for kind in [Exposure.DIM, Exposure.LIT]:
		if kind == Exposure.DIM and _ambient != Exposure.DARK:
			continue
		var scale := 0.54 if kind == Exposure.LIT else 1.0
		if _ambient != Exposure.BRIGHT:
			for lamp: Vector2 in _scenery.LANTERNS:
				_ellipse(lamp + _scenery.LAMP_CENTER, Vector2i(Vector2(_scenery.LAMP_RADIUS) * scale), kind)
		if _field.trail.lit:
			var beacon = _field.trail.Beacon
			_ellipse(_field.trail.HEARTH + beacon.LIGHT_CENTER, Vector2i(Vector2(beacon.LIGHT_RADIUS) * scale), kind)
		for fire: Vector2 in _field.gathering.camp_sites:
			_ellipse(fire + Campfire.LIGHT_CENTER, Vector2i(Vector2(Campfire.LIGHT_RADIUS) * scale), kind)
	# Grass provides physical cover even in firelight, but never reveals a
	# character in total darkness. Clip it to the pools of light at night.
	var lit: Image = _map.duplicate() if night else null
	for plant in _scenery._plants:
		if plant.visible:
			_ellipse(plant.position, Vector2i(11, 7), Exposure.GRASS)
	if night:
		var cover := _map
		_map = Image.create(cover.get_width(), cover.get_height(), false, cover.get_format())
		_map.fill(base)
		_map.blit_rect_mask(cover, lit, Rect2i(Vector2i.ZERO, cover.get_size()), Vector2i.ZERO)
	_dirty = false
	_upload = true


func exposure_at(point: Vector2) -> int:
	if _dirty:
		_rebuild()
	var pixel := Vector2i(point.floor()).clamp(Vector2i.ZERO, _map.get_size() - Vector2i.ONE)
	return _map.get_pixelv(pixel).r8


func exposure_name() -> String:
	return NAMES[exposure_at(_field.player.position)]


func preview() -> ImageTexture:
	if _dirty:
		_rebuild()
	if not _texture:
		_texture = ImageTexture.create_from_image(_map)
	elif _upload:
		_texture.update(_map)
	_upload = false
	return _texture
