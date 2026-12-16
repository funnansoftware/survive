extends Node2D
## The field owns time and presentation. Dice and legal moves live in rules/.
const Fighter := preload("res://rules/fighter.gd")
const Grid := preload("res://rules/battle_grid.gd")
const Duel := preload("res://rules/duel.gd")
const Boar := preload("res://actors/boar.gd")
const Hero := preload("res://actors/hero.gd")
const RollDisplay := preload("res://world/roll_display.gd")
const Sight := preload("res://rules/sight.gd")
const Daylight := preload("res://world/daylight.gd")
const CELL := 26
const COMBAT_HEIGHT := 384
const DEN := Vector2(432, 450)
const SPAWN := Vector2(720, 450)
const NO_CELL := Vector2i(-1, -1)
const SIGHT_RANGE := 130.0
const HEARING_RANGE := 32.0
const STEALTH_DC := 15
const HEARING_DC := 9

enum Action { ATTACK, DODGE, WIND, END, FLEE }

signal animation_finished

var party: Array[Fighter] = [Fighter.new(randi())]
# The lead Fighter is the only combatant in the current encounter.
var rules: Fighter:
	get: return party[0]
	set(value): party[0] = value
var duel: Duel
var active: bool:
	get: return duel != null
var locked: bool:
	get: return _duration > 0
var cleared: bool:
	get: return not active and rules.boar_hp == 0
var preparing := false
var fighter_dice := RollDisplay.new()
var boar_dice := RollDisplay.new()
var sneaking := false
var last_stealth_dc := STEALTH_DC
var sight := Sight.new(SIGHT_RANGE, deg_to_rad(38.0))
var _hearing := Sight.new(HEARING_RANGE, PI)
var notice := ""
var notice_color := Color.WHITE
var notice_time := 0.0
var reach := {}
var cursor := NO_CELL
var selected := -1
var hint := ""
var log_line := ""
var show_result: bool:
	get:
		# A quick miss or heal can finish before the floating number fades.
		if not locked and cursor == NO_CELL and selected < 0:
			return float_age < 0.92
		return _motion in ["initiative", "strike", "impact", "recover", "damage", "heal"]
var float_text := ""
var float_age := 1.0
var float_origin := Vector2.ZERO
var float_color := Color.WHITE
var _field: Node2D
var _player: CharacterBody2D
var _audio: Node
var _animal := CharacterBody2D.new()
var _sprite := Boar.new()
var _reflection := Boar.new()
var _back_quits := true
var _facing := Vector2.RIGHT
var _origin := Vector2.ZERO
var _stealth_total := 0
var _disengaged := false
var _fence_repaired := false
var _obstacles: Array[Rect2] = []
var _campfires: Array[Rect2] = []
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
	material = ShaderMaterial.new()
	material.shader = preload("res://world/perception.gdshader")
	_player = field.player
	_audio = field.get_node("Audio")
	_animal.position = DEN
	var body := CollisionShape2D.new()
	var shape := CapsuleShape2D.new()
	shape.radius = 5
	shape.height = 26
	body.shape = shape
	body.rotation = PI / 2
	_animal.add_child(body)
	field.get_node("Actors").add_child(_animal)
	field.get_node("Scenery").shadow(_animal, Vector2.ZERO, 16, 4)
	_animal.add_child(_sprite)
	_reflection.material = mirror
	_reflection.scale.y = -0.84
	field.get_node("Reflections").add_child(_reflection)
	_update_sight()
	_pose()


func can_snapshot() -> bool:
	# A suspended animation may have spent an action without resolving it.
	return not locked and not preparing and (not active or (duel.player_turn and duel.alive()))


func snapshot() -> Dictionary:
	return {
		player=_player.position, view=_field.hero._view, sneaking=sneaking,
		hidden=_stealth_total > 0, stealth_total=_stealth_total,
		disengaged=_disengaged, boar=_animal.position, facing=_facing, boar_hp=rules.boar_hp,
		hp=rules.hp, winds=rules.winds, hit_dice=rules.hit_dice,
		hours_until_long_rest=rules.hours_until_long_rest,
		dice_seed=rules._dice.seed, dice_state=rules._dice.state,
		turn=duel.snapshot() if active else {},
	}


