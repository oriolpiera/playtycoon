class_name HotelPolicy
extends RefCounted
## Deterministic greedy reference policy for Hotel Tycoon.
## Emits the player actions for one tick in a fixed priority order, keeping at
## least one supplies batch's worth of coins in reserve so the hotel never runs
## dry:
##   1. rent rooms when the key rack has keys
##   2. collect ready keys while the key rack has room
##   3. buy supplies (before the housekeeper is hired) when supplies are low
##   4. hire the housekeeper when affordable
##   5. hire the receptionist once the housekeeper is working
##   6. upgrade the hotel when the rooms are full and a tier remains
##   7. build rooms while affordable and the hotel has room
## The policy is a reference line for par/tests, not an optimal solver.

const Rules := preload("res://games/hotel/hotel_rules.gd")
const MAX_SOLVE_TICKS := 20000


## Actions `[action, arg]` the policy wants to issue at the current tick.
static func actions_for_tick(level: Dictionary, state: Dictionary) -> Array:
	var work := Rules.clone_state(state)
	var out: Array = []
	var reserve := int(level["supplies_bag_cost"])

	# 1. Rent rooms with the keys on the rack.
	if int(work["keys"]) > 0 and Rules.apply_action(level, work, "rent_room"):
		out.append(["rent_room", 0])

	# 2. Collect every ready key that fits in the rack.
	while not (work["ready_rooms"] as Array).is_empty() and int(work["keys"]) < Rules.key_capacity(level, work):
		var slot := int((work["ready_rooms"] as Array)[0])
		if not Rules.apply_action(level, work, "collect", slot):
			break
		out.append(["collect", slot])

	# 3. Buy supplies manually while there is no housekeeper to restock.
	if not bool(work["housekeeper_hired"]) and int(work["supplies"]) <= int(level["supplies_restock_at"]) \
			and int(work["money"]) >= reserve \
			and Rules.apply_action(level, work, "buy_supplies"):
		out.append(["buy_supplies", 0])

	# 4. Hire the housekeeper.
	if not bool(work["housekeeper_hired"]) \
			and int(work["money"]) - int(level["housekeeper_cost"]) >= reserve \
			and Rules.apply_action(level, work, "hire_housekeeper"):
		out.append(["hire_housekeeper", 0])

	# 5. Hire the receptionist once the housekeeper is working.
	if bool(work["housekeeper_hired"]) and not bool(work["receptionist_hired"]) \
			and int(work["money"]) - int(level["receptionist_cost"]) >= reserve \
			and Rules.apply_action(level, work, "hire_receptionist"):
		out.append(["hire_receptionist", 0])

	# 6. Upgrade the hotel as soon as the rooms are full.
	var upgrade_cost := Rules.next_hotel_upgrade_cost(level, work)
	if upgrade_cost >= 0 and int(work["rooms"]) >= Rules.max_rooms(level, work) \
			and int(work["money"]) - upgrade_cost >= reserve \
			and Rules.apply_action(level, work, "upgrade_hotel"):
		out.append(["upgrade_hotel", 0])

	# 7. Build rooms while affordable and there is hotel room.
	while true:
		var cost := Rules.next_room_cost(level, work)
		if cost < 0 or int(work["money"]) - cost < reserve:
			break
		if not Rules.apply_action(level, work, "build_room"):
			break
		out.append(["build_room", 0])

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
