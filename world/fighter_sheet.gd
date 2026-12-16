extends RefCounted
## The sheet shares the pack's native pixel grid, palette and close button.
const TABS := ["Fighter", "Skills", "Guide"]
const ABILITY_NAMES := ["Strength", "Dexterity", "Constitution", "Intelligence", "Wisdom", "Charisma"]
const ABILITY_SIZE := Vector2(31, 62)
const TIPS := [
	"West road. Tap the eye to sneak.",
	"Red cone? Roll Stealth vs DC 15.",
	"Tap a tile to move or a foe to fight.",
	"Wind heals. Flee to break away.",
]
# Keep the credit in the game, including standalone APKs without NOTICE.
const CREDIT := [
	"This work includes material from the",
	"System Reference Document 5.2.1",
	"(“SRD 5.2.1”) by Wizards of the",
	"Coast LLC, available at",
	"https://www.dndbeyond.com/srd.",
	"The SRD 5.2.1 is licensed under the",
	"Creative Commons Attribution 4.0",
	"International License, available at",
	"https://creativecommons.org/",
	"licenses/by/4.0/legalcode.",
]


static func tab(hud, index: int) -> Rect2:
	return Rect2(hud._panel().position + Vector2(15 + 64 * index, 196), Vector2(58, 28))


static func ability_rect(hud, index: int) -> Rect2:
	return Rect2(hud._panel().position + Vector2(15 + ABILITY_SIZE.x * index, 55), ABILITY_SIZE)


static func ability_at(hud, point: Vector2) -> int:
	for i in ABILITY_NAMES.size():
		if ability_rect(hud, i).has_point(point):
			return i
	return -1


static func draw(hud, rules, page: int) -> void:
	var p: Vector2 = hud._panel().position
	var colors: Dictionary = hud._colors
	hud._fighter_icon(0, p + Vector2(26, 21))
	hud._panel_text(p + Vector2(44, 9), "Fighter", colors.heading)
	hud._panel_text(p + Vector2(83, 9), "Level 1", colors.muted)
	hud._panel_text(p + Vector2(131, 9), "HP %d/%d" % [rules.hp, rules.MAX_HP], colors.body)
	var bar := Rect2(p + Vector2(44, 23), Vector2(132, 7))
	hud.draw_rect(bar, hud.INK)
	var fill := roundi((bar.size.x - 2) * rules.hp / rules.MAX_HP)
	if fill > 0:
		hud.draw_rect(Rect2(bar.position + Vector2.ONE, Vector2(fill, 5)), Color("a7343d"))
		hud.draw_rect(Rect2(bar.position + Vector2.ONE, Vector2(fill, 2)), Color("ff8063"))
	if page == 0:
		_stats(hud, rules, p, colors)
	elif page == 1:
		_skills(hud, rules, p, colors)
	else:
		_guide(hud, p, colors)
	for i in TABS.size():
		var rect := tab(hud, i)
		hud._box(rect, hud.Frame.SELECTED if page == i else hud.Frame.BUTTON)
		hud._center(rect, TABS[i], colors.accent if page == i else hud.PAPER)


static func _abilities(hud, rules, colors: Dictionary) -> void:
	for i: int in rules.ABILITIES.size():
		var slot := ability_rect(hud, i)
		var card := slot.grow_individual(-1, -4, -1, -4)
		hud._box(card, hud.Frame.SELECTED if i == hud.sheet_ability else hud.Frame.POCKET)
		var row := Rect2(card.position + Vector2(0, 6), Vector2(card.size.x, 12))
		hud._center(row, rules.ABILITIES[i], colors.accent)
		row.position.y += 15
		hud._center(row, str(rules.SCORES[i]))
		row.position.y += 15
		hud._center(row, "%+d" % rules.modifier(i))


static func save_text(rules, index: int) -> String:
	var save: int = rules.save_bonus(index)
	var label := "%s  •  Save %+d" % [ABILITY_NAMES[index], save]
	if save != rules.modifier(index):
		label += "  •  Trained"
	return label


