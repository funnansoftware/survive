extends RefCounted
## Exercise camp and pack actions through the field's touch and controller bindings.
const CampTests := preload("res://tests/camp.gd")
const Controls := preload("res://tests/encounter.gd")
const Item := preload("res://world/inventory.gd").Item


static func _cook(field, check: Callable) -> void:
	var pack = field.gathering.pack
	var camp = field.camp
	var hud = field.hud
	var ui = hud.campsite
	pack.add(Item.MEAT, 2)
	pack.add(Item.MUSHROOM)
	pack.add(Item.BERRIES)
	pack.add(Item.STONE, 2)
	pack.add(Item.TIMBER, 2)
	check.call(camp.build(camp.suggested_site()), "Build a fire for cooking near the crossroads.")
	var feet: Vector2 = field.player.position
	field.player.position += Vector2.LEFT * 150
	camp.update_nearest()
	check.call(not camp.cook(Item.ROAST) and pack.count(Item.MEAT) == 2,
		"Cooking requires an accessible fire within reach.")
	field.player.position = feet
	camp.update_nearest()
	var boar = field.encounter._animal
	var den: Vector2 = boar.position
	boar.position = feet + Vector2.LEFT * 70
	check.call(not camp.can_cook(Item.STEW) and not camp.cook(Item.STEW) and pack.count(Item.MEAT) == 2,
		"Wildlife that prevents resting also prevents cooking.")
	boar.position = den
	var food: float = field.encounter.rules.food_hours
	Controls._tap(field, ui._prompt().get_center())
	Controls._tap(field, ui.camp_tab(true).get_center())
	check.call(hud._menu == hud.Menu.REST and ui.cooking and ui.meal == Item.ROAST,
		"Tap Camp then Cook to open the roast recipe.")
	Controls._tap(field, ui.meal_button(Item.STEW).get_center())
	Controls._tap(field, ui.cook_button().get_center())
	check.call(hud.open and ui.cooking and pack.count(Item.STEW) == 1 and pack.count(Item.MEAT) == 1
		and not pack.count(Item.MUSHROOM), "Cooking stew spends one meat and one mushroom and keeps the menu open.")
	Controls._pad(field, JOY_BUTTON_LEFT_SHOULDER)
	check.call(not ui.cooking and hud.open, "Use a shoulder button to return to the rest tab.")
	Controls._pad(field, JOY_BUTTON_RIGHT_SHOULDER)
	Controls._pad(field, JOY_BUTTON_DPAD_UP)
	Controls._pad(field, JOY_BUTTON_A)
	check.call(ui.cooking and pack.count(Item.ROAST) == 1 and not pack.count(Item.MEAT)
		and field.encounter.rules.food_hours == food, "Cook the remaining meat with the gamepad. Save both meals for later.")
	Controls._pad(field, JOY_BUTTON_B)


static func _eat(field, check: Callable) -> void:
	var pack = field.gathering.pack
	var hud = field.hud
	var rules = field.encounter.rules
	rules.food_hours = 4.0
	# The roast and stew filled the slots vacated by meat and mushrooms.
	Controls._tap(field, hud._bag_button().get_center())
	Controls._tap(field, hud._slot(0).get_center())
	Controls._tap(field, hud._equip_button().get_center())
	check.call(hud.open and not pack.count(Item.ROAST) and rules.food_hours == 16,
		"Eat a roast from the pack for twelve hours of food.")
	Controls._pad(field, JOY_BUTTON_DPAD_RIGHT)
	Controls._pad(field, JOY_BUTTON_A)
	check.call(hud.open and not pack.count(Item.STEW) and rules.food_hours == rules.FOOD_MAX,
		"Eat the stew with A and cap food at one day.")
	Controls._tap(field, hud._slot(2).get_center())
	Controls._tap(field, hud._equip_button().get_center())
	check.call(pack.count(Item.BERRIES) == 1 and not field.camp.eat(2),
		"A full Fighter keeps the last berries.")
	Controls._pad(field, JOY_BUTTON_B)


static func _cloak(field, check: Callable) -> void:
	var pack = field.gathering.pack
	var hud = field.hud
	var rules = field.encounter.rules
	var base: int = rules.armor_class()
	for item in [Item.HIDE, Item.BONE, Item.CATTAIL]:
		pack.add(item)
	Controls._tap(field, hud._bag_button().get_center())
	Controls._tap(field, hud._pack_tab(true).get_center())
	Controls._tap(field, hud.campsite.cloak_tab().get_center())
	Controls._tap(field, hud._craft_button().get_center())
	check.call(pack.cloak_equipped and rules.armor_class() == base + 1
		and field.hero.cloak_equipped and field.reflection.cloak_equipped,
		"Crafting a cloak updates both sprites and armor class immediately.")
	Controls._tap(field, hud._pack_tab(false).get_center())
	Controls._tap(field, hud._equip_button().get_center())
	check.call(not pack.cloak_equipped and rules.armor_class() == base
		and not field.hero.cloak_equipped and not field.reflection.cloak_equipped,
		"Remove the selected cloak to clear its layers and bonus.")
	Controls._pad(field, JOY_BUTTON_A)
	check.call(pack.cloak_equipped and rules.armor_class() == base + 1 and field.reflection.cloak_equipped,
		"Use A to put the cloak back on.")
	Controls._pad(field, JOY_BUTTON_X)
	check.call(not hud.open and not pack.count(Item.CLOAK) and rules.armor_class() == base
		and not field.hero.cloak_equipped and not field.reflection.cloak_equipped,
		"Putting down the equipped cloak clears the bonus and both sprites.")


static func run(tree, check: Callable) -> void:
	var field = CampTests._open(tree, "")
	await tree.physics_frame
	_cook(field, check)
	_eat(field, check)
	_cloak(field, check)
	field.queue_free()
	await tree.process_frame
