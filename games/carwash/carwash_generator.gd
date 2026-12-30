class_name CarwashGenerator
extends RefCounted
## Pure, deterministic generator for Car Wash Tycoon.
## No scene-tree access: unit-testable headless.
##
## Each level is the difficulty row with small per-seed jitter on the goal,
## stage duration, bay base cost and helper prices. The candidate is accepted
## only when the greedy reference policy (CarwashPolicy) wins inside the
## difficulty's par window and CarwashValidator replays its solution to a win at
## par_ticks.

const CONFIG_PATH := "res://data/carwash/difficulty.json"
const Rules := preload("res://games/carwash/carwash_rules.gd")
const Policy := preload("res://games/carwash/carwash_policy.gd")
const Validator := preload("res://games/carwash/carwash_validator.gd")
const MAX_ATTEMPTS := 80

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid carwash difficulty table")
		_config = parsed
	return _config


## Merged common constants + difficulty row (all values as ints, except the
## `equipment_upgrade_costs` Array[int]).
static func difficulty_params(difficulty: int) -> Dictionary:
	var cfg := load_config()
	var rows: Array = cfg["difficulties"]
	var idx: int = clampi(difficulty, 1, rows.size()) - 1
	var row: Dictionary = rows[idx]
	var upgrade_costs: Array = []
	for c in (row["equipment_upgrade_costs"] as Array):
		upgrade_costs.append(int(c))
	return {
		"level": int(row["level"]),
		"tick_ms": int(cfg["tick_ms"]),
		"starting_money": int(cfg["starting_money"]),
		"starting_bays": int(cfg["starting_bays"]),
		"queue_capacity": int(cfg["queue_capacity"]),
		"car_value": int(cfg["car_value"]),
		"cashier_bonus": int(cfg["cashier_bonus"]),
		"detailer_ticks": int(cfg["detailer_ticks"]),
		"first_arrival_ticks": int(cfg["first_arrival_ticks"]),
		"equipment_upgrade_ticks": int(cfg["equipment_upgrade_ticks"]),
		"equipment_upgrade_queue": int(cfg["equipment_upgrade_queue"]),
		"bay_cost_growth": float(cfg["bay_cost_growth"]),
		"stage_ticks": int(row["stage_ticks"]),
		"arrival_ticks": int(row["arrival_ticks"]),
		"bay_base_cost": int(row["bay_base_cost"]),
		"max_bays": int(row["max_bays"]),
		"detailer_cost": int(row["detailer_cost"]),
		"attendant_cost": int(row["attendant_cost"]),
		"cashier_cost": int(row["cashier_cost"]),
		"equipment_upgrade_costs": upgrade_costs,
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

	assert(false, "CarwashGenerator: could not generate level for seed=%d difficulty=%d" % [seed, difficulty])
	return {}


static func _build(rng: RandomNumberGenerator, params: Dictionary, seed: int) -> Dictionary:
	var goal_coins: int = maxi(50, roundi(float(params["goal_coins"]) * rng.randf_range(0.90, 1.10) / 10.0) * 10)
	var stage_ticks: int = maxi(1, int(params["stage_ticks"]) + rng.randi_range(-1, 1))
	var base_cost: int = maxi(1, int(params["bay_base_cost"]) + rng.randi_range(-2, 2))
	var detailer_cost: int = maxi(5, roundi(float(int(params["detailer_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)
	var attendant_cost: int = maxi(5, roundi(float(int(params["attendant_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)
	var cashier_cost: int = maxi(5, roundi(float(int(params["cashier_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)

	var upgrade_costs: Array = (params["equipment_upgrade_costs"] as Array).duplicate()
	var total_bays := int(params["max_bays"])
	var bay_costs: Array = []
	for n in total_bays:
		bay_costs.append(Rules.bay_cost(base_cost, n))

	var candidate := {
		"version": 1,
		"game": Rules.GAME_ID,
		"seed": seed,
		"difficulty": int(params["level"]),
		"tick_ms": int(params["tick_ms"]),
		"starting_money": int(params["starting_money"]),
		"starting_bays": int(params["starting_bays"]),
		"queue_capacity": int(params["queue_capacity"]),
		"car_value": int(params["car_value"]),
		"cashier_bonus": int(params["cashier_bonus"]),
		"detailer_ticks": int(params["detailer_ticks"]),
		"first_arrival_ticks": int(params["first_arrival_ticks"]),
		"equipment_upgrade_ticks": int(params["equipment_upgrade_ticks"]),
		"equipment_upgrade_queue": int(params["equipment_upgrade_queue"]),
		"bay_cost_growth": float(params["bay_cost_growth"]),
		"stage_ticks": stage_ticks,
		"arrival_ticks": int(params["arrival_ticks"]),
		"bay_base_cost": base_cost,
		"max_bays": total_bays,
		"bay_costs": bay_costs,
		"detailer_cost": detailer_cost,
		"attendant_cost": attendant_cost,
		"cashier_cost": cashier_cost,
		"equipment_upgrade_costs": upgrade_costs,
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
