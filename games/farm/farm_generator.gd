class_name FarmGenerator
extends RefCounted
## Pure, deterministic generator for Farm Tycoon.
## No scene-tree access: unit-testable headless.
##
## Each level is the difficulty row with small per-seed jitter on the goal,
## laying interval and prices. The candidate is accepted only when the greedy
## reference policy (FarmPolicy) wins inside the difficulty's par window and
## FarmValidator replays its solution to a win at par_ticks.

const CONFIG_PATH := "res://data/farm/difficulty.json"
const Rules := preload("res://games/farm/farm_rules.gd")
const Policy := preload("res://games/farm/farm_policy.gd")
const Validator := preload("res://games/farm/farm_validator.gd")
const MAX_ATTEMPTS := 80

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid farm difficulty table")
		_config = parsed
	return _config


## Merged common constants + difficulty row (all values as ints, except the
## `coop_upgrade_costs` Array[int]).
static func difficulty_params(difficulty: int) -> Dictionary:
	var cfg := load_config()
	var rows: Array = cfg["difficulties"]
	var idx: int = clampi(difficulty, 1, rows.size()) - 1
	var row: Dictionary = rows[idx]
	var upgrade_costs: Array = []
	for c in (row["coop_upgrade_costs"] as Array):
		upgrade_costs.append(int(c))
	return {
		"level": int(row["level"]),
		"tick_ms": int(cfg["tick_ms"]),
		"starting_money": int(cfg["starting_money"]),
		"starting_chickens": int(cfg["starting_chickens"]),
		"starting_feed": int(cfg["starting_feed"]),
		"egg_value": int(cfg["egg_value"]),
		"feed_bag_size": int(cfg["feed_bag_size"]),
		"feed_bag_cost": int(cfg["feed_bag_cost"]),
		"feed_restock_at": int(cfg["feed_restock_at"]),
		"tray_capacity": int(cfg["tray_capacity"]),
		"farmer_ticks": int(cfg["farmer_ticks"]),
		"seller_ticks": int(cfg["seller_ticks"]),
		"chicken_cost_growth": float(cfg["chicken_cost_growth"]),
		"coop_upgrade_chickens": int(cfg["coop_upgrade_chickens"]),
		"coop_upgrade_slots": int(cfg["coop_upgrade_slots"]),
		"coop_upgrade_tray": int(cfg["coop_upgrade_tray"]),
		"lay_ticks": int(row["lay_ticks"]),
		"coop_capacity": int(row["coop_capacity"]),
		"chicken_base_cost": int(row["chicken_base_cost"]),
		"max_chickens": int(row["max_chickens"]),
		"farmer_cost": int(row["farmer_cost"]),
		"seller_cost": int(row["seller_cost"]),
		"coop_upgrade_costs": upgrade_costs,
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

	assert(false, "FarmGenerator: could not generate level for seed=%d difficulty=%d" % [seed, difficulty])
	return {}


static func _build(rng: RandomNumberGenerator, params: Dictionary, seed: int) -> Dictionary:
	var goal_coins: int = maxi(50, roundi(float(params["goal_coins"]) * rng.randf_range(0.90, 1.10) / 10.0) * 10)
	var lay_ticks: int = maxi(10, int(params["lay_ticks"]) + rng.randi_range(-2, 2))
	var base_cost: int = maxi(1, int(params["chicken_base_cost"]) + rng.randi_range(-2, 2))
	var farmer_cost: int = maxi(5, roundi(float(int(params["farmer_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)
	var seller_cost: int = maxi(5, roundi(float(int(params["seller_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)

	var upgrade_costs: Array = (params["coop_upgrade_costs"] as Array).duplicate()
	var upgrade_chickens := int(params["coop_upgrade_chickens"])
	var total_chickens := int(params["max_chickens"]) + upgrade_costs.size() * upgrade_chickens
	var chicken_costs: Array = []
	for n in total_chickens:
		chicken_costs.append(Rules.chicken_cost(base_cost, n))

	var candidate := {
		"version": 1,
		"game": Rules.GAME_ID,
		"seed": seed,
		"difficulty": int(params["level"]),
		"tick_ms": int(params["tick_ms"]),
		"starting_money": int(params["starting_money"]),
		"starting_chickens": int(params["starting_chickens"]),
		"starting_feed": int(params["starting_feed"]),
		"egg_value": int(params["egg_value"]),
		"feed_bag_size": int(params["feed_bag_size"]),
		"feed_bag_cost": int(params["feed_bag_cost"]),
		"feed_restock_at": int(params["feed_restock_at"]),
		"tray_capacity": int(params["tray_capacity"]),
		"lay_ticks": lay_ticks,
		"coop_capacity": int(params["coop_capacity"]),
		"chicken_base_cost": base_cost,
		"chicken_cost_growth": float(params["chicken_cost_growth"]),
		"max_chickens": int(params["max_chickens"]),
		"chicken_costs": chicken_costs,
		"farmer_cost": farmer_cost,
		"farmer_ticks": int(params["farmer_ticks"]),
		"seller_cost": seller_cost,
		"seller_ticks": int(params["seller_ticks"]),
		"coop_upgrade_costs": upgrade_costs,
		"coop_upgrade_chickens": upgrade_chickens,
		"coop_upgrade_slots": int(params["coop_upgrade_slots"]),
		"coop_upgrade_tray": int(params["coop_upgrade_tray"]),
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
