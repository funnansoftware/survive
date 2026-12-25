extends SceneTree
## Integration checks for the live main scene, run via tools/ci.py test.

const Pack := preload("res://world/inventory.gd")

var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)


func _new_field():
	var field = load("res://world/field.tscn").instantiate()
	field.save_path = ""
	root.add_child(field)
	await physics_frame
	return field


func _run() -> void:
	preload("res://tests/fighter_rules.gd").run(check)
	preload("res://tests/battle_grid.gd").run(check)
	preload("res://tests/sight.gd").run(check)
	preload("res://tests/duel.gd").run(check)
	preload("res://tests/pack_rules.gd").run(check)
	preload("res://tests/wildlife.gd").run(check)
	preload("res://tests/chest.gd").run(check)
	preload("res://tests/hunt_inventory.gd").run(check)
	preload("res://tests/hunt_stats.gd").run(check)
	await preload("res://tests/network_probe.gd").run(self, check)
	await preload("res://tests/main_menu.gd").run(self, check)
	var field = await _new_field()
	preload("res://tests/session.gd").run(field, check)
	_check_art(field)
	_check_grove(field)
	await _test_settings(field)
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
	_touch(field, 0, Vector2(100, 100), true)
	_drag(field, 0, Vector2(145, 145))
	_touch(field, 1, Vector2(45, 140), true)
	_drag(field, 1, Vector2(75, 140))
	_touch(field, 1, Vector2(45, 140), false)
	check(not field.gathering.busy, "A second drag should not gather the nearby cattails.")
	check(control.movement().is_equal_approx(Vector2.ONE.normalized()), "Normalize diagonal movement.")
	_touch(field, 0, Vector2(145, 145), false)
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
	_test_stacks()
	# The boar can patrol into view of the rail during the long vegetation tests.
	field.queue_free()
	await process_frame
	field = await _new_field()
	await _test_gathering(field)
	_test_palettes(field)
	# Start the exploration checks at the beginning of the boar's route.
	field.queue_free()
	await process_frame
	field = await _new_field()
	await preload("res://tests/encounter.gd").run(self, field, check)
	field.queue_free()
	await process_frame
	field = await _new_field()
	# These harvesting and reload cases visit the wolf den. Use a field
	# where the pack is defeated. pack_behavior tests chopping while it lives.
	for id in field.encounter.rules.wolf_hp:
		field.encounter.rules.wolf_hp[id] = 0
		field.encounter.body_for(id).collision_layer = 0
	field.encounter._update_sight()
	await preload("res://tests/woodcraft.gd").run(self, field, check)
	await preload("res://tests/field_snapshot.gd").run(self, field, check)
	field.queue_free()
	await process_frame
	await preload("res://tests/camp.gd").run(self, check)
	await preload("res://tests/detection.gd").run(self, check)
	await preload("res://tests/daylight.gd").run(self, check)
	await preload("res://tests/pack_encounter.gd").run(self, check)
	await preload("res://tests/pack_behavior.gd").run(self, check)
	await preload("res://tests/hunting.gd").run(self, check)
	await preload("res://tests/hunt_camp.gd").run(self, check)
	await preload("res://tests/trail_map.gd").run(self, check)
	await preload("res://tests/east_trail.gd").run(self, check)
	await preload("res://tests/homestead.gd").run(self, check)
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
	var hud = field.hud
	check(hud.ICONS.get_size() == Vector2(112, 16), "Seven native 16px HUD icons.")
	check(hud.SETTINGS_ICONS.get_size() == Vector2(72, 24), "One 24px gear and three 16px audio icons.")
	var gear: Image = hud.SETTINGS_ICONS.get_image().get_region(Rect2i(0, 0, 24, 24))
	var bag: Image = hud.Gathering.ATLAS.get_image().get_region(Rect2i(hud.BAG * 24, 0, 24, 24))
	var visible := gear.get_used_rect().size
	check(visible == Vector2i(24, 24) and bag.get_used_rect().size == visible,
		"The gear and backpack artwork should both fill their 24px cells.")
	var hit: Vector2 = hud._settings_button().size
	check(hit == hud._bag_button().size and hit.x > visible.x and hit.y > visible.y,
		"Both corner buttons need matching tap areas larger than their icons.")
	check(hud.FRAMES.get_size() == Vector2(32 * hud.Frame.size(), 32 * hud.THEMES.size()),
		"Five palettes with one tile per UI frame.")
	check(hud.VINES.get_size() == Vector2(384, hud.VINE_ROW * hud.THEMES.size()),
		"One row of native pixel vine borders per palette.")
	check(hud.PACK_VINES.size == hud.PANEL + Vector2(28, 28) and
		hud.PACK_VINES.size.x <= 270 and hud.PACK_VINES.size.y <= 270,
		"Keep the full pack border visible in portrait and landscape.")
	for frame in hud._frames:
		check(frame.axis_stretch_horizontal == StyleBoxTexture.AXIS_STRETCH_MODE_TILE and
			frame.axis_stretch_vertical == StyleBoxTexture.AXIS_STRETCH_MODE_TILE,
			"Panel detail should tile at the same resolution as the field.")
	var sample := preload("res://examples/field_sample.tscn").instantiate()
	var clips: SpriteFrames = sample.get_node("Objects/Traveller").sprite_frames
	check(field.hero.sprite_frames == clips and field.reflection.sprite_frames == clips,
		"The sample and both field sprites should share one sheet.")
	for direction in ["front", "right", "back", "left"]:
		check(clips.get_frame_count("gather_" + direction) == 11 and
			not clips.get_animation_loop("gather_" + direction), "One gathering action for " + direction)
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
	check(names.size() == 20, "All scenery variants should be paintable.")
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


