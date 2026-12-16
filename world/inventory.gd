extends Resource
## A pack belongs to one traveller. Never mutate the shared item catalogue.

enum Item { STICK, STONE, MUSHROOM, BERRIES, CATTAIL, AXE, TIMBER }
const NAMES := ["Stick", "Stone", "Mushroom", "Berries", "Cattail", "Stone axe", "Timber"]
const NOTES := [
	"A sturdy branch for split rails.",
	"For axe heads and fire rings.",
	"A red cap from the forest floor.",
	"A handful of wild fruit.",
	"Strong fibres for tools and rails.",
	"Chop trees  •  1d6 + 3  •  Vex",
	"Mend a fence or build a fire.",
]
const REPAIR := {Item.STICK: 3, Item.CATTAIL: 2}
const TIMBER_REPAIR := {Item.TIMBER: 1, Item.CATTAIL: 2}
const AXE_RECIPE := {Item.STICK: 1, Item.STONE: 1, Item.CATTAIL: 1}
const CAMP_RECIPE := {Item.STONE: 2, Item.TIMBER: 2}
const RECIPES := {Item.AXE: AXE_RECIPE}
const CAPACITY := 8
const LIMIT := 4

class Stack:
	var item: int
	var count := 0

	func _init(kind: int) -> void:
		item = kind

var slots: Array[Stack] = []
# Equipment stays in its slot. With no tool selected the Fighter uses a sword.
var equipped := -1


func _init() -> void:
	slots.resize(CAPACITY)


func snapshot() -> Dictionary:
	var saved := []
	for stack in slots:
		saved.append({item=stack.item, count=stack.count} if stack else null)
	return {slots=saved, equipped=equipped}


static func valid_stack(data: Dictionary) -> bool:
	return data.get("item") is int and data.item >= 0 and data.item < NAMES.size() \
		and data.get("count") is int and data.count > 0 and data.count <= LIMIT \
		and (data.item != Item.AXE or data.count == 1)


static func valid_snapshot(data: Dictionary) -> bool:
	if not data.get("slots") is Array or data.slots.size() != CAPACITY or not data.get("equipped") is int:
		return false
	var has_axe := false
	for value in data.slots:
		if value == null:
			continue
		if not value is Dictionary or not valid_stack(value):
			return false
		if value.item == Item.AXE:
			if has_axe:
				return false
			has_axe = true
	return data.equipped == -1 or (data.equipped == Item.AXE and has_axe)


func restore(data: Dictionary) -> void:
	# Preserve gaps and partial stacks. Using add() would reorder the pack.
	for i in CAPACITY:
		var value = data.slots[i]
		slots[i] = null
		if value != null:
			slots[i] = Stack.new(value.item)
			slots[i].count = value.count
	equipped = data.equipped
	emit_changed()


func count(item: int) -> int:
	var total := 0
	for stack in slots:
		if stack and stack.item == item:
			total += stack.count
	return total


func can_add(item: int, amount: int) -> bool:
	if item < 0 or item >= NAMES.size() or amount <= 0:
		return false
	if item == Item.AXE:
		return amount == 1 and count(item) == 0 and slots.has(null)
	var free := 0
	for stack in slots:
		if not stack:
			free += LIMIT
		elif stack.item == item:
			free += LIMIT - stack.count
	return free >= amount


func add(item: int, amount := 1) -> bool:
	# A dropped stack can span multiple slots. Take all of it or leave it intact.
	if not can_add(item, amount):
		return false
	_insert(item, amount)
	emit_changed()
	return true


func _insert(item: int, amount: int) -> void:
	for existing in [true, false]:
		for i in slots.size():
			var stack := slots[i]
			if existing:
				if not stack or stack.item != item:
					continue
			elif stack:
				continue
			else:
				stack = Stack.new(item)
				slots[i] = stack
			var take := mini(LIMIT - stack.count, amount)
			stack.count += take
			amount -= take
			if amount == 0:
				return


func take_slot(index: int) -> Stack:
	if index < 0 or index >= slots.size() or not slots[index]:
		return null
	var stack := slots[index]
	slots[index] = null
	if equipped == stack.item:
		equipped = -1
	emit_changed()
	return stack


func toggle_equip(index: int) -> bool:
	if index < 0 or index >= slots.size() or not slots[index] or slots[index].item != Item.AXE:
		return false
	equipped = -1 if equipped == Item.AXE else Item.AXE
	emit_changed()
	return true


func can_craft(item: int) -> bool:
	if not RECIPES.has(item) or count(item) > 0:
		return false
	var recipe: Dictionary = RECIPES[item]
	if not has_materials(recipe):
		return false
	# A full pack is fine when consuming ingredients frees a slot. Match
	# the newest-first consumption order, even with several partial stacks.
	if slots.has(null):
		return true
	for ingredient in recipe:
		for i in range(slots.size() - 1, -1, -1):
			var stack := slots[i]
			if stack.item == ingredient:
				if stack.count <= recipe[ingredient]:
					return true
				break
	return false


func craft(item: int) -> bool:
	if not can_craft(item):
		return false
	# Observers see one transaction, including the newly equipped tool.
	_remove(RECIPES[item])
	_insert(item, 1)
	equipped = item
	emit_changed()
	return true


func has_materials(recipe: Dictionary) -> bool:
	for item in recipe:
		if count(item) < recipe[item]:
			return false
	return true


func consume(recipe: Dictionary) -> bool:
	if not has_materials(recipe):
		return false
	_remove(recipe)
	emit_changed()
	return true


func _remove(recipe: Dictionary) -> void:
	for item in recipe:
		var remaining: int = recipe[item]
		# Empty the newest stacks first so earlier slots stay occupied.
		for i in range(slots.size() - 1, -1, -1):
			var stack := slots[i]
			if stack and stack.item == item:
				var used := mini(remaining, stack.count)
				remaining -= used
				stack.count -= used
				if stack.count == 0:
					slots[i] = null
					if equipped == item:
						equipped = -1
				if remaining == 0:
					break
