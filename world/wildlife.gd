extends RefCounted
## A field animal follows a short circuit around its den. A sound gives it a
## specific place to search, never the live location of a hidden traveller.
enum State { WAIT, ROAM, FORAGE, SLEEP, HOWL, SEEK, SEARCH, FLEE, RECOVER }
const POSES := ["idle", "walk", "sniff", "sleep", "howl", "walk", "sniff", "walk", "idle"]
const Actor := preload("res://rules/fighter.gd").Actor
const HALF := Vector2(13, 5)
const MIN_FEET := Vector2(16, 36)
const MAX_FEET := Vector2(1424, 891)
const BOAR_ROUTE := [Vector2(33, 26), Vector2(-49, 39), Vector2(-67, -24), Vector2.ZERO]
const WOLF_ROUTE := [Vector2(-64, 14), Vector2(-12, 37), Vector2(35, 2), Vector2.ZERO]
const HUNT := [Vector2(886, 441), Vector2(949, 473), Vector2(1078, 460), Vector2(1005, 421)]

var facing := Vector2.RIGHT
var stride := 0.0
var action: String:
	get: return POSES[_state]
var sleeping: bool:
	get: return _state == State.SLEEP
var investigating: bool:
	get: return _state == State.SEEK or _state == State.SEARCH
var fleeing: bool:
	get: return _state == State.FLEE or _state == State.RECOVER
var progress: float:
	get: return 1.0 - _remaining / _duration

var _id: int
var _home: Vector2
var _body: CharacterBody2D
var _state := State.WAIT
var _goal: Vector2
var _leg := 0
var _night := false
var _remaining := 1.0
var _duration := 1.0


func _init(id: int, home: Vector2, body: CharacterBody2D) -> void:
	_id = id
	_home = home
	_body = body
	_goal = home
	if id == Actor.BOAR:
		_begin(State.FORAGE, 8.0)
	else:
		facing = Vector2.LEFT
		if id == Actor.SILVER:
			_begin(State.FORAGE, 2.0)
		else:
			_begin(State.SLEEP, 6.0)


func _begin(state: State, seconds: float) -> void:
	_state = state
	_duration = seconds
	_remaining = seconds


func reset() -> void:
	_begin(State.WAIT, 3.0)


func investigate(point: Vector2) -> void:
	if investigating or fleeing:
		return
	_goal = point.clamp(MIN_FEET, MAX_FEET)
	_begin(State.SEEK, 4.0)


func flee(player: Vector2) -> void:
	var away := player.direction_to(_body.position)
	if away.is_zero_approx():
		away = -facing
	_goal = (_body.position + away * 148).clamp(MIN_FEET, MAX_FEET)
	_begin(State.FLEE, 2.2)


func _patrol() -> void:
	var route := BOAR_ROUTE if _id == Actor.BOAR else (HUNT if _night else WOLF_ROUTE)
	_goal = route[_leg]
	if _id == Actor.BOAR or not _night:
		_goal += _home
	_goal = _goal.clamp(MIN_FEET, MAX_FEET)
	_leg = (_leg + 1) % route.size()
	_begin(State.ROAM, 9.0)


func _arrive() -> void:
	match _state:
		State.SEEK:
			_begin(State.SEARCH, 2.4)
		State.FLEE:
			_begin(State.RECOVER, 3.0)
		State.ROAM:
			if _id == Actor.BOAR and _night:
				_begin(State.SLEEP, 12.0)
			elif _id != Actor.BOAR and not _night and _leg % 2 == 0:
				_begin(State.SLEEP, 5.0)
			else:
				_begin(State.FORAGE, 0.9 if _night else 2.8)
		_:
			_patrol()


