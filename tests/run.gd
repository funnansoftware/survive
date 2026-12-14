extends SceneTree
## Integration checks for the live main scene, run via tools/ci.py test.

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _run() -> void:
	var field = load("res://world/field.tscn").instantiate()
	root.add_child(field)
	await physics_frame
	_check_art(field)
	var spawn: Vector2 = field.player.position
	var start_camera: Vector2 = field.camera.position
	check(not field.rain.is_wet(spawn), "Spawn on the dry path.")
	check(field.rain.is_wet(Vector2(796, 469)), "The large pool should register as wet.")
	check(not field.rain.is_wet(Vector2(-1, 0)), "The field has finite bounds.")

	Input.action_press("east")
	for i in 38:
		await physics_frame
	Input.action_release("east")
	var pos: Vector2 = field.player.position
	check(pos.x > spawn.x + 50 and is_equal_approx(pos.y, spawn.y), "Move east into the pool.")
	check(field.camera.position.x > start_camera.x and field.camera.position.x < pos.x,
		"The camera should trail the moving player.")
	check(field.reflection.position == pos, "Reflection must track the boots.")
	check(field.hero.animation == &"walk_right" and field.reflection.animation == field.hero.animation
		and field.reflection.frame == field.hero.frame, "Reflection must follow the same stride.")
	check(not field.rain._splashes.is_empty(), "Water should react to walking.")
	await physics_frame
	check(field.player.position == pos, "Player should stop on release.")

	# A held touch must survive a second finger and stop on release.
	var control = field.controls
	control._contact(0, Vector2(100, 100), true)
	control._drag(Vector2(145, 145))
	control._contact(1, Vector2(45, 140), true)
	control._contact(1, Vector2(45, 140), false)
	check(control.movement().is_equal_approx(Vector2.ONE.normalized()), "Normalize diagonal movement.")
	control._contact(0, Vector2(145, 145), false)
	check(control.movement() == Vector2.ZERO, "Touch release should end movement.")

	for sx in [-1, 1]:
		for sy in [-1, 1]:
			var corner := Vector2(sx, sy)
			field.player.position = field.size * (Vector2.ONE + corner) * 0.5
			field._follow(5.0)
			field.camera.force_update_scroll()
			var center: Vector2 = field.camera.get_screen_center_position()
			var half: Vector2 = field.get_viewport_rect().size / field.camera.zoom * 0.5
			var limit: Vector2 = field.size * 0.5 + corner * (field.size * 0.5 - half)
			check(center.distance_to(limit) < 1.0, "Camera escaped the field at %s." % corner)
			await physics_frame
			check(field.player.position.x >= 16 and field.player.position.x <= field.size.x-16
				and field.player.position.y >= 36 and field.player.position.y <= field.size.y-9,
				"The player should remain fully in view.")

	field.player.position = Vector2(629, 405)
	Input.action_press("north")
	for i in 16:
		await physics_frame
	Input.action_release("north")
	check(field.player.position.y >= 397 and field.player.position.y < 403, "Walk into a solid signpost.")
	var stopped: float = field.distance
	await physics_frame
	check(is_equal_approx(stopped, field.distance), "No footfalls when stationary.")
	await _test_bank(field)
	field.queue_free()
	print("Rainy field checks completed with %s failures." % failures)
	quit(1 if failures else 0)


func _test_bank(field) -> void:
	var tracks = field.tracks
	var patch := Vector2(600, 494)
	check(tracks.is_mud(patch) and not field.rain.is_wet(patch), "Clay must not reflect or splash.")
	check(not tracks.is_mud(Vector2(796,469)), "Clear water is not clay.")
	field.player.position = Vector2(655, 494)
	Input.action_press("west")
	for frame in 57:
		await physics_frame
	Input.action_release("west")
	check(tracks._prints.size() >= 5, "Both boots should make an impression in clay.")
	if tracks._prints.size() >= 2:
		var a = tracks._prints[0]
		var b = tracks._prints[1]
		check(a.point.x > b.point.x and (a.point.y-494) * (b.point.y-494) < 0,
			"Tracks should alternate and move in the direction of travel.")
		check(a.age > b.age, "Old prints should stay behind the player.")
	var count: int = tracks._prints.size()
	for frame in 5:
		await physics_frame
	check(tracks._prints.size() == count, "Standing still should not stamp boot prints.")
	var bank := Vector2(700, 450)
	tracks.stamp(patch, Vector2.RIGHT, true)
	for i in tracks.TRANSFER_STEPS:
		tracks.stamp(bank, Vector2.RIGHT, i % 2 == 0)
		check(tracks._prints[-1].strength < tracks._prints[-2].strength, "Mud should wear off.")
	count = tracks._prints.size()
	tracks.stamp(bank, Vector2.RIGHT, true)
	check(tracks._prints.size() == count, "Clean boots should leave no marks.")
	tracks.stamp(patch, Vector2.RIGHT, true)
	field.player.position = Vector2(720, 450)
	Input.action_press("east")
	for frame in 38:
		await physics_frame
	Input.action_release("east")
	check(tracks._remaining == 0, "Stepping into water washes the boots.")
	tracks._process(tracks.LIFETIME)
	check(tracks._prints.is_empty(), "Rain should eventually wash the impressions away.")

	var plants = field.get_node("Scenery")._plants
	for anchor in [Vector2(610,469), Vector2(610,435)]:
		var patch_plants = plants.filter(func(plant): return plant.position == anchor)
		check(patch_plants.size() == 1, "Expected a clump at %s." % anchor)
		if patch_plants.is_empty():
			continue
		var clump = patch_plants.front()
		await _check_brushing(field, clump, anchor, bank)


