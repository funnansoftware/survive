extends Sprite2D
## The roots stay planted. Only the wood above the cut recoils and falls.

const CUT := 12
const IMPACT := 0.78
const LEAVES := preload("res://art/grove/leaves.png")
const LEAF_SPRITES := [Rect2(5, 9, 7, 6), Rect2(39, 12, 7, 5), Rect2(54, 3, 4, 4)]
const CHIPS := [Color("845334"), Color("e2a754"), Color("ffdb88"), Color("bd793e")]
# A fresh cut over each tree's own roots, lichen and bark.
const GRAIN := [
	"......xxx..xx.......",
	"...xxxhffxxffxxxx...",
	"..xhffaaaaaaaaafhx..",
	".xffaabbbbbaaaaaffx.",
	".xhaabafaaaabbaabhx.",
	".xgbaabbbaaabbabafx.",
	"..xghaaabbbbaaahgx..",
	"...xkghhhhahhhgkx...",
	".....xxkkkkkxx......",
]

static var _cut_surface: ImageTexture
var reflection: Sprite2D
var crown_shadow: Sprite2D
var _crown: Sprite2D
var _mirror: Sprite2D
var _side := 1.0
var _age := 0.0
var _falling := false
var _cuts := 0


func _ready() -> void:
	set_process(false)


func cut_side() -> int:
	return int(_side)


func restore_cut(side: int, strikes: int, felled: bool) -> void:
	# Reuse the same root, reflection and collision changes as a live hit,
	# without replaying the swing, the falling crown or the particle burst.
	hit(Vector2(side, 0), felled)
	_cuts = strikes
	_age = IMPACT + 0.56
	if felled:
		_remove_crown()
	set_process(false)


func _remove_crown() -> void:
	crown_shadow.queue_free()
	_crown.queue_free()
	_mirror.queue_free()
	_crown = null


func hit(direction: Vector2, felled: bool) -> void:
	_side = -1.0 if direction.x < 0.0 else 1.0
	_falling = felled
	_age = 0.0
	_cuts += 1
	if not _crown:
		_crown = _separate(self)
		_mirror = _separate(reflection)
	if felled:
		# The sight and battle grid queries also use these bodies. Detach
		# immediately so the low stump is walkable as soon as the cut lands.
		for child in get_children():
			if child is StaticBody2D:
				remove_child(child)
				child.queue_free()
		_cap(self, _crown)
		_cap(reflection, _mirror)
	set_process(true)
	queue_redraw()


static func _separate(base: Sprite2D) -> Sprite2D:
	var wood := base.texture
	var size := wood.get_size()
	var top := Sprite2D.new()
	top.texture = wood
	top.region_enabled = true
	top.region_rect = Rect2(0, 0, size.x, size.y - CUT)
	top.position.y = -CUT
	top.offset.y = -(size.y - CUT) / 2.0
	top.flip_h = base.flip_h
	top.material = base.material
	base.add_child(top)
	var roots := AtlasTexture.new()
	roots.atlas = wood
	roots.region = Rect2(0, size.y - CUT, size.x, CUT)
	base.texture = roots
	base.offset.y = -CUT / 2.0
	return top


static func _cap(base: Sprite2D, crown: Sprite2D) -> void:
	if not _cut_surface:
		var palette := {x=Color("152326"), k=Color("39292a"), g=Color("6a4532"),
			b=Color("a05c31"), a=Color("d78c43"), h=Color("f2b960"), f=Color("ffe298")}
		var pixels := Image.create(20, GRAIN.size(), false, Image.FORMAT_RGBA8)
		for y in GRAIN.size():
			for x in GRAIN[y].length():
				var key: String = GRAIN[y][x]
				if key != ".":
					pixels.set_pixel(x, y, palette[key])
		_cut_surface = ImageTexture.create_from_image(pixels)
	var cap := Sprite2D.new()
	cap.texture = _cut_surface
	cap.position.y = -CUT
	cap.flip_h = base.flip_h
	cap.material = base.material
	base.add_child(cap)
	base.move_child(cap, crown.get_index())


func _process(delta: float) -> void:
	_age += delta
	queue_redraw()
	if not _crown:
		if _age >= IMPACT + 0.56:
			set_process(false)
		return
	# A quick kick into the cut, followed by a damped rebound in the boughs.
	var angle := 0.055 * sin(33.0 * _age) * exp(-8.5 * _age)
	if _falling:
		var t := minf(_age / IMPACT, 1.0)
		var drop := t * t
		angle += 1.28 * drop - 0.06 * sin(PI * clampf((_age - IMPACT) / 0.14, 0, 1))
		_crown.scale.x = 1.0 - 0.44 * drop
		crown_shadow.position.x = position.x + lerpf(7, _side * 63, sin(angle))
		var opacity := 1.0 - smoothstep(IMPACT, IMPACT + 0.16, _age)
		crown_shadow.modulate.a = opacity
		_crown.modulate.a = opacity
		_mirror.modulate.a = opacity
		if opacity <= 0.0:
			_remove_crown()
			return
	elif _age >= 0.54:
		angle = 0.0
		set_process(false)
	_crown.rotation = _side * angle
	_mirror.transform = _crown.transform


func _draw() -> void:
	if _cuts == 0:
		return
	var cut := Vector2(-_side * 8, -CUT + 1)
	if not _falling:
		var length := mini(2 + _cuts * 2, 9)
		draw_rect(Rect2(cut, Vector2(_side * length, 2)).abs(), CHIPS[1])
		draw_rect(Rect2(cut + Vector2.UP, Vector2(_side * (length - 1), 1)).abs(), Color("432622"))
	if _age < 0.38:
		for i in 10:
			var velocity := Vector2(-_side * (18 + i * 23 % 58), -28 - i * 37 % 64)
			var p := cut + velocity * _age + Vector2.DOWN * 270 * _age * _age
			if p.y < 0:
				draw_rect(Rect2(p.round(), Vector2(1 + i % 3, 1 + i % 2)), CHIPS[i % 4])
	var t := _age - IMPACT if _falling else _age
	if t < 0 or t >= 0.54:
		return
	for i in (18 if _falling else 5):
		var p := Vector2((i * 29 % 75) - 37, -33 - i * 13 % 20)
		if _falling:
			p.x += _side * 68
			p.y += 18
		p.x += 6 * sin(t * 13 + i) + (i % 5 - 2) * 24 * t
		p.y += (t * 260 - (60 if _falling else 0)) * t
		if p.y < 0:
			var region: Rect2 = LEAF_SPRITES[i % LEAF_SPRITES.size()]
			var size := Vector2(region.size.x, 1 + roundi(absf(sin(i + 16 * t)) * 4))
			draw_texture_rect_region(LEAVES, Rect2(p.round(), size), region)
