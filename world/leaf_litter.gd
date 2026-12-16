extends Node2D
## Fallen leaves stay on the ground, beneath shadows, footsteps and items.
## The four atlas cells progress from isolated leaves to a small windrow.

const ATLAS := preload("res://art/grove/leaves.png")
const CELL := 32
const DRIFTS := [
	Vector2i(713, 325), Vector2i(770, 389), Vector2i(739, 412),
	Vector2i(675, 434), Vector2i(690, 480), Vector2i(855, 407),
]

var _patches: Array[Array] = []


func populate(trees: Array, sparse: Array, water: Image, mud: Image) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8124
	# Check the actual leaf silhouettes, including shadows, so even a patch
	# straddling the waterline leaves the reflective pixels clear.
	var atlas := ATLAS.get_image()
	var footprints: Array[Array] = []
	_patches.clear()
	for cell in 4:
		var pixels: Array[Vector2i] = []
		for y in CELL:
			for x in CELL:
				if atlas.get_pixel(cell * CELL + x, y).a > 0.0:
					pixels.append(Vector2i(x, y))
		footprints.append(pixels)
		_patches.append([])

	# A few loose leaves have blown as far as the crossroads.
	for point in DRIFTS:
		_place(point, rng.randi_range(0, 1), rng.randf() < 0.5, footprints, water, mud)
	for root: Vector2 in trees:
		var shedding := root in sparse
		var near := Vector2i(rng.randi_range(-16, 16), rng.randi_range(12, 20))
		_place(Vector2i(root) + near, 3 if shedding else 2, rng.randf() < 0.5, footprints, water, mud)
		var count := rng.randi_range(4, 6) if shedding else rng.randi_range(2, 3)
		var phase := rng.randf() * TAU
		for i in count:
			var angle := phase + i * TAU / count + rng.randf_range(-0.2, 0.2)
			var reach := rng.randf_range(30, 69)
			var wind := Vector2(13, 12)
			var offset := Vector2.from_angle(angle) * reach * Vector2(1, 0.64)
			var cell := rng.randi_range(0, 2 if shedding and reach < 53 else 1)
			_place(Vector2i(root + offset + wind), cell, rng.randf() < 0.5, footprints, water, mud)
	queue_redraw()


func _place(center: Vector2i, cell: int, flip: bool, footprints: Array, water: Image, mud: Image) -> void:
	var corner := center - Vector2i(16, 16)
	if not Rect2i(Vector2i.ZERO, water.get_size()).encloses(Rect2i(corner, Vector2i(CELL, CELL))):
		return
	for p: Vector2i in footprints[cell]:
		var x := corner.x + (CELL - 1 - p.x if flip else p.x)
		var y := corner.y + p.y
		if water.get_pixel(x, y).r > 0.5 or mud.get_pixel(x, y).r > 0.5:
			return
	_patches[cell].append(Rect2(corner.x, corner.y, -CELL if flip else CELL, CELL))


func _draw() -> void:
	# Godot caches these atlas draws until the ground is populated again.
	for cell in _patches.size():
		var source := Rect2(cell * CELL, 0, CELL, CELL)
		for patch: Rect2 in _patches[cell]:
			draw_texture_rect_region(ATLAS, patch, source)
