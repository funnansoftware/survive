## godot --headless --path . --script tools/art/homestead.gd
## The three house layers register on the centre of the 128 x 80 floor.
## Front and roof can be hidden independently to reveal the inside.
extends SceneTree

const OUT := "res://art/homestead/"
const SIZE := 160
const INK := Color("191b26")
const SHADOW := Color("10132366")
const SHADE := Color("19162740")
const WOOD := [
	INK, Color("302029"), Color("462b2b"), Color("5a3930"), Color("744a34"),
	Color("90613d"), Color("ad7a49"), Color("cc9759"), Color("ebbd76"),
]
const STONE := [
	INK, Color("272732"), Color("383943"), Color("52525a"), Color("68696a"),
	Color("828179"), Color("9c9d8c"), Color("bdb499"), Color("daccaa"),
]
const TILE := [
	INK, Color("3a2129"), Color("552b2e"), Color("723233"), Color("8e4135"),
	Color("a75136"), Color("bb613d"), Color("d6804b"), Color("efa764"),
]
const LEAF := [
	Color("14262a"), Color("213731"), Color("355238"), Color("4f6e40"),
	Color("73863e"), Color("9da544"), Color("c7c561"),
]
const GOLD := [
	Color("391e22"), Color("773521"), Color("ad591d"), Color("e38a26"),
	Color("ffc949"), Color("ffe780"), Color("fff8c0"),
]
const TEAL := [
	INK, Color("1b333c"), Color("224447"), Color("2e5b57"), Color("3d7970"),
	Color("60a391"), Color("83c3a3"), Color("b2dbad"), Color("daf0c5"),
]

var rng := RandomNumberGenerator.new()
var canvas: Image


func _initialize() -> void:
	var error := DirAccess.make_dir_recursive_absolute(OUT)
	if error == OK:
		for spec in [["base", 4, _base], ["front", 2, _front], ["roof", 1, _roof],
				["bed", 1, _bed], ["chest", 1, _chest]]:
			var size := Vector2i(32, 40) if spec[0] in ["bed", "chest"] else Vector2i(SIZE, SIZE)
			var sheet := Image.create(size.x * spec[1], size.y, false, Image.FORMAT_RGBA8)
			for stage in spec[1]:
				canvas = Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
				rng.seed = 4465
				spec[2].call(stage)
				sheet.blit_rect(canvas, Rect2i(Vector2i.ZERO, size), Vector2i(stage * size.x, 0))
			error = sheet.save_png(OUT + spec[0] + ".png")
			if error != OK:
				break
	if error != OK:
		push_error("Could not save homestead art: " + error_string(error))
	quit(int(error != OK))


func _rand(a: int, b: int) -> int:
	return rng.randi_range(a, b)


func _box(x: int, y: int, w: int, h: int, color: Color) -> void:
	canvas.fill_rect(Rect2i(x, y, w, h), color)


func _dot(x: int, y: int, color: Color) -> void:
	canvas.set_pixel(x, y, color)


func _line(x: int, y: int, x2: int, y2: int, color: Color) -> void:
	var n := maxi(absi(x2 - x), absi(y2 - y))
	for i in n + 1:
		var t := float(i) / maxi(1, n)
		_dot(roundi(lerpf(x, x2, t)), roundi(lerpf(y, y2, t)), color)


func _tint(x: int, y: int, w: int, h: int, color: Color) -> void:
	for j in range(y, y + h):
		for i in range(x, x + w):
			_dot(i, j, canvas.get_pixel(i, j).blend(color))


func _oval(x: int, y: int, rx: int, ry: int, color: Color) -> void:
	for j in range(-ry, ry + 1):
		var width := roundi(rx * sqrt(1.0 - pow(float(j) / (ry + 0.25), 2)))
		_box(x - width, y + j, width * 2 + 1, 1, color)


