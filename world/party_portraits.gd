extends RefCounted
## Native field pixels. The same slots drive drawing and character-sheet taps.
const SIZE := Vector2(40, 46)
const GAP := 4
const STEP := SIZE.y + GAP
const WELL_HEIGHT := 26
const GRID_MARGIN := 125  # Half the battlefield width, plus 8px of clearance.
const HeroArt := preload("res://actors/hero_art.gd")
const HEALTH_TINT := Color("ed102440")
const HEALTH_EDGE := Color("ff433766")

static var _fighter_backdrop: ImageTexture


static func slot(view: Vector2, index: int, count: int, in_encounter: bool) -> Rect2:
	var middle := floorf(view.y / 2)
	# Keep the task and resting stick clear. Short screens wrap to a new column.
	var rows := maxi(2, floori((view.y - 2 * 84 + GAP) / STEP))
	var column := floori(float(index) / rows)
	var row := index % rows
	var x := 8 + column * (SIZE.x + GAP)
	var group := mini(rows, count - column * rows)
	# The solo Fighter occupies the upper slot of the first pair.
	var y := middle + (row - (maxi(2, group) - 1) * 0.5) * STEP - SIZE.y / 2
	if in_encounter and x + SIZE.x + GRID_MARGIN > view.x / 2:
		# A narrow phone has no side gutter beside the nine-column battlefield.
		# Keep the middle unobstructed and mirror each pair across the grid.
		x = 8 + floori(index / 2.0) * (SIZE.x + GAP)
		y = middle - 90 - SIZE.y if index % 2 == 0 else middle + 90
	return Rect2(Vector2(x, y).floor(), SIZE)


static func fill_height(hp: int, maximum: int) -> int:
	if hp <= 0 or maximum <= 0:
		return 0
	return clampi(roundi(float(WELL_HEIGHT) * hp / maximum), 1, WELL_HEIGHT)


static func _backdrop(size: Vector2i, accent: Color) -> ImageTexture:
	# A few dithered bands of hood color fade to shadow at the edges.
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var light := Vector2(size.x * 0.5, size.y * 0.4)
	for y in size.y:
		for x in size.x:
			var distance := Vector2(x + 0.5, y + 0.5).distance_to(light)
			var band := floorf((distance + (x + y) % 2) / 3.0)
			image.set_pixel(x, y, Color("2d2421").lerp(accent, maxf(0.0, 0.9 - band * 0.14)))
	return ImageTexture.create_from_image(image)


static func draw(hud, rect: Rect2, member) -> void:
	hud._box(rect)
	var well := Rect2(rect.position + Vector2(4, 4), Vector2(SIZE.x - 8, WELL_HEIGHT))
	if not _fighter_backdrop:
		_fighter_backdrop = _backdrop(Vector2i(well.size), HeroArt.PALETTE["p"])
	hud.draw_rect(rect.grow(-4), Color("201a24"))
	hud.draw_texture(_fighter_backdrop, well.position)
	hud._fighter_icon(0, well.get_center())

	# Tint the whole portrait from the bottom up, leaving the frame and HP clear.
	var fill := fill_height(member.hp, member.MAX_HP)
	if fill > 0:
		var red := Rect2(well.position.x, well.end.y - fill, well.size.x, fill)
		hud.draw_rect(red, HEALTH_TINT)
		if fill < WELL_HEIGHT:
			hud.draw_rect(Rect2(red.position, Vector2(red.size.x, 1)), HEALTH_EDGE)
	hud.draw_rect(Rect2(well.position.x, well.end.y, well.size.x, 1), hud.INK)
	var label := Rect2(rect.position + Vector2(0, 31), Vector2(SIZE.x, 11))
	hud._center(label, "%d/%d" % [member.hp, member.MAX_HP], hud.PAPER)
