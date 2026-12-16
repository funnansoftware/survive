extends RefCounted
## Native field pixels. The same slots drive drawing and character-sheet taps.
const SIZE := Vector2(40, 46)
const GAP := 4
const STEP := SIZE.y + GAP
const INSET := 4
const WELL_HEIGHT := int(SIZE.y) - 2 * INSET
const GRID_MARGIN := 125  # Half the battlefield width, plus 8px of clearance.
const HeroArt := preload("res://actors/hero_art.gd")
const TRAVELLER := preload("res://art/actors/traveller.tres")
const DAMAGE_TINT := Color("ed102440")
const DAMAGE_EDGE := Color("ff433766")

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
		# Leave four pixels above the action panel for the lower portrait.
		var offset := minf(90, middle - 60 - SIZE.y - 4)
		y = middle - offset - SIZE.y if index % 2 == 0 else middle + offset
	return Rect2(Vector2(x, y).floor(), SIZE)


static func fill_height(hp: int, maximum: int, height := WELL_HEIGHT) -> int:
	if maximum <= 0 or hp >= maximum:
		return 0
	if hp <= 0:
		return height
	var damage := float(maximum - hp) / maximum
	return clampi(roundi(height * damage), 1, height - 1)


static func draw_damage(hud, well: Rect2, hp: int, maximum: int) -> void:
	var fill := fill_height(hp, maximum, int(well.size.y))
	if fill == 0:
		return
	var red := Rect2(well.position.x, well.end.y - fill, well.size.x, fill)
	hud.draw_rect(red, DAMAGE_TINT)
	if fill < well.size.y:
		hud.draw_rect(Rect2(red.position, Vector2(red.size.x, 1)), DAMAGE_EDGE)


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
	var well := rect.grow(-INSET)
	if not _fighter_backdrop:
		_fighter_backdrop = _backdrop(Vector2i(well.size), HeroArt.PALETTE["p"])
	hud.draw_texture(_fighter_backdrop, well.position)

	# Center the hood and crop the trailing scarf inside the frame at native scale.
	var fighter := TRAVELLER.get_frame_texture(&"idle_front", 0)
	var source := Rect2(5, 0, well.size.x, fighter.get_height())
	var target := Rect2(well.position.x, well.end.y - source.size.y, source.size.x, source.size.y)
	hud.draw_texture_rect_region(fighter, target, source)
	# Let the boots fade into shadow under the numbers without a separate text bar.
	for height in [11, 8, 5, 2]:
		hud.draw_rect(Rect2(well.position.x, well.end.y - height, well.size.x, height), Color("14191f22"))

	draw_damage(hud, well, member.hp, member.MAX_HP)

	var label := Rect2(well.position.x, well.end.y - 11, well.size.x, 11)
	var value := "%d/%d" % [member.hp, member.MAX_HP]
	for offset in [Vector2.LEFT, Vector2.UP, Vector2.RIGHT]:
		hud._center(Rect2(label.position + offset, label.size), value, hud.INK)
	hud._center(label, value, hud.PAPER)


const LEG := [
	"..xxxx....",
	".xhyyox...",
	"xhyyoorx..",
	"xyooorrx..",
	"xooorrrx..",
	".xrrrxbxx.",
	"..xxxxhbxx",
	".....xwhbx",
	"......xxwx",
	"........x.",
]
static var _food: ImageTexture


# Four native ten-pixel drumsticks span exactly one portrait. Clip each
# filled icon from the bottom so a partial meal stays visible in the field.
static func draw_food(hud, rect: Rect2, member) -> void:
	if not _food:
		var image := Image.create(10, 10, false, Image.FORMAT_RGBA8)
		var palette := {x=Color("191321"), h=Color("fff2a1"), y=Color("ffbf43"),
			o=Color("e47a21"), r=Color("963418"), b=Color("b67b52"), w=Color("fff9e2")}
		for y in 10:
			for x in 10:
				var c: String = LEG[y][x]
				if c != ".":
					image.set_pixel(x, y, palette[c])
		_food = ImageTexture.create_from_image(image)
	var pos := rect.position + Vector2(0, rect.size.y + 1)
	if hud.encounter.party.size() > 1:
		pos.y = rect.position.y - 11
	var hours: float = member.food_hours
	for i in 4:
		var height := ceili(10 * clampf(hours / 6.0 - i, 0, 1))
		var at := pos + Vector2(i * 10, 0)
		hud.draw_texture(_food, at, Color("554955ef"))
		if height > 0:
			var region := Rect2(0, 10 - height, 10, height)
			hud.draw_texture_rect_region(_food, Rect2(at + region.position, region.size), region,
				Color("ff9976") if member.hungry() else Color.WHITE)
	if member.exhaustion:
		hud._outlined_text(pos + Vector2(2, 20), "Tired %d" % member.exhaustion, Color("ff9c75"))