func valid_snapshot(data: Dictionary) -> bool:
	for key in ["player", "boar"]:
		if not data.get(key) is Vector2:
			return false
		var feet: Vector2 = data[key]
		if not feet.is_finite() or feet != feet.clamp(Vector2(16, 36), _field.size - Vector2(16, 9)):
			return false
	for key in ["sneaking", "hidden", "disengaged"]:
		if not data.get(key) is bool:
			return false
	if data.has("stealth_total"):
		var total = data.stealth_total
		if not total is int:
			return false
		if data.hidden:
			if total < HEARING_DC or total > 20 + Fighter.skill_bonus("Stealth"):
				return false
		elif total != 0:
			return false
	if not data.get("facing") is Vector2 or data.facing not in [Vector2.LEFT, Vector2.RIGHT]:
		return false
	var limits := {hp=Fighter.MAX_HP, boar_hp=Fighter.BOAR_HP, winds=Fighter.MAX_WINDS,
		hit_dice=Fighter.LEVEL, view=Hero.Facing.size() - 1}
	for key in limits:
		if not data.get(key) is int or data[key] < 0 or data[key] > limits[key]:
			return false
	if data.hp == 0 or not data.get("dice_seed") is int or not data.get("dice_state") is int:
		return false
	var hours = data.get("hours_until_long_rest")
	if not hours is float or not is_finite(hours) or hours < 0 or hours > Fighter.LONG_REST_INTERVAL:
		return false
	if not data.get("turn") is Dictionary:
		return false
	var turn: Dictionary = data.turn
	if turn.is_empty():
		return not data.hidden or data.sneaking
	return (data.boar_hp > 0 and not data.sneaking and not data.hidden and Duel.valid_snapshot(turn)
		and data.player == data.boar + Vector2(turn.player - turn.boar) * CELL)


func restore(data: Dictionary) -> void:
	# Called on a fresh field, after restoring the obstacles and equipment.
	_player.position = data.player
	_field.reflection.position = data.player
	_field.hero._view = data.view
	_field.reflection._view = data.view
	_animal.position = data.boar
	_facing = data.facing
	sneaking = data.sneaking
	# Earlier saves only recorded whether the original DC 15 was met.
	_stealth_total = data.get("stealth_total", STEALTH_DC if data.hidden else 0)
	_disengaged = data.disengaged
	rules.hp = data.hp
	rules.boar_hp = data.boar_hp
	rules.winds = data.winds
	rules.hit_dice = data.hit_dice
	rules.hours_until_long_rest = data.hours_until_long_rest
	rules._dice.seed = data.dice_seed
	rules._dice.state = data.dice_state
	if cleared:
		_animal.collision_layer = 0
	var turn: Dictionary = data.turn
	if turn.is_empty():
		_update_sight()
		_field.hero.pose(Vector2.ZERO, 0, 0, sneaking)
		_field.reflection.pose(Vector2.ZERO, 0, 0, sneaking)
	else:
		_enter_board()
		_origin = _animal.position - Vector2(turn.boar) * CELL
		duel = Duel.new(rules, _terrain(), turn.player, turn.boar, turn)
		_ready_player()
		if not duel.action:
			hint = "Action spent. Move or end turn."
	_pose()
	_field.hud.queue_redraw()


func point(cell: Vector2i) -> Vector2:
	return _origin + Vector2(cell) * CELL


func cell_at(world: Vector2) -> Vector2i:
	return Vector2i(((world - _origin) / CELL).round())


func focus() -> Vector2:
	# On the 270px field, the top row needs room for the Fighter's hood
	# below the enemy bar. Leave the last row just clear of the buttons.
	return point(Grid.SIZE / 2) + Vector2(0, -9)


static func camera_offset(height: float) -> float:
	# Aim the grid at the middle of the bottom portion of a tall display.
	return maxf(0.0, (height - COMBAT_HEIGHT) * 0.5)


static func combat_frame(view: Vector2, focus_y: float) -> Rect2:
	var height := minf(view.y, COMBAT_HEIGHT)
	# Follow the board up if the camera is still easing in or hits the map edge.
	var top := clampf(roundf(focus_y - height * 0.5), 0.0, view.y - height)
	return Rect2(0, top, view.x, height)


func hud_frame() -> Rect2:
	var center := get_global_transform_with_canvas() * focus()
	return combat_frame(get_viewport_rect().size, center.y)


func field_lookahead(half_width: float) -> float:
	# On narrow phones, frame the boar clear of the portrait before detection.
	var offset := _animal.position - _player.position
	var margin := 80.0 if offset.x < 0 else 40.0
	var extra := maxf(0.0, SIGHT_RANGE + margin - half_width)
	if cleared or extra == 0:
		return 0.0
	var weight := 1.0 - smoothstep(SIGHT_RANGE + 24, SIGHT_RANGE + 120, offset.length())
	return clampf(offset.x * 0.56, -extra, extra) * weight


