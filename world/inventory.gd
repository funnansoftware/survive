extends Resource
## A pack belongs to one traveller. Never mutate the shared item catalogue.

enum Item { STICK, STONE, MUSHROOM, BERRIES, CATTAIL }
const NAMES := ["Stick", "Stone", "Mushroom", "Berries", "Cattail"]
const NOTES := [
	"A sturdy branch for split rails.",
	"A smooth river stone.",
	"A red cap from the forest floor.",
	"A handful of wild fruit.",
	"Strong fibres for binding rails.",
]
const REPAIR := {Item.STICK: 3, Item.CATTAIL: 2}
const CAPACITY := 8
const LIMIT := 4

class Stack:
	var item: int
	var count := 0

	func _init(kind: int) -> void:
		item = kind

var slots: Array[Stack] = []


func _init() -> void:
	slots.resize(CAPACITY)


func count(item: int) -> int:
	var total := 0
	for stack in slots:
		if stack and stack.item == item:
			total += stack.count
	return total


func can_add(item: int, amount: int) -> bool:
	if item < 0 or item >= NAMES.size() or amount <= 0:
		return false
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
				emit_changed()
				return true
	return false


func take_slot(index: int) -> Stack:
	if index < 0 or index >= slots.size() or not slots[index]:
		return null
	var stack := slots[index]
	slots[index] = null
	emit_changed()
	return stack


func has_materials(recipe: Dictionary) -> bool:
	for item in recipe:
		if count(item) < recipe[item]:
			return false
	return true


func consume(recipe: Dictionary) -> bool:
	if not has_materials(recipe):
		return false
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
				if remaining == 0:
					break
	emit_changed()
	return true
