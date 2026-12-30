class_name LaundryPolicy
extends RefCounted
## Deterministic greedy reference policy for Laundry Tycoon.
## Emits the player actions for one tick in a fixed priority order, keeping at
## least one soap bag's worth of coins in reserve so the laundry never runs dry:
##   1. sell the folded stack
##   2. fold dry laundry into the folded stack
##   3. move wet laundry from finished washers into free dryers
##   4. load free washers with soap
##   5. buy soap manually (before the picker is hired) when soap is low
##   6. hire the picker, then the runner, the folder and the cashier
##   7. upgrade the laundry once the washer cap is full
##   8. buy washers while affordable and the laundry has room
## The policy is a reference line for par/tests, not an optimal solver.

const Rules := preload("res://games/laundry/laundry_rules.gd")
const MAX_SOLVE_TICKS := 20000


## Actions `[action, arg]` the policy wants to issue at the current tick.
static func actions_for_tick(level: Dictionary, state: Dictionary) -> Array:
	var work := Rules.clone_state(state)
	var out: Array = []
	var reserve := int(level["soap_bag_cost"])

	# 1. Sell the folded stack.
	if int(work["folded"]) > 0 and Rules.apply_action(level, work, "sell"):
		out.append(["sell", 0])

	# 2. Fold dry laundry into the folded stack.
	while not (work["dried"] as Array).is_empty() and int(work["folded"]) < Rules.display_capacity(level, work):
		if not Rules.apply_action(level, work, "fold_dry"):
			break
		out.append(["fold_dry", 0])

	# 3. Move wet laundry from finished washers into free dryers.
	while not (work["washed"] as Array).is_empty() and Rules.first_free_dryer(work) >= 0:
		if not Rules.apply_action(level, work, "move_to_dryer"):
			break
		out.append(["move_to_dryer", 0])

	# 4. Load free washers while soap remains.
	while int(work["soap"]) > 0 and Rules.first_free_washer(work) >= 0:
		if not Rules.apply_action(level, work, "load_washer"):
			break
		out.append(["load_washer", 0])

	# 5. Buy soap manually while there is no picker to restock.
	if not bool(work["picker_hired"]) and int(work["soap"]) <= int(level["soap_restock_at"]) \
			and int(work["money"]) >= reserve \
			and Rules.apply_action(level, work, "buy_soap"):
		out.append(["buy_soap", 0])

	# 6. Hire the picker, then the runner, the folder and the cashier.
	var picker_cost := int(level["picker_cost"])
	if not bool(work["picker_hired"]) \
			and int(work["money"]) - picker_cost >= reserve \
			and Rules.apply_action(level, work, "hire_picker"):
		out.append(["hire_picker", 0])
	var runner_cost := Rules.runner_cost(level)
	if bool(work["picker_hired"]) and not bool(work["runner_hired"]) \
			and int(work["money"]) - runner_cost >= reserve \
			and Rules.apply_action(level, work, "hire_runner"):
		out.append(["hire_runner", 0])
	var folder_cost := Rules.folder_cost(level)
	if bool(work["runner_hired"]) and not bool(work["folder_hired"]) \
			and int(work["money"]) - folder_cost >= reserve \
			and Rules.apply_action(level, work, "hire_folder"):
		out.append(["hire_folder", 0])
	var cashier_cost := int(level["cashier_cost"])
	if bool(work["folder_hired"]) and not bool(work["cashier_hired"]) \
			and int(work["money"]) - cashier_cost >= reserve \
			and Rules.apply_action(level, work, "hire_cashier"):
		out.append(["hire_cashier", 0])

	# 7. Upgrade the laundry as soon as the washer cap is reached.
	var upgrade_cost := Rules.next_laundry_upgrade_cost(level, work)
	if upgrade_cost >= 0 and int(work["washers"]) >= Rules.max_washers(level, work) \
			and int(work["money"]) - upgrade_cost >= reserve \
			and Rules.apply_action(level, work, "upgrade_laundry"):
		out.append(["upgrade_laundry", 0])

	# 8. Buy washers while affordable and under the current cap.
	while true:
		var cost := Rules.next_washer_cost(level, work)
		if cost < 0 or int(work["money"]) - cost < reserve:
			break
		if not Rules.apply_action(level, work, "buy_washer"):
			break
		out.append(["buy_washer", 0])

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
