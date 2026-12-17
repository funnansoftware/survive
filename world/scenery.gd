extends Node2D

signal tree_felled

const Regions := preload("res://world/regions.gd")
const WEST_TREES := [
	preload("res://art/grove/tree1.png"),
	preload("res://art/grove/tree2.png"),
	preload("res://art/grove/tree3.png"),
	preload("res://art/grove/tree4.png"),
]
const FIRS := [preload("res://art/grove/fir1.png"), preload("res://art/grove/fir2.png")]
const WILLOWS := [preload("res://art/grove/willow1.png"), preload("res://art/grove/willow2.png")]
const TREES := WEST_TREES + FIRS + WILLOWS
const BUSHES := [preload("res://art/grove/bush1.png"), preload("res://art/grove/bush2.png")]
const FENCES := [
	preload("res://art/field/rail0.png"),
	preload("res://art/field/rail1.png"),
	preload("res://art/field/rail2.png"),
]
const LAMP := preload("res://art/field/lantern.png")
const REEDS := [
	preload("res://art/field/reeds0.png"),
	preload("res://art/field/reeds1.png"),
	preload("res://art/field/reeds2.png")
]
const GRASS := [
	preload("res://art/field/tall0.png"),
	preload("res://art/field/tall1.png"),
	preload("res://art/field/tall2.png")
]
# Trunk positions leave the wheel ruts and the center of the crossroads open.
const WEST_GROVE := [
	Vector2(522,409), Vector2(464,388), Vector2(560,357), Vector2(602,322),
	Vector2(849,367), Vector2(895,325), Vector2(992,341),
	Vector2(937,581), Vector2(983,566), Vector2(900,631), Vector2(546,671),
	Vector2(500,632), Vector2(452,610), Vector2(580,620), Vector2(808,812),
	Vector2(62,186), Vector2(101,139), Vector2(158,137), Vector2(424,129),
	Vector2(324,301), Vector2(357,347), Vector2(411,386), Vector2(70,322),
	Vector2(145,345), Vector2(443,293), Vector2(496,264), Vector2(658,136),
	Vector2(826,178), Vector2(892,156), Vector2(996,171), Vector2(1032,128),
	Vector2(1120,270), Vector2(1173,246), Vector2(1387,139), Vector2(1331,181),
	Vector2(150,534), Vector2(102,554), Vector2(56,600), Vector2(89,787),
	Vector2(235,846), Vector2(331,762), Vector2(438,755), Vector2(530,731),
	Vector2(1108,558), Vector2(1060,535), Vector2(982,762), Vector2(1039,728),
	Vector2(1073,815), Vector2(1340,662), Vector2(1393,585), Vector2(1277,569),
	Vector2(1251,520), Vector2(1379,490), Vector2(1305,291), Vector2(1380,245),
]
# Fixed roots give every cut and stump a stable identity across saves.
const FIR_ROOTS := [
	Vector2(1468,124), Vector2(1510,153), Vector2(1550,122), Vector2(1751,154),
	Vector2(1778,117), Vector2(1817,157), Vector2(1921,118), Vector2(1953,164),
	Vector2(2019,127), Vector2(2112,217), Vector2(2168,236), Vector2(1460,228),
	Vector2(1540,242), Vector2(1625,262), Vector2(1665,281), Vector2(1697,209),
	Vector2(1705,307), Vector2(1720,356), Vector2(1795,310), Vector2(1832,366),
	Vector2(1880,424), Vector2(1892,350), Vector2(1931,389), Vector2(1971,362),
	Vector2(2052,310), Vector2(2092,329), Vector2(2125,368), Vector2(1488,448),
	Vector2(1514,505), Vector2(1582,473), Vector2(1625,500), Vector2(1688,531),
	Vector2(1734,554), Vector2(1795,585), Vector2(1847,676), Vector2(1946,595),
	Vector2(2019,572), Vector2(2051,609), Vector2(2122,551), Vector2(1485,671),
	Vector2(1544,646), Vector2(1554,708), Vector2(1634,780), Vector2(1682,745),
	Vector2(1760,811), Vector2(1810,764), Vector2(1914,846), Vector2(1975,793),
	Vector2(2015,823), Vector2(2117,704), Vector2(2161,760),
]
const WILLOW_ROOTS := [
	Vector2(2242,152), Vector2(2327,184), Vector2(2478,173), Vector2(2518,156),
	Vector2(2707,199), Vector2(2886,123), Vector2(2252,359), Vector2(2288,314),
	Vector2(2386,270), Vector2(2583,309), Vector2(2767,309), Vector2(2881,286),
	Vector2(2215,590), Vector2(2391,563), Vector2(2557,615), Vector2(2626,623),
	Vector2(2910,560), Vector2(2271,786), Vector2(2343,759), Vector2(2642,767),
	Vector2(2730,788), Vector2(2799,764),
]
const GROVE := WEST_GROVE + FIR_ROOTS + WILLOW_ROOTS
# Trees that have begun shedding, mostly on the outer edges of stands.
const SPARSE := [
	Vector2(522,409), Vector2(849,367), Vector2(900,631), Vector2(580,620),
	Vector2(101,139), Vector2(357,347), Vector2(145,345), Vector2(658,136),
	Vector2(996,171), Vector2(1173,246), Vector2(150,534), Vector2(331,762),
	Vector2(1060,535), Vector2(1039,728), Vector2(1340,662), Vector2(1305,291),
]
const LAMP_CENTER := Vector2(17, -15)
const LAMP_RADIUS := Vector2i(62, 53)
const LANTERNS := [
	Vector2(629,389), Vector2(1120,403), Vector2(542,163),
	Vector2(263,430), Vector2(722,630), Vector2(1207,720), Vector2(139,769),
	Vector2(1580,282), Vector2(2050,374), Vector2(2368,371), Vector2(2676,371),
]
const RAILS := [
	Vector2(574,397), Vector2(868,358), Vector2(950,524),
	Vector2(165,490), Vector2(452,157), Vector2(1090,374), Vector2(990,545),
	Vector2(792,623), Vector2(815,173), Vector2(475,735), Vector2(373,741),
	Vector2(135,696), Vector2(1291,719), Vector2(1378,720),
]

