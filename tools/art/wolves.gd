## Rebuild with godot --headless --path . --script tools/art/wolves.gd
## The two coats share a skeleton. All coordinates are in native field pixels.
extends SceneTree

const CELL := Vector2i(56, 40)
const SILVER := {
	"x": Color("17192b"), "a": Color("2d3150"), "b": Color("485377"),
	"c": Color("637ea5"), "d": Color("88a6c0"), "e": Color("b0cad7"),
	"f": Color("d7e5e5"), "g": Color("fff8e4"), "p": Color("a56366"),
	"u": Color("ff950d"), "v": Color("ffe241"), "t": Color("ae4360"),
}
const DUSK := {
	"x": Color("171324"), "a": Color("282338"), "b": Color("403650"),
	"c": Color("554966"), "d": Color("7e6980"), "e": Color("b07562"),
	"f": Color("e39863"), "g": Color("ffca83"), "p": Color("9b514e"),
	"u": Color("ff7415"), "v": Color("fff05b"), "t": Color("c94852"),
}
const BACK := [
	".................x...xx...",
	".............xx..xdxxexx..",
	"....xxxxxxxxxdcxxdeedddcx.",
	"..xxedddccccccddcdcdcccdcx",
	".xddcbccbbbbcccbbcccbcbcax",
	".xccbbbabbbababcbabbcbbcbx",
	"xdcbbbbababbabbbbbbaabbcax",
	"xccbccbbbbbcbbcdcbbcabbcax",
	"xcddcdccbcddcddcddcbbabcax",
	"xdeeeddcddedeeedcbbbcbcdax",
	"xdedddcceeeffeedccbccdecax",
	".xcdcbcbdeffeeedcbeddfebx.",
	".xbcbabxxxdecddbbcedgfdax.",
	"..xxabx...xxxaxbadfgecbx..",
	"....xx.......xxaxdeeabx...",
	"...............xxaaaxx....",
]
const RUFF := [
	"......xxx.xx.....",
	"...xxxdfxxexxx...",
	"..xgeefeedcddcx..",
	".xdfedccbcbcbdcx.",
	"xxedbbacbbcbccbx.",
	".xdcbbdeecbbedbx.",
	"xdcbcedddcdfgebx.",
	"xxcdeefdefgggfex.",
	".xbdddeefgggfex..",
	"xcebceeffggfex...",
	"xxdbcdeffggedx...",
	".xcacdefgeecx....",
	"..baccdefedbx....",
	"...xbcdecebx.....",
	"...bxabexax......",
	".....xxx.........",
]
const TAIL := [
	"..........xxx....",
	"........xxedcx...",
	"......xxedccbcx..",
	".....xdecccbbbax.",
	"...xxdecbbcbbbax.",
	"xxxdecbbbcbbaax..",
	".xgfcabbbbaaxx...",
	".xgfeedbbaxx.....",
	"xffedccaxx.......",
	"xxdcbxxx.........",
	".xxxx............",
]
const HEAD := [
	".......xxxxx.......",
	"...xxxxeeedex......",
	"..xdedcedddddx.....",
	".xdcccbccdeedx.....",
	"xxdcceefedcddx.....",
	".xcdbcbaxxbdcx..xxx",
	"xdcbeccbbxvuxcdecbx",
	"xxceeeffedxxfffexxx",
	".xdfffegffegggfeeax",
	"xcdeefecdegfgexxxx.",
	"xxdeccdeedaxx......",
	".xdcbbdcax.........",
	".xbbbax............",
	"..xx...............",
]
const EAR := [
	"xx.....",
	"xex....",
	"xdgxx..",
	"xcdfex.",
	"xbapdex",
	"xbppbdx",
	".xbabe.",
	".xcbd..",
	"..cb...",
]
const REAR_EAR := [
	"...xx",
	"..xdx",
	".xcax",
	"xcabx",
	"xbabx",
	"xbbbx",
]
const LOW_EAR := [
	"xxxxx.....",
	".xegfexx..",
	"..xdaapex.",
	"...xbpapex",
	"....xbabb.",
	".....xc...",
]
const CHIN := [
	"ccxaaxxxxxx",
	"bdefgffeedx",
	".xcdcccxxx.",
	"..xxxxx....",
]
const FANG := [
	"xxgxxxtxgx",
	".xfxxttxfx",
	"..xtttxxx.",
]
const HOWL := [
	".........xxx....",
	"........xdxx....",
	".......xefex..x.",
	"......xegfx..xgx",
	"....xxeffgx.xffx",
	"...xcccbxfxtedx.",
	"..xcedaxxaxtex..",
	".xdecxxuvxxdx...",
	"xcdddcfxgffex...",
	"xcbccffggfdx....",
	"xcbcdefgedx.....",
	".xbccdeebx......",
	"..xbcddbx.......",
	"...xxax.........",
]
const PAWS := [
	"..xxxxxx...xxxx...",
	".xcddeedxxxdcedxxx",
	"xbcdffeffdcddedccx",
	"xxxxxaxxxxxxxxxxx.",
]
const REST_TAIL := [
	"......xxx.............",
	"....xxdcdxx...........",
	"..xxdcbcccxxxx........",
	".xecbbcbcccddcxxxx..xx",
	"xdcbbacbabcdddeefxxxgx",
	"xcbbaabbcccdeeeffggfx.",
	"xabaabbbbbbcdceefedx..",
	".xaaabaababcddddxxx...",
	"..xxxxaaaaaaxxxx......",
	"......xxxxxx..........",
]
# The two portrait sizes are drawn independently so the eyes and markings
# stay legible in the smaller initiative slots.
const FACE := [
	".....xx.............xx..",
	".....xdx...........xex..",
	".....xdex........xxdgx..",
	".....xccexxx..xxxeefdx..",
	".....xbacedxxxdddfpcdx..",
	"....xxcdeeeedcccgpbbcx..",
	"...xfedccddccdcepapbbx..",
	"..xgfdcbabcbcdcbapbbcx..",
	"..xdddcbbeffeecbbabdcx..",
	"..xcccdceggedcbbbcccdex.",
	".xcedccxxxaaccbcdedddxx.",
	".xedfexuvxxbdcdeefdcx...",
	"xgfffeaxxxdfefgffedcex..",
	"xbaxfegfedfggggfdeebcdx.",
	"xxxxeffgggggfeedcddbbcdx",
	".xxbceedffeedccccbbcdex.",
	"..xxxxaxxdfedcbabcddex..",
	"...xfffexdeeccbcccdedx..",
	"....xccdcefebccabcbccdx.",
	".....xxceffddcbaccbbcdex",
	".....xdefgfeecbcddcbbaxx",
	"....xdeggfeecbbcdccbax..",
	"...xcdfgfecbabbcbaaxx...",
	"..xxbbefabcbbbbbxxx.....",
]
const SMALL_FACE := [
	"....xx.........xx.",
	"....xdx......xxex.",
	"....xdexx..xxefdx.",
	"....xceedxxeepcdx.",
	"...xdddedccfpabcx.",
	"..xecbccdccbapbcx.",
	".xedecegfecbabcdex",
	".xfecxxaaccbcddxx.",
	"xegexuvxbcdefdcx..",
	"xbxggxxdfggfedcdx.",
	"xxxdeffggfedccbcxx",
	".xxxaacfedcbccdex.",
	"..xeffxcecbbddcx..",
	"...xxcdeecbcbbcdx.",
	"....xefgeccbbccbdx",
	"...xeggefcbccbbaxx",
	"..xdeffebabcbbax..",
	".xxcefacbaaxxxx...",
]
const REAR := [
	".xdeeecx.",
	".xdeddcbx",
	".xcddccax",
	".xbcdbbax",
	".xccbbax.",
	".xdbbax..",
	".xcbax...",
	".xbax....",
	"xbax.....",
	"xbax.....",
	"xdex.....",
	"xcddx....",
	"xbeedx...",
	".xxxx....",
]
const FORE := ["xbcdee", "xbcded", "xacddx", "xbbcdx", "xbccdx", "xabcdx",
	".xbcx.", ".xacx.", ".xbex.", ".xcedx", ".xdeex", ".xxxxx"]
