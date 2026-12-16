extends RefCounted
const Wildlife := preload("res://world/wildlife.gd")
const SPAWN := Vector2(720, 450)


static func run(check: Callable) -> void:
	var boar := CharacterBody2D.new()
	boar.position = Vector2(432, 450)
	var hog := Wildlife.new(Wildlife.Actor.BOAR, boar.position, boar)
	for i in 70:
		hog.advance(0.1, true, SPAWN, [], [])
	check.call(hog.stride == 0 and hog.facing == Vector2.RIGHT, "The boar forages before moving.")
	for i in 40:
		hog.advance(0.1, true, SPAWN, [], [])
	check.call(hog.stride > 0 and hog.sleeping, "The boar walks to a resting place at night.")

	var start := boar.position
	var sound := start + Vector2(80, 0)
	var wall := Rect2(start + Vector2(28, -8), Vector2(14, 16))
	hog.investigate(sound)
	var safe := true
	for i in 27:
		hog.investigate(SPAWN)
		hog.advance(0.1, true, SPAWN, [wall], [])
		safe = safe and not wall.intersects(Rect2(boar.position - Wildlife.HALF, Wildlife.HALF * 2))
	check.call(safe and hog.investigating and boar.position.is_equal_approx(sound),
		"Investigate the original sound around the obstacle even if the traveller moved.")
	var saved: Dictionary = bytes_to_var(var_to_bytes(hog.snapshot()))
	hog.reset()
	hog.advance(2.7, false, SPAWN, [], [])
	check.call(boar.position.is_equal_approx(sound), "Give the player room after disengaging.")
	hog.restore(saved)
	check.call(Wildlife.valid_snapshot(saved) and hog.investigating and hog.snapshot() == saved,
		"Keep a search in progress across a checkpoint.")
	saved.goal = Vector2.INF
	check.call(not Wildlife.valid_snapshot(saved), "Reject an invalid remembered position.")
	hog.flee(sound + Vector2.LEFT * 10)
	hog.advance(0.5, true, SPAWN, [], [])
	check.call(hog.fleeing and boar.position.x > sound.x, "An injured animal can retreat from the player.")
	boar.free()

	var silver := CharacterBody2D.new()
	var dusk := CharacterBody2D.new()
	silver.position = Vector2(1040, 438)
	dusk.position = Vector2(1097, 468)
	var lead := Wildlife.new(Wildlife.Actor.SILVER, silver.position, silver)
	var pup := Wildlife.new(Wildlife.Actor.DUSK, dusk.position, dusk)
	check.call(pup.sleeping and not lead.sleeping, "Wolves take turns guarding the den.")
	safe = true
	for i in 60:
		lead.advance(0.1, true, SPAWN, [], [dusk.position])
		pup.advance(0.1, true, SPAWN, [], [silver.position])
		safe = safe and silver.position.x >= 875 and dusk.position.x >= 875
	check.call(safe and silver.position.x < 920 and dusk.position.x < 985 and not pup.sleeping,
		"At night the pack hunts near the pond but leaves the crossroads clear.")
	silver.free()
	dusk.free()