func _moss(x: int, y: int, width: int, hang := 0) -> void:
	for i in width:
		var px := x + _rand(0, width - 1)
		var py := y + _rand(-1, 1)
		if hang > 0 and i % 4 == 0:
			var reach := _rand(2, hang)
			_box(px, py, 2, reach + 2, LEAF[0])
			_box(px, py, 1, reach, LEAF[2])
			for k in range(2, reach, 3):
				_box(px - 1, py + k, 3, 2, LEAF[0])
				_box(px - 1, py + k, 2, 1, LEAF[_rand(2, 4)])
		var tone := _rand(2, 4)
		_box(px - 1, py + 1, 4, 3, LEAF[0])
		_box(px, py, 2, 3, LEAF[tone - 1])
		_box(px - 1, py, 3, 2, LEAF[tone])
		_box(px - 1, py, 2, 1, LEAF[tone + 1])


func _flowers(x: int, y: int, width: int, color: Color) -> void:
	_moss(x, y, width, 4)
	for i in range(x, x + width, 4):
		var top := y - _rand(2, 6)
		_box(i, top, 1, y - top + 1, LEAF[2])
		_box(i - 1, top - 1, 3, 3, TILE[2])
		_box(i - 1, top, 3, 1, color)
		_box(i, top - 1, 1, 3, color)
		_dot(i, top, GOLD[5])


func _stone(x: int, y: int, w: int, h: int, tone: int) -> void:
	_box(x, y + 1, w, h - 1, STONE[1])
	_box(x + 1, y, w - 2, h - 2, STONE[tone])
	_box(x + 1, y + h - 2, w - 2, 1, STONE[tone - 1])
	_box(x + 1, y, w - 3, 1, STONE[tone + 2])
	_dot(x + 1, y + 1, STONE[tone + 1])
	for i in w / 3:
		_dot(x + _rand(2, w - 2), y + _rand(1, h - 2), STONE[tone + _rand(-1, 1)])


func _post(x: int, y: int, h: int) -> void:
	_box(x - 4, y, 8, h, INK)
	for i in 6:
		var tones := [6, 4, 5, 4, 3, 2]
		_box(x - 3 + i, y + 1, 1, h - 2, WOOD[tones[i]])
	for i in 5:
		_box(x + _rand(-2, 2), y + _rand(2, h - 6), 1, _rand(2, 5), WOOD[3])
	_box(x - 3, y, 6, 3, WOOD[7])
	_box(x - 2, y + 1, 4, 2, WOOD[4])
	_box(x - 4, y + h - 5, 8, 4, STONE[1])
	_box(x - 3, y + h - 4, 6, 2, STONE[3])
	_dot(x - 2, y + h - 4, STONE[6])


func _beam(x: int, y: int, w: int, h := 6) -> void:
	_box(x, y, w, h, WOOD[1])
	_box(x + 1, y + 1, w - 2, h - 3, WOOD[4])
	_box(x + 1, y + 1, w - 3, 1, WOOD[6])
	for i in w / 5:
		_box(x + _rand(1, w - 6), y + _rand(2, h - 2), _rand(1, 5), 1, WOOD[_rand(2, 5)])
	for pin in [x + 3, x + w - 4]:
		_box(pin, y + 2, 2, 2, INK)
		_dot(pin, y + 2, STONE[6])


func _window(x: int, y: int) -> void:
	_box(x - 11, y - 2, 22, 22, WOOD[1])
	_box(x - 10, y - 1, 20, 19, WOOD[5])
	_box(x - 9, y, 18, 18, WOOD[2])
	for i in 2:
		for j in 2:
			var px := x - 8 + i * 9
			var py := y + 1 + j * 9
			for row in 7:
				_box(px, py + row, 7, 1, GOLD[2 + j + mini(2, row / 2)])
			_box(px + 1, py + 2, 1, 4, GOLD[5 + j])
			_box(px + 2, py + 4, 2, 2, GOLD[5 + j])
			_box(px, py, 1, 7, GOLD[2])
	_beam(x - 13, y + 17, 26, 5)
	_box(x - 9, y + 17, 17, 1, GOLD[3])


