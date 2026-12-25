extends RefCounted
## The ruined cottage is a fixed landmark. Only confirmed work changes the
## world. The preview shares the art, but never creates collision or storage.
const Pack := preload("res://world/inventory.gd")
const Item := Pack.Item
const BASE := preload("res://art/homestead/base.png")
const FRONT := preload("res://art/homestead/front.png")
const ROOF := preload("res://art/homestead/roof.png")
const BOX := preload("res://art/homestead/chest.png")
const COT := preload("res://art/homestead/bed.png")

enum Stage { RUIN, FOUNDATION, WALLS, DOOR, ROOF, CHEST, BED }
enum Action { NONE, BUILD, STORE, REST }
const CENTER := Vector2(736, 240)
const SITE := Rect2(CENTER - Vector2(64, 40), Vector2(128, 80))
const ENTRY := CENTER + Vector2(0, 38)
const REACH := 36.0
const WORK := [
	{title="Foundation", cost={Item.STONE: 2}, hint="Set the stones and lay the floor."},
	{title="Timber walls", cost={Item.TIMBER: 3}, hint="Raise the walls around the floor."},
	{title="Front door", cost={Item.TIMBER: 1}, hint="Walk up to the door to open it."},
	{title="Roof", cost={Item.TIMBER: 2, Item.CATTAIL: 3}, hint="A dry shelter in the rain."},
	{title="Storage chest", cost={Item.TIMBER: 2}, hint="Choose a side for the chest."},
	{title="Bed", cost={Item.TIMBER: 1, Item.CATTAIL: 2}, hint="Rest at home without a fire."},
]
# Geometry is shared by movement, the combat grid, sight and site checks.
const WALLS := [
	Rect2(-64, -40, 128, 6), Rect2(-64, -34, 6, 68), Rect2(58, -34, 6, 68),
	Rect2(-64, 34, 48, 6), Rect2(16, 34, 48, 6),
]
const BOX_SIZE := Vector2(28, 16)
const BED_SIZE := Vector2(28, 30)

var stage := Stage.RUIN
var chest := Pack.new()
var chest_right := false
var complete: bool:
	get: return stage == Stage.BED
var _field: Node2D
var _base := Sprite2D.new()
var _front := Sprite2D.new()
var _roof := Sprite2D.new()
var _box := Sprite2D.new()
var _bed := Sprite2D.new()
var _preview := false
var _right := false
var _inside := false
var _last_feet := Vector2.INF
var _lamp := PointLight2D.new()


func _init(field: Node2D) -> void:
	_field = field
	var scenery = field.get_node("Scenery")
	# Leave the seed sequence and harvest keys entirely intact.
	for plant in scenery._plants:
		if SITE.has_point(plant.position) and plant not in scenery.cattails:
			plant.hide()
	_sprite(_base, BASE, -35, 4)
	_sprite(_front, FRONT, 38, 2)
	_sprite(_roof, ROOF, 39)
	_sprite(_box, BOX, 0)
	_sprite(_bed, COT, 0)
	_lamp.texture = scenery._radial(Color("ffbb70"), 0.25)
	_lamp.texture_scale = 2.4
	_lamp.position = CENTER
	_lamp.height = 56
	_lamp.energy = 0.68
	field.get_node("Actors").add_child(_lamp)
	_appearance()


func _sprite(sprite: Sprite2D, texture: Texture2D, sort_y: int, frames := 1) -> void:
	sprite.texture = texture
	sprite.hframes = frames
	sprite.position = CENTER + Vector2(0, sort_y)
	sprite.offset.y = -sort_y
	_field.get_node("Actors").add_child(sprite)


static func furniture_position(bed: bool, right: bool) -> Vector2:
	return CENTER + Vector2(34 if right != bed else -34, -12)


func sheltered(point: Vector2) -> bool:
	return stage >= Stage.ROOF and SITE.has_point(point)


func at_bed() -> bool:
	return complete and sheltered(_field.player.position) and _field.player.position.distance_to(_bed.position) <= REACH


func can_build_here() -> bool:
	var offset: Vector2 = _field.player.position - ENTRY
	return not complete and absf(offset.x) <= 24 and absf(offset.y) <= 33


func action() -> Action:
	var feet: Vector2 = _field.player.position
	if stage >= Stage.CHEST and sheltered(feet):
		var box_distance := feet.distance_to(_box.position)
		if at_bed() and feet.distance_to(_bed.position) < box_distance:
			return Action.REST
		if box_distance <= REACH:
			return Action.STORE
	return Action.BUILD if can_build_here() else Action.NONE


func anchor(verb: Action) -> Vector2:
	match verb:
		Action.STORE: return _box.position
		Action.REST: return _bed.position
	return ENTRY


func show_goal() -> bool:
	# Keep the original fence and east road tasks until the player discovers
	# the site or lights the beacon. Leaving Rainfield restores the east task.
	var feet: Vector2 = _field.player.position
	return not complete and (SITE.grow(48).has_point(feet) or _field.trail.lit
		or (stage > Stage.RUIN and feet.x < _field.trail.WOOD))


func preview(enabled: bool, right: bool = false) -> void:
	_preview = enabled and not complete
	_right = right if _preview and stage == Stage.ROOF else chest_right
	_appearance()


