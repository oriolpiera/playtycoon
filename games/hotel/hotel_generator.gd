class_name HotelGenerator
extends RefCounted
## Pure, deterministic generator for Hotel Tycoon.
## No scene-tree access: unit-testable headless.
##
## Each level is the difficulty row with small per-seed jitter on the goal,
## cleaning interval and prices. The candidate is accepted only when the greedy
## reference policy (HotelPolicy) wins inside the difficulty's par window
## and HotelValidator replays its solution to a win at par_ticks.

const CONFIG_PATH := "res://data/hotel/difficulty.json"
const Rules := preload("res://games/hotel/hotel_rules.gd")
const Policy := preload("res://games/hotel/hotel_policy.gd")
const Validator := preload("res://games/hotel/hotel_validator.gd")
const MAX_ATTEMPTS := 80

static var _config: Dictionary = {}


static func load_config() -> Dictionary:
	if _config.is_empty():
		var f := FileAccess.open(CONFIG_PATH, FileAccess.READ)
		assert(f != null, "Missing %s" % CONFIG_PATH)
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		assert(parsed is Dictionary, "Invalid hotel difficulty table")
		_config = parsed
	return _config


## Merged common constants + difficulty row (all values as ints, except the
## `hotel_upgrade_costs` Array[int]).
static func difficulty_params(difficulty: int) -> Dictionary:
	var cfg := load_config()
	var rows: Array = cfg["difficulties"]
	var idx: int = clampi(difficulty, 1, rows.size()) - 1
	var row: Dictionary = rows[idx]
	var upgrade_costs: Array = []
	for c in (row["hotel_upgrade_costs"] as Array):
		upgrade_costs.append(int(c))
	return {
		"level": int(row["level"]),
		"tick_ms": int(cfg["tick_ms"]),
		"starting_money": int(cfg["starting_money"]),
		"starting_rooms": int(cfg["starting_rooms"]),
		"starting_supplies": int(cfg["starting_supplies"]),
		"room_rate": int(cfg["room_rate"]),
		"supplies_bag_size": int(cfg["supplies_bag_size"]),
		"supplies_bag_cost": int(cfg["supplies_bag_cost"]),
		"supplies_restock_at": int(cfg["supplies_restock_at"]),
		"key_capacity": int(cfg["key_capacity"]),
		"housekeeper_ticks": int(cfg["housekeeper_ticks"]),
		"receptionist_ticks": int(cfg["receptionist_ticks"]),
		"room_cost_growth": float(cfg["room_cost_growth"]),
		"hotel_upgrade_rooms": int(cfg["hotel_upgrade_rooms"]),
		"hotel_upgrade_slots": int(cfg["hotel_upgrade_slots"]),
		"hotel_upgrade_keys": int(cfg["hotel_upgrade_keys"]),
		"clean_ticks": int(row["clean_ticks"]),
		"ready_capacity": int(row["ready_capacity"]),
		"room_base_cost": int(row["room_base_cost"]),
		"max_rooms": int(row["max_rooms"]),
		"housekeeper_cost": int(row["housekeeper_cost"]),
		"receptionist_cost": int(row["receptionist_cost"]),
		"hotel_upgrade_costs": upgrade_costs,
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

	assert(false, "HotelGenerator: could not generate level for seed=%d difficulty=%d" % [seed, difficulty])
	return {}


static func _build(rng: RandomNumberGenerator, params: Dictionary, seed: int) -> Dictionary:
	var goal_coins: int = maxi(50, roundi(float(params["goal_coins"]) * rng.randf_range(0.90, 1.10) / 10.0) * 10)
	var clean_ticks: int = maxi(10, int(params["clean_ticks"]) + rng.randi_range(-2, 2))
	var base_cost: int = maxi(1, int(params["room_base_cost"]) + rng.randi_range(-2, 2))
	var housekeeper_cost: int = maxi(5, roundi(float(int(params["housekeeper_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)
	var receptionist_cost: int = maxi(5, roundi(float(int(params["receptionist_cost"]) + rng.randi_range(-5, 5)) / 5.0) * 5)

	var upgrade_costs: Array = (params["hotel_upgrade_costs"] as Array).duplicate()
	var upgrade_rooms := int(params["hotel_upgrade_rooms"])
	var total_rooms := int(params["max_rooms"]) + upgrade_costs.size() * upgrade_rooms
	var room_costs: Array = []
	for n in total_rooms:
		room_costs.append(Rules.room_cost(base_cost, n))

	var candidate := {
		"version": 1,
		"game": Rules.GAME_ID,
		"seed": seed,
		"difficulty": int(params["level"]),
		"tick_ms": int(params["tick_ms"]),
		"starting_money": int(params["starting_money"]),
		"starting_rooms": int(params["starting_rooms"]),
		"starting_supplies": int(params["starting_supplies"]),
		"room_rate": int(params["room_rate"]),
		"supplies_bag_size": int(params["supplies_bag_size"]),
		"supplies_bag_cost": int(params["supplies_bag_cost"]),
		"supplies_restock_at": int(params["supplies_restock_at"]),
		"key_capacity": int(params["key_capacity"]),
		"clean_ticks": clean_ticks,
		"ready_capacity": int(params["ready_capacity"]),
		"room_base_cost": base_cost,
		"room_cost_growth": float(params["room_cost_growth"]),
		"max_rooms": int(params["max_rooms"]),
		"room_costs": room_costs,
		"housekeeper_cost": housekeeper_cost,
		"housekeeper_ticks": int(params["housekeeper_ticks"]),
		"receptionist_cost": receptionist_cost,
		"receptionist_ticks": int(params["receptionist_ticks"]),
		"hotel_upgrade_costs": upgrade_costs,
		"hotel_upgrade_rooms": upgrade_rooms,
		"hotel_upgrade_slots": int(params["hotel_upgrade_slots"]),
		"hotel_upgrade_keys": int(params["hotel_upgrade_keys"]),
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
