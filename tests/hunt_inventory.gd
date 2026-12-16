extends RefCounted

const Pack := preload("res://world/inventory.gd")
const Item := Pack.Item


static func _food(check: Callable) -> void:
	var pack := Pack.new()
	pack.add(Item.MEAT, 2)
	pack.add(Item.BERRIES, 5)
	var before := pack.snapshot()
	check.call(not pack.cook(Item.STEW) and not pack.craft(Item.ROAST)
		and pack.take_food(0) == 0 and pack.take_food(-1) == 0 and pack.take_food(Pack.CAPACITY) == 0
		and pack.snapshot() == before, "Reject raw meat, invalid slots and incomplete recipes without spending food.")
	check.call(pack.take_food(1) == 4 and pack.slots[1].count == 3 and pack.slots[2].count == 1,
		"Eat one berry portion from the selected stack.")
	pack.add(Item.MUSHROOM)
	check.call(pack.cook(Item.STEW) and pack.take_food(3) == 18 and not pack.slots[3]
		and not pack.count(Item.MUSHROOM) and pack.count(Item.MEAT) == 1,
		"Stew uses a mushroom and one portion of raw meat.")
	check.call(pack.cook(Item.ROAST) and pack.take_food(0) == 12 and not pack.count(Item.MEAT),
		"Roast the last meat and eat the meal.")


static func _full_pack(check: Callable) -> void:
	var pack := Pack.new()
	pack.add(Item.MEAT, 3)
	pack.add(Item.STEW, 3)
	pack.add(Item.MUSHROOM, 2)
	pack.add(Item.STONE, 20)
	var events := []
	pack.changed.connect(func(): events.append(true))
	var before := pack.snapshot()
	check.call(not pack.can_cook(Item.ROAST) and not pack.cook(Item.ROAST)
		and pack.snapshot() == before and events.is_empty(), "No space for a roast. Keep every ingredient.")
	check.call(pack.can_cook(Item.STEW) and pack.cook(Item.STEW) and pack.slots[1].count == 4
		and pack.slots.count(null) == 0 and events.size() == 1,
		"Cook directly into the existing stew stack with a single pack change.")
	check.call(pack.cook(Item.STEW) and pack.slots[2].item == Item.STEW and pack.slots[2].count == 1
		and pack.slots[0].count == 1 and events.size() == 2,
		"The final mushroom frees a slot for a second stew stack.")


static func _gear(check: Callable) -> void:
	var pack := Pack.new()
	pack.add(Item.AXE)
	pack.toggle_equip(0)
	var legacy := pack.snapshot()
	legacy.erase("cloak_equipped")
	pack.add(Item.HIDE, 2)
	pack.add(Item.BONE, 2)
	pack.add(Item.CATTAIL, 2)
	check.call(not pack.cook(Item.CLOAK) and pack.craft(Item.CLOAK)
		and pack.is_equipped(Item.AXE) and pack.is_equipped(Item.CLOAK),
		"Crafting a cloak equips it alongside the axe.")
	check.call(pack.has_materials(Pack.CLOAK_RECIPE) and not pack.craft(Item.CLOAK)
		and not pack.add(Item.CLOAK) and not Pack.valid_stack({item=Item.CLOAK, count=2}),
		"Keep at most one cloak even with extra materials.")
	var saved: Dictionary = bytes_to_var(var_to_bytes(pack.snapshot()))
	check.call(pack.toggle_equip(4) and not pack.cloak_equipped and pack.equipped == Item.AXE,
		"Removing the cloak leaves the axe equipped.")
	check.call(Pack.valid_snapshot(saved), "Both pieces of equipment can be saved together.")
	pack.restore(saved)
	check.call(pack.cloak_equipped and pack.take_slot(0).item == Item.AXE and pack.cloak_equipped
		and pack.equipped == -1, "Dropping the axe keeps the restored cloak equipped.")
	check.call(pack.take_slot(4).item == Item.CLOAK and not pack.cloak_equipped,
		"Dropping the cloak removes its armor bonus.")
	saved.slots[5] = saved.slots[4]
	check.call(not Pack.valid_snapshot(saved), "Reject duplicate cloaks in a checkpoint.")
	saved.slots[4] = null
	saved.slots[5] = null
	check.call(not Pack.valid_snapshot(saved), "Reject an equipped cloak missing from the pack.")
	saved.cloak_equipped = 0
	check.call(not Pack.valid_snapshot(saved), "Reject a malformed cloak flag.")
	pack.restore(legacy)
	check.call(Pack.valid_snapshot(legacy) and pack.equipped == Item.AXE and not pack.cloak_equipped,
		"A legacy pack restores its axe without a cloak.")


static func run(check: Callable) -> void:
	_food(check)
	_full_pack(check)
	_gear(check)
