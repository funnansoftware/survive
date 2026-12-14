extends Node2D
## The four frames are simultaneous layers. Each contains whole blades that
## share a root, including tips that overhang another section of the plant.

const SECTIONS := 4
const CONTACT_RADIUS := 13.0
const PRESS_RATE := 15.0
const RELEASE_RATE := 6.5

var atlas: Texture2D
var frame_size: Vector2
var roots := PackedVector2Array()
var bends := PackedVector2Array()
var active := false


func _init(texture: Texture2D) -> void:
	atlas = texture
	frame_size = Vector2(texture.get_width() / float(SECTIONS), texture.get_height())
	for i in SECTIONS:
		# Match the four root positions in tools/art/field.py. Stagger their
		# depth so the front and back rows also part on a horizontal crossing.
		var x := roundf(frame_size.x * (0.2 + i * 0.2)) - frame_size.x * 0.5
		roots.append(Vector2(x, -1.5 if i % 2 == 0 else 1.5))
		bends.append(Vector2.ZERO)


func brush(feet: Vector2, delta: float) -> void:
	var local_feet := feet - position
	if not active and local_feet.length_squared() > 22.0 * 22.0:
		return
	active = false
	var changed := false
	for i in SECTIONS:
		var away := roots[i] - local_feet
		var falloff := 1.0 - smoothstep(3.0, CONTACT_RADIUS, away.length())
		var current := bends[i]
		if falloff == 0.0 and current == Vector2.ZERO:
			continue
		# A soft center avoids a direction snap as the boot passes over a root.
		var push := away / sqrt(away.length_squared() + 5.0)
		var reach := frame_size.y * 0.28
		var target := Vector2(push.x * reach, 1.25 + push.y * 2.4) * falloff
		var rate := PRESS_RATE if target.length_squared() > current.length_squared() else RELEASE_RATE
		var next := current.lerp(target, 1.0 - exp(-rate * delta))
		if next.distance_squared_to(target) < 0.001:
			next = target
		if current != next:
			bends[i] = next
			changed = true
		if next != Vector2.ZERO:
			active = true
	if changed:
		queue_redraw()


func _draw() -> void:
	var area := Rect2(Vector2(-frame_size.x * 0.5, -frame_size.y), frame_size)
	for i in SECTIONS:
		# Shear from the base. The tips travel the full distance and the
		# bottom edge stays fixed, even as the character changes direction.
		var axis := Vector2.DOWN - bends[i] / frame_size.y
		draw_set_transform_matrix(Transform2D(Vector2.RIGHT, axis, Vector2.ZERO))
		var source := Rect2(Vector2(i * frame_size.x, 0), frame_size)
		draw_texture_rect_region(atlas, area, source)
