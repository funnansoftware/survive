## Tiny layered cutouts for the traveller's atlas. All offsets are native pixels.
extends RefCounted

const SIZE := Vector2i(40, 36)
const FRONT := 0
const SIDE := 1
const BACK := 2
const IDLE_FRAMES := 4
const WALK_FRAMES := 8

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


func bake() -> Image:
	_atlas = Image.create(SIZE.x * (IDLE_FRAMES + WALK_FRAMES), SIZE.y * 3, false, Image.FORMAT_RGBA8)
	for view in 3:
		for frame in IDLE_FRAMES + WALK_FRAMES:
			_frame(view, frame)
	return _atlas