const FAR := ["xabcax", "xabbax", "xaabax", "xabbx.", "xaabx.", "xabbx.",
	"xaax..", "xbax..", "xabx..", "xbbxx.", "xabbx.", "xxxxx."]

var sheet: Image
var origin: Vector2i
var coat: Dictionary


func _initialize() -> void:
	var faces := Image.create(42, 48, false, Image.FORMAT_RGBA8)
	for dark in [false, true]:
		coat = DUSK if dark else SILVER
		sheet = Image.create(CELL.x * 8, CELL.y * 8, false, Image.FORMAT_RGBA8)
		for row in 8:
			for frame in 8:
				origin = CELL * Vector2i(frame, row)
				_pose(row, frame)
		var name := "dusk" if dark else "silver"
		if not _save("res://art/actors/%s_wolf.png" % name):
			quit(1)
			return
		sheet = faces
		origin = Vector2i(0, 24 if dark else 0)
		_stamp(FACE, Vector2i.ZERO)
		_stamp(SMALL_FACE, Vector2i(24, 0))
	quit(0 if _save("res://art/ui/wolves.png") else 1)


func _save(path: String) -> bool:
	var result := sheet.save_png(path)
	if result != OK:
		push_error(error_string(result))
	return result == OK


func _stamp(rows: Array, start: Vector2i, wave := 0.0, pitch := 0.0, local_x := 0) -> void:
	for y in rows.size():
		assert(rows[y].length() == rows[0].length())
		for x in rows[y].length():
			var k: String = rows[y][x]
			if k != ".":
				var shift := wave * smoothstep(13.0, 0.0, x) + pitch * smoothstep(9.0, 17.0, x + local_x)
				var pos := start + Vector2i(x, y + roundi(shift))
				assert(pos.x >= 0 and pos.x < CELL.x and pos.y >= 0 and pos.y < CELL.y)
				sheet.set_pixelv(origin + pos, coat[k])


