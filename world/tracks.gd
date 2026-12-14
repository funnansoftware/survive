extends Node2D
## World-space impressions in clay, then progressively lighter mud on dry ground.

const MUD := preload("res://art/field/mud.png")
const LIFETIME := 24.0
const TRANSFER_STEPS := 4
const MAX_PRINTS := 160
const SPOKES := [Vector2(-18, -31), Vector2(24, -43), Vector2(-33, -19)]

class BootPrint:
	var point: Vector2
	var angle: float
	var strength: float
	var in_clay: bool
	var left: bool
	var age := 0.0

var _mud := MUD.get_image()
var _prints: Array[BootPrint] = []
var _remaining := 0


func is_mud(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, _mud.get_size()).has_point(point) and _mud.get_pixel(
		floori(point.x), floori(point.y)).r > 0.5


func wash() -> void:
	_remaining = 0


func stamp(point: Vector2, direction: Vector2, left: bool) -> void:
	var soft := is_mud(point)
	if not soft and _remaining == 0:
		return
	var boot := BootPrint.new()
	boot.point = point.round()
	boot.angle = Vector2.UP.angle_to(direction) + (-0.19 if left else 0.19)
	boot.in_clay = soft
	boot.left = left
	if soft:
		boot.strength = 1.0
		_remaining = TRANSFER_STEPS
	else:
		boot.strength = 0.85 * _remaining / TRANSFER_STEPS
		_remaining -= 1
	if _prints.size() == MAX_PRINTS:
		_prints.pop_front()
	_prints.append(boot)
	queue_redraw()


func _process(delta: float) -> void:
	if _prints.is_empty():
		return
	for boot in _prints:
		boot.age += delta
	while not _prints.is_empty() and _prints.front().age >= LIFETIME:
		_prints.pop_front()
	queue_redraw()


func _draw() -> void:
	for boot in _prints:
		var age := boot.age
		var opacity := boot.strength * (1.0 - smoothstep(8.0, LIFETIME, age))
		var shade := Color("37231e", opacity)
		# Mirror the arch between left and right. Each boot has a broader toe
		# than heel, with raised clay catching the light at the lip.
		draw_set_transform(boot.point, boot.angle, Vector2(-1 if boot.left else 1, 1))
		if boot.in_clay:
			var rim := Color("a88a6d", opacity*0.72)
			draw_rect(Rect2(2, -3, 1, 4), rim)
			draw_rect(Rect2(-1, 5, 3, 1), rim)
			draw_rect(Rect2(2, 3, 1, 2), rim)
		draw_rect(Rect2(-1, -5, 3, 1), shade)
		draw_rect(Rect2(-3, -4, 5, 4), shade)
		draw_rect(Rect2(-2, 0, 4, 1), shade)
		draw_rect(Rect2(0, 1, 2, 1), Color("513d31", opacity))
		draw_rect(Rect2(-2, 2, 4, 3), shade)
		if boot.in_clay:
			var glint := Color("907863", opacity * smoothstep(0.14, 1.0, age) * 0.66)
			draw_rect(Rect2(-2, -3, 2, 1), glint)
			draw_rect(Rect2(0, 3, 1, 1), glint)
			if age < 0.29:
				draw_set_transform(Vector2.ZERO)
				for velocity in SPOKES:
					var offset: Vector2 = velocity * age + Vector2.DOWN * 150 * age * age
					if offset.y < 0:
						var pixel := (boot.point + offset).round()
						draw_rect(Rect2(pixel, Vector2(2, 2)), Color("48382f"))
						draw_rect(Rect2(pixel, Vector2.ONE), Color("957b60"))
