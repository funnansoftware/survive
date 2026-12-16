## Pack the original sprites into a paintable scenery layer. Run after the PNGs
## have been imported. The four groups in each plant are simultaneous layers.
extends SceneTree

const SHEET := "res://art/props/scenery.png"
const TILES := "res://art/props/scenery.tres"
const CELL := Vector2i(32, 32)
const GRID := Vector2i(16, 6)

var sheet := Image.create(GRID.x * CELL.x, GRID.y * CELL.y, false, Image.FORMAT_RGBA8)
var tiles := TileSet.new()
var source := TileSetAtlasSource.new()


func _initialize() -> void:
	tiles.tile_size = CELL
	tiles.add_custom_data_layer()
	tiles.set_custom_data_layer_name(0, "prop")
	tiles.set_custom_data_layer_type(0, TYPE_STRING)
	tiles.add_physics_layer()
	source.resource_scene_unique_id = "Scenery"
	source.texture_region_size = CELL
	var texture := ImageTexture.create_from_image(sheet)
	texture.resource_path = SHEET
	source.texture = texture
	tiles.add_source(source, 0)

	for i in 4:
		_pack("grove/tree%d" % (i + 1), Rect2i(i * 4, 0, 4, 4), Vector2(20, 10))
	for i in 3:
		_pack("field/rail%d" % i, Rect2i(i * 3, 4, 3, 1), Vector2(94, 5))
		_pack("field/reeds%d" % i, Rect2i(4 + i, 5, 1, 1), Vector2.ZERO, 4)
		_pack("field/tall%d" % i, Rect2i(7 + i, 5, 1, 1), Vector2.ZERO, 4)
	for i in 2:
		_pack("grove/bush%d" % (i + 1), Rect2i(i * 2, 5, 2, 1))
	_pack("field/lantern", Rect2i(10, 4, 2, 2), Vector2(8, 6))
	var leaves := preload("res://art/grove/leaves.png").get_image()
	for i in 4:
		var patch := leaves.get_region(Rect2i(Vector2i(i * CELL.x, 0), CELL))
		_tile("leaves%d" % (i + 1), patch, Rect2i(12 + i, 4, 1, 1))

	var error := sheet.save_png(SHEET)
	if error == OK:
		texture.update(sheet)
		error = ResourceSaver.save(tiles, TILES)
	if error != OK:
		push_error("Failed to export scenery: " + error_string(error))
		quit(1)
		return
	quit()


func _pack(path: String, rect: Rect2i, collision := Vector2.ZERO, layers := 1) -> void:
	var sprite := (load("res://art/" + path + ".png") as Texture2D).get_image()
	_tile(path.get_file(), sprite, rect, collision, layers)


func _tile(prop: String, sprite: Image, rect: Rect2i, collision := Vector2.ZERO, layers := 1) -> void:
	var size := sprite.get_size() / Vector2i(layers, 1)
	var padding := rect.size * CELL - size
	assert(padding.x >= 0 and padding.y >= 0, "Sprite exceeds its slot: " + prop)
	var dst := rect.position * CELL + Vector2i(padding.x >> 1, padding.y)
	for layer in layers:
		sheet.blend_rect(sprite, Rect2i(Vector2i(layer * size.x, 0), size), dst)
	source.create_tile(rect.position, rect.size)
	var data := source.get_tile_data(rect.position, 0)
	data.set_custom_data("prop", prop)
	# Place the root of any size sprite at the center of its map cell.
	data.texture_origin = Vector2i(0, (rect.size.y * CELL.y) >> 1)
	if collision != Vector2.ZERO:
		var half := collision * 0.5
		data.add_collision_polygon(0)
		data.set_collision_polygon_points(0, 0, PackedVector2Array([
			-half, Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)
		]))
