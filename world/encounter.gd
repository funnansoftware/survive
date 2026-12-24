extends Node2D
## The field owns time and presentation. Dice and legal moves live in rules/.
const Fighter := preload("res://rules/fighter.gd")
const Grid := preload("res://rules/battle_grid.gd")
const Duel := preload("res://rules/duel.gd")
const Animal := preload("res://world/field_animal.gd")
const Actor := Fighter.Actor
const Hero := preload("res://actors/hero.gd")
const RollDisplay := preload("res://world/roll_display.gd")
const Sight := preload("res://rules/sight.gd")
const Daylight := preload("res://world/daylight.gd")
const CELL := 26
const COMBAT_HEIGHT := 384
const DEN := Vector2(432, 450)
const SPAWN := Vector2(720, 450)
const NO_CELL := Vector2i(-1, -1)
const SIGHT_RANGE := Animal.BOAR_RANGE
const HEARING_RANGE := Animal.BOAR_HEARING
const STEALTH_DC := Animal.STEALTH_DC
const HEARING_DC := Animal.HEARING_DC
const DENS := {
	Actor.BOAR: DEN, Actor.SILVER: Vector2(1040, 438), Actor.DUSK: Vector2(1097, 468),
}
const RETREAT_HP := 2
const NEARBY := 160.0
const STRIKE_NOISE := 90.0

enum Action { ATTACK, DODGE, WIND, END, FLEE }

signal animation_finished

var party: Array[Fighter] = [Fighter.new(randi())]
# The lead Fighter is the only playable character for now.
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
var camera_actor := -1
var fighter_dice := RollDisplay.new()
var animals: Dictionary[int, Animal] = {}
var boar_dice: RollDisplay
var _performer: int = Actor.BOAR
var _reserved := {}
var _arrivals := {}
var _noise := 0.0
var sneaking := false
var last_stealth_dc := STEALTH_DC
var sight: Sight:
	get: return animals[Actor.BOAR].sight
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
var _animal: CharacterBody2D:
	get: return animals[Actor.BOAR].body
var _back_quits := true
var _origin := Vector2.ZERO
var _fence_repaired := false
var _obstacles: Array[Rect2] = []
var _campfires: Array[Rect2] = []
var _duration := 0.0
var _elapsed := 0.0
var _motion := ""
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _barriers: Array[Rect2] = []
var _clock := 0.0
var _progress := 0.0
var _contact := false
var _warning := NO_CELL


func _init() -> void:
	for id: int in DENS:
		animals[id] = Animal.new(id, DENS[id])
	boar_dice = animals[Actor.BOAR].dice


func setup(field, mirror: ShaderMaterial) -> void:
	_field = field
	material = ShaderMaterial.new()
	material.shader = preload("res://world/perception.gdshader")
	_player = field.player
	_audio = field.get_node("Audio")
	for animal: Animal in animals.values():
		animal.setup(field, mirror)
	field.gathering.disturbance.connect(make_noise)
	_update_sight()
	_pose()


func body_for(id: int) -> CharacterBody2D:
	return _player if id == Actor.FIGHTER else animals[id].body


func dice_for(id: int) -> RollDisplay:
	return fighter_dice if id == Actor.FIGHTER else animals[id].dice


func _night() -> bool:
	var hour: float = _field.daylight.hour
	return hour < 6.0 or hour >= 19.0


func closest(feet: Vector2, include_fallen := false) -> int:
	var distance := INF
	var best := -1
	for id: int in animals:
		if rules.hp_for(id) == 0 and (not include_fallen or animals[id].loot.is_empty()):
			continue
		var d := feet.distance_squared_to(body_for(id).position)
		if d < distance:
			distance = d
			best = id
	return best


func can_snapshot() -> bool:
	# A suspended animation may have spent an action without resolving it.
	return not locked and not preparing and (not active or (duel.player_turn and duel.alive()))


