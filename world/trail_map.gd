extends RefCounted
## A pocket atlas at the same pixel scale as the pack. Keep the terrain layer
## separate from dynamic markers so only the first visit samples the field.
const Item := preload("res://world/inventory.gd").Item
const Regions := preload("res://world/regions.gd")
const SIZE := Vector2i(190, 88)
const ROAD := [
	Vector2(0,405), Vector2(140,391), Vector2(360,488), Vector2(500,523),
	Vector2(720,450), Vector2(920,390), Vector2(1140,452), Vector2(1440,315),
	Vector2(1500,300), Vector2(1700,390), Vector2(1880,465), Vector2(2080,405),
	Vector2(2800,405),
]
const MEADOW := ["475236", "687438", "8c9346", "b1ae59", "cebc6e"]
const WOOD := ["19332c", "204433", "33583a", "456c3e", "668649"]
const FEN := ["22483b", "305c46", "4b7651", "699455", "9cb56c"]
const WATER := ["153e48", "1a555c", "276e72", "42888a", "73b3a1"]

# Tiny native map symbols, shared by the map and its key.
const PAINT := {
	x="181a24", b="683b2c", o="bb7132", g="f6ba50", y="fff099", w="fff9e0",
	r="ed4431", f="ff7c36", u="517f9b", a="a3e5ee", t="184032", m="387549",
	l="91b950", h="c4d362", s="132d2a", d="20514a", e="50885c", n="9ac878",
}
const GLYPHS := {
	compass=[
		".....xxxxx.....", "...xxgyyggxx...", "..xygobbbogox..", ".xyobxxwxxboxx.",
		".xgbxxfrxxxbgx.", "xgoxxxfrxxxxbox", "xybxxwfrbxxxxox", "xybwarrgyuuwbox",
		"xgbxxxuawxxxbxx", "xgoxxxuaxxxxbox", ".xobxxuaxxxbox.", ".xgobxxwxxboxx.",
		"..xogobbbogox..", "...xxoggogxx...", ".....xxxxx.....",
	],
	you=[
		"...xxxxx...", "..xwwwwwx..", ".xwgggggwx.", "xwgfffffgwx", "xwgfrxrfgwx",
		"xwfrxxxrfwx", "xyfrbxbrfyx", ".xyfrrrfyx.", "..xyfrfyx..", "...xyfyx...",
		"....xyx....", ".....x.....",
	],
	camp=[
		".....x.....", "....xrx....", "....xfrx...", "..xxrffx...", "..xrfyfxx..",
		".xrffyyfrx.", ".xffywyfrx.", "..xfyyffx..", ".xbxxxrxbx.", "xbogbbbgobx",
		".xxbbobbxx.", "...xxbxx...", ".....x.....",
	],
	house=[
		".....x..xx...", "....xrx.xx...", "...xrfrxxx...", "..xrfffrxx...",
		".xrfffffrx...", "xrrrrrrrrrx..", "xxbbbbbbbxx..", ".xgyyxbogx...",
		".xgyyxboxx...", ".xgggxbogx...", ".xxxxxxxxx...",
	],
	bridge=[
		".xx.......xx.", "xgwx.....xgwx", "xobxxxxxxxobx", "xoggogggoggox", "xobbobbbobbxx",
		"xggogggggoggx", "xobxxxxxxxobx", ".xx.aaaaa.xx.", "....uuuuu....",
	],
	beacon=[
		"....xxx....", "...xwwwx...", "..xwaawwx..", ".xxuaaauxx.", "xgggggggggx",
		".xxbbbobxx.", "...xgbox...", "...xobbox..", "..xggbbbx..", ".xggooooox.",
		".xxxxxxxxx.",
	],
	oak=["..ss...", ".slhss.", "shllmls", "smmmlms", ".stmmts", "..stss.", "...b..."],
	fir=["...s...", "..sns..", "..ses..", ".sneds.", "..sds..", ".snees.", "sneedds", ".ssdss.", "...b..."],
	willow=["..sss..", ".snles.", "snneees", "sedemds", "s.dbd.s", "s..b..s", "...b..."],
}

