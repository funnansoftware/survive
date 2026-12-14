## Bake one row of 32px nine-patches per field UI theme. The inner 20px
## repeat in both directions. Each dye runs from shadow to edge highlight.
extends SceneTree

# Within each theme, follow the HUD's panel, button, pocket, selected and close order.
const THEMES := [
	[ # Briar
		["0e2823", "153b30", "584128", "94632d", "d3a14b", "f8db8c"],
		["10332e", "1b5548", "5f4221", "a6732f", "e3b255", "ffe19a"],
		["091a1b", "102623", "0c1c1c", "19342d", "38604a", "59835b"],
		["302d1e", "4c4320", "976025", "db952d", "ffcf58", "fff3ae"],
		["401f24", "672c32", "58252a", "984433", "d6794a", "ffb966"],
	],
	[ # Dusk
		["18172f", "292445", "3c355d", "7163a0", "aba8da", "e6e6ff"],
		["30284f", "4c3e77", "403059", "8666b6", "c8a8ed", "f0d6ff"],
		["121025", "1c1a33", "15132b", "292441", "514973", "71698a"],
		["392844", "563c6d", "8e629d", "c18ddd", "e8c4ff", "fff1ff"],
		["391e3a", "602e50", "522443", "984d74", "dd86ac", "ffb8ca"],
	],
	[ # Ember
		["2f1822", "47202c", "602f25", "99412c", "d8834b", "ffbc70"],
		["49202a", "733326", "6a2d23", "b85629", "ed923d", "ffce76"],
		["20121b", "2c1823", "22131b", "472331", "713e40", "905650"],
		["412425", "673b1e", "a64c1f", "e8791f", "ffc14c", "fff2a1"],
		["471421", "732433", "641c29", "b74034", "e57149", "ffac72"],
	],
	[ # Birch
		["c19a6c", "ead4a9", "452c25", "673e28", "976139", "d69e57"],
		["34251f", "5b3e2e", "47271d", "8a4a28", "c77c3c", "f8be69"],
		["271f1d", "44372e", "32221e", "664630", "af7e4f", "dca46b"],
		["48251c", "74432a", "9e5023", "d9862e", "ffc356", "fff1b4"],
		["3f1b1b", "602f29", "4e201b", "91352a", "ce6543", "ffab68"],
	],
	[ # Field
		["1f2a2b", "2b3835", "4f372c", "84563a", "c38a50", "f6ca7a"],
		["422b25", "64432d", "633920", "aa6331", "e69540", "ffdc87"],
		["172225", "233032", "162022", "253333", "4b584a", "68705c"],
		["382b24", "594332", "975324", "e49a39", "ffce5e", "fff1a3"],
		["3c2327", "653731", "54262a", "8d493b", "cb7351", "ffa664"],
	],
]
const INK := Color("211b22")
const SIDE := 32
const OUT := "res://art/ui/frames.png"


func _initialize() -> void:
	var columns: int = THEMES[0].size()
	var sheet := Image.create(SIDE * columns, SIDE * THEMES.size(), false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	for row in THEMES.size():
		assert(THEMES[row].size() == columns)
		# Keep the same wear marks when changing colors.
		rng.seed = 7013
		for i in columns:
			var dye: Array = THEMES[row][i].map(func(hex): return Color(hex))
			for y in SIDE:
				for x in SIDE:
					var color := _pixel(dye, x, y, rng.randf(), i == 2)
					sheet.set_pixel(i * SIDE + x, row * SIDE + y, color)
	var error := sheet.save_png(OUT)
	if error != OK:
		push_error(error_string(error))
	quit(int(error != OK))


func _pixel(dye: Array, x: int, y: int, grain: float, inset: bool) -> Color:
	var u := mini(x, SIDE - 1 - x)
	var v := mini(y, SIDE - 1 - y)
	var edge := mini(u, v)
	if u + v < 3:
		return Color.TRANSPARENT
	if edge == 0 or u + v == 3:
		return INK
	# Directional light on the rim, interrupted where the finish has worn.
	var lit := y < SIDE / 2 if v <= u else x < SIDE / 2
	if edge == 1 or u + v == 4:
		return dye[(4 if lit != inset else 2) + int(grain > 0.8)]
	if edge == 2:
		return dye[3 if lit != inset and grain > 0.2 else 2]
	if not inset and u <= 4 and v <= 4:
		if u == 3 and v == 3:
			return dye[5]
		return dye[3] if u + v == 7 else INK
	if edge == 3:
		return dye[0]
	# Fine flecks of dye leave the silhouettes and bitmap text distinct.
	var color: Color = dye[1]
	if edge == 4 and lit:
		return color.lerp(dye[0], 0.45)
	if grain < 0.14:
		return color.darkened(0.085)
	if grain > 0.9:
		return color.lightened(0.025)
	return color
