## Tiny layered cutouts for the traveller's atlas. All offsets are native pixels.
extends RefCounted

const SIZE := Vector2i(40, 36)
const FRONT := 0
const SIDE := 1
const BACK := 2
const IDLE_FRAMES := 4
const WALK_FRAMES := 8
# Head height, arm extension and trailing scarf follow different arcs.
const DROP := [0, 1, 3, 6, 8, 9, 9, 8, 5, 2, 0]
const REACH := [0, 1, 3, 5, 7, 8, 8, 5, 2, 0, 0]
const TRAIL := [1, 1, 2, 2, 1, 0, 0, 0, 1, 2, 2]
const GATHER_FRAMES := 11
const COLUMNS := IDLE_FRAMES + WALK_FRAMES + GATHER_FRAMES

const PALETTE := {
	"x": Color("271e29"), "a": Color("472938"), "b": Color("76402f"),
	"c": Color("ae6038"), "d": Color("de9252"),
	"k": Color("313041"), "l": Color("485169"),
	"o": Color("a54c1c"), "g": Color("da7313"), "y": Color("f39c15"),
	"p": Color("ffcb26"), "q": Color("ffe865"), "h": Color("fff7bb"),
	"r": Color("bc6047"), "s": Color("f59a60"), "t": Color("ffcd8c"),
	"v": Color("812333"), "w": Color("d53334"), "z": Color("ff5340"),
}

const HOOD_FRONT := [
	".......xxxxxxx.......",
	"....xxxqqpppppxxx....",
	"...xqqhhqqqpppppyx...",
	"..xqhqqqppppppppyyx..",
	"..xqqppppppppqppyhyx.",
	".xqqppqqqqqqppppyyyx.",
	".xqppqhhqqqqqqpppygx.",
	"xqppqaabbbbbaaappygx.",
	"xpppabccbbbcbbaapygx.",
	"xppabbbaabbbababgygx.",
	"xpyasssrrsasrsabyggx.",
	"xpyxasstttsttsaxogxx.",
	"xygxasxttttxtsaxogx..",
	"xygxbrxttttxsbaxogx..",
	".xgxbrsttsstrbxgox...",
	".xgoxaastttsaxgox....",
	"..xogoxaaaaoxgox.....",
	"...xxxoooooooxx......",
]

const HOOD_SIDE := [
	"......xxxxxxx........",
	"....xxppppppqxxx.....",
	"...xppqhqqppppppx....",
	"..xypqqpppppppppyx...",
	".xyppppppppppppppyxx.",
	".xypppppppqqqqqqqqppx",
	"xypppppppqhqqpppppppx",
	"xyppppppppaaaabbbbaax",
	"xypgpppppyaaabbcbbxx.",
	"xgyygppppgbaabbabax..",
	"xgyyyppppgabassrax...",
	".xgyyyyppgabattssx...",
	".xogygyypgaxattxsx...",
	"xgyyygoyygabarsxtx...",
	"xgyppyygygoaabsttx...",
	".xgyyygggooaxassx....",
	"..xxgoooooxx.xxx.....",
	"....xxxxxx...........",
]

const HOOD_BACK := [
	"......xxxxxxxx.......",
	"....xxqqqqppyqxxx....",
	"...xqqhhqqqpypppyx...",
	"..xqhqqpppppyppppyx..",
	".xpqqpppppppyppppyx..",
	".xqpppppppppyppppyyx.",
	"xqpppppppppypppppygx.",
	"xppppppppppypppppygx.",
	"xppppppppppyppppyggx.",
	"xypppppppppypppyyygx.",
	"xgyppppppppyppyyyggx.",
	".xgypyypppyypyyggox..",
	".xyygpppppyyyggyygx..",
	".xypgyyyppyyyggygox..",
	"..xgypggyygggpygox...",
	"...xgyyyyypyyggox....",
	"....xxgggygggoxx.....",
	"......xxoooxxx.......",
]

# The brim rolls forward and the traveller looks down under it.
const BOW_FRONT := [
	".......xxxxxxx.......",
	"....xxxqqpppppxxx....",
	"...xqqhhqqqpppppyx...",
	"..xqhqqqppppppppyyx..",
	"..xqqppppppppqppyhyx.",
	".xqqppqqqqqqppppyyyx.",
	".xqppqhhqqqqqqpppygx.",
	"xqppppppppppppppyggx.",
	"xppppqqqqqqqqpppyggx.",
	"xpyppppppppppyggggox.",
	"xpyyaaabbbbaaayygox..",
	"xyyabbccccbbbaaygox..",
	".xgabbbaabbabbagox...",
	".xgasssrrsasrsagox...",
	".xoxattttttttaoox....",
	"..xoxsxtttxtsxox.....",
	"...xoxrsstrxoxx......",
	"....xxxxxxxxx........",
]

