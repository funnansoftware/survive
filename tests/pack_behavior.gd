extends RefCounted
## Exercise sound, late initiative and retreat through the live field.
const Actor := preload("res://rules/fighter.gd").Actor
const FieldSave := preload("res://world/field_save.gd")
const CampTests := preload("res://tests/camp.gd")
const FightTests := preload("res://tests/encounter.gd")
const PackTests := preload("res://tests/pack_encounter.gd")


static func _sneak(field, check: Callable) -> void:
	var fight = field.encounter
	field.daylight.set_time(21.5)
	field.player.position = Vector2(868, 441)
	var silver = fight.animals[Actor.SILVER]
	var dusk = fight.animals[Actor.DUSK]
	silver.body.position = Vector2(894, 441)
	dusk.body.position = Vector2(934, 463)
	dusk.brain.reset()
	fight._update_sight()
	# Two overlapping hearing circles share one check. Dusk then leaves and
	# returns while Silver still remembers the original success.
	var rolls := FightTests.Rolls.new([7, 6, 20, 8])
	fight.rules = rolls
	fight.toggle_sneak()
	check.call(not fight.active and silver.total == 11 and dusk.total == 11 and rolls.rolls.size() == 3,
		"Stealth at DC 11 covers both wolves hearing one step.")
	dusk.body.position.x += 100
	fight._update_sight()
	fight._watch()
	check.call(not fight.active and silver.total == 11 and dusk.total == 0,
		"Moving out of range rearms only the returning wolf.")
	dusk.body.position.x -= 100
	fight._update_sight()
	fight._watch()
	check.call(fight.active and fight.duel.enemies.keys() == [Actor.DUSK] and rolls.rolls.is_empty(),
		"Only the returning wolf catches the Fighter on a failed check.")
	FightTests._finish(fight, check)


static func _hearing(field, check: Callable) -> void:
	var fight = field.encounter
	var silver = fight.animals[Actor.SILVER]
	var sound := Vector2(900, 438)
	fight.make_noise(sound, 100)
	check.call(not silver.brain.investigating, "The daytime pack ignores a distant sound.")
	field.daylight.set_time(22.0)
	fight.make_noise(sound, 100)
	var before: float = silver.body.position.distance_to(sound)
	fight.advance(0.25)
	check.call(silver.brain.investigating and silver.body.position.distance_to(sound) < before
		and not fight.animals[Actor.DUSK].brain.investigating and not fight.active,
		"After dark only the wolf in earshot investigates the original sound.")


static func _chopping(field, check: Callable) -> void:
	var silver = field.encounter.animals[Actor.SILVER]
	silver.body.position = Vector2(805, 450)
	field.player.position = Vector2(826, 374)
	var gathering = field.gathering
	gathering.pack.add(gathering.Pack.Item.AXE, 1)
	gathering.pack.toggle_equip(0)
	gathering._find_target()
	gathering.interact()
	gathering.advance(0.2, field.hero, field.reflection)
	check.call(not silver.brain.investigating, "The backswing is quiet.")
	gathering.advance(0.2, field.hero, field.reflection)
	check.call(gathering.target.cut > 0 and silver.brain.investigating,
		"The first axe contact draws the nearby wolf even while the trunk stands.")


static func _join(field, check: Callable) -> void:
	PackTests._start(field, false)
	var fight = field.encounter
	FightTests._finish(fight, check)
	fight.act(fight.Action.DODGE)
	fight.act(fight.Action.END)
	check.call(fight._motion == "howl" and not fight.duel.enemies.has(Actor.DUSK),
		"Silver calls the unaware wolf before it enters initiative.")
	for i in 20:
		if fight.dice_for(Actor.DUSK).rolling:
			break
		fight.advance(0.1)
	check.call(fight.dice_for(Actor.DUSK).rolling and fight.duel.roll_for(Actor.DUSK) == 12
		and fight.duel.turn_order == [Actor.FIGHTER, Actor.DUSK, Actor.SILVER],
		"Dusk rolls into the existing order without rerolling the other turns.")
	FightTests._finish(fight, check)
	check.call(fight.active and fight.duel.player_turn and fight.duel.round_number == 2,
		"The pack takes its turns and returns control to the Fighter.")


