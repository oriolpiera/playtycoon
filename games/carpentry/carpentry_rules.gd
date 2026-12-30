class_name CarpentryRules
extends RefCounted
## Pure rules for Carpentry Tycoon.
## A deterministic 100 ms tick simulation of a three-stage woodworking chain:
## renewable timber plots grow logs, the sawmill converts logs into planks,
## workbenches craft furniture on a timer consuming planks, finished furniture
## is delivered to the counter and sold to customers. The player buys more
## workbenches, upgrades the workshop and hires the logger, sawyer, runner and
## cashier automations. Winning means reaching `goal_coins` in cumulative gross
## revenue (`earned`); the run deadlocks only when no workbench exists and the
## first one is unaffordable (or there is no timber left and nothing in flight).
##
## `state` is a plain Dictionary mutated in place by `apply_action`/`step`.

const GAME_ID := "carpentry"
const ACTIONS := [
	"harvest", "saw", "craft", "deliver", "serve", "buy_workbench",
	"upgrade_workshop", "hire_logger", "hire_sawyer", "hire_runner",
	"hire_cashier",
]


static func new_state(level: Dictionary) -> Dictionary:
	var plots := int(level["timber_plots"])
	var plot_timers: Array = []
	for _i in plots:
		plot_timers.append(0)
	var start_benches := int(level["starting_workbenches"])
	var craft_timers: Array = []
	for _i in start_benches:
		craft_timers.append(0)
	return {
		"tick": 0,
		"money": int(level["starting_money"]),
		"earned": 0,
		"plots": plots,
		"plot_timers": plot_timers,
		"logs": int(level["starting_logs"]),
		"planks": 0,
		"workbenches": start_benches,
		"craft_timers": craft_timers,
		"crafted": [],
		"counter": 0,
		"workshop_level": 0,
		"logger_hired": false,
		"logger_timer": 0,
		"sawyer_hired": false,
		"sawyer_timer": 0,
		"runner_hired": false,
		"runner_timer": 0,
		"cashier_hired": false,
		"cashier_timer": 0,
		"logs_harvested": 0,
		"planks_sawn": 0,
		"furniture_crafted": 0,
		"furniture_delivered": 0,
		"furniture_sold": 0,
		"workbenches_bought": 0,
	}


## Exact price of workbench number `n` (0-based) for `base_cost` with the 1.25
## growth: ceil(base * 1.25^n).
static func workbench_cost(base_cost: int, n: int) -> int:
	return TycoonMath.cost_growth(base_cost, n)


static func logger_cost(level: Dictionary) -> int:
	return int(level["logger_cost"])


## Derived price of the sawyer helper from the logger price.
static func sawyer_cost(level: Dictionary) -> int:
	return TycoonMath.round5(float(int(level["logger_cost"])) * 1.2)


## Derived price of the runner helper from the logger price.
static func runner_cost(level: Dictionary) -> int:
	return TycoonMath.round5(float(int(level["logger_cost"])) * 1.4)


static func cashier_cost(level: Dictionary) -> int:
	return int(level["cashier_cost"])


static func clone_state(state: Dictionary) -> Dictionary:
	var out: Dictionary = state.duplicate()
	out["plot_timers"] = (state["plot_timers"] as Array).duplicate()
	out["craft_timers"] = (state["craft_timers"] as Array).duplicate()
	out["crafted"] = (state["crafted"] as Array).duplicate()
	return out


# --- effective capacities / prices -----------------------------------------

static func workshop_upgrade_count(level: Dictionary) -> int:
	return (level["workshop_upgrade_costs"] as Array).size()


static func max_workbenches(level: Dictionary, state: Dictionary) -> int:
	return int(level["max_workbenches"]) + int(state["workshop_level"]) * int(level["workshop_upgrade_workbenches"])


static func plank_capacity(level: Dictionary, state: Dictionary) -> int:
	return int(level["plank_capacity"]) + int(state["workshop_level"]) * int(level["workshop_upgrade_planks"])


static func counter_capacity(level: Dictionary, state: Dictionary) -> int:
	return int(level["counter_capacity"]) + int(state["workshop_level"]) * int(level["workshop_upgrade_counter"])


static func carry_capacity(level: Dictionary, state: Dictionary) -> int:
	return int(level["carry_capacity"]) + int(state["workshop_level"]) * int(level["workshop_upgrade_carry"])


