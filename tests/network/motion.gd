extends RefCounted
## One simulation for the dedicated server and offline play. Clients supply
## direction only. Packet count and client frame rate never advance the clock.
const SIZE := Vector2(400, 200)
const SPEED := 96.0
const INPUT_LIFETIME := 0.25

var positions: Dictionary[int, Vector2] = {}
var _directions: Dictionary[int, Vector2] = {}
var _remaining: Dictionary[int, float] = {}


func join(id: int) -> void:
	var spawn := SIZE / 2
	while spawn in positions.values():
		spawn.x += 32
	positions[id] = spawn
	steer(id, Vector2.ZERO)


func leave(id: int) -> void:
	positions.erase(id)
	_directions.erase(id)
	_remaining.erase(id)


func steer(id: int, direction: Vector2) -> void:
	if not positions.has(id) or not direction.is_finite() or direction.length_squared() > 2.0:
		return
	_directions[id] = direction.limit_length()
	_remaining[id] = INPUT_LIFETIME


func advance(delta: float) -> void:
	for id in positions:
		# A hidden tab can stop sending input without ever sending a key-up.
		var elapsed := minf(delta, _remaining[id])
		_remaining[id] -= elapsed
		var step := _directions[id] * SPEED * elapsed
		positions[id] = (positions[id] + step).clamp(Vector2.ZERO, SIZE)
