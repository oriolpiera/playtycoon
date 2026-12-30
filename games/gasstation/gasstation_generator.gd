class_name GasstationGenerator
extends RefCounted
## Pure, deterministic generator for Gas Station Tycoon.
## No scene-tree access: unit-testable headless.
##
## Each level is the difficulty row with small per-seed jitter on the goal,
## tank service duration, pump base cost and helper prices. The candidate is
## accepted only when the greedy reference policy (GasstationPolicy) wins inside
## the difficulty's par window and GasstationValidator replays its solution to a
## win at par_ticks.

const CONFIG_PATH := "res://data/gasstation/difficulty.json"
const Rules := preload("res://games/gasstation/gasstation_rules.gd")
const Policy := preload("res://games/gasstation/gasstation_policy.gd")
const Validator := preload("res://games/gasstation/gasstation_validator.gd")
const MAX_ATTEMPTS := 80

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid gasstation difficulty table")
		_config = parsed
	return _config


## Merged common constants + difficulty row (all values as ints, except the
## `canopy_upgrade_costs` Array[int]).
static func difficulty_params(difficulty: int) -> Dictionary:
	var cfg := load_config()
	var rows: Array = cfg["difficulties"]
	var idx: int = clampi(difficulty, 1, rows.size()) - 1
	var row: Dictionary = rows[idx]
	var upgrade_costs: Array = []
	for c in (row["canopy_upgrade_costs"] as Array):
		upgrade_costs.append(int(c))
	return {
		"level": int(row["level"]),
		"tick_ms": int(cfg["tick_ms"]),
		"starting_money": int(cfg["starting_money"]),
		"starting_pumps": int(cfg["starting_pumps"]),
		"starting_fuel": int(cfg["starting_fuel"]),
		"fuel_value": int(cfg["fuel_value"]),
		"cashier_bonus": int(cfg["cashier_bonus"]),
		"fuel_batch_size": int(cfg["fuel_batch_size"]),
		"fuel_batch_cost": int(cfg["fuel_batch_cost"]),
		"fuel_restock_at": int(cfg["fuel_restock_at"]),
		"queue_capacity": int(cfg["queue_capacity"]),
		"first_arrival_ticks": int(cfg["first_arrival_ticks"]),
		"attendant_ticks": int(cfg["attendant_ticks"]),
		"cashier_ticks": int(cfg["cashier_ticks"]),
		"tank_capacity": int(cfg["tank_capacity"]),
		"canopy_upgrade_pumps": int(cfg["canopy_upgrade_pumps"]),
		"canopy_upgrade_queue": int(cfg["canopy_upgrade_queue"]),
		"canopy_upgrade_tank": int(cfg["canopy_upgrade_tank"]),
		"pump_cost_growth": float(cfg["pump_cost_growth"]),
		"service_ticks": int(row["service_ticks"]),
		"arrival_ticks": int(row["arrival_ticks"]),
		"pump_base_cost": int(row["pump_base_cost"]),
		"max_pumps": int(row["max_pumps"]),
		"attendant_cost": int(row["attendant_cost"]),
		"supplier_cost": int(row["supplier_cost"]),
		"cashier_cost": int(row["cashier_cost"]),
		"canopy_upgrade_costs": upgrade_costs,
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

	assert(false, "GasstationGenerator: could not generate level for seed=%d difficulty=%d" % [seed, difficulty])
	return {}


static func _build(rng: RandomNumberGenerator, params: Dictionary, seed: int) -> Dictionary:
	var goal_coins: int = maxi(50, roundi(float(params["goal_coins"]) * rng.randf_range(0.90, 1.10) / 10.0) * 10)
	var service_ticks: int = maxi(1, int(params["service_ticks"]) + rng.randi_range(-1, 1))
	var base_cost: int = maxi(1, int(params["pump_base_cost"]) + rng.randi_range(-2, 2))
	var attendant_cost: int = maxi(5, roundi(float(int(params["attendant_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)
	var supplier_cost: int = maxi(5, roundi(float(int(params["supplier_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)
	var cashier_cost: int = maxi(5, roundi(float(int(params["cashier_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)

	var upgrade_costs: Array = (params["canopy_upgrade_costs"] as Array).duplicate()
	var upgrade_pumps := int(params["canopy_upgrade_pumps"])
	var total_pumps := int(params["max_pumps"]) + upgrade_costs.size() * upgrade_pumps
	var pump_costs: Array = []
	for n in total_pumps:
		pump_costs.append(Rules.pump_cost(base_cost, n))

	var candidate := {
		"version": 1,
		"game": Rules.GAME_ID,
		"seed": seed,
		"difficulty": int(params["level"]),
		"tick_ms": int(params["tick_ms"]),
		"starting_money": int(params["starting_money"]),
		"starting_pumps": int(params["starting_pumps"]),
		"starting_fuel": int(params["starting_fuel"]),
		"fuel_value": int(params["fuel_value"]),
		"cashier_bonus": int(params["cashier_bonus"]),
		"fuel_batch_size": int(params["fuel_batch_size"]),
		"fuel_batch_cost": int(params["fuel_batch_cost"]),
		"fuel_restock_at": int(params["fuel_restock_at"]),
		"queue_capacity": int(params["queue_capacity"]),
		"first_arrival_ticks": int(params["first_arrival_ticks"]),
		"attendant_ticks": int(params["attendant_ticks"]),
		"cashier_ticks": int(params["cashier_ticks"]),
		"tank_capacity": int(params["tank_capacity"]),
		"canopy_upgrade_pumps": upgrade_pumps,
		"canopy_upgrade_queue": int(params["canopy_upgrade_queue"]),
		"canopy_upgrade_tank": int(params["canopy_upgrade_tank"]),
		"pump_cost_growth": float(params["pump_cost_growth"]),
		"service_ticks": service_ticks,
		"arrival_ticks": int(params["arrival_ticks"]),
		"pump_base_cost": base_cost,
		"max_pumps": int(params["max_pumps"]),
		"pump_costs": pump_costs,
		"attendant_cost": attendant_cost,
		"supplier_cost": supplier_cost,
		"cashier_cost": cashier_cost,
		"canopy_upgrade_costs": upgrade_costs,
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
