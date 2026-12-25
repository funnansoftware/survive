extends Resource
## Each traveller or storage chest owns its slots. Never mutate the shared item catalogue.

# Item IDs are stored in save files, including dropped stacks.
enum Item { STICK, STONE, MUSHROOM, BERRIES, CATTAIL, AXE, TIMBER, MEAT, HIDE, BONE, ROAST, STEW, CLOAK }
const NAMES := [
	"Stick", "Stone", "Mushroom", "Berries", "Cattail", "Stone axe", "Timber",
	"Raw meat", "Hide", "Bone", "Roast", "Stew", "Hide cloak",
]
const NOTES := [
	"A sturdy branch for split rails.",
	"For axes, fires and foundations.",
	"Cook with raw meat for stew.",
	"Eat for 4 hours of food.",
	"Strong fibres for tools and rails.",
	"Chop trees  •  1d6 + 3  •  Vex",
	"For repairs, fires and furniture.",
	"Cook at a campfire first.",
	"Make a warm hide cloak.",
	"A clasp for a hide cloak.",
	"Eat for 12 hours of food.",
	"Eat for 18 hours of food.",
	"Wear for +1 AC.",
]
const REPAIR := {Item.STICK: 3, Item.CATTAIL: 2}
const TIMBER_REPAIR := {Item.TIMBER: 1, Item.CATTAIL: 2}
const AXE_RECIPE := {Item.STICK: 1, Item.STONE: 1, Item.CATTAIL: 1}
const CAMP_RECIPE := {Item.STONE: 2, Item.TIMBER: 2}
const CLOAK_RECIPE := {Item.HIDE: 1, Item.BONE: 1, Item.CATTAIL: 1}
const RECIPES := {Item.AXE: AXE_RECIPE, Item.CLOAK: CLOAK_RECIPE}
const COOKING := {
	Item.ROAST: {Item.MEAT: 1},
	Item.STEW: {Item.MEAT: 1, Item.MUSHROOM: 1},
}
const FOOD := {Item.BERRIES: 4, Item.ROAST: 12, Item.STEW: 18}
const UNIQUE := [Item.AXE, Item.CLOAK]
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
var cloak_equipped := false


func _init() -> void:
	slots.resize(CAPACITY)


func snapshot() -> Dictionary:
	var saved := []
	for stack in slots:
		saved.append({item=stack.item, count=stack.count} if stack else null)
	return {slots=saved, equipped=equipped, cloak_equipped=cloak_equipped}


static func valid_stack(data: Dictionary) -> bool:
	return data.get("item") is int and data.item >= 0 and data.item < NAMES.size() \
		and data.get("count") is int and data.count > 0 and data.count <= LIMIT \
		and (data.item not in UNIQUE or data.count == 1)


static func valid_snapshot(data: Dictionary) -> bool:
	if not data.get("slots") is Array or data.slots.size() != CAPACITY or not data.get("equipped") is int:
		return false
	if not data.get("cloak_equipped", false) is bool:
		return false
	var gear := {}
	for value in data.slots:
		if value == null:
			continue
		if not value is Dictionary or not valid_stack(value):
			return false
		if value.item in UNIQUE:
			if gear.has(value.item):
				return false
			gear[value.item] = true
	return (data.equipped == -1 or (data.equipped == Item.AXE and gear.has(Item.AXE))) \
		and (not data.get("cloak_equipped", false) or gear.has(Item.CLOAK))


func restore(data: Dictionary) -> void:
	# Preserve gaps and partial stacks. Using add() would reorder the pack.
	for i in CAPACITY:
		var value = data.slots[i]
		slots[i] = null
		if value != null:
			slots[i] = Stack.new(value.item)
			slots[i].count = value.count
	equipped = data.equipped
	cloak_equipped = data.get("cloak_equipped", false)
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
	if item in UNIQUE:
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


func _clear_slot(index: int) -> void:
	var item := slots[index].item
	slots[index] = null
	if item == Item.CLOAK:
		cloak_equipped = false
	elif equipped == item:
		equipped = -1


func take_slot(index: int) -> Stack:
	if index < 0 or index >= slots.size() or not slots[index]:
		return null
	var stack := slots[index]
	_clear_slot(index)
	emit_changed()
	return stack


func transfer_to(other: Resource, index: int) -> bool:
	if not other or other == self or other.get_script() != get_script():
		return false
	if index < 0 or index >= slots.size() or not slots[index]:
		return false
	var stack := slots[index]
	if not other.can_add(stack.item, stack.count):
		return false
	# Keep callbacks, including autosave, from observing a half-finished move.
	other._insert(stack.item, stack.count)
	_clear_slot(index)
	emit_changed()
	other.emit_changed()
	return true


func take_food(index: int) -> int:
	if index < 0 or index >= slots.size() or not slots[index]:
		return 0
	var stack := slots[index]
	if not FOOD.has(stack.item):
		return 0
	stack.count -= 1
	if stack.count == 0:
		_clear_slot(index)
	emit_changed()
	return FOOD[stack.item]


func is_equipped(item: int) -> bool:
	return cloak_equipped if item == Item.CLOAK else item == Item.AXE and equipped == item


func toggle_equip(index: int) -> bool:
	if index < 0 or index >= slots.size() or not slots[index]:
		return false
	match slots[index].item:
		Item.AXE:
			equipped = -1 if equipped == Item.AXE else Item.AXE
		Item.CLOAK:
			cloak_equipped = not cloak_equipped
		_:
			return false
	emit_changed()
	return true


func _can_make(item: int, recipe: Dictionary) -> bool:
	if not has_materials(recipe):
		return false
	if can_add(item, 1):
		return true
	# A full pack is fine when consuming ingredients frees a slot. Match
	# the newest-first consumption order, even with several partial stacks.
	for ingredient in recipe:
		for i in range(slots.size() - 1, -1, -1):
			var stack := slots[i]
			if stack.item == ingredient:
				if stack.count <= recipe[ingredient]:
					return true
				break
	return false


func can_craft(item: int) -> bool:
	return RECIPES.has(item) and count(item) == 0 and _can_make(item, RECIPES[item])


func craft(item: int) -> bool:
	if not can_craft(item):
		return false
	# Observers see one transaction, including the newly equipped gear.
	_remove(RECIPES[item])
	_insert(item, 1)
	if item == Item.CLOAK:
		cloak_equipped = true
	else:
		equipped = item
	emit_changed()
	return true


func can_cook(item: int) -> bool:
	return COOKING.has(item) and _can_make(item, COOKING[item])


func cook(item: int) -> bool:
	if not can_cook(item):
		return false
	_remove(COOKING[item])
	_insert(item, 1)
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
					_clear_slot(i)
				if remaining == 0:
					break
