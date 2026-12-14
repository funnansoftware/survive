## Bake transparent brambles at the native pixel size of each HUD panel.
## The same paths are painted in each palette. Run with Godot's --script flag.
extends SceneTree

const OUT := "res://art/ui/vines.png"
const ROW := Vector2i(384, 264)
# Outline, bark, polished thorn, leaf and fruit colors.
const DYES := [
	["111b19", "4b3226", "8b582f", "d29a4e", "ffdf8b", "1a4127", "3c7737", "80af42", "d2df65", "822337", "ec4145", "ffab82"],
	["161326", "352537", "70507b", "b78ac3", "f9d4ff", "273053", "48549a", "8883d2", "d8bcff", "692560", "d455aa", "ffe0ec"],
	["240f1e", "522231", "a73f31", "e97837", "ffdc7b", "662433", "a93833", "e56e33", "ffba51", "94253a", "f03739", "ffbc76"],
	["291a21", "56372b", "895239", "bd8552", "ffe89b", "273324", "4b6232", "87953f", "d3ca65", "741e32", "c93a32", "ff9676"],
	["191b1c", "463129", "815439", "c48c54", "ffdb91", "263827", "586938", "899641", "c6d36d", "6d2131", "ce3b38", "ffa772"],
]
const LEAF := [
	"        8",
	"    77887",
	"  6777876",
	" 6776876 ",
	" 6677566 ",
	" 677556  ",
	" 7855    ",
	"75       ",
]
const BUD := ["   78", "  787", " 7776", " 765 ", "75   "]
const BERRY := [" ab ", "abb9", "9a99", " 99 "]
# The hooked tip leans back against the growth of the stem.
const SPINE := ["4     ", " 4    ", " 43   ", " 431  ", " 3421 ", " 23321"]
const PRICKLE := ["4   ", " 3  ", " 32 ", " 231"]

var sheet := Image.create(ROW.x, ROW.y * DYES.size(), false, Image.FORMAT_RGBA8)
var dye: Array
var origin: Vector2i


func _initialize() -> void:
	for i in DYES.size():
		dye = DYES[i].map(func(hex): return Color(hex))
		var top := Vector2i(0, i * ROW.y)
		origin = top + Vector2i(14, 14)
		_pack()
		origin = top + Vector2i(252, 8)
		_badge(110, 39)
		origin = top + Vector2i(252, 64)
		_badge(89, 34)
		origin = top + Vector2i(252, 116)
		_bag()
		origin = top + Vector2i(300, 116)
		_notice()
	var error := sheet.save_png(OUT)
	if error != OK:
		push_error(error_string(error))
	quit(int(error != OK))


func _dot(point: Vector2i, index: int) -> void:
	sheet.set_pixelv(origin + point, dye[index])


func _outline(point: Vector2i) -> void:
	for direction in [Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT]:
		_dot(point + direction, 0)


func _stamp(rows: Array, x: int, y: int, dx := 1, dy := -1, turn := false) -> void:
	var pixels := {}
	for j in rows.size():
		for i in rows[j].length():
			var c: String = rows[j][i]
			if c == " ":
				continue
			var u: int = i * dx
			var v := (rows.size() - 1 - j) * dy
			var p := Vector2i(x, y) + (Vector2i(v, u) if turn else Vector2i(u, v))
			pixels[p] = c.hex_to_int()
			_outline(p)
	for point in pixels:
		_dot(point, pixels[point])


func _stem(coords: Array, fine := false) -> void:
	# Rasterize one winding line, then add bark and a broken sunlit ridge.
	var points: Array[Vector2i] = []
	for i in range(2, coords.size(), 2):
		var a := Vector2(coords[i-2], coords[i-1])
		var b := Vector2(coords[i], coords[i+1])
		var steps := int(maxf(absf(b.x - a.x), absf(b.y - a.y)))
		for step in steps:
			points.append(Vector2i(a.lerp(b, float(step) / steps).round()))
	for p in points:
		_outline(p)
		if not fine:
			_outline(p + Vector2i.ONE)
	for p in points:
		if not fine:
			_dot(p + Vector2i.ONE, 1)
			_dot(p + Vector2i.RIGHT, 2)
			_dot(p + Vector2i.DOWN, 2)
	for i in points.size():
		_dot(points[i], (2 if fine else 3) - int(i % 17 in [3, 4, 5, 11]))