const LeafLitter := preload("res://world/leaf_litter.gd")
const Plant := preload("res://world/plant.gd")
const FieldTree := preload("res://world/tree.gd")

var _plants: Array[Plant] = []
var cattails: Array[Plant] = []
var trees: Array[Sprite2D] = []
var west_fence: Sprite2D
var _wind := ShaderMaterial.new()
var _canopy := ShaderMaterial.new()
var _feet := PackedVector2Array()
var _lights: Array[Sprite2D] = []
var _pools: Array[PointLight2D] = []
var _player: Node2D
var _actors: Node2D
var _mirrors: Node2D
var _mirror_material: ShaderMaterial
var _motes := Node2D.new()
var _bloom: GradientTexture2D
var _shadow: Texture2D
var _clock := 0.0
@onready var _encounter := $"../Encounter"


func populate(actors: Node2D, mirrors: Node2D, mirror_material: ShaderMaterial,
		litter: LeafLitter) -> void:
	_actors = actors
	_player = actors.get_node("Player")
	_mirrors = mirrors
	_mirror_material = mirror_material
	_shadow = _radial(Color("10191dbd"), 0.46)
	var glow := _radial(Color("ff981da0"), 0.0)
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	additive.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	var light := _radial(Color("ffb964"), 0.16)
	light.width = 2 * LAMP_RADIUS.x
	light.height = 2 * LAMP_RADIUS.y
	var rng := RandomNumberGenerator.new()
	rng.seed = 347
	_canopy.shader = preload("res://world/canopy.gdshader")
	_feet.resize(4) # Fighter plus three animals, matching the canopy shader.
	var water := preload("res://art/field/water.png").get_image()
	var mud := preload("res://art/field/mud.png").get_image()
	litter.populate(WEST_GROVE + WILLOW_ROOTS, SPARSE, water, mud)
	for point: Vector2 in WEST_GROVE:
		# Keep the seeded draws stable for the surrounding bushes and grasses.
		var style := rng.randi_range(0, 2)
		var sparse := point in SPARSE
		if sparse:
			style = 3
		_tree(WEST_TREES[style], point, rng.randf() < 0.3, sparse)
		for side in [-1, 1]:
			var base := point + Vector2(rng.randi_range(18, 34) * side, rng.randi_range(-12, 5))
			_prop(BUSHES[rng.randi_range(0, 1)], base)
			shadow(self, base, 18, 4)
	for point: Vector2 in RAILS:
		var rail := FENCES[rng.randi_range(0, 2)] as Texture2D
		if point == RAILS[0]:
			west_fence = _prop(preload("res://art/forage/broken_rail.png"), point)
			for side in [-1, 1]:
				_block(west_fence, Vector2(26, 5), Vector2(34 * side, 0))
		else:
			_prop(rail, point, Vector2(94, 5))
		shadow(self, point, 55, 5)
	for point: Vector2 in LANTERNS:
		var lamp := _prop(LAMP, point, Vector2(8, 6))
		shadow(self, point, 18, 5)
		var halo := Sprite2D.new()
		halo.texture = glow
		halo.material = additive
		halo.position = Vector2(19, -33)
		lamp.add_child(halo)
		_lights.append(halo)
		var pool := PointLight2D.new()
		pool.position = LAMP_CENTER
		pool.texture = light
		pool.height = 50.0
		lamp.add_child(pool)
		_pools.append(pool)
	_grow_plants(rng, water, mud)
	_grow_east(water, mud)
	_bloom = _radial(Color("c9ff5278"), 0.08)
	_motes.material = additive
	add_child(_motes)
	_motes.draw.connect(_draw_motes)


