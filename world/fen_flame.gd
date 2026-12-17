extends Sprite2D
## The foot of the monument is the sort origin. Stack native-size flames across
## the broad bowl, all sharing the same animation as a campfire.
const Fire := preload("res://world/campfire.gd")
const LIGHT_CENTER := Vector2(0, -32)
const LIGHT_RADIUS := Vector2i(152, 118)
const BOWL := Vector2(0, -65)

var lit := false:
	set(value):
		lit = value
		frame = int(value)
		_pool.enabled = value
		_coals.visible = value
		set_process(value)

var _pool := PointLight2D.new()
var _coals := Node2D.new()
var _flames: ImageTexture
var _soft: GradientTexture2D
var _age := 0.0


func _init() -> void:
	texture = preload("res://art/props/fen_beacon.png")
	hframes = 2
	offset = Vector2(0, -40)
	_pool.texture = Fire._radial(2 * LIGHT_RADIUS.x, 2 * LIGHT_RADIUS.y, 0.50,
		[Color("ffbf69"), Color("c95f22"), Color.BLACK])
	_pool.position = LIGHT_CENTER
	_pool.height = 80.0
	add_child(_pool)
	_coals.material = CanvasItemMaterial.new()
	_coals.material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_coals.position = BOWL
	_coals.draw.connect(_paint)
	add_child(_coals)
	lit = false


func _process(delta: float) -> void:
	var tick := floori(_age * 2 * Fire.FPS)
	_age += delta
	if tick == floori(_age * 2 * Fire.FPS):
		return
	_pool.energy = 0.94 + 0.085 * sin(8 * _age) + 0.05 * sin(19 * _age)
	_coals.queue_redraw()


func _paint() -> void:
	if not _flames:
		_flames = Fire._flame_sheet()
		_soft = Fire._radial(64, 64, 0.36, [Color.WHITE, Color("ffffff9d"), Color("ffffff00")])
	_coals.draw_texture_rect(_soft, Rect2(-40, -49, 80, 76), false, Color("ff690a52"))
	_coals.draw_texture_rect(_soft, Rect2(-16, 2, 32, 30), false, Color("ffb72c47"))
	var step := floori(_age * Fire.FPS)
	for side in [-1, 1, 0]:
		var index: int = (step + 7 * side + Fire.FRAMES) % Fire.FRAMES
		var source := Rect2(20 * index, 0, 20, 22)
		var dest := Rect2(-10 + 7 * side, -22 - 2 * int(side == 0), 20, 22)
		if side == 0:
			_coals.draw_texture_rect_region(_flames, Rect2(dest.position - Vector2(0, 7), dest.size), source)
		_coals.draw_texture_rect_region(_flames, dest, source)
	for i in 10:
		var t := fposmod(_age * (0.56 + i * 0.04) + i * 0.31, 1.0)
		var x := (i % 5 - 2) * 7 - 15 * t * t + 3 * sin(10 * t + i)
		var point := Vector2(x, -6 - (27 + (i * 7) % 21) * t).round()
		var color := Color("fff8ac").lerp(Color("ff521000"), t * t)
		_coals.draw_rect(Rect2(point, Vector2(1, 1 + (i % 2))), color)