func _ground() -> void:
	_box(13, 41, 135, 81, SHADOW)
	for i in 52:
		_box(_rand(12, 118), _rand(120, 125), _rand(4, 31), 1, SHADE)
	for x in [16, 106, 132]:
		_moss(x, 119, 11)
	for x in [12, 19, 42, 103, 122, 140]:
		for i in 7:
			var px: int = x + _rand(-2, 4)
			var py := _rand(120, 124)
			_line(px, py, px + _rand(-3, 3), py - _rand(2, 8), LEAF[_rand(1, 4)])


func _ruins() -> void:
	# Negative space through the fallen joists shows the field underneath.
	for y in range(41, 116, 7):
		for i in 2:
			var x := _rand(22, 111)
			_beam(x, y, _rand(7, 31))
	for x in range(17, 138, 11):
		var rows := _rand(1, 3) + (2 if x < 52 else 0)
		for j in rows:
			_stone(x, 43 - j * 5, 11, 6, _rand(2, 4))
		_moss(x, 48 - rows * 5, 9, 6)
	for x in [16, 135]:
		for y in range(40, 117, 8):
			if _rand(0, 5) == 1:
				continue
			_stone(x, y, 9, 9, _rand(3, 5))
			if _rand(0, 3) == 0:
				_moss(x, y, 8, 5)
	for x in [21, 57, 139]:
		var height := _rand(19, 33)
		_post(x, 48 - height, height)
		for i in 4:
			_box(x - 3 + i * 2, 48 - height - _rand(1, 6), 1, 7, WOOD[_rand(2, 5)])
	for i in 102:
		var x := _rand(24, 130)
		var y := _rand(50, 108)
		_stone(x, y, _rand(4, 9), _rand(4, 7), _rand(2, 4))
	for beam in [[23, 48, 62, 97], [28, 59, 72, 58], [111, 43, 65, 96],
			[119, 79, 44, 67], [86, 102, 124, 72], [25, 85, 73, 100]]:
		for i in 7:
			_line(beam[0], beam[1] + i, beam[2], beam[3] + i, WOOD[[1, 6, 4, 3, 4, 2, 1][i]])
	for p in [[20, 39], [31, 56], [53, 42], [50, 91], [38, 83],
			[79, 74], [107, 46], [96, 93], [129, 68], [113, 103]]:
		_moss(p[0], p[1], 13, 8)
	for x in range(16, 136, 11):
		if x < 60 or x >= 95:
			_stone(x, 114, 11, 7, _rand(3, 5))
			if _rand(0, 1):
				_stone(x + 2, 109, 9, 6, _rand(2, 4))
	_post(22, 101, 17)
	_post(138, 96, 23)
	_flowers(23, 116, 19, Color("e19a47"))
	_moss(123, 113, 16, 6)


func _floorboards() -> void:
	_box(16, 40, 128, 80, WOOD[1])
	for y in range(41, 113, 6):
		var x := 21
		while x < 138:
			var w := mini(139 - x, _rand(20, 46))
			if 139 - x - w < 11:
				w = 139 - x
			var tone := _rand(4, 5)
			_box(x, y, w - 1, 5, WOOD[tone])
			_box(x, y, w - 2, 1, WOOD[tone + 1])
			_box(x, y + 4, w - 1, 1, WOOD[tone - 1])
			for grain in w / 4:
				_box(x + _rand(1, w - 8), y + _rand(1, 3), _rand(1, 7), 1, WOOD[tone + _rand(-1, 1)])
			for nail in [x + 1, x + w - 3]:
				_dot(nail, y + 2, WOOD[2])
			x += w
	for x in range(16, 144, 8):
		_stone(x, 39, 8, 7, _rand(3, 5))
		_stone(x, 113, 8, 7, _rand(3, 5))
	for x in [16, 137]:
		for y in range(40, 113, 10):
			_stone(x, y, 7, 10, _rand(3, 5))