func snapshot() -> Dictionary:
	var boar := animals[Actor.BOAR]
	var wildlife := {}
	for id: int in animals:
		var animal := animals[id]
		var entry := animal.brain.snapshot()
		entry.loot = animal.loot.duplicate()
		if id != Actor.BOAR:
			entry.merge({feet=animal.body.position, facing=animal.brain.facing, hp=rules.hp_for(id),
				total=animal.total, disengaged=animal.disengaged})
		wildlife[id] = entry
	return {
		player=_player.position, view=_field.hero._view, sneaking=sneaking, survival=rules.survival_snapshot(),
		hidden=boar.total > 0, stealth_total=boar.total, wildlife=wildlife,
		disengaged=boar.disengaged, boar=_animal.position, facing=boar.brain.facing, boar_hp=rules.boar_hp,
		hp=rules.hp, winds=rules.winds, hit_dice=rules.hit_dice,
		hours_until_long_rest=rules.hours_until_long_rest,
		dice_seed=rules._dice.seed, dice_state=rules._dice.state,
		turn=duel.snapshot() if active else {}, noisy=active and _noise > 0,
	}


func _valid_wildlife(data: Dictionary) -> bool:
	if not data.has("wildlife"):
		return true # Single-boar checkpoints
	if not data.wildlife is Dictionary or data.wildlife.size() != animals.size():
		return false
	for id: int in animals:
		var entry = data.wildlife.get(id)
		if not entry is Dictionary or not Animal.Wildlife.valid_snapshot(entry):
			return false
		var hp = data.boar_hp if id == Actor.BOAR else entry.get("hp")
		if not hp is int:
			return false
		if data.has("survival") or entry.has("loot"):
			var alive: bool = hp > 0
			if not entry.get("loot") is Dictionary or not Animal.valid_loot(id, alive, entry.loot):
				return false
		if id == Actor.BOAR:
			continue
		if not entry.get("feet") is Vector2 or not entry.feet.is_finite() \
				or entry.feet != entry.feet.clamp(Vector2(16, 36), _field.size - Vector2(16, 9)):
			return false
		if hp < 0 or hp > Fighter.WOLF_HP \
				or not entry.get("total") is int or not entry.get("disengaged") is bool \
				or entry.get("facing") not in [Vector2.LEFT, Vector2.RIGHT]:
			return false
		if entry.total != 0 and (not data.sneaking or entry.total < STEALTH_DC - 5 \
				or entry.total > 20 + Fighter.skill_bonus("Stealth")):
			return false
	return true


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
	if not data.get("noisy", false) is bool or not data.get("turn") is Dictionary or not _valid_wildlife(data):
		return false
	var exhaustion := 0
	if data.has("survival"):
		if not data.survival is Dictionary or not Fighter.valid_survival(data.survival):
			return false
		exhaustion = data.survival.exhaustion
	var turn: Dictionary = data.turn
	if turn.is_empty():
		return not data.hidden or data.sneaking
	if data.sneaking or data.hidden or not Duel.valid_snapshot(turn, exhaustion):
		return false
	var participants: Dictionary = turn.get("enemies", {Actor.BOAR: turn.boar})
	for id: int in participants:
		if id != Actor.BOAR and not data.has("wildlife"):
			return false
		var feet: Vector2 = data.boar if id == Actor.BOAR else data.wildlife[id].feet
		var hp: int = data.boar_hp if id == Actor.BOAR else data.wildlife[id].hp
		if hp == 0 or not data.player.is_equal_approx(feet + Vector2(turn.player - participants[id]) * CELL):
			return false
	return true


