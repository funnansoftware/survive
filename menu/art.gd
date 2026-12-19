extends RefCounted
## The title uses a three-pixel grid with one-pixel highlights and a dark rim.
const LETTERS := {
	S=[".######.", "########", "##....##", "##......", ".######.", "..######", "......##", "##....##", "########", ".######."],
	U=["###..###", "##....##", "##....##", "##....##", "##....##", "##....##", "##....##", "##....##", "########", ".######."],
	R=["#######.", "########", "##....##", "##....##", "#######.", "######..", "##..##..", "##...##.", "##....##", "###...##"],
	V=["###..###", "##....##", "##....##", "##....##", "##....##", ".##..##.", ".##..##.", "..####..", "..####..", "...##..."],
	I=["####", "####", ".##.", ".##.", ".##.", ".##.", ".##.", ".##.", "####", "####"],
	E=["########", "########", "##....##", "##......", "######..", "######..", "##......", "##....##", "########", "########"],
}
const FRAMES := preload("res://art/ui/frames.png")
const VINES := preload("res://art/ui/vines.png")
const FIGHTER := preload("res://art/ui/fighter.png")
const COMPASS := preload("res://world/trail_map.gd")
const CAMP := preload("res://world/campfire.gd")
const EXIT := [
	"..xxxxxxxxxx....", "..xhhhhhhhmx....", "..xonnnnnnmx....", "..xommmmmmmx....",
	"..xomkkkkkmx....", "..xomkkkxxx.x...", "..xomkkkxwsxx...", "..xoxxxxxwysxx..",
	"..xoxhwwwyyyyfx.", "..xoxsoooooonxx.", "..xoxxxxxooxx...", "..xomkkkxnxx....",
	"..xomkkkxxmx....", ".xxomkkkkkmxx...", ".xhhhhhhhhhmx...", ".xxxxxxxxxxxx...",
]
static var _title: ImageTexture
static var _door: ImageTexture


static func title() -> ImageTexture:
	if _title:
		return _title
	var face := Image.create(198, 40, false, Image.FORMAT_RGBA8)
	var image := face.duplicate() as Image
	var left := 3
	for ch in "SURVIVE":
		var rows: Array = LETTERS[ch]
		for y in rows.size():
			for x in rows[y].length():
				if rows[y][x] != "#":
					continue
				var cell := Rect2i(left + x * 3, 3 + y * 3, 3, 3)
				face.fill_rect(cell, Color.WHITE)
				image.fill_rect(cell.grow_individual(2, 2, 2, 6), Color("17141d"))
		left += rows[0].length() * 3 + 6
	for y in range(3, 33):
		for x in range(3, left - 6):
			if face.get_pixel(x, y).a == 0:
				continue
			var shade := Color("ffeda5").lerp(Color("ed9935"), snappedf((y - 3) / 30.0, 0.125))
			if face.get_pixel(x, y - 1).a == 0:
				shade = Color("fffddd")
			elif face.get_pixel(x, y + 1).a == 0:
				shade = Color("d97525")
			elif face.get_pixel(x - 1, y).a == 0:
				shade = shade.lightened(0.45)
			elif face.get_pixel(x + 1, y).a == 0:
				shade = shade.darkened(0.16)
			image.set_pixel(x, y + 4, Color("612919"))
			image.set_pixel(x, y + 2, Color("a4471b"))
			image.set_pixel(x, y, shade)
	_title = ImageTexture.create_from_image(image)
	return _title


static func frame(column: int) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = FRAMES
	style.region_rect = Rect2(32 * column, 0, 32, 32)
	style.set_texture_margin_all(6)
	style.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	style.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	return style


static func draw_option(button: Button) -> void:
	var icon := Rect2(13, floorf((button.size.y - 16) / 2), 16, 16)
	match button.name:
		&"Solo":
			button.draw_texture_rect_region(FIGHTER, icon.grow(4), Rect2(0, 0, 24, 24))
		&"Join":
			button.draw_texture(COMPASS._icon("compass"), icon.position)
		&"Host":
			CAMP.draw_icon(button, icon)
		&"Quit":
			if not _door:
				_door = CAMP._paint(EXIT)
			button.draw_texture(_door, icon.position)
	if button.has_focus():
		for dir in [-1, 1]:
			var side := 0 if dir < 0 else int(button.size.x)
			for outline in [1, 0]:
				for i in 5:
					var r := Rect2(side + dir * (6 + i), floorf(button.size.y / 2) - i, 1, 2 * i + 1)
					button.draw_rect(r.grow(outline), Color("17141d") if outline else Color("ffdc70"))
