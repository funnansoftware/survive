extends RefCounted

const Pack := preload("res://world/inventory.gd")
const Item := Pack.Item


static func run(check: Callable) -> void:
	var pack := Pack.new()
	var chest := Pack.new()
	pack.add(Item.TIMBER, 6)
	chest.add(Item.TIMBER, 3)
	chest.add(Item.STONE, 28)
	var events := []
	var carried: WeakRef = weakref(pack)
	var stored: WeakRef = weakref(chest)
	pack.changed.connect(func(): events.append(stored.get_ref().count(Item.TIMBER)))
	chest.changed.connect(func(): events.append(carried.get_ref().count(Item.TIMBER)))
	var before := [pack.snapshot(), chest.snapshot()]
	check.call(not pack.transfer_to(chest, 1) and not pack.transfer_to(pack, 0)
		and not pack.transfer_to(chest, -1) and not pack.transfer_to(chest, Pack.CAPACITY)
		and not pack.transfer_to(chest, 2) and [pack.snapshot(), chest.snapshot()] == before
		and events.is_empty(), "Reject invalid transfers and leave a stack intact if only part fits.")
	chest.take_slot(4)
	events.clear()
	check.call(pack.transfer_to(chest, 1) and not pack.slots[1] and pack.slots[0].count == 4
		and chest.slots[0].count == 4 and chest.slots[4].count == 1 and events == [5, 4],
		"Fill partial stacks first. Both notifications observe the completed move exactly once.")
	check.call(chest.transfer_to(pack, 4) and pack.slots[1].count == 1 and not chest.slots[4],
		"Take a stack back from the chest.")
	_gear(check)


static func _gear(check: Callable) -> void:
	var pack := Pack.new()
	var chest := Pack.new()
	pack.add(Item.AXE)
	pack.add(Item.CLOAK)
	pack.toggle_equip(0)
	pack.toggle_equip(1)
	chest.add(Item.AXE)
	check.call(not pack.transfer_to(chest, 0) and pack.is_equipped(Item.AXE)
		and chest.count(Item.AXE) == 1, "Reject duplicate axes without changing equipment.")
	chest.take_slot(0)
	check.call(pack.transfer_to(chest, 0) and pack.equipped == -1 and pack.cloak_equipped
		and pack.transfer_to(chest, 1) and not pack.cloak_equipped
		and chest.equipped == -1 and not chest.cloak_equipped,
		"Storing a worn item unequips only that item. A chest never wears equipment.")
	var saved := chest.snapshot()
	check.call(Pack.valid_snapshot(saved), "Stored equipment can be saved.")
	chest.restore(saved)
	check.call(chest.transfer_to(pack, 0) and chest.transfer_to(pack, 1)
		and pack.equipped == -1 and not pack.cloak_equipped,
		"Taking gear back leaves it in the pack until explicitly equipped.")
