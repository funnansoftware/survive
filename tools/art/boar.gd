## Rebuild with godot --headless --path . --script tools/art/boar.gd
## An eight-pose strip per action. The near and far legs have distinct phases
## and palettes. Feet stay on the same ground line while the shoulders bob.
extends SceneTree

const CELL := Vector2i(48, 32)
const PALETTE := {
	"x": Color("271e29"), "a": Color("442836"), "b": Color("643541"),
	"c": Color("894936"), "d": Color("ad6039"), "e": Color("d9894e"),
	"f": Color("ffc275"), "p": Color("bf6556"), "s": Color("fa9c75"),
	"g": Color("ffa02c"), "h": Color("fff6c2"), "t": Color("e4ba88"),
	"u": Color("ad836d"),
}
const BODY := [
	".............x...xx.....",
	".........xx..dxx.xexx...",
	"......xx.xexxeddxxedex..",
	"....xxddxdefedccdedcdxx.",
	"..xxedfedddecdcbcdcccdex",
	".xdefddddccdcccbcccbbccx",
	".xedddcdcccccbccbcbabbcx",
	"xeddcccccbbcbcbabbcabbax",
	"xddcdccbcbabbbaabbabaax.",
	"xdcccbbcbabaabcaaabbbax.",
	"xcccddcaababbacbbbbbaxx.",
	"xbcdcbbaabbaccbbaabax...",
	".xcbbbaaabbbccbaaaaxx...",
	".xbbaaaaaaaabbaaaax.....",
	"..xaaaxxxaaaxxxaax......",
	"...xxx...xxx...xx.......",
]
const HEAD := [
	"....xx....x.......",
	"...xdexx.xdx......",
	"..xcdddeeedx......",
	".xbccdeddeedx.....",
	".xbcddcceeddex....",
	"xbcccbbaaxxccdx...",
	"xbccbbaxxgxabddxx.",
	"xbcbccbxhxxccdeeex",
	"xaabcedcccdddfsssx",
	".xabccbbccddspbppx",
	".xabbcbccbadpxpxpx",
	"..xaabcbbaabcppppx",
	"...xaabaaxxaabcxx.",
	"....xaabbbbcbbax..",
	".....xxaaaaaaxx...",
	".......xxxxxx.....",
]
# Tilted muzzle for rooting in the soil. The snout and tusks move together.
const ROOTING := [
	"....xx..xx.......",
	"..xxdexxdex......",
	".xdeddeeedex.....",
	".xccdddddeedx....",
	"xccbbccdcdeddx...",
	"xccbbccbbacddx...",
	"xbcccbbaxxxcdx...",
	"xbbccbbxxgxacdx..",
	"xabccdbxhxxccdx..",
	".xabcdbccccddedx.",
	".xaabccbcddeefdx.",
	"..xaabcbcdddfsssx",
	"...xaabcbbbspbppx",
	"....xxabbbppxpxpx",
	"......xxabpppppsx",
	"........xxppsssx.",
	"..........xxxxx..",
]
const TUCK := [
	"..xxxxx....xxxx...",
	".xbcddcx..xcbcdxx.",
	"xabaacbaxxabbaabax",
	"xxxxxxxxxxxxxxxxxx",
]
const EAR := [
	"xx......",
	"xexxx...",
	"xdespxx.",
	".xdpsbax",
	".xbppbax",
	"..xcabx.",
	"...xbb..",
	"....x...",
]
const FLAT_EAR := [
	"xxxx......",
	"xdeexxxx..",
	".xcdpsppxx",
	"..xabppbax",
	"....xabbx.",
	"......xx..",
]
const TUSK := [
	"x......",
	"xhx....",
	"xhtx...",
	".xhtxxx",
	".xhhhtu",
	"..xttux",
	"...xxx.",
]
const NEAR := [
	".ccba.",
	"xdcba.",
	"xcbax.",
	"xcbax.",
	".xcax.",
	".xbcx.",
	".xcax.",
	".xdax.",
	".xaaxx",
	".xxxx.",
]
const FAR := [
	".xxx..",
	".xbax.",
	".xaax.",
	".xaax.",
	".xbax.",
	".xaaxx",
	".xxxx.",
]
const TAIL := ["..xxx.", ".xdecx", ".xb.ax", ".xcx.x", "..x..."]
const SWISH := ["..xx..", ".xdex.", "xax.cx", "xx..xx"]
const MANE := [
	"...........x.....",
	"......x....xx....",
	".x....xx...xexx..",
	".xxx..xfxx.xddex.",
	"..xexxxededxeddfx",
	"xxdfddcdeccdcbdcx",
	"ddcccbbccbbcbabcb",
	"cbbbaabbabbabbaba",
]
const FOOT_X := [3, 2, 0, -2, -3, -2, 0, 2]
const FOOT_Y := [0, 0, 0, 0, 0, -2, -3, -2]
const OUT := "res://art/actors/boar.png"

var sheet := Image.create(CELL.x * 8, CELL.y * 7, false, Image.FORMAT_RGBA8)
var origin: Vector2i


