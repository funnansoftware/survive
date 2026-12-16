extends Node2D
## Origin at the center of the stone ring. All fires share a single animation.
const LIGHT_CENTER := Vector2(0, -9)
const LIGHT_RADIUS := Vector2i(80, 62)
const FRAMES := 24
const FPS := 12
const PALETTE := {
	x=Color("181422"), d=Color("322638"), b=Color("4c4350"), v=Color("766669"),
	a=Color("b39986"), h=Color("ffd291"), k=Color("472123"), m=Color("773021"),
	n=Color("be5028"), o=Color("f59339"), s=Color("ffe77b"), r=Color("d82121"),
	f=Color("ff5a14"), y=Color("ffb317"), w=Color("fffbb7"),
}
const RING := [
	"...........xxx.....xxx..........",
	".......xxx.xhnxxxxxnhx.xxx......",
	".....xxhaaxkmoosohhmkxxahhx.....",
	"....xbvaavdxkooofhnkxdvvaabx....",
	"..xxdbvbbdkmmnsffsnnmkdbvbdxx...",
	".xvahxddkmnfoornrrffonmkkdxhvx..",
	"xvbaaxkmnohhmnnksffnmmnohkmavbx.",
	"xbbvdxkhonmmkkorsrmkkmnnohxvvbx.",
	".xddxnhnmkkmrfmkkknrrkmmnnxvbdx.",
	".xkxkmosnkmnmxxxkknmkkosonxddx..",
	"..xhhknomkxxohaaxxxxxxnomkxax...",
	"..xvvaaxxahhxdvbxahhhbxkhaavx...",
	"...xdbbvvabvbxbbxavvbbxvvbdx....",
	"....xxxddvbbdxxxxbbbddxddxx.....",
	".......xxxxxx....xxxxxx.........",
]
const SMALL_ICON := [
	"........x.......",
	".......xfx......",
	"......xfyx......",
	"......xyyfx.x...",
	"...x.xfyoyxxfx..",
	"..xfxxywsofffx..",
	"..xofywwyyfyfx..",
	"..xfyywwwwsyfx..",
	"..xnywwwwwyfnx..",
	".xxxnmoyyomnxxx.",
	"xahxohmnrmohxahx",
	"xvdxomnnmmnoxvdx",
	".xxaxkxhhxkxaxx.",
	"..xvaxvaavxavx..",
	"...xxxdbbdxxx...",
	"......xxxx......",
]
const ICON := [
	"............x...........",
	"...........xfx..........",
	"..........xfyx....x.....",
	".........xfyyx..........",
	"....x....xfyofx.........",
	"........xfysofx.........",
	".....x..xfysyofx..x.....",
	"....xfx.xoywssox.xfx....",
	"....xofxfoywsyyfxfyx....",
	"....xyoffyswwyyofyfx....",
	"...xrysoyswwwsyyssfx....",
	"...xfysyswwwwwyssofx....",
	"...xfoswwwwwwwwwyofx....",
	"...xnfoyswwwwwsyofnx....",
	"..xxxnmooyyyyoohmnxxx...",
	".xahxxkmmnmmnnmmkxxhax..",
	"xavvxnhoonmmkmnohoxvvax.",
	"xbvxhonmmkkkknmmnohxbvx.",
	".xdxnsoxknmmnkxkosnxbdx.",
	".xxaonmxhaxxxahxmonxax..",
	"..xvahxavxahhavbxhavx...",
	"...xdbbvbxavvvbxbvbdx...",
	"....xxxxxxdbbbxxxxx.....",
	"..........xxxx..........",
]
static var _ring: ImageTexture
static var _flame: ImageTexture
static var _small_icon: ImageTexture
static var _icon: ImageTexture
static var _glow: GradientTexture2D
static var _soft: GradientTexture2D

var preview := false:
	set(value):
		preview = value
		if _light:
			_light.enabled = not preview
		queue_redraw()

var _light: PointLight2D
var _age := 0.0


