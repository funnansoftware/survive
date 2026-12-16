extends RefCounted
## Drive the actual boar across changes in exposure with a known d20 sequence.
const FightTests := preload("res://tests/encounter.gd")
const Encounter := preload("res://world/encounter.gd")
const Rolls := preload("res://tests/fighter_rules.gd").Scripted
const BEHIND := Encounter.DEN + Vector2.LEFT * 32
const AHEAD := Encounter.DEN + Vector2.RIGHT * 33
const ROAD := Vector2(534, 450)
const GRASS := Vector2(556, 448)


static func _cover(field, check: Callable) -> void:
	var fight = field.encounter
	var scenery = field.get_node("Scenery")
	var tree: Sprite2D = scenery.trees[0]
	var shade := tree.position + Vector2(-22, 8)
	field.daylight.set_time(12.0)
	check.call(fight.sight.contains(shade) and fight.stealth_dc_at(shade) == 10,
		"The near side of the crown shades a passable point in the boar's cone.")
	check.call(fight.stealth_dc_at(GRASS) == 10
		and fight.stealth_dc_at(Vector2(598, 467)) == 10,
		"Tall grass and reeds both provide light concealment.")
	field.daylight.set_time(14.0)
	check.call(tree.crown_shadow.position.x > tree.position.x and fight.stealth_dc_at(shade) == 15,
		"The shadow moves off the same ground in the afternoon.")
	field.daylight.set_time(16.0)
	check.call(fight.stealth_dc_at(shade) == 10, "A neighboring tree shades the spot later in the day.")
	field.daylight.set_time(12.0)
	scenery.hit_tree(tree, Vector2.RIGHT, true)
	check.call(fight.stealth_dc_at(shade) == 15, "A felled tree no longer offers shade.")
	field.daylight.set_time(23.0)
	var lamp: Vector2 = scenery.LANTERNS[0] + scenery.LAMP_CENTER
	check.call(fight.stealth_dc_at(lamp) == 15 and fight.stealth_dc_at(ROAD) == 0
		and fight.stealth_dc_at(GRASS) == 0,
		"At night a lantern reveals the player while open ground stays dark.")
	field.camp.spawn(ROAD + Vector2.DOWN * 24)
	check.call(fight.stealth_dc_at(ROAD) == 15 and fight.stealth_dc_at(GRASS) == 10,
		"Firelight reveals a player on the road while nearby tall grass still provides cover.")


static func _hearing(field, check: Callable) -> void:
	var fight = field.encounter
	var rolls := Rolls.new([5, 18, 4, 4, 19, 3])
	fight.rules = rolls
	field.daylight.set_time(23.0)
	FightTests._visit(field, AHEAD)
	check.call(fight.sight.contains(AHEAD) and fight.stealth_dc() == 0 and not fight.active,
		"Walking through darkness beyond hearing range cannot start a visual encounter.")
	fight.toggle_sneak()
	fight._obstacles.append(Rect2(Encounter.DEN + Vector2(-18, -4), Vector2(4, 8)))
	FightTests._visit(field, BEHIND)
	check.call(fight.stealth_dc() == 0 and rolls.rolls.size() == 6,
		"An obstacle blocks hearing even within range.")
	fight._obstacles.pop_back()
	fight.advance(0.1)
	check.call(fight.stealth_dc() == 9 and fight.last_stealth_dc == 9 and fight.notice.contains("DC 9")
		and fight.fighter_dice.rolling and not fight.active and rolls.rolls.size() == 5,
		"At 32 pixels behind the boar, 5 + 4 just passes the hearing check.")
	FightTests._visit(field, AHEAD)
	FightTests._visit(field, AHEAD + Vector2.LEFT)
	FightTests._visit(field, Encounter.DEN + Vector2.DOWN * Encounter.CELL)
	check.call(rolls.rolls.size() == 5, "Circling into the cone and back into earshot uses one roll.")
	fight.toggle_sneak()
	check.call(fight.active and fight.log_line.contains("hears") and rolls.rolls.size() == 3,
		"Walking in earshot alerts the boar and goes straight to initiative.")
	FightTests._finish(fight, check)
	field.camp.advance(60.0)
	check.call(field.daylight.hour == 23.0, "Combat pauses the field clock.")
	fight.act(Encounter.Action.FLEE)
	fight.advance(0.1)
	check.call(not fight.active and not fight.sight.contains(field.player.position),
		"Fleeing in earshot outside the cone allows the Fighter to get away.")
	FightTests._visit(field, Encounter.SPAWN)
	fight.toggle_sneak()
	FightTests._visit(field, BEHIND)
	check.call(fight.active and fight.log_line.contains("DC 9") and rolls.rolls.is_empty(),
		"On a fresh approach, missing the hearing DC by one starts combat.")
	FightTests._finish(fight, check)
	fight.act(Encounter.Action.FLEE)


static func _crossing(field, check: Callable) -> void:
	var fight = field.encounter
	var rolls := Rolls.new([6, 18, 4])
	fight.rules = rolls
	field.daylight.set_time(19.0)
	check.call(fight.stealth_dc_at(GRASS) == 10, "Twilight and grass do not stack.")
	fight.toggle_sneak()
	FightTests._visit(field, ROAD)
	check.call(fight.stealth_dc() == 10 and fight.last_stealth_dc == 10
		and fight.notice.contains("Hidden") and rolls.rolls.size() == 2,
		"Twilight gives the Fighter a chance to hide with a total of 10.")
	var data: Dictionary = bytes_to_var(var_to_bytes(fight.snapshot()))
	check.call(fight.valid_snapshot(data) and data.stealth_total == 10,
		"A checkpoint stores the successful total for this crossing.")
	var bad := data.duplicate()
	bad.stealth_total = 8
	check.call(not fight.valid_snapshot(bad), "Reject an impossible hidden total.")
	var legacy := data.duplicate()
	legacy.erase("stealth_total")
	check.call(fight.valid_snapshot(legacy), "Older saves did not record successful totals.")
	fight.restore(legacy)
	field.daylight.set_time(12.0)
	fight.advance(0.1)
	check.call(fight.stealth_dc() == 15 and not fight.active and rolls.rolls.size() == 2,
		"A prior bright-light success stays hidden in daylight.")
	fight.restore(data)
	for hour in [23.0, 19.0, 23.0]:
		field.daylight.set_time(hour)
		fight.advance(0.1)
	check.call(not fight.active and rolls.rolls.size() == 2,
		"Moving between dim light and darkness after loading never grants another roll.")
	FightTests._visit(field, GRASS)
	field.daylight.set_time(12.0)
	fight.advance(0.1)
	check.call(not fight.active and fight.stealth_dc() == 10 and rolls.rolls.size() == 2,
		"The same total still succeeds in tall grass at noon.")
	FightTests._visit(field, ROAD)
	check.call(fight.active and fight.log_line.contains("DC 15") and rolls.rolls.is_empty(),
		"Stepping onto the bright road exposes the Fighter using the saved 10. Only initiative rolls.")
	FightTests._finish(fight, check)
	fight.act(Encounter.Action.FLEE)


static func run(tree, check: Callable) -> void:
	for scenario in [_cover, _hearing, _crossing]:
		var field = load("res://world/field.tscn").instantiate()
		field.save_path = ""
		tree.root.add_child(field)
		scenario.call(field, check)
		field.queue_free()
		await tree.process_frame