func restore(data: Dictionary) -> void:
	# Called on a fresh field, after restoring the obstacles and equipment.
	_player.position = data.player
	_field.reflection.position = data.player
	_field.hero._view = data.view
	_field.reflection._view = data.view
	_animal.position = data.boar
	animals[Actor.BOAR].brain.facing = data.facing
	sneaking = data.sneaking
	# Earlier saves only recorded whether the original DC 15 was met.
	animals[Actor.BOAR].total = data.get("stealth_total", STEALTH_DC if data.hidden else 0)
	animals[Actor.BOAR].disengaged = data.disengaged
	rules.hp = data.hp
	rules.boar_hp = data.boar_hp
	rules.winds = data.winds
	rules.hit_dice = data.hit_dice
	rules.hours_until_long_rest = data.hours_until_long_rest
	rules.restore_survival(data.get("survival", {}))
	rules._dice.seed = data.dice_seed
	rules._dice.state = data.dice_state
	for id: int in animals:
		var animal := animals[id]
		if data.has("wildlife"):
			var entry: Dictionary = data.wildlife[id]
			animal.brain.restore(entry)
			animal.loot = entry.get("loot", Animal.yield_for(id)).duplicate()
			if id != Actor.BOAR:
				animal.body.position = entry.feet
				animal.brain.facing = entry.facing
				animal.total = entry.total
				animal.disengaged = entry.disengaged
				rules.wolf_hp[id] = entry.hp
		animal.body.collision_layer = 1 if rules.hp_for(id) else 0
		if not rules.hp_for(id):
			_field.gathering.offer_carcass(animal)
	var turn: Dictionary = data.turn
	if turn.is_empty():
		_update_sight()
		_field.hero.pose(Vector2.ZERO, 0, 0, sneaking)
		_field.reflection.pose(Vector2.ZERO, 0, 0, sneaking)
	else:
		_enter_board()
		_origin = _player.position - Vector2(turn.player) * CELL
		duel = Duel.new(rules, _terrain(), turn.player, turn.boar, turn)
		_noise = STRIKE_NOISE if data.get("noisy", false) else 0.0
		# A legal starting footprint can be inside the terrain's movement margin.
		for cell in duel.enemies.values():
			duel.grid.blocked.erase(cell)
		_reserve_bystanders()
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
	var id := closest(_player.position)
	if id < 0:
		return 0.0
	var offset := body_for(id).position - _player.position
	var margin := 80.0 if offset.x < 0 else 40.0
	var radius := animals[id].radius
	var extra := maxf(0.0, radius + margin - half_width)
	var weight := 1.0 - smoothstep(radius + 24, radius + 120, offset.length())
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
	_barriers = _obstacles + _campfires
	for id: int in animals:
		animals[id].observe(_night(), rules.hp_for(id) > 0, _obstacles, true)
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
	for animal: Animal in animals.values():
		animal.total = 0
	_notify("Sneaking" if sneaking else "Walking")
	queue_redraw()
	_watch()


func stealth_dc() -> int:
	return stealth_dc_at(_player.position)


func stealth_dc_at(point: Vector2) -> int:
	var exposure: int = _field.daylight.exposure_at(point)
	var dc := 0
	for id: int in animals:
		var animal := animals[id]
		if rules.hp_for(id) and not animal.brain.sleeping and not animal.brain.fleeing:
			dc = maxi(dc, animal.difficulty(point, exposure, _obstacles))
	return dc


func make_noise(point: Vector2, radius: float) -> void:
	if active or _field.camp.resting > 0.0:
		return
	for id: int in animals:
		var animal := animals[id]
		if rules.hp_for(id) == 0 or animal.disengaged or animal.brain.fleeing or animal.total:
			continue
		var ears := 1.0 if id == Actor.BOAR else (1.65 if _night() else 1.2)
		var distance := point.distance_to(animal.body.position)
		if distance <= radius * ears and not Sight.obstructed(animal.body.position, point, _obstacles):
			animal.brain.investigate(point)


func roam(delta: float, traveller: Vector2) -> void:
	var night := _night()
	for id: int in animals:
		if not rules.hp_for(id):
			continue
		var animal := animals[id]
		var others: Array[Vector2] = []
		if id == Actor.DUSK:
			var leader := animals[Actor.SILVER]
			var follow := rules.hp_for(leader.id) > 0 and not leader.brain.fleeing
			others.append(leader.body.position if follow else Vector2.INF)
		for other: int in animals:
			if other == id or (id == Actor.DUSK and other == Actor.SILVER):
				continue
			if rules.hp_for(other):
				others.append(body_for(other).position)
		var was := animal.brain.action
		animal.brain.advance(delta, night, traveller, _barriers, others)
		if animal.brain.action == "howl" and was != "howl" and traveller.distance_to(animal.body.position) < 300:
			_audio.cue("howl")
		if animal.observe(night, true, _obstacles) and sneaking:
			queue_redraw()


