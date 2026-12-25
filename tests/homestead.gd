extends RefCounted
## Exercise the same controls and alternating checkpoints as a phone.
const Home := preload("res://world/homestead.gd")
const Pack := Home.Pack
const Item := Pack.Item
const InputTest := preload("res://tests/encounter.gd")
const MapTest := preload("res://tests/trail_map.gd")
const Camps := preload("res://tests/camp.gd")
const Save := preload("res://world/field_save.gd")
const STEP := Home.ENTRY + Vector2(0, 20)


static func _visit(field, point: Vector2) -> void:
	field.player.position = point
	field.gathering._find_target()
	field.camp.update_nearest(true)
	field.home.advance(1.0)
	field._follow(10.0)
	field.camera.force_update_scroll()


static func _preview(field, check: Callable) -> void:
	var hud = field.hud
	var home = field.home
	var pack = field.gathering.pack
	check.call(not home.build(false) and not home.show_goal(), "The spawn task remains the west fence.")
	_visit(field, STEP)
	check.call(home.show_goal() and not field.camp.site_error(Home.ENTRY - Vector2(0, 12)).is_empty(),
		"Discover the homestead before the beacon. Keep fires off its footprint.")
	InputTest._tap(field, hud.cottage.prompt().get_center())
	InputTest._tap(field, hud.cottage.button(true).get_center())
	check.call(hud._menu == hud.Menu.HOME and home.stage == Home.Stage.RUIN and home._base.frame == 1,
		"Show the new floor without building it when stones are missing.")
	hud.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check.call(not hud.open and home._base.frame == 0, "Android Back restores the ruined site.")
	pack.add(Item.STONE, 2)
	pack.add(Item.TIMBER, 9)
	pack.add(Item.CATTAIL, 5)
	pack.add(Item.BERRIES, 3)
	pack.add(Item.AXE)
	var initial: Dictionary = pack.snapshot()
	MapTest._key(field, KEY_E)
	InputTest._tap(field, hud.cottage.button(false).get_center())
	check.call(not hud.open and initial == pack.snapshot(), "Cancel keeps all building supplies.")
	_visit(field, field.encounter.SPAWN)
	check.call(not home.build(false) and initial == pack.snapshot(), "No building from the crossroads.")
	_visit(field, STEP)


static func _structure(field, check: Callable) -> void:
	var home = field.home
	var hud = field.hud
	var pack = field.gathering.pack
	var obstacles: int = field.encounter._obstacles.size()
	for i in 4:
		var original: Dictionary = home.snapshot()
		InputTest._pad(field, JOY_BUTTON_A)
		check.call(hud._menu == hud.Menu.HOME and home.snapshot() == original, "Only preview the next stage.")
		if i == 1:
			check.call(field.encounter._obstacles.size() == obstacles, "Ghost walls do not block movement.")
			_visit(field, Home.ENTRY + Vector2(20, 0))
			InputTest._pad(field, JOY_BUTTON_A)
			check.call(home.stage == Home.Stage.FOUNDATION and pack.count(Item.TIMBER) == 9,
				"Do not strand the Fighter in a wall or charge for blocked construction.")
			_visit(field, STEP)
			var body = field.encounter._animal
			var original_position: Vector2 = body.position
			body.position = Home.CENTER + Vector2(0, -37)
			check.call(not home.build_error(false).is_empty(), "Never build through a visible animal.")
			body.hide()
			check.call(home.build_error(false).is_empty(), "Harvested remains cannot permanently block a wall.")
			body.position = original_position
			body.show()
		if i == 3:
			check.call(not home.sheltered(Home.CENTER), "The roof preview cannot stop rain.")
		InputTest._pad(field, JOY_BUTTON_A)
		check.call(home.stage == i + 1 and not hud.open, "Confirm stage %d exactly once." % i)
	check.call(home.sheltered(Home.CENTER) and not home.sheltered(STEP)
		and field.encounter._obstacles.size() == obstacles + 5 and pack.count(Item.TIMBER) == 3
		and pack.count(Item.STONE) == 0 and pack.count(Item.CATTAIL) == 2,
		"Four repairs consume the right ingredients and enclose a dry room.")
	check.call(not home.at_bed() and not field.camp.rest(false, false, true),
		"A roof is not a bed.")
	InputTest._tap(field, hud.cottage.prompt().get_center())
	InputTest._tap(field, hud.cottage.swap_button().get_center())
	check.call(home._box.position.x > Home.CENTER.x and not home.chest_right and field.save.flush(),
		"The preview side does not leak into a checkpoint.")


