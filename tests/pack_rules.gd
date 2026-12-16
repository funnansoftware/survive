extends RefCounted
## Rules tests use a fixed sequence of d20s and damage dice so every
## additional roll, spent reaction or accidental reroll changes the result.
const Duel := preload("res://rules/duel.gd")
const Grid := preload("res://rules/battle_grid.gd")
const Rolls := preload("res://tests/fighter_rules.gd").Scripted
const Actor = Duel.Actor
const CENTER := Vector2i(3, 2)
const WEST := CENTER + Vector2i.LEFT
const EAST := CENTER + Vector2i.RIGHT


static func run(check: Callable) -> void:
	_order(check)
	_routes(check)
	_reactions(check)
	_mastery(check)
	_checkpoint(check)


static func _order(check: Callable) -> void:
	var rules := Rolls.new([10, 12, 19, 3])
	var fight := Duel.new(rules, Grid.new(), CENTER, WEST)
	check.call(fight.dodge(), "Spend an action before the pack arrives.")
	check.call(not fight.join(Actor.SILVER, WEST) and not fight.join(Actor.BOAR, EAST)
		and not fight.join(Actor.DUSK, CENTER) and rules.rolls.size() == 2,
		"An occupied tile or duplicate participant rejects a join without rolling.")
	check.call(fight.join(Actor.SILVER, EAST) and fight.join(Actor.DUSK, Vector2i(6, 2))
		and fight.turn_order == [Actor.SILVER, Actor.FIGHTER, Actor.BOAR, Actor.DUSK]
		and fight.roll_for(Actor.SILVER) == 19 and fight.score_for(Actor.SILVER) == 21
		and fight.player_turn and not fight.action and rules.rolls.is_empty(),
		"Independent initiative preserves the current turn and breaks a tie in the Fighter's favor.")
	fight.end_turn()
	check.call(fight.current_id() == Actor.BOAR and fight.round_number == 1,
		"A high initiative newcomer waits for the next round.")
	fight.retreat(Actor.BOAR)
	check.call(fight.current_id() == Actor.DUSK and fight.round_number == 1,
		"A retreat at the start of a turn gives the next actor its turn.")
	fight.retreat(Actor.DUSK)
	check.call(fight.current_id() == Actor.SILVER and fight.round_number == 2,
		"Removing the last slot wraps initiative once.")
	fight.end_turn()
	fight.retreat(Actor.SILVER)
	check.call(not fight.alive() and fight.reachable().is_empty(), "The last retreat ends combat.")


static func _routes(check: Callable) -> void:
	var wolves := {Actor.SILVER: EAST, Actor.DUSK: EAST + Vector2i.RIGHT}
	var fight := Duel.new(Rolls.new([18, 5, 4]), Grid.new(), CENTER, EAST, {}, wolves)
	check.call(fight.select_target(Actor.DUSK) and not fight.select_target(Actor.BOAR)
		and not fight.reachable().has(EAST) and fight.route(fight.boar).is_empty()
		and not fight.step(EAST) and not fight.step(EAST + Vector2i.UP),
		"Selection cannot bypass either wolf or cut a diagonal corner.")
	for cell in fight.approach():
		check.call(fight.step(cell), "Every step around the nearer wolf is legal.")
	check.call(fight.adjacent() and fight.grid.valid(EAST) and fight.boar == wolves[Actor.DUSK],
		"Approach finds a path around the other wolf without changing terrain.")
	fight.end_turn()
	for cell in fight.approach():
		check.call(fight.step(cell), "The active wolf can flank its ally.")
	check.call(fight.current_id() == Actor.SILVER and fight.adjacent() and fight.target == Actor.DUSK
		and fight.enemies[Actor.SILVER] != fight.enemies[Actor.DUSK], "Pursuit preserves the player's target.")


