extends RefCounted
## Continue the woodcraft test with a repaired fence, two felled trees and
## supplies collected from both an authored patch and a clump of cattails.
const Pack := preload("res://world/inventory.gd")
const Gathering := preload("res://world/gathering.gd")


static func run(tree, field, check: Callable) -> void:
	var action: Gathering = field.gathering
	field.player.position = Vector2(1015, 341)
	await tree._frames(2)
	action.interact()
	action.advance(0.7, field.hero, field.reflection, true)
	check.call(action.target and action.target.cut == 6, "Leave one notch in the third tree.")
	var fire: Vector2 = field.player.position + Vector2.DOWN * 25
	action.camp_sites.append(fire)
	action.drop(2)
	action.camp_sites.pop_back()
	var pile := action._sites.back() as Gathering.Spot
	check.call(pile.dropped and pile.sprite.position.distance_to(fire) >= 24,
		"Dropped stacks stay clear of a campfire.")
	var data: Dictionary = bytes_to_var(var_to_bytes(action.snapshot()))
	var fresh = load("res://world/field.tscn").instantiate()
	fresh.save_path = ""
	tree.root.add_child(fresh)
	var loaded: Gathering = fresh.gathering
	var valid := loaded.valid_snapshot(data)
	check.call(valid, "A field snapshot round-trips through Godot's binary format.")
	if not valid:
		fresh.queue_free()
		return
	fresh.player.position = field.player.position
	loaded.restore(data)
	fresh.encounter._update_sight()
	await tree._frames(2)
	check.call(loaded.snapshot() == data and loaded.pack.slots[2] == null
		and fresh.hero.axe_equipped and fresh.encounter.rules.wielding_axe,
		"Restore slots, equipment, ground loot and harvested patches exactly.")
	check.call(loaded.repaired and fresh.encounter._obstacles == field.encounter._obstacles
		and fresh.get_node("Scenery").trees.size() == field.get_node("Scenery").trees.size(),
		"Stumps stay walkable and the repaired gap still blocks sight and movement.")
	check.call(loaded.target and loaded.target.cut == 6
		and loaded.target.sprite.cut_side() == -1 and not loaded.target.sprite.is_processing(),
		"A partial cut retains its side and progress without replaying the swing.")
	var reed := Vector3i(763, 435, Pack.Item.CATTAIL)
	var cut_reed := false
	for node in fresh.get_node("Actors").get_children():
		if node is Sprite2D and node.position == Vector2(reed.x, reed.y) \
				and node.texture == Gathering.ATLAS and node.region_rect.position == Vector2(reed.z, 2) * 24:
			cut_reed = true
	check.call(cut_reed and not loaded._sources[reed].sprite.visible and loaded._sources[reed] not in loaded._sites,
		"The harvested clump shows cut stalks and cannot be gathered twice.")

	var bad := data.duplicate(true)
	bad.pack.slots[0].count = Pack.LIMIT + 1
	check.call(not loaded.valid_snapshot(bad), "Reject overfull stacks.")
	bad = data.duplicate(true)
	bad.pack.slots[0] = null
	check.call(not loaded.valid_snapshot(bad), "Reject an equipped tool missing from the pack.")
	bad = data.duplicate(true)
	bad.drops[0].point = Vector2.INF
	check.call(not loaded.valid_snapshot(bad), "Reject invalid drop coordinates.")
	bad = data.duplicate(true)
	bad.harvested.append(reed)
	check.call(not loaded.valid_snapshot(bad), "Reject duplicate harvests.")
	bad = data.duplicate(true)
	bad.cuts[Vector3i(992, 341, Pack.Item.TIMBER)].progress = 999
	check.call(not loaded.valid_snapshot(bad) and loaded.snapshot() == data,
		"Validation rejects impossible cuts without changing live state.")
	fresh.queue_free()
