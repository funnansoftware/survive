extends RefCounted

const Fighter := preload("res://rules/fighter.gd")

# Exercise exact boundaries without depending on a particular RNG algorithm.
class Scripted extends Fighter:
	var rolls: Array

	func _init(values: Array) -> void:
		super(0)
		rolls = values

	func _die(sides: int) -> int:
		var rolled: int = rolls.pop_front()
		assert(rolled >= 1 and rolled <= sides)
		return rolled


static func run(check: Callable) -> void:
	var saves := [5, 2, 4, -1, 1, 0]
	for index in Fighter.ABILITIES.size():
		check.call(Fighter.save_bonus(index) == saves[index], "Only STR and CON saves are trained.")
	check.call(Fighter.SKILLS.size() == 18 and Fighter.skill_bonus("Stealth") == 4
		and Fighter.skill_bonus("Survival") == 3 and Fighter.skill_bonus("Nature") == -1,
		"Apply proficiency only to trained skills.")
	var rolls := Scripted.new([7, 9, 2, 12, 18, 4, 1, 20])
	var order := rolls.initiative()
	check.call(order.fighter == 9 and order.boar == 9 and order.first, "Fighter wins ties.")
	check.call(order.fighter_roll == 7 and order.boar_roll == 9, "Initiative retains both natural d20s.")
	var survival := rolls.check("Survival", 15, 1)
	var stealth := rolls.check("Stealth", 9, -1)
	check.call(survival.success and not stealth.success,
		"Advantage takes the high roll, disadvantage the low one. Matching the DC succeeds.")
	check.call(survival.rolls == PackedInt32Array([2, 12]) and survival.roll == 12
		and stealth.rolls == PackedInt32Array([18, 4]) and stealth.roll == 4,
		"Preserve the original order of both d20s alongside the chosen result.")
	check.call(rolls.check("Athletics", 6).success and not rolls.check("Nature", 20).success,
		"Natural ones and twenties do not override a skill check's DC.")

	var fight := Scripted.new([6, 3, 20, 5, 13, 2, 4, 15, 3, 1, 7, 2])
	var hit := fight.strike()
	check.call(hit.success and hit.total == Fighter.BOAR_AC and hit.amount == 6
		and fight.boar_hp == 7 and fight.sapped, "A hit deals damage and applies Sap.")
	check.call(hit.rolls == PackedInt32Array([6]) and hit.damage_rolls == PackedInt32Array([3]),
		"Keep the natural attack and damage dice separate from modifiers.")
	var miss := fight.gore(true)
	check.call(miss.edge == -1 and miss.roll == 5 and not miss.success and not fight.sapped
		and not fight.prone and fight.hp == 12, "A missed charge consumes Sap without knocking down.")
	check.call(miss.rolls == PackedInt32Array([20, 5]) and miss.damage_rolls.is_empty(),
		"A missed charge rolls no damage dice.")
	var charge := fight.gore(true)
	check.call(charge.edge == 0 and charge.amount == 7 and fight.hp == 5 and fight.prone,
		"A charge that hits AC 16 rolls an extra die and knocks the fighter prone.")
	check.call(charge.damage_rolls == PackedInt32Array([2, 4]), "Retain both charge dice.")
	check.call(fight.strike().edge == -1, "Attacking from prone gives disadvantage.")
	fight.boar_hp = 6
	fight.dodging = true
	check.call(fight.gore(false).edge == 0, "Dodge cancels both prone and bloodied advantage.")
	fight.prone = false
	fight.dodging = false
	check.call(fight.gore(false).edge == 1, "Bloodied Fury starts at six HP.")

	var critical := Scripted.new([20, 8, 8])
	var crit := critical.strike()
	check.call(crit.amount == 19 and critical.boar_hp == 0 and crit.damage_rolls == PackedInt32Array([8, 8]),
		"A critical hit doubles the damage dice only. HP stops at zero.")
	var rush := Scripted.new([20, 1, 2, 3, 4]).gore(true)
	check.call(rush.damage_rolls == PackedInt32Array([1, 2, 3, 4]) and rush.amount == 11,
		"A critical charge retains all four damage dice in order.")
	var healing := Scripted.new([10, 1])
	check.call(healing.second_wind() == 0 and healing.winds == 2, "Full health preserves Second Wind.")
	healing.hp = 10
	check.call(healing.second_wind() == 2 and healing.hp == 12 and healing.wind_roll == 10,
		"Keep the rolled d10 even when full health caps healing.")
	healing.hp = 2
	check.call(healing.second_wind() == 2 and healing.hp == 4 and healing.winds == 0 and healing.wind_roll == 1,
		"A level 1 Fighter starts with two uses of Second Wind.")
	check.call(healing.second_wind() == 0 and healing.wind_roll == 0, "An unavailable Wind clears its die.")
	_test_rest(check)

	var a := Fighter.new(317)
	var b := Fighter.new(317)
	check.call(a.initiative() == b.initiative() and a.strike() == b.strike()
		and a.gore(true) == b.gore(true), "An encounter seed reproduces rolls and damage.")


