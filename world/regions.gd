extends RefCounted
## World coordinates shared by the scenery, trail, soundscape and travel map.
const WOOD := 1440
const FEN := 2200
const CROSSING := Vector2(2528, 405)
const HEARTH := Vector2(2800, 405)
const REGIONS := ["Rainfield", "Mosswood", "Lantern Fen"]


static func region_at(point: Vector2) -> int:
	return 2 if point.x >= FEN else (1 if point.x >= WOOD else 0)


static func region_name(point: Vector2) -> String:
	return REGIONS[region_at(point)]
