extends RefCounted
## Harvest through the same contact frame and checkpoint boundary used on a phone.
const Pack := preload("res://world/inventory.gd")
const Item := Pack.Item
const Actor := preload("res://rules/fighter.gd").Actor
const FieldSave := preload("res://world/field_save.gd")
const Camps := preload("res://tests/camp.gd")
const Fight := preload("res://tests/encounter.gd")


static func _victory(field, check: Callable) -> void:
	var f = field.encounter
	var boar = f.animals[Actor.BOAR]
	var gather = field.gathering
	field.player.position = boar.body.position + Vector2.RIGHT * 26
	f.rules._dice.seed = 161
	f.advance(0.05)
	Fight._finish(f, check)
	check.call(f.active and f.duel.player_turn, "Start a real fight on the west road.")
	f.act(f.Action.ATTACK)
	Fight._finish(f, check)
	check.call(f.cleared and gather.target and gather.target.animal == boar,
		"Defeating the boar makes its body the highlighted harvest source.")
	var pos: Vector2 = boar.body.get_global_transform_with_canvas().origin
	Fight._tap(field, pos + Vector2.UP * 8)
	gather.advance(0.3, field.hero, field.reflection)
	check.call(gather.busy and gather.pack.count(Item.MEAT) == 0, "Wait for hand contact.")
	Fight._pad(field, JOY_BUTTON_A)
	gather.advance(0.35, field.hero, field.reflection)
	check.call(gather.pack.count(Item.MEAT) == 2 and gather.pack.count(Item.HIDE) == 1
		and gather.pack.count(Item.BONE) == 1 and not boar.body.visible and not boar.reflection.visible,
		"One input harvests all three kinds of loot exactly once.")
	var pickups = field.hud._pickups
	check.call(pickups.size() == 3 and absf(pickups[0].origin.y - pickups[1].origin.y) >= 16
		and absf(pickups[1].origin.y - pickups[2].origin.y) >= 16, "Separate all three floating pickups.")
	gather.advance(0.6, field.hero, field.reflection)
	check.call(not gather.busy and not gather.target and boar.loot.is_empty(),
		"Finishing the harvest releases control and clears the former target.")


static func _wolf(field, check: Callable) -> void:
	var f = field.encounter
	var gather = field.gathering
	var dusk = f.animals[Actor.DUSK]
	preload("res://tests/pack_encounter.gd")._start(field, true)
	Fight._finish(f, check)
	f.select_target(Actor.DUSK)
	f.act(f.Action.ATTACK)
	Fight._finish(f, check)
	var body: Vector2 = dusk.body.get_global_transform_with_canvas().origin
	check.call(f.active and not f.rules.hp_for(Actor.DUSK) and not f.try_engage(body)
		and not gather.busy, "The other wolf keeps the party in combat. Harvest must wait.")
	f.act(f.Action.END)
	Fight._finish(f, check)
	f.act(f.Action.FLEE)
	Fight._finish(f, check)
	field.player.position = dusk.body.position + Vector2.DOWN * 20
	gather._find_target()
	check.call(gather.target and gather.target.animal == dusk, "The fallen wolf is available after disengaging.")
	if gather.target and gather.target.animal == dusk:
		var marker: Vector2 = gather.get_global_transform_with_canvas() * gather._marker_center(gather.target)
		Fight._tap(field, marker)
		gather.advance(1.0, field.hero, field.reflection)
	check.call(gather.pack.count(Item.MEAT) == 1 and gather.pack.count(Item.HIDE) == 1
		and gather.pack.count(Item.BONE) == 1 and dusk.loot.is_empty() and not dusk.body.visible
		and f.body_for(Actor.SILVER).visible, "Tap the marker to harvest one wolf independently.")


