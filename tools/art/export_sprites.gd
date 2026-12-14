## Export the editor sample and individual PNGs without adding duplicate
## textures to the project. Run after importing the project in Godot.
extends SceneTree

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

	# Clip timing repeats some idle frames. Export each underlying pose once.
	var clips := preload("res://art/actors/traveller.tres")
	var sheet := preload("res://art/actors/traveller.png").get_image()
	for clip in clips.get_animation_names():
		var seen := {}
		for i in clips.get_frame_count(clip):
			var cell: AtlasTexture = clips.get_frame_texture(clip, i)
			if seen.has(cell.region):
				continue
			seen[cell.region] = true
			var name := "Individual/traveller/%s_%02d.png" % [clip, seen.size()]
			_write(name, sheet.get_region(cell.region).save_png_to_buffer())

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
