class_name LaundryGenerator
extends RefCounted
## Pure, deterministic generator for Laundry Tycoon.
## No scene-tree access: unit-testable headless.
##
## Each level is the difficulty row with small per-seed jitter on the goal,
## washing/drying timers and prices. The candidate is accepted only when the
## greedy reference policy (LaundryPolicy) wins inside the difficulty's par
## window and LaundryValidator replays its solution to a win at par_ticks.

const CONFIG_PATH := "res://data/laundry/difficulty.json"
const Rules := preload("res://games/laundry/laundry_rules.gd")
const Policy := preload("res://games/laundry/laundry_policy.gd")
const Validator := preload("res://games/laundry/laundry_validator.gd")
const MAX_ATTEMPTS := 80

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid laundry difficulty table")
		_config = parsed
	return _config


## Merged common constants + difficulty row (all values as ints, except the
## cost arrays and `cost_growth`).
static func difficulty_params(difficulty: int) -> Dictionary:
	var cfg := load_config()
	var rows: Array = cfg["difficulties"]
	var idx: int = clampi(difficulty, 1, rows.size()) - 1
	var row: Dictionary = rows[idx]
	var upgrade_costs: Array = []
	for c in (row["laundry_upgrade_costs"] as Array):
		upgrade_costs.append(int(c))
	return {
		"level": int(row["level"]),
		"tick_ms": int(cfg["tick_ms"]),
		"starting_money": int(cfg["starting_money"]),
		"starting_washers": int(cfg["starting_washers"]),
		"starting_dryers": int(cfg["starting_dryers"]),
		"starting_soap": int(cfg["starting_soap"]),
		"laundry_value": int(cfg["laundry_value"]),
		"soap_bag_size": int(cfg["soap_bag_size"]),
		"soap_bag_cost": int(cfg["soap_bag_cost"]),
		"soap_restock_at": int(cfg["soap_restock_at"]),
		"carry_capacity": int(cfg["carry_capacity"]),
		"picker_ticks": int(cfg["picker_ticks"]),
		"runner_ticks": int(cfg["runner_ticks"]),
		"folder_ticks": int(cfg["folder_ticks"]),
		"cashier_ticks": int(cfg["cashier_ticks"]),
		"cost_growth": float(cfg["cost_growth"]),
		"laundry_upgrade_washers": int(cfg["laundry_upgrade_washers"]),
		"laundry_upgrade_dryers": int(cfg["laundry_upgrade_dryers"]),
		"laundry_upgrade_slots": int(cfg["laundry_upgrade_slots"]),
		"laundry_upgrade_carry": int(cfg["laundry_upgrade_carry"]),
		"wash_ticks": int(row["wash_ticks"]),
		"dry_ticks": int(row["dry_ticks"]),
		"display_capacity": int(row["display_capacity"]),
		"washer_base_cost": int(row["washer_base_cost"]),
		"max_washers": int(row["max_washers"]),
		"picker_cost": int(row["picker_cost"]),
		"cashier_cost": int(row["cashier_cost"]),
		"laundry_upgrade_costs": upgrade_costs,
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

	assert(false, "LaundryGenerator: could not generate level for seed=%d difficulty=%d" % [seed, difficulty])
	return {}


static func _build(rng: RandomNumberGenerator, params: Dictionary, seed: int) -> Dictionary:
	var goal_coins: int = maxi(50, roundi(float(params["goal_coins"]) * rng.randf_range(0.90, 1.10) / 10.0) * 10)
	var wash_ticks: int = maxi(8, int(params["wash_ticks"]) + rng.randi_range(-2, 2))
	var dry_ticks: int = maxi(8, int(params["dry_ticks"]) + rng.randi_range(-2, 2))
	var washer_base: int = maxi(1, int(params["washer_base_cost"]) + rng.randi_range(-2, 2))
	var picker_cost: int = maxi(5, roundi(float(int(params["picker_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)
	var cashier_cost: int = maxi(5, roundi(float(int(params["cashier_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)

	var upgrade_costs: Array = (params["laundry_upgrade_costs"] as Array).duplicate()
	var upgrade_washers := int(params["laundry_upgrade_washers"])
	var total_washers := int(params["max_washers"]) + upgrade_costs.size() * upgrade_washers
	var washer_costs: Array = []
	for n in total_washers:
		washer_costs.append(Rules.washer_cost(washer_base, n))

	var candidate := {
		"version": 1,
		"game": Rules.GAME_ID,
		"seed": seed,
		"difficulty": int(params["level"]),
		"tick_ms": int(params["tick_ms"]),
		"starting_money": int(params["starting_money"]),
		"starting_washers": int(params["starting_washers"]),
		"starting_dryers": int(params["starting_dryers"]),
		"starting_soap": int(params["starting_soap"]),
		"laundry_value": int(params["laundry_value"]),
		"soap_bag_size": int(params["soap_bag_size"]),
		"soap_bag_cost": int(params["soap_bag_cost"]),
		"soap_restock_at": int(params["soap_restock_at"]),
		"carry_capacity": int(params["carry_capacity"]),
		"wash_ticks": wash_ticks,
		"dry_ticks": dry_ticks,
		"display_capacity": int(params["display_capacity"]),
		"washer_base_cost": washer_base,
		"cost_growth": float(params["cost_growth"]),
		"max_washers": int(params["max_washers"]),
		"washer_costs": washer_costs,
		"picker_cost": picker_cost,
		"picker_ticks": int(params["picker_ticks"]),
		"runner_ticks": int(params["runner_ticks"]),
		"folder_ticks": int(params["folder_ticks"]),
		"cashier_cost": cashier_cost,
		"cashier_ticks": int(params["cashier_ticks"]),
		"laundry_upgrade_costs": upgrade_costs,
		"laundry_upgrade_washers": upgrade_washers,
		"laundry_upgrade_dryers": int(params["laundry_upgrade_dryers"]),
		"laundry_upgrade_slots": int(params["laundry_upgrade_slots"]),
		"laundry_upgrade_carry": int(params["laundry_upgrade_carry"]),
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
