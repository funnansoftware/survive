## Export the sample, animation sheets and static PNGs without adding duplicate
## textures to the project. Run after importing the project in Godot.
extends SceneTree

const HUD := preload("res://world/pack_hud.gd")
const Initiative := preload("res://world/initiative_hud.gd")
const Art := preload("res://actors/hero_art.gd")
const DEST := "res://dist/Survive-Field-Kit.zip"
const PREVIEW := """config_version=5

[application]
config/name="Survive Field Kit"
run/main_scene="res://examples/field_sample.tscn"

[display]
window/size/viewport_width=480
window/size/viewport_height=270
window/size/window_width_override=1440
window/size/window_height_override=810
window/stretch/mode="viewport"

[rendering]
renderer/rendering_method="gl_compatibility"
textures/canvas_textures/default_texture_filter=0
"""

var zip := ZIPPacker.new()
var error := OK


func _initialize() -> void:
	error = DirAccess.make_dir_recursive_absolute(DEST.get_base_dir())
	if error == OK:
		error = zip.open(DEST)
	if error == OK:
		_pack()
		var result := zip.close()
		if error == OK:
			error = result
	if error != OK:
		push_error("Field kit export failed: " + error_string(error))
		quit(1)
		return
	print(ProjectSettings.globalize_path(DEST))
	quit()


func _write(path: String, bytes: PackedByteArray) -> void:
	if error != OK:
		return
	if bytes.is_empty():
		push_error("Empty file: " + path)
		error = ERR_FILE_CORRUPT
		return
	error = zip.start_file(path)
	if error == OK:
		error = zip.write_file(bytes)
	if error == OK:
		error = zip.close_file()


func _pack() -> void:
	_write("LICENSE", FileAccess.get_file_as_bytes("res://LICENSE"))
	_write("NOTICE", "Required Notice: Copyright (c) 2026 Funnan Software.\n".to_utf8_buffer())
	_write("README.md", FileAccess.get_file_as_bytes("res://examples/README.md"))
	_write("Godot/project.godot", PREVIEW.to_utf8_buffer())
	_write("Godot/examples/field_sample.tscn", FileAccess.get_file_as_bytes("res://examples/field_sample.tscn"))
	for asset in ["art/actors/traveller", "art/props/scenery", "art/tiles/terrain"]:
		for extension in [".png", ".tres"]:
			_write("Godot/" + asset + extension, FileAccess.get_file_as_bytes("res://" + asset + extension))

	for file in ["fighter.png", "boar.png", "silver_wolf.png", "dusk_wolf.png"]:
		_write("Godot/art/actors/" + file, FileAccess.get_file_as_bytes("res://art/actors/" + file))
	_write("Godot/art/actors/stealth.png", Art.new().bake_stealth().save_png_to_buffer())
	for file in ["items.png", "broken_rail.png", "hunt.png"]:
		_write("Godot/art/forage/" + file, FileAccess.get_file_as_bytes("res://art/forage/" + file))
	_pack_east_road()
	for file in ["supplies.png", "settings.png", "fighter.png", "initiative.png", "wolves.png", "dice.png", "frames.png", "vines.png", "field.png", "field.fnt"]:
		_write("Godot/art/ui/" + file, FileAccess.get_file_as_bytes("res://art/ui/" + file))
	_pack_themes()
	var items := preload("res://art/forage/items.png").get_image()
	var names := ["stick", "stone", "mushroom", "berries", "cattail", "backpack", "hammer"]
	var icons := preload("res://art/ui/supplies.png").get_image()
	for x in names.size():
		var icon := icons.get_region(Rect2i(x * 16, 0, 16, 16))
		_write("Individual/ui/%s.png" % names[x], icon.save_png_to_buffer())
	var settings := HUD.SETTINGS_ICONS.get_image()
	var gear := settings.get_region(Rect2i(0, 0, 24, 24))
	_write("Individual/ui/settings_gear.png", gear.save_png_to_buffer())
	var eyes := HUD._eye_icons().get_image()
	_write("Godot/art/ui/sneak.png", eyes.save_png_to_buffer())
	for i in 2:
		var icon := eyes.get_region(Rect2i(i * 24, 0, 24, 24))
		_write("Individual/ui/sneak_%s.png" % ("off" if i == 0 else "on"), icon.save_png_to_buffer())
	var sounds := ["master", "rain", "effects"]
	for i in sounds.size():
		var sprite := settings.get_region(Rect2i(24 + 16 * i, 0, 16, 16))
		_write("Individual/ui/volume_%s.png" % sounds[i], sprite.save_png_to_buffer())
	var fighter := HUD.FIGHTER_ICONS.get_image()
	var portrait := fighter.get_region(Rect2i(0, 0, 24, 24))
	_write("Individual/ui/fighter_portrait.png", portrait.save_png_to_buffer())
	var wolves := Initiative.Wolf.FACES.get_image()
	for row in 2:
		var wolf := "silver_wolf" if row == 0 else "dusk_wolf"
		var face := wolves.get_region(Rect2i(0, row * 24, 24, 24))
		var small := wolves.get_region(Rect2i(24, row * 24, 18, 18))
		_write("Individual/ui/%s_portrait.png" % wolf, face.save_png_to_buffer())
		_write("Individual/ui/%s_small.png" % wolf, small.save_png_to_buffer())
	var initiative := Initiative.SHEET.get_image()
	var order_icons := {
		"boar_portrait": Initiative.BOAR, "boar_small": Initiative.SMALL_BOAR,
		"fighter_small": Initiative.SMALL_FIGHTER, "turn_arrow": Initiative.ARROW,
		"health_finial": Initiative.FINIAL,
	}
	for key in order_icons:
		var symbol := initiative.get_region(Rect2i(order_icons[key]))
		_write("Individual/ui/%s.png" % key, symbol.save_png_to_buffer())
	var symbols := ["attack", "heart", "feather", "hourglass", "boot", "tracks", "d20"]
	for i in symbols.size():
		var symbol := fighter.get_region(Rect2i(24 + 16 * i, 0, 16, 16))
		_write("Individual/ui/fighter_%s.png" % symbols[i], symbol.save_png_to_buffer())
	var hunt := preload("res://art/forage/hunt.png").get_image()
	var supplies := ["raw_meat", "hide", "bone", "roast", "stew", "hide_cloak"]
	for i in supplies.size():
		var icon := hunt.get_region(Rect2i(i * 24, 0, 24, 24))
		var small := hunt.get_region(Rect2i(i * 16, 24, 16, 16))
		_write("Individual/forage/%s_icon.png" % supplies[i], icon.save_png_to_buffer())
		_write("Individual/ui/%s_small.png" % supplies[i], small.save_png_to_buffer())
	var rows := ["icon", "field", "gathered"]
	for y in rows.size():
		for x in (names.size() if y == 0 else 5):
			var cell := items.get_region(Rect2i(x * 24, y * 24, 24, 24))
			_write("Individual/forage/%s_%s.png" % [names[x], rows[y]], cell.save_png_to_buffer())

	for tiles: TileSet in [preload("res://art/props/scenery.tres"), preload("res://art/tiles/terrain.tres")]:
		var atlas: TileSetAtlasSource = tiles.get_source(0)
		var image := atlas.texture.get_image()
		for i in atlas.get_tiles_count():
			var coord := atlas.get_tile_id(i)
			var data := atlas.get_tile_data(coord, 0)
			var name: String
			if data.terrain < 0:
				name = "scenery/" + str(data.get_custom_data("prop"))
			else:
				var material := tiles.get_terrain_name(data.terrain_set, data.terrain).to_lower()
				name = "terrain/%s/%s_%02d_%02d" % [material, material, coord.x, coord.y]
			var region := atlas.get_tile_texture_region(coord)
			_write("Individual/" + name + ".png", image.get_region(region).save_png_to_buffer())


