extends Node2D
## The field owns time and presentation. Dice and legal moves live in rules/.
const Fighter := preload("res://rules/fighter.gd")
const Grid := preload("res://rules/battle_grid.gd")
const Duel := preload("res://rules/duel.gd")
const Boar := preload("res://actors/boar.gd")
const ICONS := preload("res://art/ui/fighter.png")
const CENTER := Vector2(510, 450)
const ORIGIN := Vector2(406, 398)
const CELL := 26
const DEN := Vector2i(2, 2)
const SPAWN := Vector2(720, 450)
const NO_CELL := Vector2i(-1, -1)

enum Mode { FIELD, TRAIL, FIGHT, RESULT }
enum Choice { FIGHT, SNEAK, LEAVE }
enum Action { ATTACK, DODGE, WIND, END, FLEE }

signal animation_finished

var party: Array[Fighter] = [Fighter.new(randi())]
# The lead Fighter is the only combatant in the current encounter.
var rules: Fighter:
	get: return party[0]
	set(value): party[0] = value
var duel: Duel
var mode := Mode.FIELD
var active: bool:
	get: return mode != Mode.FIELD
var locked: bool:
	get: return _duration > 0
var cleared := false
var reach := {}
var cursor := NO_CELL
var selected := -1
var hint := ""
var log_line := ""
var result := ""
var detected := false
var float_text := ""
var float_age := 1.0
var float_origin := Vector2.ZERO
var float_color := Color.WHITE
var _field: Node2D
var _player: CharacterBody2D
var _audio: Node
var _animal := Node2D.new()
var _sprite := Boar.new()
var _reflection := Boar.new()
var _back_quits := true
var _leaving := false
var _entry := Vector2.ZERO
var _trail_roll := {}
var _duration := 0.0
var _elapsed := 0.0
var _motion := ""
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _stride := 0.0
var _clock := 0.0
var _progress := 0.0
var _contact := false
var _warning := NO_CELL


func setup(field, mirror: ShaderMaterial) -> void:
	_field = field
	_player = field.player
	_audio = field.get_node("Audio")
	_animal.position = point(DEN)
	field.get_node("Actors").add_child(_animal)
	field.get_node("Scenery").shadow(_animal, Vector2.ZERO, 16, 4)
	_animal.add_child(_sprite)
	_reflection.material = mirror
	_reflection.scale.y = -0.84
	field.get_node("Reflections").add_child(_reflection)
	_pose()


static func point(cell: Vector2i) -> Vector2:
	return ORIGIN + Vector2(cell) * CELL


static func cell_at(world: Vector2) -> Vector2i:
	return Vector2i(((world - ORIGIN) / CELL).round())


func focus() -> Vector2:
	if mode == Mode.TRAIL:
		return (_player.position + _animal.position) * 0.5 + Vector2(0, -4)
	return CENTER + Vector2(0, -3)


func _terrain() -> Grid:
	var board := Grid.new()
	# Use the actual solid props, including the repaired or still open fence gap.
	var solids: Array[Rect2] = []
	for body in _field.get_node("Actors").find_children("*", "StaticBody2D", true, false):
		var hit: CollisionShape2D = body.get_child(0)
		var shape: RectangleShape2D = hit.shape
		solids.append(Rect2(hit.global_position - shape.size / 2, shape.size).grow(CELL * 0.5))
	for y in Grid.SIZE.y:
		for x in Grid.SIZE.x:
			var cell := Vector2i(x, y)
			var feet := point(cell)
			for box in solids:
				if box.has_point(feet):
					board.blocked[cell] = true
					break
			if _field.tracks.is_mud(feet) or _field.rain.is_wet(feet):
				board.difficult[cell] = true
	return board


func _start_cell(board: Grid) -> Vector2i:
	var nearest := Vector2i(7, 2)
	for y in Grid.SIZE.y:
		for x in Grid.SIZE.x:
			var cell := Vector2i(x, y)
			if not board.valid(cell) or cell == DEN:
				continue
			if point(cell).distance_squared_to(_entry) < point(nearest).distance_squared_to(_entry):
				nearest = cell
	return nearest


