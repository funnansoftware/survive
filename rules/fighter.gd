extends RefCounted
## One level-one Fighter and the boar at the fence. Only game decisions
## advance this dice stream. The field owns positions and turn timing.

enum Ability { STR, DEX, CON, INT, WIS, CHA }
const ABILITIES := ["STR", "DEX", "CON", "INT", "WIS", "CHA"]
const SCORES := [16, 14, 14, 8, 13, 10]
const PROFICIENCY := 2
const MAX_HP := 12
const AC := 16
const BOAR_HP := 13
const BOAR_AC := 11
const SKILLS := {
	"Athletics": Ability.STR,
	"Acrobatics": Ability.DEX, "Sleight of Hand": Ability.DEX, "Stealth": Ability.DEX,
	"Arcana": Ability.INT, "History": Ability.INT, "Investigation": Ability.INT,
	"Nature": Ability.INT, "Religion": Ability.INT,
	"Animal Handling": Ability.WIS, "Insight": Ability.WIS, "Medicine": Ability.WIS,
	"Perception": Ability.WIS, "Survival": Ability.WIS,
	"Deception": Ability.CHA, "Intimidation": Ability.CHA,
	"Performance": Ability.CHA, "Persuasion": Ability.CHA,
}
const TRAINED := ["Athletics", "Perception", "Survival", "Stealth"]

var hp := MAX_HP
var boar_hp := BOAR_HP
var winds := 2
var prone := false
var dodging := false
var sapped := false
var reaction := true
var _dice := RandomNumberGenerator.new()


func _init(seed_value: int) -> void:
	_dice.seed = seed_value


static func modifier(index: int) -> int:
	return floori((SCORES[index] - 10) / 2.0)


static func save_bonus(index: int) -> int:
	return modifier(index) + (PROFICIENCY if index in [Ability.STR, Ability.CON] else 0)


static func skill_bonus(skill: String) -> int:
	return modifier(SKILLS[skill]) + (PROFICIENCY if skill in TRAINED else 0)


func initiative() -> Dictionary:
	var fighter := _die(20) + modifier(Ability.DEX)
	var boar := _die(20)
	return {fighter=fighter, boar=boar, first=fighter >= boar}


func check(skill: String, dc: int, edge := 0) -> Dictionary:
	return _test(skill_bonus(skill), dc, edge, false)


func strike() -> Dictionary:
	var strength := modifier(Ability.STR)
	var hit := _test(strength + PROFICIENCY, BOAR_AC, -1 if prone else 0, true)
	if hit.success:
		hit.amount = _damage(8, 1, hit.critical) + strength
		boar_hp = maxi(0, boar_hp - hit.amount)
		sapped = true
	return hit


func gore(charge: bool) -> Dictionary:
	# Multiple sources on one side never outweigh the opposite side.
	var advantage := prone or boar_hp * 2 <= BOAR_HP
	var disadvantage := dodging or sapped
	var hit := _test(3, AC, int(advantage) - int(disadvantage), true)
	sapped = false
	if hit.success:
		hit.amount = _damage(6, 2 if charge else 1, hit.critical) + 1
		hp = maxi(0, hp - hit.amount)
		if charge:
			prone = true
	return hit


func second_wind() -> int:
	if winds <= 0 or hp <= 0 or hp >= MAX_HP:
		return 0
	var restored := mini(MAX_HP - hp, _die(10) + 1)
	hp += restored
	winds -= 1
	return restored


func _die(sides: int) -> int:
	return _dice.randi_range(1, sides)


func _test(bonus: int, target: int, edge: int, attack: bool) -> Dictionary:
	var roll := _die(20)
	if edge != 0:
		var other := _die(20)
		roll = maxi(roll, other) if edge > 0 else mini(roll, other)
	var total := roll + bonus
	var critical := attack and roll == 20
	var success := critical or (total >= target and not (attack and roll == 1))
	return {roll=roll, bonus=bonus, total=total, success=success, critical=critical,
		amount=0, edge=edge}


func _damage(sides: int, count: int, critical: bool) -> int:
	var amount := 0
	for i in (count * 2 if critical else count):
		amount += _die(sides)
	return amount