func _pack_east_road() -> void:
	for asset in ["grove/fir1", "grove/fir2", "grove/willow1", "grove/willow2",
			"props/fen_sign", "props/fen_beacon", "props/fen_bridge"]:
		var path := "art/%s.png" % asset
		var bytes := FileAccess.get_file_as_bytes("res://" + path)
		_write("Godot/" + path, bytes)
		var name := "Individual/scenery/" + path.get_file()
		match asset:
			"props/fen_bridge":
				var bridge := preload("res://art/props/fen_bridge.png").get_image()
				_write(name, bridge.get_region(Rect2i(0, 0, 256, 80)).save_png_to_buffer())
				_write("Individual/scenery/fen_bridge_broken.png", bridge.get_region(Rect2i(0, 80, 256, 80)).save_png_to_buffer())
			"props/fen_beacon":
				var beacon := preload("res://art/props/fen_beacon.png").get_image()
				_write(name, beacon.get_region(Rect2i(0, 0, 64, 80)).save_png_to_buffer())
				_write("Individual/scenery/fen_beacon_lit.png", beacon.get_region(Rect2i(64, 0, 64, 80)).save_png_to_buffer())
			_:
				_write(name, bytes)


func _pack_themes() -> void:
	var borders := {
		"pack": HUD.PACK_VINES, "task": HUD.GOAL_VINES, "action": HUD.ACTION_VINES,
		"backpack": HUD.BAG_VINES, "notice_left": HUD.LEFT_VINES, "notice_right": HUD.RIGHT_VINES,
	}
	var vines := HUD.VINES.get_image()
	var frames := HUD.FRAMES.get_image()
	for row in HUD.THEMES.size():
		var folder := "Individual/ui/%s/" % HUD.THEMES[row].to_lower()
		for key in borders:
			var area := Rect2i(borders[key])
			area.position.y += row * HUD.VINE_ROW
			_write(folder + key + "_vines.png", vines.get_region(area).save_png_to_buffer())
		for key in HUD.Frame:
			var tile := Rect2i(HUD.Frame[key] * 32, row * 32, 32, 32)
			_write(folder + key.to_lower() + ".png", frames.get_region(tile).save_png_to_buffer())
