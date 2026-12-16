extends RefCounted
## Exercise the live field, including the turn animations and the return to exploration.
const Encounter := preload("res://world/encounter.gd")
const Sheet := preload("res://world/fighter_sheet.gd")
const Portraits := preload("res://world/party_portraits.gd")
const Rolls := preload("res://tests/fighter_rules.gd").Scripted
const ENTRY := Vector2(577, 450)


static func _tap(field, point: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = point
	for pressed in [true, false]:
		touch.pressed = pressed
		field.controls._input(touch)


static func _finish(encounter, check: Callable) -> void:
	# Advance each pending animation through the same signal as the field clock.
	for i in 32:
		if not encounter.locked:
			return
		encounter.advance(0.2)
	check.call(not encounter.locked, "The turn should finish within the animation budget.")


static func _pad(field, button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	field.controls._input(event)


static func _return_to_trail(field) -> void:
	field.player.position = Encounter.SPAWN
	field.encounter.advance(0.2)
	field.player.position = ENTRY
	field.encounter.advance(0.2)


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
					var board := Rect2(view / 2 - Vector2(117, 62), Vector2(234, 130))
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


static func run(tree, field, check: Callable) -> void:
	var hud = field.hud
	var encounter = field.encounter
	var back_quits: bool = tree.quit_on_go_back
	_test_layout(check)
	_test_party(field, check)
	_tap(field, hud._portrait().get_center())
	check.call(hud.open and hud.sheet_member == 0 and hud.sheet_page == 0, "The portrait opens the fighter sheet.")
	_tap(field, Sheet.tab(hud, 1).get_center())
	check.call(hud.sheet_page == 1, "The Skills tab opens from the fighter sheet.")
	hud.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check.call(not hud.open and tree.quit_on_go_back == back_quits, "Back dismisses the sheet.")

	# Survival, initiative, first hit, the sapped boar's reply, Wind, final hit.
	encounter.rules = Rolls.new([12, 18, 6, 12, 3, 15, 16, 3, 9, 12, 4])
	field.player.position = ENTRY
	await tree.physics_frame
	await tree.physics_frame
	check.call(encounter.mode == Encounter.Mode.TRAIL and encounter.detected
		and not field.gathering.visible and not tree.quit_on_go_back,
		"Discover tracks on the west road and suspend gathering.")
	_tap(field, hud.battle.button(Encounter.Choice.FIGHT).get_center())
	check.call(encounter.locked and not encounter.can_use(Encounter.Action.ATTACK),
		"Initiative must finish before the first action.")
	_finish(encounter, check)
	var duel = encounter.duel
	check.call(duel != null and duel.initiative.first and duel.player_turn and duel.round_number == 1,
		"Winning initiative gives the fighter the first turn.")
	if duel == null:
		return
	var feet: int = duel.feet
	_tap(field, hud._portrait().get_center())
	check.call(hud.open and hud.sheet_member == 0, "The portrait opens the fighter sheet during a turn.")
	_pad(field, JOY_BUTTON_B)
	check.call(not hud.open and duel.feet == feet and not encounter.locked,
		"Inspecting the fighter in combat must not start a move or spend movement.")
	_pad(field, JOY_BUTTON_BACK)
	check.call(hud.open, "The character sheet stays accessible in combat.")
	_pad(field, JOY_BUTTON_B)
	check.call(not hud.open and not tree.quit_on_go_back, "Leave combat input captured after the sheet closes.")
	var step := Vector2i(6, 2)
	_pad(field, JOY_BUTTON_DPAD_UP)
	_pad(field, JOY_BUTTON_DPAD_LEFT)
	_pad(field, JOY_BUTTON_A)
	_finish(encounter, check)
	check.call(field.player.position == Encounter.point(step) and duel.feet == 25 and duel.action,
		"A five-foot step on the road preserves the action.")
	_pad(field, JOY_BUTTON_X)
	_finish(encounter, check)
	check.call(duel.adjacent() and encounter.rules.boar_hp == 7 and not duel.action and duel.bonus,
		"Attack closes the gap and spends only the action.")
	_pad(field, JOY_BUTTON_A)
	_finish(encounter, check)
	check.call(duel.round_number == 2 and duel.player_turn and encounter.rules.hp == 8
		and encounter.can_use(Encounter.Action.WIND), "The boar hits and returns control to the fighter.")
	_tap(field, hud.battle.button(Encounter.Action.WIND).get_center())
	_finish(encounter, check)
	check.call(encounter.rules.hp == encounter.rules.MAX_HP and encounter.rules.winds == 1
		and not duel.bonus and duel.action, "Second Wind heals and leaves the main action available.")
	encounter.act(Encounter.Action.ATTACK)
	_finish(encounter, check)
	check.call(encounter.mode == Encounter.Mode.RESULT and encounter.rules.boar_hp == 0,
		"The finishing hit leads to the victory screen.")

	encounter.resolve(true)
	check.call(encounter.mode == Encounter.Mode.TRAIL and encounter.rules.winds == 2
		and encounter.rules.boar_hp == encounter.rules.BOAR_HP, "Retry restores both combatants.")
	# The boar wins initiative but misses. The final rolls guarantee Stealth with or without cover.
	encounter.rules = Rolls.new([1, 20, 1, 20, 20])
	encounter.choose(Encounter.Choice.FIGHT)
	_finish(encounter, check)
	check.call(encounter.duel != null and not encounter.duel.initiative.first
		and encounter.duel.player_turn and encounter.duel.adjacent(), "The boar takes its opening turn.")
	encounter.act(Encounter.Action.FLEE)
	encounter.advance(0.2)
	check.call(not encounter.active and not encounter.cleared and field.player.position == ENTRY
		and field.gathering.visible and tree.quit_on_go_back == back_quits,
		"Retreat restores free movement without immediately reopening the encounter.")
	_return_to_trail(field)
	check.call(encounter.mode == Encounter.Mode.TRAIL, "Returning to the trail offers another choice.")
	encounter.choose(Encounter.Choice.LEAVE)
	check.call(not encounter.active and not encounter.cleared, "Leaving keeps the encounter available.")
	_return_to_trail(field)
	# A failed sneak leads directly into initiative. Test a lethal charge.
	encounter.detected = false
	encounter.rules = Rolls.new([1, 1, 19, 20, 6, 6, 6, 6])
	var original_pack = field.gathering.pack
	encounter.choose(Encounter.Choice.SNEAK)
	_finish(encounter, check)
	check.call(encounter.mode == Encounter.Mode.RESULT and encounter.rules.hp == 0,
		"Failure to hide can lead to a boar charge and defeat.")
	encounter.resolve(false)
	check.call(not encounter.active and not encounter.cleared and field.player.position == Encounter.SPAWN
		and encounter.rules.hp == 12 and field.gathering.pack == original_pack, "Recover with the original pack.")
	_return_to_trail(field)
	# A move out of reach requires explicit confirmation before spending the reaction.
	encounter.rules = Rolls.new([1, 20, 1, 1])
	encounter.choose(Encounter.Choice.FIGHT)
	_finish(encounter, check)
	var away := Vector2i(8, 2)
	encounter.move_to(away)
	check.call(encounter.rules.reaction and not encounter.locked and encounter.cursor == away,
		"Warn before leaving melee reach.")
	encounter.move_to(away)
	_finish(encounter, check)
	check.call(not encounter.rules.reaction and encounter.duel.player == away,
		"The confirmed move resolves exactly one opportunity attack.")
	encounter.act(Encounter.Action.FLEE)
	_return_to_trail(field)
	encounter.rules = Rolls.new([20, 20])
	encounter.choose(Encounter.Choice.SNEAK)
	_finish(encounter, check)
	check.call(encounter.mode == Encounter.Mode.RESULT and encounter.duel == null,
		"Successful Stealth resolves the encounter without a fight.")
	encounter.resolve(false)
	_return_to_trail(field)
	check.call(encounter.cleared and not encounter.active and field.gathering.visible,
		"Continuing after a successful sneak permanently clears this trail.")
