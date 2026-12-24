extends RefCounted
## Exercise the live field, including the turn animations and the return to exploration.
const Initiative := preload("res://world/initiative_hud.gd")
const Dice := preload("res://world/roll_display.gd")
const Encounter := preload("res://world/encounter.gd")
const BattleHUD := preload("res://world/encounter_hud.gd")
const Sheet := preload("res://world/fighter_sheet.gd")
const Portraits := preload("res://world/party_portraits.gd")
const Rolls := preload("res://tests/fighter_rules.gd").Scripted
const ENTRY := Encounter.DEN + Vector2.RIGHT * (Encounter.SIGHT_RANGE - 1)


static func _tap(field, point: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = point
	for pressed in [true, false]:
		touch.pressed = pressed
		field.controls._input(touch)


static func _click(field, point: Vector2) -> void:
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.position = point
	for pressed in [true, false]:
		mouse.pressed = pressed
		field.controls._input(mouse)


static func _centered(field, actor: int) -> bool:
	field._follow(5.0)
	field.camera.force_update_scroll()
	var body = field.encounter.body_for(actor)
	var center: Vector2 = body.get_global_transform_with_canvas() * field.FOCUS
	return center.distance_to(field.get_viewport_rect().get_center()) < 1.0


static func _finish(encounter, check: Callable) -> void:
	# Advance each pending animation through the same signal as the field clock.
	for i in 60:
		if not encounter.locked:
			return
		encounter.advance(0.2)
	check.call(not encounter.locked, "The turn should finish within the animation budget.")


static func _pad(field, button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	field.controls._input(event)


static func _visit(field, position: Vector2) -> void:
	field.player.position = position
	field.encounter.advance(0.2)


static func _test_dice(check: Callable) -> void:
	var dice := Dice.new()
	check.call(Dice.SHEET.get_size() == Vector2(312, 104), "Twelve frames for each of four dice.")
	dice.toss(20, [14])
	var feet := Vector2(180, 180)
	var view := Vector2(270, 480)
	var start := dice.bounds(feet, 36, view, 58)
	dice.advance(Dice.SPIN * 0.5)
	var peak := dice.bounds(feet, 36, view, 58)
	check.call(dice.rolling and peak.position.y < start.position.y, "The die rises during its tumble.")
	dice.advance(Dice.SPIN * 0.5)
	var walked := dice.bounds(feet + Vector2.RIGHT * 20, 36, view, 58)
	check.call(not dice.rolling and dice.visible and walked.position == start.position + Vector2.RIGHT * 20,
		"The landed die follows its owner and stays visible.")
	dice.advance(Dice.LIFETIME)
	check.call(not dice.visible, "A settled die fades out on the field clock.")
	dice.toss(6, [2, 4, 6, 1])
	for point in [Vector2(22, 81), Vector2(247, 81)]:
		var box := dice.bounds(point, 31, view, 58)
		check.call(box.position.y >= 58 and Rect2(Vector2.ZERO, view).encloses(box),
			"All four critical charge dice fit a narrow screen below the status panel.")


static func _test_initiative(check: Callable) -> void:
	check.call(Initiative.SHEET.get_size() == Vector2(72, 24), "Native initiative art and arrow.")
	check.call(Initiative.health_width(0, 13) == 0 and Initiative.health_width(13, 13) == Initiative.BAR_WIDTH
		and Initiative.health_width(7, 13) == 52, "The enemy bar tracks remaining HP.")
	for active in [true, false]:
		var well := Initiative.slot(Rect2(0, 0, 480, 270), 0, 2, active).grow(-Portraits.INSET)
		var height := int(well.size.y)
		check.call(Portraits.fill_height(6, 12, height) == height / 2
			and Portraits.fill_height(4, 13, height) == (17 if active else 12),
			"Scale the Fighter and boar damage to the current portrait size.")
		check.call(Portraits.fill_height(0, 12, height) == height
			and Portraits.fill_height(12, 12, height) == 0,
			"Defeat fills the portrait and full healing clears it.")
	for width in [270, 480, 641]:
		var frame := Rect2(0, 0, width, 270)
		var left := Initiative.slot(frame, 0, 2, true)
		var right := Initiative.slot(frame, 1, 2, false)
		var later := Initiative.slot(frame, 1, 2, true)
		check.call(left.size.x > right.size.x and right.get_center() == later.get_center()
			and not left.intersects(later) and left.position == left.position.floor(),
			"Enlarge the active portrait in its slot without crowding its neighbor.")
		check.call(absf(left.get_center().x + right.get_center().x - width) <= 1
			and left.end.y + Initiative.ARROW.size.y < Initiative.bottom(frame),
			"Center the order on both phone orientations with room for the arrow and HP.")


static func _test_combat_frame(check: Callable) -> void:
	var landscape := Vector2(480, 270)
	check.call(Encounter.camera_offset(landscape.y) == 0
		and Encounter.combat_frame(landscape, 135) == Rect2(Vector2.ZERO, landscape),
		"The compact landscape layout keeps the full viewport.")
	var gap := -1.0
	for view in [Vector2(270, 480), Vector2(270, 599), Vector2(270, 630), Vector2(360, 480)]:
		var focus_y: float = view.y * 0.5 + Encounter.camera_offset(view.y)
		var frame := Encounter.combat_frame(view, focus_y)
		var actions := BattleHUD.action_area(view)
		var bar_bottom := Initiative.bottom(frame)
		if gap < 0:
			gap = actions.position.y - bar_bottom
		check.call(actions.end.y == view.y - 2 and actions.position.y - bar_bottom == gap
			and frame.position.y > 0 and frame.position == frame.position.floor(),
			"Anchor the buttons at the bottom and keep the same gap to the health bar on tall phones.")
		var board := Rect2(frame.get_center() - Vector2(117, 56), Vector2(234, 130))
		var top_feet := board.position.y + Encounter.CELL / 2
		check.call(top_feet - 36 - Dice.CELL - Dice.RISE >= bar_bottom and board.end.y < actions.position.y,
			"Leave room above the top row for a full roll and below the last row for taps.")
		for i in 4:
			var card := Portraits.slot(frame.size, i, 4, true)
			card.position += frame.position
			check.call(not card.intersects(board) and not card.intersects(actions)
				and card.position.y >= bar_bottom, "Party portraits must clear the grid and both HUD rows.")
	var clipped := Encounter.combat_frame(Vector2(270, 630), 350)
	check.call(clipped.get_center().y == 350 and Initiative.bottom(clipped) < 350 - 114,
		"The header follows the grid up when the camera reaches the north edge.")


static func _test_layout(check: Callable) -> void:
	check.call(Portraits.WELL_HEIGHT == 38, "Damage covers the full portrait interior.")
	for sample in [[12, 12, 0], [11, 12, 3], [6, 12, 19], [1, 12, 35], [0, 12, 38],
			[13, 12, 0], [-1, 12, 38], [0, 0, 0], [99, 100, 1], [1, 100, 37]]:
		check.call(Portraits.fill_height(sample[0], sample[1]) == sample[2],
			"At %d/%d HP, damage should shade %d rows." % sample)
	for view in [Vector2(480, 270), Vector2(270, 480), Vector2(360, 480), Vector2(640, 360)]:
		for active in [true, false]:
			var previous: Array[Rect2] = []
			for i in 4:
				var card := Portraits.slot(view, i, 4, active)
				check.call(Rect2(Vector2.ZERO, view).encloses(card) and card.position.x < view.x / 2
					and card.position == card.position.floor(), "Party cards stay on the left on whole pixels.")
				for other in previous:
					check.call(not card.intersects(other), "Party portraits must not overlap.")
				if active:
					var board := Rect2(view / 2 - Vector2(117, 56), Vector2(234, 130))
					check.call(not card.intersects(board), "Portraits cannot intercept movement tiles.")
				previous.append(card)
	var first := Portraits.slot(Vector2(270, 480), 0, 4, false)
	for i in range(1, 4):
		var slot := Portraits.slot(Vector2(270, 480), i, 4, false)
		check.call(slot.position == first.position + Vector2.DOWN * i * Portraits.STEP,
			"Evenly space the four portraits when a single column fits.")


static func _test_party(field, check: Callable) -> void:
	var hud = field.hud
	var controls = field.controls
	var screen: Rect2 = field.get_viewport_rect()
	var center := screen.get_center()
	var was_touch: bool = controls.touch_device
	var was_left: bool = hud.settings.left_handed
	controls.touch_device = true
	hud.settings.left_handed = false
	var solo: Rect2 = hud._portrait()
	check.call(screen.encloses(solo) and solo.end.x < center.x and solo.end.y <= center.y
		and not solo.intersects(hud._goal_rect()) and solo.end.y <= controls.stick_home().y - controls.RADIUS,
		"The solo portrait fits above the left midpoint, clear of the task and joystick.")
	hud.settings.left_handed = true
	check.call(hud._portrait() == solo, "The party stays on the left when controls swap sides.")
	hud.settings.left_handed = was_left
	controls.touch_device = was_touch

	field.encounter.party.append(Rolls.new([]))
	var upper: Rect2 = hud._portrait(0)
	var lower: Rect2 = hud._portrait(1)
	check.call(upper.size == lower.size and upper.position.x == lower.position.x
		and upper.end.y <= center.y and lower.position.y >= center.y
		and upper.end.y + lower.position.y == center.y * 2,
		"Two party portraits form equal slots mirrored across the vertical midpoint.")
	_tap(field, lower.get_center())
	check.call(hud.open and hud.sheet_member == 1, "The lower portrait opens the second member's sheet.")
	_pad(field, JOY_BUTTON_B)
	field.encounter.party.pop_back()


static func _test_abilities(field, check: Callable) -> void:
	var hud = field.hud
	var rules = field.encounter.rules
	check.call(hud.sheet_ability == -1, "The Fighter tab opens with the summary visible.")
	for i in rules.ABILITIES.size():
		var card := Sheet.ability_rect(hud, i)
		_tap(field, card.get_center())
		var label := Sheet.save_text(rules, i)
		check.call(hud.sheet_ability == i and label.contains("Save %+d" % rules.save_bonus(i))
			and label.contains("Trained") == (i in [rules.Ability.STR, rules.Ability.CON]),
			"Tapping an ability shows its own save and training.")
		check.call(hud.FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 18 <= 186,
			"The saving throw tooltip fits inside the sheet.")
	var first := Sheet.ability_rect(hud, 0)
	_tap(field, first.position + Vector2.ONE)
	check.call(hud.sheet_ability == 0, "The entire column is a touch target.")
	_tap(field, first.end - Vector2.ONE)
	check.call(hud.open and hud.sheet_ability == -1, "A second tap restores the summary.")
	var hover := InputEventMouseMotion.new()
	hover.position = Sheet.ability_rect(hud, 2).get_center()
	field.controls._input(hover)
	check.call(hud.sheet_ability == 2, "Hover reveals the Constitution save without a click.")
	hover.position = hud._panel().position
	field.controls._input(hover)
	check.call(hud.sheet_ability == -1, "Moving off the abilities clears the tooltip.")
	_pad(field, JOY_BUTTON_DPAD_DOWN)
	check.call(hud.sheet_ability == 0, "The D-pad can inspect saves without changing tabs.")
	_pad(field, JOY_BUTTON_DPAD_RIGHT)
	_tap(field, first.get_center())
	check.call(hud.sheet_page == 1 and hud.sheet_ability == -1, "Skills never shows an ability tooltip.")
	_pad(field, JOY_BUTTON_DPAD_LEFT)


static func _test_features(field, check: Callable) -> void:
	var hud = field.hud
	var rules = field.encounter.rules
	var previous := Rect2()
	for i in Sheet.TABS.size():
		var rect := Sheet.tab(hud, i)
		var hit := rect.grow(Sheet.TAB_GAP * 0.5)
		var width: float = hud.FONT.get_string_size(Sheet.TABS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		check.call(hud._panel().encloses(hit) and not previous.intersects(hit) and width + 12 <= rect.size.x,
			"Keep each tab readable and give it an independent tap target.")
		previous = hit
	_tap(field, Sheet.ability_rect(hud, 0).get_center())
	_tap(field, Sheet.tab(hud, Sheet.Page.FEATURES).get_center())
	check.call(hud.sheet_page == Sheet.Page.FEATURES and hud.sheet_ability == -1,
		"Features replaces the Fighter summary and its tooltip.")
	var uses: int = rules.winds
	_tap(field, hud._panel().position + Vector2(44, 43))
	check.call(hud.open and rules.winds == uses and hud.sheet_page == Sheet.Page.FEATURES,
		"Reading Second Wind leaves its combat uses intact.")
	_pad(field, JOY_BUTTON_RIGHT_SHOULDER)
	check.call(hud.sheet_page == Sheet.Page.GUIDE, "Guide follows Features.")
	_pad(field, JOY_BUTTON_DPAD_RIGHT)
	check.call(hud.sheet_page == Sheet.Page.FIGHTER, "The four tabs wrap back to Fighter.")


static func run(tree, field, check: Callable) -> void:
	var hud = field.hud
	var back_quits: bool = tree.quit_on_go_back
	_test_dice(check)
	_test_initiative(check)
	_test_combat_frame(check)
	_test_layout(check)
	_test_party(field, check)
	_tap(field, hud._portrait().get_center())
	check.call(hud.open and hud.sheet_member == 0 and hud.sheet_page == 0, "The portrait opens the fighter sheet.")
	_test_abilities(field, check)
	_test_features(field, check)
	_tap(field, Sheet.tab(hud, 1).get_center())
	check.call(hud.sheet_page == 1, "The Skills tab opens from the fighter sheet.")
	hud.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check.call(not hud.open and tree.quit_on_go_back == back_quits, "Back dismisses the sheet.")

	await _test_sneak(tree, field, check)
	_test_turn(field, check)
	_test_pursuit(tree, field, check)
	_test_recovery(field, check)
	check.call(tree.quit_on_go_back == back_quits, "Exploration restores Android Back after combat.")


static func _test_sneak(tree, field, check: Callable) -> void:
	var encounter = field.encounter
	var hud = field.hud
	var home: Vector2 = encounter._animal.position
	_visit(field, home + Vector2.LEFT * 26)
	check.call(not encounter.active and not encounter.sight.contains(field.player.position),
		"Walking behind the boar is safe even at close range.")
	check.call(field.player.test_move(field.player.global_transform, Vector2.RIGHT * 22),
		"The living boar blocks a walk through its body.")
	check.call(not encounter.sight.contains(Vector2(543, 400))
		and encounter.sight.contains(Vector2(510, 415)),
		"The tree at the west fence casts a shadow in the boar's view.")

	var was_left: bool = hud.settings.left_handed
	for left in [true, false]:
		hud.settings.left_handed = left
		var button: Rect2 = hud._sneak_rect()
		var bag: Rect2 = hud._bag_button()
		check.call(hud.left_handed == left and button.end.y <= bag.position.y
			and button.get_center().x == bag.get_center().x and not button.intersects(hud._portrait()),
			"Sneak stays above the bag on either side.")
		_tap(field, button.get_center())
		check.call(encounter.sneaking and not hud.open and not field.gathering.busy
			and field.controls.finger == field.controls.FREE, "Sneak taps never steer or gather.")
		_tap(field, button.get_center())
		check.call(not encounter.sneaking, "Tap the same button to stand.")
	hud.settings.left_handed = was_left
	field.gathering.busy = true
	_tap(field, hud._sneak_rect().get_center())
	check.call(not encounter.sneaking and field.controls.finger == field.controls.FREE,
		"Gathering prevents an accidental change of stance.")
	field.gathering.busy = false
	var key := InputEventKey.new()
	key.keycode = KEY_SHIFT
	key.pressed = true
	field.controls._input(key)
	check.call(encounter.sneaking, "Shift toggles sneak in the field.")
	_pad(field, JOY_BUTTON_LEFT_STICK)
	check.call(not encounter.sneaking, "A stick click toggles sneak.")

	# Cross the outer edge under normal field movement. A total of 15 meets the DC.
	var rolls := Rolls.new([11, 20])
	encounter.rules = rolls
	_visit(field, ENTRY + Vector2.RIGHT * 4)
	var boar_x: float = home.x - field.player.position.x + 135 - encounter.field_lookahead(135)
	check.call(boar_x > hud._portrait().end.x + 18 and encounter.field_lookahead(240) == 0,
		"A narrow phone frames the boar beside the portrait before the player enters sight.")
	_tap(field, hud._sneak_rect().get_center())
	await tree.physics_frame
	check.call(String(field.hero.animation).begins_with("crouch_")
		and field.reflection.animation == field.hero.animation and field.reflection.frame == field.hero.frame,
		"Idle sneaking shows a crouching fighter and matching reflection.")
	Input.action_press("west")
	for i in 12:
		await tree.physics_frame
	Input.action_release("west")
	check.call(field.player.velocity.length() < field.WALK_SPEED
		and is_equal_approx(field.player.velocity.length(), field.SNEAK_SPEED)
		and field.hero.animation == &"sneak_left" and field.reflection.animation == field.hero.animation
		and field.reflection.frame == field.hero.frame, "Sneak at reduced speed with matching reflected footsteps.")
	check.call(encounter.sight.contains(field.player.position) and encounter.sneaking
		and not encounter.active and rolls.rolls.size() == 1 and encounter.notice.contains("Stealth"),
		"A successful Stealth check leaves the fighter free to keep moving.")
	check.call(encounter.fighter_dice.visible and encounter.fighter_dice.sides == 20
		and encounter.fighter_dice.faces == PackedInt32Array([11]) and not encounter.boar_dice.visible,
		"Stealth displays the natural d20 over the Fighter alone.")
	_tap(field, hud._bag_button().get_center())
	_pad(field, JOY_BUTTON_LEFT_STICK)
	_pad(field, JOY_BUTTON_B)
	for i in 20:
		encounter.advance(0.2)
	check.call(rolls.rolls.size() == 1 and encounter.sneaking and not encounter.active
		and encounter._animal.visible and encounter._animal.position == home and field.gathering.visible,
		"Menus and waiting inside sight neither reroll nor displace the boar.")
	_visit(field, Encounter.SPAWN)
	_visit(field, ENTRY)
	check.call(rolls.rolls.is_empty() and not encounter.active and not encounter.cleared,
		"Leaving and reentering the cone calls for a fresh check.")


static func _test_turn(field, check: Callable) -> void:
	var encounter = field.encounter
	var hud = field.hud
	# Initiative, first hit, the sapped boar's reply, Wind, opportunity attack.
	encounter.rules.rolls = [18, 6, 12, 3, 15, 16, 3, 9, 1]
	_tap(field, hud._sneak_rect().get_center())
	encounter.advance(0.02)
	check.call(encounter.active and not encounter.sneaking and not field.gathering.visible
		and not field.get_tree().quit_on_go_back, "Standing up in plain sight starts initiative.")
	check.call(encounter.locked and not encounter.can_use(Encounter.Action.ATTACK),
		"Initiative must finish before the first action.")
	for i in 12:
		if encounter.boar_dice.rolling:
			break
		encounter.advance(0.2)
	check.call(encounter.preparing and encounter.fighter_dice.rolling and encounter.boar_dice.rolling
		and encounter.fighter_dice.faces == PackedInt32Array([18])
		and encounter.boar_dice.faces == PackedInt32Array([6]) and encounter.rules.rolls[0] == 12,
		"Both initiative dice roll simultaneously and leave the next attack untouched.")
	_finish(encounter, check)
	var duel = encounter.duel
	check.call(duel != null and duel.initiative.first and duel.player_turn and duel.round_number == 1,
		"Winning initiative gives the fighter the first turn.")
	check.call(encounter.log_line.contains("18+2=20") and not encounter.preparing,
		"The initiative total explains the bonus added to the visible die.")
	if duel == null:
		return
	var feet: int = duel.feet
	var second := Initiative.slot(encounter.hud_frame(), 1, 2, false)
	var hint: String = encounter.hint
	_click(field, second.get_center())
	check.call(_centered(field, Encounter.Actor.BOAR) and not hud.open and encounter.hint == hint
		and duel.action and not encounter.locked, "Clicking the current target centers the boar without attacking.")
	var first := Initiative.slot(encounter.hud_frame(), 0, 2, true)
	_tap(field, first.get_center())
	check.call(_centered(field, Encounter.Actor.FIGHTER) and not hud.open,
		"The Fighter's initiative portrait centers the Fighter and leaves the field visible.")
	_tap(field, hud._portrait().get_center())
	check.call(hud.open and hud.sheet_member == 0, "The portrait opens the fighter sheet during a turn.")
	_pad(field, JOY_BUTTON_B)
	check.call(not hud.open and duel.feet == feet and not encounter.locked,
		"Inspecting the fighter in combat must not start a move or spend movement.")
	_pad(field, JOY_BUTTON_BACK)
	check.call(hud.open, "The character sheet stays accessible in combat.")
	_pad(field, JOY_BUTTON_B)
	check.call(not hud.open and not field.get_tree().quit_on_go_back, "Leave combat input captured after the sheet closes.")
	var step: Vector2i = duel.player + Vector2i.LEFT
	var start_x: float = field.camera.position.x
	_pad(field, JOY_BUTTON_DPAD_UP)
	_pad(field, JOY_BUTTON_DPAD_LEFT)
	_pad(field, JOY_BUTTON_A)
	encounter.advance(0.07)
	_pad(field, JOY_BUTTON_DPAD_RIGHT)
	field._follow(0.07)
	check.call(field.camera.position.x < start_x and field.camera.position.x > field.player.position.x
		and _centered(field, Encounter.Actor.FIGHTER), "Follow the walking Fighter even if another input is ignored.")
	_finish(encounter, check)
	check.call(field.player.position == encounter.point(step) and duel.feet == 25 and duel.action,
		"A five-foot step on the road preserves the action.")
	_pad(field, JOY_BUTTON_X)
	encounter.advance(0.07)
	check.call(encounter._motion == "walk" and _centered(field, Encounter.Actor.FIGHTER),
		"Follow the Fighter while approaching an attack target.")
	for i in 10:
		if encounter.fighter_dice.visible and not encounter.fighter_dice.rolling:
			break
		encounter.advance(0.2)
	check.call(encounter.fighter_dice.sides == 20 and encounter.fighter_dice.faces == PackedInt32Array([12]),
		"An attack lands on the d20 that determined the hit.")
	_finish(encounter, check)
	check.call(encounter.fighter_dice.sides == 8 and encounter.fighter_dice.faces == PackedInt32Array([3]),
		"The Fighter rolls a d8 for damage after the attack roll.")
	check.call(duel.adjacent() and encounter.rules.boar_hp == 7 and not duel.action and duel.bonus,
		"Attack closes the gap and spends only the action.")
	_pad(field, JOY_BUTTON_A)
	check.call(_centered(field, Encounter.Actor.BOAR), "End turn centers the boar before its attack.")
	for i in 10:
		if encounter.boar_dice.visible and not encounter.boar_dice.rolling:
			break
		encounter.advance(0.2)
	check.call(duel.turn_index == 1 and not duel.player_turn
		and encounter.boar_dice.faces == PackedInt32Array([15, 16]) and encounter.boar_dice.kept == 0,
		"The sapped boar rolls two d20s and keeps the lower number.")
	_finish(encounter, check)
	check.call(encounter.boar_dice.sides == 6 and encounter.boar_dice.faces == PackedInt32Array([3]),
		"Boar damage is a separate d6 over the boar.")
	check.call(duel.round_number == 2 and duel.player_turn and encounter.rules.hp == 8
		and encounter.can_use(Encounter.Action.WIND), "The boar hits and returns control to the fighter.")
	_tap(field, hud.battle.button(Encounter.Action.WIND).get_center())
	_finish(encounter, check)
	check.call(encounter.rules.hp == encounter.rules.MAX_HP and encounter.rules.winds == 1
		and not duel.bonus and duel.action, "Second Wind heals and leaves the main action available.")

	var away: Vector2i = duel.player + Vector2i.RIGHT
	encounter.move_to(away)
	check.call(encounter.rules.reaction and not encounter.locked and encounter.cursor == away,
		"Warn before leaving melee reach.")
	encounter.move_to(away)
	check.call(encounter.boar_dice.rolling and duel.turn_index == 0 and duel.player_turn
		and encounter.camera_actor != Encounter.Actor.BOAR,
		"A boar reaction leaves the camera and turn marker alone.")
	_finish(encounter, check)
	check.call(not encounter.rules.reaction and duel.player == away,
		"The confirmed move resolves exactly one opportunity attack.")
	check.call(encounter.boar_dice.sides == 20 and encounter.boar_dice.faces == PackedInt32Array([1]),
		"An opportunity miss shows only the boar's d20 during the Fighter's turn.")
	var feet_before: Vector2 = field.player.position
	encounter.act(Encounter.Action.FLEE)
	encounter.advance(0.2)
	check.call(not encounter.active and field.player.position == feet_before
		and encounter.rules.boar_hp == 7 and encounter.rules.winds == 1,
		"Disengaging preserves positions, wounds and spent resources.")
	check.call(not encounter.fighter_dice.visible and not encounter.boar_dice.visible,
		"Leaving combat clears both overhead rolls.")


static func _test_pursuit(tree, field, check: Callable) -> void:
	var encounter = field.encounter
	var home: Vector2 = encounter._animal.position
	var back_quits: bool = tree.quit_on_go_back
	_visit(field, Encounter.SPAWN)
	# No Stealth roll while walking. The boar wins initiative, approaches and misses.
	encounter.rules.rolls = [1, 20, 1]
	_visit(field, ENTRY)
	_finish(encounter, check)
	check.call(encounter.duel != null and not encounter.duel.initiative.first
		and encounter.duel.player_turn and encounter.duel.adjacent() and encounter.rules.rolls.is_empty(),
		"An exposed fighter enters combat directly and the boar takes its opening turn.")
	check.call(encounter.duel.turn_index == 1, "The Fighter acts second when the boar wins.")
	var slot := Initiative.slot(encounter.hud_frame(), 1, 2, true)
	_tap(field, slot.get_center())
	check.call(_centered(field, Encounter.Actor.FIGHTER) and not field.hud.open,
		"Camera taps follow the Fighter into slot two when the boar wins initiative.")
	var pursued: Vector2 = encounter._animal.position
	encounter.act(Encounter.Action.FLEE)
	encounter.advance(0.2)
	check.call(not encounter.active and not encounter.cleared and pursued != home
		and encounter._animal.position == pursued and encounter._animal.visible
		and field.gathering.visible and tree.quit_on_go_back == back_quits,
		"A charging boar stays where it stopped when the fighter flees.")


static func _test_recovery(field, check: Callable) -> void:
	var encounter = field.encounter
	var pack = field.gathering.pack
	var boar: Vector2 = encounter._animal.position
	_visit(field, Encounter.SPAWN)
	# Miss the DC by one, lose initiative and take a lethal charge.
	encounter.rules.rolls = [10, 1, 19, 20, 6, 6, 6, 6]
	_pad(field, JOY_BUTTON_LEFT_STICK)
	_visit(field, boar + Vector2.RIGHT * (Encounter.SIGHT_RANGE - 1))
	check.call(encounter.active and not encounter.sneaking and encounter.log_line.contains("Stealth"),
		"Failed Stealth starts a fight in the field.")
	_finish(encounter, check)
	encounter.advance(0.2)
	check.call(not encounter.active and not encounter.cleared and field.player.position == Encounter.SPAWN
		and encounter.rules.hp == 12 and field.gathering.pack == pack and encounter.rules.boar_hp == 7
		and encounter._animal.position != boar, "Recover with the pack while the wounded boar stays put.")

	# Approach from behind and voluntarily engage the same boar.
	boar = encounter._animal.position
	_visit(field, boar + Vector2.LEFT * 26)
	field._follow(5.0)
	field.camera.force_update_scroll()
	encounter.rules.rolls = [18, 6, 12, 4]
	_tap(field, encounter.get_global_transform_with_canvas() * (boar + Vector2.UP * 12))
	_finish(encounter, check)
	check.call(encounter.active and encounter.duel.adjacent(), "Tap the nearby boar to engage voluntarily.")
	encounter.act(Encounter.Action.ATTACK)
	_finish(encounter, check)
	_visit(field, boar + Vector2.RIGHT * 26)
	check.call(encounter.cleared and not encounter.active and encounter.rules.boar_hp == 0
		and encounter._animal.position == boar and encounter._animal.visible and field.gathering.visible
		and encounter.sight.polygon.is_empty() and not encounter.try_engage(),
		"The fallen boar remains in the field and can no longer engage.")