func _initialize() -> void:
	for row in 7:
		for frame in 8:
			origin = CELL * Vector2i(frame, row)
			_pose(row, frame)
	var error := sheet.save_png(OUT)
	if error != OK:
		push_error(error_string(error))
	quit(int(error != OK))


func _stamp(rows: Array, pos: Vector2i) -> void:
	for y in rows.size():
		for x in rows[y].length():
			var key: String = rows[y][x]
			if key != ".":
				var p := pos + Vector2i(x, y)
				assert(p.x >= 0 and p.x < CELL.x and p.y >= 0 and p.y < CELL.y)
				sheet.set_pixelv(origin + p, PALETTE[key])


func _leg(x: int, phase: int, far: bool, stride: int) -> void:
	var leg := FAR if far else NEAR
	var dx: int = FOOT_X[phase] if phase >= 0 else stride
	var dy: int = FOOT_Y[phase] if phase >= 0 else 0
	for i in leg.size():
		var bend := roundi(dx * smoothstep(1, 7, i))
		_stamp([leg[i]], Vector2i(x + bend, CELL.y - leg.size() + i + dy - int(far)))


func _pose(row: int, i: int) -> void:
	var dx := 0
	var dy := 0
	var nod := 0
	var spread := 0
	var lean := 0
	var blink := false
	match row:
		0: # Two short sniffs and a blink.
			nod = [0, -1, 0, 1, 2, 1, 2, 0][i]
			dy = [0, -1, -1, 0, 0, 0, 0, 0][i]
			blink = i == 7
		1:
			dy = [0, -1, -1, 0, 0, -1, -1, 0][i]
			nod = [1, 1, 0, 0, 1, 1, 0, 0][i]
		2: # Brace, rush, lift the snout and settle.
			dx = [0, -2, -3, 0, 4, 5, 2, 0][i]
			dy = [0, 1, 2, 1, 1, -1, -1, 0][i]
			nod = [0, 1, 2, 3, 1, -2, -1, 0][i]
			lean = [0, -1, -1, 1, 2, 2, 1, 0][i]
			spread = [0, 1, 1, 2, 3, 2, 1, 0][i]
		3:
			dx = [0, -3, -3, -2, -1, -1, 0, 0][i]
			nod = [0, -3, -2, -1, 0, 1, 0, 0][i]
			dy = [0, -1, -1, 0, 1, 1, 0, 0][i]
			blink = i in [1, 2, 3]
		4:
			dx = [0, -2, -2, -1, 0, 0, 0, 0][i]
			dy = [0, -1, 0, 2, 4, 6, 7, 7][i]
			nod = [0, -2, 0, 2, 0, -2, -3, -3][i]
			spread = mini(4, i)
			blink = i > 0
		5: # The head rests on tucked hooves as the back rises and falls.
			dy = [6, 6, 5, 5, 5, 6, 6, 6][i]
			nod = 4 - dy
			lean = -2
			blink = true
		6: # Push the nose down twice, then lift it to scent the air.
			nod = [0, 1, 2, 1, 2, 2, 1, 0][i]
			lean = [0, 0, 1, 1, 2, 1, 0, 0][i]
			blink = i == 4

	var body := Vector2i(8 + dx, 9 + dy)
	var head := body + Vector2i(15 + lean, 3 + nod)
	var flick := i == 4 if row == 5 else i in [1, 2, 5]
	_stamp(SWISH if flick else TAIL, body + Vector2i(-4, 5))
	_leg(body.x + 7, (i + 4) % 8 if row == 1 else -1, true, -spread)
	_leg(body.x + 19, i if row == 1 else -1, true, spread)
	_stamp(BODY, body)
	_stamp(MANE, body + Vector2i(6, 0 if row == 5 else -2))
	if row == 5:
		_stamp(TUCK, Vector2i(body.x + 3, 28))
	elif row == 4 and i >= 4:
		_stamp([".xxxxxxx", "xacbbaax", "xxxxxxx."], Vector2i(body.x - 1, 29))
		_stamp([".xxxxxx.", "xabcbadx", ".xxxxxxx"], Vector2i(body.x + 13, 29))
	else:
		_leg(body.x + 2, i if row == 1 else -1, false, -spread)
		_leg(body.x + 14, (i + 4) % 8 if row == 1 else -1, false, spread)
	var rooting := row == 6
	_stamp(ROOTING if rooting else HEAD, head)
	if blink:
		_stamp(["bccc", "xxxx", "bccb"], head + Vector2i(7, 6 if rooting else 5))
	var folded := (row == 0 and i == 5) or (row == 2 and i in [2, 3, 4]) or row == 4 \
		or (row == 5 and i == 6) or (rooting and i == 2)
	_stamp(FLAT_EAR if folded else EAR, head + (Vector2i(-3, 0) if folded else Vector2i(-1, -2)))
	_stamp(TUSK, head + (Vector2i(3, 9) if rooting else Vector2i(5, 8)))
