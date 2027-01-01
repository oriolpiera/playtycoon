class_name CarwashPolicy
extends RefCounted
## Deterministic greedy reference policy for Car Wash Tycoon.
## Emits the player actions for one tick in a fixed priority order:
##   1. move: load an empty bay when pre-rinse is not hired, otherwise work an
##      active bay (preferring a stage whose helper is not hired yet)
##   2. buy bays while affordable and below the bay cap
##   3. hire station helpers in priority order: pre-rinse, polish, soap, rinse
## The policy is a reference line for par/tests, not an optimal solver.

const Rules := preload("res://games/carwash/carwash_rules.gd")
const MAX_SOLVE_TICKS := 20000
const HELPER_PRIORITY := [0, 3, 1, 2]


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

	# 1. Player movement: load a bay (unless pre-rinse does it) or work.
	if not bool((work["helper_hired"] as Array)[Rules.PRE_RINSE]) \
			and empty >= 0 and int(work["queue"]) > 0:
		if Rules.apply_action(level, work, "load_bay", empty):
			out.append(["load_bay", empty])
	elif not active.is_empty():
		var pick := int(active[0])
		for bay in active:
			if not bool((work["helper_hired"] as Array)[int(stages[int(bay)])]):
				pick = int(bay)
				break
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

	# 3. Hire station helpers while affordable.
	for h in HELPER_PRIORITY:
		var cost := Rules.helper_cost(level, int(h))
		if cost < 0 or int(work["money"]) < cost:
			continue
		if Rules.apply_action(level, work, "hire_helper", int(h)):
			out.append(["hire_helper", int(h)])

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