func _update_sight() -> void:
	# Trunks, rails and posts share their real world footprints with the grid.
	_fence_repaired = _field.gathering.repaired
	_obstacles.clear()
	_campfires.clear()
	for body in _field.get_node("Actors").find_children("*", "StaticBody2D", true, false):
		var hit: CollisionShape2D = body.get_child(0)
		var shape: RectangleShape2D = hit.shape
		# A low fire blocks a step but doesn't hide the traveller.
		var barriers := _campfires if body.is_in_group("campfire") else _obstacles
		barriers.append(Rect2(hit.global_position - shape.size / 2, shape.size))
	sight.update(_animal.position, Vector2.ZERO if cleared else _facing, _obstacles)
	_hearing.update(_animal.position, Vector2.ZERO if cleared else _facing, _obstacles)
	queue_redraw()


func _terrain() -> Grid:
	var board := Grid.new()
	var bounds := Rect2(Vector2(16, 36), _field.size - Vector2(32, 45))
	var barriers := _obstacles + _campfires
	for y in Grid.SIZE.y:
		for x in Grid.SIZE.x:
			var cell := Vector2i(x, y)
			var feet := point(cell)
			if not bounds.has_point(feet):
				board.blocked[cell] = true
			for box in barriers:
				if box.grow(CELL * 0.5).has_point(feet):
					board.blocked[cell] = true
					break
			if _field.tracks.is_mud(feet) or _field.rain.is_wet(feet):
				board.difficult[cell] = true
	return board


func _start_cell(board: Grid, boar: Vector2i) -> Vector2i:
	var nearest := NO_CELL
	var best := INF
	for y in Grid.SIZE.y:
		for x in Grid.SIZE.x:
			var cell := Vector2i(x, y)
			if not board.valid(cell) or cell == boar:
				continue
			var distance := point(cell).distance_squared_to(_player.position)
			if distance < best:
				best = distance
				nearest = cell
	return nearest


func _notify(message: String, color := Color("ffdf8d")) -> void:
	notice = message
	notice_color = color
	notice_time = 2.2
	_field.hud.queue_redraw()


func toggle_sneak() -> void:
	if active or _field.hud.open or _field.gathering.busy:
		return
	sneaking = not sneaking
	_stealth_total = 0
	_notify("Sneaking" if sneaking else "Walking")
	queue_redraw()
	_watch()


func stealth_dc() -> int:
	return stealth_dc_at(_player.position)


# Risk for a given exposure. The cone separately limits which points are seen.
func stealth_dc_at(point: Vector2) -> int:
	match _field.daylight.exposure_at(point):
		Daylight.Exposure.DARK:
			if _animal.position.distance_squared_to(point) > HEARING_RANGE * HEARING_RANGE:
				return 0
			return 0 if Sight.obstructed(_animal.position, point, _obstacles) else HEARING_DC
		Daylight.Exposure.SHADE, Daylight.Exposure.GRASS, Daylight.Exposure.DIM:
			return STEALTH_DC - 5
		_:
			return STEALTH_DC


# A dark stretch within the cone (DC 0) continues a crossing. Only leaving
# both the cone and hearing range entirely (-1) rearms the next check.
func _crossing_dc() -> int:
	if sight.contains(_player.position):
		return stealth_dc()
	if _animal.position.distance_squared_to(_player.position) <= HEARING_RANGE * HEARING_RANGE:
		if stealth_dc() == HEARING_DC:
			return HEARING_DC
	return -1


func _watch() -> void:
	if _field.gathering.repaired != _fence_repaired:
		_update_sight()
	if cleared:
		return
	var dc := _crossing_dc()
	if dc < 0:
		_stealth_total = 0
		_disengaged = false
		return
	if dc == 0 or _disengaged:
		return
	# Reuse one result through changes in cover, even if the light gets worse.
	if _stealth_total > 0:
		if _stealth_total < dc:
			last_stealth_dc = dc
			_start_fight("Stealth  %d   DC %d" % [_stealth_total, dc])
		return
	if sneaking:
		last_stealth_dc = dc
		var roll := rules.check("Stealth", dc)
		fighter_dice.toss(20, roll.rolls)
		var check := "Stealth  %d + %d = %d   DC %d" % [roll.roll, roll.bonus, roll.total, dc]
		_audio.cue("roll")
		if roll.success:
			_stealth_total = roll.total
			_field.save.request()
			_notify(check + "   Hidden", Color("baff9a"))
			return
		_start_fight(check)
	else:
		_audio.cue("tracks")
		_start_fight("The boar hears you" if dc == HEARING_DC else "The boar sees you")