static func _test_rest(check: Callable) -> void:
	var fighter := Scripted.new([1, 10])
	fighter.hp = 2
	fighter.winds = 0
	fighter.boar_hp = 4
	var saved := fighter.rest(false)
	check.call(saved == {healed=0, roll=0, winds=1} and fighter.hp == 2 and fighter.winds == 1
		and fighter.hit_dice == 1, "A Short Rest can restore one Wind without spending the Hit Die.")
	var spent := fighter.rest(false, true)
	check.call(spent == {healed=3, roll=1, winds=1} and fighter.hp == 5 and fighter.winds == 2
		and fighter.hit_dice == 0, "Spending a Hit Die heals 1d10 + CON.")
	check.call(fighter.rest(false, true) == {healed=0, roll=0, winds=0} and fighter.rolls == [10]
		and fighter.winds == 2, "Short Rests cannot replenish Hit Dice or exceed maximum Wind uses.")

	fighter.winds = 0
	var full := fighter.rest(true)
	check.call(full == {healed=7, roll=0, winds=2} and fighter.hp == 12 and fighter.hit_dice == 1
		and fighter.winds == 2 and fighter.boar_hp == 4 and fighter.hours_until_long_rest == 16.0,
		"A Long Rest refills the Fighter's resources without healing the boar.")
	fighter.rest(false, true)
	check.call(fighter.hit_dice == 1 and fighter.rolls == [10] and fighter.hours_until_long_rest == 15.0,
		"One hour passes on a Short Rest at full health, preserving the die.")
	fighter.hp = 11
	var capped := fighter.rest(false, true)
	check.call(capped.healed == 1 and capped.roll == 10 and fighter.hp == 12 and fighter.hit_dice == 0,
		"Hit Die healing is capped, keeping the natural roll for the overhead die.")
	fighter.advance_hours(13.75)
	fighter.hp = 1
	check.call(fighter.rest(true).is_empty() and fighter.hp == 1 and fighter.hit_dice == 0
		and fighter.hours_until_long_rest == 0.25, "An early Long Rest cannot advance the clock or heal.")
	fighter.advance_hours(0.25)
	check.call(not fighter.rest(true).is_empty(), "Exactly 16 hours after waking, a new Long Rest can begin.")
	for i in 160:
		fighter.advance_hours(0.1)
	check.call(fighter.hours_until_long_rest == 0.0, "Fractional ticks never leave a tiny rest cooldown.")
	fighter.advance_hours(24.0)
	fighter.hp = 0
	fighter.winds = 0
	check.call(fighter.rest(false, true).is_empty() and fighter.rest(true).is_empty()
		and fighter.hours_until_long_rest == 0.0 and fighter.hp == 0 and fighter.winds == 0,
		"Neither rest can revive an unconscious Fighter.")
