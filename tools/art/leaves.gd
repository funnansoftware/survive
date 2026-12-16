## Four small, loose groupings for the field floor and the scenery tile set.
## Rebuild with godot --headless --path . --script tools/art/leaves.gd.
extends SceneTree

const OUT := "res://art/grove/leaves.png"
const CELL := 32
const SHADOW := Color("1e19259e")
# The ridge catches light on the left. The central vein falls into shadow.
const OCHRE := ["533321", "85532a", "b67a33", "dfa951"]
const RUST := ["532c23", "7b3827", "aa532c", "d68040"]
const TAN := ["553b2a", "805934", "ab8245", "d8b367"]
const MOSS := ["393729", "585927", "818338", "abb151"]
const BROWN := ["40291f", "623c2b", "844e2b", "ac7440"]
const BROAD := ["     33", "  33221", " 32121 ", "011210 ", "  10   "]
const CURLED := ["32   3 ", " 23321 ", "  11220", "   010 "]
const NARROW := ["    332", "  3221 ", "01110  "]
const NOTCHED := ["   3  ", " 3232 ", " 21221", "  210 ", " 01   "]
const SMALL := ["  3 ", " 321", "021 "]
const FOLD := ["32 33", " 221 ", " 010 "]

var atlas := Image.create(CELL * 4, CELL, false, Image.FORMAT_RGBA8)


func _initialize() -> void:
	_leaf(0, 5, 9, BROAD, OCHRE)
	_leaf(0, 21, 17, SMALL, BROWN)

	_leaf(1, 22, 3, SMALL, MOSS)
	_leaf(1, 7, 12, CURLED, RUST)
	_leaf(1, 16, 22, NARROW, TAN)

	_leaf(2, 3, 19, NARROW, BROWN)
	_leaf(2, 21, 6, NOTCHED, OCHRE)
	_leaf(2, 16, 17, BROAD, MOSS)
	_leaf(2, 9, 20, FOLD, TAN)
	_leaf(2, 24, 25, SMALL, RUST)

	_leaf(3, 5, 4, FOLD, TAN)
	_leaf(3, 21, 8, NARROW, RUST)
	_leaf(3, 10, 11, BROAD, BROWN)
	_leaf(3, 14, 16, NOTCHED, RUST)
	_leaf(3, 2, 15, SMALL, MOSS)
	_leaf(3, 8, 17, CURLED, OCHRE)
	_leaf(3, 23, 20, FOLD, BROWN)
	_leaf(3, 12, 26, SMALL, TAN)

	var error := atlas.save_png(OUT)
	if error != OK:
		push_error(error_string(error))
	quit(int(error != OK))


func _leaf(cell: int, x: int, y: int, shape: Array, colors: Array) -> void:
	for row in shape.size():
		for column in shape[row].length():
			var shade: String = shape[row][column]
			if shade != " ":
				var p := Vector2i(cell * CELL + x + column, y + row)
				atlas.set_pixelv(p + Vector2i.DOWN, SHADOW)
				atlas.set_pixelv(p, Color(colors[shade.to_int()]))