func advance(delta: float, night: bool, player: Vector2, obstacles: Array[Rect2],
		others: Array[Vector2]) -> void:
	if night != _night:
		_night = night
		if _id != Actor.BOAR and not investigating and not fleeing and _state != State.WAIT:
			_leg = 0
			if night and _id == Actor.SILVER:
				_begin(State.HOWL, 1.3)
			else:
				_patrol()
		elif _id == Actor.BOAR and sleeping and not night:
			_patrol()
	while delta > 0:
		var tick := minf(delta, _remaining)
		delta -= tick
		_remaining -= tick
		if action == "walk" and _move(tick, player, obstacles, others):
			_arrive()
		elif _remaining == 0:
			_arrive()


# Return true on arrival or if the destination cannot be entered.
func _move(delta: float, player: Vector2, obstacles: Array[Rect2], others: Array[Vector2]) -> bool:
	# The second wolf follows the leader's actual path. A missing leader
	# (first slot = INF) leaves the survivor hunting independently.
	if _id == Actor.DUSK and _night and _state == State.ROAM and not others.is_empty() and others[0].is_finite():
		_goal = (others[0] + Vector2(40, 22)).clamp(MIN_FEET, MAX_FEET)
	var speed := 20.0 if _id == Actor.BOAR else (44.0 if _night else 26.0)
	if _state == State.FLEE:
		speed = 88.0
	elif _state == State.SEEK:
		speed = 54.0
	elif _id == Actor.DUSK and _night:
		speed = 55.0
	var distance := delta * speed
	# Keep checks smaller than a hoof even on a slow frame.
	while distance > 0:
		var step := minf(distance, 3.0)
		var start := _body.position
		var end := start.move_toward(_goal, step)
		var barrier := _blocker(end, player, obstacles, others)
		if barrier.has_area():
			if barrier.has_point(_goal):
				return true
			# Slide towards the far edge of a prop instead of walking into it.
			var center := barrier.get_center()
			if start.x <= barrier.position.x or start.x >= barrier.end.x:
				end = start + Vector2.DOWN * (step if _goal.y >= center.y else -step)
			else:
				end = start + Vector2.RIGHT * (step if _goal.x >= center.x else -step)
			end = end.clamp(MIN_FEET, MAX_FEET)
			if _blocker(end, player, obstacles, others).has_area():
				return true
		if absf(end.x - start.x) > 0.01:
			facing = Vector2(signf(end.x - start.x), 0)
		stride += start.distance_to(end)
		_body.position = end
		if end == _goal:
			return true
		distance -= step
	return false


func _blocker(feet: Vector2, player: Vector2, obstacles: Array[Rect2], others: Array[Vector2]) -> Rect2:
	var footprint := Rect2(feet - HALF, HALF * 2)
	var traveller := Rect2(player - Vector2(6, 6), Vector2(12, 12))
	if player.is_finite() and footprint.intersects(traveller):
		return traveller.grow_individual(HALF.x, HALF.y, HALF.x, HALF.y)
	for other in others:
		if other.is_finite() and footprint.intersects(Rect2(other - HALF, HALF * 2)):
			return Rect2(other - HALF * 2, HALF * 4)
	for box in obstacles:
		if footprint.intersects(box):
			return box.grow_individual(HALF.x, HALF.y, HALF.x, HALF.y)
	return Rect2()


func snapshot() -> Dictionary:
	return {state=_state, goal=_goal, leg=_leg, night=_night, remaining=_remaining,
		duration=_duration, stride=stride}


static func valid_snapshot(data: Dictionary) -> bool:
	if not data.get("state") is int or data.state < 0 or data.state >= State.size():
		return false
	if not data.get("leg") is int or data.leg < 0 or data.leg >= HUNT.size() or not data.get("night") is bool:
		return false
	if not data.get("goal") is Vector2 or data.goal != data.goal.clamp(MIN_FEET, MAX_FEET):
		return false
	for key in ["remaining", "duration", "stride"]:
		if not data.get(key) is float or not is_finite(data[key]) or data[key] < 0:
			return false
	return data.duration > 0 and data.duration <= 12 and data.remaining <= data.duration


func restore(data: Dictionary) -> void:
	_state = data.state
	_goal = data.goal
	_leg = data.leg
	_night = data.night
	_remaining = data.remaining
	_duration = data.duration
	stride = data.stride
