class_name GasstationValidator
extends RefCounted
## Pure validator for Gas Station Tycoon levels: schema, economy invariants and
## a full replay of `solution` through GasstationRules to a win at `par_ticks`.

const Rules := preload("res://games/gasstation/gasstation_rules.gd")
const GROWTH := 1.25
const REQUIRED_KEYS := [
	"version", "game", "seed", "difficulty", "tick_ms", "starting_money",
	"starting_pumps", "starting_fuel", "fuel_value", "cashier_bonus",
	"fuel_batch_size", "fuel_batch_cost", "fuel_restock_at", "queue_capacity",
	"first_arrival_ticks", "attendant_ticks", "cashier_ticks", "tank_capacity",
	"canopy_upgrade_pumps", "canopy_upgrade_queue", "canopy_upgrade_tank",
	"pump_cost_growth", "service_ticks", "arrival_ticks", "pump_base_cost",
	"max_pumps", "pump_costs", "attendant_cost", "supplier_cost", "cashier_cost",
	"canopy_upgrade_costs", "goal_coins", "par_ticks", "solution",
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
	var starting_pumps := int(level["starting_pumps"])
	var starting_fuel := int(level["starting_fuel"])
	var fuel_value := int(level["fuel_value"])
	var cashier_bonus := int(level["cashier_bonus"])
	var fuel_batch_size := int(level["fuel_batch_size"])
	var fuel_batch_cost := int(level["fuel_batch_cost"])
	var fuel_restock_at := int(level["fuel_restock_at"])
	var queue_capacity := int(level["queue_capacity"])
	var first_arrival_ticks := int(level["first_arrival_ticks"])
	var attendant_ticks := int(level["attendant_ticks"])
	var cashier_ticks := int(level["cashier_ticks"])
	var tank_capacity := int(level["tank_capacity"])
	var upgrade_pumps := int(level["canopy_upgrade_pumps"])
	var upgrade_queue := int(level["canopy_upgrade_queue"])
	var upgrade_tank := int(level["canopy_upgrade_tank"])
	var growth := float(level["pump_cost_growth"])
	var service_ticks := int(level["service_ticks"])
	var arrival_ticks := int(level["arrival_ticks"])
	var pump_base_cost := int(level["pump_base_cost"])
	var max_pumps := int(level["max_pumps"])
	var attendant_cost := int(level["attendant_cost"])
	var supplier_cost := int(level["supplier_cost"])
	var cashier_cost := int(level["cashier_cost"])
	var goal_coins := int(level["goal_coins"])
	var par_ticks := int(level["par_ticks"])

	if starting_money < 0:
		errors.append("starting_money negative: %d" % starting_money)
	if starting_pumps < 1 or starting_pumps > 4:
		errors.append("starting_pumps out of range: %d" % starting_pumps)
	if tank_capacity < 1 or tank_capacity > 1000:
		errors.append("tank_capacity out of range: %d" % tank_capacity)
	if starting_fuel < 0 or starting_fuel > tank_capacity:
		errors.append("starting_fuel out of range: %d" % starting_fuel)
	if fuel_value <= 0 or fuel_value > 1000:
		errors.append("fuel_value out of range: %d" % fuel_value)
	if cashier_bonus < 0 or cashier_bonus > 1000:
		errors.append("cashier_bonus out of range: %d" % cashier_bonus)
	if fuel_batch_size <= 0 or fuel_batch_size > 1000:
		errors.append("fuel_batch_size out of range: %d" % fuel_batch_size)
	if fuel_batch_cost <= 0 or fuel_batch_cost > 10000:
		errors.append("fuel_batch_cost out of range: %d" % fuel_batch_cost)
	if fuel_restock_at < 0 or fuel_restock_at >= fuel_batch_size:
		errors.append("fuel_restock_at out of range: %d" % fuel_restock_at)
	if queue_capacity < 1 or queue_capacity > 20:
		errors.append("queue_capacity out of range: %d" % queue_capacity)
	if first_arrival_ticks < 0 or first_arrival_ticks > 100:
		errors.append("first_arrival_ticks out of range: %d" % first_arrival_ticks)
	if attendant_ticks < 1 or attendant_ticks > 100:
		errors.append("attendant_ticks out of range: %d" % attendant_ticks)
	if cashier_ticks < 1 or cashier_ticks > 100:
		errors.append("cashier_ticks out of range: %d" % cashier_ticks)
	if upgrade_pumps < 0 or upgrade_pumps > 5:
		errors.append("canopy_upgrade_pumps out of range: %d" % upgrade_pumps)
	if upgrade_queue < 0 or upgrade_queue > 10:
		errors.append("canopy_upgrade_queue out of range: %d" % upgrade_queue)
	if upgrade_tank < 0 or upgrade_tank > 100:
		errors.append("canopy_upgrade_tank out of range: %d" % upgrade_tank)
	if service_ticks < 1 or service_ticks > 200:
		errors.append("service_ticks out of range: %d" % service_ticks)
	if arrival_ticks < 1 or arrival_ticks > 200:
		errors.append("arrival_ticks out of range: %d" % arrival_ticks)
	if absf(growth - GROWTH) > 0.0001:
		errors.append("pump_cost_growth must be 1.25: %s" % str(growth))
	if max_pumps < starting_pumps or max_pumps > 4:
		errors.append("max_pumps out of range: %d" % max_pumps)
	if pump_base_cost <= 0 or pump_base_cost > 10000:
		errors.append("pump_base_cost out of range: %d" % pump_base_cost)
	if attendant_cost <= 0 or attendant_cost > 100000:
		errors.append("attendant_cost out of range: %d" % attendant_cost)
	if supplier_cost <= 0 or supplier_cost > 100000:
		errors.append("supplier_cost out of range: %d" % supplier_cost)
	if cashier_cost <= 0 or cashier_cost > 100000:
		errors.append("cashier_cost out of range: %d" % cashier_cost)
	if goal_coins <= 0 or goal_coins > 1000000:
		errors.append("goal_coins out of range: %d" % goal_coins)
	elif goal_coins % 10 != 0:
		errors.append("goal_coins must be a multiple of 10: %d" % goal_coins)

	# Canopy upgrade prices.
	var upgrade_costs: Array = []
	var upgrades_v: Variant = level["canopy_upgrade_costs"]
	if not (upgrades_v is Array):
		errors.append("canopy_upgrade_costs is not an array")
	else:
		upgrade_costs = upgrades_v
		if upgrade_costs.size() > 5:
			errors.append("too many canopy upgrades: %d" % upgrade_costs.size())
		var prev := 0
		for i in upgrade_costs.size():
			var c := int(upgrade_costs[i])
			if c <= 0:
				errors.append("canopy upgrade %d cost must be positive: %d" % [i, c])
			elif c <= prev:
				errors.append("canopy upgrade costs must be strictly increasing at %d" % i)
			prev = c

	# Pump costs table: one per purchasable pump up to the fully upgraded station.
	var total_pumps := max_pumps + upgrade_costs.size() * upgrade_pumps
	if total_pumps > 4:
		errors.append("total pump capacity too high: %d" % total_pumps)
	var costs_v: Variant = level["pump_costs"]
	if not (costs_v is Array):
		errors.append("pump_costs is not an array")
	else:
		var costs: Array = costs_v
		if costs.size() != total_pumps:
			errors.append("pump_costs size %d != %d" % [costs.size(), total_pumps])
		else:
			var prev_cost := 0
			for n in costs.size():
				var c := int(costs[n])
				var expected := Rules.pump_cost(pump_base_cost, n)
				if c != expected:
					errors.append("pump_costs[%d] %d != %d" % [n, c, expected])
				elif n > 0 and c <= prev_cost:
					errors.append("pump_costs must be strictly increasing at %d" % n)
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
