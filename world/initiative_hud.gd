extends RefCounted
## One stable slot per combatant, in the same order used to advance turns.
const Duel := preload("res://rules/duel.gd")
const SHEET := preload("res://art/ui/initiative.png")
const LARGE := 32
const SMALL := 26
const STEP := 36
const CLEARANCE := 58
const BAR_WIDTH := 96
const BOAR := Rect2(0, 0, 24, 24)
const SMALL_BOAR := Rect2(24, 0, 18, 18)
const SMALL_FIGHTER := Rect2(42, 0, 18, 18)
const ARROW := Rect2(60, 0, 12, 8)
const FINIAL := Rect2(60, 8, 12, 8)


static func slot(width: float, index: int, count: int, active: bool) -> Rect2:
	var side := LARGE if active else SMALL
	var center := floorf((width - STEP * (count - 1)) / 2) + index * STEP
	return Rect2(center - side / 2, 2 + (LARGE - side) / 2, side, side)


static func health_width(hp: int, maximum: int) -> int:
	return roundi(BAR_WIDTH * clampf(float(hp) / maximum, 0.0, 1.0))


static func _portrait(hud, rect: Rect2, actor: Duel.Actor, active: bool) -> void:
	hud._box(rect, hud.Frame.SELECTED if active else hud.Frame.PANEL)
	var well := rect.grow(-4)
	var fighter := actor == Duel.Actor.FIGHTER
	var accent := Color("955531") if fighter else Color("973c37")
	hud.draw_rect(well, accent.darkened(0.46))
	hud.draw_rect(well.grow(-2), accent.darkened(0.21))
	hud.draw_rect(well.grow(-4), accent)
	if fighter and active:
		hud._fighter_icon(0, rect.get_center())
	else:
		var face := SMALL_FIGHTER if fighter else (BOAR if active else SMALL_BOAR)
		hud.draw_texture_rect_region(SHEET, well, face)
	if active:
		var arrow := Vector2(rect.get_center().x - ARROW.size.x / 2, rect.end.y - 1)
		hud.draw_texture_rect_region(SHEET, Rect2(arrow, ARROW.size), ARROW)


static func _enemy(hud, center: float, hp: int, maximum: int) -> void:
	var name := "Wild Boar"
	var value := "%d/%d" % [hp, maximum]
	var font: Font = hud.FONT
	var title_width := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var value_width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var start := floorf(center - (title_width + 6 + value_width) / 2)
	hud._outlined_text(Vector2(start, 49), name, hud.PAPER)
	hud._outlined_text(Vector2(start + title_width + 6, 49), value, Color("ffb6a2"))

	var origin := Vector2(center - BAR_WIDTH / 2, 52)
	var width := health_width(hp, maximum)
	hud.draw_rect(Rect2(origin, Vector2(BAR_WIDTH, 4)).grow(1), hud.INK)
	hud.draw_rect(Rect2(origin, Vector2(BAR_WIDTH, 4)), Color("4e2031"))
	if width > 0:
		hud.draw_rect(Rect2(origin, Vector2(width, 4)), Color("af2037"))
		hud.draw_rect(Rect2(origin, Vector2(width, 3)), Color("df3c40"))
		hud.draw_rect(Rect2(origin, Vector2(width, 1)), Color("ff8b63"))
	for direction in [-1, 1]:
		var p := Vector2(center + direction * (BAR_WIDTH / 2 + 7), 54)
		var size := Vector2(-direction * FINIAL.size.x, FINIAL.size.y)
		hud.draw_texture_rect_region(SHEET, Rect2(p - FINIAL.size / 2, size), FINIAL)


static func draw(hud, duel: Duel, preparing: bool) -> void:
	var width: float = hud.get_viewport_rect().size.x
	# Don't reveal who won until both initiative dice have landed.
	var order := Duel.ROSTER if preparing else duel.turn_order
	for i in order.size():
		var active := not preparing and i == duel.turn_index
		_portrait(hud, slot(width, i, order.size(), active), order[i], active)
	_enemy(hud, floorf(width / 2), duel.rules.boar_hp, duel.rules.BOAR_HP)
