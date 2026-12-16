extends RefCounted
## Turn order and movement for a single encounter. The field resolves each
## step separately so all threatened reactions land before a move completes.
const Fighter := preload("res://rules/fighter.gd")
const BattleGrid := preload("res://rules/battle_grid.gd")
const Actor = Fighter.Actor
const ROSTER: Array[Actor] = [Actor.FIGHTER, Actor.BOAR]

var rules: Fighter
var grid: BattleGrid
var player: Vector2i
var enemies: Dictionary
var target: int
var round_number := 1
var turn_order: Array[int] = []
var turn_index := 0
var player_turn: bool:
	get: return current_id() == Actor.FIGHTER
# Compatibility for the original two-actor field.
var boar: Vector2i:
	get: return enemies.get(_opponent(), Vector2i(-1, -1))
var initiative: Dictionary:
	get:
		return {fighter=score_for(Actor.FIGHTER), boar=score_for(Actor.BOAR),
			fighter_roll=roll_for(Actor.FIGHTER), boar_roll=roll_for(Actor.BOAR),
			first=turn_order.front() == Actor.FIGHTER}
var action: bool
var bonus: bool
var feet: int
var stood: bool
var _applied_to := -1
var _rolls := {}


func _init(fighter: Fighter, board: BattleGrid, pc_cell: Vector2i, boar_cell: Vector2i,
		saved_turn: Dictionary = {}, participants: Dictionary = {}) -> void:
	rules = fighter
	grid = board
	player = pc_cell
	enemies = saved_turn.get("enemies", participants).duplicate()
	if enemies.is_empty():
		enemies[Actor.BOAR] = boar_cell
	target = saved_turn.get("target", enemies.keys()[0])
	turn_order.append(Actor.FIGHTER)
	turn_order.append_array(enemies.keys())
	if saved_turn.is_empty():
		for id in turn_order:
			_rolls[id] = rules.initiative_roll()
			if id != Actor.FIGHTER:
				rules.states[id] = Fighter.fresh_state()
	else:
		_restore(saved_turn)
	turn_order.sort_custom(_earlier)
	if saved_turn.is_empty():
		_begin_turn()
	else:
		turn_index = turn_order.find(Actor.FIGHTER)


func _restore(turn: Dictionary) -> void:
	# Checkpoints are player decision points. Do not roll or renew actions.
	round_number = turn.round_number
	feet = turn.feet
	action = turn.action
	bonus = turn.bonus
	stood = turn.stood
	rules.dodging = turn.dodging
	if turn.has("enemies"):
		_applied_to = turn.applied_to
		_rolls = turn.rolls.duplicate()
		for id in enemies:
			rules.states[id] = turn.states[id].duplicate()
	else:
		_applied_to = Actor.BOAR if turn.applied_mastery else -1
		_rolls = {Actor.FIGHTER: turn.initiative.fighter_roll, Actor.BOAR: turn.initiative.boar_roll}
		rules.sapped = turn.sapped
		rules.vexed = turn.vexed
		rules.reaction = turn.reaction


func snapshot() -> Dictionary:
	var states := {}
	for id in enemies:
		states[id] = rules.states[id].duplicate()
	return {
		player=player, boar=boar, enemies=enemies.duplicate(), target=target,
		round_number=round_number, rolls=_rolls.duplicate(), states=states, applied_to=_applied_to,
		feet=feet, action=action, bonus=bonus, stood=stood, dodging=rules.dodging,
	}


static func _movement(speed: int, standing: bool) -> int:
	# Stand using half the budget. Only whole five-foot steps remain usable.
	return floori(speed / 10.0) * 5 if standing else speed


