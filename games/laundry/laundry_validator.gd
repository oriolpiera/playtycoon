class_name LaundryValidator
extends RefCounted
## Pure validator for Laundry Tycoon levels: schema, economy invariants and a
## full replay of `solution` through LaundryRules to a win at `par_ticks`.

const Rules := preload("res://games/laundry/laundry_rules.gd")
const GROWTH := 1.25
const REQUIRED_KEYS := [
	"version", "game", "seed", "difficulty", "tick_ms", "starting_money",
	"starting_washers", "starting_dryers", "starting_soap", "laundry_value",
	"soap_bag_size", "soap_bag_cost", "soap_restock_at", "carry_capacity",
	"wash_ticks", "dry_ticks", "display_capacity", "washer_base_cost",
	"cost_growth", "max_washers", "washer_costs", "picker_cost",
	"picker_ticks", "runner_ticks", "folder_ticks", "cashier_cost",
	"cashier_ticks", "laundry_upgrade_costs", "laundry_upgrade_washers",
	"laundry_upgrade_dryers", "laundry_upgrade_slots", "laundry_upgrade_carry",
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
	var starting_washers := int(level["starting_washers"])
	var starting_dryers := int(level["starting_dryers"])
	var starting_soap := int(level["starting_soap"])
	var laundry_value := int(level["laundry_value"])
	var soap_bag_size := int(level["soap_bag_size"])
	var soap_bag_cost := int(level["soap_bag_cost"])
	var soap_restock_at := int(level["soap_restock_at"])
	var carry_capacity := int(level["carry_capacity"])
	var wash_ticks := int(level["wash_ticks"])
	var dry_ticks := int(level["dry_ticks"])
	var display_capacity := int(level["display_capacity"])
	var washer_base_cost := int(level["washer_base_cost"])
	var growth := float(level["cost_growth"])
	var max_washers := int(level["max_washers"])
	var picker_cost := int(level["picker_cost"])
	var picker_ticks := int(level["picker_ticks"])
	var runner_ticks := int(level["runner_ticks"])
	var folder_ticks := int(level["folder_ticks"])
	var cashier_cost := int(level["cashier_cost"])
	var cashier_ticks := int(level["cashier_ticks"])
	var upgrade_washers := int(level["laundry_upgrade_washers"])
	var upgrade_dryers := int(level["laundry_upgrade_dryers"])
	var upgrade_slots := int(level["laundry_upgrade_slots"])
	var upgrade_carry := int(level["laundry_upgrade_carry"])
	var goal_coins := int(level["goal_coins"])
	var par_ticks := int(level["par_ticks"])

	if starting_money < 0:
		errors.append("starting_money negative: %d" % starting_money)
	if starting_washers < 0 or starting_washers > 20:
		errors.append("starting_washers out of range: %d" % starting_washers)
	if starting_dryers < 1 or starting_dryers > 20:
		errors.append("starting_dryers out of range: %d" % starting_dryers)
	if starting_soap < 0:
		errors.append("starting_soap negative: %d" % starting_soap)
	if laundry_value <= 0 or laundry_value > 1000:
		errors.append("laundry_value out of range: %d" % laundry_value)
	if soap_bag_size <= 0 or soap_bag_size > 1000:
		errors.append("soap_bag_size out of range: %d" % soap_bag_size)
	if soap_bag_cost <= 0 or soap_bag_cost > 10000:
		errors.append("soap_bag_cost out of range: %d" % soap_bag_cost)
	if soap_restock_at < 0 or soap_restock_at >= soap_bag_size:
		errors.append("soap_restock_at out of range: %d" % soap_restock_at)
	if carry_capacity < 1 or carry_capacity > 20:
		errors.append("carry_capacity out of range: %d" % carry_capacity)
	if wash_ticks < 1 or wash_ticks > 200:
		errors.append("wash_ticks out of range: %d" % wash_ticks)
	if dry_ticks < 1 or dry_ticks > 200:
		errors.append("dry_ticks out of range: %d" % dry_ticks)
	if display_capacity < 1 or display_capacity > 20:
		errors.append("display_capacity out of range: %d" % display_capacity)
	if absf(growth - GROWTH) > 0.0001:
		errors.append("cost_growth must be 1.25: %s" % str(growth))
	if max_washers < starting_washers or max_washers > 20:
		errors.append("max_washers out of range: %d" % max_washers)
	if washer_base_cost <= 0 or washer_base_cost > 10000:
		errors.append("washer_base_cost out of range: %d" % washer_base_cost)
	if picker_cost <= 0 or picker_cost > 100000:
		errors.append("picker_cost out of range: %d" % picker_cost)
	if cashier_cost <= 0 or cashier_cost > 100000:
		errors.append("cashier_cost out of range: %d" % cashier_cost)
	if picker_ticks < 1 or picker_ticks > 100:
		errors.append("picker_ticks out of range: %d" % picker_ticks)
	if runner_ticks < 1 or runner_ticks > 100:
		errors.append("runner_ticks out of range: %d" % runner_ticks)
	if folder_ticks < 1 or folder_ticks > 100:
		errors.append("folder_ticks out of range: %d" % folder_ticks)
	if cashier_ticks < 1 or cashier_ticks > 100:
		errors.append("cashier_ticks out of range: %d" % cashier_ticks)
	if upgrade_washers < 0 or upgrade_dryers < 0 or upgrade_slots < 0 or upgrade_carry < 0:
		errors.append("laundry upgrade bonuses must be >= 0")
	if goal_coins <= 0 or goal_coins > 1000000:
		errors.append("goal_coins out of range: %d" % goal_coins)
	elif goal_coins % 10 != 0:
		errors.append("goal_coins must be a multiple of 10: %d" % goal_coins)

	# Laundry upgrade prices.
	var upgrade_costs: Array = []
	var upgrades_v: Variant = level["laundry_upgrade_costs"]
	if not (upgrades_v is Array):
		errors.append("laundry_upgrade_costs is not an array")
	else:
		upgrade_costs = upgrades_v
		if upgrade_costs.size() > 5:
			errors.append("too many laundry upgrades: %d" % upgrade_costs.size())
		var prev := 0
		for i in upgrade_costs.size():
			var c := int(upgrade_costs[i])
			if c <= 0:
				errors.append("laundry upgrade %d cost must be positive: %d" % [i, c])
			elif c <= prev:
				errors.append("laundry upgrade costs must be strictly increasing at %d" % i)
			prev = c

	# Washer cost table up to the fully upgraded laundry.
	var total_washers := max_washers + upgrade_costs.size() * upgrade_washers
	if total_washers > 30:
		errors.append("total washer capacity too high: %d" % total_washers)
	var costs_v: Variant = level["washer_costs"]
	if not (costs_v is Array):
		errors.append("washer_costs is not an array")
	else:
		var costs: Array = costs_v
		if costs.size() != total_washers:
			errors.append("washer_costs size %d != %d" % [costs.size(), total_washers])
		else:
			var prev_cost := 0
			for n in costs.size():
				var c := int(costs[n])
				var expected := Rules.washer_cost(washer_base_cost, n)
				if c != expected:
					errors.append("washer_costs[%d] %d != %d" % [n, c, expected])
				elif n > 0 and c <= prev_cost:
					errors.append("washer_costs must be strictly increasing at %d" % n)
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