func try_engage(screen := Vector2.INF) -> bool:
	if active or cleared or _field.hud.open or _field.gathering.busy:
		return false
	if screen.is_finite():
		var world := get_global_transform_with_canvas().affine_inverse() * screen
		if not Rect2(_animal.position - Vector2(18, 25), Vector2(36, 28)).has_point(world):
			return false
	var offset := _animal.position - _player.position
	if offset.length() > SIGHT_RANGE or absf(offset.y) > CELL * (Grid.SIZE.y - 1):
		_notify("Move closer to the boar")
		return true
	if Sight.obstructed(_animal.position, _player.position, _obstacles):
		_notify("The way is blocked")
		return true
	_start_fight()
	return true


func advance(delta: float) -> void:
	_clock += delta
	float_age += delta
	if fighter_dice.visible or boar_dice.visible:
		fighter_dice.advance(delta)
		boar_dice.advance(delta)
		_field.hud.queue_redraw()
	if not active and not _field.hud.open:
		if notice_time > 0:
			notice_time = maxf(0.0, notice_time - delta)
			_field.hud.queue_redraw()
		if not _field.gathering.busy:
			_watch()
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
	var facing := _animal.position - _player.position if active else -_facing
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
	if cleared:
		beast = "down"
		t = 1.0
	elif active and absf(facing.x) > 0.05:
		_facing = Vector2(-signf(facing.x), 0)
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


func _enter_board() -> void:
	_update_sight()
	_field.controls._release()
	_field.gathering._focus(null)
	_field.gathering.hide()
	_field.hud._seconds = 0.0
	_field.hud._pickups.clear()
	_back_quits = get_tree().quit_on_go_back
	get_tree().quit_on_go_back = false
	sneaking = false
	_stealth_total = 0
	notice_time = 0
	_warning = NO_CELL
	cursor = NO_CELL
	selected = -1


func _start_fight(alert := "") -> void:
	_enter_board()
	# Form the grid around the two actors wherever they met. The boar stays put.
	var offset := Vector2i(((_player.position - _animal.position) / CELL).round())
	var boar := Grid.SIZE / 2 - offset / 2
	_origin = _animal.position - Vector2(boar) * CELL
	var board := _terrain()
	preparing = true
	duel = Duel.new(rules, board, _start_cell(board, boar), boar)
	log_line = alert if alert else "Wild boar"
	hint = "Spotted!" if alert else "Roll initiative"
	_from = _player.position
	_to = point(duel.player)
	await _play("walk", 0.15)
	if alert:
		await _play("spotted", 1.1)
	var order := duel.initiative
	fighter_dice.toss(20, [order.fighter_roll])
	boar_dice.toss(20, [order.boar_roll])
	log_line = "Rolling initiative"
	hint = "Fighter and boar roll a d20"
	_audio.cue("roll")
	await _play("initiative", RollDisplay.SPIN)
	preparing = false
	log_line = "Initiative   Fighter %d+%d=%d   Boar %d" % [
		order.fighter_roll, order.fighter - order.fighter_roll, order.fighter, order.boar]
	hint = "You act first" if duel.player_turn else "The boar acts first"
	await _play("initiative", RollDisplay.LIFETIME - RollDisplay.SPIN)
	if not duel.player_turn:
		await _enemy_turn()
	if active:
		_ready_player()


func _ready_player() -> void:
	_warning = NO_CELL
	cursor = NO_CELL
	selected = -1
	reach = duel.reachable()
	if duel.stood:
		hint = "Stood up for 15 ft. Your turn."
	elif duel.adjacent():
		hint = "Moving away risks a hit."
	else:
		hint = "Tap a tile or attack the boar."


func can_use(index: int) -> bool:
	if not active or not duel.player_turn or locked:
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
	if locked or not active or not duel.player_turn:
		return
	if not can_use(index):
		if index == Action.WIND:
			hint = "At full health" if rules.hp == rules.MAX_HP else "Second Wind unavailable"
		else:
			hint = "Action spent. Move or end turn."
		return
	selected = -1
	cursor = NO_CELL
	_warning = NO_CELL
	match index:
		Action.ATTACK:
			if not duel.adjacent():
				var path := duel.approach()
				if path.is_empty() or not duel.grid.adjacent(path[-1], duel.boar):
					hint = "Out of reach. Move closer."
					return
				await _walk(path)
			await _attack()
			if active:
				reach = duel.reachable()
				if rules.vexed:
					hint = "Vex applied. Move or end turn."
				else:
					hint = "Sap applied. Move or end turn." if rules.sapped else "Miss. Move or end turn."
		Action.DODGE:
			duel.dodge()
			_field.save.request()
			log_line = "Dodge    Harder to hit until your turn"
			hint = "Dodging. Move or end turn."
		Action.WIND:
			fighter_dice.begin(rules.WIND_DIE)
			_audio.cue("roll")
			hint = "Second Wind"
			await _play("wind", RollDisplay.SPIN)
			var healed := duel.wind()
			fighter_dice.land([rules.wind_roll])
			_audio.cue("heal")
			_float(_player.position, "+%d" % healed, Color("b6ff94"))
			log_line = "Second Wind    +%d HP    %d left" % [healed, rules.winds]
			await _play("heal", 0.66)
			hint = "Bonus action spent"
		Action.END:
			duel.end_turn()
			await _enemy_turn()
			if active:
				_ready_player()
		Action.FLEE:
			_leave()
			_notify("Disengaged")


