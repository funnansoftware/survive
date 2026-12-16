extends RefCounted
## One stable slot per combatant, in the same order used to advance turns.
const Duel := preload("res://rules/duel.gd")
const Portraits := preload("res://world/party_portraits.gd")
const SHEET := preload("res://art/ui/initiative.png")
const LARGE := 32
const SMALL := 26
const STEP := 36
const HEIGHT := 58
const BAR_WIDTH := 96
const BAR_HEIGHT := 9
const BOAR := Rect2(0, 0, 24, 24)
const SMALL_BOAR := Rect2(24, 0, 18, 18)
const SMALL_FIGHTER := Rect2(42, 0, 18, 18)
const ARROW := Rect2(60, 0, 12, 8)
const FINIAL := Rect2(60, 8, 12, 8)


static func slot(frame: Rect2, index: int, count: int, active: bool) -> Rect2:
	var side := LARGE if active else SMALL
	var center := floorf(frame.get_center().x - STEP * (count - 1) * 0.5) + index * STEP
	return Rect2(center - side / 2, frame.position.y + 2 + (LARGE - side) / 2, side, side)


static func bottom(frame: Rect2) -> float:
	return frame.position.y + HEIGHT


static func health_width(hp: int, maximum: int) -> int:
	return roundi(BAR_WIDTH * clampf(float(hp) / maximum, 0.0, 1.0))


static func _portrait(hud, rect: Rect2, actor: Duel.Actor, active: bool, rules: Duel.Fighter) -> void:
	hud._box(rect, hud.Frame.SELECTED if active else hud.Frame.PANEL)
	var well := rect.grow(-Portraits.INSET)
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
	var hp := rules.hp if fighter else rules.boar_hp
	var maximum := rules.MAX_HP if fighter else rules.BOAR_HP
	Portraits.draw_damage(hud, well, hp, maximum)
	if active:
		var arrow := Vector2(rect.get_center().x - ARROW.size.x / 2, well.end.y)
		hud.draw_texture_rect_region(SHEET, Rect2(arrow, ARROW.size), ARROW)


static func _enemy(hud, frame: Rect2, hp: int, maximum: int) -> void:
	var center := floorf(frame.get_center().x)
	var bar := Rect2(center - BAR_WIDTH / 2, bottom(frame) - BAR_HEIGHT - 1, BAR_WIDTH, BAR_HEIGHT)
	var name := "Wild Boar"
	var font: Font = hud.FONT
	var title_width := font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	hud._outlined_text(Vector2(floorf(center - title_width / 2), bar.position.y - 2), name, hud.PAPER)

	hud.draw_rect(bar.grow(1), hud.INK)
	hud.draw_rect(bar, Color("4e2031"))
	var width := health_width(hp, maximum)
	if width > 0:
		hud.draw_rect(Rect2(bar.position, Vector2(width, BAR_HEIGHT)), Color("af2037"))
		hud.draw_rect(Rect2(bar.position, Vector2(width, BAR_HEIGHT - 2)), Color("df3c40"))
		hud.draw_rect(Rect2(bar.position, Vector2(width, 1)), Color("ff8b63"))

	# The field font has seven rows of ink. Leave a pixel for the outline on both sides.
	var value := "%d/%d" % [hp, maximum]
	var value_width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	hud._outlined_text(Vector2(floorf(center - value_width / 2), bar.end.y - 1), value, hud.PAPER)
	for direction in [-1, 1]:
		var p := Vector2(center + direction * (BAR_WIDTH / 2 + 7), floorf(bar.get_center().y))
		var size := Vector2(-direction * FINIAL.size.x, FINIAL.size.y)
		hud.draw_texture_rect_region(SHEET, Rect2(p - FINIAL.size / 2, size), FINIAL)


static func draw(hud, frame: Rect2, duel: Duel, preparing: bool) -> void:
	# Don't reveal who won until both initiative dice have landed.
	var order := Duel.ROSTER if preparing else duel.turn_order
	for i in order.size():
		var active := not preparing and i == duel.turn_index
		_portrait(hud, slot(frame, i, order.size(), active), order[i], active, duel.rules)
	_enemy(hud, frame, duel.rules.boar_hp, duel.rules.BOAR_HP)
