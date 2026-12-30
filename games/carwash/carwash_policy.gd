class_name CarwashPolicy
extends RefCounted
## Deterministic greedy reference policy for Car Wash Tycoon.
## Emits the player actions for one tick in a fixed priority order:
##   1. move: load an empty bay when there is no attendant, otherwise work the
##      current stage of an active bay (leaving the first bay to the detailer
##      when two cars are active)
##   2. buy bays while affordable and below the bay cap
##   3. hire the detailer
##   4. upgrade equipment while affordable
##   5. hire the cashier
##   6. hire the attendant
## The policy is a reference line for par/tests, not an optimal solver.

const Rules := preload("res://games/carwash/carwash_rules.gd")
const MAX_SOLVE_TICKS := 20000


## Actions `[action, arg]` the policy wants to issue at the current tick.
static func actions_for_tick(level: Dictionary, state: Dictionary) -> Array:
	var work := Rules.clone_state(state)
	var out: Array = []
	var empty := -1
	var active: Array = []
	var stages: Array = work["bay_stage"]
	for i in int(work["bays"]):
		if int(stages[i]) < 0:
			if empty < 0:
				empty = i
		else:
			active.append(i)

	# 1. Player movement: load a bay (unless the attendant does it) or work.
	if not bool(work["attendant_hired"]) and empty >= 0 and int(work["queue"]) > 0:
		if Rules.apply_action(level, work, "load_bay", empty):
			out.append(["load_bay", empty])
	elif not active.is_empty():
		var pick := int(active[0])
		if bool(work["detailer_hired"]) and active.size() >= 2:
			pick = int(active[active.size() - 1])
		if Rules.apply_action(level, work, "work", pick):
			out.append(["work", pick])

	# 2. Buy bays up to the cap.
	while true:
		var bay_cost := Rules.next_bay_cost(level, work)
		if bay_cost < 0 or int(work["money"]) < bay_cost:
			break
		if not Rules.apply_action(level, work, "buy_bay"):
			break
		out.append(["buy_bay", 0])

	# 3. Hire the detailer.
	if not bool(work["detailer_hired"]) and int(work["money"]) >= int(level["detailer_cost"]):
		if Rules.apply_action(level, work, "hire_detailer"):
			out.append(["hire_detailer", 0])

	# 4. Upgrade equipment while affordable.
	while true:
		var equip_cost := Rules.next_equipment_upgrade_cost(level, work)
		if equip_cost < 0 or int(work["money"]) < equip_cost:
			break
		if not Rules.apply_action(level, work, "upgrade_equipment"):
			break
		out.append(["upgrade_equipment", 0])

	# 5. Hire the cashier.
	if not bool(work["cashier_hired"]) and int(work["money"]) >= int(level["cashier_cost"]):
		if Rules.apply_action(level, work, "hire_cashier"):
			out.append(["hire_cashier", 0])

	# 6. Hire the attendant.
	if not bool(work["attendant_hired"]) and int(work["money"]) >= int(level["attendant_cost"]):
		if Rules.apply_action(level, work, "hire_attendant"):
			out.append(["hire_attendant", 0])

	return out


## Simulate the policy until win, stuck or `max_ticks`.
## Returns {"solution": [[tick, action, arg], ...], "par_ticks": int,
## "won": bool, "stuck": bool}. `par_ticks` is -1 when the policy did not win.
static func solve(level: Dictionary, max_ticks: int = MAX_SOLVE_TICKS) -> Dictionary:
	var state := Rules.new_state(level)
	var solution: Array = []
	var won := false
	for _i in max_ticks:
		var tick := int(state["tick"])
		var actions := actions_for_tick(level, state)
		for a in actions:
			var pair: Array = a
			solution.append([tick, str(pair[0]), int(pair[1]) if pair.size() > 1 else 0])
		Rules.step(level, state, actions)
		if Rules.is_won(level, state):
			won = true
			break
		if Rules.is_stuck(level, state):
			break
	return {
		"solution": solution,
		"par_ticks": int(state["tick"]) if won else -1,
		"won": won,
		"stuck": Rules.is_stuck(level, state),
	}
