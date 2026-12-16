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
	check.call(rolls.check("Survival", 15, 1).success and not rolls.check("Stealth", 9, -1).success,
		"Advantage takes the high roll, disadvantage the low one. Matching the DC succeeds.")
	check.call(rolls.check("Athletics", 6).success and not rolls.check("Nature", 20).success,
		"Natural ones and twenties do not override a skill check's DC.")

	var fight := Scripted.new([6, 3, 20, 5, 13, 2, 4, 15, 3, 1, 7, 2])
	var hit := fight.strike()
	check.call(hit.success and hit.total == Fighter.BOAR_AC and hit.amount == 6
		and fight.boar_hp == 7 and fight.sapped, "A hit deals damage and applies Sap.")
	var miss := fight.gore(true)
	check.call(miss.edge == -1 and miss.roll == 5 and not miss.success and not fight.sapped
		and not fight.prone and fight.hp == 12, "A missed charge consumes Sap without knocking down.")
	var charge := fight.gore(true)
	check.call(charge.edge == 0 and charge.amount == 7 and fight.hp == 5 and fight.prone,
		"A charge that hits AC 16 rolls an extra die and knocks the fighter prone.")
	check.call(fight.strike().edge == -1, "Attacking from prone gives disadvantage.")
	fight.boar_hp = 6
	fight.dodging = true
	check.call(fight.gore(false).edge == 0, "Dodge cancels both prone and bloodied advantage.")
	fight.prone = false
	fight.dodging = false
	check.call(fight.gore(false).edge == 1, "Bloodied Fury starts at six HP.")

	var critical := Scripted.new([20, 8, 8])
	check.call(critical.strike().amount == 19 and critical.boar_hp == 0,
		"A critical hit doubles the damage dice only. HP stops at zero.")
	var healing := Scripted.new([10, 1])
	check.call(healing.second_wind() == 0 and healing.winds == 2, "Full health preserves Second Wind.")
	healing.hp = 10
	check.call(healing.second_wind() == 2 and healing.hp == 12, "Report only actual healing.")
	healing.hp = 2
	check.call(healing.second_wind() == 2 and healing.hp == 4 and healing.winds == 0
		and healing.second_wind() == 0, "Two uses of Second Wind per field visit.")

	var a := Fighter.new(317)
	var b := Fighter.new(317)
	check.call(a.initiative() == b.initiative() and a.strike() == b.strike()
		and a.gore(true) == b.gore(true), "An encounter seed reproduces rolls and damage.")
