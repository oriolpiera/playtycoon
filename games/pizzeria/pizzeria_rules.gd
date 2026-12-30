class_name PizzeriaRules
extends RefCounted
## Pure rules for Pizza Tycoon.
## A deterministic 100 ms tick simulation: ovens bake pizzas (consuming sauce),
## the player collects pizzas into a tray and sells them for coins, buys sauce,
## ovens, automations (gardener/cashier) and kitchen upgrades. Winning means
## reaching `goal_coins` in cumulative gross revenue (`earned`); the run can
## deadlock economically when the kitchen has no sauce, no coins for a sauce
## batch and nothing left to sell (stuck).
##
## `state` is a plain Dictionary mutated in place by `apply_action`/`step`.

const GAME_ID := "pizzeria"
const ACTIONS := ["collect", "sell", "buy_sauce", "buy_oven", "upgrade_kitchen", "hire_gardener", "hire_cashier"]


static func new_state(level: Dictionary) -> Dictionary:
	var start_ovens := int(level["starting_ovens"])
	var timers: Array = []
	for _i in start_ovens:
		timers.append(int(level["bake_ticks"]))
	return {
		"tick": 0,
		"money": int(level["starting_money"]),
		"earned": 0,
		"ovens": start_ovens,
		"bake_timers": timers,
		"sauce": int(level["starting_sauce"]),
		"pass": [],
		"tray": 0,
		"kitchen_level": 0,
		"gardener_hired": false,
		"gardener_timer": 0,
		"cashier_hired": false,
		"cashier_timer": 0,
		"pizzas_baked": 0,
		"pizzas_collected": 0,
		"pizzas_sold": 0,
		"ovens_bought": 0,
		"sauce_batches_bought": 0,
	}


## Exact price of oven number `n` (0-based) for `base_cost` with the 1.25
## growth: ceil(base * 1.25^n).
static func oven_cost(base_cost: int, n: int) -> int:
	return TycoonMath.cost_growth(base_cost, n)


static func clone_state(state: Dictionary) -> Dictionary:
	var out: Dictionary = state.duplicate()
	out["bake_timers"] = (state["bake_timers"] as Array).duplicate()
	out["pass"] = (state["pass"] as Array).duplicate()
	return out


# --- effective capacities / prices -----------------------------------------

static func kitchen_upgrade_count(level: Dictionary) -> int:
	return (level["kitchen_upgrade_costs"] as Array).size()


static func pass_slots(level: Dictionary, state: Dictionary) -> int:
	return int(level["oven_capacity"]) + int(state["kitchen_level"]) * int(level["kitchen_upgrade_slots"])


static func tray_capacity(level: Dictionary, state: Dictionary) -> int:
	return int(level["tray_capacity"]) + int(state["kitchen_level"]) * int(level["kitchen_upgrade_tray"])


static func max_ovens(level: Dictionary, state: Dictionary) -> int:
	return int(level["max_ovens"]) + int(state["kitchen_level"]) * int(level["kitchen_upgrade_ovens"])


## Price of the next kitchen upgrade, or -1 when the kitchen is fully upgraded.
static func next_kitchen_upgrade_cost(level: Dictionary, state: Dictionary) -> int:
	var costs: Array = level["kitchen_upgrade_costs"]
	var lvl := int(state["kitchen_level"])
	if lvl < 0 or lvl >= costs.size():
		return -1
	return int(costs[lvl])


## Price of the next oven, or -1 when the kitchen is full.
static func next_oven_cost(level: Dictionary, state: Dictionary) -> int:
	var owned := int(state["ovens"])
	if owned >= max_ovens(level, state):
		return -1
	var costs: Array = level["oven_costs"]
	if owned < 0 or owned >= costs.size():
		return -1
	return int(costs[owned])


# --- actions ---------------------------------------------------------------

