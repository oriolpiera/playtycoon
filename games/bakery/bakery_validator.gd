class_name BakeryValidator
extends RefCounted
## Pure validator for Bakery Tycoon levels: schema, economy invariants and a
## full replay of `solution` through BakeryRules to a win at `par_ticks`.

const Rules := preload("res://games/bakery/bakery_rules.gd")
const GROWTH := 1.25
const REQUIRED_KEYS := [
	"version", "game", "seed", "difficulty", "tick_ms", "starting_money",
	"starting_ovens", "starting_proof", "starting_dough", "bread_value",
	"dough_bag_size", "dough_bag_cost", "dough_restock_at", "carry_capacity",
	"proof_ticks", "bake_ticks", "display_capacity", "oven_base_cost",
	"proof_base_cost", "cost_growth", "max_ovens", "max_proof", "oven_costs",
	"proof_costs", "baker_cost", "baker_ticks", "packer_ticks",
	"cashier_cost", "cashier_ticks", "bakery_upgrade_costs",
	"bakery_upgrade_ovens", "bakery_upgrade_proof", "bakery_upgrade_slots",
	"bakery_upgrade_carry", "goal_coins", "par_ticks", "solution",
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
	var starting_proof := int(level["starting_proof"])
	var starting_dough := int(level["starting_dough"])
	var bread_value := int(level["bread_value"])
	var dough_bag_size := int(level["dough_bag_size"])
	var dough_bag_cost := int(level["dough_bag_cost"])
	var dough_restock_at := int(level["dough_restock_at"])
	var carry_capacity := int(level["carry_capacity"])
	var proof_ticks := int(level["proof_ticks"])
	var bake_ticks := int(level["bake_ticks"])
	var display_capacity := int(level["display_capacity"])
	var oven_base_cost := int(level["oven_base_cost"])
	var proof_base_cost := int(level["proof_base_cost"])
	var growth := float(level["cost_growth"])
	var max_ovens := int(level["max_ovens"])
	var max_proof := int(level["max_proof"])
	var baker_cost := int(level["baker_cost"])
	var baker_ticks := int(level["baker_ticks"])
	var packer_ticks := int(level["packer_ticks"])
	var cashier_cost := int(level["cashier_cost"])
	var cashier_ticks := int(level["cashier_ticks"])
	var upgrade_ovens := int(level["bakery_upgrade_ovens"])
	var upgrade_proof := int(level["bakery_upgrade_proof"])
	var upgrade_slots := int(level["bakery_upgrade_slots"])
	var upgrade_carry := int(level["bakery_upgrade_carry"])
	var goal_coins := int(level["goal_coins"])
	var par_ticks := int(level["par_ticks"])

	if starting_money < 0:
		errors.append("starting_money negative: %d" % starting_money)
	if starting_ovens < 0 or starting_ovens > 20:
		errors.append("starting_ovens out of range: %d" % starting_ovens)
	if starting_proof < 1 or starting_proof > 20:
		errors.append("starting_proof out of range: %d" % starting_proof)
	if starting_dough < 0:
		errors.append("starting_dough negative: %d" % starting_dough)
	if bread_value <= 0 or bread_value > 1000:
		errors.append("bread_value out of range: %d" % bread_value)
	if dough_bag_size <= 0 or dough_bag_size > 1000:
		errors.append("dough_bag_size out of range: %d" % dough_bag_size)
	if dough_bag_cost <= 0 or dough_bag_cost > 10000:
		errors.append("dough_bag_cost out of range: %d" % dough_bag_cost)
	if dough_restock_at < 0 or dough_restock_at >= dough_bag_size:
		errors.append("dough_restock_at out of range: %d" % dough_restock_at)
	if carry_capacity < 1 or carry_capacity > 20:
		errors.append("carry_capacity out of range: %d" % carry_capacity)
	if proof_ticks < 1 or proof_ticks > 200:
		errors.append("proof_ticks out of range: %d" % proof_ticks)
	if bake_ticks < 1 or bake_ticks > 200:
		errors.append("bake_ticks out of range: %d" % bake_ticks)
	if display_capacity < 1 or display_capacity > 20:
		errors.append("display_capacity out of range: %d" % display_capacity)
	if absf(growth - GROWTH) > 0.0001:
		errors.append("cost_growth must be 1.25: %s" % str(growth))
	if max_ovens < starting_ovens or max_ovens > 20:
		errors.append("max_ovens out of range: %d" % max_ovens)
	if max_proof < starting_proof or max_proof > 20:
		errors.append("max_proof out of range: %d" % max_proof)
	if oven_base_cost <= 0 or oven_base_cost > 10000:
		errors.append("oven_base_cost out of range: %d" % oven_base_cost)
	if proof_base_cost <= 0 or proof_base_cost > 10000:
		errors.append("proof_base_cost out of range: %d" % proof_base_cost)
	if baker_cost <= 0 or baker_cost > 100000:
		errors.append("baker_cost out of range: %d" % baker_cost)
	if cashier_cost <= 0 or cashier_cost > 100000:
		errors.append("cashier_cost out of range: %d" % cashier_cost)
	if baker_ticks < 1 or baker_ticks > 100:
		errors.append("baker_ticks out of range: %d" % baker_ticks)
	if packer_ticks < 1 or packer_ticks > 100:
		errors.append("packer_ticks out of range: %d" % packer_ticks)
	if cashier_ticks < 1 or cashier_ticks > 100:
		errors.append("cashier_ticks out of range: %d" % cashier_ticks)
	if upgrade_ovens < 0 or upgrade_proof < 0 or upgrade_slots < 0 or upgrade_carry < 0:
		errors.append("bakery upgrade bonuses must be >= 0")
	if goal_coins <= 0 or goal_coins > 1000000:
		errors.append("goal_coins out of range: %d" % goal_coins)
	elif goal_coins % 10 != 0:
		errors.append("goal_coins must be a multiple of 10: %d" % goal_coins)

	# Bakery upgrade prices.
	var upgrade_costs: Array = []
	var upgrades_v: Variant = level["bakery_upgrade_costs"]
	if not (upgrades_v is Array):
		errors.append("bakery_upgrade_costs is not an array")
	else:
		upgrade_costs = upgrades_v
		if upgrade_costs.size() > 5:
			errors.append("too many bakery upgrades: %d" % upgrade_costs.size())
		var prev := 0
		for i in upgrade_costs.size():
			var c := int(upgrade_costs[i])
			if c <= 0:
				errors.append("bakery upgrade %d cost must be positive: %d" % [i, c])
			elif c <= prev:
				errors.append("bakery upgrade costs must be strictly increasing at %d" % i)
			prev = c

	# Oven cost table up to the fully upgraded bakery.
	var total_ovens := max_ovens + upgrade_costs.size() * upgrade_ovens
	if total_ovens > 30:
		errors.append("total oven capacity too high: %d" % total_ovens)
	_validate_cost_table(errors, "oven_costs", level["oven_costs"], total_ovens, oven_base_cost, Rules.oven_cost)

	# Proofing-slot cost table up to the fully upgraded bakery.
	var total_proof := max_proof + upgrade_costs.size() * upgrade_proof
	if total_proof > 30:
		errors.append("total proof capacity too high: %d" % total_proof)
	_validate_cost_table(errors, "proof_costs", level["proof_costs"], total_proof, proof_base_cost, Rules.proof_cost)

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


static func _validate_cost_table(errors: Array[String], label: String, table_v: Variant, expected_size: int, base_cost: int, formula: Callable) -> void:
	if not (table_v is Array):
		errors.append("%s is not an array" % label)
		return
	var table: Array = table_v
	if table.size() != expected_size:
		errors.append("%s size %d != %d" % [label, table.size(), expected_size])
		return
	var prev_cost := 0
	for n in table.size():
		var c := int(table[n])
		var expected := int(formula.call(base_cost, n))
		if c != expected:
			errors.append("%s[%d] %d != %d" % [label, n, c, expected])
		elif n > 0 and c <= prev_cost:
			errors.append("%s must be strictly increasing at %d" % [label, n])
		prev_cost = c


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