func _watch() -> void:
	if _field.gathering.repaired != _fence_repaired:
		_update_sight()
	var exposure := -1
	var rolled := 0
	for id: int in animals:
		var animal := animals[id]
		if rules.hp_for(id) <= 0:
			continue
		if exposure < 0 and animal.body.position.distance_to(_player.position) <= animal.radius:
			exposure = _field.daylight.exposure_at(_player.position)
		var dc := animal.risk(_player.position, exposure, _obstacles) if exposure >= 0 else -1
		if dc < 0:
			animal.total = 0
			animal.disengaged = false
			continue
		if dc == 0 or animal.disengaged:
			continue
		if not sneaking:
			var alert := "hears" if dc == animal.hearing_dc else "sees"
			_audio.cue("tracks")
			_start_fight("%s %s you" % [Fighter.name_for(id), alert], id)
			return
		# One roll for observers alerted by the same step. Each retains its
		# own successful total until the Fighter leaves that animal's view.
		if not animal.total:
			if not rolled:
				var roll := rules.check("Stealth", dc)
				rolled = roll.total
				fighter_dice.toss(20, roll.rolls)
				_audio.cue("roll")
			animal.total = rolled
			last_stealth_dc = dc
			if rolled >= dc:
				_field.save.request()
				_notify("Stealth  %d + %d = %d   DC %d   Hidden" % [fighter_dice.faces[0],
					rules.skill_modifier("Stealth"), rolled, dc], Color("baff9a"))
		if animal.total < dc:
			last_stealth_dc = dc
			_start_fight("Stealth  %d   DC %d" % [animal.total, dc], id)
			return


func try_engage(screen := Vector2.INF) -> bool:
	if active or _field.hud.open or _field.gathering.busy or _field.camp.resting > 0:
		return false
	var id := closest(_player.position)
	if screen.is_finite():
		var world := get_global_transform_with_canvas().affine_inverse() * screen
		if _field.gathering.tap_carcass(world):
			return true
		id = closest(world + Vector2.DOWN * 12)
		if id == -1:
			return false
		var size := Vector2(36, 28) if id == Actor.BOAR else Vector2(46, 34)
		if not Rect2(body_for(id).position - Vector2(size.x / 2, size.y - 3), size).has_point(world):
			return false
	if id == -1:
		return false
	var point := body_for(id).position
	var offset := point - _player.position
	if offset.length() > animals[id].radius or absf(offset.y) > CELL * (Grid.SIZE.y - 1):
		if not screen.is_finite():
			return false
		_notify("Move closer to the animal")
		return true
	if Sight.obstructed(point, _player.position, _obstacles):
		_notify("The way is blocked")
		return true
	_start_fight("", id)
	return true


