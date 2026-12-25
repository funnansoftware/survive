extends RefCounted
## The same placement and safety checks apply to touch, keyboard and controller.
const Campfire := preload("res://world/campfire.gd")
const Pack := preload("res://world/inventory.gd")
const Sight := preload("res://rules/sight.gd")
const REACH := 44.0
const BUILD_RANGE := 64.0
const FOOTPRINT := Vector2(24, 8)
const SECONDS_PER_HOUR := 60.0
const REST_DURATION := 1.6

var _field: Node2D
var _sites: Array[Vector2]
var _audio: Node
var nearest := Vector2.INF
var _last_feet := Vector2.INF
var _barriers := -1
var resting := 0.0
var _rest_result := ""
var _long_rest := false
var _rest_point := Vector2.ZERO


func _init(field: Node2D) -> void:
	_field = field
	_sites = field.gathering.camp_sites
	_audio = field.get_node("Audio")


func _inside_map(point: Vector2) -> bool:
	return Rect2(Vector2(20, 40), _field.size - Vector2(40, 55)).has_point(point)


func valid_sites(sites: Array) -> bool:
	if sites.size() > _field.gathering.PATCHES[Pack.Item.STONE].size() / Pack.CAMP_RECIPE[Pack.Item.STONE]:
		return false
	var checked: Array[Vector2] = []
	for point in sites:
		if not point is Vector2 or not point.is_finite() or not _inside_map(point):
			return false
		for other in checked:
			if point.distance_to(other) < 44:
				return false
		checked.append(point)
	return true


func _blocked(point: Vector2) -> bool:
	var obstacles: Array[Rect2] = _field.encounter._obstacles
	if point == _field.trail.HEARTH:
		# The monument itself blocks sight past it, never access to its own fire.
		obstacles = obstacles.filter(func(rect: Rect2): return not rect.has_point(point))
	return Sight.obstructed(_field.player.position, point, obstacles)


func site_error(point: Vector2) -> String:
	var feet: Vector2 = _field.player.position
	if feet.distance_to(point) > BUILD_RANGE:
		return "Choose a closer spot"
	if feet.distance_to(point) < 22:
		return "Leave room to stand"
	if _blocked(point):
		return "The way is blocked"
	return _ground_error(point)


func _ground_error(point: Vector2) -> String:
	if not point.is_finite() or not _inside_map(point):
		return "Stay inside the field"
	if _field.home.SITE.grow(20).has_point(point):
		return "Leave the homestead clear"
	if _field.trail.reserved(point):
		return "Leave the crossing and beacon clear"
	if _field.encounter.SPAWN.distance_to(point) < 21:
		return "Leave room to stand"
	for other in _sites:
		if point.distance_to(other) < 44:
			return "Too close to another fire"
	var nearest_id: int = _field.encounter.closest(point, true)
	if nearest_id != -1 and _field.encounter.body_for(nearest_id).position.distance_to(point) < 32:
		return "Too close to the animal"
	for x in [-13, -7, 0, 7, 13]:
		for y in [-6, 0, 5]:
			var sample := point + Vector2(x, y)
			if _field.rain.is_wet(sample) or _field.tracks.is_mud(sample):
				return "Find dry ground"
	for obstacle: Rect2 in _field.encounter._obstacles:
		if obstacle.grow_individual(18, 10, 18, 10).has_point(point):
			return "Leave space by the obstacle"
	for site in _field.gathering._sites:
		if point.distance_squared_to(site.sprite.position) < 22 * 22:
			return "Clear the spot first"
	for tree: Vector2 in _field.get_node("Scenery").GROVE:
		if point.distance_squared_to(tree) < 24 * 24:
			return "Leave space by the tree"
	return ""


# A fire placed before this site existed must remain usable, and must not
# end up underneath a new wall. Move only conflicting fires, once on load.
func restore_sites(sites: Array, player: Vector2) -> void:
	var displaced: Array[Vector2] = []
	for point: Vector2 in sites:
		if _field.home.SITE.grow(20).has_point(point):
			displaced.append(point)
		else:
			spawn(point)
	for origin in displaced:
		spawn(_nearby_ground(origin, player))
	if not displaced.is_empty():
		_field.encounter._notify("Camp moved clear of the homestead")


func _nearby_ground(origin: Vector2, player: Vector2) -> Vector2:
	for radius in range(12, 600, 12):
		for step in 36:
			var point := (origin + Vector2.DOWN.rotated(step * TAU / 36) * radius).round()
			if point.distance_to(player) >= 24 and _ground_error(point).is_empty():
				return point
	return origin


func suggested_site() -> Vector2:
	var feet: Vector2 = _field.player.position
	for radius: int in [32, 41, 54]:
		for step in 16:
			var offset := Vector2.RIGHT.rotated((step + 1) * TAU / 16.0) * radius
			var point := (feet + offset).round()
			if site_error(point).is_empty():
				return point
	return feet.round() + Vector2.RIGHT * 32


func build(point: Vector2) -> bool:
	if _field.encounter.active or _field.gathering.busy or resting > 0.0:
		return false
	point = point.round()
	if not site_error(point).is_empty() or not _field.gathering.pack.consume(Pack.CAMP_RECIPE):
		return false
	spawn(point)
	_field.encounter._update_sight()
	_audio.cue("craft")
	_field.save.request()
	return true


func spawn(point: Vector2) -> void:
	var fire := Campfire.new()
	fire.position = point
	var base := StaticBody2D.new()
	base.add_to_group("campfire")
	var shape := RectangleShape2D.new()
	shape.size = FOOTPRINT
	var hit := CollisionShape2D.new()
	hit.shape = shape
	base.add_child(hit)
	fire.add_child(base)
	_field.get_node("Actors").add_child(fire)
	_sites.append(point)
	_field.daylight.refresh()
	_last_feet = Vector2.INF


