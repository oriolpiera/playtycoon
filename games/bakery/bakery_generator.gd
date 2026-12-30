class_name BakeryGenerator
extends RefCounted
## Pure, deterministic generator for Bakery Tycoon.
## No scene-tree access: unit-testable headless.
##
## Each level is the difficulty row with small per-seed jitter on the goal,
## proofing/baking timers and prices. The candidate is accepted only when the
## greedy reference policy (BakeryPolicy) wins inside the difficulty's par
## window and BakeryValidator replays its solution to a win at par_ticks.

const CONFIG_PATH := "res://data/bakery/difficulty.json"
const Rules := preload("res://games/bakery/bakery_rules.gd")
const Policy := preload("res://games/bakery/bakery_policy.gd")
const Validator := preload("res://games/bakery/bakery_validator.gd")
const MAX_ATTEMPTS := 80

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid bakery difficulty table")
		_config = parsed
	return _config


## Merged common constants + difficulty row (all values as ints, except the
## upgrade-cost arrays and `cost_growth`).
static func difficulty_params(difficulty: int) -> Dictionary:
	var cfg := load_config()
	var rows: Array = cfg["difficulties"]
	var idx: int = clampi(difficulty, 1, rows.size()) - 1
	var row: Dictionary = rows[idx]
	var upgrade_costs: Array = []
	for c in (row["bakery_upgrade_costs"] as Array):
		upgrade_costs.append(int(c))
	return {
		"level": int(row["level"]),
		"tick_ms": int(cfg["tick_ms"]),
		"starting_money": int(cfg["starting_money"]),
		"starting_ovens": int(cfg["starting_ovens"]),
		"starting_proof": int(cfg["starting_proof"]),
		"starting_dough": int(cfg["starting_dough"]),
		"bread_value": int(cfg["bread_value"]),
		"dough_bag_size": int(cfg["dough_bag_size"]),
		"dough_bag_cost": int(cfg["dough_bag_cost"]),
		"dough_restock_at": int(cfg["dough_restock_at"]),
		"carry_capacity": int(cfg["carry_capacity"]),
		"baker_ticks": int(cfg["baker_ticks"]),
		"packer_ticks": int(cfg["packer_ticks"]),
		"cashier_ticks": int(cfg["cashier_ticks"]),
		"cost_growth": float(cfg["cost_growth"]),
		"bakery_upgrade_ovens": int(cfg["bakery_upgrade_ovens"]),
		"bakery_upgrade_proof": int(cfg["bakery_upgrade_proof"]),
		"bakery_upgrade_slots": int(cfg["bakery_upgrade_slots"]),
		"bakery_upgrade_carry": int(cfg["bakery_upgrade_carry"]),
		"proof_ticks": int(row["proof_ticks"]),
		"bake_ticks": int(row["bake_ticks"]),
		"display_capacity": int(row["display_capacity"]),
		"oven_base_cost": int(row["oven_base_cost"]),
		"proof_base_cost": int(row["proof_base_cost"]),
		"max_ovens": int(row["max_ovens"]),
		"max_proof": int(row["max_proof"]),
		"baker_cost": int(row["baker_cost"]),
		"cashier_cost": int(row["cashier_cost"]),
		"bakery_upgrade_costs": upgrade_costs,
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

	assert(false, "BakeryGenerator: could not generate level for seed=%d difficulty=%d" % [seed, difficulty])
	return {}


static func _build(rng: RandomNumberGenerator, params: Dictionary, seed: int) -> Dictionary:
	var goal_coins: int = maxi(50, roundi(float(params["goal_coins"]) * rng.randf_range(0.90, 1.10) / 10.0) * 10)
	var proof_ticks: int = maxi(8, int(params["proof_ticks"]) + rng.randi_range(-2, 2))
	var bake_ticks: int = maxi(8, int(params["bake_ticks"]) + rng.randi_range(-2, 2))
	var oven_base: int = maxi(1, int(params["oven_base_cost"]) + rng.randi_range(-2, 2))
	var proof_base: int = maxi(1, int(params["proof_base_cost"]) + rng.randi_range(-2, 2))
	var baker_cost: int = maxi(5, roundi(float(int(params["baker_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)
	var cashier_cost: int = maxi(5, roundi(float(int(params["cashier_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)

	var upgrade_costs: Array = (params["bakery_upgrade_costs"] as Array).duplicate()
	var upgrade_ovens := int(params["bakery_upgrade_ovens"])
	var upgrade_proof := int(params["bakery_upgrade_proof"])
	var total_ovens := int(params["max_ovens"]) + upgrade_costs.size() * upgrade_ovens
	var oven_costs: Array = []
	for n in total_ovens:
		oven_costs.append(Rules.oven_cost(oven_base, n))
	var total_proof := int(params["max_proof"]) + upgrade_costs.size() * upgrade_proof
	var proof_costs: Array = []
	for n in total_proof:
		proof_costs.append(Rules.proof_cost(proof_base, n))

	var candidate := {
		"version": 1,
		"game": Rules.GAME_ID,
		"seed": seed,
		"difficulty": int(params["level"]),
		"tick_ms": int(params["tick_ms"]),
		"starting_money": int(params["starting_money"]),
		"starting_ovens": int(params["starting_ovens"]),
		"starting_proof": int(params["starting_proof"]),
		"starting_dough": int(params["starting_dough"]),
		"bread_value": int(params["bread_value"]),
		"dough_bag_size": int(params["dough_bag_size"]),
		"dough_bag_cost": int(params["dough_bag_cost"]),
		"dough_restock_at": int(params["dough_restock_at"]),
		"carry_capacity": int(params["carry_capacity"]),
		"proof_ticks": proof_ticks,
		"bake_ticks": bake_ticks,
		"display_capacity": int(params["display_capacity"]),
		"oven_base_cost": oven_base,
		"proof_base_cost": proof_base,
		"cost_growth": float(params["cost_growth"]),
		"max_ovens": int(params["max_ovens"]),
		"max_proof": int(params["max_proof"]),
		"oven_costs": oven_costs,
		"proof_costs": proof_costs,
		"baker_cost": baker_cost,
		"baker_ticks": int(params["baker_ticks"]),
		"packer_ticks": int(params["packer_ticks"]),
		"cashier_cost": cashier_cost,
		"cashier_ticks": int(params["cashier_ticks"]),
		"bakery_upgrade_costs": upgrade_costs,
		"bakery_upgrade_ovens": upgrade_ovens,
		"bakery_upgrade_proof": upgrade_proof,
		"bakery_upgrade_slots": int(params["bakery_upgrade_slots"]),
		"bakery_upgrade_carry": int(params["bakery_upgrade_carry"]),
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