func _appearance() -> void:
	var shown := int(stage) + int(_preview)
	_base.frame = mini(shown, Stage.DOOR)
	_front.frame = int(shown >= Stage.DOOR)
	_box.position = furniture_position(false, _right)
	_bed.position = furniture_position(true, _right)
	_box.visible = shown >= Stage.CHEST
	_bed.visible = shown >= Stage.BED
	_front.visible = shown >= Stage.WALLS
	_roof.visible = shown >= Stage.ROOF
	_lamp.enabled = stage >= Stage.ROOF
	var ghost := Color("c7fffacc") if _preview else Color.WHITE
	_base.self_modulate = ghost if shown <= Stage.WALLS else Color.WHITE
	_front.self_modulate = ghost if shown <= Stage.DOOR else Color.WHITE
	_roof.self_modulate = ghost if shown == Stage.ROOF else Color.WHITE
	_box.self_modulate = ghost if shown == Stage.CHEST else Color.WHITE
	_bed.self_modulate = ghost if shown == Stage.BED else Color.WHITE
	advance(1.0)


func advance(delta: float) -> void:
	var feet: Vector2 = _field.player.position
	if feet != _last_feet:
		# Leaving a prompt can happen while the camera is stationary.
		var nearby := SITE.grow(100)
		if nearby.has_point(feet) or nearby.has_point(_last_feet):
			_field.hud.queue_redraw()
		_last_feet = feet
	var p := feet - CENTER
	var entering := absf(p.x) <= 16 and p.y >= 34 and p.y < 49
	var interior := absf(p.x) < 58 and p.y > -34 and p.y < 34
	var reveal := stage >= Stage.WALLS and (interior or entering)
	if _preview:
		reveal = stage >= Stage.ROOF
	# Fade the high edge behind the player too, even on the far side of the wall.
	var behind := absf(p.x) < 72 and p.y >= -82 and p.y <= -34
	var opacity := 0.32 if behind else 1.0
	_base.modulate.a = move_toward(_base.modulate.a, opacity, delta * 8)
	_front.modulate.a = move_toward(_front.modulate.a, 0.0 if reveal else opacity, delta * 8)
	_roof.modulate.a = _front.modulate.a
	var inside := sheltered(feet)
	if inside != _inside:
		_inside = inside
		_field.get_node("Audio").set_sheltered(inside)


func _add_geometry(step: int) -> void:
	var scenery = _field.get_node("Scenery")
	if step == Stage.WALLS:
		for wall: Rect2 in WALLS:
			scenery._block(_base, wall.size, CENTER + wall.get_center() - _base.position)
	elif step == Stage.CHEST:
		scenery._block(_box, BOX_SIZE, Vector2.ZERO)
	elif step == Stage.BED:
		scenery._block(_bed, BED_SIZE, Vector2.ZERO)


func _occupied(bounds: Rect2) -> bool:
	if bounds.grow(7).has_point(_field.player.position):
		return true
	for animal in _field.encounter.animals.values():
		if animal.body.visible and bounds.grow(14).has_point(animal.body.position):
			return true
	return false


func build_error(right: bool) -> String:
	if not can_build_here():
		return "Stand by the front step."
	if _field.encounter.active or _field.gathering.busy or _field.camp.resting > 0:
		return "Finish your action first."
	if stage == Stage.RUIN:
		# Players can have dropped supplies here before the cottage existed.
		for site in _field.gathering._sites:
			if site.dropped and SITE.grow(6).has_point(site.sprite.position):
				return "Pick up supplies in the ruins."
	if stage == Stage.FOUNDATION:
		for wall: Rect2 in WALLS:
			if _occupied(Rect2(CENTER + wall.position, wall.size)):
				return "Leave the walls clear."
	if stage in [Stage.ROOF, Stage.CHEST]:
		var bed := stage == Stage.CHEST
		var size := BED_SIZE if bed else BOX_SIZE
		var point := furniture_position(bed, chest_right if bed else right)
		if _occupied(Rect2(point - size / 2, size)):
			return "Leave the furniture clear."
	if not _field.gathering.pack.has_materials(WORK[stage].cost):
		return "Gather the missing supplies."
	return ""


func build(right: bool) -> bool:
	if build_error(right) or not _field.gathering.pack.consume(WORK[stage].cost):
		return false
	if stage == Stage.ROOF:
		chest_right = right
	stage = Stage.values()[stage + 1]
	preview(false)
	_add_geometry(stage)
	_field.encounter._update_sight()
	_field.get_node("Audio").repair()
	_field.save.request()
	_field.hud.queue_redraw()
	return true


func snapshot() -> Dictionary:
	return {stage=stage, chest_right=chest_right, chest=chest.snapshot()}


static func valid_snapshot(data: Dictionary) -> bool:
	if not data.get("stage") is int or data.stage not in Stage.values() or not data.get("chest_right") is bool:
		return false
	if not data.get("chest") is Dictionary or not Pack.valid_snapshot(data.chest):
		return false
	if data.chest.equipped != -1 or data.chest.get("cloak_equipped", false):
		return false
	return data.stage >= Stage.CHEST or (not data.chest_right and data.chest.slots.count(null) == Pack.CAPACITY)


func restore(data: Dictionary) -> void:
	stage = data.stage
	chest_right = data.chest_right
	chest.restore(data.chest)
	preview(false)
	for step in range(1, stage + 1):
		_add_geometry(step)