func _tree(texture: Texture2D, point: Vector2, flipped: bool, sparse := false) -> void:
	var tree := _prop(texture, point, Vector2(20, 10), flipped) as FieldTree
	tree.material = _canopy
	tree.crown_shadow = shadow(self, point + Vector2(7, -2), 35 if sparse else 47, 13)
	trees.append(tree)
	shadow(self, point, 22, 6)


func set_lamps(strength: float) -> void:
	for pool in _pools:
		pool.enabled = strength > 0
		pool.energy = strength * 1.45


func _grow_plants(rng: RandomNumberGenerator, water: Image, mud: Image) -> void:
	_wind.shader = preload("res://world/wind.gdshader")
	# A passable bank west of the crossroads.
	_plant(REEDS[0], Vector2(598, 467))
	_plant(REEDS[2], Vector2(610, 469))
	_plant(REEDS[1], Vector2(622, 472))
	_plant(GRASS[1], Vector2(588, 441))
	_plant(GRASS[0], Vector2(599, 433))
	_plant(GRASS[2], Vector2(610, 435))
	_plant(GRASS[1], Vector2(620, 430))
	_plant(REEDS[2], Vector2(763, 435))
	_plant(REEDS[0], Vector2(777, 431))

	# Keep the original range and draw order. Saves identify harvested
	# cattails by position, so a wider map must never move a western plant.
	for i in 5200:
		var x := rng.randi_range(12, Regions.WOOD - 13)
		var y := rng.randi_range(22, water.get_height()-13)
		if water.get_pixel(x, y).r > 0.5 or mud.get_pixel(x, y).r > 0.5:
			continue
		if water.get_pixel(x, y+10).r > 0.5 or mud.get_pixel(x, y+10).r > 0.5:
			_plant(REEDS[rng.randi_range(0, 2)], Vector2(x, y))

	var meadow := preload("res://art/field/meadow.png").get_image()
	for i in 160:
		var cx := rng.randi_range(30, Regions.WOOD - 31)
		var cy := rng.randi_range(24, meadow.get_height()-15)
		for j in rng.randi_range(2, 4):
			var x := cx + j * 12 - 18
			var y := cy + rng.randi_range(-6, 6)
			if meadow.get_pixel(x, y).r > 0.5:
				_plant(GRASS[rng.randi_range(0, 2)], Vector2(x, y))