func advance(delta: float) -> void:
	_clock += delta
	float_age += delta
	if fighter_dice.visible:
		fighter_dice.advance(delta)
		_field.hud.queue_redraw()
	for animal: Animal in animals.values():
		if animal.dice.visible:
			animal.dice.advance(delta)
			_field.hud.queue_redraw()
	if not active and not _field.hud.open and _field.camp.resting <= 0:
		if notice_time > 0:
			notice_time = maxf(0.0, notice_time - delta)
			_field.hud.queue_redraw()
		roam(delta, _player.position)
		if not _field.gathering.busy:
			_watch()
	if locked:
		_elapsed += delta
		_progress = minf(1.0, _elapsed / _duration)
		if _motion == "walk":
			_player.position = _from.lerp(_to, _progress)
			for id: int in _arrivals:
				var start: Vector2 = _arrivals[id]
				body_for(id).position = start.lerp(point(duel.enemies[id]), _progress)
		elif _motion == "run":
			var animal := animals[_performer]
			var previous := animal.body.position
			animal.body.position = _from.lerp(_to, _progress)
			animal.brain.stride += previous.distance_to(animal.body.position)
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
	var focus_id := _performer
	if active and _motion not in ["run", "howl", "swing", "gore", "strike", "impact", "damage", "recover", "fall"]:
		focus_id = duel.target if duel.player_turn else duel.current_id()
	var facing := body_for(focus_id).position - _player.position
	var hero := "guard"
	var beast := "idle"
	var t := _progress
	match _motion:
		"run":
			beast = "walk"
		"howl":
			beast = "howl"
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
	if posing():
		var tick := fmod(_clock * 1.25, 1.0) if hero == "guard" else (_progress if hero == "hurt" else t)
		_field.hero.combat(facing, hero, tick)
		_field.reflection.combat(facing, hero, tick)
	for id: int in animals:
		var animal := animals[id]
		var brain := animal.brain
		if active and duel.enemies.has(id):
			var direction := _player.position - animal.body.position
			if id == focus_id and _motion == "run":
				direction = _to - _from
			if absf(direction.x) > 0.05:
				brain.facing = Vector2(signf(direction.x), 0)
			var pose := beast if id == focus_id else "idle"
			if rules.hp_for(id) == 0 and _motion == "fall":
				pose = "down"
			animal.pose(brain.facing, _clock, pose, _progress if pose == "hurt" else t)
		elif rules.hp_for(id) == 0:
			animal.pose(brain.facing, _clock, "down", 1.0)
		else:
			animal.pose(brain.facing, _clock, brain.action, brain.progress)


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
	_reserved.clear()
	_arrivals.clear()
	_noise = 0.0
	notice_time = 0
	_warning = NO_CELL
	cursor = NO_CELL
	selected = -1


func _reserve_bystanders() -> void:
	# Unaware bodies still take up space, but don't roll or take turns.
	for id: int in animals:
		if duel.enemies.has(id) or not rules.hp_for(id):
			continue
		var cell := cell_at(body_for(id).position)
		if duel.grid.valid(cell) and cell != duel.player and not duel.enemies.values().has(cell):
			_reserved[id] = cell
			duel.grid.blocked[cell] = true


func _entry_cell(id: int, board: Grid, cells: Dictionary, player: Vector2i, limit: float) -> Vector2i:
	var start := body_for(id).position
	var best := NO_CELL
	for y in Grid.SIZE.y:
		for x in Grid.SIZE.x:
			var cell := Vector2i(x, y)
			if not board.valid(cell) or cell == player or cells.values().has(cell):
				continue
			var distance := start.distance_to(point(cell))
			if distance > limit or Sight.obstructed(start, point(cell), _barriers):
				continue
			best = cell
			limit = distance
	return best


func _start_fight(alert := "", primary: int = Actor.BOAR) -> void:
	_enter_board()
	_performer = primary
	var source := body_for(primary).position
	var offset := Vector2i(((_player.position - source) / CELL).round())
	var anchor := Grid.SIZE / 2 - offset / 2
	_origin = source - Vector2(anchor) * CELL
	var board := _terrain()
	# A roaming animal can stand closer to a rail than the conservative
	# half-cell movement margin. Its actual footprint already cleared it.
	board.blocked.erase(anchor)
	var pc := _start_cell(board, anchor)
	var cells := {primary: anchor}
	var light: int = _field.daylight.exposure_at(_player.position)
	for id: int in animals:
		var animal := animals[id]
		if id == primary or not rules.hp_for(id) or animal.disengaged:
			continue
		var dc := animal.risk(_player.position, light, _obstacles)
		if dc <= 0 or animal.total >= dc:
			continue
		var entry := _entry_cell(id, board, cells, pc, CELL)
		if entry != NO_CELL:
			_arrivals[id] = animal.body.position
			cells[id] = entry
	for animal: Animal in animals.values():
		animal.total = 0
	for id: int in cells:
		animals[id].brain.reset()
	preparing = true
	duel = Duel.new(rules, board, pc, anchor, {}, cells)
	_reserve_bystanders()
	log_line = alert if alert else Fighter.name_for(primary)
	hint = "Spotted!" if alert else "Roll initiative"
	_from = _player.position
	_to = point(duel.player)
	await _play("walk", 0.15)
	_arrivals.clear()
	if alert:
		await _play("spotted", 1.1)
	for id in duel.turn_order:
		dice_for(id).toss(20, [duel.roll_for(id)])
	log_line = "Rolling initiative"
	hint = "Roll initiative"
	_audio.cue("roll")
	await _play("initiative", RollDisplay.SPIN)
	preparing = false
	var roll := duel.roll_for(Actor.FIGHTER)
	var bonus := rules.initiative_modifier(Actor.FIGHTER)
	var first := Fighter.name_for(duel.current_id())
	log_line = "Initiative  %d%+d=%d   •   %s first" % [roll, bonus, roll + bonus, first]
	hint = "You act first" if duel.player_turn else first + " acts first"
	await _play("initiative", RollDisplay.LIFETIME - RollDisplay.SPIN)
	await _enemy_turn()
	if active:
		_ready_player()


