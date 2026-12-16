## Feet are at the local origin. One 32-pixel stride contains two footfalls.
extends AnimatedSprite2D

enum Facing { FRONT, RIGHT, BACK, LEFT }

const STRIDE := 32.0
const IDLE := [&"idle_front", &"idle_right", &"idle_back", &"idle_left"]
const WALK := [&"walk_front", &"walk_right", &"walk_back", &"walk_left"]
const CROUCH := [&"crouch_front", &"crouch_right", &"crouch_back", &"crouch_left"]
const SNEAK := [&"sneak_front", &"sneak_right", &"sneak_back", &"sneak_left"]
const GATHER := [&"gather_front", &"gather_right", &"gather_back", &"gather_left"]
const Art := preload("res://actors/hero_art.gd")
const TRAVELLER := preload("res://art/actors/traveller.tres")
const FIGHTER := preload("res://art/actors/fighter.png")
const COMBAT_CELL := Vector2i(72, 64)
# Start column and length, repeated in facing order on the Fighter sheet.
const COMBAT := {
	"guard": Vector2i(0, 4), "attack": Vector2i(4, 10), "hurt": Vector2i(14, 5),
	"heal": Vector2i(19, 8), "down": Vector2i(27, 6),
}

static var _battle: SpriteFrames
static var _stealth: SpriteFrames
var _view := Facing.FRONT


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Prepare the shared atlas at scene load, before a player taps Sneak.
	if not _stealth:
		_stealth = _stealth_frames()
	_explore()


func _explore(sneaking := false) -> void:
	var clips := _stealth if sneaking else TRAVELLER
	if sprite_frames == clips:
		return
	sprite_frames = clips
	animation = CROUCH[_view] if sneaking else IDLE[_view]
	offset.y = -Art.SIZE.y * 0.5


static func _stealth_frames() -> SpriteFrames:
	var sheet := ImageTexture.create_from_image(Art.new().bake_stealth())
	var clips := SpriteFrames.new()
	clips.remove_animation(&"default")
	for view in Facing.size():
		clips.add_animation(CROUCH[view])
		clips.set_animation_speed(CROUCH[view], 20.0)
		clips.add_animation(SNEAK[view])
		for i in Art.IDLE_FRAMES + Art.WALK_FRAMES:
			var cell := AtlasTexture.new()
			cell.atlas = sheet
			cell.region = Rect2i(Vector2i(i, view) * Art.SIZE, Art.SIZE)
			if i < Art.IDLE_FRAMES:
				clips.add_frame(CROUCH[view], cell, [18, 17, 22, 3][i])
			else:
				clips.add_frame(SNEAK[view], cell)
	return clips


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


func pose(direction: Vector2, distance: float, elapsed: float, sneaking := false) -> void:
	_explore(sneaking)
	if direction.is_zero_approx():
		animation = CROUCH[_view] if sneaking else IDLE[_view]
		frame = _idle_frame(elapsed)
		return

	# Hysteresis keeps a noisy thumbstick near a diagonal from flipping views.
	var bias := -0.08 if _view == Facing.RIGHT or _view == Facing.LEFT else 0.08
	_face(direction, bias)
	animation = SNEAK[_view] if sneaking else WALK[_view]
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
