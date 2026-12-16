## Feet are at the local origin. One 32-pixel stride contains two footfalls.
extends AnimatedSprite2D

enum Facing { FRONT, RIGHT, BACK, LEFT }

const STRIDE := 32.0
const IDLE := [&"idle_front", &"idle_right", &"idle_back", &"idle_left"]
const WALK := [&"walk_front", &"walk_right", &"walk_back", &"walk_left"]
const GATHER := [&"gather_front", &"gather_right", &"gather_back", &"gather_left"]
const TRAVELLER := preload("res://art/actors/traveller.tres")
const FIGHTER := preload("res://art/actors/fighter.png")
const COMBAT_CELL := Vector2i(72, 64)
# Start column and length, repeated in facing order on the Fighter sheet.
const COMBAT := {
	"guard": Vector2i(0, 4), "attack": Vector2i(4, 10), "hurt": Vector2i(14, 5),
	"heal": Vector2i(19, 8), "down": Vector2i(27, 6),
}

static var _battle: SpriteFrames
var _view := Facing.FRONT


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_explore()


func _explore() -> void:
	if sprite_frames == TRAVELLER:
		return
	sprite_frames = TRAVELLER
	animation = IDLE[_view]
	offset.y = -sprite_frames.get_frame_texture(animation, 0).get_height() * 0.5


static func _battle_frames() -> SpriteFrames:
	var clips := SpriteFrames.new()
	for row in Facing.size():
		for column in floori(FIGHTER.get_width() / float(COMBAT_CELL.x)):
			var cell := AtlasTexture.new()
			cell.atlas = FIGHTER
			cell.region = Rect2i(Vector2i(column, row) * COMBAT_CELL, COMBAT_CELL)
			clips.add_frame(&"default", cell)
	return clips


func combat(direction: Vector2, action: String, progress: float) -> void:
	if not direction.is_zero_approx():
		_face(direction, 0.0)
	if not _battle:
		_battle = _battle_frames()
	if sprite_frames != _battle:
		sprite_frames = _battle
		animation = &"default"
		offset.y = -12  # Feet at y=44 in a centered 64-pixel image.
	var span: Vector2i = COMBAT.get(action, COMBAT.guard)
	var column := span.x + clampi(int(progress * span.y), 0, span.y - 1)
	frame = _view * floori(FIGHTER.get_width() / float(COMBAT_CELL.x)) + column


func pose(direction: Vector2, distance: float, elapsed: float) -> void:
	_explore()
	if direction.is_zero_approx():
		animation = IDLE[_view]
		frame = _idle_frame(elapsed)
		return

	# Hysteresis keeps a noisy thumbstick near a diagonal from flipping views.
	var bias := -0.08 if _view == Facing.RIGHT or _view == Facing.LEFT else 0.08
	_face(direction, bias)
	animation = WALK[_view]
	var count := sprite_frames.get_frame_count(animation)
	frame = int(distance * count / STRIDE) % count


func gather(direction: Vector2, progress: float) -> void:
	_explore()
	if not direction.is_zero_approx():
		_face(direction, 0.0)
	animation = GATHER[_view]
	var count := sprite_frames.get_frame_count(animation)
	frame = clampi(int(progress * count), 0, count - 1)


func _face(direction: Vector2, bias: float) -> void:
	if absf(direction.x) > absf(direction.y) + bias:
		_view = Facing.LEFT if direction.x < 0.0 else Facing.RIGHT
	else:
		_view = Facing.BACK if direction.y < 0.0 else Facing.FRONT


func _idle_frame(elapsed: float) -> int:
	# Sample the clip on the field clock so the reflection blinks in sync.
	var count := sprite_frames.get_frame_count(animation)
	var period := 0.0
	for i in count:
		period += sprite_frames.get_frame_duration(animation, i)
	var tick := fmod(elapsed * sprite_frames.get_animation_speed(animation), period)
	for i in count:
		tick -= sprite_frames.get_frame_duration(animation, i)
		if tick < 0.0:
			return i
	return 0