func _interior() -> void:
	# Sunlight is clipped to the floor and darkens under the beam ends.
	_tint(21, 46, 118, 67, SHADE)
	for y in range(46, 76):
		for window in [48, 110]:
			var x: int = window - 9 + (y - 46) / 3
			if y in [59, 60]:
				continue
			for j in [0, 10]:
				_tint(x + j, y, 8, 1, Color("ffbd5233"))
	_box(16, 8, 128, 38, WOOD[1])
	for y in range(9, 42, 5):
		_box(17, y, 126, 4, WOOD[3])
		_box(17, y, 126, 1, WOOD[4])
		for i in 12:
			_box(_rand(18, 128), y + _rand(1, 3), _rand(2, 11), 1, WOOD[_rand(2, 4)])
	for x in [20, 64, 96, 140]:
		_post(x, 8, 39)
	_beam(16, 6, 128)
	_beam(16, 40, 128)
	for x in [48, 111]:
		_window(x, 16)
	# Shelf with earthenware and herbs.
	_beam(68, 29, 24, 5)
	for x in [71, 78, 85]:
		var palette: Array = TEAL if x == 78 else TILE
		_oval(x, 26, 3, 3, INK)
		_oval(x, 26, 2, 2, palette[4])
		_box(x - 2, 21, 5, 2, palette[2])
		_box(x - 1, 22, 3, 2, palette[5])
		_dot(x - 1, 25, palette[7])
	_moss(70, 20, 5, 4)
	# Mallet and saw hanging from hooks.
	_box(27, 20, 2, 14, WOOD[6])
	_box(24, 19, 8, 5, WOOD[1])
	_box(25, 20, 6, 3, WOOD[5])
	_box(128, 18, 5, 6, WOOD[6])
	_box(129, 19, 3, 3, WOOD[2])
	for i in 12:
		_box(128, 24 + i, 3 + i % 2, 1, STONE[5])
	for x in [16, 137]:
		_box(x, 11, 7, 105, WOOD[1])
		_box(x + 1, 11, 5, 102, WOOD[4])
		_box(x + 1, 11, 1, 102, WOOD[6])
		for y in [12, 38, 64, 90, 109]:
			_beam(x - 1, y, 9)
	for x in [22, 133]:
		_tint(x, 46, 5, 67, SHADE)


func _runner() -> void:
	# Keep the walking lane between the two furniture sockets unobstructed.
	_box(65, 80, 30, 29, WOOD[1])
	for x in range(66, 95, 2):
		_box(x, 78, 1, 2, WOOD[7])
		_box(x, 108, 1, 2, WOOD[7])
	for i in 4:
		_box(66 + i, 80 + i, 28 - 2 * i, 28 - 2 * i, [TEAL[2], WOOD[7], TEAL[2], TEAL[3]][i])
	for j in range(-9, 10):
		var dx := 9 - absi(j)
		for x in [79 - dx, 80 + dx]:
			_dot(x, 94 + j, WOOD[7])
		if dx > 3:
			_box(83 - dx, 94 + j, 2 * dx - 6, 1, TEAL[5] if j != 0 else WOOD[7])
	for x in [70, 88]:
		for y in [84, 102]:
			_box(x, y, 2, 2, TEAL[5])


func _base(stage: int) -> void:
	_ground()
	if stage == 0:
		_ruins()
		return
	_floorboards()
	if stage >= 2:
		_interior()
	if stage == 3:
		_runner()
		_beam(63, 112, 34, 7)
		_beam(61, 118, 38)
		for x in [62, 97]:
			_post(x, 109, 10)