const BOW_SIDE := [
	"......xxxxxx.........",
	"....xxppppqqxx.......",
	"...xppqqhqqpppxx.....",
	"..xyppqqppppppppx....",
	".xypppppppppppppyx...",
	".xyppppppppqpppppyx..",
	".xppppppppqhqqppppyxx",
	"xypgpppppppppqqqqpppx",
	"xgyygpppppppaabbppppx",
	"xgyyypppppgaabbbaaypx",
	"xgyyyypppgabbcbbaaaxx",
	".xgyyyyppgaabbabaxx..",
	"xgyyyyypgabasrsax....",
	"xgyypyygoaxattssx....",
	".xgygggooaxatxtx.....",
	"..xxgoooaxrstxtx.....",
	"....xxxxxxtttxx......",
	"...........xx........",
]

const OPEN_GLOVE := [
	"xbbaxx",
	"xddbcx",
	"xcxcax",
	".x.xx.",
]

const CLOSED_GLOVE := [
	".xbbxx",
	"xddbcx",
	"xcbax.",
	".xxx..",
]

const COAT := [
	"..xxxxxxxxxxx..",
	".xbcyypppybcax.",
	".xbcygypggbcax.",
	".xbdyppgppdbax.",
	".xbbyppgpgybax.",
	".xbhgypgpghdax.",
	".xgyyppgpyyyox.",
	".xypppyapppyox.",
	"xgyqyypgpyygoxx",
	"xoyppppapppygox",
	".xgyyyggyyygox.",
	"..xxxxxxxxxxx..",
]

const SCARF := [
	"xxxxxxxxxxxxxx.",
	"xvvvwwwwwvvvxx.",
	"xwzzzzzwwwvvwzx",
	".xvvwwwwwvvvwwx",
	"...xxvvvvxx.xx.",
	".....xxxx......",
]

const PACK := [
	".xxxxxxxxxxx.",
	"xbdddddcdccbx",
	"xcccddddccbbx",
	"xbbccccccbbbx",
	"xcbbbababbcbx",
	"xaabqoqobaabx",
	"xbcabbbbabbax",
	"xccddddddccbx",
	"xbcbbbbbbbcax",
	"xabbccccbaaax",
	".xxxxxxxxxxx.",
]

const SLEEVE := [
	"..xx..",
	".xppyx",
	".xqpgx",
	"xppygx",
	"xpyygx",
	"xyygox",
	"xggbox",
	"xbbaxx",
	"xdcbx.",
	".xaax.",
	"..xx..",
]

const BOOT := [
	".xkkkx.",
	".xllkx.",
	".xklkx.",
	".xllkx.",
	".xaaax.",
	"xccccbx",
	"xbabbax",
	"xdcbbax",
	"xaaaaax",
	".xxxxx.",
]

const BOOT_SIDE := [
	".xkkkx...",
	".xllkx...",
	".xklkx...",
	".xaaax...",
	"xbccbx...",
	"xabbax...",
	"xbbbcxxx.",
	"xbbcccdcx",
	"xaaabbbax",
	".xxxxxxx.",
]

const TAILS := [
	[
		"...........xxx",
		".....xxxxxwzzw",
		"..xxxzzzwwwwvv",
		".xzzwwwvvvxxxx",
		"xwwvxxxxxx....",
		".xxx..........",
	], [
		"........xxxxx.",
		"..xxx.xxwzzzzw",
		".xzzzwwwzzwwvv",
		"xwwwwwwwvvxxxx",
		".xxvvvxx......",
		"...xxx........",
	], [
		"xx......xxxxx.",
		"xzxxxxxwzzzzzw",
		".xzzzwwwwwvvvv",
		".xwwwwvvxxxxxx",
		"..xxvxxx......",
		"....x.........",
	],
]

var _atlas: Image
var _origin: Vector2i


func _stamp(pixels: Array, x: int, y: int, shaded := false, flip := false, reach := 0) -> void:
	for row in pixels.size():
		# Angle a swinging limb from its joint to the cuff, keeping the foot or hand rigid.
		var offset := roundi(reach * minf(row / 6.0, 1.0))
		for column in pixels[row].length():
			var key: String = pixels[row][-column - 1 if flip else column]
			if key == ".":
				continue
			var color: Color = PALETTE[key]
			if shaded:
				color = color.darkened(0.23)
			_atlas.set_pixel(_origin.x + x + column + offset, _origin.y + y + row, color)


