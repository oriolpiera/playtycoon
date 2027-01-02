class_name LumberGenerator
extends RefCounted
## Pure, deterministic generator for Lumber Tycoon.
## No scene-tree access: unit-testable headless.
##
## Each level is the difficulty row with small per-seed jitter on the goal,
## saw time and prices. The candidate is accepted only when the greedy
## reference policy (LumberPolicy) wins inside the difficulty's par window
## and LumberValidator replays its solution to a win at par_ticks.

const CONFIG_PATH := "res://data/lumber/difficulty.json"
const Rules := preload("res://games/lumber/lumber_rules.gd")
const Policy := preload("res://games/lumber/lumber_policy.gd")
const Validator := preload("res://games/lumber/lumber_validator.gd")
const MAX_ATTEMPTS := 80

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid lumber difficulty table")
		_config = parsed
	return _config


## Merged common constants + difficulty row (all values as ints, except the
## `yard_upgrade_costs` Array[int] and `saw_cost_growth` float).
static func difficulty_params(difficulty: int) -> Dictionary:
	var cfg := load_config()
	var rows: Array = cfg["difficulties"]
	var idx: int = clampi(difficulty, 1, rows.size()) - 1
	var row: Dictionary = rows[idx]
	var upgrade_costs: Array = []
	for c in (row["yard_upgrade_costs"] as Array):
		upgrade_costs.append(int(c))
	return {
		"level": int(row["level"]),
		"tick_ms": int(cfg["tick_ms"]),
		"starting_money": int(cfg["starting_money"]),
		"starting_saws": int(cfg["starting_saws"]),
		"starting_logs": int(cfg["starting_logs"]),
		"starting_pond_logs": int(cfg["starting_pond_logs"]),
		"plank_value": int(cfg["plank_value"]),
		"pond_capacity": int(cfg["pond_capacity"]),
		"river_ticks": int(cfg["river_ticks"]),
		"log_capacity": int(cfg["log_capacity"]),
		"plank_capacity": int(cfg["plank_capacity"]),
		"dock_capacity": int(cfg["dock_capacity"]),
		"queue_capacity": int(cfg["queue_capacity"]),
		"carry_capacity": int(cfg["carry_capacity"]),
		"plank_carry": int(cfg["plank_carry"]),
		"gatherer_ticks": int(cfg["gatherer_ticks"]),
		"sawyer_ticks": int(cfg["sawyer_ticks"]),
		"forklift_ticks": int(cfg["forklift_ticks"]),
		"dispatcher_ticks": int(cfg["dispatcher_ticks"]),
		"saw_cost_growth": float(cfg["saw_cost_growth"]),
		"yard_upgrade_saws": int(cfg["yard_upgrade_saws"]),
		"yard_upgrade_planks": int(cfg["yard_upgrade_planks"]),
		"yard_upgrade_dock": int(cfg["yard_upgrade_dock"]),
		"yard_upgrade_carry": int(cfg["yard_upgrade_carry"]),
		"saw_ticks": int(row["saw_ticks"]),
		"max_saws": int(row["max_saws"]),
		"saw_base_cost": int(row["saw_base_cost"]),
		"gatherer_cost": int(row["gatherer_cost"]),
		"dispatcher_cost": int(row["dispatcher_cost"]),
		"yard_upgrade_costs": upgrade_costs,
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

	assert(false, "LumberGenerator: could not generate level for seed=%d difficulty=%d" % [seed, difficulty])
	return {}


static func _build(rng: RandomNumberGenerator, params: Dictionary, seed: int) -> Dictionary:
	var goal_coins: int = maxi(50, roundi(float(params["goal_coins"]) * rng.randf_range(0.90, 1.10) / 10.0) * 10)
	var saw_ticks: int = maxi(5, int(params["saw_ticks"]) + rng.randi_range(-2, 2))
	var base_cost: int = maxi(1, int(params["saw_base_cost"]) + rng.randi_range(-2, 2))
	var gatherer_cost_value: int = maxi(5, roundi(float(int(params["gatherer_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)
	var dispatcher_cost_value: int = maxi(5, roundi(float(int(params["dispatcher_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)

	var upgrade_costs: Array = (params["yard_upgrade_costs"] as Array).duplicate()
	var upgrade_saws := int(params["yard_upgrade_saws"])
	var total_saws := int(params["max_saws"]) + upgrade_costs.size() * upgrade_saws
	var saw_costs: Array = []
	for n in total_saws:
		saw_costs.append(Rules.saw_cost(base_cost, n))

	var candidate := {
		"version": 1,
		"game": Rules.GAME_ID,
		"seed": seed,
		"difficulty": int(params["level"]),
		"tick_ms": int(params["tick_ms"]),
		"starting_money": int(params["starting_money"]),
		"starting_saws": int(params["starting_saws"]),
		"starting_logs": int(params["starting_logs"]),
		"starting_pond_logs": int(params["starting_pond_logs"]),
		"plank_value": int(params["plank_value"]),
		"pond_capacity": int(params["pond_capacity"]),
		"river_ticks": int(params["river_ticks"]),
		"log_capacity": int(params["log_capacity"]),
		"plank_capacity": int(params["plank_capacity"]),
		"dock_capacity": int(params["dock_capacity"]),
		"queue_capacity": int(params["queue_capacity"]),
		"carry_capacity": int(params["carry_capacity"]),
		"plank_carry": int(params["plank_carry"]),
		"saw_ticks": saw_ticks,
		"max_saws": int(params["max_saws"]),
		"saw_base_cost": base_cost,
		"saw_cost_growth": float(params["saw_cost_growth"]),
		"saw_costs": saw_costs,
		"gatherer_cost": gatherer_cost_value,
		"gatherer_ticks": int(params["gatherer_ticks"]),
		"sawyer_ticks": int(params["sawyer_ticks"]),
		"forklift_ticks": int(params["forklift_ticks"]),
		"dispatcher_cost": dispatcher_cost_value,
		"dispatcher_ticks": int(params["dispatcher_ticks"]),
		"yard_upgrade_costs": upgrade_costs,
		"yard_upgrade_saws": upgrade_saws,
		"yard_upgrade_planks": int(params["yard_upgrade_planks"]),
		"yard_upgrade_dock": int(params["yard_upgrade_dock"]),
		"yard_upgrade_carry": int(params["yard_upgrade_carry"]),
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
