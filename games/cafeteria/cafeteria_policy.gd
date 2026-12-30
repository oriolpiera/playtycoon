class_name CafeteriaPolicy
extends RefCounted
## Deterministic greedy reference policy for Cafeteria Tycoon.
## Emits the player actions for one tick in a fixed priority order, keeping at
## least one grounds batch's worth of coins in reserve so the cafe never runs
## dry:
##   1. sell when the tray has coffees
##   2. collect pass coffees while the tray has room
##   3. buy grounds (before the picker is hired) when grounds is low
##   4. hire the picker when affordable
##   5. hire the cashier once the picker is hired
##   6. upgrade the cafe when the machines are full and a tier remains
##   7. buy machines while affordable and the cafe has room
## The policy is a reference line for par/tests, not an optimal solver.

const Rules := preload("res://games/cafeteria/cafeteria_rules.gd")
const MAX_SOLVE_TICKS := 20000


## Actions `[action, arg]` the policy wants to issue at the current tick.
static func actions_for_tick(level: Dictionary, state: Dictionary) -> Array:
	var work := Rules.clone_state(state)
	var out: Array = []
	var reserve := int(level["grounds_bag_cost"])

	# 1. Sell the tray.
	if int(work["tray"]) > 0 and Rules.apply_action(level, work, "sell"):
		out.append(["sell", 0])

	# 2. Collect every pass coffee that fits in the tray.
	while not (work["pass"] as Array).is_empty() and int(work["tray"]) < Rules.tray_capacity(level, work):
		var slot := int((work["pass"] as Array)[0])
		if not Rules.apply_action(level, work, "collect", slot):
			break
		out.append(["collect", slot])

	# 3. Buy grounds manually while there is no picker to restock.
	if not bool(work["picker_hired"]) and int(work["grounds"]) <= int(level["grounds_restock_at"]) \
			and int(work["money"]) >= reserve \
			and Rules.apply_action(level, work, "buy_grounds"):
		out.append(["buy_grounds", 0])

	# 4. Hire the picker.
	if not bool(work["picker_hired"]) \
			and int(work["money"]) - int(level["picker_cost"]) >= reserve \
			and Rules.apply_action(level, work, "hire_picker"):
		out.append(["hire_picker", 0])

	# 5. Hire the cashier once the picker is working.
	if bool(work["picker_hired"]) and not bool(work["cashier_hired"]) \
			and int(work["money"]) - int(level["cashier_cost"]) >= reserve \
			and Rules.apply_action(level, work, "hire_cashier"):
		out.append(["hire_cashier", 0])

	# 6. Upgrade the cafe as soon as the machines are full.
	var upgrade_cost := Rules.next_cafe_upgrade_cost(level, work)
	if upgrade_cost >= 0 and int(work["machines"]) >= Rules.max_machines(level, work) \
			and int(work["money"]) - upgrade_cost >= reserve \
			and Rules.apply_action(level, work, "upgrade_cafe"):
		out.append(["upgrade_cafe", 0])

	# 7. Buy machines while affordable and there is cafe room.
	while true:
		var cost := Rules.next_machine_cost(level, work)
		if cost < 0 or int(work["money"]) - cost < reserve:
			break
		if not Rules.apply_action(level, work, "buy_machine"):
			break
		out.append(["buy_machine", 0])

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
