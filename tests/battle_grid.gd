extends RefCounted

const Grid := preload("res://rules/battle_grid.gd")


static func run(check: Callable) -> void:
	var grid := Grid.new()
	var start := Vector2i(1, 2)
	var enemy := Vector2i(6, 2)
	var east := start + Vector2i.RIGHT
	var ne := east + Vector2i.UP
	check.call(grid.reachable(start, enemy, 5).size() == 8, "All eight neighbors cost 5 feet.")
	check.call(grid.reachable(Vector2i.ZERO, enemy, 5).size() == 3, "Clip movement at the board edge.")
	var straight := grid.approach(start, enemy, 20)
	check.call(straight == [east, Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2)]
		and Grid.charge(start, straight, enemy), "Four straight steps into reach enable a charge.")
	check.call(grid.approach(start, enemy, 10) == [east, Vector2i(3, 2)],
		"Use the affordable part of the full approach route.")
	check.call(grid.approach(enemy, start, 40).size() == 4 and grid.approach(start, east, 40).is_empty(),
		"Approach from either side and stop at melee reach.")
	check.call(not Grid.charge(east, straight.slice(1), enemy)
		and not Grid.charge(start, straight, enemy + Vector2i.UP)
		and not Grid.charge(start + Vector2i.UP, straight, enemy),
		"A short run, a target off the line, or turning in the final 20 feet breaks the charge.")
	grid.blocked[east] = true
	check.call(not grid.adjacent(start, ne) and not grid.valid(east)
		and grid.path(start, ne, enemy, 10) == [start + Vector2i.UP, ne],
		"A wall corner blocks both melee and diagonal movement.")
	grid.blocked.clear()
	var moves := grid.reachable(start, east, 5)
	check.call(not moves.has(start) and not moves.has(east) and not moves.has(ne)
		and grid.path(start, east, east, 30).is_empty(), "No movement onto or diagonally past a foe.")
	grid.difficult[east] = true
	var beyond := east + Vector2i.RIGHT
	check.call(grid.path(start, east, enemy, 5).is_empty() and grid.reachable(start, enemy, 10)[east] == 10,
		"Difficult terrain costs 10 feet to enter.")
	var detour := grid.path(start, beyond, enemy, 10)
	check.call(detour.size() == 2 and east not in detour and detour[-1] == beyond,
		"Prefer a cheaper route around difficult terrain.")
	for y in Grid.SIZE.y:
		grid.blocked[Vector2i(4, y)] = true
	check.call(grid.approach(start, enemy, 40).is_empty(), "An impassable barrier prevents pursuit.")
