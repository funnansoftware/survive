extends RefCounted
## Turn order, action budgets and legal movement. The field resolves a route
## one step at a time so it can pause for a reaction before the fighter leaves.

const Fighter := preload("res://rules/fighter.gd")
const BattleGrid := preload("res://rules/battle_grid.gd")

enum Actor { FIGHTER, BOAR }
const ROSTER: Array[Actor] = [Actor.FIGHTER, Actor.BOAR]

var rules: Fighter
var grid: BattleGrid
var player: Vector2i
var boar: Vector2i
var initiative: Dictionary
var round_number := 1
var turn_order := ROSTER.duplicate()
var turn_index := 0
var player_turn: bool:
	get: return turn_order[turn_index] == Actor.FIGHTER
var action: bool
var bonus: bool
var feet: int
var stood: bool
var _applied_mastery := false


func _init(fighter: Fighter, board: BattleGrid, pc_cell: Vector2i, boar_cell: Vector2i) -> void:
	rules = fighter
	grid = board
	player = pc_cell
	boar = boar_cell
	initiative = rules.initiative()
	if not initiative.first:
		turn_order.reverse()
	_begin_turn()


func alive() -> bool:
	return rules.hp > 0 and rules.boar_hp > 0


func _begin_turn() -> void:
	action = true
	bonus = player_turn
	stood = player_turn and rules.prone
	if player_turn:
		feet = 15 if stood else 30
		rules.prone = false
		rules.dodging = false
		_applied_mastery = false
	else:
		feet = 40
		rules.reaction = true


func end_turn() -> void:
	if not alive():
		return
	# Unused Sap or Vex expires at the end of the fighter's next turn.
	if player_turn and not _applied_mastery:
		rules.sapped = false
		rules.vexed = false
	turn_index = (turn_index + 1) % turn_order.size()
	if turn_index == 0:
		round_number += 1
	_begin_turn()


func _actor() -> Vector2i:
	return player if player_turn else boar


func _enemy() -> Vector2i:
	return boar if player_turn else player


func adjacent() -> bool:
	return grid.adjacent(player, boar)


func reachable() -> Dictionary:
	return grid.reachable(_actor(), _enemy(), feet) if alive() else {}


func route(target: Vector2i) -> Array[Vector2i]:
	if not alive():
		return []
	return grid.path(_actor(), target, _enemy(), feet)


func approach() -> Array[Vector2i]:
	if not alive():
		return []
	return grid.approach(_actor(), _enemy(), feet)


func _legal_step(next: Vector2i) -> bool:
	return alive() and feet >= grid.cost(next) and grid.adjacent(_actor(), next, _enemy())


func provokes(next: Vector2i) -> bool:
	return player_turn and rules.reaction and _legal_step(next) and adjacent() and not grid.adjacent(next, boar)


func opportunity() -> Dictionary:
	if not alive() or not player_turn or not rules.reaction or not adjacent() or feet < 5:
		return {}
	rules.reaction = false
	return rules.gore(false)


func step(next: Vector2i) -> bool:
	if not _legal_step(next):
		return false
	feet -= grid.cost(next)
	if player_turn:
		player = next
	else:
		boar = next
	return true


func attack(charge := false) -> Dictionary:
	if not alive() or not action or not adjacent():
		return {}
	action = false
	if not player_turn:
		return rules.gore(charge)
	var result := rules.strike()
	_applied_mastery = result.success
	return result


func wind() -> int:
	if not alive() or not player_turn or not bonus:
		return 0
	var restored := rules.second_wind()
	if restored > 0:
		bonus = false
	return restored


func dodge() -> bool:
	if not alive() or not player_turn or not action:
		return false
	rules.dodging = true
	action = false
	return true
