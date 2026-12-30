class_name CafeteriaGenerator
extends RefCounted
## Pure, deterministic generator for Cafeteria Tycoon.
## No scene-tree access: unit-testable headless.
##
## Each level is the difficulty row with small per-seed jitter on the goal,
## brewing interval and prices. The candidate is accepted only when the greedy
## reference policy (CafeteriaPolicy) wins inside the difficulty's par window
## and CafeteriaValidator replays its solution to a win at par_ticks.

const CONFIG_PATH := "res://data/cafeteria/difficulty.json"
const Rules := preload("res://games/cafeteria/cafeteria_rules.gd")
const Policy := preload("res://games/cafeteria/cafeteria_policy.gd")
const Validator := preload("res://games/cafeteria/cafeteria_validator.gd")
const MAX_ATTEMPTS := 80

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid cafeteria difficulty table")
		_config = parsed
	return _config


## Merged common constants + difficulty row (all values as ints, except the
## `cafe_upgrade_costs` Array[int]).
static func difficulty_params(difficulty: int) -> Dictionary:
	var cfg := load_config()
	var rows: Array = cfg["difficulties"]
	var idx: int = clampi(difficulty, 1, rows.size()) - 1
	var row: Dictionary = rows[idx]
	var upgrade_costs: Array = []
	for c in (row["cafe_upgrade_costs"] as Array):
		upgrade_costs.append(int(c))
	return {
		"level": int(row["level"]),
		"tick_ms": int(cfg["tick_ms"]),
		"starting_money": int(cfg["starting_money"]),
		"starting_machines": int(cfg["starting_machines"]),
		"starting_grounds": int(cfg["starting_grounds"]),
		"coffee_value": int(cfg["coffee_value"]),
		"grounds_bag_size": int(cfg["grounds_bag_size"]),
		"grounds_bag_cost": int(cfg["grounds_bag_cost"]),
		"grounds_restock_at": int(cfg["grounds_restock_at"]),
		"tray_capacity": int(cfg["tray_capacity"]),
		"picker_ticks": int(cfg["picker_ticks"]),
		"cashier_ticks": int(cfg["cashier_ticks"]),
		"machine_cost_growth": float(cfg["machine_cost_growth"]),
		"cafe_upgrade_machines": int(cfg["cafe_upgrade_machines"]),
		"cafe_upgrade_slots": int(cfg["cafe_upgrade_slots"]),
		"cafe_upgrade_tray": int(cfg["cafe_upgrade_tray"]),
		"brew_ticks": int(row["brew_ticks"]),
		"pickup_capacity": int(row["pickup_capacity"]),
		"machine_base_cost": int(row["machine_base_cost"]),
		"max_machines": int(row["max_machines"]),
		"picker_cost": int(row["picker_cost"]),
		"cashier_cost": int(row["cashier_cost"]),
		"cafe_upgrade_costs": upgrade_costs,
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

	assert(false, "CafeteriaGenerator: could not generate level for seed=%d difficulty=%d" % [seed, difficulty])
	return {}


static func _build(rng: RandomNumberGenerator, params: Dictionary, seed: int) -> Dictionary:
	var goal_coins: int = maxi(50, roundi(float(params["goal_coins"]) * rng.randf_range(0.90, 1.10) / 10.0) * 10)
	var brew_ticks: int = maxi(10, int(params["brew_ticks"]) + rng.randi_range(-2, 2))
	var base_cost: int = maxi(1, int(params["machine_base_cost"]) + rng.randi_range(-2, 2))
	var picker_cost: int = maxi(5, roundi(float(int(params["picker_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)
	var cashier_cost: int = maxi(5, roundi(float(int(params["cashier_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)

	var upgrade_costs: Array = (params["cafe_upgrade_costs"] as Array).duplicate()
	var upgrade_machines := int(params["cafe_upgrade_machines"])
	var total_machines := int(params["max_machines"]) + upgrade_costs.size() * upgrade_machines
	var machine_costs: Array = []
	for n in total_machines:
		machine_costs.append(Rules.machine_cost(base_cost, n))

	var candidate := {
		"version": 1,
		"game": Rules.GAME_ID,
		"seed": seed,
		"difficulty": int(params["level"]),
		"tick_ms": int(params["tick_ms"]),
		"starting_money": int(params["starting_money"]),
		"starting_machines": int(params["starting_machines"]),
		"starting_grounds": int(params["starting_grounds"]),
		"coffee_value": int(params["coffee_value"]),
		"grounds_bag_size": int(params["grounds_bag_size"]),
		"grounds_bag_cost": int(params["grounds_bag_cost"]),
		"grounds_restock_at": int(params["grounds_restock_at"]),
		"tray_capacity": int(params["tray_capacity"]),
		"brew_ticks": brew_ticks,
		"pickup_capacity": int(params["pickup_capacity"]),
		"machine_base_cost": base_cost,
		"machine_cost_growth": float(params["machine_cost_growth"]),
		"max_machines": int(params["max_machines"]),
		"machine_costs": machine_costs,
		"picker_cost": picker_cost,
		"picker_ticks": int(params["picker_ticks"]),
		"cashier_cost": cashier_cost,
		"cashier_ticks": int(params["cashier_ticks"]),
		"cafe_upgrade_costs": upgrade_costs,
		"cafe_upgrade_machines": upgrade_machines,
		"cafe_upgrade_slots": int(params["cafe_upgrade_slots"]),
		"cafe_upgrade_tray": int(params["cafe_upgrade_tray"]),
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
