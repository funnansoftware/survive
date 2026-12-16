extends RefCounted

const Duel := preload("res://rules/duel.gd")
const Grid := preload("res://rules/battle_grid.gd")
const Rolls := preload("res://tests/fighter_rules.gd").Scripted


static func run(check: Callable) -> void:
	var grid := Grid.new()
	var start := Vector2i(1, 2)
	var end := Vector2i(6, 2)
	var fighter_first := [Duel.Actor.FIGHTER, Duel.Actor.BOAR]
	var boar_first := [Duel.Actor.BOAR, Duel.Actor.FIGHTER]
	var tie := Duel.new(Rolls.new([7, 9]), grid, start, end)
	check.call(tie.turn_order == fighter_first and tie.turn_index == 0 and tie.player_turn,
		"On equal initiative totals the Fighter takes the first slot.")
	var duel := Duel.new(Rolls.new([14, 10, 12, 1, 19, 3]), grid, start, end)
	check.call(duel.player_turn and duel.round_number == 1 and duel.feet == 30
		and duel.action and duel.bonus, "A fighter who wins initiative opens the first round.")
	check.call(duel.attack().is_empty() and duel.action and duel.wind() == 0 and duel.bonus,
		"Out-of-reach attacks and unnecessary healing do not spend actions.")
	var east := start + Vector2i.RIGHT
	grid.difficult[east] = true
	check.call(duel.reachable()[east] == 10 and duel.route(east) == [east]
		and duel.step(east) and duel.feet == 20, "Preview and movement agree on terrain costs.")
	check.call(not duel.step(end) and duel.player == east and duel.feet == 20, "No skipped cells.")
	for cell in duel.approach():
		duel.step(cell)
	check.call(duel.adjacent() and not duel.step(end) and duel.feet == 5,
		"Stop in reach without stepping onto the boar.")
	check.call(duel.attack().success and duel.attack().is_empty() and not duel.dodge(),
		"A fighter gets only one attack or Dodge per turn.")
	var away := duel.player + Vector2i.LEFT
	check.call(duel.provokes(away) and not duel.provokes(end), "Only a legal exit provokes.")
	check.call(duel.opportunity().edge == -1 and not duel.rules.sapped
		and duel.opportunity().is_empty() and not duel.provokes(away),
		"Sap affects the reaction, which only happens once.")
	check.call(duel.step(away) and duel.feet == 0 and not duel.step(away + Vector2i.LEFT),
		"An attack leaves movement available until the budget runs out.")
	duel.end_turn()
	check.call(not duel.player_turn and duel.round_number == 1 and duel.rules.reaction
		and duel.feet == 40 and not duel.dodge() and duel.wind() == 0,
		"The boar regains its reaction and has no fighter abilities.")
	check.call(duel.turn_order == fighter_first and duel.turn_index == 1,
		"Turn changes advance the marker without rearranging the row.")
	duel.end_turn()
	check.call(duel.round_number == 2 and duel.feet == 30, "Round two starts with the winner.")

	grid.difficult.clear()
	var rush := Duel.new(Rolls.new([1, 17, 13, 1, 2, 2, 16, 6]), grid, start, end)
	check.call(rush.turn_order == boar_first and rush.turn_index == 0 and not rush.player_turn
		and duel.turn_order == fighter_first and Duel.ROSTER == fighter_first,
		"Winning initiative puts the boar first only for that encounter.")
	var steps := rush.approach()
	for cell in steps:
		rush.step(cell)
	check.call(rush.attack(Grid.charge(end, steps, start)).success and rush.rules.prone
		and rush.feet == 20 and rush.attack().is_empty(), "Boar can win initiative and charge.")
	rush.end_turn()
	check.call(rush.player_turn and rush.stood and not rush.rules.prone and rush.feet == 15,
		"Standing spends half the fighter's speed.")
	check.call(rush.dodge() and rush.wind() == 3 and rush.wind() == 0 and rush.rules.hp == 11,
		"Second Wind uses a separate bonus action.")
	rush.end_turn()
	check.call(rush.turn_index == 0 and rush.turn_order == boar_first,
		"The marker wraps to the boar at the start of round two.")
	check.call(rush.round_number == 2 and rush.attack().edge == -1, "Dodge lasts through the boar turn.")
	rush.end_turn()
	check.call(not rush.rules.dodging and not rush.stood and rush.feet == 30 and rush.bonus,
		"The next fighter turn resets Dodge, speed and actions.")

	var sap := Duel.new(Rolls.new([18, 2, 10, 3, 13, 2]), grid, start, east)
	sap.attack()
	sap.end_turn()
	sap.end_turn()
	check.call(sap.rules.sapped, "Unused Sap still applies during the next fighter turn.")
	sap.end_turn()
	check.call(not sap.rules.sapped, "Unused Sap expires at the end of that turn.")
	sap.end_turn()
	sap.rules.hp = 1
	sap.opportunity()
	check.call(not sap.alive() and not sap.step(start + Vector2i.LEFT) and sap.reachable().is_empty()
		and sap.attack().is_empty() and sap.wind() == 0, "A lethal reaction interrupts the move.")

	var axe := Duel.new(Rolls.new([18, 2, 10, 3, 2, 14, 2]), grid, start, east)
	axe.rules.wielding_axe = true
	check.call(axe.rules.damage_die == 6 and axe.attack().amount == 6
		and axe.rules.vexed and not axe.rules.sapped, "An axe hit grants Vex instead of Sap.")
	axe.end_turn()
	axe.end_turn()
	var follow_up := axe.attack()
	check.call(follow_up.edge == 1 and follow_up.roll == 14 and follow_up.success,
		"Vex grants advantage on the next attack against the boar.")
	axe.end_turn()
	axe.end_turn()
	axe.dodge()
	axe.end_turn()
	check.call(not axe.rules.vexed, "Unused Vex expires at the end of the next turn.")
