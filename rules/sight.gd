extends RefCounted
## World-space visibility. Rebuild on a change of pose or cover. Detection and
## the optional overlay use the same outline, including the shadows of props.
const ARC_STEP := deg_to_rad(3.0)
const CORNER_STEP := 0.0005  # Less than a tenth of a pixel at the boar's range.

var polygon := PackedVector2Array()
var _radius: float
var _half_angle: float


func _init(radius: float, half_angle_radians: float) -> void:
	_radius = radius
	_half_angle = half_angle_radians


func contains(point: Vector2) -> bool:
	return polygon.size() >= 3 and Geometry2D.is_point_in_polygon(point, polygon)


static func obstructed(origin: Vector2, target: Vector2, obstacles: Array[Rect2]) -> bool:
	var edges := PackedVector2Array()
	if not _collect_edges(origin, origin.distance_squared_to(target), obstacles, edges):
		return true
	return not _cast(origin, target, edges).is_equal_approx(target)


static func _collect_edges(origin: Vector2, range_squared: float, obstacles: Array[Rect2],
		edges: PackedVector2Array) -> bool:
	# Only the one or two sides facing the observer can be hit first.
	# Each pair of endpoints represents a segment.
	for box in obstacles:
		var near := origin.clamp(box.position, box.end)
		if near == origin:
			return false
		if near.distance_squared_to(origin) >= range_squared:
			continue
		if near.x != origin.x:
			edges.append(Vector2(near.x, box.position.y))
			edges.append(Vector2(near.x, box.end.y))
		if near.y != origin.y:
			edges.append(Vector2(box.position.x, near.y))
			edges.append(Vector2(box.end.x, near.y))
	return true


static func _cast(origin: Vector2, end: Vector2, edges: PackedVector2Array) -> Vector2:
	for i in range(0, edges.size(), 2):
		var hit = Geometry2D.segment_intersects_segment(origin, end, edges[i], edges[i + 1])
		if hit != null:
			end = hit
	return end


func update(origin: Vector2, facing: Vector2, obstacles: Array[Rect2]) -> void:
	polygon.clear()
	if facing.is_zero_approx() or _radius <= 0 or _half_angle <= 0:
		return
	var edges := PackedVector2Array()
	if not _collect_edges(origin, _radius * _radius, obstacles, edges):
		return

	var forward := facing.normalized()
	var angles := PackedFloat64Array()
	var steps := ceili(_half_angle / ARC_STEP)
	for i in range(-steps, steps + 1):
		angles.append(_half_angle * i / steps)
	# Sample both sides of each silhouette so even thin trunks cast a sharp shadow.
	for corner in edges:
		var angle := forward.angle_to(corner - origin)
		if absf(angle) < _half_angle:
			angles.append(maxf(-_half_angle, angle - CORNER_STEP))
			angles.append(minf(_half_angle, angle + CORNER_STEP))
	angles.sort()
	polygon.append(origin)
	var previous := -INF
	for angle in angles:
		if angle - previous < 0.00001:
			continue
		previous = angle
		polygon.append(_cast(origin, origin + forward.rotated(angle) * _radius, edges))