func _check_grove(field) -> void:
	var scenery = field.get_node("Scenery")
	var trees := {}
	var variants := {}
	for actor in field.get_node("Actors").get_children():
		if actor is Sprite2D and actor.texture in scenery.TREES:
			trees[actor.position] = actor
			variants[actor.texture] = true
	check(trees.size() == scenery.GROVE.size() and variants.size() == scenery.TREES.size(),
		"The field should use all tree silhouettes at the established roots.")
	for mirror in field.get_node("Reflections").get_children():
		if mirror is Sprite2D and mirror.position in trees:
			var tree: Sprite2D = trees[mirror.position]
			check(tree.texture == mirror.texture and tree.flip_h == mirror.flip_h and
				tree.offset == mirror.offset, "Reflected boughs should match the tree above them.")
			trees.erase(mirror.position)
	check(trees.is_empty(), "Every tree casts a reflection.")

	var litter = field.get_node("LeafLitter")
	check(litter.get_index() < field.tracks.get_index(), "Boot prints belong above fallen leaves.")
	var leaves: Image = litter.ATLAS.get_image()
	for cell in litter._patches.size():
		var patches: Array = litter._patches[cell]
		check(not patches.is_empty(), "Each leaf scatter should appear in the field.")
		var tile := leaves.get_region(Rect2i(cell * 32, 0, 32, 32))
		var pixels: Array[Vector2] = []
		for y in tile.get_height():
			for x in tile.get_width():
				if tile.get_pixel(x, y).a > 0:
					pixels.append(Vector2(x, y))
		check(not pixels.is_empty(), "Every leaf tile has artwork.")
		for patch: Rect2 in patches:
			for pixel in pixels:
				if patch.size.x < 0:
					pixel.x = tile.get_width() - 1 - pixel.x
				var p := patch.position + pixel
				if field.rain.is_wet(p) or field.tracks.is_mud(p):
					check(false, "Leaf litter covers water or soft mud at %s." % p)
					return


func _test_stacks() -> void:
	var pack := Pack.new()
	check(pack.add(Pack.Item.STICK, 5), "Split large pickups.")
	check(pack.slots[0].count == 4 and pack.slots[1].count == 1, "Enforce stack limits.")
	check(not pack.consume(Pack.REPAIR) and pack.count(Pack.Item.STICK) == 5,
		"Missing ingredients should leave the pack untouched.")
	pack.add(Pack.Item.CATTAIL, 2)
	check(pack.consume(Pack.REPAIR) and pack.count(Pack.Item.STICK) == 2
		and pack.count(Pack.Item.CATTAIL) == 0, "Consume across slots and preserve surplus.")
	check(pack.add(Pack.Item.STONE, 27), "Use every free slot.")
	check(not pack.add(Pack.Item.STONE, 2) and pack.count(Pack.Item.STONE) == 27,
		"Refuse a partial pickup if there is not enough room.")
	check(pack.add(Pack.Item.STONE), "Fill a partial stack even when all slots are occupied.")


