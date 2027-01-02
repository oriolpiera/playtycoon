class_name LumberRules
extends RefCounted
## Pure rules for Lumber Tycoon.
## A deterministic 100 ms tick simulation of a river-fed furniture mill:
## logs float into the river pond, the player gathers them into the sawmill
## intake, circular saws cut each log into a plank on a timer, planks stack in
## the yard, two workshops craft chairs (1 plank) and tables (2 planks), and
## two distribution channels sell them: people buy chairs at the shop counter
## and trucks buy tables at the loading dock. Machine purchases automate each
## stage (conveyor, feeder, craftbot, loader, server). Winning means reaching
## `goal_coins` in cumulative gross revenue (`earned`).
##
## `state` is a plain Dictionary mutated in place by `apply_action`/`step`.

const GAME_ID := "lumber"
const ACTIONS := [
	"gather", "cut", "craft_chair", "craft_table", "serve_shop", "serve_dock",
	"buy_saw", "upgrade_yard", "buy_conveyor", "buy_feeder", "buy_craftbot",
	"buy_loader", "buy_server", "buy_dam",
]


static func new_state(level: Dictionary) -> Dictionary:
	var start_saws := int(level["starting_saws"])
	var saw_timers: Array = []
	for _i in start_saws:
		saw_timers.append(0)
	return {
		"tick": 0,
		"money": int(level["starting_money"]),
		"earned": 0,
		"pond": 0,
		"river_logs": [],
		"river_timer": 0,
		"dam_bought": false,
		"logs": int(level["starting_logs"]),
		"planks": 0,
		"chairs": 0,
		"tables": 0,
		"saws": start_saws,
		"saw_timers": saw_timers,
		"chair_timer": 0,
		"table_timer": 0,
		"yard_level": 0,
		"conveyor_bought": false,
		"conveyor_timer": 0,
		"feeder_bought": false,
		"feeder_timer": 0,
		"craftbot_bought": false,
		"craftbot_timer": 0,
		"craftbot_prefer_table": false,
		"loader_bought": false,
		"loader_timer": 0,
		"server_bought": false,
		"server_timer": 0,
		"logs_gathered": 0,
		"planks_cut": 0,
		"chairs_made": 0,
		"tables_made": 0,
		"chairs_sold": 0,
		"tables_sold": 0,
		"saws_bought": 0,
		"machines_bought": 0,
	}


## Exact price of saw number `n` (0-based) for `base_cost` with the 1.25
## growth: ceil(base * 1.25^n).
static func saw_cost(base_cost: int, n: int) -> int:
	return TycoonMath.cost_growth(base_cost, n)


static func conveyor_cost(level: Dictionary) -> int:
	return int(level["conveyor_cost"])


## Derived price of the saw auto-feeder from the conveyor price.
static func feeder_cost(level: Dictionary) -> int:
	return TycoonMath.round5(float(int(level["conveyor_cost"])) * 1.2)


## Derived price of the furniture craftbot from the conveyor price.
static func craftbot_cost(level: Dictionary) -> int:
	return TycoonMath.round5(float(int(level["conveyor_cost"])) * 1.4)


static func loader_cost(level: Dictionary) -> int:
	return int(level["loader_cost"])


## Derived price of the shop server machine from the loader price.
static func server_cost(level: Dictionary) -> int:
	return TycoonMath.round5(float(int(level["loader_cost"])) * 1.2)


static func dam_cost(level: Dictionary) -> int:
	return int(level["dam_cost"])


static func clone_state(state: Dictionary) -> Dictionary:
	var out: Dictionary = state.duplicate()
	out["saw_timers"] = (state["saw_timers"] as Array).duplicate()
	out["river_logs"] = (state["river_logs"] as Array).duplicate()
	return out


# --- effective capacities / prices -----------------------------------------

static func yard_upgrade_count(level: Dictionary) -> int:
	return (level["yard_upgrade_costs"] as Array).size()


static func max_saws(level: Dictionary, state: Dictionary) -> int:
	return int(level["max_saws"]) + int(state["yard_level"]) * int(level["yard_upgrade_saws"])


static func plank_capacity(level: Dictionary, state: Dictionary) -> int:
	return int(level["plank_capacity"]) + int(state["yard_level"]) * int(level["yard_upgrade_planks"])


static func chair_capacity(level: Dictionary, state: Dictionary) -> int:
	return int(level["chair_capacity"]) + int(state["yard_level"]) * int(level["yard_upgrade_chairs"])


static func table_capacity(level: Dictionary, state: Dictionary) -> int:
	return int(level["table_capacity"]) + int(state["yard_level"]) * int(level["yard_upgrade_tables"])


