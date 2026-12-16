## Native sizes: a 24px brass gear, then three 16px volume icons.
## Rebuild with godot --headless --path . --script tools/art/settings_icons.gd.
extends SceneTree

const OUT := "res://art/ui/settings.png"
const INK := Color("271e29")
const BRASS := ["482c30", "784731", "ad6738", "dc9550", "f5ba51", "ffda74", "ffe5a7", "fff6d3"]
const STORM := ["323142", "4b4e60", "697382", "949e9e", "c4cdc0", "f4efd0", "4699c6", "a5efff"]

const GEAR := [
	".........7665.........",
	".........6553.........",
	"....76...6543...65....",
	"...7654..6543..6543...",
	"..765547666555454432..",
	"..455575544444554432..",
	"...3455432110234432...",
	"....65431....01343....",
	"....6531......0243....",
	"7666542........0355445",
	"6555442........0343333",
	"6544443........0443332",
	"4324433........2443321",
	"....4324......4542....",
	"....43325....65432....",
	"...6533245666543432...",
	"..654332234443223432..",
	"..543223222222222321..",
	"...3221..4332..2221...",
	"....21...4332...10....",
	".........3221.........",
	".........1110.........",
]
const SPEAKER := [
	"......6.......",
	".....64....7..",
	"....543.....6.",
	"...5432..6...6",
	"7654232...6..6",
	"6423242...6..5",
	"5323232...5..5",
	"4212232...5..5",
	"3212231..5...5",
	"...1231.....5.",
	"....121....5..",
	".....11.......",
	"......0.......",
]
const RAIN := [
	".....555......",
	"....55444.....",
	"....54443.44..",
	"..55444434343.",
	".543443332333.",
	"44333233222222",
	"33322222111111",
	".211111100000.",
	"...7.......7..",
	"..76...7..76..",
	"..6...76..6...",
	"......6.......",
	"...7.......7..",
	"..6.......6...",
]
const BOOT := [
	".7655443......",
	".6333321...6..",
	".2111111..676.",
	"..43221....6..",
	"..43241.......",
	"..42125.......",
	"..321143......",
	"..3211153.....",
	".63211121654..",
	".322112333332.",
	".2111122222211",
	".1100011111100",
	".000..0000000.",
]

var sheet := Image.create(72, 24, false, Image.FORMAT_RGBA8)


func _initialize() -> void:
	_icon(Vector2i(1, 1), GEAR, BRASS)
	_icon(Vector2i(25, 2), SPEAKER, BRASS)
	_icon(Vector2i(41, 1), RAIN, STORM)
	_icon(Vector2i(57, 2), BOOT, BRASS)
	var error := sheet.save_png(OUT)
	if error != OK:
		push_error(error_string(error))
	quit(int(error != OK))


func _icon(origin: Vector2i, rows: Array, palette: Array) -> void:
	# Draw the one-pixel outline first to keep the corners square.
	for outline in [true, false]:
		for y in rows.size():
			for x in rows[y].length():
				var shade: String = rows[y][x]
				if shade == ".":
					continue
				var p := origin + Vector2i(x, y)
				if outline:
					for d in [Vector2i.LEFT, Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN]:
						sheet.set_pixelv(p + d, INK)
				else:
					sheet.set_pixelv(p, Color(palette[shade.to_int()]))
