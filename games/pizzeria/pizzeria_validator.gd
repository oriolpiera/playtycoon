class_name PizzeriaValidator
extends RefCounted
## Pure validator for Pizza Tycoon levels: schema, economy invariants and a
## full replay of `solution` through PizzeriaRules to a win at `par_ticks`.

const Rules := preload("res://games/pizzeria/pizzeria_rules.gd")
const GROWTH := 1.25
const REQUIRED_KEYS := [
	"version", "game", "seed", "difficulty", "tick_ms", "starting_money",
	"starting_ovens", "starting_sauce", "pizza_value", "sauce_bag_size",
	"sauce_bag_cost", "sauce_restock_at", "tray_capacity", "bake_ticks",
	"oven_capacity", "oven_base_cost", "oven_cost_growth", "max_ovens",
	"oven_costs", "gardener_cost", "gardener_ticks", "cashier_cost",
	"cashier_ticks", "kitchen_upgrade_costs", "kitchen_upgrade_ovens",
	"kitchen_upgrade_slots", "kitchen_upgrade_tray", "goal_coins",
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
	var starting_ovens := int(level["starting_ovens"])
	var starting_sauce := int(level["starting_sauce"])
	var pizza_value := int(level["pizza_value"])
	var sauce_bag_size := int(level["sauce_bag_size"])
	var sauce_bag_cost := int(level["sauce_bag_cost"])
	var sauce_restock_at := int(level["sauce_restock_at"])
	var tray_capacity := int(level["tray_capacity"])
	var bake_ticks := int(level["bake_ticks"])
	var oven_capacity := int(level["oven_capacity"])
	var oven_base_cost := int(level["oven_base_cost"])
	var growth := float(level["oven_cost_growth"])
	var max_ovens := int(level["max_ovens"])
	var gardener_cost := int(level["gardener_cost"])
	var gardener_ticks := int(level["gardener_ticks"])
	var cashier_cost := int(level["cashier_cost"])
	var cashier_ticks := int(level["cashier_ticks"])
	var upgrade_ovens := int(level["kitchen_upgrade_ovens"])
	var upgrade_slots := int(level["kitchen_upgrade_slots"])
	var upgrade_tray := int(level["kitchen_upgrade_tray"])
	var goal_coins := int(level["goal_coins"])
	var par_ticks := int(level["par_ticks"])

	if starting_money < 0:
		errors.append("starting_money negative: %d" % starting_money)
	if starting_ovens < 0 or starting_ovens > 20:
		errors.append("starting_ovens out of range: %d" % starting_ovens)
	if starting_sauce < 0:
		errors.append("starting_sauce negative: %d" % starting_sauce)
	if pizza_value <= 0 or pizza_value > 1000:
		errors.append("pizza_value out of range: %d" % pizza_value)
	if sauce_bag_size <= 0 or sauce_bag_size > 1000:
		errors.append("sauce_bag_size out of range: %d" % sauce_bag_size)
	if sauce_bag_cost <= 0 or sauce_bag_cost > 10000:
		errors.append("sauce_bag_cost out of range: %d" % sauce_bag_cost)
	if sauce_restock_at < 0 or sauce_restock_at >= sauce_bag_size:
		errors.append("sauce_restock_at out of range: %d" % sauce_restock_at)
	if tray_capacity < 1 or tray_capacity > 20:
		errors.append("tray_capacity out of range: %d" % tray_capacity)
	if oven_capacity < 1 or oven_capacity > 20:
		errors.append("oven_capacity out of range: %d" % oven_capacity)
	if bake_ticks < 1 or bake_ticks > 200:
		errors.append("bake_ticks out of range: %d" % bake_ticks)
	if absf(growth - GROWTH) > 0.0001:
		errors.append("oven_cost_growth must be 1.25: %s" % str(growth))
	if max_ovens < starting_ovens or max_ovens > 20:
		errors.append("max_ovens out of range: %d" % max_ovens)
	if oven_base_cost <= 0 or oven_base_cost > 10000:
		errors.append("oven_base_cost out of range: %d" % oven_base_cost)
	if gardener_cost <= 0 or gardener_cost > 100000:
		errors.append("gardener_cost out of range: %d" % gardener_cost)
	if cashier_cost <= 0 or cashier_cost > 100000:
		errors.append("cashier_cost out of range: %d" % cashier_cost)
	if gardener_ticks < 1 or gardener_ticks > 100:
		errors.append("gardener_ticks out of range: %d" % gardener_ticks)
	if cashier_ticks < 1 or cashier_ticks > 100:
		errors.append("cashier_ticks out of range: %d" % cashier_ticks)
	if upgrade_ovens < 0 or upgrade_slots < 0 or upgrade_tray < 0:
		errors.append("kitchen upgrade bonuses must be >= 0")
	if goal_coins <= 0 or goal_coins > 1000000:
		errors.append("goal_coins out of range: %d" % goal_coins)
	elif goal_coins % 10 != 0:
		errors.append("goal_coins must be a multiple of 10: %d" % goal_coins)

	# Kitchen upgrade prices.
	var upgrade_costs: Array = []
	var upgrades_v: Variant = level["kitchen_upgrade_costs"]
	if not (upgrades_v is Array):
		errors.append("kitchen_upgrade_costs is not an array")
	else:
		upgrade_costs = upgrades_v
		if upgrade_costs.size() > 5:
			errors.append("too many kitchen upgrades: %d" % upgrade_costs.size())
		var prev := 0
		for i in upgrade_costs.size():
			var c := int(upgrade_costs[i])
			if c <= 0:
				errors.append("kitchen upgrade %d cost must be positive: %d" % [i, c])
			elif c <= prev:
				errors.append("kitchen upgrade costs must be strictly increasing at %d" % i)
			prev = c

	# Oven costs table: one per purchasable oven up to the fully upgraded kitchen.
	var total_ovens := max_ovens + upgrade_costs.size() * upgrade_ovens
	if total_ovens > 30:
		errors.append("total oven capacity too high: %d" % total_ovens)
	var costs_v: Variant = level["oven_costs"]
	if not (costs_v is Array):
		errors.append("oven_costs is not an array")
	else:
		var costs: Array = costs_v
		if costs.size() != total_ovens:
			errors.append("oven_costs size %d != %d" % [costs.size(), total_ovens])
		else:
			var prev_cost := 0
			for n in costs.size():
				var c := int(costs[n])
				var expected := Rules.oven_cost(oven_base_cost, n)
				if c != expected:
					errors.append("oven_costs[%d] %d != %d" % [n, c, expected])
				elif n > 0 and c <= prev_cost:
					errors.append("oven_costs must be strictly increasing at %d" % n)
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