static func _partial(tree, path: String, check: Callable) -> void:
	var field = Camps._open(tree, path)
	var f = field.encounter
	var pack = field.gathering.pack
	# Leave room for just one portion in an existing stack.
	pack.add(Item.MEAT, 3)
	pack.add(Item.STONE, 28)
	field.player.position = f.DEN + Vector2.RIGHT * 26
	f.rules.boar_hp = 0
	# Recreate the previous version with a fallen, unharvested boar.
	field.save.flush()
	var record := FieldSave._read(path)
	record.version = 3
	record.encounter.erase("survival")
	record.gathering.pack.erase("cloak_equipped")
	for entry in record.encounter.wildlife.values():
		entry.erase("loot")
	field.queue_free()
	await tree.process_frame
	var bytes := var_to_bytes(record)
	var out := FileAccess.open(path, FileAccess.WRITE)
	out.store_buffer(FieldSave._digest(bytes))
	out.store_buffer(bytes)
	out.close()
	field = Camps._open(tree, path)
	var gather = field.gathering
	f = field.encounter
	pack = gather.pack
	check.call(f.rules.food_hours == 12 and f.rules.exhaustion == 0 and not pack.cloak_equipped
		and gather.target and gather.target.animal == f.animals[Actor.BOAR],
		"An older save exposes its fallen animals and starts with food.")
	Fight._pad(field, JOY_BUTTON_A)
	gather.advance(1.0, field.hero, field.reflection)
	check.call(pack.count(Item.MEAT) == 4 and not pack.count(Item.BONE) and gather.target
		and f._animal.visible, "Use partial stacks and leave surplus loot on the animal.")
	Fight._pad(field, JOY_BUTTON_A)
	check.call(not gather.busy and pack.count(Item.MEAT) == 4, "A full pack cannot destroy spare loot.")
	f.rules.advance_hours(15.5)
	field.save.flush()
	field.queue_free()
	await tree.process_frame
	field = Camps._open(tree, path)
	f = field.encounter
	gather = field.gathering
	pack = gather.pack
	check.call(f.rules.exhaustion == 1 and f.rules.unfed_hours == 3.5 and f._animal.visible,
		"Resume hunger and a partially harvested body.")
	for i in [5, 6, 7]:
		pack.take_slot(i)
	Fight._pad(field, JOY_BUTTON_A)
	gather.advance(1.0, field.hero, field.reflection)
	check.call(pack.count(Item.MEAT) == 5 and pack.count(Item.BONE) == 1 and pack.count(Item.HIDE) == 1,
		"Only the remaining portion and materials are claimable after a reload.")
	pack.take_slot(4)
	pack.add(Item.CATTAIL)
	check.call(gather.craft(Item.CLOAK) and field.save.flush(), "Save the equipped cloak.")
	var bad: Dictionary = f.snapshot()
	bad.wildlife[Actor.BOAR].loot[Item.BONE] = 4
	check.call(not f.valid_snapshot(bad), "Reject impossible carcass contents.")
	bad = f.snapshot()
	bad.survival.food_hours = NAN
	check.call(not f.valid_snapshot(bad), "Reject invalid hunger data.")
	field.queue_free()
	await tree.process_frame
	field = Camps._open(tree, path)
	f = field.encounter
	check.call(not f._animal.visible and not f.animals[Actor.BOAR].reflection.visible
		and not field.gathering.target and field.hero.cloak_equipped and f.rules.armor_class() == 17,
		"A fully harvested body stays gone and the cloak still grants its AC bonus.")
	check.call(field.save.clear_progress(), "Clear both hunting checkpoints.")
	field.queue_free()
	await tree.process_frame


static func _dawn(field, check: Callable) -> void:
	var gather = field.gathering
	field.player.position = Vector2(674, 524)
	gather._find_target()
	var patch = gather.target
	gather.interact()
	gather.advance(1.0, field.hero, field.reflection)
	field.daylight.set_time(29.5)
	field.camp.advance(10)
	check.call(patch.harvested and not gather._sites.has(patch), "No immediate regrowth.")
	field.camp.advance(21)
	check.call(not patch.harvested and gather.target == patch and gather._sites.count(patch) == 1
		and patch.sprite.region_rect.position.y == 24, "Berries ripen once at dawn.")
	field.camp.advance(86400.0)
	check.call(gather._sites.count(patch) == 1, "Skipping days cannot duplicate a berry patch.")


static func run(tree, check: Callable) -> void:
	for test in [_victory, _wolf, _dawn]:
		var field = Camps._open(tree, "")
		test.call(field, check)
		field.queue_free()
		await tree.process_frame
	var path := "user://hunt-%d-%d.sav" % [OS.get_process_id(), Time.get_ticks_usec()]
	await _partial(tree, path, check)
