class_name LumberRules
extends RefCounted
## Pure rules for Lumber Tycoon.
## A deterministic 100 ms tick simulation of a river-fed sawmill chain:
## logs float into the river pond, the player gathers them into the sawmill
## intake, saws cut each log into a plank on a timer, finished planks stack in
## the yard, are hauled to the loading dock and sold to queued trucks. The
## player buys more saws, expands the yard and hires the gatherer, sawyer,
## forklift and dispatcher helpers. Winning means reaching `goal_coins` in
## cumulative gross revenue (`earned`); the run only deadlocks when no saw
## exists and the first one is unaffordable.
##
## `state` is a plain Dictionary mutated in place by `apply_action`/`step`.

const GAME_ID := "lumber"
const ACTIONS := [
	"gather", "cut", "haul", "serve", "buy_saw", "upgrade_yard",
	"hire_gatherer", "hire_sawyer", "hire_forklift", "hire_dispatcher",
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
		"pond": mini(int(level["starting_pond_logs"]), int(level["pond_capacity"])),
		"river_timer": int(level["river_ticks"]),
		"logs": int(level["starting_logs"]),
		"planks": 0,
		"dock": 0,
		"saws": start_saws,
		"saw_timers": saw_timers,
		"yard_level": 0,
		"gatherer_hired": false,
		"gatherer_timer": 0,
		"sawyer_hired": false,
		"sawyer_timer": 0,
		"forklift_hired": false,
		"forklift_timer": 0,
		"dispatcher_hired": false,
		"dispatcher_timer": 0,
		"logs_gathered": 0,
		"planks_cut": 0,
		"planks_hauled": 0,
		"planks_sold": 0,
		"saws_bought": 0,
	}


## Exact price of saw number `n` (0-based) for `base_cost` with the 1.25
## growth: ceil(base * 1.25^n).
static func saw_cost(base_cost: int, n: int) -> int:
	return TycoonMath.cost_growth(base_cost, n)


static func gatherer_cost(level: Dictionary) -> int:
	return int(level["gatherer_cost"])


## Derived price of the sawyer helper from the gatherer price.
static func sawyer_cost(level: Dictionary) -> int:
	return TycoonMath.round5(float(int(level["gatherer_cost"])) * 1.2)


## Derived price of the forklift helper from the gatherer price.
static func forklift_cost(level: Dictionary) -> int:
	return TycoonMath.round5(float(int(level["gatherer_cost"])) * 1.4)


static func dispatcher_cost(level: Dictionary) -> int:
	return int(level["dispatcher_cost"])


static func clone_state(state: Dictionary) -> Dictionary:
	var out: Dictionary = state.duplicate()
	out["saw_timers"] = (state["saw_timers"] as Array).duplicate()
	return out


# --- effective capacities / prices -----------------------------------------

static func yard_upgrade_count(level: Dictionary) -> int:
	return (level["yard_upgrade_costs"] as Array).size()


static func max_saws(level: Dictionary, state: Dictionary) -> int:
	return int(level["max_saws"]) + int(state["yard_level"]) * int(level["yard_upgrade_saws"])


static func plank_capacity(level: Dictionary, state: Dictionary) -> int:
	return int(level["plank_capacity"]) + int(state["yard_level"]) * int(level["yard_upgrade_planks"])


static func dock_capacity(level: Dictionary, state: Dictionary) -> int:
	return int(level["dock_capacity"]) + int(state["yard_level"]) * int(level["yard_upgrade_dock"])


static func carry_capacity(level: Dictionary, state: Dictionary) -> int:
	return int(level["carry_capacity"]) + int(state["yard_level"]) * int(level["yard_upgrade_carry"])


