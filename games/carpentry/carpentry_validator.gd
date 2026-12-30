class_name CarpentryValidator
extends RefCounted
## Pure validator for Carpentry Tycoon levels: schema, economy invariants
## and a full replay of `solution` through CarpentryRules to a win at
## `par_ticks`.

const Rules := preload("res://games/carpentry/carpentry_rules.gd")
const GROWTH := 1.25
const REQUIRED_KEYS := [
	"version", "game", "seed", "difficulty", "tick_ms", "starting_money",
	"starting_workbenches", "starting_logs", "furniture_value", "timber_plots",
	"regrow_ticks", "log_capacity", "plank_capacity", "counter_capacity",
	"queue_capacity", "carry_capacity", "furniture_carry", "craft_ticks",
	"max_workbenches", "workbench_base_cost", "workbench_cost_growth",
	"workbench_costs", "logger_cost", "logger_ticks", "sawyer_ticks",
	"runner_ticks", "cashier_cost", "cashier_ticks", "workshop_upgrade_costs",
	"workshop_upgrade_workbenches", "workshop_upgrade_planks",
	"workshop_upgrade_counter", "workshop_upgrade_carry", "goal_coins",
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
	var starting_benches := int(level["starting_workbenches"])
	var starting_logs := int(level["starting_logs"])
	var furniture_value := int(level["furniture_value"])
	var timber_plots := int(level["timber_plots"])
	var regrow_ticks := int(level["regrow_ticks"])
	var log_capacity := int(level["log_capacity"])
	var plank_capacity := int(level["plank_capacity"])
	var counter_capacity := int(level["counter_capacity"])
	var queue_capacity := int(level["queue_capacity"])
	var carry_capacity := int(level["carry_capacity"])
	var furniture_carry := int(level["furniture_carry"])
	var craft_ticks := int(level["craft_ticks"])
	var max_workbenches := int(level["max_workbenches"])
	var base_cost := int(level["workbench_base_cost"])
	var growth := float(level["workbench_cost_growth"])
	var logger_cost := int(level["logger_cost"])
	var logger_ticks := int(level["logger_ticks"])
	var sawyer_ticks := int(level["sawyer_ticks"])
	var runner_ticks := int(level["runner_ticks"])
	var cashier_cost := int(level["cashier_cost"])
	var cashier_ticks := int(level["cashier_ticks"])
	var up_benches := int(level["workshop_upgrade_workbenches"])
	var up_planks := int(level["workshop_upgrade_planks"])
	var up_counter := int(level["workshop_upgrade_counter"])
	var up_carry := int(level["workshop_upgrade_carry"])
	var goal_coins := int(level["goal_coins"])
	var par_ticks := int(level["par_ticks"])

	if starting_money < 0:
		errors.append("starting_money negative: %d" % starting_money)
	if starting_benches < 0 or starting_benches > 20:
		errors.append("starting_workbenches out of range: %d" % starting_benches)
	if starting_logs < 0:
		errors.append("starting_logs negative: %d" % starting_logs)
	if furniture_value <= 0 or furniture_value > 1000:
		errors.append("furniture_value out of range: %d" % furniture_value)
	if timber_plots < 0 or timber_plots > 20:
		errors.append("timber_plots out of range: %d" % timber_plots)
	if regrow_ticks < 1 or regrow_ticks > 200:
		errors.append("regrow_ticks out of range: %d" % regrow_ticks)
	if log_capacity < 1 or log_capacity > 100:
		errors.append("log_capacity out of range: %d" % log_capacity)
	if starting_logs > log_capacity:
		errors.append("starting_logs exceeds log_capacity")
	if plank_capacity < 1 or plank_capacity > 100:
		errors.append("plank_capacity out of range: %d" % plank_capacity)
	if counter_capacity < 1 or counter_capacity > 100:
		errors.append("counter_capacity out of range: %d" % counter_capacity)
	if queue_capacity < 1 or queue_capacity > 20:
		errors.append("queue_capacity out of range: %d" % queue_capacity)
	if carry_capacity < 1 or carry_capacity > 20:
		errors.append("carry_capacity out of range: %d" % carry_capacity)
	if furniture_carry < 1 or furniture_carry > 20:
		errors.append("furniture_carry out of range: %d" % furniture_carry)
	if craft_ticks < 1 or craft_ticks > 300:
		errors.append("craft_ticks out of range: %d" % craft_ticks)
	if absf(growth - GROWTH) > 0.0001:
		errors.append("workbench_cost_growth must be 1.25: %s" % str(growth))
	if max_workbenches < starting_benches or max_workbenches > 20:
		errors.append("max_workbenches out of range: %d" % max_workbenches)
	if base_cost <= 0 or base_cost > 10000:
		errors.append("workbench_base_cost out of range: %d" % base_cost)
	if logger_cost <= 0 or logger_cost > 100000:
		errors.append("logger_cost out of range: %d" % logger_cost)
	if cashier_cost <= 0 or cashier_cost > 100000:
		errors.append("cashier_cost out of range: %d" % cashier_cost)
	if logger_ticks < 1 or logger_ticks > 100:
		errors.append("logger_ticks out of range: %d" % logger_ticks)
	if sawyer_ticks < 1 or sawyer_ticks > 100:
		errors.append("sawyer_ticks out of range: %d" % sawyer_ticks)
	if runner_ticks < 1 or runner_ticks > 100:
		errors.append("runner_ticks out of range: %d" % runner_ticks)
	if cashier_ticks < 1 or cashier_ticks > 100:
		errors.append("cashier_ticks out of range: %d" % cashier_ticks)
	if up_benches < 0 or up_planks < 0 or up_counter < 0 or up_carry < 0:
		errors.append("workshop upgrade bonuses must be >= 0")
	if goal_coins <= 0 or goal_coins > 1000000:
		errors.append("goal_coins out of range: %d" % goal_coins)
	elif goal_coins % 10 != 0:
		errors.append("goal_coins must be a multiple of 10: %d" % goal_coins)

	# Workshop upgrade prices.
	var upgrade_costs: Array = []
	var upgrades_v: Variant = level["workshop_upgrade_costs"]
	if not (upgrades_v is Array):
		errors.append("workshop_upgrade_costs is not an array")
	else:
		upgrade_costs = upgrades_v
		if upgrade_costs.size() > 5:
			errors.append("too many workshop upgrades: %d" % upgrade_costs.size())
		var prev := 0
		for i in upgrade_costs.size():
			var c := int(upgrade_costs[i])
			if c <= 0:
				errors.append("workshop upgrade %d cost must be positive: %d" % [i, c])
			elif c <= prev:
				errors.append("workshop upgrade costs must be strictly increasing at %d" % i)
			prev = c

	# Workbench costs table: one per purchasable workbench up to the fully
	# upgraded workshop.
	var total_benches := max_workbenches + upgrade_costs.size() * up_benches
	if total_benches > 30:
		errors.append("total workbench capacity too high: %d" % total_benches)
	var costs_v: Variant = level["workbench_costs"]
	if not (costs_v is Array):
		errors.append("workbench_costs is not an array")
	else:
		var costs: Array = costs_v
		if costs.size() != total_benches:
			errors.append("workbench_costs size %d != %d" % [costs.size(), total_benches])
		else:
			var prev_cost := 0
			for n in costs.size():
				var c := int(costs[n])
				var expected := Rules.workbench_cost(base_cost, n)
				if c != expected:
					errors.append("workbench_costs[%d] %d != %d" % [n, c, expected])
				elif n > 0 and c <= prev_cost:
					errors.append("workbench_costs must be strictly increasing at %d" % n)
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
