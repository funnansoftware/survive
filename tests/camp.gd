extends RefCounted
## Drive real field inputs and reopen the same two files in new scenes.
const Item := preload("res://world/inventory.gd").Item
const FightTests := preload("res://tests/encounter.gd")
const Fighter := preload("res://rules/fighter.gd")


static func _open(tree, path: String):
	var field = load("res://world/field.tscn").instantiate()
	field.save_path = path
	tree.root.add_child(field)
	return field


# Keep the original bytes from Godot 4.7.2 (91759f7, seed 11). Recreating
# this checkpoint with the current editor would hide serialization changes.
static func _legacy_save(tree, path: String, check: Callable) -> void:
	var copied := DirAccess.copy_absolute("res://tests/field-4.7.2.sav", path)
	check.call(copied == OK, "Copy the 4.7.2 checkpoint into a disposable slot.")
	if copied != OK:
		return
	var field = _open(tree, path)
	check.call(field.daylight.hour == 14.0 and field.daylight.day == 1,
		"Checkpoints from before the day cycle start in the first afternoon.")
	var fight = field.encounter
	var gathering = field.gathering
	check.call(gathering.pack.equipped == Item.AXE and fight.rules.wielding_axe
		and gathering.pack.count(Item.CATTAIL) == 1 and gathering.camp_sites == [Vector2(911, 412)]
		and is_equal_approx(fight.rules.hours_until_long_rest, 15.955),
		"Restore the pack, equipped axe, fire and Long Rest timer from 4.7.2.")
	check.call(Vector3i(1095, 416, Item.CATTAIL) in gathering.snapshot().harvested
		and gathering._sources[Vector3i(849, 367, Item.TIMBER)] not in gathering._sites,
		"Keep the seeded cattail clump harvested and the felled tree down.")
	check.call(fight.active and fight.duel.player_turn and not fight.duel.action and fight.duel.bonus
		and fight.rules.boar_hp == 9 and fight.rules.vexed and fight.duel.initiative.fighter == 15,
		"Resume after the axe hit with initiative, Vex and the remaining bonus action.")
	check.call(fight.rules.check("Stealth", 15).roll == 5, "Preserve the next d20 from 4.7.2.")
	field.queue_free()
	await tree.process_frame
	field = _open(tree, path)
	check.call(field.encounter.active and field.encounter.rules.check("Stealth", 15).roll == 7,
		"Save again and reopen on the next roll without replaying a turn.")
	field.queue_free()
	await tree.process_frame


