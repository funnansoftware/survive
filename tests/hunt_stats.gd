extends RefCounted

const Fighter := preload("res://rules/fighter.gd")
const Rolls := preload("res://tests/fighter_rules.gd").Scripted
const Duel := preload("res://rules/duel.gd")
const Grid := preload("res://rules/battle_grid.gd")
const Sheet := preload("res://world/fighter_sheet.gd")


static func run(check: Callable) -> void:
	var rules := Fighter.new(0)
	check.call(rules.food_hours == 12 and not rules.hungry() and rules.penalty() == 0,
		"Start fed for half a day.")
	for i in 60:
		rules.advance_hours(0.1)
	check.call(rules.hungry() and rules.exhaustion == 0, "Six hours left warns before penalties.")
	rules.advance_hours(5)
	rules.rest(false)
	check.call(rules.food_hours == 0 and rules.exhaustion == 1 and rules.speed() == 25,
		"A short rest can use the last food and cause exhaustion.")
	rules.advance_hours(11)
	check.call(rules.eat(1) and rules.unfed_hours == 0 and rules.exhaustion == 1,
		"Eating resets the hunger timer. Exhaustion remains until a fed Long Rest.")
	rules.advance_hours(12.5)
	check.call(rules.unfed_hours == 11.5 and rules.exhaustion == 1,
		"Running out again starts a fresh twelve-hour wait for the second level.")
	rules.advance_hours(0.5)
	check.call(rules.exhaustion == 2 and rules.penalty() == 4 and rules.speed() == 20,
		"After twelve consecutive unfed hours, lose four on d20 tests and ten feet of speed.")
	rules.advance_hours(72)
	check.call(rules.exhaustion == 2 and rules.unfed_hours == 12 and rules.hp == Fighter.MAX_HP,
		"Prolonged hunger stops at two levels without damaging the Fighter.")
	check.call(not rules.eat(0) and not rules.eat(-1) and rules.eat(30)
		and rules.food_hours == 24 and not rules.eat(1), "Meals respect capacity and reject invalid portions.")
	rules.rest(true)
	check.call(rules.exhaustion == 1 and rules.food_hours == 16 and rules.rest(true).is_empty()
		and rules.food_hours == 16, "Recover one level on a fed Long Rest. A blocked rest costs nothing.")
	rules.advance_hours(16)
	rules.eat(8)
	rules.rest(true)
	check.call(rules.exhaustion == 1 and rules.food_hours == 0,
		"Finishing the Long Rest with exactly zero food prevents recovery.")

	var save := rules.survival_snapshot()
	var loaded := Fighter.new(1)
	loaded.restore_survival(save)
	check.call(Fighter.valid_survival(save) and loaded.survival_snapshot() == save,
		"Survival state survives a checkpoint.")
	loaded.restore_survival({})
	check.call(loaded.food_hours == 12 and loaded.exhaustion == 0 and loaded.unfed_hours == 0,
		"Older saves get the starting food supply.")
	check.call(not Fighter.valid_survival({}), "Explicit survival data requires all fields.")
	for invalid in [{food_hours=NAN}, {food_hours=25.0}, {food_hours=1.0, unfed_hours=2.0},
			{unfed_hours=12.0}, {unfed_hours=-1.0}, {exhaustion=0}, {exhaustion=3}]:
		check.call(not Fighter.valid_survival(save.merged(invalid, true)),
			"Reject invalid food and exhaustion data.")

	var fight := Rolls.new([10, 9, 10, 10, 4, 13, 13, 3, 3])
	fight.advance_hours(24)
	var order := fight.initiative()
	check.call(order.fighter == 8 and order.boar == 9 and not order.first
		and fight.initiative_modifier(Fighter.Actor.SILVER) == 2, "Only Fighter initiative loses four.")
	check.call(not fight.check("Stealth", 11).success and fight.skill_modifier("Stealth") == 0
		and Sheet.save_text(fight, Fighter.Ability.STR).contains("Save +1"),
		"The sheet and skill checks use the same d20 penalty.")
	var hit := fight.strike()
	check.call(hit.success and hit.bonus == 1 and hit.amount == 7, "Reduce accuracy but preserve damage.")
	fight.cloak_equipped = true
	var miss := fight.enemy_attack(Fighter.Actor.SILVER, false, false)
	check.call(fight.armor_class() == 17 and miss.total == 16 and not miss.success,
		"The hide cloak turns a hit at AC 16 into a miss.")
	fight.cloak_equipped = false
	check.call(fight.enemy_attack(Fighter.Actor.SILVER, false, false).success and fight.second_wind() == 4,
		"Removing the cloak restores normal defense. Exhaustion leaves healing unchanged.")

	var tired := Rolls.new([10, 11])
	tired.advance_hours(12)
	var duel := Duel.new(tired, Grid.new(), Vector2i(2, 2), Vector2i(4, 2))
	check.call(not duel.player_turn and duel.feet == 40, "Reduced initiative lets the boar go first.")
	duel.end_turn()
	var turn := duel.snapshot()
	check.call(duel.feet == 25 and Duel.valid_snapshot(turn, 1), "The Fighter has five steps left.")
	turn.feet = 30
	check.call(not Duel.valid_snapshot(turn, 1), "Reject extra movement beyond the exhausted speed.")
	duel.end_turn()
	tired.prone = true
	duel.end_turn()
	check.call(duel.stood and duel.feet == 10 and Duel.valid_snapshot(duel.snapshot(), 1),
		"Standing spends half of the reduced speed, leaving two full steps.")
