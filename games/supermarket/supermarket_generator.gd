class_name SupermarketGenerator
extends RefCounted
## Pure, deterministic generator for Supermarket Tycoon.
## No scene-tree access: unit-testable headless.
##
## Each level is the difficulty row with small per-seed jitter on the goal,
## shopping interval and prices. The candidate is accepted only when the greedy
## reference policy (SupermarketPolicy) wins inside the difficulty's par window
## and SupermarketValidator replays its solution to a win at par_ticks.

const CONFIG_PATH := "res://data/supermarket/difficulty.json"
const Rules := preload("res://games/supermarket/supermarket_rules.gd")
const Policy := preload("res://games/supermarket/supermarket_policy.gd")
const Validator := preload("res://games/supermarket/supermarket_validator.gd")
const MAX_ATTEMPTS := 80

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid supermarket difficulty table")
		_config = parsed
	return _config


## Merged common constants + difficulty row (all values as ints, except the
## `market_upgrade_costs` Array[int]).
static func difficulty_params(difficulty: int) -> Dictionary:
	var cfg := load_config()
	var rows: Array = cfg["difficulties"]
	var idx: int = clampi(difficulty, 1, rows.size()) - 1
	var row: Dictionary = rows[idx]
	var upgrade_costs: Array = []
	for c in (row["market_upgrade_costs"] as Array):
		upgrade_costs.append(int(c))
	return {
		"level": int(row["level"]),
		"tick_ms": int(cfg["tick_ms"]),
		"starting_money": int(cfg["starting_money"]),
		"starting_shelves": int(cfg["starting_shelves"]),
		"starting_boxes": int(cfg["starting_boxes"]),
		"item_value": int(cfg["item_value"]),
		"box_batch_size": int(cfg["box_batch_size"]),
		"box_batch_cost": int(cfg["box_batch_cost"]),
		"boxes_restock_at": int(cfg["boxes_restock_at"]),
		"stocker_ticks": int(cfg["stocker_ticks"]),
		"cashier_ticks": int(cfg["cashier_ticks"]),
		"shelf_cost_growth": float(cfg["shelf_cost_growth"]),
		"market_upgrade_shelves": int(cfg["market_upgrade_shelves"]),
		"market_upgrade_capacity": int(cfg["market_upgrade_capacity"]),
		"market_upgrade_queue": int(cfg["market_upgrade_queue"]),
		"market_upgrade_carry": int(cfg["market_upgrade_carry"]),
		"shop_ticks": int(row["shop_ticks"]),
		"shelf_capacity": int(row["shelf_capacity"]),
		"queue_capacity": int(row["queue_capacity"]),
		"shelf_base_cost": int(row["shelf_base_cost"]),
		"max_shelves": int(row["max_shelves"]),
		"stocker_cost": int(row["stocker_cost"]),
		"cashier_cost": int(row["cashier_cost"]),
		"market_upgrade_costs": upgrade_costs,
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

	assert(false, "SupermarketGenerator: could not generate level for seed=%d difficulty=%d" % [seed, difficulty])
	return {}


static func _build(rng: RandomNumberGenerator, params: Dictionary, seed: int) -> Dictionary:
	var goal_coins: int = maxi(50, roundi(float(params["goal_coins"]) * rng.randf_range(0.90, 1.10) / 10.0) * 10)
	var shop_ticks: int = maxi(10, int(params["shop_ticks"]) + rng.randi_range(-2, 2))
	var base_cost: int = maxi(1, int(params["shelf_base_cost"]) + rng.randi_range(-2, 2))
	var stocker_cost: int = maxi(5, roundi(float(int(params["stocker_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)
	var cashier_cost: int = maxi(5, roundi(float(int(params["cashier_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)

	var upgrade_costs: Array = (params["market_upgrade_costs"] as Array).duplicate()
	var upgrade_shelves := int(params["market_upgrade_shelves"])
	var total_shelves := int(params["max_shelves"]) + upgrade_costs.size() * upgrade_shelves
	var shelf_costs: Array = []
	for n in total_shelves:
		shelf_costs.append(Rules.shelf_cost(base_cost, n))

	var candidate := {
		"version": 1,
		"game": Rules.GAME_ID,
		"seed": seed,
		"difficulty": int(params["level"]),
		"tick_ms": int(params["tick_ms"]),
		"starting_money": int(params["starting_money"]),
		"starting_shelves": int(params["starting_shelves"]),
		"starting_boxes": int(params["starting_boxes"]),
		"item_value": int(params["item_value"]),
		"box_batch_size": int(params["box_batch_size"]),
		"box_batch_cost": int(params["box_batch_cost"]),
		"boxes_restock_at": int(params["boxes_restock_at"]),
		"shop_ticks": shop_ticks,
		"shelf_capacity": int(params["shelf_capacity"]),
		"queue_capacity": int(params["queue_capacity"]),
		"shelf_base_cost": base_cost,
		"shelf_cost_growth": float(params["shelf_cost_growth"]),
		"max_shelves": int(params["max_shelves"]),
		"shelf_costs": shelf_costs,
		"stocker_cost": stocker_cost,
		"stocker_ticks": int(params["stocker_ticks"]),
		"cashier_cost": cashier_cost,
		"cashier_ticks": int(params["cashier_ticks"]),
		"market_upgrade_costs": upgrade_costs,
		"market_upgrade_shelves": upgrade_shelves,
		"market_upgrade_capacity": int(params["market_upgrade_capacity"]),
		"market_upgrade_queue": int(params["market_upgrade_queue"]),
		"market_upgrade_carry": int(params["market_upgrade_carry"]),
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