func advance(delta: float) -> void:
	_clock += delta
	float_age += delta
	if not active and not cleared and not _field.hud.open and not _field.gathering.busy:
		var distance := _player.position.distance_to(CENTER)
		var near_animal := _player.position.distance_to(_animal.position)
		if distance > 89 and near_animal > 75:
			_leaving = false
		var approaching := near_animal < 24 and _entry.distance_to(point(DEN)) >= 24
		if (not _leaving and (distance <= 68 or near_animal <= 52)) or approaching:
			_discover()
	if locked:
		_elapsed += delta
		_progress = minf(1.0, _elapsed / _duration)
		if _motion == "walk":
			_player.position = _from.lerp(_to, _progress)
		elif _motion == "run":
			var previous := _animal.position
			_animal.position = _from.lerp(_to, _progress)
			_stride += previous.distance_to(_animal.position)
		if _progress >= 1.0:
			_duration = 0.0
			_motion = ""
			animation_finished.emit()
	_pose()
	if active and not _field.hud.open:
		_field.hud.queue_redraw()
		queue_redraw()


func posing() -> bool:
	return duel != null and _motion != "walk"


func _pose() -> void:
	if cleared:
		return
	var facing := _animal.position - _player.position
	var hero := "guard"
	var beast := "idle"
	var t := _progress
	match _motion:
		"run":
			beast = "walk"
			facing = _from - _to
		"swing", "gore":
			if _motion == "swing":
				hero = "attack"
			else:
				beast = "attack"
			t *= 0.45
		"strike", "impact":
			if _motion == "strike":
				hero = "attack"
				beast = "hurt" if _contact else "idle"
			else:
				beast = "attack"
				hero = "hurt" if _contact else "guard"
			t = 0.45 + t * 0.55
		"heal":
			hero = "heal"
		"fall":
			hero = "down" if rules.hp == 0 else "guard"
			beast = "down" if rules.boar_hp == 0 else "idle"
	if mode == Mode.RESULT:
		hero = "down" if rules.hp == 0 else "guard"
		beast = "down" if rules.boar_hp == 0 else "idle"
		t = 1.0
	if posing():
		var tick := fmod(_clock * 1.25, 1.0) if hero == "guard" else (_progress if hero == "hurt" else t)
		_field.hero.combat(facing, hero, tick)
		_field.reflection.combat(facing, hero, tick)
	var beat := _progress if beast == "hurt" else t
	_sprite.pose(-facing, _stride, _clock, beast, beat)
	_reflection.position = _animal.position
	_reflection.pose(-facing, _stride, _clock, beast, beat)


func _play(kind: String, seconds: float) -> void:
	_motion = kind
	_duration = seconds
	_elapsed = 0.0
	_progress = 0.0
	await animation_finished


func _discover() -> void:
	_entry = _player.position
	_field.controls._release()
	_field.gathering._focus(null)
	_field.gathering.hide()
	_field.hud._seconds = 0.0
	_field.hud._pickups.clear()
	if not active:
		_back_quits = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	mode = Mode.TRAIL
	_warning = NO_CELL
	cursor = NO_CELL
	selected = 0
	_audio.cue("tracks")
	if _trail_roll.is_empty():
		_trail_roll = rules.check("Survival", 12)
	detected = _trail_roll.success
	log_line = _check_text("Survival", _trail_roll, 12)
	hint = "You find cover. Sneak with advantage." if detected else "The boar is foraging by the fence."


func _check_text(skill: String, roll: Dictionary, dc: int) -> String:
	return "%s   %d + %d = %d   vs   DC %d" % [skill, roll.roll, roll.bonus, roll.total, dc]


func choose(index: int) -> void:
	if mode != Mode.TRAIL or locked:
		return
	if index == Choice.LEAVE:
		_leave(false)
		return
	if index == Choice.SNEAK:
		var check := rules.check("Stealth", 15, int(detected))
		log_line = _check_text("Stealth", check, 15)
		hint = "You slip through the grass." if check.success else "A branch snaps. The boar turns!"
		_audio.cue("roll")
		await _play("sneak", 1.35)
		if check.success:
			_result("Slipped past", "The boar wanders off. The road is clear.")
			return
	_start_fight()