func _door() -> void:
	_box(62, 76, 36, 39, WOOD[1])
	_box(65, 79, 30, 35, WOOD[5])
	for x in range(65, 95, 5):
		_box(x, 79, 1, 35, WOOD[6])
		_box(x + 4, 79, 1, 35, WOOD[3])
		for i in 5:
			_box(x + _rand(1, 3), _rand(81, 106), 1, _rand(2, 7), WOOD[_rand(4, 6)])
	for y in [84, 107]:
		_box(64, y, 13, 4, STONE[1])
		_box(65, y + 1, 11, 1, STONE[4])
		_box(63, y - 1, 3, 6, INK)
		_box(64, y, 1, 3, STONE[5])
		for x in [68, 74]:
			_dot(x, y + 1, STONE[7])
	_oval(89, 99, 3, 4, WOOD[1])
	_oval(89, 99, 2, 3, GOLD[3])
	_oval(89, 100, 1, 2, WOOD[2])
	_box(88, 97, 2, 2, GOLD[5])
	for i in range(-5, 6):
		var width := 5 - absi(i)
		_box(80 - width, 90 + i, width * 2 + 1, 1, WOOD[1])
		if width > 1:
			_box(82 - width, 90 + i, width * 2 - 3, 1, GOLD[4 if i <= 0 else 5])
	_beam(59, 74, 42, 6)


func _front(stage: int) -> void:
	for offset in [16, 96]:
		_box(offset, 76, 48, 42, WOOD[1])
		for y in range(80, 109, 4):
			_box(offset + 1, y, 46, 3, WOOD[4])
			_box(offset + 1, y, 46, 1, WOOD[5])
			for i in 7:
				_box(offset + _rand(2, 39), y + _rand(0, 2), _rand(2, 6), 1, WOOD[_rand(3, 5)])
		for x in range(offset, offset + 48, 8):
			_stone(x, 109, 8, 6, _rand(3, 5))
			_stone(x, 114, 8, 6, _rand(2, 4))
		for x in [offset + 4, offset + 44]:
			_post(x, 75, 43)
		_beam(offset, 74, 48)
		var center: int = offset + 24
		for x in [center - 17, center + 11]:
			_box(x, 85, 6, 18, TEAL[1])
			for y in range(86, 102, 3):
				_box(x + 1, y, 4, 2, TEAL[4])
				_box(x + 1, y, 4, 1, TEAL[5])
		_window(center, 85)
		_tint(offset, 79, 48, 5, SHADE)
		_box(center - 10, 105, 20, 7, WOOD[1])
		_box(center - 9, 106, 18, 4, WOOD[5])
		_flowers(center - 10, 104, 21, Color("fa9873") if offset == 16 else Color("f6d28e"))
	if stage == 1:
		_door()
	# Porch light and climbing ivy.
	_box(56, 82, 4, 9, INK)
	_box(53, 90, 10, 11, INK)
	_box(54, 91, 8, 9, GOLD[2])
	_box(55, 92, 6, 7, GOLD[4])
	_box(56, 93, 4, 5, GOLD[6])
	_box(57, 92, 1, 7, GOLD[2])
	_box(55, 88, 6, 2, WOOD[5])
	_moss(17, 78, 12, 12)
	_moss(132, 77, 11, 18)
	_moss(138, 90, 5, 10)
	_moss(45, 115, 9, 6)
	_flowers(10, 116, 16, Color("efe5c4"))
	_flowers(133, 117, 14, Color("ed7556"))


func _shingle(x: int, y: int, w: int, tone: int) -> void:
	_box(x, y, w, 8, TILE[2])
	_box(x + 1, y + 8, w - 2, 1, TILE[1])
	_box(x + 1, y, w - 1, 6, TILE[tone])
	_box(x + 2, y + 6, w - 3, 1, TILE[tone + 1])
	_box(x + 1, y + 2, 1, 4, TILE[tone + 1])
	_box(x + w - 2, y, 1, 6, TILE[tone - 1])
	_box(x + _rand(2, w - 4), y + 2, 1, _rand(1, 4), TILE[tone - 1])
	_box(x + 2, y + 5, 2, 1, TILE[tone + 1])
	if _rand(0, 4) == 0:
		_box(x + w - 4, y + 6, 2, 1, TILE[tone - 1])


