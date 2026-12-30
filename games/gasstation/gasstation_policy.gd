class_name GasstationPolicy
extends RefCounted
## Deterministic greedy reference policy for Gas Station Tycoon.
## Emits the player actions for one tick in a fixed priority order, keeping at
## least one fuel batch's worth of coins in reserve so the station never runs
## dry:
##   1. movement: serve a full pump, else load an empty pump from the queue,
##      else fill an active car's tank
##   2. buy fuel manually while there is no supplier and fuel is low
##   3. hire the pump attendant
##   4. hire the tanker supplier once the attendant is working
##   5. hire the kiosk cashier
##   6. upgrade the canopy when the pumps are full and a tier remains
##   7. build pumps while affordable and the station has room
## The policy is a reference line for par/tests, not an optimal solver.

const Rules := preload("res://games/gasstation/gasstation_rules.gd")
const MAX_SOLVE_TICKS := 20000


## Actions `[action, arg]` the policy wants to issue at the current tick.
static func actions_for_tick(level: Dictionary, state: Dictionary) -> Array:
	var work := Rules.clone_state(state)
	var out: Array = []
	var reserve := int(level["fuel_batch_cost"])

	# 1. Player movement: one pump action per tick.
	var states: Array = work["pump_state"]
	var pumps := int(work["pumps"])
	var full := -1
	var empty := -1
	var filling := -1
	for i in pumps:
		var st := int(states[i])
		if st == 1 and full < 0:
			full = i
		elif st == 0 and filling < 0:
			filling = i
		elif st < 0 and empty < 0:
			empty = i
	if full >= 0:
		if Rules.apply_action(level, work, "serve", full):
			out.append(["serve", full])
	elif empty >= 0 and int(work["queue"]) > 0 and int(work["fuel"]) > 0:
		if Rules.apply_action(level, work, "load_pump", empty):
			out.append(["load_pump", empty])
	elif filling >= 0:
		if Rules.apply_action(level, work, "fill", filling):
			out.append(["fill", filling])

	# 2. Buy fuel manually while there is no supplier to restock.
	if not bool(work["supplier_hired"]) and int(work["fuel"]) <= int(level["fuel_restock_at"]) \
			and int(work["fuel"]) < Rules.tank_capacity(level, work) \
			and int(work["money"]) >= reserve \
			and Rules.apply_action(level, work, "buy_fuel"):
		out.append(["buy_fuel", 0])

	# 3. Hire the pump attendant.
	if not bool(work["attendant_hired"]) \
			and int(work["money"]) - int(level["attendant_cost"]) >= reserve \
			and Rules.apply_action(level, work, "hire_attendant"):
		out.append(["hire_attendant", 0])

	# 4. Hire the tanker supplier once the attendant is working.
	if bool(work["attendant_hired"]) and not bool(work["supplier_hired"]) \
			and int(work["money"]) - int(level["supplier_cost"]) >= reserve \
			and Rules.apply_action(level, work, "hire_supplier"):
		out.append(["hire_supplier", 0])

	# 5. Hire the kiosk cashier.
	if bool(work["attendant_hired"]) and not bool(work["cashier_hired"]) \
			and int(work["money"]) - int(level["cashier_cost"]) >= reserve \
			and Rules.apply_action(level, work, "hire_cashier"):
		out.append(["hire_cashier", 0])

	# 6. Upgrade the canopy when the pumps are full and a tier remains.
	var canopy_cost := Rules.next_canopy_upgrade_cost(level, work)
	if canopy_cost >= 0 and int(work["pumps"]) >= Rules.max_pumps(level, work) \
			and int(work["money"]) - canopy_cost >= reserve \
			and Rules.apply_action(level, work, "upgrade_canopy"):
		out.append(["upgrade_canopy", 0])

	# 7. Build pumps while affordable and there is station room.
	while true:
		var pump_cost := Rules.next_pump_cost(level, work)
		if pump_cost < 0 or int(work["money"]) - pump_cost < reserve:
			break
		if not Rules.apply_action(level, work, "buy_pump"):
			break
		out.append(["buy_pump", 0])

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