static func _retreat(field, check: Callable) -> void:
	PackTests._start(field, true)
	var fight = field.encounter
	FightTests._finish(fight, check)
	fight.select_target(Actor.DUSK)
	fight.rules._dice.seed = 17 # A hit dealing five damage leaves two HP.
	fight.act(fight.Action.ATTACK)
	FightTests._finish(fight, check)
	var dusk = fight.animals[Actor.DUSK]
	var distance: float = dusk.body.position.distance_to(field.player.position)
	fight.act(fight.Action.END)
	check.call(FightTests._centered(field, Actor.DUSK), "Center Dusk Wolf before it retreats.")
	var fighter := FightTests.Initiative.slot(fight.hud_frame(), 0, 3, false)
	FightTests._tap(field, fighter.get_center())
	check.call(FightTests._centered(field, Actor.FIGHTER), "Inspect the Fighter before the wolf runs.")
	fight.advance(0.4)
	fight.advance(0.05)
	check.call(fight._motion == "run" and FightTests._centered(field, Actor.DUSK),
		"Resume following the active wolf as it runs away.")
	for i in 20:
		if fight.duel.current_id() != Actor.DUSK:
			break
		fight.advance(0.2)
	check.call(fight.duel.current_id() == Actor.SILVER and FightTests._centered(field, Actor.SILVER),
		"Follow the next wolf when the retreat changes initiative.")
	FightTests._finish(fight, check)
	check.call(FightTests._centered(field, Actor.FIGHTER), "Return to the Fighter at the start of the next round.")
	check.call(dusk.brain.fleeing and fight.rules.hp_for(Actor.DUSK) == 2
		and dusk.body.position.distance_to(field.player.position) > distance,
		"A wounded wolf runs away alive on its turn.")
	check.call(fight.active and fight.duel.player_turn and fight.duel.target == Actor.SILVER
		and fight.duel.enemies.keys() == [Actor.SILVER], "Its packmate stays in combat.")


static func _pending_noise(tree, path: String, check: Callable) -> void:
	var field = CampTests._open(tree, path)
	var fight = field.encounter
	field.player.position = Vector2(958, 450)
	fight.body_for(Actor.BOAR).position = Vector2(1010, 450)
	fight.body_for(Actor.SILVER).position = Vector2(958, 502)
	fight.body_for(Actor.DUSK).position = Vector2(1290, 650)
	fight.rules._dice.seed = 92
	fight._start_fight()
	FightTests._finish(fight, check)
	fight.act(fight.Action.ATTACK)
	FightTests._finish(fight, check)
	check.call(fight.duel.enemies.keys() == [Actor.BOAR] and field.save.flush(),
		"Checkpoint a noisy strike before the nearby wolf hears it at turn end.")
	field.queue_free()
	await tree.process_frame
	field = CampTests._open(tree, path)
	fight = field.encounter
	if fight.active:
		fight.act(fight.Action.END)
		check.call(fight.duel.enemies.has(Actor.SILVER) and not fight.duel.enemies.has(Actor.DUSK),
			"The wolf facing away joins on hearing the saved strike. Its distant mate stays put.")
		FightTests._finish(fight, check)
	else:
		check.call(false, "Restore the boar encounter before resolving the sound.")
	check.call(field.save.clear_progress(), "Remove the noise checkpoints.")
	field.queue_free()
	await tree.process_frame


static func _twilight(tree, path: String, check: Callable) -> void:
	# The v2 format added a clock and a saved Stealth total to single-boar saves.
	var record := FieldSave._read("res://tests/field-4.7.2.sav")
	record.version = 2
	record.serial = 1
	record.hours = 45.5
	record.encounter.stealth_total = 0
	var body := var_to_bytes(record)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(FieldSave._digest(body))
	file.store_buffer(body)
	file.close()
	var field = CampTests._open(tree, path)
	var fight = field.encounter
	check.call(field.daylight.total_hours == 45.5 and fight.active and not fight.duel.action
		and fight.duel.enemies.keys() == [Actor.BOAR] and fight.rules.hp_for(Actor.DUSK) == fight.rules.WOLF_HP,
		"A v2 save retains the night, spent action and boar encounter with a fresh pack at the den.")
	check.call(field.save.clear_progress(), "Remove the v2 fixture.")
	field.queue_free()
	await tree.process_frame


static func run(tree, check: Callable) -> void:
	for scenario in [_sneak, _hearing, _chopping, _join, _retreat]:
		var field = CampTests._open(tree, "")
		scenario.call(field, check)
		field.queue_free()
		await tree.process_frame
	var path := "user://pack-behavior-%d-%d.sav" % [OS.get_process_id(), Time.get_ticks_usec()]
	await _pending_noise(tree, path, check)
	await _twilight(tree, path, check)
