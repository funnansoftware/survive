extends RefCounted
## Exercise the actual input routing, including close gestures on a phone.
const CampTests := preload("res://tests/camp.gd")
const FightTests := preload("res://tests/encounter.gd")


static func _key(field, code: Key) -> void:
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = code
	field.controls._input(event)


static func run(tree, check: Callable) -> void:
	var field = CampTests._open(tree, "")
	field.get_node("Audio").set_muted(true)
	var hud = field.hud
	var hour: float = field.daylight.total_hours
	var food: float = field.encounter.rules.food_hours
	var position: Vector2 = field.player.position
	field.controls.touch_device = true
	for left in [false, true]:
		hud.settings.left_handed = left
		var clock: Rect2 = hud._clock_rect()
		check.call(not clock.intersects(hud._goal_rect()) and not clock.intersects(hud._settings_button()),
			"Leave both top corners free in each layout.")
		FightTests._tap(field, clock.position + Vector2(1, 12))
		check.call(hud._menu == hud.Menu.MAP and field.controls.finger == field.controls.FREE,
			"Tap the compass without steering or picking up the nearby stick.")
		FightTests._tap(field, hud._panel().get_center())
		FightTests._pad(field, JOY_BUTTON_A)
		field.camp.advance(60)
		check.call(hud.open and not field.gathering.busy and field.player.position == position
			and field.daylight.total_hours == hour and field.encounter.rules.food_hours == food,
			"The atlas blocks interactions and pauses hunger and the field clock.")
		hud.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		check.call(not hud.open, "Android Back closes the map.")
	_key(field, KEY_T)
	check.call(hud._menu == hud.Menu.MAP, "T opens the map.")
	_key(field, KEY_ESCAPE)
	check.call(not hud.open, "Escape closes the map.")
	FightTests._pad(field, JOY_BUTTON_RIGHT_STICK)
	check.call(hud._menu == hud.Menu.MAP, "The right stick opens the map.")
	FightTests._pad(field, JOY_BUTTON_B)
	check.call(not hud.open, "B closes the map.")
	field.player.position = Vector2(1750, 400)
	FightTests._tap(field, hud._goal_rect().get_center())
	check.call(hud._menu == hud.Menu.MAP, "Tap the eastern task to locate the crossing.")
	FightTests._tap(field, Vector2(2, 61))
	check.call(not hud.open, "A tap outside the map closes it.")
	field.queue_free()
	await tree.process_frame
