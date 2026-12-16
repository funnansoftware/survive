extends RefCounted
## One level-one Fighter and the boar at the fence. Only game decisions
## advance this dice stream. The field owns positions and turn timing.

enum Ability { STR, DEX, CON, INT, WIS, CHA }
const ABILITIES := ["STR", "DEX", "CON", "INT", "WIS", "CHA"]
const SCORES := [16, 14, 14, 8, 13, 10]
const LEVEL := 1
const PROFICIENCY := 2
const WEAPON_PROFICIENCIES := ["Simple", "Martial"]
const TOOL_PROFICIENCIES := ["Woodcutting"]
const ARMOR_TRAINING := ["Light", "Medium", "Heavy", "Shields"]
const SAVE_PROFICIENCIES := [Ability.STR, Ability.CON]
const MAX_HP := 12
const HIT_DIE := 10
const SHORT_REST_HOURS := 1
const LONG_REST_HOURS := 8
const LONG_REST_INTERVAL := 16
const MAX_WINDS := 2
const WIND_DIE := 10
const DAMAGE_DIE := 8
const AXE_DIE := 6
const DEFENSE_BONUS := 1
const AC := 15 + DEFENSE_BONUS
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
var hit_dice := LEVEL
var hours_until_long_rest := 0.0
var boar_hp := BOAR_HP
var winds := MAX_WINDS
var wind_roll := 0
var prone := false
var dodging := false
var sapped := false
var wielding_axe := false
var vexed := false
var damage_die: int:
	get: return AXE_DIE if wielding_axe else DAMAGE_DIE
var reaction := true
var _dice := RandomNumberGenerator.new()


func _init(seed_value: int) -> void:
	_dice.seed = seed_value


static func modifier(index: int) -> int:
	return floori((SCORES[index] - 10) / 2.0)


static func save_bonus(index: int) -> int:
	return modifier(index) + (PROFICIENCY if index in SAVE_PROFICIENCIES else 0)


static func skill_bonus(skill: String) -> int:
	return modifier(SKILLS[skill]) + (PROFICIENCY if skill in TRAINED else 0)


# Field work always makes progress. Training and Strength shorten the job.
static func chop_power() -> int:
	var bonus := PROFICIENCY if "Woodcutting" in TOOL_PROFICIENCIES else 0
	return maxi(1, 1 + modifier(Ability.STR) + bonus)


func initiative() -> Dictionary:
	var fighter_roll := _die(20)
	var fighter := fighter_roll + modifier(Ability.DEX)
	var boar := _die(20)
	return {fighter=fighter, boar=boar, first=fighter >= boar,
		fighter_roll=fighter_roll, boar_roll=boar}


func check(skill: String, dc: int, edge := 0) -> Dictionary:
	return _test(skill_bonus(skill), dc, edge, false)


func attack_edge(fighter: bool) -> int:
	if fighter:
		return int(vexed) - int(prone)
	# Multiple sources on one side never outweigh the opposite side.
	var advantage := prone or boar_hp * 2 <= BOAR_HP
	var disadvantage := dodging or sapped
	return int(advantage) - int(disadvantage)


func strike() -> Dictionary:
	var strength := modifier(Ability.STR)
	var hit := _test(strength + PROFICIENCY, BOAR_AC, attack_edge(true), true)
	vexed = false
	if hit.success:
		_damage(hit, damage_die, 1, strength)
		boar_hp = maxi(0, boar_hp - hit.amount)
		# There is only one opponent in this duel. A new hit refreshes Vex.
		vexed = wielding_axe
		sapped = not wielding_axe
	return hit


func gore(charge: bool) -> Dictionary:
	var hit := _test(3, AC, attack_edge(false), true)
	sapped = false
	if hit.success:
		_damage(hit, 6, 2 if charge else 1, 1)
		hp = maxi(0, hp - hit.amount)
		if charge:
			prone = true
	return hit


func second_wind() -> int:
	if winds <= 0 or hp <= 0 or hp >= MAX_HP:
		wind_roll = 0
		return 0
	wind_roll = _die(WIND_DIE)
	var restored := mini(MAX_HP - hp, wind_roll + LEVEL)
	hp += restored
	winds -= 1
	return restored


func advance_hours(hours: float) -> void:
	if hours > 0.0:
		hours_until_long_rest = maxf(0.0, hours_until_long_rest - hours)
		if is_zero_approx(hours_until_long_rest):
			hours_until_long_rest = 0.0


# Apply a completed, uninterrupted rest. The field decides when it is safe.
func rest(long_rest: bool, use_die := false) -> Dictionary:
	if hp <= 0 or (long_rest and hours_until_long_rest > 0.0):
		return {}
	var prior_hp := hp
	var prior_winds := winds
	var roll := 0
	if long_rest:
		hp = MAX_HP
		hit_dice = LEVEL
		winds = MAX_WINDS
		# The interval starts at the end of the eight hours of rest.
		hours_until_long_rest = LONG_REST_INTERVAL
	else:
		advance_hours(SHORT_REST_HOURS)
		winds = mini(MAX_WINDS, winds + 1)
		if use_die and hit_dice > 0 and hp < MAX_HP:
			roll = _die(HIT_DIE)
			hit_dice -= 1
			hp = mini(MAX_HP, hp + maxi(1, roll + modifier(Ability.CON)))
	return {healed=hp - prior_hp, roll=roll, winds=winds - prior_winds}


func _die(sides: int) -> int:
	return _dice.randi_range(1, sides)


func _test(bonus: int, target: int, edge: int, attack: bool) -> Dictionary:
	var roll := _die(20)
	var rolls := PackedInt32Array([roll])
	if edge != 0:
		var other := _die(20)
		rolls.append(other)
		roll = maxi(roll, other) if edge > 0 else mini(roll, other)
	var total := roll + bonus
	var critical := attack and roll == 20
	var success := critical or (total >= target and not (attack and roll == 1))
	return {roll=roll, rolls=rolls, bonus=bonus, total=total, success=success, critical=critical,
		amount=0, damage_rolls=PackedInt32Array(), edge=edge}


func _damage(hit: Dictionary, sides: int, count: int, bonus: int) -> void:
	hit.amount = bonus
	for i in (count * 2 if hit.critical else count):
		var face := _die(sides)
		hit.damage_rolls.append(face)
		hit.amount += face