func _pad(field, button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	field.controls._input(event)


func _touch(field, finger: int, point: Vector2, pressed: bool, canceled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = finger
	event.position = point
	event.pressed = pressed
	event.canceled = canceled
	field.controls._input(event)


func _drag(field, finger: int, point: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = finger
	event.position = point
	field.controls._input(event)


func _tap(field, point: Vector2) -> void:
	_touch(field, 2, point, true)
	_touch(field, 2, point, false)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _test_settings(field) -> void:
	var hud = field.hud
	var controls = field.controls
	var audio = field.get_node("Audio")
	var center: Vector2 = field.get_viewport_rect().get_center()
	var spawn: Vector2 = field.player.position
	var was_touch: bool = controls.touch_device
	controls.touch_device = true
	check(not hud.settings.left_handed and controls.stick_home().x < center.x
		and hud._bag_button().position.x > center.x and hud._bag_button().position.y > center.y
		and hud._settings_button().position.x > center.x and hud._settings_button().end.y < center.y,
		"Start with the stick on the left, settings above the pack on the right.")
	check(hud.settings.levels == [50, 50, 50], "All volume sliders start at 50%.")

	_pad(field, JOY_BUTTON_START)
	_pad(field, JOY_BUTTON_DPAD_RIGHT)
	check(hud.settings_open and audio._master == 55, "Start opens settings and the D-pad adjusts volume.")
	_pad(field, JOY_BUTTON_DPAD_LEFT)
	_pad(field, JOY_BUTTON_B)
	check(not hud.open and audio._master == 50, "B closes settings.")

	_tap(field, hud._settings_button().get_center())
	check(hud.open and hud.settings_open and not quit_on_go_back, "The gear opens settings and captures Back.")
	var rain: Rect2 = hud._slider(1)
	var edge := Vector2(rain.size.x * 0.5 + 8, 0)
	_touch(field, 1, rain.get_center(), true)
	_drag(field, 1, rain.get_center() - edge)
	check(audio._rain_level == 0, "Dragging past the start silences rain immediately.")
	_tap(field, hud._hand_button(true).get_center())
	_touch(field, 1, rain.get_center(), false, true)
	check(audio._rain_level == 0 and not hud.left_handed, "Ignore other fingers and canceled touch positions.")
	_touch(field, 1, rain.get_center(), true)
	_touch(field, 1, rain.get_center() + edge, false)
	var effects: Rect2 = hud._slider(2)
	_tap(field, effects.get_center() - Vector2(effects.size.x / 4, 0))
	check(hud.settings.levels == [50, 100, 25] and audio._rain_level == 100
		and audio._effects_level == 25, "Adjust rain and sound effects independently.")
	Input.action_press("east")
	await _frames(2)
	Input.action_release("east")
	check(field.player.position == spawn and not field.gathering.busy and controls.finger == controls.FREE,
		"Adjusting volume must not steer or gather the stick at spawn.")
	_tap(field, rain.get_center())
	_tap(field, effects.get_center())
	_tap(field, hud._hand_button(true).get_center())
	hud.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not hud.open and hud.settings.left_handed and controls.stick_home().x > center.x
		and hud._bag_button().end.x < center.x and hud._settings_button().end.x < center.x
		and hud._goal_rect().position.x > center.x, "Back keeps the mirrored touch layout.")
	_tap(field, hud._bag_button().get_center())
	check(hud.open and not hud.settings_open, "The mirrored backpack opens the pack.")
	_pad(field, JOY_BUTTON_B)
	_tap(field, hud._settings_button().get_center())
	_tap(field, hud._hand_button(false).get_center())
	_pad(field, JOY_BUTTON_B)
	check(not hud.settings.left_handed and hud.settings.levels == [50, 50, 50] and not hud.open,
		"Restore right-handed controls and the three midpoint values.")
	controls.touch_device = was_touch


func _test_gathering(field) -> void:
	var action = field.gathering
	var pack: Pack = action.pack
	var hud = field.hud
	check(pack.slots.count(null) == Pack.CAPACITY, "Walking never auto-harvests.")
	field.player.position = Vector2(574, 414)
	await _frames(2)
	action.interact()
	check(not action.busy and not action.repaired, "Cannot repair with an empty pack.")
	check(hud._seconds > 0 and hud._pickups.is_empty(), "Keep the missing materials hint.")
	check(not field.player.test_move(field.player.global_transform, Vector2.UP * 32),
		"The broken rail has an open gap.")

	field.player.position = Vector2(720, 450)
	await _frames(2)
	var spawn: Vector2 = field.player.position
	var controls = field.controls
	_tap(field, hud._goal_rect().get_center())
	check(hud._seconds > 0 and not action.busy, "Tapping the task shows a hint without gathering.")
	_tap(field, hud._bag_button().get_center())
	_tap(field, Vector2(5, 120))
	check(not hud.open and not action.busy, "Closing the pack cannot collect an item.")

	# The field beside the backpack remains available for steering.
	var corner: Vector2 = hud._bag_button().get_center() - Vector2(56, 0)
	_touch(field, 1, corner, true)
	check(not action.busy, "A press can still become a drag.")
	_drag(field, 1, corner + Vector2.LEFT * 20)
	check(controls.movement().x < 0, "Allow steering from the bottom right.")
	_drag(field, 1, corner)
	_touch(field, 1, corner, false)
	check(not action.busy, "Returning a drag to its origin cannot turn it into a tap.")
	_touch(field, 1, corner, true)
	_touch(field, 1, corner, false, true)
	check(not action.busy and controls.finger == controls.FREE, "Cancel without gathering.")
	_touch(field, 1, corner, true)
	controls._tap_deadline = -1
	_touch(field, 1, corner, false)
	check(not action.busy, "Releasing a long hold should not gather.")

	_touch(field, 1, Vector2(60, 155), true)
	_drag(field, 1, Vector2(90, 155))
	_tap(field, Vector2(155, 114))
	check(action.busy and controls.finger == 1 and controls.movement().x > 0,
		"A second finger gathers the highlighted stick while the first steers.")
	_touch(field, 1, Vector2(90, 155), false)
	_pad(field, JOY_BUTTON_A)
	Input.action_press("east")
	await _frames(14)
	check(pack.count(Pack.Item.STICK) == 0 and field.player.position == spawn,
		"Wait for hand contact and stay still while reaching.")
	check(hud._pickups.is_empty(), "No pickup icon before hand contact.")
	check(field.hero.animation == &"gather_left" and field.reflection.frame == field.hero.frame
		and field.reflection.animation == field.hero.animation, "Mirror the gathering pose.")
	Input.action_release("east")
	await _frames(24)
	check(pack.count(Pack.Item.STICK) == 1 and action.target == null,
		"One pickup despite repeated input. Remove the harvested target.")
	check(hud._seconds <= 0 and hud._pickups.size() == 1 and hud._pickups[0].amount == 1
		and hud._pickups[0].item == Pack.Item.STICK, "Show just the count and icon for the stick.")

	_tap(field, hud._bag_button().get_center())
	check(hud.open and not quit_on_go_back, "Touch opens the pack and captures Android back.")
	check(hud._pickups.is_empty(), "Opening the pack clears floating pickups.")
	hud.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not hud.open, "Back dismisses the pack.")
	_pad(field, JOY_BUTTON_Y)
	_pad(field, JOY_BUTTON_DPAD_RIGHT)
	check(hud.open and hud.selected == 1, "Navigate with a controller.")
	_pad(field, JOY_BUTTON_DPAD_LEFT)
	_pad(field, JOY_BUTTON_X)
	check(not hud.open and pack.count(Pack.Item.STICK) == 0 and action.target.dropped,
		"Putting down a stack leaves it within reach.")
	_pad(field, JOY_BUTTON_A)
	await _frames(37)
	check(pack.count(Pack.Item.STICK) == 1, "Gamepad A recovers a dropped item.")

	for point in [Vector2(662,450), Vector2(622,461), Vector2(613,458), Vector2(604,431)]:
		field.player.position = point
		await _frames(2)
		var plant: Node2D = action.target.sprite if action.target.item == Pack.Item.CATTAIL else null
		_pad(field, JOY_BUTTON_A)
		await _frames(37)
		if plant:
			check(not plant.visible, "Harvested cattails leave cut stems.")
	check(pack.has_materials(Pack.REPAIR), "West bank supplies the fence repair.")
	field.player.position = Vector2(574, 397)
	await _frames(2)
	var key := InputEventKey.new()
	key.keycode = KEY_E
	key.pressed = true
	controls._input(key)
	check(not action.busy and hud._seconds > 0, "Do not close the fence on the player.")
	field.player.position = Vector2(574, 414)
	await _frames(2)
	_tap(field, Vector2(83, 135))
	await _frames(61)
	check(action.repaired and pack.slots.count(null) == Pack.CAPACITY,
		"Repair once using exactly the requested materials.")
	check(hud._seconds > 0 and hud._pickups.is_empty(), "Repairs still show a confirmation.")
	check(field.player.test_move(field.player.global_transform, Vector2.UP * 32),
		"The restored rail closes the gap.")

	field.player.position = Vector2(680, 510)
	await _frames(2)
	pack.add(Pack.Item.STONE, Pack.CAPACITY * Pack.LIMIT)
	var previous = action.target
	action.interact()
	check(not action.busy and previous != null and action.target == previous,
		"A full pack leaves the berry bush in the world.")
	check(hud._seconds > 0 and hud._pickups.is_empty(), "A full pack never shows loot.")
	action.drop(0)
	action.drop(1)
	var last = action._sites[-1]
	var prior = action._sites[-2]
	check(last.dropped and prior.dropped and last.sprite.position != prior.sprite.position,
		"Dropped stacks have separate pickup points.")
	for site in [prior, last]:
		field.player.position = site.sprite.position
		await _frames(2)
		_tap(field, Vector2(145, 195))
		await _frames(34)
	check(hud._pickups.size() == 2 and hud._seconds <= 0, "Quick pickups rise independently.")
	if hud._pickups.size() == 2:
		var older = hud._pickups[0]
		var newer = hud._pickups[1]
		check(newer.amount == Pack.LIMIT and newer.item == Pack.Item.STONE, "Show the entire recovered stack.")
		check(older.opacity() < newer.opacity() and newer.opacity() > 0, "Fade older rewards first.")
		var pos: Vector2 = newer.position(Transform2D.IDENTITY, 1440)
		hud._process(0.25)
		var moved: Vector2 = newer.position(Transform2D.IDENTITY, 1440)
		check(moved == moved.round() and moved.y < pos.y, "Rise on the pixel grid.")
	hud._process(hud.LIFETIME)
	check(hud._pickups.is_empty(), "Clear expired pickup icons.")


func _test_palettes(field) -> void:
	var hud = field.hud
	var pack: Pack = field.gathering.pack
	var stones := pack.count(Pack.Item.STONE)
	_tap(field, hud._bag_button().get_center())
	_tap(field, hud._slot(5).get_center())
	# Tap out of order so a button that just cycles cannot pass.
	for index in [2, 0, 3, 1, 4]:
		var swatch: Rect2 = hud._swatch(index)
		check(hud._panel().encloses(swatch) and not swatch.intersects(hud._drop_button()),
			"Keep swatches inside the pack and clear of Put down.")
		_tap(field, swatch.get_center())
		check(hud.theme_index == index, "Tap to select palette %d." % index)
		for i in hud.Frame.size():
			check(hud._frames[i].region_rect == Rect2(i * 32, index * 32, 32, 32),
				"Each frame uses its own tile from the selected row.")
	_pad(field, JOY_BUTTON_RIGHT_SHOULDER)
	check(hud.theme_index == 0, "Right shoulder wraps to the first palette.")
	_pad(field, JOY_BUTTON_LEFT_SHOULDER)
	check(hud.theme_index == 4, "Left shoulder wraps to the last palette.")
	var key := InputEventKey.new()
	key.keycode = KEY_C
	key.pressed = true
	field.controls._input(key)
	check(hud.theme_index == 0 and hud.open and hud.selected == 5,
		"Cycle colors inside the pack without moving the selected slot.")
	_pad(field, JOY_BUTTON_B)
	field.controls._input(key)
	check(hud.theme_index == 1 and not hud.open, "Preview the next palette in the field.")
	check(pack.count(Pack.Item.STONE) == stones and hud.selected == 5,
		"Palette changes leave supplies and selection intact.")
