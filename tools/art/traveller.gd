## Run from the project root with godot --headless --path . --script tools/art/traveller.gd
extends SceneTree

const Art := preload("res://actors/hero_art.gd")
const SHEET := "res://art/actors/traveller.png"
const CLIPS := "res://art/actors/traveller.tres"
const DIRECTIONS := ["front", "right", "back", "left"]
# Two breaths and one blink, in twentieths of a second.
const IDLE_POSES := [1, 0, 2, 1, 0, 2, 3]
const IDLE_TICKS := [16, 8, 16, 16, 8, 13, 3]


func _initialize() -> void:
	var image := _sheet()
	var error := image.save_png(SHEET)
	if error == OK:
		# Reference the external PNG even on a fresh checkout before import.
		var texture := ImageTexture.create_from_image(image)
		texture.resource_path = SHEET
		error = ResourceSaver.save(_clips(texture), CLIPS)
	if error != OK:
		push_error("Failed to export traveller art: " + error_string(error))
		quit(1)
		return
	quit()


func _sheet() -> Image:
	var original := Art.new().bake()
	var sheet := Image.create(original.get_width(), DIRECTIONS.size() * Art.SIZE.y, false, Image.FORMAT_RGBA8)
	sheet.blit_rect(original, Rect2i(Vector2i.ZERO, original.get_size()), Vector2i.ZERO)
	# Mirror each side pose in place so the left row has the same stride order.
	for column in Art.COLUMNS:
		var origin := Vector2i(column, Art.SIDE) * Art.SIZE
		var pose := original.get_region(Rect2i(origin, Art.SIZE))
		pose.flip_x()
		sheet.blit_rect(pose, Rect2i(Vector2i.ZERO, Art.SIZE), Vector2i(origin.x, original.get_height()))
	return sheet


func _clips(sheet: Texture2D) -> SpriteFrames:
	var clips := SpriteFrames.new()
	clips.remove_animation(&"default")
	for row in DIRECTIONS.size():
		var cells: Array[AtlasTexture] = []
		for column in Art.COLUMNS:
			var cell := AtlasTexture.new()
			cell.atlas = sheet
			cell.region = Rect2i(Vector2i(column, row) * Art.SIZE, Art.SIZE)
			cell.resource_scene_unique_id = "%s_%02d" % [DIRECTIONS[row], column]
			cells.append(cell)

		var idle := StringName("idle_" + DIRECTIONS[row])
		clips.add_animation(idle)
		clips.set_animation_speed(idle, 20.0)
		for i in IDLE_POSES.size():
			clips.add_frame(idle, cells[IDLE_POSES[i]], IDLE_TICKS[i])

		var walk := StringName("walk_" + DIRECTIONS[row])
		clips.add_animation(walk)
		# Editor preview at the field's 94 px/s. Gameplay samples by distance.
		clips.set_animation_speed(walk, 94.0 * Art.WALK_FRAMES / 32.0)
		for i in Art.WALK_FRAMES:
			clips.add_frame(walk, cells[Art.IDLE_FRAMES + i])

		var gather := StringName("gather_" + DIRECTIONS[row])
		clips.add_animation(gather)
		clips.set_animation_loop_mode(gather, SpriteFrames.LOOP_NONE)
		clips.set_animation_speed(gather, 20.0)
		for i in Art.GATHER_FRAMES:
			clips.add_frame(gather, cells[Art.IDLE_FRAMES + Art.WALK_FRAMES + i])
	return clips
