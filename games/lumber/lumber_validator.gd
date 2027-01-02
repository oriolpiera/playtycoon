class_name LumberValidator
extends RefCounted
## Pure validator for Lumber Tycoon levels: schema, economy invariants and a
## full replay of `solution` through LumberRules to a win at `par_ticks`.

const Rules := preload("res://games/lumber/lumber_rules.gd")
const GROWTH := 1.25
const REQUIRED_KEYS := [
	"version", "game", "seed", "difficulty", "tick_ms", "starting_money",
	"starting_saws", "starting_logs", "starting_pond_logs", "plank_value",
	"pond_capacity", "river_ticks", "log_capacity", "plank_capacity",
	"dock_capacity", "queue_capacity", "carry_capacity", "plank_carry",
	"saw_ticks", "max_saws", "saw_base_cost", "saw_cost_growth", "saw_costs",
	"gatherer_cost", "gatherer_ticks", "sawyer_ticks", "forklift_ticks",
	"dispatcher_cost", "dispatcher_ticks", "yard_upgrade_costs",
	"yard_upgrade_saws", "yard_upgrade_planks", "yard_upgrade_dock",
	"yard_upgrade_carry", "goal_coins", "par_ticks", "solution",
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
	var starting_saws := int(level["starting_saws"])
	var starting_logs := int(level["starting_logs"])
	var starting_pond_logs := int(level["starting_pond_logs"])
	var plank_value := int(level["plank_value"])
	var pond_capacity := int(level["pond_capacity"])
	var river_ticks := int(level["river_ticks"])
	var log_capacity := int(level["log_capacity"])
	var plank_capacity := int(level["plank_capacity"])
	var dock_capacity := int(level["dock_capacity"])
	var queue_capacity := int(level["queue_capacity"])
	var carry_capacity := int(level["carry_capacity"])
	var plank_carry := int(level["plank_carry"])
	var saw_ticks := int(level["saw_ticks"])
	var max_saws := int(level["max_saws"])
	var base_cost := int(level["saw_base_cost"])
	var growth := float(level["saw_cost_growth"])
	var gatherer_cost := int(level["gatherer_cost"])
	var gatherer_ticks := int(level["gatherer_ticks"])
	var sawyer_ticks := int(level["sawyer_ticks"])
	var forklift_ticks := int(level["forklift_ticks"])
	var dispatcher_cost := int(level["dispatcher_cost"])
	var dispatcher_ticks := int(level["dispatcher_ticks"])
	var up_saws := int(level["yard_upgrade_saws"])
	var up_planks := int(level["yard_upgrade_planks"])
	var up_dock := int(level["yard_upgrade_dock"])
	var up_carry := int(level["yard_upgrade_carry"])
	var goal_coins := int(level["goal_coins"])
	var par_ticks := int(level["par_ticks"])

	if starting_money < 0:
		errors.append("starting_money negative: %d" % starting_money)
	if starting_saws < 0 or starting_saws > 20:
		errors.append("starting_saws out of range: %d" % starting_saws)
	if starting_logs < 0:
		errors.append("starting_logs negative: %d" % starting_logs)
	if starting_pond_logs < 0 or starting_pond_logs > pond_capacity:
		errors.append("starting_pond_logs out of range: %d" % starting_pond_logs)
	if plank_value <= 0 or plank_value > 1000:
		errors.append("plank_value out of range: %d" % plank_value)
	if pond_capacity < 1 or pond_capacity > 100:
		errors.append("pond_capacity out of range: %d" % pond_capacity)
	if river_ticks < 1 or river_ticks > 200:
		errors.append("river_ticks out of range: %d" % river_ticks)
	if log_capacity < 1 or log_capacity > 100:
		errors.append("log_capacity out of range: %d" % log_capacity)
	if starting_logs > log_capacity:
		errors.append("starting_logs exceeds log_capacity")
	if plank_capacity < 1 or plank_capacity > 100:
		errors.append("plank_capacity out of range: %d" % plank_capacity)
	if dock_capacity < 1 or dock_capacity > 100:
		errors.append("dock_capacity out of range: %d" % dock_capacity)
	if queue_capacity < 1 or queue_capacity > 20:
		errors.append("queue_capacity out of range: %d" % queue_capacity)
	if carry_capacity < 1 or carry_capacity > 20:
		errors.append("carry_capacity out of range: %d" % carry_capacity)
	if plank_carry < 1 or plank_carry > 20:
		errors.append("plank_carry out of range: %d" % plank_carry)
	if saw_ticks < 1 or saw_ticks > 300:
		errors.append("saw_ticks out of range: %d" % saw_ticks)
	if absf(growth - GROWTH) > 0.0001:
		errors.append("saw_cost_growth must be 1.25: %s" % str(growth))
	if max_saws < starting_saws or max_saws > 20:
		errors.append("max_saws out of range: %d" % max_saws)
	if base_cost <= 0 or base_cost > 10000:
		errors.append("saw_base_cost out of range: %d" % base_cost)
	if gatherer_cost <= 0 or gatherer_cost > 100000:
		errors.append("gatherer_cost out of range: %d" % gatherer_cost)
	if dispatcher_cost <= 0 or dispatcher_cost > 100000:
		errors.append("dispatcher_cost out of range: %d" % dispatcher_cost)
	if gatherer_ticks < 1 or gatherer_ticks > 100:
		errors.append("gatherer_ticks out of range: %d" % gatherer_ticks)
	if sawyer_ticks < 1 or sawyer_ticks > 100:
		errors.append("sawyer_ticks out of range: %d" % sawyer_ticks)
	if forklift_ticks < 1 or forklift_ticks > 100:
		errors.append("forklift_ticks out of range: %d" % forklift_ticks)
	if dispatcher_ticks < 1 or dispatcher_ticks > 100:
		errors.append("dispatcher_ticks out of range: %d" % dispatcher_ticks)
	if up_saws < 0 or up_planks < 0 or up_dock < 0 or up_carry < 0:
		errors.append("yard upgrade bonuses must be >= 0")
	if goal_coins <= 0 or goal_coins > 1000000:
		errors.append("goal_coins out of range: %d" % goal_coins)
	elif goal_coins % 10 != 0:
		errors.append("goal_coins must be a multiple of 10: %d" % goal_coins)

	# Yard upgrade prices.
	var upgrade_costs: Array = []
	var upgrades_v: Variant = level["yard_upgrade_costs"]
	if not (upgrades_v is Array):
		errors.append("yard_upgrade_costs is not an array")
	else:
		upgrade_costs = upgrades_v
		if upgrade_costs.size() > 5:
			errors.append("too many yard upgrades: %d" % upgrade_costs.size())
		var prev := 0
		for i in upgrade_costs.size():
			var c := int(upgrade_costs[i])
			if c <= 0:
				errors.append("yard upgrade %d cost must be positive: %d" % [i, c])
			elif c <= prev:
				errors.append("yard upgrade costs must be strictly increasing at %d" % i)
			prev = c

	# Saw costs table: one per purchasable saw up to the fully upgraded yard.
	var total_saws := max_saws + upgrade_costs.size() * up_saws
	if total_saws > 30:
		errors.append("total saw capacity too high: %d" % total_saws)
	var costs_v: Variant = level["saw_costs"]
	if not (costs_v is Array):
		errors.append("saw_costs is not an array")
	else:
		var costs: Array = costs_v
		if costs.size() != total_saws:
			errors.append("saw_costs size %d != %d" % [costs.size(), total_saws])
		else:
			var prev_cost := 0
			for n in costs.size():
				var c := int(costs[n])
				var expected := Rules.saw_cost(base_cost, n)
				if c != expected:
					errors.append("saw_costs[%d] %d != %d" % [n, c, expected])
				elif n > 0 and c <= prev_cost:
					errors.append("saw_costs must be strictly increasing at %d" % n)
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