func _grow_east(water: Image, mud: Image) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2718
	for point: Vector2 in FIR_ROOTS + WILLOW_ROOTS:
		var fir := point in FIR_ROOTS
		var textures := FIRS if fir else WILLOWS
		_tree(textures[rng.randi_range(0, 1)], point, rng.randf() < 0.5)
		if rng.randf() < 0.32:
			continue
		var side := 1 if rng.randf() < 0.5 else -1
		var base := point + Vector2(rng.randi_range(18, 31) * side, rng.randi_range(-10, 4))
		if water.get_pixelv(Vector2i(base)).r > 0.5 or mud.get_pixelv(Vector2i(base)).r > 0.5:
			continue
		var bush := _prop(BUSHES[rng.randi_range(0, 1)], base)
		bush.self_modulate = Color("8fc6b9") if fir else Color("b7dfbe")
		shadow(self, base, 18, 4)

	# Irregular tufts frame the winding trail without covering the ruts.
	for point: Vector2 in [Vector2(1512,364), Vector2(1610,392), Vector2(1650,420),
			Vector2(1741,465), Vector2(1886,535), Vector2(1961,495), Vector2(2132,448),
			Vector2(2319,442), Vector2(2362,347), Vector2(2749,341), Vector2(2887,455)]:
		_plant(GRASS[2], point - Vector2(11, 1))
		_plant(GRASS[0], point + Vector2(0, 3))
		_plant(GRASS[1], point + Vector2(12, 0))

	# Gatherable reed beds on the approach to the crossing.
	_plant(REEDS[0], Vector2(2200, 440))
	_plant(REEDS[2], Vector2(2223, 442))
	_plant(REEDS[1], Vector2(2235, 442))
	_plant(REEDS[0], Vector2(2246, 442))

	var meadow := preload("res://art/field/meadow.png").get_image()
	# Cluster the reeds along banks so they part in clumps when crossed.
	for i in 1800:
		var x := rng.randi_range(Regions.WOOD + 20, water.get_width() - 20)
		var y := rng.randi_range(24, water.get_height() - 16)
		if x > 2300 and absf(y - Regions.CROSSING.y) < 45:
			continue
		if water.get_pixel(x, y).r > 0.5 or mud.get_pixel(x, y).r > 0.5:
			continue
		if water.get_pixel(x, y + 9).r > 0.5:
			_plant(REEDS[rng.randi_range(0, 2)], Vector2(x, y))
			if meadow.get_pixel(x + 11, y).r > 0.5:
				_plant(REEDS[rng.randi_range(0, 2)], Vector2(x + 11, y))
		elif i < 54 and meadow.get_pixel(x, y).r > 0.5:
			for j in 3:
				var at := Vector2i(x + 12 * j - 12, y + rng.randi_range(-3, 3))
				if meadow.get_pixelv(at).r > 0.5:
					_plant(GRASS[rng.randi_range(0, 2)], Vector2(at))


func _plant(texture: Texture2D, point: Vector2) -> void:
	if point.distance_squared_to(_player.position) < 28 * 28:
		return
	if point.x >= Regions.WOOD:
		for tree in trees:
			if tree.position.distance_squared_to(point) < 16 * 16:
				return
	for other in _plants:
		if other.position.distance_squared_to(point) < 9 * 9:
			return
	var plant := Plant.new(texture)
	plant.position = point
	plant.material = _wind
	_actors.add_child(plant)
	_plants.append(plant)
	if texture in REEDS:
		cattails.append(plant)


func mend_fence() -> void:
	west_fence.texture = FENCES[0]
	_block(west_fence, Vector2(42, 5), Vector2.ZERO)


func hit_tree(tree: Sprite2D, direction: Vector2, felled: bool) -> void:
	if tree not in trees:
		return
	(tree as FieldTree).hit(direction, felled)
	if felled:
		trees.erase(tree)
		tree_felled.emit()


func _block(sprite: Sprite2D, size: Vector2, center: Vector2) -> void:
	var body := StaticBody2D.new()
	var hit := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = size
	hit.shape = shape
	hit.position = center
	body.add_child(hit)
	sprite.add_child(body)


