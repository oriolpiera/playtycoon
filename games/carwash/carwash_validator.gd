class_name CarwashValidator
extends RefCounted
## Pure validator for Car Wash Tycoon levels: schema, economy invariants and a
## full replay of `solution` through CarwashRules to a win at `par_ticks`.

const Rules := preload("res://games/carwash/carwash_rules.gd")
const GROWTH := 1.25
const REQUIRED_KEYS := [
	"version", "game", "seed", "difficulty", "tick_ms", "starting_money",
	"starting_bays", "queue_capacity", "car_value", "polish_bonus",
	"first_arrival_ticks", "bay_cost_growth", "stage_ticks", "arrival_ticks",
	"bay_base_cost", "max_bays", "bay_costs", "helper_costs", "goal_coins",
	"par_ticks", "solution",
]


static func validate(level: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	for key in REQUIRED_KEYS:
		if not level.has(key):
			errors.append("missing key: %s" % key)
	if not errors.is_empty():
		return {"ok": false, "errors": errors}

	if int(level["version"]) != 1:
		errors.append("version must be 1")
	if str(level["game"]) != Rules.GAME_ID:
		errors.append("wrong game id: %s" % str(level["game"]))
	if int(level["tick_ms"]) != 100:
		errors.append("tick_ms must be 100: %d" % int(level["tick_ms"]))

	var starting_money := int(level["starting_money"])
	var starting_bays := int(level["starting_bays"])
	var queue_capacity := int(level["queue_capacity"])
	var car_value := int(level["car_value"])
	var polish_bonus := int(level["polish_bonus"])
	var first_arrival_ticks := int(level["first_arrival_ticks"])
	var growth := float(level["bay_cost_growth"])
	var stage_ticks := int(level["stage_ticks"])
	var arrival_ticks := int(level["arrival_ticks"])
	var bay_base_cost := int(level["bay_base_cost"])
	var max_bays := int(level["max_bays"])
	var goal_coins := int(level["goal_coins"])
	var par_ticks := int(level["par_ticks"])

	if starting_money < 0:
		errors.append("starting_money negative: %d" % starting_money)
	if starting_bays < 0 or starting_bays > 6:
		errors.append("starting_bays out of range: %d" % starting_bays)
	if queue_capacity < 1 or queue_capacity > 20:
		errors.append("queue_capacity out of range: %d" % queue_capacity)
	if car_value <= 0 or car_value > 1000:
		errors.append("car_value out of range: %d" % car_value)
	if polish_bonus < 0 or polish_bonus > 1000:
		errors.append("polish_bonus out of range: %d" % polish_bonus)
	if first_arrival_ticks < 0 or first_arrival_ticks > 100:
		errors.append("first_arrival_ticks out of range: %d" % first_arrival_ticks)
	if stage_ticks < 1 or stage_ticks > 200:
		errors.append("stage_ticks out of range: %d" % stage_ticks)
	if arrival_ticks < 1 or arrival_ticks > 200:
		errors.append("arrival_ticks out of range: %d" % arrival_ticks)
	if absf(growth - GROWTH) > 0.0001:
		errors.append("bay_cost_growth must be 1.25: %s" % str(growth))
	if max_bays < starting_bays or max_bays > 5:
		errors.append("max_bays out of range: %d" % max_bays)
	if bay_base_cost <= 0 or bay_base_cost > 10000:
		errors.append("bay_base_cost out of range: %d" % bay_base_cost)
	if goal_coins <= 0 or goal_coins > 1000000:
		errors.append("goal_coins out of range: %d" % goal_coins)
	elif goal_coins % 10 != 0:
		errors.append("goal_coins must be a multiple of 10: %d" % goal_coins)

	# Stage helper prices: one positive, strictly increasing price per stage.
	var helper_v: Variant = level["helper_costs"]
	if not (helper_v is Array):
		errors.append("helper_costs is not an array")
	else:
		var helper_costs: Array = helper_v
		if helper_costs.size() != Rules.HELPER_COUNT:
			errors.append("helper_costs size %d != %d" % [helper_costs.size(), Rules.HELPER_COUNT])
		var prev_helper := 0
		for i in helper_costs.size():
			var c := int(helper_costs[i])
			if c <= 0 or c > 100000:
				errors.append("helper %d cost out of range: %d" % [i, c])
			elif c <= prev_helper:
				errors.append("helper costs must be strictly increasing at %d" % i)
			prev_helper = c

	# Bay costs table: one per purchasable bay up to max_bays.
	if max_bays > 5:
		errors.append("total bay capacity too high: %d" % max_bays)
	var costs_v: Variant = level["bay_costs"]
	if not (costs_v is Array):
		errors.append("bay_costs is not an array")
	else:
		var costs: Array = costs_v
		if costs.size() != max_bays:
			errors.append("bay_costs size %d != %d" % [costs.size(), max_bays])
		else:
			var prev_cost := 0
			for n in costs.size():
				var c := int(costs[n])
				var expected := Rules.bay_cost(bay_base_cost, n)
				if c != expected:
					errors.append("bay_costs[%d] %d != %d" % [n, c, expected])
				elif n > 0 and c <= prev_cost:
					errors.append("bay_costs must be strictly increasing at %d" % n)
				prev_cost = c

	if par_ticks < 1:
		errors.append("par_ticks must be positive: %d" % par_ticks)

	# Solution structure.
	var solution_v: Variant = level["solution"]
	if not (solution_v is Array):
		errors.append("solution is not an array")
		return {"ok": errors.is_empty(), "errors": errors}
	var solution: Array = solution_v
	if solution.is_empty():
		errors.append("solution is empty")
	var prev_tick := -1
	var structural_ok := true
	for i in solution.size():
		var entry_v: Variant = solution[i]
		if not (entry_v is Array) or (entry_v as Array).size() != 3:
			errors.append("solution[%d] is not [tick, action, arg]" % i)
			structural_ok = false
			break
		var entry: Array = entry_v
		var tick := int(entry[0])
		var action := str(entry[1])
		if tick < 0:
			errors.append("solution[%d] has negative tick" % i)
			structural_ok = false
			break
		if tick < prev_tick:
			errors.append("solution ticks are not non-decreasing at %d" % i)
			structural_ok = false
			break
		if tick >= par_ticks:
			errors.append("solution[%d] tick %d is not before par_ticks %d" % [i, tick, par_ticks])
			structural_ok = false
			break
		if not (action in Rules.ACTIONS):
			errors.append("solution[%d] unknown action: %s" % [i, action])
			structural_ok = false
			break
		prev_tick = tick

	if errors.is_empty() and structural_ok:
		_replay(level, solution, par_ticks, errors)

	return {"ok": errors.is_empty(), "errors": errors}


static func _replay(level: Dictionary, solution: Array, par_ticks: int, errors: Array[String]) -> void:
	var state := Rules.new_state(level)
	var idx := 0
	var n := solution.size()
	for t in par_ticks:
		var acts: Array = []
		while idx < n and int((solution[idx] as Array)[0]) == t:
			var e: Array = solution[idx]
			acts.append([str(e[1]), int(e[2])])
			idx += 1
		if idx < n and int((solution[idx] as Array)[0]) < t:
			errors.append("solution action out of order at tick %d" % t)
			return
		# Probe the actions on a clone to report invalid ones precisely.
		var probe := Rules.clone_state(state)
		for a in acts:
			var pair: Array = a
			if not Rules.apply_action(level, probe, str(pair[0]), int(pair[1])):
				errors.append("solution action %s(%d) at tick %d is invalid" % [str(pair[0]), int(pair[1]), t])
				return
		Rules.step(level, state, acts)
		if Rules.is_won(level, state):
			if t + 1 != par_ticks:
				errors.append("solution wins at tick %d != par_ticks %d" % [t + 1, par_ticks])
			elif idx < n:
				errors.append("solution has actions after the winning tick")
			return
		if Rules.is_stuck(level, state):
			errors.append("solution gets stuck at tick %d" % (t + 1))
			return
	errors.append("solution does not reach goal_coins by par_ticks (%d)" % par_ticks)
