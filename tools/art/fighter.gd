## Bake from the same layered cutouts as the explorer. Each frame has room for
## both the overhead glint and the foreground arc, with the feet at (36,44).
## godot --headless --path . --script tools/art/fighter.gd
extends SceneTree

const Art := preload("res://actors/hero_art.gd")
const CELL := Vector2i(72, 64)
const ACTIONS := {"guard": 4, "attack": 10, "hurt": 5, "heal": 8, "down": 6}
const STEEL := ["283042", "405975", "6395af", "99d9e4", "e5fffd", "ffffff"]
const GOLD := ["633634", "ad6738", "dc9550", "f5ba51", "ffda74", "ffe5a7", "fff6d3"]
const MINT := ["133540", "1f665a", "38926a", "67cb84", "9efaab", "faffc0"]
const INK := Color("271e29")
const SIDE := Art.SIDE
const BACK := Art.BACK
const FRONT := Art.FRONT

var art := Art.new()


func _initialize() -> void:
	var error := _icons().save_png("res://art/ui/fighter.png")
	if error == OK:
		error = _sheet().save_png("res://art/actors/fighter.png")
	if error != OK:
		push_error(error_string(error))
	quit(int(error != OK))


func _icons() -> Image:
	art._atlas = Image.create(136, 24, false, Image.FORMAT_RGBA8)
	art._origin = Vector2i.ZERO
	art._stamp(Art.COAT.slice(0, 6), 5, 18)
	art._stamp(Art.TAILS[0], 0, 16)
	art._stamp(Art.HOOD_FRONT, 2, 0)
	art._stamp(Art.SCARF, 4, 16)
	_icon(0, [
		"............45", ".....4.....453", ".....5....4542", "....354..4542.",
		"..3455544542..", "....3544542...", ".....54542....", "....4542......",
		"...4542....5..", "..4532....454.", ".4532....34543", ".532.......5..",
		"432........4..", "32............",
	], STEEL)
	_icon(1, [
		"...........55.", "..333.....4554", ".45533..455555", "4554333.455555",
		"4543332...4554", "43333322...55.", "4333322222221.", ".333322222211.",
		".23322222211..", "..222222211...", "...2222211....", "....22211.....",
		".....211......", "......1.......",
	], ["5b1f39", "882039", "c82f42", "fb503e", "ff926a", "ffffdb"])
	_icon(2, [
		".........44455", ".......3444553", ".....234445532", ".....34445432.",
		"....344454322.", "....244543....", "..2.2454322...", "..32454321....",
		".232543.......", ".2244321......", ".243211.......", ".432..........",
		"43............", "3.............",
	], STEEL)
	_icon(3, [
		".555555555554.", ".433333333332.", "..4........2..", "..5444444443..",
		"...43333332...", "....533332....", ".....4322.....", ".....4232.....",
		"....4..3.2....", "...4...4..2...", "..5...455..2..", "..4.44444443..",
		".544444444443.", ".222222222221.",
	], GOLD)
	_icon(4, [
		"555554........", ".554444..232..", "...54443.321..", ".554443.111...",
		"...5443.331...", ".....43.321...", "...544.3321...", ".....3.3221...",
		".....1333211..", "....122221221.", "....1233324443", "....1222222221",
		"....111..11111", "..............",
	], ["381e2f", "744030", "b06535", "f0aa4a", "ffe19a", "fffee3"])
	_icon(5, [
		".........4.4..", "........54.44.", ".......543.433", ".......543.433",
		".......433.332", "........22.22.", "....4.........", "...54.4..2...2",
		"..543.43......", ".5433.43......", ".433.332......", ".332.22.......",
		"..............", "2.....2.......",
	], GOLD)
	_icon(6, [
		"......55......", "....554455....", "..5544553355..", "55445533553355",
		"54553533525535", "54435333352225", "54453333335225", "54353333335225",
		"54533333333525", "55555555555555", "45254222225254", "..4525222524..",
		"....425552....", "......44......",
	], ["422845", "533a66", "483569", "7252a5", "a282e0", "ffebb8"])
	return art._atlas


func _icon(index: int, rows: Array, palette: Array) -> void:
	var origin := Vector2i(25 + index * 16, 1)
	for outline in [true, false]:
		for y in rows.size():
			for x in rows[y].length():
				var c: String = rows[y][x]
				if c == ".":
					continue
				var point := origin + Vector2i(x, y)
				if outline:
					for d in [Vector2i.RIGHT, Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN]:
						art._atlas.set_pixelv(point + d, INK)
				else:
					art._atlas.set_pixelv(point, Color(palette[c.to_int()]))