func update_nearest(force := false) -> void:
	var feet: Vector2 = _field.player.position
	var barriers: int = _field.encounter._obstacles.size()
	if not force and feet == _last_feet and barriers == _barriers:
		return
	_last_feet = feet
	_barriers = barriers
	var best := REACH
	nearest = Vector2.INF
	var fires := _sites
	if _field.trail.lit:
		fires = _sites.duplicate()
		fires.append(_field.trail.HEARTH)
	for point in fires:
		var distance := feet.distance_to(point)
		if distance <= best and not _blocked(point):
			best = distance
			nearest = point
	_audio.update_campfire(feet, fires)
	_field.hud.queue_redraw()


func rest_error(at_bed := false) -> String:
	var fight = _field.encounter
	if fight.active or _field.gathering.busy or resting > 0.0:
		return "Finish your action first"
	if at_bed:
		if not _field.home.at_bed():
			return "Move closer to the bed"
	elif not nearest.is_finite() or _field.player.position.distance_to(nearest) > REACH or _blocked(nearest):
		return "Move closer to the fire"
	for id: int in fight.animals:
		if fight.rules.hp_for(id) and fight.body_for(id).position.distance_to(_field.player.position) <= fight.animals[id].radius:
			return "The animal is too close"
	return ""


func can_cook(item: int) -> bool:
	return rest_error().is_empty() and _field.gathering.pack.can_cook(item)


func cook(item: int) -> bool:
	if not can_cook(item) or not _field.gathering.pack.cook(item):
		return false
	_audio.cue("cook")
	_field.save.request()
	_field.hud.queue_redraw()
	return true


func eat(index: int) -> bool:
	var fight = _field.encounter
	if fight.active or _field.gathering.busy or resting > 0.0:
		return false
	# Avoid wasting a whole portion on a few seconds of room.
	if fight.rules.FOOD_MAX - fight.rules.food_hours < 1.0:
		return false
	var hours: int = _field.gathering.pack.take_food(index)
	if not fight.rules.eat(hours):
		return false
	_audio.cue("eat")
	_field.save.request()
	_field.hud.queue_redraw()
	return true


func _dawn(before: float) -> void:
	if floori((_field.daylight.total_hours - 6) / 24) > floori((before - 6) / 24):
		_field.gathering.regrow()


func rest(long_rest: bool, use_die: bool, at_bed := false) -> bool:
	if not rest_error(at_bed).is_empty():
		return false
	var fight = _field.encounter
	var prior: int = fight.rules.exhaustion
	var result: Dictionary = fight.rules.rest(long_rest, use_die)
	if result.is_empty():
		return false
	_field.controls._release()
	_field.save.request()
	_rest_point = _field.home.anchor(_field.home.Action.REST) if at_bed else nearest
	_long_rest = long_rest
	resting = REST_DURATION
	var before: float = _field.daylight.total_hours
	_field.daylight.begin_rest(fight.rules.LONG_REST_HOURS if long_rest else fight.rules.SHORT_REST_HOURS)
	_dawn(before)
	fight.notice_time = 0
	if result.roll:
		fight.fighter_dice.toss(fight.rules.HIT_DIE, [result.roll])
		_audio.cue("roll")
	var summary := PackedStringArray()
	if result.healed:
		summary.append("+%d HP" % result.healed)
	if result.winds:
		summary.append("+%d Second Wind" % result.winds)
	if summary.is_empty():
		summary.append("1 hour passed")
	_rest_result = "Long rest   •   HP and abilities restored" if long_rest else "   •   ".join(summary)
	if fight.rules.exhaustion > prior:
		_rest_result = "Out of food   •   Exhaustion %d" % fight.rules.exhaustion
	elif fight.rules.exhaustion < prior:
		_rest_result = "Long rest   •   Exhaustion reduced"
	elif long_rest and fight.rules.hungry():
		_rest_result = "Long rest   •   Hungry"
	return true


func advance(delta: float) -> void:
	if not _sites.is_empty() or _field.trail.lit:
		update_nearest()
	if resting > 0.0:
		var before := resting
		resting = maxf(0.0, resting - delta)
		_field.daylight.animate_rest(1.0 - resting / REST_DURATION)
		if before > 1.1 and resting <= 1.1:
			_audio.cue("heal")
			_field.encounter._notify(_rest_result, Color("baff9a"))
		_field.hud.queue_redraw()
	elif not _field.hud.open and not _field.encounter.active:
		var hours := delta / SECONDS_PER_HOUR
		var fight = _field.encounter
		var hungry: bool = fight.rules.hungry()
		var level: int = fight.rules.exhaustion
		fight.rules.advance_hours(hours)
		advance_world(hours)
		if level < fight.rules.exhaustion:
			fight._notify("Out of food   •   Exhaustion %d" % fight.rules.exhaustion, Color("ff9c75"))
		elif not hungry and fight.rules.hungry():
			fight._notify("Hungry   •   Eat from your pack")


func advance_world(hours: float) -> void:
	var before: float = _field.daylight.total_hours
	_field.daylight.advance(hours)
	_dawn(before)


func pose() -> void:
	var direction: Vector2 = _rest_point - _field.player.position
	var progress := 1.0 - resting / REST_DURATION
	for actor in [_field.hero, _field.reflection]:
		if _long_rest:
			actor.gather(direction, smoothstep(0.0, 0.35, progress) * 0.5 + smoothstep(0.7, 1.0, progress) * 0.5)
		else:
			actor.combat(direction, "heal", progress)
