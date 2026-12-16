extends RefCounted
## The real field controls and animation clock drive the whole craft-to-repair loop.
const Pack := preload("res://world/inventory.gd")
const Item := Pack.Item
const Gathering := preload("res://world/gathering.gd")


static func _capacity(check: Callable) -> void:
	var pack := Pack.new()
	pack.add(Item.STICK, 2)
	pack.add(Item.STONE, 2)
	check.call(not pack.craft(Item.AXE) and pack.count(Item.STICK) == 2,
		"No partial recipe when the binding is missing.")
	pack.add(Item.CATTAIL, 2)
	pack.add(Item.BERRIES, 20)
	check.call(not pack.craft(Item.AXE) and pack.count(Item.CATTAIL) == 2,
		"Keep ingredients when all eight stacks would stay occupied.")
	pack.take_slot(7)
	pack.add(Item.STONE, 3)
	check.call(pack.slots.count(null) == 0 and pack.craft(Item.AXE)
		and pack.slots[7].item == Item.AXE and pack.count(Item.STONE) == 4,
		"A recipe may use the slot it frees, even with multiple stacks of stone.")
	check.call(not pack.craft(Item.AXE) and pack.count(Item.STICK) == 1
		and not pack.toggle_equip(0) and pack.equipped == Item.AXE,
		"Only tools can be equipped. Repeated crafting preserves supplies.")


static func run(tree, field, check: Callable) -> void:
	_capacity(check)
	var action: Gathering = field.gathering
	var pack := action.pack
	var hud = field.hud
	var scenery = field.get_node("Scenery")
	var tree_count: int = scenery.trees.size()
	var trunk := Vector2(849, 367)
	var approach := trunk + Vector2(-23, 7)
	field.player.position = approach
	await tree._frames(2)
	tree._pad(field, JOY_BUTTON_A)
	check.call(not action.busy and hud._icon == Item.AXE and hud._seconds > 0,
		"A bare hand at the trunk hints at the axe recipe.")
	for point in [Vector2(720, 450), Vector2(755, 509), Vector2(763, 435)]:
		field.player.position = point
		await tree._frames(2)
		tree._pad(field, JOY_BUTTON_A)
		await tree._frames(36)
	check.call(pack.can_craft(Item.AXE), "The crossroads supplies one of every ingredient.")
	tree._tap(field, hud._bag_button().get_center())
	tree._tap(field, hud._pack_tab(true).get_center())
	tree._tap(field, hud._craft_button().get_center())
	check.call(hud.crafting and pack.equipped == Item.AXE and pack.slots.count(null) == 7
		and field.hero.axe_equipped and field.reflection.axe_equipped
		and field.encounter.rules.damage_die == 6, "Craft once and switch both poses and the damage die.")
	tree._pad(field, JOY_BUTTON_Y)
	tree._tap(field, hud._equip_button().get_center())
	check.call(not field.hero.axe_equipped and field.encounter.rules.damage_die == 8,
		"The sword returns when the player puts the tool away.")
	tree._pad(field, JOY_BUTTON_A)
	tree._pad(field, JOY_BUTTON_X)
	check.call(not hud.open and pack.equipped == -1 and not field.hero.axe_equipped
		and pack.count(Item.AXE) == 0, "Putting down a tool cannot leave it equipped.")
	var dropped = action._sites.back()
	field.player.position = dropped.sprite.position
	await tree._frames(2)
	tree._pad(field, JOY_BUTTON_A)
	await tree._frames(36)
	tree._pad(field, JOY_BUTTON_Y)
	tree._pad(field, JOY_BUTTON_A)
	tree._pad(field, JOY_BUTTON_B)
	check.call(pack.equipped == Item.AXE, "Recover and equip a dropped tool via the controller.")
	field.player.position = approach
	await tree._frames(2)
	var site := action.target
	check.call(site and site.action == Gathering.Action.CHOP and site.sprite.position == trunk,
		"The sparse tree is available for chopping.")
	if not site or site.action != Gathering.Action.CHOP:
		return
	var obstacles: int = field.encounter._obstacles.size()
	tree._tap(field, Vector2(135, 150))
	tree._pad(field, JOY_BUTTON_A)
	await tree._frames(16)
	check.call(action.busy and site.cut == 0 and field.hero.animation == &"chop_right"
		and field.hero.animation == field.reflection.animation and field.hero.frame == field.reflection.frame,
		"Start a single reflected swing. A repeated input cannot skip contact.")
	Input.action_press("west")
	await tree._frames(29)
	Input.action_release("west")
	check.call(not action.busy and site.cut > 0 and site.cut < site.hardness
		and pack.count(Item.TIMBER) == 0, "Moving interrupts after one hit without awarding timber.")
	field.player.position = approach
	await tree._frames(2)
	tree._pad(field, JOY_BUTTON_A)
	await tree._frames(27)
	check.call(action.busy and scenery.trees.size() == tree_count - 1 and site not in action._sites
		and field.encounter._obstacles.size() == obstacles - 1 and pack.count(Item.TIMBER) == 0,
		"Resume the cut. Open sight and movement as the crown falls, before the reward.")
	await tree._frames(50)
	check.call(not action.busy and pack.count(Item.TIMBER) == 2 and hud._pickups.size() == 1
		and hud._pickups[0].amount == 2 and is_instance_valid(site.sprite)
		and not field.player.test_move(field.player.global_transform, Vector2.RIGHT * 26),
		"Land once, show +2 timber and leave a walkable stump.")
	pack.add(Item.CATTAIL, 2)
	field.player.position = Vector2(574, 414)
	await tree._frames(2)
	tree._pad(field, JOY_BUTTON_A)
	await tree._frames(61)
	check.call(action.repaired and pack.count(Item.TIMBER) == 1 and not pack.count(Item.CATTAIL)
		and pack.equipped == Item.AXE, "Spend one timber and two cattails on the gap.")
	pack.add(Item.TIMBER, 3)
	pack.add(Item.STONE, 24)
	field.player.position = Vector2(918, 325)
	await tree._frames(2)
	tree._pad(field, JOY_BUTTON_A)
	await tree._frames(160)
	var pile = action._sites.back()
	check.call(pile.dropped and pile.item == Item.TIMBER and pile.amount == 3
		and pack.count(Item.TIMBER) == 4, "A full pack leaves the entire yield near the stump.")
	pack.take_slot(7)
	field.player.position = pile.sprite.position
	await tree._frames(2)
	tree._pad(field, JOY_BUTTON_A)
	await tree._frames(36)
	check.call(pack.count(Item.TIMBER) == 7 and pile not in action._sites,
		"Recover the timber later through the usual pickup interaction.")
