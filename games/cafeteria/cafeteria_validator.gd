class_name CafeteriaValidator
extends RefCounted
## Pure validator for Cafeteria Tycoon levels: schema, economy invariants and a
## full replay of `solution` through CafeteriaRules to a win at `par_ticks`.

const Rules := preload("res://games/cafeteria/cafeteria_rules.gd")
const GROWTH := 1.25
const REQUIRED_KEYS := [
	"version", "game", "seed", "difficulty", "tick_ms", "starting_money",
	"starting_machines", "starting_grounds", "coffee_value", "grounds_bag_size",
	"grounds_bag_cost", "grounds_restock_at", "tray_capacity", "brew_ticks",
	"pickup_capacity", "machine_base_cost", "machine_cost_growth", "max_machines",
	"machine_costs", "picker_cost", "picker_ticks", "cashier_cost",
	"cashier_ticks", "cafe_upgrade_costs", "cafe_upgrade_machines",
	"cafe_upgrade_slots", "cafe_upgrade_tray", "goal_coins",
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
	var starting_machines := int(level["starting_machines"])
	var starting_grounds := int(level["starting_grounds"])
	var coffee_value := int(level["coffee_value"])
	var grounds_bag_size := int(level["grounds_bag_size"])
	var grounds_bag_cost := int(level["grounds_bag_cost"])
	var grounds_restock_at := int(level["grounds_restock_at"])
	var tray_capacity := int(level["tray_capacity"])
	var brew_ticks := int(level["brew_ticks"])
	var pickup_capacity := int(level["pickup_capacity"])
	var machine_base_cost := int(level["machine_base_cost"])
	var growth := float(level["machine_cost_growth"])
	var max_machines := int(level["max_machines"])
	var picker_cost := int(level["picker_cost"])
	var picker_ticks := int(level["picker_ticks"])
	var cashier_cost := int(level["cashier_cost"])
	var cashier_ticks := int(level["cashier_ticks"])
	var upgrade_machines := int(level["cafe_upgrade_machines"])
	var upgrade_slots := int(level["cafe_upgrade_slots"])
	var upgrade_tray := int(level["cafe_upgrade_tray"])
	var goal_coins := int(level["goal_coins"])
	var par_ticks := int(level["par_ticks"])

	if starting_money < 0:
		errors.append("starting_money negative: %d" % starting_money)
	if starting_machines < 0 or starting_machines > 20:
		errors.append("starting_machines out of range: %d" % starting_machines)
	if starting_grounds < 0:
		errors.append("starting_grounds negative: %d" % starting_grounds)
	if coffee_value <= 0 or coffee_value > 1000:
		errors.append("coffee_value out of range: %d" % coffee_value)
	if grounds_bag_size <= 0 or grounds_bag_size > 1000:
		errors.append("grounds_bag_size out of range: %d" % grounds_bag_size)
	if grounds_bag_cost <= 0 or grounds_bag_cost > 10000:
		errors.append("grounds_bag_cost out of range: %d" % grounds_bag_cost)
	if grounds_restock_at < 0 or grounds_restock_at >= grounds_bag_size:
		errors.append("grounds_restock_at out of range: %d" % grounds_restock_at)
	if tray_capacity < 1 or tray_capacity > 20:
		errors.append("tray_capacity out of range: %d" % tray_capacity)
	if pickup_capacity < 1 or pickup_capacity > 20:
		errors.append("pickup_capacity out of range: %d" % pickup_capacity)
	if brew_ticks < 1 or brew_ticks > 200:
		errors.append("brew_ticks out of range: %d" % brew_ticks)
	if absf(growth - GROWTH) > 0.0001:
		errors.append("machine_cost_growth must be 1.25: %s" % str(growth))
	if max_machines < starting_machines or max_machines > 20:
		errors.append("max_machines out of range: %d" % max_machines)
	if machine_base_cost <= 0 or machine_base_cost > 10000:
		errors.append("machine_base_cost out of range: %d" % machine_base_cost)
	if picker_cost <= 0 or picker_cost > 100000:
		errors.append("picker_cost out of range: %d" % picker_cost)
	if cashier_cost <= 0 or cashier_cost > 100000:
		errors.append("cashier_cost out of range: %d" % cashier_cost)
	if picker_ticks < 1 or picker_ticks > 100:
		errors.append("picker_ticks out of range: %d" % picker_ticks)
	if cashier_ticks < 1 or cashier_ticks > 100:
		errors.append("cashier_ticks out of range: %d" % cashier_ticks)
	if upgrade_machines < 0 or upgrade_slots < 0 or upgrade_tray < 0:
		errors.append("cafe upgrade bonuses must be >= 0")
	if goal_coins <= 0 or goal_coins > 1000000:
		errors.append("goal_coins out of range: %d" % goal_coins)
	elif goal_coins % 10 != 0:
		errors.append("goal_coins must be a multiple of 10: %d" % goal_coins)

	# Kitchen upgrade prices.
	var upgrade_costs: Array = []
	var upgrades_v: Variant = level["cafe_upgrade_costs"]
	if not (upgrades_v is Array):
		errors.append("cafe_upgrade_costs is not an array")
	else:
		upgrade_costs = upgrades_v
		if upgrade_costs.size() > 5:
			errors.append("too many cafe upgrades: %d" % upgrade_costs.size())
		var prev := 0
		for i in upgrade_costs.size():
			var c := int(upgrade_costs[i])
			if c <= 0:
				errors.append("cafe upgrade %d cost must be positive: %d" % [i, c])
			elif c <= prev:
				errors.append("cafe upgrade costs must be strictly increasing at %d" % i)
			prev = c

	# Oven costs table: one per purchasable machine up to the fully upgraded cafe.
	var total_machines := max_machines + upgrade_costs.size() * upgrade_machines
	if total_machines > 30:
		errors.append("total machine capacity too high: %d" % total_machines)
	var costs_v: Variant = level["machine_costs"]
	if not (costs_v is Array):
		errors.append("machine_costs is not an array")
	else:
		var costs: Array = costs_v
		if costs.size() != total_machines:
			errors.append("machine_costs size %d != %d" % [costs.size(), total_machines])
		else:
			var prev_cost := 0
			for n in costs.size():
				var c := int(costs[n])
				var expected := Rules.machine_cost(machine_base_cost, n)
				if c != expected:
					errors.append("machine_costs[%d] %d != %d" % [n, c, expected])
				elif n > 0 and c <= prev_cost:
					errors.append("machine_costs must be strictly increasing at %d" % n)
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