func move_to(cell: Vector2i) -> void:
	if not active or locked or not duel.player_turn:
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
			hint = "Risk a free hit? Confirm move."
			return
		previous = step
	_warning = NO_CELL
	cursor = NO_CELL
	selected = -1
	await _walk(path)
	if active:
		reach = duel.reachable()
		if duel.action:
			hint = "In reach. Attack or dodge." if duel.adjacent() else "Move or choose an action."
		else:
			hint = "Move or end turn."


func _walk(path: Array[Vector2i]) -> void:
	for next in path:
		if duel.provokes(next):
			await _attack(false, true)
			if not active:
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
	if active:
		duel.end_turn()


func _attack(charge := false, reaction := false) -> void:
	var pc := duel.player_turn and not reaction
	var kind := "swing" if pc else "gore"
	hint = "Fighter attacks" if pc else ("Boar charges!" if charge else "Boar attacks")
	if reaction:
		hint = "Opportunity attack!"
	var dice := fighter_dice if pc else boar_dice
	dice.begin(20, 1 if rules.attack_edge(pc) == 0 else 2)
	_audio.cue("roll")
	await _play("windup", RollDisplay.SPIN - 0.23)
	_audio.cue(kind)
	await _play(kind, 0.23)
	var hit := duel.opportunity() if reaction else duel.attack(charge)
	dice.land(hit.rolls, hit.roll)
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
	if _contact:
		# Let the attack die settle first, then show all of the damage dice.
		await _play("recover", 0.28)
		dice.toss(rules.damage_die if pc else 6, hit.damage_rolls)
		await _play("damage", RollDisplay.SPIN + 0.18)
	if not duel.alive():
		hint = "Defeated" if rules.hp == 0 else "Boar defeated"
		_audio.cue("defeat" if rules.hp == 0 else "victory")
		await _play("fall", 0.85)
		if rules.hp == 0:
			_player.position = SPAWN
			rules.hp = rules.MAX_HP
			rules.winds = rules.MAX_WINDS
			_notify("Recovered at the crossroads")
		else:
			_animal.collision_layer = 0
			sight.update(_animal.position, Vector2.ZERO, [])
			_notify("Boar defeated")
		_leave()
	elif not pc and not _contact:
		await _play("recover", 0.58)


func _float(where: Vector2, label: String, color: Color) -> void:
	float_text = label
	float_origin = where
	float_color = color
	float_age = 0


func _leave() -> void:
	duel = null
	_field.save.request()
	fighter_dice.clear()
	boar_dice.clear()
	# Resume at the last position. Allow an exit before the boar can engage again.
	if not cleared:
		_update_sight()
		_disengaged = _crossing_dc() >= 0
	rules.sapped = false
	rules.vexed = false
	rules.prone = false
	rules.dodging = false
	rules.reaction = true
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
	var preview := sneaking and not active and not cleared
	material.set_shader_parameter("preview", preview)
	if not active:
		if preview and sight.polygon.size() >= 3:
			material.set_shader_parameter("exposure", _field.daylight.preview())
			var cone := sight.polygon.duplicate()
			var colors := PackedColorArray()
			for vertex in cone:
				var t := vertex.distance_to(_animal.position) / SIGHT_RANGE
				colors.append(Color("ea1a2d75").lerp(Color("fe3e3748"), t))
			draw_polygon(cone, colors)
			cone.append(cone[0])
			draw_polyline(cone, Color("ff706296"), 1.0)
			if _hearing.polygon.size() > 3:
				# A full sweep has no radial edges. Omit the center and
				# repeated endpoint when triangulating the perimeter.
				var ring := _hearing.polygon.slice(1, _hearing.polygon.size() - 1)
				draw_colored_polygon(ring, Color("7fafff40"))
				ring.append(ring[0])
				draw_polyline(ring, Color("adcffff0"), 1.0)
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
