## Feet are at the local origin. One 32-pixel stride contains two footfalls.
extends AnimatedSprite2D

enum Facing { FRONT, RIGHT, BACK, LEFT }

const STRIDE := 32.0
const IDLE := [&"idle_front", &"idle_right", &"idle_back", &"idle_left"]
const WALK := [&"walk_front", &"walk_right", &"walk_back", &"walk_left"]
const CROUCH := [&"crouch_front", &"crouch_right", &"crouch_back", &"crouch_left"]
const SNEAK := [&"sneak_front", &"sneak_right", &"sneak_back", &"sneak_left"]
const GATHER := [&"gather_front", &"gather_right", &"gather_back", &"gather_left"]
const CHOP := [&"chop_front", &"chop_right", &"chop_back", &"chop_left"]
const Cloak := preload("res://actors/hide_cloak.gd")
const Art := preload("res://actors/hero_art.gd")
const TRAVELLER := preload("res://art/actors/traveller.tres")
const FIGHTER := preload("res://art/actors/fighter.png")
const WOODCUTTER := preload("res://art/actors/woodcutter.png")
const COMBAT_CELL := Vector2i(72, 64)
# Start column and length, repeated in facing order on the Fighter sheet.
const COMBAT := {
	"guard": Vector2i(0, 4), "attack": Vector2i(4, 10), "hurt": Vector2i(14, 5),
	"heal": Vector2i(19, 8), "down": Vector2i(27, 6),
}

static var _battle: SpriteFrames
static var _stealth: SpriteFrames
static var _woodcutter: SpriteFrames
var _cloak: Cloak
var cloak_equipped := false:
	set(value):
		if value == cloak_equipped:
			return
		cloak_equipped = value
		if not _cloak:
			_cloak = Cloak.new(self)
		_cloak.show_layers(value)
var axe_equipped := false
var _view := Facing.FRONT


func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	# Prepare the shared atlas at scene load, before a player taps Sneak.
	if not _stealth:
		_stealth = _field_frames(ImageTexture.create_from_image(Art.new().bake_stealth()))
		_woodcutter = _field_frames(WOODCUTTER)
	_explore()


func _process(_delta: float) -> void:
	if cloak_equipped:
		_cloak.pose(self, _view)


func _explore(sneaking := false, gathering := false) -> void:
	var clips := _stealth if sneaking else TRAVELLER
	if axe_equipped and not gathering:
		clips = _woodcutter
	if sprite_frames == clips:
		return
	sprite_frames = clips
	animation = CROUCH[_view] if sneaking else IDLE[_view]
	offset.y = -12 if clips == _woodcutter else -Art.SIZE.y * 0.5


static func _field_frames(sheet: Texture2D) -> SpriteFrames:
	var armed := sheet == WOODCUTTER
	var size := COMBAT_CELL if armed else Art.SIZE
	var groups := [IDLE, WALK, CROUCH, SNEAK, CHOP] if armed else [CROUCH, SNEAK]
	var clips := SpriteFrames.new()
	clips.remove_animation(&"default")
	for view in Facing.size():
		var column := 0
		for group: Array in groups:
			var clip: StringName = group[view]
			clips.add_animation(clip)
			clips.set_animation_speed(clip, 20.0)
			var idle := group == IDLE or group == CROUCH
			var count := Art.IDLE_FRAMES if idle else Art.WALK_FRAMES
			if group == CHOP:
				count = floori(sheet.get_width() / float(size.x)) - column
				clips.set_animation_loop(clip, false)
			for i in count:
				var cell := AtlasTexture.new()
				cell.atlas = sheet
				cell.region = Rect2i(Vector2i(column, view) * size, size)
				clips.add_frame(clip, cell, [18, 17, 22, 3][i] if idle else 1)
				column += 1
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
	if axe_equipped and action == "attack":
		# The combat strike lands at 45%, a little earlier than a field swing.
		_swing(progress, 0.45)
		return
	if axe_equipped and action == "guard":
		_explore()
		animation = IDLE[_view]
		frame = 1 if progress > 0.25 and progress < 0.75 else 0
		return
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
	_explore(false, true)
	if not direction.is_zero_approx():
		_face(direction, 0.0)
	animation = GATHER[_view]
	var count := sprite_frames.get_frame_count(animation)
	frame = clampi(int(progress * count), 0, count - 1)


func chop(direction: Vector2, progress: float) -> void:
	if not direction.is_zero_approx():
		_face(direction, 0.0)
	_swing(progress, 0.55)


func _swing(progress: float, contact: float) -> void:
	sprite_frames = _woodcutter
	offset.y = -12
	animation = CHOP[_view]
	const IMPACT := 7
	var count := sprite_frames.get_frame_count(animation)
	if progress < contact:
		frame = clampi(floori(progress / contact * IMPACT), 0, IMPACT - 1)
	else:
		frame = mini(IMPACT + floori(inverse_lerp(contact, 1.0, progress) * (count - IMPACT)), count - 1)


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