static func plank_carry_capacity(level: Dictionary, state: Dictionary) -> int:
	return int(level["plank_carry"]) + int(state["yard_level"]) * int(level["yard_upgrade_carry"])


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
			if int(state["pond"]) <= 0:
				return false
			if int(state["logs"]) >= int(level["log_capacity"]):
				return false
			state["pond"] = int(state["pond"]) - 1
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
		"haul":
			if int(state["planks"]) <= 0:
				return false
			if int(state["dock"]) >= dock_capacity(level, state):
				return false
			state["planks"] = int(state["planks"]) - 1
			state["dock"] = int(state["dock"]) + 1
			state["planks_hauled"] = int(state["planks_hauled"]) + 1
			return true
		"serve":
			var stock := int(state["dock"])
			if stock <= 0:
				return false
			var amount := stock * int(level["plank_value"])
			state["money"] = int(state["money"]) + amount
			state["earned"] = int(state["earned"]) + amount
			state["planks_sold"] = int(state["planks_sold"]) + stock
			state["dock"] = 0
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
		"hire_gatherer":
			if bool(state["gatherer_hired"]):
				return false
			var gatherer_cost_value := gatherer_cost(level)
			if int(state["money"]) < gatherer_cost_value:
				return false
			state["money"] = int(state["money"]) - gatherer_cost_value
			state["gatherer_hired"] = true
			state["gatherer_timer"] = int(level["gatherer_ticks"])
			return true
		"hire_sawyer":
			if bool(state["sawyer_hired"]):
				return false
			var sawyer_cost_value := sawyer_cost(level)
			if int(state["money"]) < sawyer_cost_value:
				return false
			state["money"] = int(state["money"]) - sawyer_cost_value
			state["sawyer_hired"] = true
			state["sawyer_timer"] = int(level["sawyer_ticks"])
			return true
		"hire_forklift":
			if bool(state["forklift_hired"]):
				return false
			var forklift_cost_value := forklift_cost(level)
			if int(state["money"]) < forklift_cost_value:
				return false
			state["money"] = int(state["money"]) - forklift_cost_value
			state["forklift_hired"] = true
			state["forklift_timer"] = int(level["forklift_ticks"])
			return true
		"hire_dispatcher":
			if bool(state["dispatcher_hired"]):
				return false
			var dispatcher_cost_value := dispatcher_cost(level)
			if int(state["money"]) < dispatcher_cost_value:
				return false
			state["money"] = int(state["money"]) - dispatcher_cost_value
			state["dispatcher_hired"] = true
			state["dispatcher_timer"] = int(level["dispatcher_ticks"])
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

	# 2. River current floats one log into the pond on its interval.
	if int(state["river_timer"]) > 0:
		state["river_timer"] = int(state["river_timer"]) - 1
	if int(state["river_timer"]) == 0:
		if int(state["pond"]) < int(level["pond_capacity"]):
			state["pond"] = int(state["pond"]) + 1
			state["river_timer"] = int(level["river_ticks"])
		else:
			state["river_timer"] = 0

	# 3. Saws finish cutting on their timer and move planks to the yard stack.
	#    A finished saw whose stack is full holds at -1 until there is room.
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

	# 4. Gatherer: hauls pond logs into the sawmill intake.
	if bool(state["gatherer_hired"]):
		if int(state["gatherer_timer"]) > 0:
			state["gatherer_timer"] = int(state["gatherer_timer"]) - 1
		if int(state["gatherer_timer"]) == 0 and apply_action(level, state, "gather"):
			state["gatherer_timer"] = int(level["gatherer_ticks"])

	# 5. Sawyer: loads free saws from the intake.
	if bool(state["sawyer_hired"]):
		if int(state["sawyer_timer"]) > 0:
			state["sawyer_timer"] = int(state["sawyer_timer"]) - 1
		if int(state["sawyer_timer"]) == 0 and apply_action(level, state, "cut"):
			state["sawyer_timer"] = int(level["sawyer_ticks"])

	# 6. Forklift: moves stacked planks to the loading dock.
	if bool(state["forklift_hired"]):
		if int(state["forklift_timer"]) > 0:
			state["forklift_timer"] = int(state["forklift_timer"]) - 1
		if int(state["forklift_timer"]) == 0 and apply_action(level, state, "haul"):
			state["forklift_timer"] = int(level["forklift_ticks"])

	# 7. Dispatcher: sells dock stock to the truck queue.
	if bool(state["dispatcher_hired"]):
		if int(state["dispatcher_timer"]) > 0:
			state["dispatcher_timer"] = int(state["dispatcher_timer"]) - 1
		if int(state["dispatcher_timer"]) == 0 and apply_action(level, state, "serve"):
			state["dispatcher_timer"] = int(level["dispatcher_ticks"])

	# 8. Tick counter.
	state["tick"] = int(state["tick"]) + 1


# --- win / stuck -----------------------------------------------------------

static func is_won(level: Dictionary, state: Dictionary) -> bool:
	return int(state["earned"]) >= int(level["goal_coins"])


## True when no future money can ever be earned:
## the mill has no saws and cannot afford the first one, with nothing left to
## haul or sell. With at least one saw the river keeps feeding logs forever.
static func is_stuck(level: Dictionary, state: Dictionary) -> bool:
	if is_won(level, state):
		return false
	if int(state["saws"]) > 0:
		return false
	if int(state["planks"]) > 0 or int(state["dock"]) > 0:
		return false
	var costs: Array = level["saw_costs"]
	if costs.is_empty():
		return true
	return int(state["money"]) < int(costs[0])
