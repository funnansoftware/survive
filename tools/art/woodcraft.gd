## godot --headless --path . --script tools/art/woodcraft.gd
extends SceneTree

const Art := preload("res://actors/hero_art.gd")
const INK := Color("271e29")
const PALETTE := {
	"x": INK, "a": Color("482c30"), "b": Color("784731"), "c": Color("ad6738"),
	"d": Color("dc9550"), "e": Color("ffc976"), "f": Color("ffe5a7"),
	"1": Color("323142"), "2": Color("4b5267"), "3": Color("697f95"),
	"4": Color("95aeb7"), "5": Color("c6d9cf"), "6": Color("fffadc"),
}

const CELL := Vector2i(72, 64)
const FEET := Vector2i(36, 44)
const SWING := 13
const STRIDE := Art.IDLE_FRAMES + Art.WALK_FRAMES
# The edge faces right. The glove closes over the haft at (4, 14).
const AXE := [
	"...edb......",
	".54def4554..",
	"654deeb4465.",
	"542bec332345",
	".22eea322145",
	"...bde233456",
	"...eeb.1555.",
	"...dcb......",
	"...dcb......",
	"...dcb......",
	"...ecb......",
	"...dcb......",
	"...dcb......",
	"...edb......",
	"...edb......",
	"...dcb......",
	"...eca......",
	"...dbb......",
]

var art := Art.new()


func _initialize() -> void:
	var error := _icons().save_png("res://art/forage/woodcraft.png")
	if error == OK:
		error = _sheet().save_png("res://art/actors/woodcutter.png")
	if error != OK:
		push_error(error_string(error))
	quit(int(error != OK))


func _stamp(rows: Array, offset: Vector2i) -> void:
	for outline in [true, false]:
		for y in rows.size():
			for x in rows[y].length():
				var key: String = rows[y][x]
				if key == ".":
					continue
				var point := offset + Vector2i(x, y)
				if outline:
					for direction in [Vector2i.RIGHT, Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN]:
						art._atlas.set_pixelv(point + direction, INK)
				else:
					art._atlas.set_pixelv(point, PALETTE[key])


func _icons() -> Image:
	art._atlas = Image.create(48, 40, false, Image.FORMAT_RGBA8)
	_stamp([
		"..........6554...db..",
		".........65433e.dec..",
		"........55432ffdbcb..",
		"........4432defcfda..",
		"........332cefdfeca..",
		".........1ddbebdf454.",
		"..........bdacec45554",
		".........efdbba354444",
		"........ccceeba343234",
		"........edbcba2332245",
		".......edba..22312254",
		"......edba...1122356.",
		".....edba....122455..",
		"....edba.....14556...",
		"...edba......556.....",
		"..edba...............",
		".edbb................",
		"dddb.................",
		"febb.................",
		".da..................",
	], Vector2i(2, 2))
	for p in [Vector2i(25, 8), Vector2i(33, 8), Vector2i(29, 2)]:
		_stamp([
			"........dee..", "......eedcdd.", "....edbaabccb", "..edcbccdcccb",
			".effedcdbabaa", "efddfeedccbaa", "edcddebbaaa..", "dceedcba.....",
			"dccdeca......", ".cedcb.......", "..cba........",
		], p)
	_stamp([
		"......654.dd.", ".....543fdba.", ".....432efec.", "......1edce54",
		"......ceba344", ".....edcd2235", "....dbca.2356", "...edb...145.",
		"..edb....55..", ".edb.........", "ddb..........", "fe...........",
	], Vector2i(1, 26))
	for p in [Vector2i(17, 30), Vector2i(22, 30), Vector2i(19, 27)]:
		_stamp([".....edc.", "...edcccb", ".feedbbba", "edfedca..", "dcedba...", ".dca....."], p)
	return art._atlas