func _prop(texture: Texture2D, point: Vector2, collision := Vector2.ZERO, flipped := false) -> Sprite2D:
	var sprite := FieldTree.new() if texture in TREES else Sprite2D.new()
	sprite.texture = texture
	sprite.flip_h = flipped
	sprite.position = point
	sprite.offset.y = -texture.get_height() / 2.0
	_actors.add_child(sprite)
	if collision != Vector2.ZERO:
		_block(sprite, collision, Vector2.ZERO)
	if texture not in BUSHES:
		var inverted := Sprite2D.new()
		inverted.texture = texture
		inverted.flip_h = flipped
		inverted.offset = sprite.offset
		inverted.position = point
		inverted.scale.y = -0.88
		inverted.material = _mirror_material
		_mirrors.add_child(inverted)
		if sprite is FieldTree:
			sprite.reflection = inverted
		if texture == preload("res://art/forage/broken_rail.png"):
			sprite.texture_changed.connect(func(): inverted.texture = sprite.texture)
	return sprite


func _radial(color: Color, core: float) -> GradientTexture2D:
	var texture := GradientTexture2D.new()
	texture.width = 64
	texture.height = 64
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.gradient = Gradient.new()
	texture.gradient.offsets = PackedFloat32Array([core, (core+1.0)/2.0, 1.0])
	texture.gradient.colors = PackedColorArray([color, Color(color, color.a*0.34), Color(color, 0.0)])
	return texture


func shadow(parent: Node, point: Vector2, width: float, height: float) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = _shadow
	sprite.position = point
	sprite.scale = Vector2(width, height) / 32.0
	parent.add_child(sprite)
	return sprite


func _physics_process(delta: float) -> void:
	var feet := _player.position
	for plant in _plants:
		if plant.visible:
			plant.brush(feet, delta)


func _process(delta: float) -> void:
	_clock += delta
	_motes.queue_redraw()
	for halo in _lights:
		var phase: float = _clock + halo.get_parent().position.x
		halo.scale = Vector2.ONE * (0.98 + 0.045 * sin(phase*4) + 0.03 * sin(phase*9))
	# Follow the actual sprites during steps. Unaware animals stay hidden.
	_feet[0] = _player.global_position
	var count := 1
	if _encounter.active:
		for id in _encounter.duel.enemies:
			_feet[count] = _encounter.body_for(id).global_position
			count += 1
	_canopy.set_shader_parameter("actor_feet", _feet)
	_canopy.set_shader_parameter("actor_count", count)


# Each patch owns one wandering mote, so the swarm stays anchored to the
# landscape as the camera moves. Draw only the patches currently in view.
func _draw_motes() -> void:
	var hour: float = get_parent().daylight.hour
	var evening := smoothstep(16.0, 18.0, hour) + 1.0 - smoothstep(5.0, 7.0, hour)
	var view := (get_canvas_transform().affine_inverse() * get_viewport_rect()).grow(22)
	for x in range(maxi(Regions.WOOD, floori(view.position.x / 60) * 60), ceili(view.end.x), 60):
		for y in range(floori(view.position.y / 48) * 48, ceili(view.end.y), 48):
			var bits := hash(Vector2i(x, y))
			var origin := Vector2(x + bits % 60, y + (bits >> 8) % 48)
			var firefly := origin.x >= Regions.FEN
			var phase := (bits >> 16) * 0.05
			var t := _clock * (0.65 + (bits % 41) * 0.01) + phase
			var pulse := 0.5 + 0.5 * sin(t * 1.74)
			var light := evening * pulse * pulse if firefly else 0.5 * (1.0 - evening) * pulse
			if light < 0.08:
				continue
			var at := (origin + Vector2(13 * sin(t), 7 * cos(t * 1.43))).round()
			if firefly:
				_motes.draw_texture_rect(_bloom, Rect2(at - Vector2(7, 7), Vector2(15, 15)), false,
					Color(1, 1, 1, light))
			_motes.draw_rect(Rect2(at, Vector2.ONE), Color(1.0, 1.0, 0.63, light))