func select_target(id: int) -> void:
	if not active or locked or not duel.player_turn or duel.target == id or not duel.select_target(id):
		return
	cursor = NO_CELL
	selected = -1
	_warning = NO_CELL
	reach = duel.reachable()
	hint = "Target  •  " + Fighter.name_for(id)
	_field.hud.queue_redraw()
	_field.save.request()
	queue_redraw()


func cycle_target() -> void:
	if not active or locked or not duel.player_turn:
		return
	var index := duel.turn_order.find(duel.target)
	for i in range(1, duel.turn_order.size()):
		var id := duel.turn_order[(index + i) % duel.turn_order.size()]
		if id != Actor.FIGHTER:
			select_target(id)
			return


func _ready_player() -> void:
	camera_actor = Actor.FIGHTER
	_warning = NO_CELL
	cursor = NO_CELL
	selected = -1
	reach = duel.reachable()
	if duel.stood:
		hint = "Stood up. %d ft left." % duel.feet
	elif duel.adjacent():
		hint = "Moving away risks a hit."
	else:
		hint = "Tap a tile or attack a foe."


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
	if index != Action.ATTACK:
		_warning = NO_CELL
	match index:
		Action.ATTACK:
			if not duel.adjacent():
				var path := duel.approach()
				if path.is_empty() or not duel.can_reach(path[-1]):
					hint = "Out of reach. Move closer."
					return
				if _warn(path, duel.boar):
					return
				await _walk(path)
			if not active or not duel.adjacent():
				return
			var target := duel.target
			await _attack()
			if active:
				reach = duel.reachable()
				if duel.target != target:
					hint = "Next  •  " + Fighter.name_for(duel.target)
				elif duel.vexed(target):
					hint = "Vex applied. Move or end turn."
				else:
					hint = "Sap applied. Move or end turn." if duel.sapped(target) else "Miss. Move or end turn."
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
			await _reinforcements()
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
	for id: int in duel.enemies:
		if cell == duel.enemies[id]:
			if id == duel.target:
				act(Action.ATTACK)
			else:
				select_target(id)
			return
	if not reach.has(cell):
		hint = "Choose a highlighted tile"
		return
	var path := duel.route(cell)
	if path.is_empty():
		return
	if _warn(path, cell):
		return
	cursor = NO_CELL
	selected = -1
	await _walk(path)
	if active:
		reach = duel.reachable()
		if duel.action:
			hint = "In reach. Attack or dodge." if duel.adjacent() else "Move or choose an action."
		else:
			hint = "Move or end turn."


func _warn(path: Array[Vector2i], destination: Vector2i) -> bool:
	if _warning != destination:
		var previous := duel.player
		for step in path:
			if not duel.reactors(previous, step).is_empty():
				_warning = destination
				cursor = destination
				hint = "Risk a free hit? Confirm move."
				return true
			previous = step
	_warning = NO_CELL
	return false


