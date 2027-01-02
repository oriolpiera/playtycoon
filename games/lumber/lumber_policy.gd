class_name LumberPolicy
extends RefCounted
## Deterministic greedy reference policy for Lumber Tycoon.
## Emits the player actions for one tick in a fixed priority order:
##   1. sell shop chairs and dock tables
##   2. start chair/table bench crafting while planks remain
##   3. start cutting intake logs at every free saw
##   4. gather river pond logs into the intake while there is room
##   5. upgrade the yard when the saw cap is full
##   6. buy saws while affordable and room remains
##   7. buy machine automations (conveyor, feeder, craftbot, server, loader)
## The policy is a reference line for par/tests, not an optimal solver.

const Rules := preload("res://games/lumber/lumber_rules.gd")
const MAX_SOLVE_TICKS := 30000


## Actions `[action, arg]` the policy wants to issue at the current tick.
static func actions_for_tick(level: Dictionary, state: Dictionary) -> Array:
	var work := Rules.clone_state(state)
	var out: Array = []

	# 1. Sell stocked furniture to both channels.
	if int(work["chairs"]) > 0 and Rules.apply_action(level, work, "serve_shop"):
		out.append(["serve_shop", 0])
	if int(work["tables"]) > 0 and Rules.apply_action(level, work, "serve_dock"):
		out.append(["serve_dock", 0])

	# 2. Start crafting at free benches while planks remain.
	if int(work["table_timer"]) == 0 and int(work["planks"]) >= 2 \
			and int(work["tables"]) < Rules.table_capacity(level, work):
		if Rules.apply_action(level, work, "craft_table"):
			out.append(["craft_table", 0])
	if int(work["chair_timer"]) == 0 and int(work["planks"]) >= 1 \
			and int(work["chairs"]) < Rules.chair_capacity(level, work):
		if Rules.apply_action(level, work, "craft_chair"):
			out.append(["craft_chair", 0])

	# 3. Start every free saw with an intake log.
	while int(work["logs"]) > 0 and Rules.first_free_saw(work) >= 0:
		if not Rules.apply_action(level, work, "cut"):
			break
		out.append(["cut", 0])

	# 4. Catch floating river logs (or gather from the dam pond) while the
	#    intake has room.
	while int(work["logs"]) < int(level["log_capacity"]):
		var available := false
		if bool(work["dam_bought"]):
			available = int(work["pond"]) > 0
		else:
			available = not (work["river_logs"] as Array).is_empty()
		if not available:
			break
		if not Rules.apply_action(level, work, "gather"):
			break
		out.append(["gather", 0])

	# 5. Upgrade the yard once the saw cap is full.
	var upgrade_cost := Rules.next_yard_upgrade_cost(level, work)
	if upgrade_cost >= 0 and int(work["saws"]) >= Rules.max_saws(level, work) \
			and int(work["money"]) >= upgrade_cost \
			and Rules.apply_action(level, work, "upgrade_yard"):
		out.append(["upgrade_yard", 0])

	# 6. Buy saws while affordable and room remains.
	while true:
		var saw_cost := Rules.next_saw_cost(level, work)
		if saw_cost < 0 or int(work["money"]) < saw_cost:
			break
		if not Rules.apply_action(level, work, "buy_saw"):
			break
		out.append(["buy_saw", 0])

	# 7. Buy machine automations in order once affordable.
	if not bool(work["conveyor_bought"]) and int(work["money"]) >= Rules.conveyor_cost(level) \
			and Rules.apply_action(level, work, "buy_conveyor"):
		out.append(["buy_conveyor", 0])
	if not bool(work["feeder_bought"]) and int(work["money"]) >= Rules.feeder_cost(level) \
			and Rules.apply_action(level, work, "buy_feeder"):
		out.append(["buy_feeder", 0])
	if not bool(work["craftbot_bought"]) and int(work["money"]) >= Rules.craftbot_cost(level) \
			and Rules.apply_action(level, work, "buy_craftbot"):
		out.append(["buy_craftbot", 0])
	if not bool(work["server_bought"]) and int(work["money"]) >= Rules.server_cost(level) \
			and Rules.apply_action(level, work, "buy_server"):
		out.append(["buy_server", 0])
	if not bool(work["loader_bought"]) and int(work["money"]) >= Rules.loader_cost(level) \
			and Rules.apply_action(level, work, "buy_loader"):
		out.append(["buy_loader", 0])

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