func _start_fight() -> void:
	mode = Mode.FIGHT
	selected = -1
	var board := _terrain()
	duel = Duel.new(rules, board, _start_cell(board), DEN)
	var order := duel.initiative
	log_line = "Initiative    Fighter %d    Boar %d" % [order.fighter, order.boar]
	hint = "You act first" if duel.player_turn else "The boar acts first"
	_audio.cue("roll")
	_from = _player.position
	_to = point(duel.player)
	await _play("walk", 0.15)
	await _play("initiative", 1.15)
	if not duel.player_turn:
		await _enemy_turn()
	if duel.alive():
		_ready_player()


func _ready_player() -> void:
	_warning = NO_CELL
	cursor = NO_CELL
	selected = -1
	reach = duel.reachable()
	if duel.stood:
		hint = "Stood up for 15 ft. Your turn."
	elif duel.adjacent():
		hint = "Within reach. Moving away risks a hit."
	else:
		hint = "Tap a tile to move or the boar to attack."


func can_use(index: int) -> bool:
	if mode != Mode.FIGHT or not duel.player_turn or locked:
		return false
	match index:
		Action.ATTACK, Action.DODGE, Action.FLEE:
			return duel.action
		Action.WIND:
			return duel.bonus and rules.winds > 0 and rules.hp < rules.MAX_HP
		Action.END:
			return true
	return false


func act(index: int) -> void:
	if locked or mode != Mode.FIGHT or not duel.player_turn:
		return
	if not can_use(index):
		if index == Action.WIND:
			hint = "At full health" if rules.hp == rules.MAX_HP else "Second Wind unavailable"
		else:
			hint = "Action spent. Move, use Wind or end turn."
		return
	selected = -1
	cursor = NO_CELL
	_warning = NO_CELL
	match index:
		Action.ATTACK:
			if not duel.adjacent():
				var path := duel.approach()
				if path.is_empty() or not duel.grid.adjacent(path[-1], duel.boar):
					hint = "Out of reach. Move closer or end turn."
					return
				await _walk(path)
			await _attack()
			if duel.alive():
				reach = duel.reachable()
				hint = "Sap applied. Move or end turn." if rules.sapped else "Miss. Move or end turn."
		Action.DODGE:
			duel.dodge()
			log_line = "Dodge    Harder to hit until your turn"
			hint = "Dodging. Move, use Wind or end turn."
		Action.WIND:
			var healed := duel.wind()
			_audio.cue("heal")
			_float(_player.position, "+%d" % healed, Color("b6ff94"))
			log_line = "Second Wind    +%d HP    %d left" % [healed, rules.winds]
			await _play("heal", 0.66)
			hint = "Bonus action spent"
		Action.END:
			duel.end_turn()
			await _enemy_turn()
			if duel.alive():
				_ready_player()
		Action.FLEE:
			# Spend the action to disengage and return to the edge of the encounter.
			_player.position = _entry
			_leave(false)


func move_to(cell: Vector2i) -> void:
	if mode != Mode.FIGHT or locked or not duel.player_turn:
		return
	if cell == duel.boar:
		act(Action.ATTACK)
		return
	if not reach.has(cell):
		hint = "Choose a highlighted tile"
		return
	var path := duel.route(cell)
	if path.is_empty():
		return
	var previous := duel.player
	for step in path:
		if rules.reaction and _warning != cell and duel.grid.adjacent(previous, duel.boar) and not duel.grid.adjacent(step, duel.boar):
			_warning = cell
			cursor = cell
			hint = "Risk a free hit? Confirm again to move."
			return
		previous = step
	_warning = NO_CELL
	cursor = NO_CELL
	selected = -1
	await _walk(path)
	if duel.alive():
		reach = duel.reachable()
		hint = "In reach. Attack or dodge." if duel.action and duel.adjacent() else "%d ft left to move" % duel.feet


func _walk(path: Array[Vector2i]) -> void:
	for next in path:
		if duel.provokes(next):
			await _attack(false, true)
			if not duel.alive():
				return
		if not duel.step(next):
			return
		_from = _player.position if duel.player_turn else _animal.position
		_to = point(next)
		await _play("walk" if duel.player_turn else "run", 0.145 if duel.player_turn else 0.103)


func _enemy_turn() -> void:
	reach.clear()
	hint = "Boar's turn"
	await _play("think", 0.46)
	var path := duel.approach()
	var charge := Grid.charge(duel.boar, path, duel.player)
	await _walk(path)
	if duel.adjacent():
		await _attack(charge)
	if duel.alive():
		duel.end_turn()


