class_name BakeryPolicy
extends RefCounted
## Deterministic greedy reference policy for Bakery Tycoon.
## Emits the player actions for one tick in a fixed priority order, keeping at
## least one dough bag's worth of coins in reserve so the bakery never runs dry:
##   1. sell the display baskets
##   2. collect baked loaves into free display baskets
##   3. move proofed trays into free ovens
##   4. prep proofing trays from dough while slots are free
##   5. buy dough (before the baker is hired) when dough is low
##   6. hire the baker, then the packer, then the cashier
##   7. upgrade the bakery once both ovens and proof slots are full
##   8. alternate buying ovens and proofing slots while affordable
## The policy is a reference line for par/tests, not an optimal solver.

const Rules := preload("res://games/bakery/bakery_rules.gd")
const MAX_SOLVE_TICKS := 20000


## Actions `[action, arg]` the policy wants to issue at the current tick.
static func actions_for_tick(level: Dictionary, state: Dictionary) -> Array:
	var work := Rules.clone_state(state)
	var out: Array = []
	var reserve := int(level["dough_bag_cost"])

	# 1. Sell the display baskets.
	if int(work["baskets"]) > 0 and Rules.apply_action(level, work, "sell"):
		out.append(["sell", 0])

	# 2. Collect baked loaves into free display baskets.
	while not (work["baked"] as Array).is_empty() and int(work["baskets"]) < Rules.display_capacity(level, work):
		if not Rules.apply_action(level, work, "collect_bread"):
			break
		out.append(["collect_bread", 0])

	# 3. Move proofed trays into free ovens.
	while not (work["proofed"] as Array).is_empty() and Rules.first_free_oven(work) >= 0:
		if not Rules.apply_action(level, work, "move_to_oven"):
			break
		out.append(["move_to_oven", 0])

	# 4. Prep proofing trays while free slots and dough remain.
	while int(work["dough"]) > 0 and Rules.first_free_proof_slot(work) >= 0:
		if not Rules.apply_action(level, work, "prep_tray"):
			break
		out.append(["prep_tray", 0])

	# 5. Buy dough manually while there is no baker to restock.
	if not bool(work["baker_hired"]) and int(work["dough"]) <= int(level["dough_restock_at"]) \
			and int(work["money"]) >= reserve \
			and Rules.apply_action(level, work, "buy_dough"):
		out.append(["buy_dough", 0])

	# 6. Hire the baker, then the packer, then the cashier.
	var baker_cost := int(level["baker_cost"])
	if not bool(work["baker_hired"]) \
			and int(work["money"]) - baker_cost >= reserve \
			and Rules.apply_action(level, work, "hire_baker"):
		out.append(["hire_baker", 0])
	var packer_cost := Rules.packer_cost(level)
	if bool(work["baker_hired"]) and not bool(work["packer_hired"]) \
			and int(work["money"]) - packer_cost >= reserve \
			and Rules.apply_action(level, work, "hire_packer"):
		out.append(["hire_packer", 0])
	var cashier_cost := int(level["cashier_cost"])
	if bool(work["packer_hired"]) and not bool(work["cashier_hired"]) \
			and int(work["money"]) - cashier_cost >= reserve \
			and Rules.apply_action(level, work, "hire_cashier"):
		out.append(["hire_cashier", 0])

	# 7. Upgrade the bakery as soon as ovens and proofing capacity are full.
	var upgrade_cost := Rules.next_bakery_upgrade_cost(level, work)
	if upgrade_cost >= 0 \
			and int(work["ovens"]) >= Rules.max_ovens(level, work) \
			and int(work["proof_slots"]) >= Rules.max_proof(level, work) \
			and int(work["money"]) - upgrade_cost >= reserve \
			and Rules.apply_action(level, work, "upgrade_bakery"):
		out.append(["upgrade_bakery", 0])

	# 8. Alternate buying ovens and proofing slots while affordable.
	while true:
		var bought := false
		var oven_cost := Rules.next_oven_cost(level, work)
		if oven_cost >= 0 and int(work["money"]) - oven_cost >= reserve \
				and Rules.apply_action(level, work, "buy_oven"):
			out.append(["buy_oven", 0])
			bought = true
		var proof_cost := Rules.next_proof_cost(level, work)
		if proof_cost >= 0 and int(work["money"]) - proof_cost >= reserve \
				and Rules.apply_action(level, work, "buy_proof"):
			out.append(["buy_proof", 0])
			bought = true
		if not bought:
			break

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