## Price of the next workshop expansion, or -1 when fully expanded.
static func next_workshop_upgrade_cost(level: Dictionary, state: Dictionary) -> int:
	var costs: Array = level["workshop_upgrade_costs"]
	var lvl := int(state["workshop_level"])
	if lvl < 0 or lvl >= costs.size():
		return -1
	return int(costs[lvl])


## Price of the next workbench, or -1 when at the current workshop cap.
static func next_workbench_cost(level: Dictionary, state: Dictionary) -> int:
	var owned := int(state["workbenches"])
	if owned >= max_workbenches(level, state):
		return -1
	var costs: Array = level["workbench_costs"]
	if owned < 0 or owned >= costs.size():
		return -1
	return int(costs[owned])


## First ripe timber plot (timer 0), or -1 when every plot is regrowing.
static func first_ripe_plot(state: Dictionary) -> int:
	var timers: Array = state["plot_timers"]
	for i in timers.size():
		if int(timers[i]) == 0:
			return i
	return -1


## First idle workbench (timer 0 and no finished furniture waiting), or -1.
static func first_free_workbench(state: Dictionary) -> int:
	var timers: Array = state["craft_timers"]
	var crafted: Array = state["crafted"]
	for i in timers.size():
		if int(timers[i]) == 0 and not crafted.has(i):
			return i
	return -1


# --- actions ---------------------------------------------------------------