static func _paint(rows: Array) -> ImageTexture:
	var image := Image.create(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
	for y in rows.size():
		for x in rows[y].length():
			var key: String = rows[y][x]
			if key != ".":
				image.set_pixel(x, y, PALETTE[key])
	return ImageTexture.create_from_image(image)


static func draw_icon(canvas: CanvasItem, rect: Rect2, tint := Color.WHITE) -> void:
	if not _icon:
		_icon = _paint(ICON)
		_small_icon = _paint(SMALL_ICON)
	canvas.draw_texture_rect(_small_icon if rect.size.x <= 16 else _icon, rect, false, tint)


# Paint three tapering, rising tongues into an atlas once. Each layer burns
# hotter near the coals. A phase delay with height carries the curl upwards.
static func _flame_sheet() -> ImageTexture:
	var sheet := Image.create(FRAMES * 20, 22, false, Image.FORMAT_RGBA8)
	var colors := [PALETTE.r, PALETTE.f, PALETTE.y, PALETTE.s, PALETTE.w]
	for frame in FRAMES:
		var phase := frame * TAU / FRAMES
		for layer in colors.size():
			for side in range(-1, 2):
				var t: float = phase * (3 + side) + side * 3.3
				var height := roundi((18 - 6 * absi(side) + 2.6 * sin(t) + sin(phase * 5))
					* (1.0 - layer * 0.155))
				for row in height:
					var u := row / float(height)
					var curl := sin(t - 6.0 * u) * (1.3 + u) + sin(4 * phase - row * 0.75)
					var center: float = 9.5 + side * (4.8 + 2.6 * u) + u * (curl - 1.3)
					var width := (5.3 - 2.6 * absi(side) - layer * 0.55) * (1.0 - u * u)
					var start := maxi(0, roundi(center - width))
					var end := mini(19, roundi(center + width))
					for x in range(start, end + 1):
						sheet.set_pixel(frame * 20 + x, 21 - row, colors[layer])
	return ImageTexture.create_from_image(sheet)


static func _radial(width: int, height: int, mid: float, colors: PackedColorArray) -> GradientTexture2D:
	var texture := GradientTexture2D.new()
	texture.width = width
	texture.height = height
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1, 0.5)
	texture.gradient = Gradient.new()
	texture.gradient.offsets = PackedFloat32Array([0.0, mid, 1.0])
	texture.gradient.colors = colors
	return texture


func _ready() -> void:
	if not _ring:
		_ring = _paint(RING)
		_flame = _flame_sheet()
		_glow = _radial(LIGHT_RADIUS.x * 2, LIGHT_RADIUS.y * 2, 0.48,
			[Color("ffb34a"), Color("ad5720"), Color.BLACK])
		_soft = _radial(40, 40, 0.58, [Color.WHITE, Color("ffffffb0"), Color("ffffff00")])
	_age = fposmod(position.x * 0.17 + position.y * 0.31, 2.0)
	# Light the surrounding sprites without washing out the fire's own palette.
	material = CanvasItemMaterial.new()
	material.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_light = PointLight2D.new()
	_light.enabled = not preview
	_light.texture = _glow
	_light.position = LIGHT_CENTER
	_light.height = 50.0
	add_child(_light)


func _process(delta: float) -> void:
	var step := floori(_age * FPS * 2)
	_age += delta
	# Sparks and smoke update twice per flame frame, independent of the display.
	if step == floori(_age * FPS * 2):
		return
	if not preview:
		_light.energy = 1.35 + 0.15 * sin(10 * _age) + 0.08 * sin(17 * _age) + 0.06 * sin(23 * _age)
	queue_redraw()


func _draw() -> void:
	if not preview:
		draw_texture_rect(_soft, Rect2(-23, -9, 46, 18), false, Color("100f1ddc"))
		_smoke()
		draw_texture_rect(_soft, Rect2(-19, -32, 38, 38), false, Color("ff63083a"))
	draw_texture(_ring, Vector2(-16, -10))
	var frame := floori(_age * FPS) % FRAMES
	draw_texture_rect_region(_flame, Rect2(-10, -29, 20, 22), Rect2(20 * frame, 0, 20, 22))
	if not preview:
		for i in 7:
			var t := fposmod(_age * (0.74 + i * 0.063) + 0.317 * i, 1.0)
			var x := (i % 3 - 1) * 8 - 13 * t * t + 3 * sin(9 * t + i)
			var p := Vector2(x, -12 - (24 + (i * 13) % 17) * t).round()
			var color := Color("fff6a3").lerp(Color("ff451500"), t * t * t)
			draw_texture_rect(_soft, Rect2(p - Vector2(2, 2), Vector2(5, 5)),
				false, Color("ff5a0d", 0.58 * color.a))
			draw_rect(Rect2(p, Vector2(1, 2 if i % 2 else 1)), color)


func _smoke() -> void:
	for i in 8:
		var t := fposmod(_age * 0.46 + i / 8.0, 1.0)
		var p := Vector2(-25 * t * t + 4 * sin(t * 8 + i), -16 - 48 * t).round()
		var r := Vector2.ONE * roundf(4 + 8 * t)
		var tint := Color("decdb4", 0.32 * (1 - t))
		draw_texture_rect(_soft, Rect2(p - r, 2 * r), false, tint)