static func valid_snapshot(turn: Dictionary, exhaustion := 0) -> bool:
	var bounds := Rect2i(Vector2i.ZERO, BattleGrid.SIZE)
	for key in ["player", "boar"]:
		if not turn.get(key) is Vector2i or not bounds.has_point(turn[key]):
			return false
	for key in ["action", "bonus", "stood", "dodging"]:
		if not turn.get(key) is bool:
			return false
	if turn.player == turn.boar or not turn.get("round_number") is int or turn.round_number < 1:
		return false
	var budget := _movement(Fighter.speed_at(exhaustion), turn.stood)
	if not turn.get("feet") is int or turn.feet < 0 or turn.feet > budget or turn.feet % 5 != 0:
		return false
	if not turn.has("enemies"):
		return _valid_legacy(turn)
	for key in ["enemies", "rolls", "states"]:
		if not turn.get(key) is Dictionary:
			return false
	if not turn.get("target") is int or not turn.enemies.has(turn.target):
		return false
	if not turn.get("applied_to") is int:
		return false
	if turn.applied_to != -1 and (turn.action or turn.dodging or not turn.enemies.has(turn.applied_to)):
		return false
	if turn.states.size() != turn.enemies.size() or turn.rolls.size() != turn.enemies.size() + 1:
		return false
	var occupied := {turn.player: true}
	for id in turn.enemies:
		if not id is int or id not in [Actor.BOAR, Actor.SILVER, Actor.DUSK]:
			return false
		var cell = turn.enemies[id]
		if not cell is Vector2i or not bounds.has_point(cell) or occupied.has(cell):
			return false
		occupied[cell] = true
		var state = turn.states.get(id)
		if not state is Dictionary:
			return false
		for key in ["sapped", "vexed", "reaction"]:
			if not state.get(key) is bool:
				return false
		if state.sapped and state.vexed:
			return false
	for id in [Actor.FIGHTER] + turn.enemies.keys():
		var roll = turn.rolls.get(id)
		if not roll is int or roll < 1 or roll > 20:
			return false
	return turn.enemies[turn.target] == turn.boar


static func _valid_legacy(turn: Dictionary) -> bool:
	for key in ["applied_mastery", "sapped", "vexed", "reaction"]:
		if not turn.get(key) is bool:
			return false
	if not turn.get("initiative") is Dictionary:
		return false
	var order: Dictionary = turn.initiative
	for key in ["fighter_roll", "boar_roll"]:
		if not order.get(key) is int or order[key] < 1 or order[key] > 20:
			return false
	return (order.get("fighter") is int and order.get("boar") is int and order.get("first") is bool
		and order.fighter == order.fighter_roll + Fighter.modifier(Fighter.Ability.DEX)
		and order.boar == order.boar_roll and order.first == (order.fighter >= order.boar))


func current_id() -> int:
	return turn_order[turn_index]


func roll_for(id: int) -> int:
	return _rolls.get(id, 0)


func score_for(id: int) -> int:
	return roll_for(id) + rules.initiative_modifier(id)


func _earlier(a: int, b: int) -> bool:
	var diff := score_for(a) - score_for(b)
	return a < b if diff == 0 else diff > 0


func select_target(id: int) -> bool:
	if not enemies.has(id) or rules.hp_for(id) <= 0:
		return false
	target = id
	return true


func join(id: int, cell: Vector2i) -> bool:
	if id not in [Actor.BOAR, Actor.SILVER, Actor.DUSK] or enemies.has(id) or rules.hp_for(id) <= 0:
		return false
	if rules.hp <= 0 or not grid.valid(cell) or cell == player or enemies.values().has(cell):
		return false
	# Those whose initiative slots have passed will act next round.
	var current := current_id()
	enemies[id] = cell
	rules.states[id] = Fighter.fresh_state()
	_rolls[id] = rules.initiative_roll()
	turn_order.append(id)
	turn_order.sort_custom(_earlier)
	turn_index = turn_order.find(current)
	if not enemies.has(target):
		target = id
	return true


func retreat(id: int) -> void:
	if not enemies.has(id):
		return
	var index := turn_order.find(id)
	turn_order.remove_at(index)
	enemies.erase(id)
	_rolls.erase(id)
	rules.states[id] = Fighter.fresh_state()
	if _applied_to == id:
		_applied_to = -1
	if target == id:
		target = -1 if enemies.is_empty() else enemies.keys()[0]
	if index < turn_index:
		turn_index -= 1
	elif index == turn_index:
		if turn_index == turn_order.size():
			turn_index = 0
			if alive():
				round_number += 1
		if alive():
			_begin_turn()


func alive() -> bool:
	if rules.hp > 0:
		for id in enemies:
			if rules.hp_for(id) > 0:
				return true
	return false