func _sheet() -> Image:
	var columns := STRIDE * 2 + SWING
	art._atlas = Image.create(CELL.x * columns, CELL.y * 4, false, Image.FORMAT_RGBA8)
	var strides := [Art.new().bake(), Art.new().bake_stealth()]
	for view in 3:
		for column in columns:
			var cell := Vector2i(column, view) * CELL
			art._origin = cell + FEET
			if column < STRIDE * 2:
				var frame := column % STRIDE
				var low := column >= STRIDE
				var source := Rect2i(Vector2i(frame, view) * Art.SIZE, Art.SIZE)
				var top := art._origin - Vector2i(Art.SIZE.x >> 1, Art.SIZE.y)
				art._atlas.blit_rect(strides[int(low)], source, top)
				_carry(view, frame, low)
			else:
				_chop(view, column - STRIDE * 2)
			if view == Art.SIDE:
				var mirrored := art._atlas.get_region(Rect2i(cell, CELL))
				mirrored.flip_x()
				art._atlas.blit_rect(mirrored, Rect2i(Vector2i.ZERO, CELL), Vector2i(cell.x, CELL.y * 3))
	return art._atlas


func _carry(view: int, frame: int, low: bool) -> void:
	# Follow the wrist independently of the two-foot stride and idle breathing.
	var walking := frame >= Art.IDLE_FRAMES
	var phase := frame - Art.IDLE_FRAMES
	var lift := int(frame == 1)
	var swing := 0
	if walking:
		lift = int(phase % 4 == 2) if low else [0, 1, 2, 1][phase % 4]
		swing = [4, 3, 0, -3, -4, -3, 0, 3][phase]
	if view == Art.SIDE:
		var grip_x: int = 1 - swing
		if low:
			grip_x = 3 - ([7, 4, 0, -4, -7, -4, 0, 4][phase] if walking else 4)
		_axe(Vector2i(grip_x, (-5 if low else -9) - lift), -18 + swing * 2)
	else:
		var side := 1 if view == Art.BACK else -1
		var x := (11 if low else 8) * side + signi(swing)
		var y := (-7 if low else -9 + side * signi(swing)) - lift
		_axe(Vector2i(x, y), -90 + 52 * side + swing, side)


func _chop(view: int, i: int) -> void:
	# Weight loads onto the rear boot, then drives down into the cut on frame 7.
	var shift: int = [0, -1, -2, -3, -3, -2, 1, 5, 6, 5, 3, 1, 0][i]
	var dip: int = [0, 1, 1, 0, -1, -2, -1, 3, 5, 4, 3, 1, 0][i]
	var step: int = [0, 2, 3, 4, 4, 4, 5, 5, 5, 4, 3, 2, 0][i]
	var tail: int = [1, 0, 0, 1, 2, 2, 2, 2, 1, 0, 0, 1, 1][i]
	var lean := roundi(shift * 0.6)
	var belt := -18 + roundi(dip * 0.6)
	var head := -33 + dip
	var grip: Vector2i
	var degrees: int
	if i >= 5 and i <= 8:
		_sweep(view, i - 5)
	if view == Art.SIDE:
		art._stamp(Art.BOOT_SIDE, -4, -10, true, false, -step)
		art._stamp(Art.BOOT_SIDE, -4, -10, false, false, step)
		art._stamp(Art.SLEEVE, lean + 1, belt, true, true, 2)
		art._stamp(Art.COAT, lean - 6, belt, false, false, -lean)
		art._stamp(Art.PACK, lean - 11, belt, false, false, -lean)
		art._stamp(Art.TAILS[tail], shift - 19, head + 15)
		art._stamp(Art.SCARF, shift - 7, head + 15)
		art._stamp(Art.BOW_SIDE if dip > 2 else Art.HOOD_SIDE, shift - 10, head)
		grip = Vector2i([1, 3, 2, -2, -6, -2, 7, 13, 14, 12, 9, 5, 1][i],
			[-10, -11, -16, -22, -25, -26, -23, -13, -11, -10, -9, -9, -10][i])
		degrees = [-20, -53, -94, -124, -137, -118, -71, -17, -13, -17, -18, -19, -20][i]
		_arm(Vector2i(lean, belt + 3), grip)
		_axe(grip, degrees)
		return

	var front := view == Art.FRONT
	var side := -1 if front else 1
	shift = -lean * side
	grip = Vector2i([8, 10, 12, 13, 14, 13, 10, 4, 3, 4, 6, 7, 8][i] * side,
		[-9, -11, -13, -17, -19, -16, -9, -3, -2, -3, -5, -7, -9][i])
	degrees = [-142, -131, -105, -84, -70, -122, -192, -256, -264, -258, -227, -186, -142][i]
	art._stamp(Art.BOOT, -7, -10, false, false, -step)
	art._stamp(Art.BOOT, 1, -10, false, false, step)
	art._stamp(Art.TAILS[tail], -17 + shift, head + 15)
	art._stamp(Art.COAT, shift - 7, belt)
	art._stamp(Art.SLEEVE, shift + (5 if front else -10), belt + 1, false, front, -side)
	var joint := Vector2i(shift + 6 * side, belt + 3)
	if front:
		art._stamp(Art.BOW_FRONT if dip > 2 else Art.HOOD_FRONT, shift - 9, head)
		art._stamp(Art.SCARF, shift - 7, head + 16)
		_arm(joint, grip)
		_axe(grip, degrees, -1)
	else:
		grip.y = [-9, -10, -10, -11, -12, -16, -20, -24, -23, -21, -16, -11, -9][i]
		degrees = [-38, 3, 31, 56, 58, 10, -44, -95, -100, -93, -62, -39, -38][i]
		_arm(joint, grip)
		_axe(grip, degrees, -1 if i in [5, 6, 7, 8, 9] else 1)
		art._stamp(Art.SCARF, shift - 7, head + 15)
		art._stamp(Art.PACK, shift - 6, belt)
		art._stamp(Art.HOOD_BACK, shift - 10, head)