func _frame(view: int, frame: int) -> void:
	_origin = Vector2i(frame * SIZE.x + (SIZE.x >> 1), view * SIZE.y + SIZE.y)
	var walking := frame >= IDLE_FRAMES
	var phase := frame - IDLE_FRAMES if walking else 0
	# Each stride has two contact poses and two passing poses.
	var lift := int([0, 1, 2, 1][phase % 4]) if walking else int(frame == 1)
	var swing := int([4, 3, 0, -3, -4, -3, 0, 3][phase]) if walking else 0
	var air := int([0, 2, 3, 2, 0, 0, 0, 0][phase])
	var far_air := int([0, 0, 0, 0, 0, 2, 3, 2][phase])
	var scarf := int([1, 2, 1, 0][phase % 4 if walking else frame])
	var head := -33 - lift
	var belt := -17 - lift

	if view == SIDE:
		var step := int([6, 3, 0, -3, -6, -3, 0, 3][phase]) if walking else 0
		_stamp(BOOT_SIDE, -4, -10 - air, true, false, -step)
		_stamp(BOOT_SIDE, -4, -10 - far_air, false, false, step)
		_stamp(SLEEVE, 1, belt - 1, true, true, swing)
		_stamp(COAT, -6, belt - 1)
		_stamp(PACK, -11, belt - 1)
		_stamp(SLEEVE, -2, belt - int(absi(swing) == 4), swing > 1, false, -swing)
		_stamp(TAILS[scarf], -19, head + 15)
		_stamp(SCARF, -7, head + 15)
		_stamp(HOOD_SIDE, -10, head)
		if frame == 3:
			_stamp(["s", "x"], 5, head + 12)
	else:
		# Keep the planted boot on the ground while the other clears the mud.
		var sway := signi(swing)
		_stamp(BOOT, -7, -10 - far_air - int(swing == -4))
		_stamp(BOOT, 1, -10 - air - int(swing == 4))
		_stamp(TAILS[scarf], -17, head + 15)
		_stamp(COAT, -7 + sway, belt - 1)
		_stamp(SLEEVE, -10 + sway, belt - sway, swing > 1)
		_stamp(SLEEVE, 5 + sway, belt + sway, swing < -1, true)
		if view == FRONT:
			_stamp(HOOD_FRONT, -9 + sway, head)
			_stamp(SCARF, -7 + sway, head + 16)
			if frame == 3:
				_stamp(["stttttts", "xx....xx"], -4, head + 12)
		else:
			_stamp(SCARF, -7 + sway, head + 15)
			_stamp(PACK, -6 + sway, belt - 1)
			_stamp(HOOD_BACK, -10 + sway, head)


func _stealth_frame(view: int, frame: int) -> void:
	_origin = Vector2i(frame * SIZE.x + (SIZE.x >> 1), (view + 1) * SIZE.y)
	var walking := frame >= IDLE_FRAMES
	var phase := frame - IDLE_FRAMES if walking else 0
	# Stay low. Shift weight onto the planted foot before lifting the other boot.
	var lift := int(phase % 4 == 2) if walking else int(frame == 1)
	var step := int([7, 4, 0, -4, -7, -4, 0, 4][phase]) if walking else 4
	var air := int([0, 1, 2, 1][phase % 4])
	var near_lift := air if phase >= 4 else 0
	var far_lift := air if phase < 4 else 0
	var head := -27 - lift
	var hip := -16 - lift
	var tail: Array = TAILS[[0, 1, 2, 1][phase % 4 if walking else frame]]
	if view == SIDE:
		# Lean forward over bent knees. The free hand balances the leading leg.
		_stamp(BOOT_SIDE, -4, -10 - far_lift, true, false, -step)
		_stamp(BOOT_SIDE, -4, -10 - near_lift, false, false, step)
		_stamp(SLEEVE, 3, hip + 1, true, true, 2 + roundi(step * 0.5))
		_stamp(COAT, -4, hip, false, false, -4)
		_stamp(PACK, -11, hip - 1)
		_stamp(tail, -19, hip + 1)
		_stamp(SCARF, -5, hip + 2)
		_stamp(SLEEVE, 0, hip + 2, false, false, -step)
		_stamp(HOOD_SIDE, -6, head)
		if frame == 3:
			_stamp(["s", "x"], 9, head + 12)
	else:
		var sway := signi(step) if walking else 0
		_stamp(BOOT, -9, -10 - far_lift)
		_stamp(BOOT, 3, -10 - near_lift)
		_stamp(tail, -18, hip + 1)
		_stamp(COAT, -7 + sway, hip)
		_stamp(SLEEVE, -10 + sway, hip - sway, sway > 0, false, -3)
		_stamp(SLEEVE, 5 + sway, hip + sway, sway < 0, true, 3)
		if view == FRONT:
			_stamp(HOOD_FRONT, -9 + sway, head)
			_stamp(SCARF, -7 + sway, head + 15)
			if frame == 3:
				_stamp(["stttttts", "xx....xx"], -4, head + 12)
		else:
			_stamp(PACK, -6 + sway, hip)
			_stamp(SCARF, -7 + sway, hip)
			_stamp(HOOD_BACK, -10 + sway, head)