func _check_brushing(field, clump, anchor: Vector2, bank: Vector2) -> void:
	# A center crossing should part the stems on both sides. A glancing
	# touch should disturb only the closer layers. Exercise both edges.
	for dx in [0.0, -12.0, 12.0]:
		field.player.position = anchor + Vector2(dx, 0)
		var previous := PackedVector2Array(clump.bends)
		for frame in 12:
			await physics_frame
			for i in clump.SECTIONS:
				check(previous[i].distance_to(clump.bends[i]) < 2.0, "No sudden snap on contact.")
				check(absf(clump.bends[i].x) < clump.frame_size.y * 0.3, "Limit the bend.")
			previous = PackedVector2Array(clump.bends)
		check(clump.position == anchor, "Roots should stay put.")
		if dx == 0.0:
			check(clump.bends[1].x < -2.0 and clump.bends[2].x > 2.0,
				"Part the center of the clump around the character.")
		else:
			var near_index := 0 if dx < 0 else 3
			var far_index := 3 - near_index
			check(clump.bends[near_index].x * signf(dx) < -1.0,
				"The closest blades should bend away from a passing player.")
			check(clump.bends[far_index] == Vector2.ZERO, "Leave the far side undisturbed.")
		field.player.position = bank
		for frame in 60:
			await physics_frame
			for i in clump.SECTIONS:
				check(clump.bends[i].length() <= previous[i].length() + 0.001,
					"Plants should ease back without bouncing.")
			previous = PackedVector2Array(clump.bends)
		check(not clump.active, "Bending should stop after the player leaves.")


func _check_art(field) -> void:
	var sample := preload("res://examples/field_sample.tscn").instantiate()
	var clips: SpriteFrames = sample.get_node("Objects/Traveller").sprite_frames
	check(field.hero.sprite_frames == clips and field.reflection.sprite_frames == clips,
		"The sample and both field sprites should share one sheet.")
	for direction in ["front", "right", "back", "left"]:
		check(clips.get_frame_count("walk_" + direction) == 8, "Full stride for " + direction)
		check(clips.get_frame_count("idle_" + direction) == 7, "Idle cycle for " + direction)
	var scenery: TileMapLayer = sample.get_node("Objects/Scenery")
	var names := {}
	for cell in scenery.get_used_cells():
		var tile := scenery.get_cell_tile_data(cell)
		var prop: String = tile.get_custom_data("prop")
		names[prop] = true
		var solid := prop.begins_with("tree") or prop.begins_with("rail") or prop == "lantern"
		check(tile.get_collision_polygons_count(0) == int(solid), "Collision for " + prop)
	check(names.size() == 15, "All scenery variants should be paintable.")
	var terrain: TileSet = sample.get_node("Grass").tile_set
	var brush := TileMapLayer.new()
	brush.tile_set = terrain
	for material in 4:
		brush.clear()
		brush.set_cells_terrain_connect([Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN], 0, material, false)
		var corner := brush.get_cell_tile_data(Vector2i.ZERO)
		check(corner != null and corner.terrain == material
			and corner.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_RIGHT_SIDE) == material
			and corner.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_SIDE) == material
			and corner.get_terrain_peering_bit(TileSet.CELL_NEIGHBOR_BOTTOM_RIGHT_CORNER) == -1,
			"Connect L-shaped terrain without filling its inside corner.")
	brush.free()
	sample.free()
