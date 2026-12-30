class_name CarpentryGenerator
extends RefCounted
## Pure, deterministic generator for Carpentry Tycoon.
## No scene-tree access: unit-testable headless.
##
## Each level is the difficulty row with small per-seed jitter on the goal,
## crafting time and prices. The candidate is accepted only when the greedy
## reference policy (CarpentryPolicy) wins inside the difficulty's par window
## and CarpentryValidator replays its solution to a win at par_ticks.

const CONFIG_PATH := "res://data/carpentry/difficulty.json"
const Rules := preload("res://games/carpentry/carpentry_rules.gd")
const Policy := preload("res://games/carpentry/carpentry_policy.gd")
const Validator := preload("res://games/carpentry/carpentry_validator.gd")
const MAX_ATTEMPTS := 80

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid carpentry difficulty table")
		_config = parsed
	return _config


## Merged common constants + difficulty row (all values as ints, except the
## `workshop_upgrade_costs` Array[int] and `workbench_cost_growth` float).
static func difficulty_params(difficulty: int) -> Dictionary:
	var cfg := load_config()
	var rows: Array = cfg["difficulties"]
	var idx: int = clampi(difficulty, 1, rows.size()) - 1
	var row: Dictionary = rows[idx]
	var upgrade_costs: Array = []
	for c in (row["workshop_upgrade_costs"] as Array):
		upgrade_costs.append(int(c))
	return {
		"level": int(row["level"]),
		"tick_ms": int(cfg["tick_ms"]),
		"starting_money": int(cfg["starting_money"]),
		"starting_workbenches": int(cfg["starting_workbenches"]),
		"starting_logs": int(cfg["starting_logs"]),
		"furniture_value": int(cfg["furniture_value"]),
		"timber_plots": int(cfg["timber_plots"]),
		"regrow_ticks": int(cfg["regrow_ticks"]),
		"log_capacity": int(cfg["log_capacity"]),
		"plank_capacity": int(cfg["plank_capacity"]),
		"counter_capacity": int(cfg["counter_capacity"]),
		"queue_capacity": int(cfg["queue_capacity"]),
		"carry_capacity": int(cfg["carry_capacity"]),
		"furniture_carry": int(cfg["furniture_carry"]),
		"logger_ticks": int(cfg["logger_ticks"]),
		"sawyer_ticks": int(cfg["sawyer_ticks"]),
		"runner_ticks": int(cfg["runner_ticks"]),
		"cashier_ticks": int(cfg["cashier_ticks"]),
		"workbench_cost_growth": float(cfg["workbench_cost_growth"]),
		"workshop_upgrade_workbenches": int(cfg["workshop_upgrade_workbenches"]),
		"workshop_upgrade_planks": int(cfg["workshop_upgrade_planks"]),
		"workshop_upgrade_counter": int(cfg["workshop_upgrade_counter"]),
		"workshop_upgrade_carry": int(cfg["workshop_upgrade_carry"]),
		"craft_ticks": int(row["craft_ticks"]),
		"max_workbenches": int(row["max_workbenches"]),
		"workbench_base_cost": int(row["workbench_base_cost"]),
		"logger_cost": int(row["logger_cost"]),
		"cashier_cost": int(row["cashier_cost"]),
		"workshop_upgrade_costs": upgrade_costs,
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

	assert(false, "CarpentryGenerator: could not generate level for seed=%d difficulty=%d" % [seed, difficulty])
	return {}


static func _build(rng: RandomNumberGenerator, params: Dictionary, seed: int) -> Dictionary:
	var goal_coins: int = maxi(50, roundi(float(params["goal_coins"]) * rng.randf_range(0.90, 1.10) / 10.0) * 10)
	var craft_ticks: int = maxi(5, int(params["craft_ticks"]) + rng.randi_range(-2, 2))
	var base_cost: int = maxi(1, int(params["workbench_base_cost"]) + rng.randi_range(-2, 2))
	var logger_cost_value: int = maxi(5, roundi(float(int(params["logger_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)
	var cashier_cost_value: int = maxi(5, roundi(float(int(params["cashier_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)

	var upgrade_costs: Array = (params["workshop_upgrade_costs"] as Array).duplicate()
	var upgrade_benches := int(params["workshop_upgrade_workbenches"])
	var total_benches := int(params["max_workbenches"]) + upgrade_costs.size() * upgrade_benches
	var bench_costs: Array = []
	for n in total_benches:
		bench_costs.append(Rules.workbench_cost(base_cost, n))

	var candidate := {
		"version": 1,
		"game": Rules.GAME_ID,
		"seed": seed,
		"difficulty": int(params["level"]),
		"tick_ms": int(params["tick_ms"]),
		"starting_money": int(params["starting_money"]),
		"starting_workbenches": int(params["starting_workbenches"]),
		"starting_logs": int(params["starting_logs"]),
		"furniture_value": int(params["furniture_value"]),
		"timber_plots": int(params["timber_plots"]),
		"regrow_ticks": int(params["regrow_ticks"]),
		"log_capacity": int(params["log_capacity"]),
		"plank_capacity": int(params["plank_capacity"]),
		"counter_capacity": int(params["counter_capacity"]),
		"queue_capacity": int(params["queue_capacity"]),
		"carry_capacity": int(params["carry_capacity"]),
		"furniture_carry": int(params["furniture_carry"]),
		"craft_ticks": craft_ticks,
		"max_workbenches": int(params["max_workbenches"]),
		"workbench_base_cost": base_cost,
		"workbench_cost_growth": float(params["workbench_cost_growth"]),
		"workbench_costs": bench_costs,
		"logger_cost": logger_cost_value,
		"logger_ticks": int(params["logger_ticks"]),
		"sawyer_ticks": int(params["sawyer_ticks"]),
		"runner_ticks": int(params["runner_ticks"]),
		"cashier_cost": cashier_cost_value,
		"cashier_ticks": int(params["cashier_ticks"]),
		"workshop_upgrade_costs": upgrade_costs,
		"workshop_upgrade_workbenches": upgrade_benches,
		"workshop_upgrade_planks": int(params["workshop_upgrade_planks"]),
		"workshop_upgrade_counter": int(params["workshop_upgrade_counter"]),
		"workshop_upgrade_carry": int(params["workshop_upgrade_carry"]),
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