static func _reactions(check: Callable) -> void:
	var rules := Rolls.new([20, 10, 9, 8, 1, 1, 2, 1])
	var fight := Duel.new(rules, Grid.new(), CENTER, WEST, {}, {Actor.SILVER: WEST, Actor.DUSK: EAST})
	fight.select_target(Actor.DUSK)
	check.call(fight.attack().amount == 4 and rules.hp_for(Actor.DUSK) == 3
		and rules.hp_for(Actor.SILVER) == rules.WOLF_HP and rules.boar_hp == rules.BOAR_HP
		and fight.sapped(Actor.DUSK) and not fight.sapped(Actor.SILVER),
		"Damage and Sap apply only to the selected wolf.")
	var near := CENTER + Vector2i.UP
	var far := near + Vector2i.UP
	check.call(fight.reactors(near, far) == [Actor.SILVER, Actor.DUSK]
		and not fight.provokes(near) and fight.step(near) and fight.provokes(far),
		"Preview both reactions along a path before either happens.")
	check.call(fight.opportunity(Actor.SILVER).edge == 1 and fight.opportunity(Actor.SILVER).is_empty()
		and fight.opportunity(Actor.DUSK).edge == 0 and not fight.provokes(far)
		and rules.rolls.is_empty(), "Pack Tactics and Sap cancel. Each wolf uses its own reaction.")
	fight.end_turn()
	check.call(fight.reaction(Actor.SILVER) and not fight.reaction(Actor.DUSK),
		"Only the active wolf regains its reaction.")
	fight.retreat(Actor.SILVER)
	check.call(fight.attack_edge(Actor.DUSK, false) == 0, "A lone survivor loses Pack Tactics.")


static func _mastery(check: Callable) -> void:
	var rules := Rolls.new([20, 8, 7, 10, 1, 14, 5])
	rules.wielding_axe = true
	var fight := Duel.new(rules, Grid.new(), CENTER, WEST, {}, {Actor.SILVER: WEST, Actor.BOAR: EAST})
	check.call(fight.attack().success and fight.vexed(Actor.SILVER) and fight.select_target(Actor.BOAR)
		and fight.attack_edge(Actor.BOAR, true) == 0 and fight.attack_edge(Actor.SILVER, true) == 1,
		"Vex follows the struck creature when the player switches targets.")
	fight.end_turn()
	var bite := fight.attack(true)
	check.call(bite.edge == 0 and bite.amount == 6 and not rules.prone and rules.rolls.is_empty(),
		"The boar cannot grant Pack Tactics. A wolf cannot make a boar charge.")
	fight.end_turn()
	fight.end_turn()
	fight.end_turn()
	check.call(not fight.vexed(Actor.SILVER), "Vex expires at the end of the next Fighter turn.")


static func _checkpoint(check: Callable) -> void:
	var rules := Rolls.new([8, 6, 17, 8, 1])
	var fight := Duel.new(rules, Grid.new(), CENTER, WEST, {}, {Actor.SILVER: WEST, Actor.DUSK: EAST})
	fight.end_turn()
	fight.select_target(Actor.DUSK)
	fight.attack()
	fight.select_target(Actor.SILVER)
	var turn: Dictionary = bytes_to_var(var_to_bytes(fight.snapshot()))
	var saved := Duel.new(rules, Grid.new(), turn.player, turn.boar, turn)
	check.call(Duel.valid_snapshot(turn) and saved.snapshot() == turn and saved.player_turn
		and saved.turn_index == 1 and not saved.action and saved.target == Actor.SILVER
		and saved.sapped(Actor.DUSK) and rules.rolls.is_empty(), "Reopen a pack turn without rerolling.")
	var broken := turn.duplicate(true)
	broken.enemies[Actor.DUSK] = WEST
	check.call(not Duel.valid_snapshot(broken), "Reject overlapping enemies.")
	broken = turn.duplicate(true)
	broken.enemies[turn.target] = "invalid"
	check.call(not Duel.valid_snapshot(broken), "Reject a malformed selected cell before comparing positions.")
	broken = turn.duplicate(true)
	broken.rolls[Actor.SILVER] = 0
	check.call(not Duel.valid_snapshot(broken), "Reject impossible initiative dice.")
	broken = turn.duplicate(true)
	broken.states[Actor.DUSK].reaction = 42
	check.call(not Duel.valid_snapshot(broken), "Reject invalid reaction state.")
	saved.retreat(Actor.DUSK)
	check.call(Duel.valid_snapshot(saved.snapshot()) and saved.turn_index == 0 and not saved.action,
		"Removing an earlier slot preserves the current player's spent action.")
