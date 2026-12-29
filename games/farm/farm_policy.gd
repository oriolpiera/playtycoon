class_name FarmPolicy
extends RefCounted
## Deterministic greedy reference policy for Farm Tycoon.
## Emits the player actions for one tick in a fixed priority order, keeping at
## least one feed bag's worth of coins in reserve so it never starves:
##   1. sell when the tray has eggs
##   2. collect ground eggs while the tray has room
##   3. buy feed (before the farmer is hired) when feed is low
##   4. hire the farmer when affordable
##   5. hire the seller once the farmer is hired
##   6. upgrade the coop when it is full and a tier remains
##   7. buy chickens while affordable and the coop has room
## The policy is a reference line for par/tests, not an optimal solver.

const Rules := preload("res://games/farm/farm_rules.gd")
const MAX_SOLVE_TICKS := 20000


## Actions `[action, arg]` the policy wants to issue at the current tick.
static func actions_for_tick(level: Dictionary, state: Dictionary) -> Array:
	var work := Rules.clone_state(state)
	var out: Array = []
	var reserve := int(level["feed_bag_cost"])

	# 1. Sell the tray.
	if int(work["tray"]) > 0 and Rules.apply_action(level, work, "sell"):
		out.append(["sell", 0])

	# 2. Collect every ground egg that fits in the tray.
	while not (work["ground"] as Array).is_empty() and int(work["tray"]) < Rules.tray_capacity(level, work):
		var slot := int((work["ground"] as Array)[0])
		if not Rules.apply_action(level, work, "collect", slot):
			break
		out.append(["collect", slot])

	# 3. Buy feed manually while there is no farmer to restock.
	if not bool(work["farmer_hired"]) and int(work["feed"]) <= int(level["feed_restock_at"]) \
			and int(work["money"]) >= reserve \
			and Rules.apply_action(level, work, "buy_feed"):
		out.append(["buy_feed", 0])

	# 4. Hire the farmer.
	if not bool(work["farmer_hired"]) \
			and int(work["money"]) - int(level["farmer_cost"]) >= reserve \
			and Rules.apply_action(level, work, "hire_farmer"):
		out.append(["hire_farmer", 0])

	# 5. Hire the seller once the farmer is working.
	if bool(work["farmer_hired"]) and not bool(work["seller_hired"]) \
			and int(work["money"]) - int(level["seller_cost"]) >= reserve \
			and Rules.apply_action(level, work, "hire_seller"):
		out.append(["hire_seller", 0])

	# 6. Upgrade the coop as soon as it is full.
	var upgrade_cost := Rules.next_coop_upgrade_cost(level, work)
	if upgrade_cost >= 0 and int(work["chickens"]) >= Rules.max_chickens(level, work) \
			and int(work["money"]) - upgrade_cost >= reserve \
			and Rules.apply_action(level, work, "upgrade_coop"):
		out.append(["upgrade_coop", 0])

	# 7. Buy chickens while affordable and there is coop room.
	while true:
		var cost := Rules.next_chicken_cost(level, work)
		if cost < 0 or int(work["money"]) - cost < reserve:
			break
		if not Rules.apply_action(level, work, "buy_chicken"):
			break
		out.append(["buy_chicken", 0])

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