func _pack() -> void:
	# Two long canes climb from opposite corners. Thin runners twist across
	# the rim and wind back into curls where the thicker stems end.
	_stem([109,-2, 104,-5, 98,-4, 93,0, 78,2, 63,-4, 54,-4, 43,0, 28,2, 10,-4,
		0,-3, -4,1, -5,8, 0,21, 2,35, -4,54, -4,66, 0,82, 0,91, -3,98])
	_stem([99,236, 112,233, 122,233, 139,238, 153,238, 175,232, 187,233, 200,238,
		211,238, 217,234, 218,226, 213,210, 213,200, 218,184, 219,170, 214,153, 214,142, 218,130])
	_stem([4,121, -2,136, -4,148, -1,162, 2,171, 2,183, -4,204, -4,221,
		1,231, 11,236, 23,237, 43,233, 56,233, 78,238, 89,237])
	_stem([136,-1, 148,2, 162,1, 178,-4, 188,-4, 202,1, 210,1, 216,6,
		218,15, 213,36, 213,49, 218,65, 218,81, 213,102, 214,111])
	_stem([-3,51, -7,40, -7,30, -3,21, 2,15, 3,8, 8,3, 19,-1, 26,-5, 34,-6,
		40,-4, 51,2, 61,3, 67,0, 69,-5, 66,-8, 62,-8, 61,-5], true)
	_stem([-3,87, -5,97, -2,107, 2,112, 3,121, 0,128, -6,131, -9,128, -9,124, -6,122, -4,124], true)
	_stem([-3,190, -6,179, -6,167, -1,156, 3,151, 4,145, 2,141], true)
	_stem([-4,216, 3,221, 7,230, 19,239, 30,241, 41,238, 49,232, 55,230], true)
	_stem([72,237, 84,239, 99,237, 105,232, 112,230, 122,230, 130,233, 137,240,
		144,242, 153,241, 164,237], true)
	_stem([171,233, 178,237, 191,241, 203,239, 210,233, 213,224, 220,215, 221,208, 218,199], true)
	_stem([218,180, 214,172, 211,162, 212,154, 220,138, 221,128, 219,121,
		213,114, 212,107, 215,101, 221,100, 224,104, 222,108, 219,107], true)
	_stem([218,83, 221,69, 219,60, 213,50, 210,40, 213,29, 219,19, 221,10, 219,3,
		213,-3, 202,-4, 181,2, 167,1, 156,-5, 149,-6, 142,-4, 136,0, 126,2, 118,-1], true)
	# Large hooks turn outwards. The shorter ones catch on the inner rim.
	for pos in [[16,-1], [46,0], [81,2], [147,2], [173,-2], [208,-3]]:
		_stamp(SPINE, pos[0], pos[1], -1)
	for pos in [[17,237], [52,233], [77,238], [126,235], [164,236], [198,238]]:
		_stamp(SPINE, pos[0], pos[1], 1, 1)
	for pos in [[-6,35], [-4,57], [0,87], [-3,146], [2,174], [-4,209]]:
		_stamp(SPINE, pos[0], pos[1], -1, -1, true)
	for pos in [[216,24], [218,69], [215,92], [218,135], [218,175], [214,204]]:
		_stamp(SPINE, pos[0], pos[1], 1, 1, true)
	for y in [28, 73, 155, 197, 221]:
		_stamp(PRICKLE, 0, y, 1, 1, true)
	for y in [37, 85, 151, 189]:
		_stamp(PRICKLE, 215, y, -1, -1, true)
	for spot in [[1,2,-1,-1], [2,2,1,-1], [0,5,-1,1], [31,-3,1,-1], [92,0,1,-1],
			[-3,63,-1,1], [-1,102,-1,-1], [0,113,1,1], [-4,190,-1,-1],
			[2,231,-1,-1], [2,232,-1,1], [15,236,-1,1], [60,234,1,1],
			[180,235,1,1], [211,235,-1,1], [215,233,1,1], [216,231,1,-1],
			[217,165,1,-1], [216,118,1,1], [216,60,1,-1], [216,13,1,1],
			[213,0,1,-1], [212,0,-1,-1], [155,0,-1,-1]]:
		_stamp(LEAF, spot[0], spot[1], spot[2], spot[3])
	for spot in [[6,2,1,1], [-4,71,-1,-1], [-5,100,-1,1], [1,117,1,-1], [-2,191,-1,1],
			[4,231,1,-1], [64,236,-1,1], [104,235,-1,1], [172,234,-1,-1], [210,231,-1,-1],
			[218,165,1,1], [216,117,-1,-1], [214,56,1,1], [213,3,-1,1], [156,-1,1,-1]]:
		_stamp(BUD, spot[0], spot[1], spot[2], spot[3])
	for spot in [[-5,1], [0,4], [2,-1], [-5,109], [0,236], [5,239], [212,236],
			[217,233], [216,238], [218,119], [213,120], [214,2], [209,-2]]:
		_stamp(BERRY, spot[0], spot[1])


