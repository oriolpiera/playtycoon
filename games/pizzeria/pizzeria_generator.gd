class_name PizzeriaGenerator
extends RefCounted
## Pure, deterministic generator for Pizza Tycoon.
## No scene-tree access: unit-testable headless.
##
## Each level is the difficulty row with small per-seed jitter on the goal,
## baking interval and prices. The candidate is accepted only when the greedy
## reference policy (PizzeriaPolicy) wins inside the difficulty's par window
## and PizzeriaValidator replays its solution to a win at par_ticks.

const CONFIG_PATH := "res://data/pizzeria/difficulty.json"
const Rules := preload("res://games/pizzeria/pizzeria_rules.gd")
const Policy := preload("res://games/pizzeria/pizzeria_policy.gd")
const Validator := preload("res://games/pizzeria/pizzeria_validator.gd")
const MAX_ATTEMPTS := 80

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid pizzeria difficulty table")
		_config = parsed
	return _config


## Merged common constants + difficulty row (all values as ints, except the
## `kitchen_upgrade_costs` Array[int]).
static func difficulty_params(difficulty: int) -> Dictionary:
	var cfg := load_config()
	var rows: Array = cfg["difficulties"]
	var idx: int = clampi(difficulty, 1, rows.size()) - 1
	var row: Dictionary = rows[idx]
	var upgrade_costs: Array = []
	for c in (row["kitchen_upgrade_costs"] as Array):
		upgrade_costs.append(int(c))
	return {
		"level": int(row["level"]),
		"tick_ms": int(cfg["tick_ms"]),
		"starting_money": int(cfg["starting_money"]),
		"starting_ovens": int(cfg["starting_ovens"]),
		"starting_sauce": int(cfg["starting_sauce"]),
		"pizza_value": int(cfg["pizza_value"]),
		"sauce_bag_size": int(cfg["sauce_bag_size"]),
		"sauce_bag_cost": int(cfg["sauce_bag_cost"]),
		"sauce_restock_at": int(cfg["sauce_restock_at"]),
		"tray_capacity": int(cfg["tray_capacity"]),
		"gardener_ticks": int(cfg["gardener_ticks"]),
		"cashier_ticks": int(cfg["cashier_ticks"]),
		"oven_cost_growth": float(cfg["oven_cost_growth"]),
		"kitchen_upgrade_ovens": int(cfg["kitchen_upgrade_ovens"]),
		"kitchen_upgrade_slots": int(cfg["kitchen_upgrade_slots"]),
		"kitchen_upgrade_tray": int(cfg["kitchen_upgrade_tray"]),
		"bake_ticks": int(row["bake_ticks"]),
		"oven_capacity": int(row["oven_capacity"]),
		"oven_base_cost": int(row["oven_base_cost"]),
		"max_ovens": int(row["max_ovens"]),
		"gardener_cost": int(row["gardener_cost"]),
		"cashier_cost": int(row["cashier_cost"]),
		"kitchen_upgrade_costs": upgrade_costs,
		"goal_coins": int(row["goal_coins"]),
		"par_min_ticks": int(row["par_min_ticks"]),
		"par_max_ticks": int(row["par_max_ticks"]),
	}


static func generate(seed: int, difficulty: int) -> Dictionary:
	var params := difficulty_params(difficulty)
	var attempt_seed := seed
	for attempt in MAX_ATTEMPTS:
		var rng := RandomNumberGenerator.new()
		rng.seed = attempt_seed
		var candidate := _build(rng, params, seed)
		if not candidate.is_empty() and bool(Validator.validate(candidate)["ok"]):
			return candidate
		attempt_seed = (attempt_seed * 1103515245 + 12345 + (attempt + 1) * 7919) & 0x7fffffff

	assert(false, "PizzeriaGenerator: could not generate level for seed=%d difficulty=%d" % [seed, difficulty])
	return {}


static func _build(rng: RandomNumberGenerator, params: Dictionary, seed: int) -> Dictionary:
	var goal_coins: int = maxi(50, roundi(float(params["goal_coins"]) * rng.randf_range(0.90, 1.10) / 10.0) * 10)
	var bake_ticks: int = maxi(10, int(params["bake_ticks"]) + rng.randi_range(-2, 2))
	var base_cost: int = maxi(1, int(params["oven_base_cost"]) + rng.randi_range(-2, 2))
	var gardener_cost: int = maxi(5, roundi(float(int(params["gardener_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)
	var cashier_cost: int = maxi(5, roundi(float(int(params["cashier_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)

	var upgrade_costs: Array = (params["kitchen_upgrade_costs"] as Array).duplicate()
	var upgrade_ovens := int(params["kitchen_upgrade_ovens"])
	var total_ovens := int(params["max_ovens"]) + upgrade_costs.size() * upgrade_ovens
	var oven_costs: Array = []
	for n in total_ovens:
		oven_costs.append(Rules.oven_cost(base_cost, n))

	var candidate := {
		"version": 1,
		"game": Rules.GAME_ID,
		"seed": seed,
		"difficulty": int(params["level"]),
		"tick_ms": int(params["tick_ms"]),
		"starting_money": int(params["starting_money"]),
		"starting_ovens": int(params["starting_ovens"]),
		"starting_sauce": int(params["starting_sauce"]),
		"pizza_value": int(params["pizza_value"]),
		"sauce_bag_size": int(params["sauce_bag_size"]),
		"sauce_bag_cost": int(params["sauce_bag_cost"]),
		"sauce_restock_at": int(params["sauce_restock_at"]),
		"tray_capacity": int(params["tray_capacity"]),
		"bake_ticks": bake_ticks,
		"oven_capacity": int(params["oven_capacity"]),
		"oven_base_cost": base_cost,
		"oven_cost_growth": float(params["oven_cost_growth"]),
		"max_ovens": int(params["max_ovens"]),
		"oven_costs": oven_costs,
		"gardener_cost": gardener_cost,
		"gardener_ticks": int(params["gardener_ticks"]),
		"cashier_cost": cashier_cost,
		"cashier_ticks": int(params["cashier_ticks"]),
		"kitchen_upgrade_costs": upgrade_costs,
		"kitchen_upgrade_ovens": upgrade_ovens,
		"kitchen_upgrade_slots": int(params["kitchen_upgrade_slots"]),
		"kitchen_upgrade_tray": int(params["kitchen_upgrade_tray"]),
		"goal_coins": goal_coins,
		"par_ticks": 0,
		"solution": [],
	}

	var result := Policy.solve(candidate)
	if not bool(result["won"]):
		return {}
	var par := int(result["par_ticks"])
	if par < int(params["par_min_ticks"]) or par > int(params["par_max_ticks"]):
		return {}
	candidate["par_ticks"] = par
	candidate["solution"] = result["solution"]
	return candidate