func _sheet() -> Image:
	var columns := 0
	for n: int in ACTIONS.values():
		columns += n
	art._atlas = Image.create(CELL.x * columns, CELL.y * 4, false, Image.FORMAT_RGBA8)
	for view in 3:
		var column := 0
		for action: String in ACTIONS:
			for frame in ACTIONS[action]:
				var start := Vector2i(column, view) * CELL
				art._origin = start + Vector2i(36, 44)
				_frame(view, action, frame)
				if view == SIDE:
					var left := art._atlas.get_region(Rect2i(start, CELL))
					left.flip_x()
					art._atlas.blit_rect(left, Rect2i(Vector2i.ZERO, CELL), Vector2i(start.x, 3 * CELL.y))
				column += 1
	return art._atlas


func _frame(view: int, action: String, i: int) -> void:
	var shift := 0
	var dip := 0
	var step := 2
	var scarf := 0
	var angle := 144.0 if view == FRONT else (-38.0 if view == SIDE else -45.0)
	var pivot := Vector2(0, -13)
	var grip := Vector2(-9, -10) if view == FRONT else Vector2(10, -11)
	match action:
		"guard":
			dip = [0, -1, -1, 0][i]
			scarf = [1, 2, 1, 0][i]
			grip.y += dip
		"attack":
			# Coil, push off the rear boot, then compress through contact.
			shift = [0, -2, -3, -1, 3, 6, 7, 5, 2, 0][i]
			dip = [0, 1, 2, -1, -2, 1, 3, 3, 1, 0][i]
			step = [2, 3, 4, 5, 6, 6, 6, 5, 3, 2][i]
			scarf = [0, 0, 0, 1, 2, 2, 2, 1, 1, 0][i]
			if view == SIDE:
				angle = [-38, -91, -117, -90, -47, -8, 25, 34, -8, -38][i]
				pivot = Vector2(shift + 1, -14 + dip)
			else:
				angle = [144, 170, 190, 157, 115, 74, 34, 16, 81, 144][i]
				shift = [0, -2, -3, -2, 0, 3, 3, 2, 1, 0][i]
				pivot = Vector2(shift, -10 + dip)
				if view == BACK:
					angle = 180 + angle
					pivot.y -= 6
			grip = pivot + Vector2.from_angle(deg_to_rad(angle)) * 9
		"hurt":
			shift = [-1, -5, -4, -2, 0][i]
			dip = [0, 3, 4, 1, 0][i]
			scarf = 2
		"heal":
			dip = [1, 3, 2, 0, -2, -2, -1, 0][i]
			scarf = 2 if i in [3, 4, 5] else 1
		"down":
			dip = [1, 4, 7, 11, 15, 17][i]
			shift = [-1, -3, -5, -7, -10, -11][i]
			if i >= 3:
				_collapsed(view, shift, dip)
				return
	var armed := action in ["guard", "attack"]
	if action == "attack" and i in [4, 5, 6, 7]:
		_sweep(pivot, angle, view, i)
	if view == BACK and armed:
		_blade(grip, angle)
	_body(view, shift, dip, step, scarf, armed)
	if armed:
		if view != BACK:
			var joint := Vector2(shift, -14 + dip)
			if view == FRONT:
				joint.x += clampf(grip.x, -6, 6)
			_stroke(joint, grip, 3, INK)
			_stroke(joint, grip, 2, Color("e68810"))
			_stroke(joint + Vector2.UP, grip + Vector2.UP, 1, Color("ffcb26"))
			_blade(grip, angle)
		if action == "attack" and i in [4, 5, 6]:
			_glint(grip + Vector2.from_angle(deg_to_rad(angle)) * 15, 3, STEEL)
	elif action == "heal":
		for j in 3:
			var t := (i + j * 3) % 8
			if t in [0, 7]:
				continue
			_glint(Vector2([-13, 10, 1][j], -5 - t * 5), 2 + int(t in [3, 4]), MINT)
	elif action == "hurt" and i in [1, 2]:
		for j in [-1, 0, 1]:
			var offset := Vector2(1, j * 0.65) * (10 + 3 * i)
			_stroke(Vector2(0, -18) + offset, Vector2(0, -18) + offset * 1.25, 0, Color("ffe7a1"))


