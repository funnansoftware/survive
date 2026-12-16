extends RefCounted
## The field clock and rest menu share one set of native-size sky icons.
const SUN := [
	".......o.......",
	"...o...y...o...",
	"....y.....y....",
	"......ooo......",
	".o..ooyyyoo..o.",
	"..y.oywwwyo.y..",
	"...oywwwywyo...",
	"oy.oywwyyyyo.yo",
	"...oywyyyoyo...",
	"..y.oyyyooo.y..",
	".o..ooyoooo..o.",
	"......ooo......",
	"....y.....y....",
	"...o...y...o...",
	".......o.......",
]
const MOON := [
	".....pp........",
	"...pwwb....w...",
	"..pwwb....pwp..",
	".pwwwb.....w...",
	".pwwpb.........",
	"pwwwpb.........",
	"pwwwppb.......p",
	"pwwwwppb.....pw",
	"pwwwwwppbbbbbwp",
	".pwwwwwwppwwwp.",
	".ppwwwwwwwwwpb.",
	"..bppwwwwwppb..",
	"...bbpppppbb...",
	".....bbbbb.....",
]

static var _sun: ImageTexture
static var _moon: ImageTexture


static func _icon(rows: Array) -> ImageTexture:
	var colors := {p=Color("adbef7"), w=Color("fffadd"), b=Color("6170b6"), o=Color("f98b33"), y=Color("ffd54c")}
	var image := Image.create(15, 16, false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in rows[y].length():
			var pixel: String = rows[y][x]
			if pixel != ".":
				image.set_pixel(x, y + 1, Color("14191f99"))
				image.set_pixel(x, y, colors[pixel])
	return ImageTexture.create_from_image(image)


static func symbol(hud, origin: Vector2, hour: float, tint := Color.WHITE) -> void:
	if not _sun:
		_sun = _icon(SUN)
		_moon = _icon(MOON)
	var time := fposmod(hour, 24.0)
	hud.draw_texture(_moon if time < 6 or time >= 19 else _sun, origin, tint)


static func time_text(hour: float) -> String:
	var minute := floori(hour * 60.0) % (24 * 60)
	return "%02d:%02d" % [minute / 60, minute % 60]


static func sneak_hint(encounter) -> String:
	var exposure: String = encounter.get_parent().daylight.exposure_name()
	var dc: int = encounter.stealth_dc()
	if dc == 0 or encounter.cleared:
		return exposure
	if dc == encounter.HEARING_DC:
		exposure = "Hearing"
	return "%s  DC %d" % [exposure, dc]


static func draw(hud, rect: Rect2, hint: String) -> void:
	var daylight = hud.encounter.get_parent().daylight
	var hour: float = daylight.hour
	var colors: Dictionary = hud._colors
	hud._box(rect)
	# Trim the middle of the goal's vines and keep the native corners.
	var half := rect.grow(8)
	half.size.x /= 2
	hud._vines(half, Rect2(hud.GOAL_VINES.position, half.size))
	half.position.x += half.size.x
	hud._vines(half, Rect2(hud.GOAL_VINES.end - half.size, half.size))
	symbol(hud, rect.position + Vector2(15, 5), hour)
	hud._panel_text(rect.position + Vector2(36, 8), time_text(hour), colors.heading)

	var label := hint if hint else "Day %d" % daylight.day
	var width: float = hud.FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	hud._panel_text(rect.position + Vector2(floorf((rect.size.x - width) / 2), 22), label, colors.body)