func _gable() -> void:
	# The centre cross-gable casts a broad triangular shadow on the main pitch.
	for j in 39:
		var w := roundi(float(j) * 0.94)
		_tint(80 - w, 39 + j, (w + 1) * 2 + 7, 1, SHADOW)
		_box(80 - w, 39 + j, w * 2, 1, WOOD[1])
		if w > 4:
			_box(84 - w, 39 + j, w * 2 - 8, 1, WOOD[4 if j % 5 != 0 else 3])
	_beam(51, 73, 58, 6)
	for side in [-1, 1]:
		var center := 79 if side == -1 else 80
		for j in 40:
			var x: int = center + j * side
			var y: int = 38 + j
			_box(x, y - 4, 1, 12, WOOD[1])
			_box(x, y + 2, 1, 4, WOOD[5])
			_dot(x, y + 2, WOOD[7])
			_box(x, y - 5, 1, 6, TILE[5 if side == -1 else 3])
			_box(x, y - 5, 1, 2, TILE[7 if side == -1 else 5])
			if j % 6 == 0:
				_box(x, y - 5, 1, 6, TILE[2])
			if j > 18:
				_dot(x, y + 4, WOOD[3])
	# Amber rose window, divided into four panes.
	for i in range(12, 0, -1):
		var colors := [GOLD[6], GOLD[6], GOLD[5], GOLD[5], GOLD[5], GOLD[4], GOLD[3],
			WOOD[1], WOOD[7], WOOD[5], WOOD[3], INK]
		_oval(80, 61, i, i, colors[i - 1])
	_box(79, 54, 2, 15, WOOD[2])
	_box(73, 60, 15, 2, WOOD[2])
	_box(77, 42, 6, 5, WOOD[1])
	_box(78, 43, 4, 3, WOOD[6])
	_moss(99, 67, 6, 7)
	_moss(48, 73, 9, 7)


func _chimney() -> void:
	for y in range(28, 49):
		_tint(110 + (y - 28) / 2, y, 24 - (y - 28) / 2, 1, SHADOW)
	_box(107, 6, 19, 36, STONE[1])
	for y in range(10, 39, 5):
		var split := _rand(6, 12)
		_stone(108, y, split, 6, _rand(4, 5))
		_stone(108 + split, y, 17 - split, 6, _rand(3, 4))
	_tint(120, 9, 6, 31, SHADOW)
	_box(104, 1, 25, 9, INK)
	_stone(105, 2, 23, 7, 5)
	_box(108, 2, 17, 3, STONE[1])
	_box(109, 3, 15, 1, INK)
	_moss(106, 7, 7, 9)
	_moss(107, 37, 17, 6)


func _roof(_stage: int) -> void:
	_box(10, 70, 140, 12, SHADOW)
	_beam(9, 71, 142, 8)
	for x in range(13, 149, 11):
		_box(x, 75, 5, 7, INK)
		_box(x + 1, 75, 3, 5, WOOD[3])
		_box(x + 1, 78, 3, 1, WOOD[5])
	_box(15, 6, 130, 68, INK)
	for row in range(10, -1, -1):
		var x := 15 - row / 2
		var y := 8 + row * 6
		var end := 160 - x
		while x < end:
			var w := _rand(8, 13)
			if x + w > end - 6:
				w = end - x
			var tone := _rand(4, 6) - int(row < 2 or row == 10) - int(x > 109)
			_shingle(x, y + _rand(0, 1), w, tone)
			x += w
	for side in [-1, 1]:
		for j in 73:
			var x: int = 80 + side * (64 + j / 9)
			_box(x - 3, j + 5, 7, 1, WOOD[1])
			_box(x - 2, j + 5, 4, 1, WOOD[5 if side == -1 else 3])
			_dot(x - 2, j + 5, WOOD[7 if side == -1 else 5])
	_box(13, 4, 134, 3, INK)
	for x in range(14, 146, 12):
		_shingle(x, 5, 12, 4)
		_box(x + 1, 5, 11, 2, TILE[6])
		_box(x + 2, 5, 6, 1, TILE[8])
		_box(x + 2, 7, 2, 3, TILE[6])
	for p in [[22, 10, 16], [38, 14, 9], [50, 28, 13], [26, 43, 8],
			[15, 67, 23], [108, 61, 8], [119, 56, 14], [139, 33, 7], [89, 18, 8]]:
		_moss(p[0], p[1], p[2], 5)
	_chimney()
	_gable()
	_moss(11, 73, 14, 18)
	_moss(11, 78, 9, 16)
	_moss(135, 75, 11, 13)


