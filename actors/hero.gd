## Feet are at the local origin. One 32-pixel stride contains two footfalls.
extends Node2D

const Art := preload("res://actors/hero_art.gd")
const STRIDE := 32.0

static var _atlas: ImageTexture
var _view := Art.FRONT
var _flip := false
var _frame := 0


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _atlas == null:
		_atlas = ImageTexture.create_from_image(Art.new().bake())


func pose(direction: Vector2, distance: float, elapsed: float) -> void:
	var view := _view
	var flip := _flip
	var frame: int
	if direction.is_zero_approx():
		# Breathe once every two seconds, with a brief blink every other breath.
		var breath := fmod(elapsed, 2.0)
		frame = 1 if breath < 0.8 else 0
		if fmod(elapsed, 4.0) > 3.85:
			frame = 3
		elif breath > 1.2:
			frame = 2
	else:
		# Hysteresis keeps a noisy thumbstick near a diagonal from flipping views.
		var bias := -0.08 if _view == Art.SIDE else 0.08
		if absf(direction.x) > absf(direction.y) + bias:
			view = Art.SIDE
			flip = direction.x < 0.0
		else:
			view = Art.BACK if direction.y < 0.0 else Art.FRONT
			flip = false
		frame = Art.IDLE_FRAMES + int(distance * Art.WALK_FRAMES / STRIDE) % Art.WALK_FRAMES
	if frame != _frame or view != _view or flip != _flip:
		_view = view
		_flip = flip
		_frame = frame
		queue_redraw()


func _draw() -> void:
	var source := Rect2(Vector2i(_frame, _view) * Art.SIZE, Art.SIZE)
	var dest := Rect2(Vector2(-Art.SIZE.x / 2.0, -Art.SIZE.y), Art.SIZE)
	if _flip:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1, 1))
	draw_texture_rect_region(_atlas, dest, source)