func _sweep(view: int, frame: int) -> void:
	# Two tapered streaks trace the fast part of the arc behind the stone head.
	var pivot := Vector2(-2 if view == Art.SIDE else 0, -12)
	var radius: int = [23, 27, 25][view]
	var angle: int = [[-146, -200, -255, -260], [-96, -49, -5, 3], [-9, -44, -87, -92]][view][frame]
	var length: int = [19, 46, 65, 24][frame]
	for t in length:
		var axis := Vector2.from_angle(deg_to_rad(angle + t * (-1 if view == Art.SIDE else 1)))
		var color := Color("fff7c6", (1.0 - t / float(length)) * (0.4 if frame == 3 else 0.85))
		for distance in [radius, radius - (1 if t * 2 < length else 0), radius - 4]:
			art._atlas.set_pixelv(art._origin + Vector2i((pivot + axis * distance).round()), color)


func _arm(joint: Vector2i, grip: Vector2i) -> void:
	for layer in 3:
		var radius := 3 - layer
		var color: Color = [INK, Art.PALETTE.y, Art.PALETTE.p][layer]
		for i in 17:
			var point := Vector2(joint).lerp(grip, i / 16.0).round()
			for y in range(-radius, radius + 1):
				for x in range(-radius, radius + 1):
					if absi(x) + absi(y) <= radius:
						art._atlas.set_pixelv(art._origin + Vector2i(point) + Vector2i(x, y), color)


func _axe(grip: Vector2i, degrees: float, side := 1) -> void:
	var angle := deg_to_rad(-degrees - 90)
	var pixels: Array[String] = []
	for y in range(-17, 18):
		var row := ""
		for x in range(-17, 18):
			var uv := Vector2i(Vector2(x, y).rotated(angle).round())
			uv = Vector2i(4 + side * uv.x, 14 + uv.y)
			row += AXE[uv.y][uv.x] if Rect2i(0, 0, 12, 18).has_point(uv) else "."
		pixels.append(row)
	_stamp(pixels, art._origin + grip - Vector2i(17, 17))
	art._stamp(Art.CLOSED_GLOVE, grip.x - 3, grip.y - 2)
