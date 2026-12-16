extends Node2D

signal tree_felled

const TREES := [
	preload("res://art/grove/tree1.png"),
	preload("res://art/grove/tree2.png"),
	preload("res://art/grove/tree3.png"),
	preload("res://art/grove/tree4.png"),
]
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
const GROVE := [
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
	litter.populate(GROVE, SPARSE, water, mud)
	for point: Vector2 in GROVE:
		# Keep the seeded draws stable for the surrounding bushes and grasses.
		var style := rng.randi_range(0, 2)
		var sparse := point in SPARSE
		if sparse:
			style = 3
		var tree := _prop(TREES[style], point, Vector2(20, 10), rng.randf() < 0.3) as FieldTree
		tree.material = _canopy
		tree.crown_shadow = shadow(self, point + Vector2(7, -2), 35 if sparse else 47, 13)
		trees.append(tree)
		shadow(self, point, 22, 6)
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

	# Reeds grow on the far banks of pools, keeping the walking surface visible.
	for i in 5200:
		var x := rng.randi_range(12, water.get_width()-13)
		var y := rng.randi_range(22, water.get_height()-13)
		if water.get_pixel(x, y).r > 0.5 or mud.get_pixel(x, y).r > 0.5:
			continue
		if water.get_pixel(x, y+10).r > 0.5 or mud.get_pixel(x, y+10).r > 0.5:
			_plant(REEDS[rng.randi_range(0, 2)], Vector2(x, y))

	var meadow := preload("res://art/field/meadow.png").get_image()
	for i in 160:
		var cx := rng.randi_range(30, meadow.get_width()-31)
		var cy := rng.randi_range(24, meadow.get_height()-15)
		for j in rng.randi_range(2, 4):
			var x := cx + j * 12 - 18
			var y := cy + rng.randi_range(-6, 6)
			if meadow.get_pixel(x, y).r > 0.5:
				_plant(GRASS[rng.randi_range(0, 2)], Vector2(x, y))


func _plant(texture: Texture2D, point: Vector2) -> void:
	if point.distance_squared_to(_player.position) < 28 * 28:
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