func _attack(charge := false, reaction := false) -> void:
	var pc := duel.player_turn and not reaction
	var kind := "swing" if pc else "gore"
	hint = "Fighter attacks" if pc else ("Boar charges!" if charge else "Boar attacks")
	if reaction:
		hint = "Opportunity attack!"
	_audio.cue(kind)
	await _play(kind, 0.23)
	var hit := duel.opportunity() if reaction else duel.attack(charge)
	_contact = hit.success
	var label := "Fighter" if pc else ("Charge" if charge else "Boar")
	var edge := " (adv)" if hit.edge == 1 else (" (dis)" if hit.edge == -1 else "")
	var outcome := "Miss"
	if _contact:
		outcome = ("Crit " if hit.critical else "") + "-%d HP" % hit.amount
	if rules.prone:
		outcome += "  Prone"
	log_line = "%s%s   %d + %d = %d   %s" % [label, edge, hit.roll, hit.bonus, hit.total, outcome]
	_audio.cue("hit" if _contact else "miss")
	_float(_animal.position if pc else _player.position, "-%d" % hit.amount if _contact else "Miss",
		Color("ffde85") if pc else Color("ff9986"))
	await _play("strike" if pc else "impact", 0.31)
	if not duel.alive():
		await _play("fall", 0.67)
		if rules.hp <= 0:
			_result("Defeated", "Recover at the crossroads with your pack.")
		else:
			_result("Victory", "The west road is safe to explore.")
	elif not pc:
		await _play("recover", 0.58)


func _float(where: Vector2, label: String, color: Color) -> void:
	float_text = label
	float_origin = where
	float_color = color
	float_age = 0


func _result(title: String, body: String) -> void:
	result = title
	mode = Mode.RESULT
	hint = body
	selected = 0
	_audio.cue("defeat" if rules.hp == 0 else "victory")


func resolve(retry: bool) -> void:
	if mode != Mode.RESULT or locked:
		return
	if retry or rules.hp == 0:
		rules = Fighter.new(randi())
		_animal.position = point(DEN)
		_player.position = _entry if retry else SPAWN
		duel = null
		reach.clear()
		float_age = 1.0
		_trail_roll.clear()
		if retry:
			_discover()
			return
	_leave(result != "Defeated")


func _leave(won: bool) -> void:
	mode = Mode.FIELD
	cleared = won
	_leaving = true
	_animal.visible = not won
	_reflection.visible = not won
	_animal.position = point(DEN)
	rules.sapped = false
	rules.prone = false
	rules.dodging = false
	rules.reaction = true
	duel = null
	_warning = NO_CELL
	float_age = 1.0
	reach.clear()
	get_tree().quit_on_go_back = _back_quits
	_field.controls._release()
	_field.gathering.show()
	_field.gathering._find_target()
	_field.hud.queue_redraw()
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE and active:
		get_tree().quit_on_go_back = _back_quits


func _draw() -> void:
	if cleared:
		return
	if mode != Mode.FIGHT:
		if mode != Mode.RESULT:
			for i in 6:
				var pos := Vector2(646 - i * 17, 452 + (-3 if i % 2 else 3))
				draw_texture_rect_region(ICONS, Rect2(pos - Vector2(8, 8), Vector2(16, 16)),
					Rect2(104, 0, 16, 16), Color("f5d68ec9"))
		return
	for y in Grid.SIZE.y:
		for x in Grid.SIZE.x:
			var cell := Vector2i(x, y)
			if not duel.grid.valid(cell):
				continue
			var rect := Rect2(point(cell) - Vector2(12, 12), Vector2(25, 25))
			var color := Color("a5dcdb") if not duel.grid.difficult.has(cell) else Color("ffc070")
			var available := reach.has(cell) and not locked
			draw_rect(rect, Color(color, 0.15) if available else Color("10181e21"))
			draw_rect(rect, Color(color, 0.53 if available else 0.15), false)
			if available and duel.grid.difficult.has(cell):
				for j in 2:
					draw_rect(Rect2(rect.position + Vector2(3 + j * 3, 19), Vector2(2, 3)), color)
			if cell == duel.player or cell == duel.boar or cell == cursor:
				var border := Color("ffd781") if cell == duel.player else Color("ff7761")
				if cell == cursor:
					border = Color.WHITE
				draw_rect(rect.grow(-1), border, false, 2)