static func run(tree, check: Callable) -> void:
	var path := "user://camp-test-%d-%d.sav" % [OS.get_process_id(), Time.get_ticks_usec()]
	var field = _open(tree, path)
	await tree._frames(2)
	var pack = field.gathering.pack
	var hud = field.hud
	var ui = hud.campsite
	var camp = field.camp
	var fight = field.encounter
	var rules = fight.rules
	var feet: Vector2 = field.player.position
	check.call(not camp.build(camp.suggested_site()), "No free campfires without materials.")
	tree._pad(field, JOY_BUTTON_A)
	await tree._frames(37)
	pack.add(Item.TIMBER, 2)
	pack.add(Item.STONE, 2)
	rules.hp = 2
	rules.winds = 0
	tree._tap(field, hud._bag_button().get_center())
	tree._tap(field, hud._pack_tab(true).get_center())
	tree._tap(field, ui.recipe_tab(true).get_center())
	tree._tap(field, hud._craft_button().get_center())
	check.call(hud._menu == hud.Menu.PLACE and ui._preview.preview and not ui._preview._light.enabled,
		"Preview a dark, unbuilt site before consuming materials.")
	tree._tap(field, ui._canvas() * feet)
	tree._tap(field, ui.site_button(true).get_center())
	check.call(hud.open and pack.count(Item.TIMBER) == 2 and field.gathering.camp_sites.is_empty(),
		"Building at the player's feet is rejected without cost.")
	hud.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check.call(not hud.open and not ui._preview and pack.count(Item.STONE) == 2,
		"Back cancels placement and preserves both ingredients.")
	check.call(not camp.build(Vector2(764, 469)) and not camp.build(Vector2(1240, 420)),
		"No building on water or out of reach.")
	field.player.position = Vector2(632, 479)
	check.call(not camp.build(Vector2(600, 494)), "Rain-soaked mud does not support a fire.")
	field.player.position = feet
	tree._pad(field, JOY_BUTTON_Y)
	tree._pad(field, JOY_BUTTON_Y)
	tree._pad(field, JOY_BUTTON_DPAD_RIGHT)
	tree._pad(field, JOY_BUTTON_A)
	var site: Vector2 = ui._preview.position
	tree._pad(field, JOY_BUTTON_DPAD_LEFT)
	check.call(ui._preview.position == site + Vector2.LEFT * 8, "D-pad repositions the build preview.")
	tree._pad(field, JOY_BUTTON_DPAD_RIGHT)
	tree._pad(field, JOY_BUTTON_A)
	await tree._frames(2)
	check.call(not hud.open and field.gathering.camp_sites == [site] and pack.slots.count(null) == 7
		and pack.count(Item.STICK) == 1 and fight._campfires.size() == 1 and camp.nearest == site,
		"Build a single solid fire, consume only the recipe and find it from the initial position.")
	check.call(not camp.site_error(site).is_empty(), "Campfires cannot overlap.")
	check.call(field.player.test_move(field.player.global_transform, site - feet), "The stone ring is solid.")
	tree._pad(field, JOY_BUTTON_A)
	check.call(hud._menu == hud.Menu.REST and ui._spend, "A at a nearby fire offers a Hit Die.")
	tree._tap(field, ui.rest_button(1).get_center())
	tree._tap(field, ui.rest_button(0).get_center())
	check.call(not hud.open and rules.hp == 2 and rules.hit_dice == 1 and rules.winds == 1,
		"Short Rest with the box unchecked saves the die.")
	tree._pad(field, JOY_BUTTON_A)
	check.call(not hud.open and rules.winds == 1, "No double rest during the animation.")
	camp.advance(2.0)
	tree._tap(field, ui._prompt().get_center())
	tree._tap(field, ui.rest_button(0).get_center())
	check.call(rules.hp >= 5 and rules.hit_dice == 0 and rules.winds == 2
		and fight.fighter_dice.visible and fight.fighter_dice.sides == 10,
		"The short rest spends one d10 and shows the actual roll above the Fighter.")
	var health: int = rules.hp
	camp.advance(2.0)
	field.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	check.call(field.save._serial > 0 and FileAccess.file_exists(path), "Backgrounding writes a real save.")
	field.queue_free()
	await tree.process_frame

	field = _open(tree, path)
	await tree._frames(2)
	fight = field.encounter
	hud = field.hud
	rules = fight.rules
	camp = field.camp
	check.call(field.player.position == feet and field.gathering.camp_sites == [site]
		and camp.nearest == site and rules.hp == health and rules.hit_dice == 0 and rules.winds == 2
		and not field.gathering.target and field.gathering.pack.count(Item.STICK) == 1,
		"Reopen at the fire without respawning the stick, refunding the recipe or replenishing dice.")
	fight._animal.position = feet + Vector2.LEFT * 70
	check.call(not camp.rest(true, false), "A nearby live boar makes camp unsafe.")
	fight._animal.position = fight.DEN
	tree._pad(field, JOY_BUTTON_A)
	tree._pad(field, JOY_BUTTON_DPAD_UP)
	tree._pad(field, JOY_BUTTON_A)
	check.call(not hud.open and rules.hp == 12 and rules.hit_dice == 1
		and rules.hours_until_long_rest == 16.0, "Select a Long Rest using the gamepad.")
	camp.advance(2.0)
	check.call(not camp.rest(true, false), "Enforce the Long Rest interval at every fire.")
	camp.advance(camp.SECONDS_PER_HOUR)
	check.call(is_equal_approx(rules.hours_until_long_rest, 15.0), "Exploration advances the world clock.")
	field.player.position = fight.DEN + Vector2.RIGHT * 26
	rules.boar_hp = 9
	for seed_value in 100:
		if Fighter.new(seed_value).initiative().first:
			rules._dice.seed = seed_value
			break
	field.save.flush()
	fight._start_fight()
	check.call(not field.save.flush(), "Never checkpoint a partially resolved turn.")
	FightTests._finish(fight, check)
	if fight.active:
		fight.act(fight.Action.DODGE)
		check.call(not camp.rest(false, true), "Combat cannot be interrupted by rest.")
		var before: Dictionary = fight.snapshot()
		check.call(field.save.flush(), "A player decision is a stable checkpoint.")
		var expected := Fighter.new(before.dice_seed)
		expected._dice.state = before.dice_state
		var next_roll := expected.check("Stealth", 15)
		field.queue_free()
		await tree.process_frame
		field = _open(tree, path)
		fight = field.encounter
		check.call(fight.active and fight.snapshot() == before and not fight.duel.action
			and fight.rules.dodging and fight.rules.check("Stealth", 15) == next_roll,
			"Recover the same turn, initiative, action budget and next random roll.")
		fight._leave()
	else:
		check.call(false, "The Fighter survives the initial exchange.")
	fight.rules.boar_hp = 0
	fight._animal.position = Vector2(458, 450)
	field.player.position = feet
	field.save.flush()
	var prior: int = field.save._serial
	field.player.position = feet + Vector2(4, 0)
	field.save.flush()
	var latest: String = field.save._slot(field.save._serial)
	field.queue_free()
	await tree.process_frame
	var interrupted := FileAccess.open(latest, FileAccess.WRITE)
	interrupted.store_string("torn")
	interrupted.close()
	field = _open(tree, path)
	check.call(field.save._serial == prior and field.player.position == feet and field.encounter.cleared
		and field.encounter._animal.collision_layer == 0 and field.encounter._animal.position == Vector2(458, 450)
		and field.encounter.rules.hours_until_long_rest == 15.0 and field.gathering.camp_sites == [site],
		"Recover the previous complete checkpoint with the dead boar and rest cooldown intact.")
	check.call(field.save.clear_progress(), "Clear both test checkpoints before importing the old save.")
	field.queue_free()
	await tree.process_frame
	await _legacy_save(tree, path, check)
	for suffix in ["", ".bak"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
