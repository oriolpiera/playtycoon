class_name LumberValidator
extends RefCounted
## Pure validator for Lumber Tycoon levels: schema, economy invariants and a
## full replay of `solution` through LumberRules to a win at `par_ticks`.

const Rules := preload("res://games/lumber/lumber_rules.gd")
const GROWTH := 1.25
const REQUIRED_KEYS := [
	"version", "game", "seed", "difficulty", "tick_ms", "starting_money",
	"starting_saws", "starting_logs", "chair_value",
	"table_value", "pond_capacity", "river_ticks", "river_window_ticks", "log_capacity",
	"plank_capacity", "chair_capacity", "table_capacity", "queue_capacity",
	"carry_capacity", "plank_carry", "saw_ticks", "chair_ticks", "table_ticks",
	"max_saws", "saw_base_cost", "saw_cost_growth", "saw_costs",
	"conveyor_cost", "conveyor_ticks", "feeder_ticks", "craftbot_ticks",
	"loader_cost", "dam_cost", "loader_ticks", "server_ticks", "yard_upgrade_costs",
	"yard_upgrade_saws", "yard_upgrade_planks", "yard_upgrade_chairs",
	"yard_upgrade_tables", "yard_upgrade_carry", "yard_upgrade_plank_carry",
	"goal_coins", "par_ticks", "solution",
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
	var chair_value := int(level["chair_value"])
	var table_value := int(level["table_value"])
	var pond_capacity := int(level["pond_capacity"])
	var river_ticks := int(level["river_ticks"])
	var river_window_ticks := int(level["river_window_ticks"])
	var log_capacity := int(level["log_capacity"])
	var plank_capacity := int(level["plank_capacity"])
	var chair_capacity := int(level["chair_capacity"])
	var table_capacity := int(level["table_capacity"])
	var queue_capacity := int(level["queue_capacity"])
	var carry_capacity := int(level["carry_capacity"])
	var plank_carry := int(level["plank_carry"])
	var saw_ticks := int(level["saw_ticks"])
	var chair_ticks := int(level["chair_ticks"])
	var table_ticks := int(level["table_ticks"])
	var max_saws := int(level["max_saws"])
	var base_cost := int(level["saw_base_cost"])
	var growth := float(level["saw_cost_growth"])
	var conveyor_cost := int(level["conveyor_cost"])
	var conveyor_ticks := int(level["conveyor_ticks"])
	var feeder_ticks := int(level["feeder_ticks"])
	var craftbot_ticks := int(level["craftbot_ticks"])
	var loader_cost := int(level["loader_cost"])
	var dam_cost := int(level["dam_cost"])
	var loader_ticks := int(level["loader_ticks"])
	var server_ticks := int(level["server_ticks"])
	var up_saws := int(level["yard_upgrade_saws"])
	var up_planks := int(level["yard_upgrade_planks"])
	var up_chairs := int(level["yard_upgrade_chairs"])
	var up_tables := int(level["yard_upgrade_tables"])
	var up_carry := int(level["yard_upgrade_carry"])
	var up_plank_carry := int(level["yard_upgrade_plank_carry"])
	var goal_coins := int(level["goal_coins"])
	var par_ticks := int(level["par_ticks"])

	if starting_money < 0:
		errors.append("starting_money negative: %d" % starting_money)
	if starting_saws < 0 or starting_saws > 20:
		errors.append("starting_saws out of range: %d" % starting_saws)
	if starting_logs < 0:
		errors.append("starting_logs negative: %d" % starting_logs)
	if chair_value <= 0 or chair_value > 1000:
		errors.append("chair_value out of range: %d" % chair_value)
	if table_value <= 0 or table_value > 1000:
		errors.append("table_value out of range: %d" % table_value)
	if pond_capacity < 1 or pond_capacity > 100:
		errors.append("pond_capacity out of range: %d" % pond_capacity)
	if river_ticks < 1 or river_ticks > 200:
		errors.append("river_ticks out of range: %d" % river_ticks)
	if river_window_ticks < 1 or river_window_ticks > 400:
		errors.append("river_window_ticks out of range: %d" % river_window_ticks)
	if log_capacity < 1 or log_capacity > 100:
		errors.append("log_capacity out of range: %d" % log_capacity)
	if starting_logs > log_capacity:
		errors.append("starting_logs exceeds log_capacity")
	if plank_capacity < 1 or plank_capacity > 100:
		errors.append("plank_capacity out of range: %d" % plank_capacity)
	if chair_capacity < 1 or chair_capacity > 100:
		errors.append("chair_capacity out of range: %d" % chair_capacity)
	if table_capacity < 1 or table_capacity > 100:
		errors.append("table_capacity out of range: %d" % table_capacity)
	if queue_capacity < 1 or queue_capacity > 20:
		errors.append("queue_capacity out of range: %d" % queue_capacity)
	if carry_capacity < 1 or carry_capacity > 20:
		errors.append("carry_capacity out of range: %d" % carry_capacity)
	if plank_carry < 1 or plank_carry > 20:
		errors.append("plank_carry out of range: %d" % plank_carry)
	if saw_ticks < 1 or saw_ticks > 300:
		errors.append("saw_ticks out of range: %d" % saw_ticks)
	if chair_ticks < 1 or chair_ticks > 300:
		errors.append("chair_ticks out of range: %d" % chair_ticks)
	if table_ticks < 1 or table_ticks > 300:
		errors.append("table_ticks out of range: %d" % table_ticks)
	if absf(growth - GROWTH) > 0.0001:
		errors.append("saw_cost_growth must be 1.25: %s" % str(growth))
	if max_saws < starting_saws or max_saws > 20:
		errors.append("max_saws out of range: %d" % max_saws)
	if base_cost <= 0 or base_cost > 10000:
		errors.append("saw_base_cost out of range: %d" % base_cost)
	if conveyor_cost <= 0 or conveyor_cost > 100000:
		errors.append("conveyor_cost out of range: %d" % conveyor_cost)
	if loader_cost <= 0 or loader_cost > 100000:
		errors.append("loader_cost out of range: %d" % loader_cost)
	if dam_cost <= 0 or dam_cost > 100000:
		errors.append("dam_cost out of range: %d" % dam_cost)
	if conveyor_ticks < 1 or conveyor_ticks > 100:
		errors.append("conveyor_ticks out of range: %d" % conveyor_ticks)
	if feeder_ticks < 1 or feeder_ticks > 100:
		errors.append("feeder_ticks out of range: %d" % feeder_ticks)
	if craftbot_ticks < 1 or craftbot_ticks > 100:
		errors.append("craftbot_ticks out of range: %d" % craftbot_ticks)
	if loader_ticks < 1 or loader_ticks > 100:
		errors.append("loader_ticks out of range: %d" % loader_ticks)
	if server_ticks < 1 or server_ticks > 100:
		errors.append("server_ticks out of range: %d" % server_ticks)
	if up_saws < 0 or up_planks < 0 or up_chairs < 0 or up_tables < 0 or up_carry < 0 or up_plank_carry < 0:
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