## Apply one player action. Mutates `state` only when the action is valid.
## Returns true if it was applied, false if it was rejected (no-op).
static func apply_action(level: Dictionary, state: Dictionary, action: String, arg: int = 0) -> bool:
	match action:
		"collect":
			if int(state["tray"]) >= tray_capacity(level, state):
				return false
			var pass_slots_arr: Array = state["pass"]
			var idx := pass_slots_arr.find(arg)
			if idx < 0:
				return false
			pass_slots_arr.remove_at(idx)
			state["tray"] = int(state["tray"]) + 1
			state["pizzas_collected"] = int(state["pizzas_collected"]) + 1
			return true
		"sell":
			var tray := int(state["tray"])
			if tray <= 0:
				return false
			var amount := tray * int(level["pizza_value"])
			state["money"] = int(state["money"]) + amount
			state["earned"] = int(state["earned"]) + amount
			state["pizzas_sold"] = int(state["pizzas_sold"]) + tray
			state["tray"] = 0
			return true
		"buy_sauce":
			var batch_cost := int(level["sauce_bag_cost"])
			if int(state["money"]) < batch_cost:
				return false
			state["money"] = int(state["money"]) - batch_cost
			state["sauce"] = int(state["sauce"]) + int(level["sauce_bag_size"])
			state["sauce_batches_bought"] = int(state["sauce_batches_bought"]) + 1
			return true
		"buy_oven":
			var cost := next_oven_cost(level, state)
			if cost < 0 or int(state["money"]) < cost:
				return false
			var owned := int(state["ovens"])
			state["money"] = int(state["money"]) - cost
			state["ovens"] = owned + 1
			(state["bake_timers"] as Array).append(int(level["bake_ticks"]))
			state["ovens_bought"] = int(state["ovens_bought"]) + 1
			return true
		"upgrade_kitchen":
			var cost := next_kitchen_upgrade_cost(level, state)
			if cost < 0 or int(state["money"]) < cost:
				return false
			state["money"] = int(state["money"]) - cost
			state["kitchen_level"] = int(state["kitchen_level"]) + 1
			return true
		"hire_gardener":
			if bool(state["gardener_hired"]):
				return false
			var cost := int(level["gardener_cost"])
			if int(state["money"]) < cost:
				return false
			state["money"] = int(state["money"]) - cost
			state["gardener_hired"] = true
			state["gardener_timer"] = int(level["gardener_ticks"])
			return true
		"hire_cashier":
			if bool(state["cashier_hired"]):
				return false
			var cost := int(level["cashier_cost"])
			if int(state["money"]) < cost:
				return false
			state["money"] = int(state["money"]) - cost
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

	# 2. Ovens bake.
	var timers: Array = state["bake_timers"]
	var ovens := int(state["ovens"])
	var pass_slots_arr: Array = state["pass"]
	var slots := pass_slots(level, state)
	var bake_ticks := int(level["bake_ticks"])
	for i in ovens:
		if int(timers[i]) > 0:
			timers[i] = int(timers[i]) - 1
		if int(timers[i]) == 0 and int(state["sauce"]) > 0:
			var slot := _lowest_free_slot(pass_slots_arr, slots)
			if slot >= 0:
				state["sauce"] = int(state["sauce"]) - 1
				pass_slots_arr.append(slot)
				pass_slots_arr.sort()
				state["pizzas_baked"] = int(state["pizzas_baked"]) + 1
				timers[i] = bake_ticks

	# 3. Gardener: auto-collect and restock sauce.
	if bool(state["gardener_hired"]):
		if int(state["gardener_timer"]) > 0:
			state["gardener_timer"] = int(state["gardener_timer"]) - 1
		if int(state["gardener_timer"]) == 0 and not pass_slots_arr.is_empty() and int(state["tray"]) < tray_capacity(level, state):
			pass_slots_arr.pop_front()
			state["tray"] = int(state["tray"]) + 1
			state["pizzas_collected"] = int(state["pizzas_collected"]) + 1
			state["gardener_timer"] = int(level["gardener_ticks"])
		if int(state["sauce"]) <= int(level["sauce_restock_at"]) and int(state["money"]) >= int(level["sauce_bag_cost"]):
			_restock(state, level)

	# 4. Cashier: auto-sell the tray.
	if bool(state["cashier_hired"]):
		if int(state["cashier_timer"]) > 0:
			state["cashier_timer"] = int(state["cashier_timer"]) - 1
		if int(state["cashier_timer"]) == 0 and int(state["tray"]) > 0:
			_sell_tray(level, state)
			state["cashier_timer"] = int(level["cashier_ticks"])

	# 5. Tick counter.
	state["tick"] = int(state["tick"]) + 1


static func _restock(state: Dictionary, level: Dictionary) -> void:
	state["money"] = int(state["money"]) - int(level["sauce_bag_cost"])
	state["sauce"] = int(state["sauce"]) + int(level["sauce_bag_size"])
	state["sauce_batches_bought"] = int(state["sauce_batches_bought"]) + 1


static func _sell_tray(level: Dictionary, state: Dictionary) -> void:
	var tray := int(state["tray"])
	var amount := tray * int(level["pizza_value"])
	state["money"] = int(state["money"]) + amount
	state["earned"] = int(state["earned"]) + amount
	state["pizzas_sold"] = int(state["pizzas_sold"]) + tray
	state["tray"] = 0


static func _lowest_free_slot(occupied: Array, slots: int) -> int:
	for slot in slots:
		if not occupied.has(slot):
			return slot
	return -1


# --- win / stuck -----------------------------------------------------------

static func is_won(level: Dictionary, state: Dictionary) -> bool:
	return int(state["earned"]) >= int(level["goal_coins"])


## True when no future money can ever be earned:
##  (a) ovens exist, the kitchen has no sauce, no coin for a batch and nothing
##      on the pass or in the tray to sell; or
##  (b) there are no ovens and no coin to buy the first one.
static func is_stuck(level: Dictionary, state: Dictionary) -> bool:
	if is_won(level, state):
		return false
	if not (state["pass"] as Array).is_empty() or int(state["tray"]) > 0:
		return false
	if int(state["ovens"]) > 0:
		return int(state["sauce"]) == 0 and int(state["money"]) < int(level["sauce_bag_cost"])
	var costs: Array = level["oven_costs"]
	if costs.is_empty():
		return true
	return int(state["money"]) < int(costs[0])
