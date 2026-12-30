class_name CarpentryPolicy
extends RefCounted
## Deterministic greedy reference policy for Carpentry Tycoon.
## Emits the player actions for one tick in a fixed priority order:
##   1. sell counter furniture
##   2. deliver crafted furniture from workbenches to the counter
##   3. start crafting at every free workbench while planks remain
##   4. saw logs into planks while the rack has room
##   5. harvest ripe timber plots while the log pile has room
##   6. upgrade the workshop when the workbench cap is full
##   7. buy workbenches while affordable and room remains
##   8. hire helpers (logger, sawyer, runner, cashier) when affordable
## The policy is a reference line for par/tests, not an optimal solver.

const Rules := preload("res://games/carpentry/carpentry_rules.gd")
const MAX_SOLVE_TICKS := 20000


## Actions `[action, arg]` the policy wants to issue at the current tick.
static func actions_for_tick(level: Dictionary, state: Dictionary) -> Array:
	var work := Rules.clone_state(state)
	var out: Array = []

	# 1. Sell counter furniture.
	if int(work["counter"]) > 0 and Rules.apply_action(level, work, "serve"):
		out.append(["serve", 0])

	# 2. Deliver finished furniture into the counter stock.
	while not (work["crafted"] as Array).is_empty() \
			and int(work["counter"]) < Rules.counter_capacity(level, work):
		if not Rules.apply_action(level, work, "deliver"):
			break
		out.append(["deliver", 0])

	# 3. Load free workbenches with planks (timed crafting stage).
	while int(work["planks"]) > 0 and Rules.first_free_workbench(work) >= 0:
		if not Rules.apply_action(level, work, "craft"):
			break
		out.append(["craft", 0])

	# 4. Saw logs into planks while the plank rack has space.
	while int(work["logs"]) > 0 and int(work["planks"]) < Rules.plank_capacity(level, work):
		if not Rules.apply_action(level, work, "saw"):
			break
		out.append(["saw", 0])

	# 5. Harvest ripe plots while the log pile has space.
	while int(work["logs"]) < int(level["log_capacity"]) and Rules.first_ripe_plot(work) >= 0:
		if not Rules.apply_action(level, work, "harvest"):
			break
		out.append(["harvest", 0])

	# 6. Upgrade the workshop once the workbench cap is full.
	var upgrade_cost := Rules.next_workshop_upgrade_cost(level, work)
	if upgrade_cost >= 0 and int(work["workbenches"]) >= Rules.max_workbenches(level, work) \
			and int(work["money"]) >= upgrade_cost \
			and Rules.apply_action(level, work, "upgrade_workshop"):
		out.append(["upgrade_workshop", 0])

	# 7. Buy workbenches while affordable and room remains.
	while true:
		var bench_cost := Rules.next_workbench_cost(level, work)
		if bench_cost < 0 or int(work["money"]) < bench_cost:
			break
		if not Rules.apply_action(level, work, "buy_workbench"):
			break
		out.append(["buy_workbench", 0])

	# 8. Hire helpers in order once affordable.
	if not bool(work["logger_hired"]) and int(work["money"]) >= Rules.logger_cost(level) \
			and Rules.apply_action(level, work, "hire_logger"):
		out.append(["hire_logger", 0])
	if not bool(work["sawyer_hired"]) and int(work["money"]) >= Rules.sawyer_cost(level) \
			and Rules.apply_action(level, work, "hire_sawyer"):
		out.append(["hire_sawyer", 0])
	if not bool(work["runner_hired"]) and int(work["money"]) >= Rules.runner_cost(level) \
			and Rules.apply_action(level, work, "hire_runner"):
		out.append(["hire_runner", 0])
	if not bool(work["cashier_hired"]) and int(work["money"]) >= Rules.cashier_cost(level) \
			and Rules.apply_action(level, work, "hire_cashier"):
		out.append(["hire_cashier", 0])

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