func _badge(w: int, h: int) -> void:
	_stem([42,-1, 35,-2, 23,1, 17,1, 7,-2, 1,-1, -2,4, 0,13, 0,21, -3,h-8,
		-2,h-3, 3,h, 12,h+1, 23,h-2, 36,h-2, 43,h])
	_stem([1,22, -4,14, -4,7, 2,3, 11,1, 16,-3, 23,-3, 29,0], true)
	_stem([w-38,h, w-27,h+1, w-17,h-2, w-8,h-2, w-3,h-4, w,h-10, w-2,h-19,
		w-1,6, w-4,0, w-12,-2, w-23,1, w-30,0])
	_stem([w-16,-2, w-10,1, w-3,3, w+2,10, w+2,16, w-2,24], true)
	for x in [21, w-17]:
		_stamp(SPINE, x, 0, -1)
		_stamp(SPINE, x+1, h-1, 1, 1)
	_stamp(SPINE, -1, 16, -1, -1, true)
	_stamp(SPINE, w-1, 16, 1, 1, true)
	for pos in [[2,1,-1,-1], [5,0,1,-1], [-1,5,-1,1], [7,h,-1,1], [36,h-1,1,1],
			[w-8,-1,1,-1], [w-1,h-7,1,1], [w-3,h-2,1,1], [w-7,h-1,-1,1]]:
		_stamp(BUD, pos[0], pos[1], pos[2], pos[3])
	_stamp(BERRY, -1, 2)
	_stamp(BERRY, w-5, h)


func _bag() -> void:
	_stem([22,-1, 15,1, 7,-2, 0,0, -2,5, 0,15, -1,24, 2,29, 10,31, 18,29], true)
	_stamp(SPINE, 16, 0, -1)
	_stamp(SPINE, -1, 15, -1, -1, true)
	_stamp(PRICKLE, 10, 31, 1, 1)
	_stamp(BUD, 0, 0, -1)
	_stamp(BUD, 2, 0)
	_stamp(BUD, 0, 3, -1, 1)
	_stamp(BUD, 2, 29, -1, 1)
	_stamp(BERRY, -1, 2)


func _notice() -> void:
	# Paint the two ends separately so the message can be any width.
	_stem([18,0, 10,1, 4,-2, 0,0, -2,5, 0,14, -2,20, 2,25, 9,26], true)
	_stamp(SPINE, 0, 12, -1, -1, true)
	_stamp(BUD, 3, 0, -1)
	_stamp(BUD, 3, 0)
	_stamp(BERRY, 0, 3)
	origin.x += 47
	_stem([-8,-1, -1,1, 1,6, -1,12, 1,19, 0,24, -5,26, -12,24, -19,26], true)
	_stamp(SPINE, 0, 15, 1, 1, true)
	_stamp(BUD, -3, 25, 1, 1)
	_stamp(BUD, -4, 25, -1, 1)
	_stamp(BERRY, -3, 25)