## Apply one player action. Mutates `state` only when the action is valid.
## Returns true if it was applied, false if it was rejected (no-op).
static func apply_action(level: Dictionary, state: Dictionary, action: String, arg: int = 0) -> bool:
	match action:
		"harvest":
			if int(state["logs"]) >= int(level["log_capacity"]):
				return false
			var plot := first_ripe_plot(state)
			if plot < 0:
				return false
			state["logs"] = int(state["logs"]) + 1
			(state["plot_timers"] as Array)[plot] = int(level["regrow_ticks"])
			state["logs_harvested"] = int(state["logs_harvested"]) + 1
			return true
		"saw":
			if int(state["logs"]) <= 0:
				return false
			if int(state["planks"]) >= plank_capacity(level, state):
				return false
			state["logs"] = int(state["logs"]) - 1
			state["planks"] = int(state["planks"]) + 1
			state["planks_sawn"] = int(state["planks_sawn"]) + 1
			return true
		"craft":
			if int(state["planks"]) <= 0:
				return false
			var bench := first_free_workbench(state)
			if bench < 0:
				return false
			state["planks"] = int(state["planks"]) - 1
			(state["craft_timers"] as Array)[bench] = int(level["craft_ticks"])
			return true
		"deliver":
			var crafted: Array = state["crafted"]
			if crafted.is_empty():
				return false
			if int(state["counter"]) >= counter_capacity(level, state):
				return false
			var bench_idx := int(crafted[0])
			crafted.remove_at(0)
			(state["craft_timers"] as Array)[bench_idx] = 0
			state["counter"] = int(state["counter"]) + 1
			state["furniture_delivered"] = int(state["furniture_delivered"]) + 1
			return true
		"serve":
			var stock := int(state["counter"])
			if stock <= 0:
				return false
			var amount := stock * int(level["furniture_value"])
			state["money"] = int(state["money"]) + amount
			state["earned"] = int(state["earned"]) + amount
			state["furniture_sold"] = int(state["furniture_sold"]) + stock
			state["counter"] = 0
			return true
		"buy_workbench":
			var cost := next_workbench_cost(level, state)
			if cost < 0 or int(state["money"]) < cost:
				return false
			state["money"] = int(state["money"]) - cost
			state["workbenches"] = int(state["workbenches"]) + 1
			(state["craft_timers"] as Array).append(0)
			state["workbenches_bought"] = int(state["workbenches_bought"]) + 1
			return true
		"upgrade_workshop":
			var upgrade_cost := next_workshop_upgrade_cost(level, state)
			if upgrade_cost < 0 or int(state["money"]) < upgrade_cost:
				return false
			state["money"] = int(state["money"]) - upgrade_cost
			state["workshop_level"] = int(state["workshop_level"]) + 1
			return true
		"hire_logger":
			if bool(state["logger_hired"]):
				return false
			var logger_cost_value := logger_cost(level)
			if int(state["money"]) < logger_cost_value:
				return false
			state["money"] = int(state["money"]) - logger_cost_value
			state["logger_hired"] = true
			state["logger_timer"] = int(level["logger_ticks"])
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
		"hire_runner":
			if bool(state["runner_hired"]):
				return false
			var runner_cost_value := runner_cost(level)
			if int(state["money"]) < runner_cost_value:
				return false
			state["money"] = int(state["money"]) - runner_cost_value
			state["runner_hired"] = true
			state["runner_timer"] = int(level["runner_ticks"])
			return true
		"hire_cashier":
			if bool(state["cashier_hired"]):
				return false
			var cashier_cost_value := cashier_cost(level)
			if int(state["money"]) < cashier_cost_value:
				return false
			state["money"] = int(state["money"]) - cashier_cost_value
			state["cashier_hired"] = true
			state["cashier_timer"] = int(level["cashier_ticks"])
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

	# 2. Timber plots regrow.
	var plot_timers: Array = state["plot_timers"]
	for i in plot_timers.size():
		if int(plot_timers[i]) > 0:
			plot_timers[i] = int(plot_timers[i]) - 1

	# 3. Workbenches finish crafting furniture on their timer.
	var craft_timers: Array = state["craft_timers"]
	var crafted: Array = state["crafted"]
	for i in craft_timers.size():
		if int(craft_timers[i]) > 0:
			craft_timers[i] = int(craft_timers[i]) - 1
			if int(craft_timers[i]) == 0 and not crafted.has(i):
				crafted.append(i)
				state["furniture_crafted"] = int(state["furniture_crafted"]) + 1
	crafted.sort()

	# 4. Logger: auto-harvests ripe plots into the log pile.
	if bool(state["logger_hired"]):
		if int(state["logger_timer"]) > 0:
			state["logger_timer"] = int(state["logger_timer"]) - 1
		if int(state["logger_timer"]) == 0 and apply_action(level, state, "harvest"):
			state["logger_timer"] = int(level["logger_ticks"])

	# 5. Sawyer: converts logs into planks on the sawmill rack.
	if bool(state["sawyer_hired"]):
		if int(state["sawyer_timer"]) > 0:
			state["sawyer_timer"] = int(state["sawyer_timer"]) - 1
		if int(state["sawyer_timer"]) == 0 and apply_action(level, state, "saw"):
			state["sawyer_timer"] = int(level["sawyer_ticks"])

	# 6. Runner: moves finished furniture from workbenches to the counter.
	if bool(state["runner_hired"]):
		if int(state["runner_timer"]) > 0:
			state["runner_timer"] = int(state["runner_timer"]) - 1
		if int(state["runner_timer"]) == 0 and apply_action(level, state, "deliver"):
			state["runner_timer"] = int(level["runner_ticks"])

	# 7. Cashier: sells counter stock on its interval.
	if bool(state["cashier_hired"]):
		if int(state["cashier_timer"]) > 0:
			state["cashier_timer"] = int(state["cashier_timer"]) - 1
		if int(state["cashier_timer"]) == 0 and apply_action(level, state, "serve"):
			state["cashier_timer"] = int(level["cashier_ticks"])

	# 8. Tick counter.
	state["tick"] = int(state["tick"]) + 1


# --- win / stuck -----------------------------------------------------------

static func is_won(level: Dictionary, state: Dictionary) -> bool:
	return int(state["earned"]) >= int(level["goal_coins"])


## True when no future money can ever be earned:
##  (a) workbenches exist but there is no timber and nothing in the pipeline; or
##  (b) there are no workbenches and no coin to buy the first one.
static func is_stuck(level: Dictionary, state: Dictionary) -> bool:
	if is_won(level, state):
		return false
	if int(state["workbenches"]) > 0:
		if int(state["plots"]) > 0:
			return false
		if int(state["logs"]) > 0 or int(state["planks"]) > 0 or int(state["counter"]) > 0:
			return false
		if not (state["crafted"] as Array).is_empty():
			return false
		for t in (state["craft_timers"] as Array):
			if int(t) > 0:
				return false
		return true
	if int(state["counter"]) > 0:
		return false
	if not (state["crafted"] as Array).is_empty():
		return false
	var costs: Array = level["workbench_costs"]
	if costs.is_empty():
		return true
	return int(state["money"]) < int(costs[0])