func _begin_turn() -> void:
	action = true
	bonus = player_turn
	stood = player_turn and rules.prone
	if player_turn:
		feet = _movement(rules.speed(), stood)
		rules.prone = false
		rules.dodging = false
		_applied_to = -1
	else:
		feet = 40
		rules.states[current_id()].reaction = true


func end_turn() -> void:
	if not alive():
		return
	# Only the mastery refreshed on this turn survives the end of the turn.
	if player_turn:
		for id in enemies:
			if id != _applied_to:
				rules.states[id].sapped = false
				rules.states[id].vexed = false
	turn_index = (turn_index + 1) % turn_order.size()
	if turn_index == 0:
		round_number += 1
	_begin_turn()


func sapped(id: int) -> bool:
	return rules.states[id].sapped


func vexed(id: int) -> bool:
	return rules.states[id].vexed


func reaction(id: int) -> bool:
	return rules.states[id].reaction


func _opponent() -> int:
	return target if player_turn else current_id()


func _actor() -> Vector2i:
	return player if player_turn else boar


func _enemy() -> Vector2i:
	return boar if player_turn else player


# The other combatants block movement and diagonal corners without changing
# the shared terrain. Both the preview and live steps use this same view.
func _board(opponent: int) -> BattleGrid:
	if enemies.size() <= 1:
		return grid
	var view := BattleGrid.new()
	view.blocked = grid.blocked.duplicate()
	view.difficult = grid.difficult
	for id in enemies:
		if id != opponent:
			view.blocked[enemies[id]] = true
	return view


func can_reach(cell: Vector2i) -> bool:
	return _board(_opponent()).adjacent(cell, _enemy())


func adjacent() -> bool:
	return can_reach(_actor())


func reachable() -> Dictionary:
	return _board(_opponent()).reachable(_actor(), _enemy(), feet) if alive() else {}


func route(destination: Vector2i) -> Array[Vector2i]:
	if not alive():
		return []
	return _board(_opponent()).path(_actor(), destination, _enemy(), feet)


func approach() -> Array[Vector2i]:
	if not alive():
		return []
	return _board(_opponent()).approach(_actor(), _enemy(), feet)


func _legal_step(next: Vector2i) -> bool:
	return alive() and feet >= grid.cost(next) and _board(_opponent()).adjacent(_actor(), next, _enemy())


func reactors(from: Vector2i, to: Vector2i) -> Array[int]:
	var ids: Array[int] = []
	if not player_turn or not alive():
		return ids
	for id in turn_order:
		if id == Actor.FIGHTER or not reaction(id) or rules.hp_for(id) <= 0:
			continue
		var board := _board(id)
		if board.adjacent(from, enemies[id]) and not board.adjacent(to, enemies[id]):
			ids.append(id)
	return ids


func provokes(next: Vector2i) -> bool:
	return _legal_step(next) and not reactors(player, next).is_empty()


func _pack(id: int) -> bool:
	if id == Actor.BOAR:
		return false
	var ally := Actor.SILVER if id == Actor.DUSK else Actor.DUSK
	return enemies.has(ally) and rules.hp_for(ally) > 0 and _board(ally).adjacent(player, enemies[ally])


func attack_edge(id: int, pc: bool) -> int:
	return rules.attack_edge(pc, id, not pc and _pack(id))


func opportunity(id := Actor.BOAR) -> Dictionary:
	if not player_turn or rules.hp <= 0 or feet < 5 or not enemies.has(id) or not reaction(id):
		return {}
	if rules.hp_for(id) <= 0 or not _board(id).adjacent(player, enemies[id]):
		return {}
	rules.states[id].reaction = false
	return rules.enemy_attack(id, false, _pack(id))


func step(next: Vector2i) -> bool:
	if not _legal_step(next):
		return false
	feet -= grid.cost(next)
	if player_turn:
		player = next
	else:
		enemies[current_id()] = next
	return true


func attack(charge := false) -> Dictionary:
	if not alive() or not action or rules.hp_for(_opponent()) <= 0 or not adjacent():
		return {}
	action = false
	if not player_turn:
		return rules.enemy_attack(current_id(), charge, _pack(current_id()))
	var result := rules.strike(target)
	if result.success:
		_applied_to = target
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
