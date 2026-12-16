extends RefCounted

const Sight := preload("res://rules/sight.gd")


static func run(check: Callable) -> void:
	var origin := Vector2(458, 450)
	var sight := Sight.new(130, PI / 4)
	sight.update(origin, Vector2(2, 0), [])
	check.call(sight.polygon[0] == origin and sight.contains(origin)
		and sight.contains(origin + Vector2(130, 0)) and sight.contains(origin + Vector2(60, 60)),
		"Visibility includes the apex, centerline range limit and cone edges.")
	check.call(not sight.contains(origin + Vector2(131, 0)) and not sight.contains(origin + Vector2(60, -61))
		and not sight.contains(origin + Vector2.LEFT), "Range, angle and facing limit detection.")

	var trunk := Rect2(origin + Vector2(40, -5), Vector2(10, 10))
	var fence := Rect2(origin + Vector2(70, -20), Vector2(5, 40))
	check.call(Sight.obstructed(origin, origin + Vector2(55, 0), [trunk])
		and Sight.obstructed(origin + Vector2(55, 0), origin, [trunk])
		and not Sight.obstructed(origin, origin + Vector2(52, 8), [trunk])
		and not Sight.obstructed(origin, origin + Vector2(35, 0), [trunk]),
		"A clear approach works from any direction, but a trunk blocks engagement both ways.")
	sight.update(origin, Vector2.RIGHT, [fence, trunk])
	check.call(sight.contains(origin + Vector2(39, 0)) and not sight.contains(origin + Vector2(52, 0))
		and sight.contains(origin + Vector2(52, 8)) and not sight.contains(origin + Vector2(80, 15))
		and sight.contains(origin + Vector2(80, 25)), "Nearest opaque face clips each ray independently.")
	# A single-pixel post between regular arc samples should still cast a shadow.
	sight.update(origin, Vector2.RIGHT, [Rect2(origin + Vector2(100, 2), Vector2(1, 1))])
	check.call(not sight.contains(origin + Vector2(120, 3)) and sight.contains(origin + Vector2(120, 4))
		and not Geometry2D.triangulate_polygon(sight.polygon).is_empty(), "Thin cover clips the drawn cone.")

	sight.update(origin, Vector2.LEFT, [trunk])
	check.call(sight.contains(origin + Vector2(-90, 2)) and sight.contains(origin + Vector2(-90, -2))
		and not sight.contains(origin + Vector2(10, 0)), "Facing left works across the angle wrap.")
	sight.update(origin, Vector2.ZERO, [])
	check.call(sight.polygon.is_empty() and not sight.contains(origin), "A lost facing clears stale sight.")