func _body(view: int, shift: int, dip: int, step: int, scarf: int, armed: bool) -> void:
	var head := -33 + dip
	var belt := -18 + roundi(dip * 0.55)
	var lean := roundi(shift * 0.6)
	var bow := dip >= 3
	if view == SIDE:
		art._stamp(Art.BOOT_SIDE, -4, -10, true, false, -step)
		art._stamp(Art.BOOT_SIDE, -4, -10, false, false, step)
		art._stamp(Art.SLEEVE, 1 + lean, belt, true, true, 2)
		art._stamp(Art.COAT, -6 + lean, belt, false, false, -lean)
		art._stamp(Art.PACK, -11 + lean, belt, false, false, -lean)
		if not armed:
			art._stamp(Art.SLEEVE, -2 + lean, belt + 1, false, false, 2)
		art._stamp(Art.TAILS[scarf], -19 + shift, head + 16)
		art._stamp(Art.SCARF, -7 + shift, head + 15)
		art._stamp(Art.BOW_SIDE if bow else Art.HOOD_SIDE, -10 + shift, head)
	else:
		art._stamp(Art.BOOT, -7, -10, false, false, -step + 1)
		art._stamp(Art.BOOT, 1, -10, false, false, step - 1)
		art._stamp(Art.TAILS[scarf], -17 + shift, head + 15)
		art._stamp(Art.COAT, -7 + lean, belt)
		art._stamp(Art.SLEEVE, 5 + lean, belt + 1, false, true, 1)
		art._stamp(Art.SLEEVE, -10 + lean, belt + 1, false, false, -1)
		if view == FRONT:
			art._stamp(Art.BOW_FRONT if bow else Art.HOOD_FRONT, -9 + shift, head)
			art._stamp(Art.SCARF, -7 + shift, head + 16)
		else:
			art._stamp(Art.SCARF, -7 + shift, head + 15)
			art._stamp(Art.PACK, -6 + lean, belt)
			art._stamp(Art.HOOD_BACK, -10 + shift, head)


func _collapsed(view: int, shift: int, dip: int) -> void:
	# Turn the figure onto its side, keeping the ground contact fixed.
	art._stamp(Art.BOOT_SIDE, 3, -10, true, false, 4)
	art._stamp(Art.BOOT_SIDE, 6, -9, false, false, 2)
	art._stamp(Art.COAT, -6, -13)
	art._stamp(Art.SLEEVE, -1, -10, false, false, 4)
	art._stamp(Art.SCARF, -10, -10)
	var hood := Art.HOOD_SIDE if view == SIDE else Art.HOOD_FRONT
	if view == BACK:
		hood = Art.HOOD_BACK
	for y in hood.size():
		for x in hood[y].length():
			var key: String = hood[y][x]
			if key != ".":
				art._atlas.set_pixelv(art._origin + Vector2i(shift + y - 8, -37 + dip - x + 19), Art.PALETTE[key])


func _stroke(a: Vector2, b: Vector2, radius: int, color: Color) -> void:
	var count := maxi(1, ceili(a.distance_to(b) * 1.5))
	for i in count + 1:
		var p := art._origin + Vector2i(a.lerp(b, float(i) / count).round())
		for dy in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if absi(dx) + absi(dy) <= radius:
					art._atlas.set_pixelv(p + Vector2i(dx, dy), color)


func _blade(grip: Vector2, angle: float) -> void:
	var axis := Vector2.from_angle(deg_to_rad(angle))
	var edge := axis.orthogonal()
	var base := grip + axis * 3
	var tip := grip + axis * 16
	_stroke(grip - axis * 3, tip, 1, INK)
	_stroke(base, tip - axis * 3, 2, INK)
	_stroke(base, tip - axis * 3, 1, Color(STEEL[2]))
	_stroke(base, tip - axis, 0, Color(STEEL[4]))
	_stroke(base - edge * 3, base + edge * 3, 1, INK)
	_stroke(base - edge * 3, base + edge * 3, 0, Color(GOLD[4]))
	art._stamp(Art.CLOSED_GLOVE, roundi(grip.x) - 3, roundi(grip.y) - 2)


func _sweep(pivot: Vector2, angle: float, view: int, i: int) -> void:
	var sign_value := 1 if view == SIDE else -1
	for t in 58:
		var axis := Vector2.from_angle(deg_to_rad(angle - sign_value * t))
		var color := Color(STEEL[4] if t < 18 else STEEL[2])
		color.a = (1.0 - t / 58.0) * (0.5 if i == 7 else 1.0)
		_stroke(pivot + axis * (22.0 + 3 * t / 58.0), pivot + axis * 25, 0, color)


func _glint(point: Vector2, radius: int, palette: Array) -> void:
	for dir in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		_stroke(point, point + dir * radius, 0, Color(palette[3]))
	_stroke(point, point, 1, Color(palette[5]))