func _walk(path: Array[Vector2i]) -> void:
	# Follow the mover once per route so a portrait tap can override the camera mid-walk.
	if not path.is_empty():
		camera_actor = duel.current_id()
	for next in path:
		for id in duel.reactors(duel.player, next):
			await _attack(false, id)
			if not active:
				return
		if not duel.step(next):
			return
		_from = body_for(duel.current_id()).position
		_to = point(next)
		await _play("walk" if duel.player_turn else "run", 0.145 if duel.player_turn else 0.103)


# Resolve calls and fresh sight lines at turn boundaries. A wolf can hear
# another across a clearing but cannot warp through a rail to join it.
func _reinforcements() -> void:
	for id: int in animals:
		var animal := animals[id]
		if duel.enemies.has(id) or not rules.hp_for(id) or animal.brain.fleeing or animal.disengaged:
			continue
		var other := Actor.SILVER if id == Actor.DUSK else Actor.DUSK
		var pack := id != Actor.BOAR and duel.enemies.has(other)
		var source := body_for(other).position if pack else _player.position
		var alert_range := NEARBY if pack else _noise
		var heard := source.distance_to(animal.body.position) <= alert_range and not Sight.obstructed(
			animal.body.position, source, _obstacles)
		var seen := animal.risk(_player.position, _field.daylight.exposure_at(_player.position), _obstacles) > 0
		if not heard and not seen:
			continue
		if _reserved.has(id):
			duel.grid.blocked.erase(_reserved[id])
		var cell := _entry_cell(id, duel.grid, duel.enemies, duel.player, CELL * 2.6)
		if cell == NO_CELL:
			if _reserved.has(id):
				duel.grid.blocked[_reserved[id]] = true
			animal.brain.investigate(source)
			continue
		if pack and heard:
			_performer = other
			hint = "Calling the pack!"
			_audio.cue("howl")
			await _play("howl", 1.12)
		if not duel.join(id, cell):
			continue
		_reserved.erase(id)
		animal.brain.reset()
		_performer = id
		_from = animal.body.position
		_to = point(cell)
		hint = Fighter.name_for(id) + " joins!"
		await _play("run", maxf(0.1, _from.distance_to(_to) / 110.0))
		animal.dice.toss(20, [duel.roll_for(id)])
		_audio.cue("roll")
		log_line = "%s joins  •  Initiative %d" % [Fighter.name_for(id), duel.score_for(id)]
		await _play("initiative", 0.88)
	_noise = 0.0


func _retreat(id: int) -> void:
	hint = Fighter.name_for(id) + " flees!"
	var far := duel.boar
	for cell: Vector2i in duel.reachable():
		if cell.distance_squared_to(duel.player) > far.distance_squared_to(duel.player):
			far = cell
	await _play("retreat", 0.4)
	await _walk(duel.route(far))
	animals[id].brain.flee(_player.position)
	duel.retreat(id)
	if duel.enemies.is_empty():
		_leave()
		_notify(hint)
	else:
		_reserve_bystanders()


func _enemy_turn() -> void:
	reach.clear()
	while active and not duel.player_turn:
		var id := duel.current_id()
		camera_actor = id
		_performer = id
		if rules.hp_for(id) <= RETREAT_HP:
			await _retreat(id)
			continue
		hint = Fighter.name_for(id) + "'s turn"
		await _play("think", 0.46)
		var path := duel.approach()
		var charge := id == Actor.BOAR and Grid.charge(duel.boar, path, duel.player)
		await _walk(path)
		if duel.adjacent():
			await _attack(charge)
		if active:
			duel.end_turn()