static func carry_capacity(level: Dictionary, state: Dictionary) -> int:
	return int(level["carry_capacity"]) + int(state["yard_level"]) * int(level["yard_upgrade_carry"])


static func plank_carry_capacity(level: Dictionary, state: Dictionary) -> int:
	return int(level["plank_carry"]) + int(state["yard_level"]) * int(level["yard_upgrade_plank_carry"])


## Price of the next yard expansion, or -1 when fully expanded.
static func next_yard_upgrade_cost(level: Dictionary, state: Dictionary) -> int:
	var costs: Array = level["yard_upgrade_costs"]
	var lvl := int(state["yard_level"])
	if lvl < 0 or lvl >= costs.size():
		return -1
	return int(costs[lvl])


## Price of the next saw, or -1 when at the current yard cap.
static func next_saw_cost(level: Dictionary, state: Dictionary) -> int:
	var owned := int(state["saws"])
	if owned >= max_saws(level, state):
		return -1
	var costs: Array = level["saw_costs"]
	if owned < 0 or owned >= costs.size():
		return -1
	return int(costs[owned])


## First idle saw (timer 0), or -1 when every saw is cutting or holding a
## finished plank.
static func first_free_saw(state: Dictionary) -> int:
	var timers: Array = state["saw_timers"]
	for i in timers.size():
		if int(timers[i]) == 0:
			return i
	return -1


# --- actions ---------------------------------------------------------------

## Apply one player action. Mutates `state` only when the action is valid.
## Returns true if it was applied, false if it was rejected (no-op).
static func apply_action(level: Dictionary, state: Dictionary, action: String, arg: int = 0) -> bool:
	match action:
		"gather":
			if int(state["logs"]) >= int(level["log_capacity"]):
				return false
			if bool(state["dam_bought"]):
				if int(state["pond"]) <= 0:
					return false
				state["pond"] = int(state["pond"]) - 1
			else:
				var river_logs: Array = state["river_logs"]
				if river_logs.is_empty():
					return false
				river_logs.remove_at(0)
			state["logs"] = int(state["logs"]) + 1
			state["logs_gathered"] = int(state["logs_gathered"]) + 1
			return true
		"cut":
			if int(state["logs"]) <= 0:
				return false
			var saw := first_free_saw(state)
			if saw < 0:
				return false
			state["logs"] = int(state["logs"]) - 1
			(state["saw_timers"] as Array)[saw] = int(level["saw_ticks"])
			return true
		"craft_chair":
			if int(state["planks"]) < 1 or int(state["chair_timer"]) != 0:
				return false
			state["planks"] = int(state["planks"]) - 1
			state["chair_timer"] = int(level["chair_ticks"])
			return true
		"craft_table":
			if int(state["planks"]) < 2 or int(state["table_timer"]) != 0:
				return false
			state["planks"] = int(state["planks"]) - 2
			state["table_timer"] = int(level["table_ticks"])
			return true
		"serve_shop":
			var chairs_stock := int(state["chairs"])
			if chairs_stock <= 0:
				return false
			var chair_amount := chairs_stock * int(level["chair_value"])
			state["money"] = int(state["money"]) + chair_amount
			state["earned"] = int(state["earned"]) + chair_amount
			state["chairs_sold"] = int(state["chairs_sold"]) + chairs_stock
			state["chairs"] = 0
			return true
		"serve_dock":
			var tables_stock := int(state["tables"])
			if tables_stock <= 0:
				return false
			var table_amount := tables_stock * int(level["table_value"])
			state["money"] = int(state["money"]) + table_amount
			state["earned"] = int(state["earned"]) + table_amount
			state["tables_sold"] = int(state["tables_sold"]) + tables_stock
			state["tables"] = 0
			return true
		"buy_saw":
			var cost := next_saw_cost(level, state)
			if cost < 0 or int(state["money"]) < cost:
				return false
			state["money"] = int(state["money"]) - cost
			state["saws"] = int(state["saws"]) + 1
			(state["saw_timers"] as Array).append(0)
			state["saws_bought"] = int(state["saws_bought"]) + 1
			return true
		"upgrade_yard":
			var upgrade_cost := next_yard_upgrade_cost(level, state)
			if upgrade_cost < 0 or int(state["money"]) < upgrade_cost:
				return false
			state["money"] = int(state["money"]) - upgrade_cost
			state["yard_level"] = int(state["yard_level"]) + 1
			return true
		"buy_conveyor":
			if bool(state["conveyor_bought"]):
				return false
			var c_cost := conveyor_cost(level)
			if int(state["money"]) < c_cost:
				return false
			state["money"] = int(state["money"]) - c_cost
			state["conveyor_bought"] = true
			state["conveyor_timer"] = int(level["conveyor_ticks"])
			state["machines_bought"] = int(state["machines_bought"]) + 1
			return true
		"buy_feeder":
			if bool(state["feeder_bought"]):
				return false
			var f_cost := feeder_cost(level)
			if int(state["money"]) < f_cost:
				return false
			state["money"] = int(state["money"]) - f_cost
			state["feeder_bought"] = true
			state["feeder_timer"] = int(level["feeder_ticks"])
			state["machines_bought"] = int(state["machines_bought"]) + 1
			return true
		"buy_craftbot":
			if bool(state["craftbot_bought"]):
				return false
			var cb_cost := craftbot_cost(level)
			if int(state["money"]) < cb_cost:
				return false
			state["money"] = int(state["money"]) - cb_cost
			state["craftbot_bought"] = true
			state["craftbot_timer"] = int(level["craftbot_ticks"])
			state["machines_bought"] = int(state["machines_bought"]) + 1
			return true
		"buy_loader":
			if bool(state["loader_bought"]):
				return false
			var l_cost := loader_cost(level)
			if int(state["money"]) < l_cost:
				return false
			state["money"] = int(state["money"]) - l_cost
			state["loader_bought"] = true
			state["loader_timer"] = int(level["loader_ticks"])
			state["machines_bought"] = int(state["machines_bought"]) + 1
			return true
		"buy_server":
			if bool(state["server_bought"]):
				return false
			var s_cost := server_cost(level)
			if int(state["money"]) < s_cost:
				return false
			state["money"] = int(state["money"]) - s_cost
			state["server_bought"] = true
			state["server_timer"] = int(level["server_ticks"])
			state["machines_bought"] = int(state["machines_bought"]) + 1
			return true
		"buy_dam":
			if bool(state["dam_bought"]):
				return false
			var d_cost := dam_cost(level)
			if int(state["money"]) < d_cost:
				return false
			state["money"] = int(state["money"]) - d_cost
			state["dam_bought"] = true
			state["machines_bought"] = int(state["machines_bought"]) + 1
			var rlogs: Array = state["river_logs"]
			while not rlogs.is_empty() and int(state["pond"]) < int(level["pond_capacity"]):
				rlogs.remove_at(0)
				state["pond"] = int(state["pond"]) + 1
			rlogs.clear()
			return true
	return false