static func _save_tooltip(hud, rules, index: int) -> void:
	# Use the summary row above the finger without moving any touch targets.
	var slot := ability_rect(hud, index)
	var label := save_text(rules, index)
	var width: float = hud.FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 18
	var left: float = hud._panel().position.x + 15
	var x := floorf(clampf(slot.get_center().x - width * 0.5, left, left + 186 - width))
	var box := Rect2(x, slot.position.y - 23, width, 23)
	hud._box(box, hud.Frame.BUTTON)
	hud._center(box, label)
	for i in 4:
		var tip := Vector2(floorf(slot.get_center().x) - 3 + i, box.end.y + i)
		hud.draw_rect(Rect2(tip, Vector2(7 - i * 2, 1)), hud._colors.heading)


static func _stats(hud, rules, p: Vector2, colors: Dictionary) -> void:
	if hud.sheet_ability < 0:
		hud._panel_text(p + Vector2(15, 39), "AC %d" % rules.AC, colors.body)
		hud._panel_text(p + Vector2(59, 39), "Speed 30 ft", colors.body)
		hud._panel_text(p + Vector2(135, 39), "Proficiency +%d" % rules.PROFICIENCY, colors.body)
	else:
		_save_tooltip(hud, rules, hud.sheet_ability)
	_abilities(hud, rules, colors)
	for y in [117, 154]:
		hud.draw_rect(Rect2(p + Vector2(15, y), Vector2(186, 1)), colors.line)
	var strength: int = rules.modifier(rules.Ability.STR)
	hud._fighter_icon(1, p + Vector2(23, 134))
	hud._panel_text(p + Vector2(38, 122), "Attack %+d" % (strength + rules.PROFICIENCY), colors.heading)
	hud._panel_text(p + Vector2(103, 122), "1d8%+d damage" % strength, colors.body)
	hud._panel_text(p + Vector2(38, 136), "Defense style  •  Sap mastery", colors.muted)
	hud._fighter_icon(2, p + Vector2(23, 171))
	hud._panel_text(p + Vector2(38, 159), "Second Wind", colors.heading)
	hud._panel_text(p + Vector2(113, 159), "%d/2 uses" % rules.winds, colors.body)
	hud._panel_text(p + Vector2(38, 173), "1d10+1 HP  •  Bonus action", colors.muted)


static func _skills(hud, rules, p: Vector2, colors: Dictionary) -> void:
	hud._panel_text(p + Vector2(15, 39), "• Trained", colors.ready)
	hud._panel_text(p + Vector2(83, 39), "Includes proficiency +%d" % rules.PROFICIENCY, colors.muted)
	hud.draw_rect(Rect2(p + Vector2(15, 54), Vector2(186, 1)), colors.line)
	hud.draw_rect(Rect2(p + Vector2(108, 59), Vector2(1, 130)), colors.line)
	var skills: Array = rules.SKILLS.keys()
	skills.sort()
	for i in skills.size():
		var skill: String = skills[i]
		var trained: bool = skill in rules.TRAINED
		var color: Color = colors.ready if trained else colors.body
		var pos := p + Vector2(15 if i < 9 else 114, 59 + (i % 9) * 15)
		hud._panel_text(pos, skill, color)
		if trained:
			hud._panel_text(pos + Vector2(65, 0), "•", color)
		hud._panel_text(pos + Vector2(75, 0), "%+d" % rules.skill_bonus(skill), color)


static func _guide(hud, p: Vector2, colors: Dictionary) -> void:
	for i in TIPS.size():
		var pos := p + Vector2(15, 35 + i * 11)
		hud._panel_text(pos, "•", colors.heading)
		hud._panel_text(pos + Vector2(9, 0), TIPS[i], colors.body)
	hud.draw_rect(Rect2(p + Vector2(15, 81), Vector2(186, 1)), colors.line)
	for i in CREDIT.size():
		# The field's bitmap font only has straight double quotes.
		var line: String = CREDIT[i].replace("“", "\"").replace("”", "\"")
		hud._panel_text(p + Vector2(15, 84 + i * 11), line, colors.muted)
