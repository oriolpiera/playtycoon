class_name SupermarketPolicy
extends RefCounted
## Deterministic greedy reference policy for Supermarket Tycoon.
## Emits the player actions for one tick in a fixed priority order, keeping at
## least one box batch's worth of coins in reserve so the market never runs dry:
##   1. checkout the waiting queue
##   2. move warehouse boxes onto shelves
##   3. buy boxes (before the stocker is hired) when warehouse boxes are low
##   4. hire the stocker when affordable
##   5. hire the cashier once the stocker is working
##   6. upgrade the market when the shelves are full and a tier remains
##   7. build shelves while affordable and the market has room
## The policy is a reference line for par/tests, not an optimal solver.

const Rules := preload("res://games/supermarket/supermarket_rules.gd")
const MAX_SOLVE_TICKS := 20000


## Actions `[action, arg]` the policy wants to issue at the current tick.
static func actions_for_tick(level: Dictionary, state: Dictionary) -> Array:
	var work := Rules.clone_state(state)
	var out: Array = []
	var reserve := int(level["box_batch_cost"])

	# 1. Checkout every queued shopper.
	if int(work["queue"]) > 0 and Rules.apply_action(level, work, "checkout"):
		out.append(["checkout", 0])

	# 2. Move warehouse boxes onto shelves (filling first shelves with space).
	while int(work["warehouse_boxes"]) > 0:
		var idx := _shelf_with_space(level, work)
		if idx < 0:
			break
		if not Rules.apply_action(level, work, "restock", idx):
			break
		out.append(["restock", idx])

	# 3. Buy boxes manually while there is no stocker to restock them.
	if not bool(work["stocker_hired"]) and int(work["warehouse_boxes"]) <= int(level["boxes_restock_at"]) \
			and int(work["money"]) >= reserve \
			and Rules.apply_action(level, work, "buy_boxes"):
		out.append(["buy_boxes", 0])

	# 4. Hire the stocker.
	if not bool(work["stocker_hired"]) \
			and int(work["money"]) - int(level["stocker_cost"]) >= reserve \
			and Rules.apply_action(level, work, "hire_stocker"):
		out.append(["hire_stocker", 0])

	# 5. Hire the cashier once the stocker is working.
	if bool(work["stocker_hired"]) and not bool(work["cashier_hired"]) \
			and int(work["money"]) - int(level["cashier_cost"]) >= reserve \
			and Rules.apply_action(level, work, "hire_cashier"):
		out.append(["hire_cashier", 0])

	# 6. Upgrade the market as soon as the shelves are full.
	var upgrade_cost := Rules.next_market_upgrade_cost(level, work)
	if upgrade_cost >= 0 and int(work["shelves"]) >= Rules.max_shelves(level, work) \
			and int(work["money"]) - upgrade_cost >= reserve \
			and Rules.apply_action(level, work, "upgrade_market"):
		out.append(["upgrade_market", 0])

	# 7. Build shelves while affordable and there is market room.
	while true:
		var cost := Rules.next_shelf_cost(level, work)
		if cost < 0 or int(work["money"]) - cost < reserve:
			break
		if not Rules.apply_action(level, work, "build_shelf"):
			break
		out.append(["build_shelf", 0])

	return out


static func _shelf_with_space(level: Dictionary, state: Dictionary) -> int:
	var stock: Array = state["shelf_stock"]
	var cap := Rules.shelf_capacity(level, state)
	for i in int(state["shelves"]):
		if int(stock[i]) < cap:
			return i
	return -1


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