static func _furnish(field, check: Callable) -> void:
	var home = field.home
	var hud = field.hud
	var pack = field.gathering.pack
	check.call(home.stage == Home.Stage.ROOF and not home._box.visible and not home.chest_right,
		"Reopen the roof without paying for or spawning the chest.")
	var point: Vector2 = Home.CENTER + Vector2(0, 60)
	_visit(field, point)
	check.call(not field.player.test_move(field.player.global_transform, Vector2(0, -50)),
		"The doorway has space for the Fighter.")
	_visit(field, point + Vector2(38, 0))
	check.call(field.player.test_move(field.player.global_transform, Vector2(0, -50)),
		"Reconstructed walls block walking.")
	_visit(field, STEP)
	MapTest._key(field, KEY_E)
	MapTest._key(field, KEY_R)
	MapTest._key(field, KEY_ENTER)
	check.call(home.stage == Home.Stage.CHEST and home.chest_right and pack.count(Item.TIMBER) == 1,
		"Choose the right-hand chest with the keyboard.")
	InputTest._tap(field, hud.cottage.prompt().get_center())
	InputTest._tap(field, hud.cottage.button(true).get_center())
	check.call(home.complete and not home.build(false) and home._box.position.x > home._bed.position.x
		and pack.count(Item.TIMBER) == 0 and pack.count(Item.CATTAIL) == 0,
		"Bed uses the other side. Finished repairs cannot be purchased twice.")
	_visit(field, home._box.position + Vector2(0, 23))
	check.call(home._roof.modulate.a == 0 and field.get_node("Audio")._sheltered,
		"Entering the cottage reveals the interior and dampens rain.")
	InputTest._tap(field, hud.cottage.prompt().get_center())
	check.call(hud._menu == hud.Menu.CHEST, "A tap on the chest prompt opens storage.")
	InputTest._tap(field, hud.storage.button().get_center())
	InputTest._tap(field, hud.storage.button().get_center())
	check.call(home.chest.count(Item.BERRIES) == 3 and not pack.count(Item.BERRIES),
		"Move one stack and ignore an accidental double tap.")
	InputTest._pad(field, JOY_BUTTON_B)
	check.call(field.save.flush(), "Save the new bed, chest and supplies together.")


static func _rest(field, check: Callable) -> void:
	var home = field.home
	var hud = field.hud
	var camp = field.camp
	var rules = field.encounter.rules
	check.call(home.complete and home.chest_right and home.chest.count(Item.BERRIES) == 3
		and home.action() == Home.Action.STORE and home._roof.modulate.a == 0,
		"Resume inside a furnished homestead at the stored chest.")
	InputTest._pad(field, JOY_BUTTON_A)
	InputTest._pad(field, JOY_BUTTON_DPAD_RIGHT)
	InputTest._pad(field, JOY_BUTTON_A)
	check.call(field.gathering.pack.count(Item.BERRIES) == 3 and not home.chest.count(Item.BERRIES),
		"Advance from the last pack slot to the first chest slot and retrieve the berries.")
	hud.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	_visit(field, home._bed.position + Vector2(0, 27))
	rules.hp = 4
	var start: float = field.daylight.total_hours
	InputTest._pad(field, JOY_BUTTON_A)
	InputTest._pad(field, JOY_BUTTON_RIGHT_SHOULDER)
	check.call(hud._menu == hud.Menu.REST and hud.campsite.at_bed and not hud.campsite.cooking
		and not camp.nearest.is_finite(), "A bed offers rest without creating a cooking fire.")
	InputTest._tap(field, hud.campsite.rest_button(2).get_center())
	check.call(not hud.open and rules.hp == 12 and rules.hours_until_long_rest == 16
		and is_equal_approx(field.daylight.total_hours, start + 8), "Long Rest at home uses the usual clock.")
	camp.advance(2)
	check.call(not camp.rest(true, false, true) and camp.rest(false, false, true),
		"The bed and campfires share the Long Rest cooldown.")
	camp.advance(2)
	_visit(field, STEP)
	check.call(home._roof.modulate.a == 1 and not field.get_node("Audio")._sheltered,
		"Leaving the cottage restores the roof and rain.")
	var bad: Dictionary = home.snapshot()
	bad.stage = 100
	check.call(not Home.valid_snapshot(bad), "Reject invalid construction progress.")
	bad = home.snapshot()
	bad.chest.slots[0] = {item=Item.STONE, count=Pack.LIMIT + 1}
	check.call(not Home.valid_snapshot(bad), "Reject overfilled storage.")
	bad.chest.slots[0].count = 1
	bad.stage = Home.Stage.ROOF
	bad.chest_right = false
	check.call(not Home.valid_snapshot(bad), "A missing chest cannot store items.")


static func _old_save(tree, path: String, check: Callable) -> void:
	var field = Camps._open(tree, path)
	field.trail.restore(field.trail.Stage.LIT)
	field.gathering.pack.add(Item.STONE, 2)
	field.save.flush()
	var data := Save._read(path)
	data.version = 5
	data.erase("home")
	data.fires = [Home.CENTER, Vector2(911, 412)]
	field.queue_free()
	await tree.process_frame
	var bytes := var_to_bytes(data)
	var out := FileAccess.open(path, FileAccess.WRITE)
	out.store_buffer(Save._digest(bytes))
	out.store_buffer(bytes)
	out.close()
	field = Camps._open(tree, path)
	var sites: Array = field.gathering.camp_sites
	check.call(field.trail.lit and field.home.stage == Home.Stage.RUIN and field.home.show_goal()
		and field.gathering.pack.count(Item.STONE) == 2 and sites.size() == 2
		and Vector2(911, 412) in sites and not Home.SITE.grow(20).has_point(sites.back()),
		"An East Trail checkpoint keeps completed work and moves only the fire on the new site.")
	field.save.clear_progress()
	field.queue_free()
	await tree.process_frame


static func run(tree, check: Callable) -> void:
	var path := "user://homestead-%d-%d.sav" % [OS.get_process_id(), Time.get_ticks_usec()]
	var field = Camps._open(tree, path)
	_preview(field, check)
	_structure(field, check)
	field.queue_free()
	await tree.process_frame
	field = Camps._open(tree, path)
	await tree.physics_frame
	_furnish(field, check)
	field.queue_free()
	await tree.process_frame
	field = Camps._open(tree, path)
	_rest(field, check)
	check.call(field.save.clear_progress(), "Remove both homestead test checkpoints.")
	field.queue_free()
	await tree.process_frame
	await _old_save(tree, path, check)
