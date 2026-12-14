## Bake a row of tiled, 32px nine-patches for the field UI. The inner 20px
## repeat in both directions. Each palette runs from shadow to edge highlight.
extends SceneTree

const PALETTES := [
	["1f2a2b", "2b3835", "4f372c", "84563a", "c38a50", "f6ca7a"], # Pack and task
	["422b25", "64432d", "633920", "aa6331", "e69540", "ffdc87"], # Button
	["172225", "233032", "162022", "253333", "4b584a", "68705c"], # Pocket
	["382b24", "594332", "975324", "e49a39", "ffce5e", "fff1a3"], # Selected
	["3c2327", "653731", "54262a", "8d493b", "cb7351", "ffa664"], # Close
]
const INK := Color("211b22")
const SIDE := 32
const OUT := "res://art/ui/frames.png"


func _initialize() -> void:
	var sheet := Image.create(SIDE * PALETTES.size(), SIDE, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7013
	for i in PALETTES.size():
		var dye: Array = PALETTES[i].map(func(hex): return Color(hex))
		for y in SIDE:
			for x in SIDE:
				var color := _pixel(dye, x, y, rng.randf(), i == 2)
				sheet.set_pixel(i * SIDE + x, y, color)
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