func _chest(_stage: int) -> void:
	_oval(16, 27, 15, 4, SHADOW)
	_box(2, 10, 28, 18, INK)
	for y in [17, 21, 25]:
		_box(3, y, 26, 3, WOOD[5])
		_box(3, y, 26, 1, WOOD[6])
		_box(_rand(10, 17), y + 1, 4, 1, WOOD[4])
	for i in 10:
		var size := 11 + mini(3, i)
		_box(16 - size, 6 + i, size * 2, 1, INK)
		_box(17 - size, 6 + i, size * 2 - 2, 1, WOOD[[1, 6, 7, 8, 7, 6, 5, 4, 5, 3][i]])
	for x in [5, 23]:
		_box(x, 7, 4, 21, INK)
		for y in [8, 17]:
			_box(x + 1, y, 2, 9, STONE[3])
			_box(x + 1, y, 1, 8, STONE[5])
			_box(x + 1, y + 2, 2, 2, STONE[2])
			_dot(x + 1, y + 2, STONE[7])
	_box(2, 15, 28, 3, WOOD[1])
	_box(3, 15, 26, 1, GOLD[3])
	_box(12, 14, 8, 9, INK)
	_box(13, 15, 6, 7, GOLD[3])
	_box(13, 15, 6, 1, GOLD[5])
	_box(13, 16, 5, 5, GOLD[4])
	_box(15, 17, 2, 3, INK)
	_box(14, 17, 4, 2, INK)


func _bed(_stage: int) -> void:
	_box(1, 9, 30, 28, SHADOW)
	_box(2, 3, 28, 32, INK)
	_beam(2, 2, 28, 8)
	for x in [5, 26]:
		_post(x, 1, 12)
	_box(4, 9, 24, 21, WOOD[6])
	_box(6, 9, 20, 7, WOOD[8])
	_box(7, 8, 18, 7, Color("ece0b8"))
	_box(7, 8, 15, 2, Color("fff6cd"))
	_box(23, 11, 2, 4, Color("ccb891"))
	_box(7, 14, 4, 1, Color("ccb891"))
	_box(20, 10, 4, 1, Color("fff6cd"))
	_box(22, 10, 1, 3, Color("fff6cd"))
	_box(7, 9, 2, 2, Color("ccb891"))
	_box(3, 16, 26, 15, TEAL[2])
	_box(4, 16, 23, 13, TEAL[4])
	_box(5, 16, 20, 12, TEAL[5])
	_box(4, 16, 23, 3, TEAL[7])
	_box(4, 19, 23, 1, TEAL[3])
	for x in [8, 15, 22]:
		for y in range(-3, 4):
			var half := 3 - absi(y)
			_box(x - half, 24 + y, half * 2 + 1, 1, TEAL[2])
			if half > 0:
				_box(x - half + 1, 24 + y, half * 2 - 1, 1, WOOD[8])
		_dot(x, 24, TILE[5])
	_beam(3, 29, 26, 6)
	for x in [2, 25]:
		_box(x, 28, 5, 8, INK)
		_box(x + 1, 29, 3, 6, WOOD[4])
		_box(x + 1, 29, 3, 2, WOOD[7])