# The paws move three pixels backward per frame through the stance phase.
# On the return, the hock folds forward while the elbow swings back.
func _leg(hip: Vector2i, rear: bool, far: bool, phase: int, spread: int) -> void:
	var strip := FAR if far else (REAR if rear else FORE)
	var dx: int = [6, 3, 0, -3, -6, -4, 0, 4][phase] if phase >= 0 else spread
	var lift: int = [0, 0, 0, 0, 0, 2, 4, 3][phase] if phase >= 0 else 0
	var end := CELL.y - 1 - int(far) - lift
	var bend := (1.0 if rear else -1.0) * lift
	for y in range(hip.y, end + 1):
		var t := (y - hip.y) / float(end - hip.y)
		var offset := roundi(dx * smoothstep(0, 1, t) + bend * 0.55 * sin(t * PI))
		var i := roundi(lerpf(0, strip.size() - 1, t))
		_stamp([strip[i]], Vector2i(hip.x + offset, y))


func _pose(row: int, i: int) -> void:
	var dx := 0
	var dy := 0
	var nod := 0
	var lean := 0
	var spread := 0
	var jaw := 0
	var tail: int = [0, -1, -1, 0, 1, 1, 1, 0][i]
	var pitch := 0
	var blink := false
	var low := false
	var howl := false
	match row:
		0:
			dy = [0, -1, -1, 0, 0, 0, 0, 0][i]
			nod = [0, 0, -1, 0, 0, 0, 1, 1][i]
			blink = i == 4
			low = i == 6
		1:
			dy = [0, 0, -1, -1, 0, 0, -1, -1][i]
			nod = [1, 0, 0, 1, 1, 0, 0, 1][i]
			tail = [-2, -1, 0, -1, -2, -1, 0, -1][i]
		2:
			dx = [0, -2, -2, 1, 4, 4, 2, 0][i]
			dy = [0, 1, 2, 1, -1, 0, 0, 0][i]
			nod = [0, 1, 1, -1, -2, 0, 1, 0][i]
			lean = [0, -1, -1, 1, 2, 2, 1, 0][i]
			jaw = [0, 1, 2, 3, 3, 0, 0, 0][i]
			spread = [0, 0, 1, 2, 4, 3, 1, 0][i]
			tail = [0, 2, 2, -2, -4, -3, -1, 0][i]
			low = i in [2, 3, 4, 5]
		3:
			dx = [0, -3, -3, -2, -1, 0, 0, 0][i]
			dy = [0, -1, -1, 0, 1, 1, 0, 0][i]
			nod = [0, -3, -2, -1, 1, 2, 1, 0][i]
			blink = i in [1, 2, 3]
			low = i in [1, 2, 3, 4, 5]
		4:
			dx = [0, -2, -2, -1, -1, -1, -1, -1][i]
			dy = [0, -1, 0, 3, 6, 8, 8, 8][i]
			nod = [0, -2, 1, 2, 3, 5, 6, 6][i]
			low = i != 0
			blink = low
			tail = -3 if i > 3 else tail
		5:
			dy = [8, 8, 7, 7, 7, 7, 8, 8][i]
			nod = 5
			lean = -4
			low = i != 6
			blink = true
		6:
			dy = 1
			nod = [7, 8, 9, 8, 9, 8, 6, 6][i]
			pitch = 3
			lean = [0, 1, 1, 1, 2, 2, 0, 0][i]
		7:
			nod = [0, -2, -3, -3, -3, -3, -2, 0][i]
			pitch = -2 if i in [1, 6] else 0
			howl = i in [2, 3, 4, 5]
			lean = -1 if howl else 0
			dy = -1 if i in [3, 4] else 0
			jaw = 1 if i in [1, 6] else 0

	var body := Vector2i(15 + dx, 15 + dy)
	var head := body + Vector2i(16 + lean, -3 + nod)
	var prone := dy >= 6
	var phase := i if row == 1 else -1
	var opposite := (i + 4) % 8 if row == 1 else -1
	if row != 5:
		_stamp(TAIL, body + Vector2i(-12, 5), tail)
	if not prone:
		_leg(body + Vector2i(6, 12), true, true, opposite, -spread)
		_leg(body + Vector2i(19, 12), false, true, phase, spread)
	_stamp(BACK, body)
	if prone:
		_stamp(PAWS, Vector2i(body.x + 8, 36))
	else:
		_leg(body + Vector2i(0, 10), true, false, phase, -spread)
		_leg(body + Vector2i(14, 13), false, false, opposite, spread)
	_stamp(RUFF, body + Vector2i(10, -3 + mini(3, floori(nod * 0.6))))
	if howl:
		_stamp(HOWL, head + Vector2i(-2, -3))
		_stamp(LOW_EAR, head + Vector2i(-6, -1))
	else:
		_stamp(REAR_EAR, head + Vector2i(7, -4 if not low else -1))
		_stamp(CHIN, head + Vector2i(7, 9 + jaw), 0, pitch, 7)
		if jaw > 0:
			_stamp(FANG.slice(0, jaw), head + Vector2i(8, 9), 0, pitch, 8)
		_stamp(HEAD, head, 0.0, pitch)
		if blink:
			_stamp(["bbbcd", "bxxxe", "eefff"], head + Vector2i(7, 5))
		_stamp(LOW_EAR if low else EAR, head + (Vector2i(-4, 0) if low else Vector2i(0, -4)))
	if row == 5:
		_stamp(REST_TAIL, Vector2i(9, 30))
