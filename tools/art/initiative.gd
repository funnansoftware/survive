## Bake two native portrait sizes and the initiative marker.
## godot --headless --path . --script tools/art/initiative.gd
extends SceneTree

const HeroArt := preload("res://actors/hero_art.gd")

# The boar's field palette, with a separate silhouette for the smaller slot.
const COLORS := {
	"x": Color("271e29"), "a": Color("442836"), "b": Color("643541"),
	"c": Color("894936"), "d": Color("ad6039"), "e": Color("d9894e"),
	"f": Color("ffc275"), "p": Color("bf6556"), "s": Color("fa9c75"),
	"g": Color("ffa02c"), "h": Color("fff6c2"), "t": Color("e4ba88"),
	"u": Color("ad836d"),
}
const BOAR := [
	"............xx...x......",
	".......xx..xfx..xdx.....",
	"......xdxxxedxxxedx.....",
	"......xeeefdeddefdx..xx.",
	".....xdefddccddexxxxxex.",
	".....xdeddcbccxxeffeex..",
	"....xdddccbbaxdspbbddx..",
	"....xeeeeddcbxpsppacxx..",
	"...xdefeeefedxbpbacbdxx.",
	"...xedccxxxdcaxbacbbcdx.",
	"..xdccaxghxxacbabbabcxx.",
	".xxddccxxxxbccdbbbaabcx.",
	"xefeeddccbcdeedcxbcabax.",
	"xssssdfedddedccxhcbbabxx",
	"xspsepsdddcccbxhhxabbcbx",
	"xpbpbbpcdbcbbxhhtxbaacax",
	"xpxpxbpcbbxxxhhtuxcbabax",
	"xppbppbxxthhhhtuxcbabaxx",
	".xbppbxxuttttuuxbbabaabx",
	"..xxxxccxxxxxxxcbabbabax",
	".....xddddccbcbbabbbaaxx",
	"......xcbbbaaabbcbbbaaax",
	".......xxxxxaabbbbaabaxx",
	"............xxxxxxxxxx..",
]
const BOAR_SMALL := [
	".........xx.x.....",
	".....xx.xexxdx....",
	".....xdxdeefdx.xx.",
	"....xedefddxxxxex.",
	"....xddcbcxespex..",
	"...xeeedccxppacxx.",
	"...xdcefedxbacbdx.",
	"..xdcaxxxcabbabxx.",
	".xxddxghxbcdbbabcx",
	"xeeedcxxcddcxcbabx",
	"xssseddcccbxhxbaxx",
	"xppppdcbcbxhtxabcx",
	"xpxpxpxxxhhtxcbaax",
	"xpppbxthhttxcbbabx",
	".xxxxbxxxxxbbaabax",
	"....xcddcbbbabbaxx",
	".....xxxaaabbbaabx",
	"........xxxxxxxxx.",
]


const FIGHTER_SMALL := [
	"......xxxxxx......",
	"....xxqhqpppxx....",
	"...xqhqqppppyyx...",
	"..xqqpppppppppyx..",
	"..xppqqqqqqppygx..",
	".xypqxabbbaaqpygx.",
	".xppaabccbabaaygx.",
	".xyxbsrrssrsrxgox.",
	".xyxassttttsaxox..",
	"..xxarxtttxraxox..",
	"...xbrstsstsbox...",
	"....xaattttaox....",
	"...xxwzzwwwvxx....",
	"..xwzwvwwwvvbgx...",
	"xwwvxxavvvabpyx...",
	"xxx.xypxxxppgyx...",
	"....xpybgbpgox....",
	"....xxgxoxgoxx....",
]
const GOLD := {
	"x": Color("211823"), "b": Color("833f27"), "g": Color("eb992d"),
	"y": Color("ffda60"), "w": Color("fff6bd"), "o": Color("c26e26"),
	"l": Color("a5c256"), "m": Color("518044"), "s": Color("264738"),
}
const ARROW := [
	".....xx.....",
	"....xwwx....",
	"...xwyyyx...",
	"..xwyyyygx..",
	".xwyyyygggx.",
	"xxxxwygoxxxx",
	"...xwygox...",
	"...xxxxxx...",
]
const FINIAL := [
	"x....xxx....",
	"xlxxxsmxx...",
	".xmlmxsxbxx.",
	"..xxssxgwygx",
	"....xxbwygbx",
	"..xlmxsxgbx.",
	".xmsxx..xx..",
	".xxx........",
]


func _stamp(sheet: Image, at: Vector2i, rows: Array, colors: Dictionary) -> void:
	for y in rows.size():
		assert(rows[y].length() == rows[0].length())
		for x in rows[y].length():
			var key: String = rows[y][x]
			if key != ".":
				sheet.set_pixel(at.x + x, at.y + y, colors[key])


func _initialize() -> void:
	var sheet := Image.create(72, 24, false, Image.FORMAT_RGBA8)
	_stamp(sheet, Vector2i.ZERO, BOAR, COLORS)
	_stamp(sheet, Vector2i(24, 0), BOAR_SMALL, COLORS)
	_stamp(sheet, Vector2i(42, 0), FIGHTER_SMALL, HeroArt.PALETTE)
	_stamp(sheet, Vector2i(60, 0), ARROW, GOLD)
	_stamp(sheet, Vector2i(60, 8), FINIAL, GOLD)
	var error := sheet.save_png("res://art/ui/initiative.png")
	if error != OK:
		push_error(error_string(error))
	quit(int(error != OK))