# --- simulation ------------------------------------------------------------

## Advance the simulation one tick. `actions` is an ordered Array of
## `[action, arg]` pairs applied before production. Mutates `state`.
static func step(level: Dictionary, state: Dictionary, actions: Array = []) -> void:
	# 1. Player actions.
	for a in actions:
		var pair: Array = a
		var arg := int(pair[1]) if pair.size() > 1 else 0
		apply_action(level, state, str(pair[0]), arg)

	# 2. River current sends one log down the stream on its interval. Without
	#    a dam the log is catchable for river_window_ticks; with a dam it is
	#    retained in the pond up to pond_capacity.
	if not bool(state["dam_bought"]):
		var river_logs: Array = state["river_logs"]
		for i in range(river_logs.size() - 1, -1, -1):
			river_logs[i] = int(river_logs[i]) - 1
			if int(river_logs[i]) <= 0:
				river_logs.remove_at(i)
	if int(state["river_timer"]) > 0:
		state["river_timer"] = int(state["river_timer"]) - 1
	if int(state["river_timer"]) == 0:
		if bool(state["dam_bought"]):
			if int(state["pond"]) < int(level["pond_capacity"]):
				state["pond"] = int(state["pond"]) + 1
		else:
			(state["river_logs"] as Array).append(int(level["river_window_ticks"]))
		state["river_timer"] = int(level["river_ticks"])

	# 3. Saws finish cutting on their timer and move planks to the yard stack.
	var saw_timers: Array = state["saw_timers"]
	for i in saw_timers.size():
		if int(saw_timers[i]) > 0:
			saw_timers[i] = int(saw_timers[i]) - 1
			if int(saw_timers[i]) == 0:
				saw_timers[i] = -1
	for i in saw_timers.size():
		if int(saw_timers[i]) < 0 and int(state["planks"]) < plank_capacity(level, state):
			saw_timers[i] = 0
			state["planks"] = int(state["planks"]) + 1
			state["planks_cut"] = int(state["planks_cut"]) + 1

	# 4. Chair and table benches finish on their timers and move products to
	#    the shop counter and truck dock stocks (holding when the stock is full).
	if int(state["chair_timer"]) > 0:
		state["chair_timer"] = int(state["chair_timer"]) - 1
		if int(state["chair_timer"]) == 0:
			state["chair_timer"] = -1
	if int(state["chair_timer"]) < 0 and int(state["chairs"]) < chair_capacity(level, state):
		state["chair_timer"] = 0
		state["chairs"] = int(state["chairs"]) + 1
		state["chairs_made"] = int(state["chairs_made"]) + 1
	if int(state["table_timer"]) > 0:
		state["table_timer"] = int(state["table_timer"]) - 1
		if int(state["table_timer"]) == 0:
			state["table_timer"] = -1
	if int(state["table_timer"]) < 0 and int(state["tables"]) < table_capacity(level, state):
		state["table_timer"] = 0
		state["tables"] = int(state["tables"]) + 1
		state["tables_made"] = int(state["tables_made"]) + 1

	# 5. Machine automations.
	if bool(state["conveyor_bought"]):
		if int(state["conveyor_timer"]) > 0:
			state["conveyor_timer"] = int(state["conveyor_timer"]) - 1
		if int(state["conveyor_timer"]) == 0 and apply_action(level, state, "gather"):
			state["conveyor_timer"] = int(level["conveyor_ticks"])
	if bool(state["feeder_bought"]):
		if int(state["feeder_timer"]) > 0:
			state["feeder_timer"] = int(state["feeder_timer"]) - 1
		if int(state["feeder_timer"]) == 0 and apply_action(level, state, "cut"):
			state["feeder_timer"] = int(level["feeder_ticks"])
	if bool(state["craftbot_bought"]):
		if int(state["craftbot_timer"]) > 0:
			state["craftbot_timer"] = int(state["craftbot_timer"]) - 1
		if int(state["craftbot_timer"]) == 0:
			var crafted := false
			var can_table := int(state["table_timer"]) == 0 and int(state["planks"]) >= 2 \
					and int(state["tables"]) < table_capacity(level, state)
			var can_chair := int(state["chair_timer"]) == 0 and int(state["planks"]) >= 1 \
					and int(state["chairs"]) < chair_capacity(level, state)
			if bool(state["craftbot_prefer_table"]):
				if can_table:
					crafted = apply_action(level, state, "craft_table")
					if crafted:
						state["craftbot_prefer_table"] = false
				elif can_chair and (int(state["table_timer"]) != 0 or int(state["tables"]) >= table_capacity(level, state)):
					crafted = apply_action(level, state, "craft_chair")
					if crafted:
						state["craftbot_prefer_table"] = false
			else:
				if can_chair:
					crafted = apply_action(level, state, "craft_chair")
					if crafted:
						state["craftbot_prefer_table"] = true
				elif can_table:
					crafted = apply_action(level, state, "craft_table")
					if crafted:
						state["craftbot_prefer_table"] = false
			if crafted:
				state["craftbot_timer"] = int(level["craftbot_ticks"])
	if bool(state["loader_bought"]):
		if int(state["loader_timer"]) > 0:
			state["loader_timer"] = int(state["loader_timer"]) - 1
		if int(state["loader_timer"]) == 0 and apply_action(level, state, "serve_dock"):
			state["loader_timer"] = int(level["loader_ticks"])
	if bool(state["server_bought"]):
		if int(state["server_timer"]) > 0:
			state["server_timer"] = int(state["server_timer"]) - 1
		if int(state["server_timer"]) == 0 and apply_action(level, state, "serve_shop"):
			state["server_timer"] = int(level["server_ticks"])

	# 6. Tick counter.
	state["tick"] = int(state["tick"]) + 1


# --- win / stuck -----------------------------------------------------------

static func is_won(level: Dictionary, state: Dictionary) -> bool:
	return int(state["earned"]) >= int(level["goal_coins"])


## True when no future money can ever be earned: the mill has no saws, cannot
## afford the first one and has nothing left to craft or sell. With at least
## one saw the river keeps feeding logs forever.
static func is_stuck(level: Dictionary, state: Dictionary) -> bool:
	if is_won(level, state):
		return false
	if int(state["saws"]) > 0:
		return false
	if int(state["planks"]) > 0 or int(state["chairs"]) > 0 or int(state["tables"]) > 0:
		return false
	if int(state["chair_timer"]) != 0 or int(state["table_timer"]) != 0:
		return false
	var costs: Array = level["saw_costs"]
	if costs.is_empty():
		return true
	return int(state["money"]) < int(costs[0])
