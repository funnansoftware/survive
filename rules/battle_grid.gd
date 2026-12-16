extends RefCounted
## One step covers 5 feet, including diagonals. Terrain changes the cost to enter a cell.

const SIZE := Vector2i(9, 5)
const DIRECTIONS := [
	Vector2i.RIGHT, Vector2i.LEFT, Vector2i.UP, Vector2i.DOWN,
	Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(-1, 1),
]

var blocked := {}
var difficult := {}


func valid(cell: Vector2i) -> bool:
	return Rect2i(Vector2i.ZERO, SIZE).has_point(cell) and not blocked.has(cell)


func cost(cell: Vector2i) -> int:
	return 10 if difficult.has(cell) else 5


func adjacent(a: Vector2i, b: Vector2i, occupied := Vector2i(-1, -1)) -> bool:
	if not valid(a) or not valid(b) or a == occupied or b == occupied:
		return false
	var span := (b - a).length_squared()
	if span != 2:
		return span == 1
	# A diagonal must clear both flanking cells.
	var x := Vector2i(b.x, a.y)
	var y := Vector2i(a.x, b.y)
	return valid(x) and valid(y) and x != occupied and y != occupied


func reachable(start: Vector2i, enemy: Vector2i, budget: int) -> Dictionary:
	var distances := _search(start, enemy, budget, {})
	distances.erase(start)
	return distances


func path(start: Vector2i, destination: Vector2i, enemy: Vector2i, budget: int) -> Array[Vector2i]:
	var previous := {}
	_search(start, enemy, budget, previous)
	return _trace(previous, destination)


func approach(start: Vector2i, enemy: Vector2i, budget: int) -> Array[Vector2i]:
	if adjacent(start, enemy) or not valid(enemy):
		return []
	# Plan past the turn limit so a detour can begin by moving away from the target.
	var previous := {}
	var distances := _search(start, enemy, SIZE.x * SIZE.y * 10, previous)
	var best := Vector2i(-1, -1)
	for direction: Vector2i in DIRECTIONS:
		var cell := enemy + direction
		if distances.has(cell) and adjacent(cell, enemy) and distances[cell] < distances.get(best, INF):
			best = cell
	while previous.has(best) and distances[best] > budget:
		best = previous[best]
	return _trace(previous, best)


func _search(start: Vector2i, enemy: Vector2i, budget: int, previous: Dictionary) -> Dictionary:
	if not valid(start) or start == enemy:
		return {}
	var distances := {start: 0}
	var pending: Array[Vector2i] = [start]
	while not pending.is_empty():
		# Scan at most 45 cells. Keeping ties in insertion order favors straight routes.
		var current := pending[0]
		for cell in pending:
			if distances[cell] < distances[current]:
				current = cell
		pending.erase(current)
		for direction: Vector2i in DIRECTIONS:
			var next := current + direction
			# Every edge into next has the same cost, so its first visit is optimal.
			if distances.has(next) or not adjacent(current, next, enemy):
				continue
			var total: int = distances[current] + cost(next)
			if total <= budget:
				distances[next] = total
				previous[next] = current
				pending.append(next)
	return distances


func _trace(previous: Dictionary, cell: Vector2i) -> Array[Vector2i]:
	var steps: Array[Vector2i] = []
	while previous.has(cell):
		steps.append(cell)
		cell = previous[cell]
	steps.reverse()
	return steps


static func charge(start: Vector2i, steps: Array[Vector2i], enemy: Vector2i) -> bool:
	if steps.size() < 4:
		return false
	var heading := enemy - steps[-1]
	if heading not in DIRECTIONS:
		return false
	# A charge depends on the last 20 feet traveled, regardless of terrain cost.
	for i in range(steps.size() - 4, steps.size()):
		var prior := start if i == 0 else steps[i - 1]
		if steps[i] - prior != heading:
			return false
	return true
