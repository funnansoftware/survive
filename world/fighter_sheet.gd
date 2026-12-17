extends RefCounted
## The sheet shares the pack's native pixel grid, palette and close button.
const Dice := preload("res://world/roll_display.gd")
const Pack := preload("res://world/inventory.gd")
enum Page { FIGHTER, SKILLS, FEATURES, GUIDE }
const TABS := ["Fighter", "Skills", "Features", "Guide"]
const TAB_WIDTHS := [44, 39, 52, 39]
const TAB_GAP := 4
const ABILITY_NAMES := ["Strength", "Dexterity", "Constitution", "Intelligence", "Wisdom", "Charisma"]
const ABILITY_SIZE := Vector2(31, 62)
const TIPS := [
	"Tap the clock for the trail map.",
	"Eye to sneak. Blue is hearing.",
	"Tap a foe to target. Attack to hit.",
	"Wind heals. Flee to break away.",
	"Tired? Eat, then take a Long Rest.",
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
	var x := 15
	for i in index:
		x += TAB_WIDTHS[i] + TAB_GAP
	return Rect2(hud._panel().position + Vector2(x, 196), Vector2(TAB_WIDTHS[index], 28))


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
	hud._panel_text(p + Vector2(83, 9), "Level %d" % rules.LEVEL, colors.muted)
	hud._panel_text(p + Vector2(131, 9), "HP %d/%d" % [rules.hp, rules.MAX_HP], colors.body)
	var bar := Rect2(p + Vector2(44, 23), Vector2(132, 7))
	hud.draw_rect(bar, hud.INK)
	var fill := roundi((bar.size.x - 2) * rules.hp / rules.MAX_HP)
	if fill > 0:
		hud.draw_rect(Rect2(bar.position + Vector2.ONE, Vector2(fill, 5)), Color("a7343d"))
		hud.draw_rect(Rect2(bar.position + Vector2.ONE, Vector2(fill, 2)), Color("ff8063"))
	match page:
		Page.FIGHTER:
			_stats(hud, rules, p, colors)
		Page.SKILLS:
			_skills(hud, rules, p, colors)
		Page.FEATURES:
			_features(hud, rules, p, colors)
		Page.GUIDE:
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
	var save: int = rules.save_modifier(index)
	var label := "%s  •  Save %+d" % [ABILITY_NAMES[index], save]
	if index in rules.SAVE_PROFICIENCIES:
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
		hud._panel_text(p + Vector2(15, 39), "AC %d" % rules.armor_class(),
			colors.ready if rules.cloak_equipped else colors.body)
		hud._panel_text(p + Vector2(59, 39), "Speed %d ft" % rules.speed(), colors.body)
		hud._panel_text(p + Vector2(135, 39), "Proficiency +%d" % rules.PROFICIENCY, colors.body)
	else:
		_save_tooltip(hud, rules, hud.sheet_ability)
	_abilities(hud, rules, colors)
	hud.draw_rect(Rect2(p + Vector2(15, 117), Vector2(186, 1)), colors.line)
	var strength: int = rules.modifier(rules.Ability.STR)
	_roll(hud, p + Vector2(46, 149), "Attack", 20, rules.attack_bonus())
	_roll(hud, p + Vector2(108, 149), "Damage", rules.damage_die, strength)
	_roll(hud, p + Vector2(170, 149), "Initiative", 20, rules.initiative_modifier(rules.Actor.FIGHTER))
	hud._food_meter(p + Vector2(15, 178))


static func _roll(hud, center: Vector2, label: String, sides: int, bonus: int) -> void:
	var die := Vector2(Dice.CELL, Dice.CELL)
	var source := Rect2(Vector2(0, Dice.ROW[sides] * Dice.CELL), die)
	hud.draw_texture_rect_region(Dice.SHEET, Rect2(center - die * 0.5, die), source)
	var formula := "1d%d%+d" % [sides, bonus]
	var font: Font = hud.FONT
	var title_width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	var value_width := font.get_string_size(formula, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	hud._panel_text(center - Vector2(roundf(title_width / 2), 28), label, hud._colors.heading)
	hud._panel_text(center + Vector2(-roundf(value_width / 2), 19), formula, hud._colors.body)


static func _right(hud, end: Vector2, text: String, color: Color) -> void:
	var width: float = hud.FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	hud._panel_text(end - Vector2(width, 0), text, color)


static func _features(hud, rules, p: Vector2, colors: Dictionary) -> void:
	hud._fighter_icon(2, p + Vector2(23, 48))
	hud._panel_text(p + Vector2(38, 37), "Second Wind", colors.heading)
	var uses := "%d/%d uses" % [rules.winds, rules.MAX_WINDS]
	_right(hud, p + Vector2(201, 37), uses, colors.ready if rules.winds > 0 else colors.muted)
	var healing := "Heal 1d%d+%d HP  •  Bonus action" % [rules.WIND_DIE, rules.LEVEL]
	hud._panel_text(p + Vector2(38, 50), healing, colors.body)

	hud._fighter_icon(3, p + Vector2(23, 79))
	hud._panel_text(p + Vector2(38, 68), "Defense style", colors.heading)
	var armor := "+%d AC while armored" % rules.DEFENSE_BONUS
	if rules.cloak_equipped:
		armor = "Style +%d AC  •  Hide cloak +1 AC" % rules.DEFENSE_BONUS
	hud._panel_text(p + Vector2(38, 81), armor, colors.body)

	if rules.wielding_axe:
		hud._image(Pack.Item.AXE, p + Vector2(23, 110), true)
		hud._panel_text(p + Vector2(38, 99), "Vex mastery  •  Stone axe", colors.heading)
		hud._panel_text(p + Vector2(38, 112), "Hit to gain advantage on your", colors.body)
		hud._panel_text(p + Vector2(38, 124), "next attack against that foe.", colors.body)
	else:
		hud._fighter_icon(1, p + Vector2(23, 110))
		hud._panel_text(p + Vector2(38, 99), "Sap mastery  •  Sword", colors.heading)
		hud._panel_text(p + Vector2(38, 112), "After a hit, the target rolls its", colors.body)
		hud._panel_text(p + Vector2(38, 124), "next attack with disadvantage.", colors.body)

	hud.draw_rect(Rect2(p + Vector2(15, 138), Vector2(186, 1)), colors.line)
	hud._panel_text(p + Vector2(15, 143), "Proficiencies", colors.heading)
	var saves := PackedStringArray()
	for ability in rules.SAVE_PROFICIENCIES:
		saves.append(rules.ABILITIES[ability])
	var names := ["Weapons", "Armor", "Saves", "Tools"]
	var groups := [rules.WEAPON_PROFICIENCIES, rules.ARMOR_TRAINING, saves, rules.TOOL_PROFICIENCIES]
	for i in names.size():
		var y := 154 + 10 * i
		hud._panel_text(p + Vector2(15, y), names[i], colors.muted)
		_right(hud, p + Vector2(201, y), " • ".join(groups[i]), colors.body)


static func _skills(hud, rules, p: Vector2, colors: Dictionary) -> void:
	hud._panel_text(p + Vector2(15, 39), "• Trained", colors.ready)
	var detail := "Includes proficiency +%d" % rules.PROFICIENCY
	if rules.exhaustion:
		detail = "Tired %d  •  -%d on d20" % [rules.exhaustion, rules.penalty()]
	_right(hud, p + Vector2(201, 39), detail, colors.muted)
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
		hud._panel_text(pos + Vector2(75, 0), "%+d" % rules.skill_modifier(skill), color)


static func _guide(hud, p: Vector2, colors: Dictionary) -> void:
	for i in TIPS.size():
		var pos := p + Vector2(15, 35 + i * 10)
		hud._panel_text(pos, "•", colors.heading)
		hud._panel_text(pos + Vector2(9, 0), TIPS[i], colors.body)
	hud.draw_rect(Rect2(p + Vector2(15, 86), Vector2(186, 1)), colors.line)
	for i in CREDIT.size():
		# The field's bitmap font only has straight double quotes.
		var line: String = CREDIT[i].replace("“", "\"").replace("”", "\"")
		hud._panel_text(p + Vector2(15, 90 + i * 10), line, colors.muted)
