extends RefCounted
## One throw over an actor's head. Tumbling uses only the frame clock.
## The faces come straight from the rules, including dice that were discarded.
const SHEET := preload("res://art/ui/dice.png")
const ROW := {20: 0, 10: 1, 8: 2, 6: 3}
const CELL := 26
const LAST := 11
const SPIN := 0.4
const RISE := 9.0
const LIFETIME := 1.25

var sides := 0
var count := 0
var faces := PackedInt32Array()
var gap: int:
	get: return CELL if sides == 20 else 22
var kept := -1
var age := LIFETIME
var visible: bool:
	get: return age < LIFETIME
var rolling: bool:
	get: return visible and (age < SPIN or faces.is_empty())


# For attacks and healing we start the toss during the windup, before
# the action consumes any dice or changes a character's hit points.
func begin(die: int, amount := 1) -> void:
	age = 0.0
	sides = die
	count = amount
	faces = PackedInt32Array()
	kept = -1


func land(values: PackedInt32Array, chosen := 0) -> void:
	assert(values.size() == count)
	age = SPIN
	faces = values
	kept = faces.find(chosen) if chosen else -1


func toss(die: int, values: PackedInt32Array) -> void:
	begin(die, values.size())
	faces = values


func advance(delta: float) -> void:
	age = minf(LIFETIME, age + delta)


func clear() -> void:
	age = LIFETIME


func bounds(feet: Vector2, height: int, view: Vector2, top: float) -> Rect2:
	var width := CELL + (count - 1) * gap
	# The arc is in screen pixels so it remains crisp as the camera follows.
	var t := minf(age / SPIN, 1.0)
	var rise := 4.0 * t * (1.0 - t) * RISE
	var x := clampf(feet.x - width * 0.5, 2, view.x - width - 2)
	var y := maxf(top, feet.y - height - CELL - rise)
	return Rect2(Vector2(x, y).round(), Vector2(width, CELL))


func draw(hud, rect: Rect2) -> void:
	var fade := 1.0 - smoothstep(LIFETIME - 0.27, LIFETIME, age)
	for i in count:
		var p := rect.position + Vector2(i * gap, 0)
		var discarded := not rolling and kept >= 0 and i != kept
		var tint := Color("9989ac") if discarded else Color.WHITE
		tint.a = fade
		# Stagger the spin, but land all dice in a throw together.
		var frame := LAST
		if rolling:
			var first := (3 * i) % 7
			frame = mini(LAST - 1, first + floori(age * (LAST - first) / SPIN))
		var region := Rect2(frame * CELL, ROW[sides] * CELL, CELL, CELL)
		hud.draw_texture_rect_region(SHEET, Rect2(p, region.size), region, tint)
		if not rolling:
			# A brief glint picks out the kept die when the pair settles.
			if not discarded and age - SPIN < 0.2:
				var center := p + Vector2(6, 5)
				var r := 2 if age - SPIN < 0.1 else 1
				hud.draw_rect(Rect2(center - Vector2(r, 0), Vector2(2 * r + 1, 1)), Color("fffac6"))
				hud.draw_rect(Rect2(center - Vector2(0, r), Vector2(1, 2 * r + 1)), Color("fffac6"))
			var label := str(faces[i])
			var width: float = hud.FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			var ink := Color("cfbedc") if discarded else Color("fff7ca")
			ink.a = fade
			hud._outlined_text(p + Vector2(roundf((CELL - width) * 0.5), 16), label, ink)
