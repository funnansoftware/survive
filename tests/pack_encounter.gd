extends RefCounted
## Exercise the live field, touch targets and checkpoint across the same wolf encounter.
const Actor := preload("res://rules/fighter.gd").Actor
const Initiative := preload("res://world/initiative_hud.gd")
const CampTests := preload("res://tests/camp.gd")
const FightTests := preload("res://tests/encounter.gd")


static func _start(field, together: bool) -> void:
	var fight = field.encounter
	# On the open road, both wolves are in range. Only their facing changes.
	field.player.position = Vector2(958, 450)
	fight.body_for(Actor.SILVER).position = Vector2(1010, 450)
	fight.body_for(Actor.DUSK).position = Vector2(1010, 476)
	fight.animals[Actor.DUSK].brain.reset()
	fight.animals[Actor.SILVER].brain.facing = Vector2.LEFT
	fight.animals[Actor.DUSK].brain.facing = Vector2.LEFT if together else Vector2.RIGHT
	fight._update_sight()
	# Godot 4.8 rolls 19, 11, 12 for initiative, then 17 and 7 for a lethal hit.
	fight.rules._dice.seed = 92
	fight._start_fight("", Actor.SILVER)


static func _select(field, check: Callable) -> void:
	var fight = field.encounter
	for i in 12:
		if fight.fighter_dice.rolling:
			break
		fight.advance(0.1)
	for id in [Actor.FIGHTER, Actor.SILVER, Actor.DUSK]:
		var dice = fight.dice_for(id)
		check.call(dice.rolling and dice.faces == PackedInt32Array([fight.duel.roll_for(id)]),
			"Each participant rolls its own initiative die.")
	var last := Initiative.slot(fight.hud_frame(), 2, 3, false)
	FightTests._tap(field, last.get_center())
	check.call(FightTests._centered(field, Actor.DUSK) and fight.locked and fight.duel.target == Actor.SILVER,
		"While rolling, follow the displayed portrait order without changing targets.")
	FightTests._finish(fight, check)
	var duel = fight.duel
	check.call(duel.turn_order == [Actor.FIGHTER, Actor.DUSK, Actor.SILVER]
		and duel.target == Actor.SILVER, "The first target can act last in initiative.")
	check.call(FightTests._centered(field, Actor.FIGHTER),
		"The first turn takes the camera back from a portrait tapped during initiative.")
	var slot := Initiative.slot(fight.hud_frame(), duel.turn_order.find(Actor.DUSK), 3, false)
	FightTests._tap(field, slot.get_center())
	check.call(FightTests._centered(field, Actor.DUSK) and duel.target == Actor.DUSK and not field.hud.open,
		"Tap the other wolf's portrait to center and target it.")
	FightTests._pad(field, JOY_BUTTON_LEFT_SHOULDER)
	check.call(duel.target == Actor.SILVER, "The controller cycles through living opponents.")
	var body: Vector2 = fight.body_for(Actor.DUSK).get_global_transform_with_canvas().origin
	FightTests._tap(field, body + Vector2.UP * 12)
	check.call(duel.target == Actor.DUSK and duel.action and duel.feet == 30 and not fight.locked,
		"Selecting a different wolf in the field spends no movement or action.")


static func run(tree, check: Callable) -> void:
	var phone := SubViewport.new()
	phone.size = Vector2i(270, 480)
	tree.root.add_child(phone)
	var field = load("res://world/field.tscn").instantiate()
	field.save_path = ""
	phone.add_child(field)
	_start(field, false)
	var fight = field.encounter
	check.call(fight.duel.enemies.keys() == [Actor.SILVER],
		"A nearby wolf facing away can miss the initial encounter.")
	field._follow(5.0)
	var overview: Vector2 = field.camera.position
	FightTests._finish(fight, check)
	check.call(FightTests._centered(field, Actor.FIGHTER), "Center the opening turn on a tall screen.")
	var wolf := Initiative.slot(fight.hud_frame(), 1, 2, false)
	FightTests._tap(field, wolf.get_center())
	check.call(FightTests._centered(field, Actor.SILVER), "Center the wolf on a tall screen above the usual grid center.")
	FightTests._tap(field, field.hud.battle.button(fight.Action.DODGE).get_center())
	field._follow(5.0)
	check.call(field.camera.position == overview and not fight.duel.action,
		"Choosing an action restores the full grid and its portrait offset.")
	phone.queue_free()
	await tree.process_frame

	var path := "user://pack-test-%d-%d.sav" % [OS.get_process_id(), Time.get_ticks_usec()]
	field = CampTests._open(tree, path)
	_start(field, true)
	fight = field.encounter
	_select(field, check)
	var before: Dictionary = fight.snapshot()
	check.call(field.save.flush(), "Checkpoint the selected target at a player decision.")
	field.queue_free()
	await tree.process_frame

	field = CampTests._open(tree, path)
	fight = field.encounter
	check.call(fight.active and fight.snapshot() == before and fight.duel.target == Actor.DUSK,
		"Reload the same combatants, grid, initiative, target, action budget and dice stream.")
	if fight.active:
		check.call(FightTests._centered(field, Actor.FIGHTER), "Resume the saved turn centered on the Fighter.")
		FightTests._tap(field, field.hud.battle.button(fight.Action.ATTACK).get_center())
		FightTests._finish(fight, check)
		check.call(fight.active and fight.rules.hp_for(Actor.DUSK) == 0
			and fight.body_for(Actor.DUSK).collision_layer == 0 and fight.body_for(Actor.DUSK).visible
			and fight.rules.hp_for(Actor.SILVER) == fight.rules.WOLF_HP
			and fight.duel.target == Actor.SILVER and Actor.DUSK not in fight.duel.turn_order
			and not fight.duel.action, "A fallen wolf stays on the field. Combat continues with the survivor.")
		FightTests._pad(field, JOY_BUTTON_RIGHT_SHOULDER)
		FightTests._finish(fight, check)
		check.call(fight.active and fight.duel.round_number == 2 and fight.duel.player_turn
			and fight.rules.hp == 7, "Only Silver Wolf replies before the next round.")
	check.call(field.save.clear_progress(), "Remove both wolf checkpoints.")
	field.queue_free()
	await tree.process_frame