static var _atlas := {}
static var _terrain: ImageTexture


static func _icon(key: String) -> ImageTexture:
	if not _atlas.has(key):
		var pixels: Array = GLYPHS[key]
		var image := Image.create(pixels[0].length(), pixels.size(), false, Image.FORMAT_RGBA8)
		for y in pixels.size():
			for x in pixels[y].length():
				var code: String = pixels[y][x]
				if code != ".":
					image.set_pixel(x, y, Color(PAINT[code]))
		_atlas[key] = ImageTexture.create_from_image(image)
	return _atlas[key]


static func _stamp(hud, key: String, at: Vector2) -> void:
	var symbol := _icon(key)
	hud.draw_texture(symbol, at.round() - (symbol.get_size() * 0.5).floor())


static func draw_compass(hud, clock: Rect2, hint: String) -> void:
	_stamp(hud, "compass", clock.position + Vector2(1, 12))
	var key: String = hud._hint("T", "R3")
	if key and not hint:
		hud._outlined_text(clock.position + Vector2(7, 30), key, hud.GOLD)


static func _project(feet: Vector2, bounds: Vector2) -> Vector2:
	return (feet / bounds * Vector2(SIZE - Vector2i.ONE)).round()


static func _paint(field) -> ImageTexture:
	var map := Image.create(SIZE.x, SIZE.y, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 824
	var scale: Vector2 = field.size / Vector2(SIZE)
	for y in SIZE.y:
		for x in SIZE.x:
			var world := (Vector2(x, y) + Vector2(0.5, 0.5)) * scale
			var edge := world.x + sin(y * 0.27) * 57 + rng.randf_range(-18, 18)
			var palette := MEADOW if edge < Regions.WOOD else (WOOD if edge < Regions.FEN else FEN)
			var light := sin(x * 0.16 + y * 0.3) + cos(x * 0.27 - y * 0.17)
			if field.rain.is_wet(world):
				palette = WATER
				light = sin(x * 0.29 + y * 1.5) + cos(y * 0.85)
			var value := clampi(roundi(2 + light * 0.67 + rng.randf_range(-0.7, 0.7)), 0, 4)
			map.set_pixel(x, y, Color(palette[value]))
	# A dark bank and gold dashes keep the winding road visible on water.
	for i in range(1, ROAD.size()):
		var start := _project(ROAD[i - 1], field.size)
		var end := _project(ROAD[i], field.size)
		for x in range(start.x, end.x):
			if x >= SIZE.x:
				break
			var y := roundi(lerpf(start.y, end.y, inverse_lerp(start.x, end.x, x)))
			map.fill_rect(Rect2i(x, y - 2, 1, 5), Color("44332d"))
			map.fill_rect(Rect2i(x, y - 1, 1, 3), Color("af6939"))
			if x % 5 < 3:
				map.set_pixel(x, y, Color("fff5a9"))
	return ImageTexture.create_from_image(map)


static func _draw_chart(hud, origin: Vector2, field) -> void:
	if not _terrain:
		_terrain = _paint(field)
	hud.draw_rect(Rect2(origin, SIZE).grow(2), Color("b47734"))
	hud.draw_rect(Rect2(origin, SIZE).grow(1), hud.INK)
	hud.draw_texture(_terrain, origin)
	for tree in field.get_node("Scenery").trees:
		var key: String = ["oak", "fir", "willow"][Regions.region_at(tree.position)]
		var place := _project(tree.position, field.size)
		_stamp(hud, key, origin + place.clamp(Vector2(3, 7), Vector2(SIZE - Vector2i(4, 1))) - Vector2(0, 3))
	hud._outlined_text(origin + Vector2(8, 10), "N", hud.PAPER)
	_stamp(hud, "compass", origin + Vector2(10, 21))
	var here := _project(field.player.position, field.size)
	var house := _project(field.home.CENTER, field.size)
	_stamp(hud, "house", origin + house)
	var near_landmark := here.distance_to(house) < 8
	for point: Vector2 in field.gathering.camp_sites:
		var camp := _project(point, field.size)
		_stamp(hud, "camp", origin + camp)
		if here.distance_to(camp) < 8:
			near_landmark = true
	var bridge := origin + _project(Regions.CROSSING, field.size)
	var beacon := origin + _project(Regions.HEARTH, field.size)
	_stamp(hud, "bridge", bridge)
	_stamp(hud, "beacon", beacon)
	if field.trail.lit:
		_stamp(hud, "camp", beacon - Vector2(0, 9))
	else:
		var target := beacon if field.trail.repaired else bridge
		hud._outlined_text(target + Vector2(-2, -9), "!", hud.GOLD)
	# Raise the pointer over the marker while standing at a campsite or crossing.
	if (origin + here).distance_to(bridge) < 8 or (origin + here).distance_to(beacon) < 8:
		near_landmark = true
	var pin := here - Vector2(0, 16 if near_landmark else 5)
	_stamp(hud, "you", origin + pin.clamp(Vector2(5, 6), Vector2(SIZE - Vector2i(6, 6))))


static func _goal(hud, p: Vector2, field) -> void:
	if field.home.show_goal() or (field.home.complete and field.trail.lit):
		_stamp(hud, "house", p + Vector2(23, 190))
		var title := "Homestead restored" if field.home.complete else "Rebuild the homestead"
		hud._panel_text(p + Vector2(36, 185), title, hud._colors.heading)
		hud._panel_text(p + Vector2(17, 205), "North of Rainfield crossroads.", hud._colors.body)
		return
	var title := "Repair the fen crossing"
	var note := "Chop a tree for 2 timber."
	var key := "bridge"
	var count: int = field.gathering.pack.count(Item.TIMBER)
	if field.trail.lit:
		key = "camp"
		title = "Beacon lit"
		note = "The beacon is now a campsite."
	elif field.trail.repaired:
		key = "beacon"
		title = "Light the fen beacon"
		note = "Cross the bridge and head east."
	elif count >= 2:
		note = "Take the east road to the bridge."
	_stamp(hud, key, p + Vector2(23, 190))
	hud._panel_text(p + Vector2(36, 185), title, hud._colors.ready if field.trail.lit else hud._colors.heading)
	if not field.trail.repaired:
		hud._image(Item.TIMBER, p + Vector2(163, 190), true)
		hud._panel_text(p + Vector2(175, 185), "%d/2" % mini(2, count), hud._colors.ready if count >= 2 else hud._colors.body)
	hud._panel_text(p + Vector2(17, 205), note, hud._colors.body)


static func draw(hud, p: Vector2) -> void:
	var field = hud.encounter.get_parent()
	var region: String = Regions.region_name(field.player.position)
	_stamp(hud, "compass", p + Vector2(22, 18))
	hud._panel_text(p + Vector2(36, 13), "Trail map", hud._colors.heading)
	hud._panel_text(p + Vector2(108, 13), region, hud._colors.ready)
	for i in Regions.REGIONS.size():
		var label: String = Regions.REGIONS[i]
		var width: float = hud.FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var center: float = [48, 115, 173][i]
		hud._panel_text(p + Vector2(center - floorf(width / 2), 35), label,
			hud._colors.heading if label == region else hud._colors.muted)
	_draw_chart(hud, p + Vector2(13, 52), field)
	var labels := ["You", "Camp", "Home", "Bridge", "Beacon"]
	for i in labels.size():
		var at := p + Vector2([26, 64, 105, 147, 188][i], 151)
		_stamp(hud, ["you", "camp", "house", "bridge", "beacon"][i], at)
		var label_width: float = hud.FONT.get_string_size(labels[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		hud._panel_text(at + Vector2(-floorf(label_width / 2), 8), labels[i], hud._colors.body)
	hud.draw_rect(Rect2(p + Vector2(15, 172), Vector2(186, 1)), hud._colors.line)
	_goal(hud, p, field)