func bake_stealth() -> Image:
	var columns := IDLE_FRAMES + WALK_FRAMES
	_atlas = Image.create(SIZE.x * columns, SIZE.y * 4, false, Image.FORMAT_RGBA8)
	for view in 3:
		for frame in columns:
			_stealth_frame(view, frame)
	# Duplicate the side poses in the same stride order for the left-facing row.
	for frame in columns:
		var cell := _atlas.get_region(Rect2i(Vector2i(frame, SIDE) * SIZE, SIZE))
		cell.flip_x()
		_atlas.blit_rect(cell, Rect2i(Vector2i.ZERO, SIZE), Vector2i(frame, 3) * SIZE)
	return _atlas


func _gather(view: int, phase: int) -> void:
	var column := IDLE_FRAMES + WALK_FRAMES + phase
	_origin = Vector2i(column * SIZE.x + (SIZE.x >> 1), (view + 1) * SIZE.y)
	var drop: int = DROP[phase]
	var reach: int = REACH[phase]
	var tail: Array = TAILS[TRAIL[phase]]
	var glove := OPEN_GLOVE if phase < 6 else CLOSED_GLOVE
	var head := -33 + mini(drop, 8)
	var shoulder := -17 + roundi(drop * 0.67)
	var hip := -18 + roundi(drop * 0.33)
	var bow := drop >= 5

	# Keep both boots planted. The hips sink as the head moves forward,
	# then the arm tucks in before the traveller straightens up.
	if view == SIDE:
		var lean := roundi(drop * 0.8)
		_stamp(BOOT_SIDE, -4, -10)
		_stamp(SLEEVE, 1 + lean, shoulder - 1, true, true)
		_stamp(COAT, -6 + lean, hip, false, false, -lean)
		_stamp(PACK, -11 + lean, hip, false, false, -lean)
		_stamp(tail, -19 + lean, hip)
		_stamp(SCARF, -7 + lean, head + 15 - int(bow))
		_stamp(SLEEVE, -2 + lean, shoulder, false, false, reach)
		if reach > 1:
			_stamp(glove, -2 + lean + reach, shoulder + 7)
		_stamp(BOW_SIDE if bow else HOOD_SIDE, -10 + lean, head)
	else:
		var lean := roundi(drop * 0.22)
		_stamp(BOOT, -7, -10)
		_stamp(BOOT, 1, -10)
		_stamp(tail, -17 + lean if view == FRONT else -17 - lean, hip)
		_stamp(COAT, -7, hip)
		_stamp(SLEEVE, 5, hip + 1, false, true, lean)
		if view == FRONT:
			_stamp(SLEEVE, -10, shoulder, false, false, -lean)
			if reach > 1:
				_stamp(glove, -10 - lean, shoulder + 7)
			_stamp(SCARF, -7 + lean, head + 16 - int(bow))
			_stamp(BOW_FRONT if bow else HOOD_FRONT, -9 + lean, head)
		else:
			_stamp(SLEEVE, -10, hip + 1, true, false, -reach)
			if reach > 1:
				_stamp(glove, -10 - reach, hip + 8)
			_stamp(SCARF, -7, hip)
			_stamp(PACK, -6, hip)
			_stamp(HOOD_BACK, -10 - lean, -33 + roundi(drop * 0.67))


func bake() -> Image:
	_atlas = Image.create(SIZE.x * COLUMNS, SIZE.y * 3, false, Image.FORMAT_RGBA8)
	for view in 3:
		for frame in IDLE_FRAMES + WALK_FRAMES:
			_frame(view, frame)
		for phase in GATHER_FRAMES:
			_gather(view, phase)
	return _atlas