func _attack(charge := false, reactor := -1) -> void:
	var pc := duel.player_turn and reactor == -1
	var id := reactor if reactor != -1 else (duel.target if pc else duel.current_id())
	_performer = id
	var kind := "swing" if pc else "gore"
	hint = "Fighter attacks" if pc else ("Boar charges!" if charge else Fighter.name_for(id) + " attacks")
	if reactor != -1:
		hint = "Opportunity attack!"
	var dice := dice_for(Actor.FIGHTER if pc else id)
	dice.begin(20, 1 if duel.attack_edge(id, pc) == 0 else 2)
	_audio.cue("roll")
	await _play("windup", RollDisplay.SPIN - 0.23)
	_audio.cue("bite" if not pc and id != Actor.BOAR else kind)
	await _play(kind, 0.23)
	var hit := duel.opportunity(id) if reactor != -1 else duel.attack(charge)
	_noise = STRIKE_NOISE
	dice.land(hit.rolls, hit.roll)
	_contact = hit.success
	var label := "Boar" if id == Actor.BOAR else Fighter.name_for(id).get_slice(" ", 0)
	if pc or charge:
		label = "Fighter" if pc else "Charge"
	var edge := " (adv)" if hit.edge == 1 else (" (dis)" if hit.edge == -1 else "")
	var outcome := "Miss"
	if _contact:
		outcome = ("Crit " if hit.critical else "") + "-%d HP" % hit.amount
	if rules.prone:
		outcome += "  Prone"
	log_line = "%s%s   %d + %d = %d   %s" % [label, edge, hit.roll, hit.bonus, hit.total, outcome]
	_audio.cue("hit" if _contact else "miss")
	_float(body_for(id).position if pc else _player.position, "-%d" % hit.amount if _contact else "Miss",
		Color("ffde85") if pc else Color("ff9986"))
	await _play("strike" if pc else "impact", 0.31)
	if _contact:
		# Let the attack die settle first, then show all of the damage dice.
		await _play("recover", 0.28)
		dice.toss(rules.damage_die if pc else 6, hit.damage_rolls)
		await _play("damage", RollDisplay.SPIN + 0.18)
	if rules.hp == 0 or rules.hp_for(id) == 0:
		hint = "Defeated" if rules.hp == 0 else Fighter.name_for(id) + " defeated"
		if not duel.alive():
			_audio.cue("defeat" if rules.hp == 0 else "victory")
		await _play("fall", 0.85)
		if rules.hp == 0:
			_player.position = SPAWN
			rules.hp = rules.MAX_HP
			rules.winds = rules.MAX_WINDS
			_notify("Recovered at the crossroads")
			_leave()
		else:
			body_for(id).collision_layer = 0
			_field.gathering.offer_carcass(animals[id])
			duel.retreat(id)
			if duel.enemies.is_empty():
				_notify(hint)
				_leave()
	elif not pc and not _contact:
		await _play("recover", 0.58)


func _float(where: Vector2, label: String, color: Color) -> void:
	float_text = label
	float_origin = where
	float_color = color
	float_age = 0


func _leave() -> void:
	camera_actor = -1
	duel = null
	_field.save.request()
	fighter_dice.clear()
	_reserved.clear()
	_update_sight()
	var light: int = _field.daylight.exposure_at(_player.position)
	for id: int in animals:
		var animal := animals[id]
		animal.dice.clear()
		# Keep the way out open until each observer loses the Fighter.
		animal.disengaged = rules.hp_for(id) > 0 and animal.risk(_player.position, light, _obstacles) >= 0
		rules.states[id] = Fighter.fresh_state()
	rules.prone = false
	rules.dodging = false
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
	var preview := sneaking and not active
	material.set_shader_parameter("preview", preview)
	if not active:
		if preview:
			material.set_shader_parameter("exposure", _field.daylight.preview())
			for animal: Animal in animals.values():
				animal.draw_preview(self)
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
			var target: bool = cell == duel.enemies.get(duel.target, NO_CELL)
			if cell == duel.player or duel.enemies.values().has(cell) or cell == cursor:
				var border := Color("ffd781") if cell == duel.player else Color("ff7761")
				if target and duel.enemies.size() > 1:
					draw_rect(rect.grow(-3), Color("fff5cd"), false)
				if cell == cursor:
					border = Color.WHITE
				draw_rect(rect.grow(-1), border, false, 2)
