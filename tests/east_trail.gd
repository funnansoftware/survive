extends RefCounted
## Field integration with real saves, foliage, physical input and the game clock.
const Trail := preload("res://world/east_trail.gd")
const Save := preload("res://world/field_save.gd")
const Camps := preload("res://tests/camp.gd")
const InputTest := preload("res://tests/encounter.gd")
const Pack := preload("res://world/inventory.gd")
const Item := Pack.Item
const WEST_END := Vector2(2480, 405)
const BRAZIER := Vector2(2765, 405)


static func _visit(field, point: Vector2) -> void:
	field.player.position = point
	field.gathering._find_target()
	field.camp.update_nearest()
	field._follow(10.0)
	field.camera.force_update_scroll()


static func _finish(field) -> void:
	field.gathering.advance(1.2, field.hero, field.reflection)


static func _terrain(field, check: Callable) -> void:
	var trail = field.trail
	check.call(field.size == Vector2(2960, 900) and field.size == Vector2(field.tracks._mud.get_size())
		and field.size == Vector2(field.rain._water.get_size()), "Masks and camera share the full east road.")
	check.call(Trail.region_name(Vector2(1439, 315)) == "Rainfield"
		and Trail.region_name(Vector2(1440, 315)) == "Mosswood"
		and Trail.region_name(Vector2(2200, 400)) == "Lantern Fen", "The compass uses consistent biome boundaries.")
	var scenery = field.get_node("Scenery")
	var west := []
	for plant in scenery.cattails:
		if plant.position.x < Trail.WOOD:
			west.append(Vector2i(plant.position))
	check.call(west.size() == 94 and hash(west) == 939104753, "Preserve all seeded western cattail keys.")
	for entry in field.gathering._sources:
		if entry.x >= Trail.WOOD:
			var feet := Vector2(entry.x, entry.y)
			check.call(not trail.reserved(feet) and not field.rain.is_wet(feet)
				and not field.tracks.is_mud(feet), "Place new resource %s on dry land." % entry)
	check.call(trail.pace(Vector2(796, 469)) == 1.0 and trail.pace(Trail.CROSSING) == 0.5
		and trail.pace(Vector2(2296, 700)) == 0.7, "Only the fen slows free movement in water and peat.")
	check.call(not field.rain.is_wet(WEST_END) and field.rain.is_wet(Trail.CROSSING)
		and field.rain.is_wet(Vector2(2528, 376)), "Only the deck keeps boots out of the water.")
	_visit(field, Vector2(2252, 382))
	check.call(field.gathering.target and field.gathering.target.action == field.gathering.Action.CHOP,
		"A willow along the main trail is a working wood source.")


static func _travel(field, check: Callable) -> void:
	var trail = field.trail
	var gather = field.gathering
	_visit(field, BRAZIER)
	InputTest._pad(field, JOY_BUTTON_A)
	check.call(not gather.busy and not trail.lit, "Wading across early cannot signal a safe road.")
	_visit(field, WEST_END)
	InputTest._pad(field, JOY_BUTTON_A)
	check.call(not gather.busy and not trail.repaired, "Empty-handed inspection spends nothing.")
	gather.pack.add(Item.TIMBER, 3)
	var label: Vector2 = field.player.get_global_transform_with_canvas().origin + Vector2(48, -54)
	InputTest._tap(field, label)
	gather.advance(0.4, field.hero, field.reflection)
	check.call(gather.busy and not trail.repaired and gather.pack.count(Item.TIMBER) == 3,
		"Wait until contact before applying the repair.")
	InputTest._pad(field, JOY_BUTTON_A)
	_finish(field)
	check.call(trail.repaired and not trail.lit and gather.pack.count(Item.TIMBER) == 1
		and not gather.target and not gather.repaired, "One repair takes two timber. The fence is independent.")
	check.call(trail.pace(Trail.CROSSING) == 1.0 and not field.rain.is_wet(Trail.CROSSING)
		and field.rain.is_wet(Vector2(2528, 376)), "The restored deck masks the water beneath its planks.")
	check.call(field.camp.site_error(Trail.CROSSING) != "", "Keep fires off the crossing.")


static func run(tree, check: Callable) -> void:
	var path := "user://trail-%d-%d.sav" % [OS.get_process_id(), Time.get_ticks_usec()]
	var field = Camps._open(tree, path)
	_terrain(field, check)
	_travel(field, check)
	check.call(field.save.flush(), "Save the repaired crossing.")
	var record := Save._read(path)
	record.trail = 42
	check.call(not field.save._valid(record), "Reject invalid quest progress.")
	record.version = 4
	record.erase("trail")
	check.call(field.save._valid(record), "Accept the pre-expansion save structure.")
	field.queue_free()
	await tree.process_frame
	field = Camps._open(tree, path)
	check.call(field.trail.repaired and not field.trail.lit and not field.rain.is_wet(Trail.CROSSING)
		and not field.gathering.target, "Reload the bridge without charging for another repair.")
	_visit(field, BRAZIER)
	var sky = field.daylight
	sky.set_time(22.0)
	check.call(sky.exposure_at(BRAZIER) == sky.Exposure.DARK, "A cold beacon provides no stealth penalty.")
	InputTest._pad(field, JOY_BUTTON_A)
	_finish(field)
	check.call(field.trail.lit and field.camp.nearest == Trail.HEARTH
		and sky.exposure_at(BRAZIER) == sky.Exposure.LIT, "The signal fire becomes a working lit camp.")
	var fire: Vector2 = field.gathering.get_global_transform_with_canvas() * Trail.HEARTH
	var campsite = field.hud.campsite
	check.call(not campsite._prompt().intersects(campsite._fire_rect(fire.round())),
		"The camp prompt leaves the beacon clear.")
	InputTest._tap(field, fire + Vector2(0, -65))
	check.call(field.hud._menu == field.hud.Menu.REST, "Tap the bowl to use the beacon.")
	InputTest._pad(field, JOY_BUTTON_B)
	check.call(field.save.flush(), "Save the lit beacon.")
	field.queue_free()
	await tree.process_frame
	field = Camps._open(tree, path)
	check.call(field.trail.lit and field.gathering.camp_sites.is_empty()
		and field.camp.nearest == Trail.HEARTH, "A beacon is not serialized as a second campfire.")
	InputTest._pad(field, JOY_BUTTON_A)
	check.call(field.hud._menu == field.hud.Menu.REST, "Controller A opens Camp at the restored beacon.")
	field.gathering.pack.add(Item.MEAT)
	check.call(field.camp.cook(Item.ROAST) and field.camp.rest(false, false),
		"Cook a meal and take a Short Rest at the beacon.")
	check.call(field.save.clear_progress(), "Remove both test checkpoints.")
	field.queue_free()
	await tree.process_frame
