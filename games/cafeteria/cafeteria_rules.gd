class_name CafeteriaRules
extends RefCounted
## Pure rules for Cafeteria Tycoon.
## A deterministic 100 ms tick simulation: machines brew coffee (consuming grounds),
## the player collects coffees into a tray and sells them for coins, buys grounds,
## machines, automations (picker/cashier) and cafe upgrades. Winning means
## reaching `goal_coins` in cumulative gross revenue (`earned`); the run can
## deadlock economically when the cafe has no grounds, no coins for a grounds
## batch and nothing left to sell (stuck).
##
## `state` is a plain Dictionary mutated in place by `apply_action`/`step`.

const GAME_ID := "cafeteria"
const ACTIONS := ["collect", "sell", "buy_grounds", "buy_machine", "upgrade_cafe", "hire_picker", "hire_cashier"]


static func new_state(level: Dictionary) -> Dictionary:
	var start_machines := int(level["starting_machines"])
	var timers: Array = []
	for _i in start_machines:
		timers.append(int(level["brew_ticks"]))
	return {
		"tick": 0,
		"money": int(level["starting_money"]),
		"earned": 0,
		"machines": start_machines,
		"brew_timers": timers,
		"grounds": int(level["starting_grounds"]),
		"pass": [],
		"tray": 0,
		"cafe_level": 0,
		"picker_hired": false,
		"picker_timer": 0,
		"cashier_hired": false,
		"cashier_timer": 0,
		"coffees_brewed": 0,
		"coffees_collected": 0,
		"coffees_sold": 0,
		"machines_bought": 0,
		"grounds_batches_bought": 0,
	}


## Exact price of machine number `n` (0-based) for `base_cost` with the 1.25
## growth: ceil(base * 1.25^n).
static func machine_cost(base_cost: int, n: int) -> int:
	return TycoonMath.cost_growth(base_cost, n)


static func clone_state(state: Dictionary) -> Dictionary:
	var out: Dictionary = state.duplicate()
	out["brew_timers"] = (state["brew_timers"] as Array).duplicate()
	out["pass"] = (state["pass"] as Array).duplicate()
	return out


# --- effective capacities / prices -----------------------------------------

static func cafe_upgrade_count(level: Dictionary) -> int:
	return (level["cafe_upgrade_costs"] as Array).size()


static func pass_slots(level: Dictionary, state: Dictionary) -> int:
	return int(level["pickup_capacity"]) + int(state["cafe_level"]) * int(level["cafe_upgrade_slots"])


static func tray_capacity(level: Dictionary, state: Dictionary) -> int:
	return int(level["tray_capacity"]) + int(state["cafe_level"]) * int(level["cafe_upgrade_tray"])


static func max_machines(level: Dictionary, state: Dictionary) -> int:
	return int(level["max_machines"]) + int(state["cafe_level"]) * int(level["cafe_upgrade_machines"])


## Price of the next cafe upgrade, or -1 when the cafe is fully upgraded.
static func next_cafe_upgrade_cost(level: Dictionary, state: Dictionary) -> int:
	var costs: Array = level["cafe_upgrade_costs"]
	var lvl := int(state["cafe_level"])
	if lvl < 0 or lvl >= costs.size():
		return -1
	return int(costs[lvl])


## Price of the next machine, or -1 when the cafe is full.
static func next_machine_cost(level: Dictionary, state: Dictionary) -> int:
	var owned := int(state["machines"])
	if owned >= max_machines(level, state):
		return -1
	var costs: Array = level["machine_costs"]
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
			state["coffees_collected"] = int(state["coffees_collected"]) + 1
			return true
		"sell":
			var tray := int(state["tray"])
			if tray <= 0:
				return false
			var amount := tray * int(level["coffee_value"])
			state["money"] = int(state["money"]) + amount
			state["earned"] = int(state["earned"]) + amount
			state["coffees_sold"] = int(state["coffees_sold"]) + tray
			state["tray"] = 0
			return true
		"buy_grounds":
			var batch_cost := int(level["grounds_bag_cost"])
			if int(state["money"]) < batch_cost:
				return false
			state["money"] = int(state["money"]) - batch_cost
			state["grounds"] = int(state["grounds"]) + int(level["grounds_bag_size"])
			state["grounds_batches_bought"] = int(state["grounds_batches_bought"]) + 1
			return true
		"buy_machine":
			var cost := next_machine_cost(level, state)
			if cost < 0 or int(state["money"]) < cost:
				return false
			var owned := int(state["machines"])
			state["money"] = int(state["money"]) - cost
			state["machines"] = owned + 1
			(state["brew_timers"] as Array).append(int(level["brew_ticks"]))
			state["machines_bought"] = int(state["machines_bought"]) + 1
			return true
		"upgrade_cafe":
			var cost := next_cafe_upgrade_cost(level, state)
			if cost < 0 or int(state["money"]) < cost:
				return false
			state["money"] = int(state["money"]) - cost
			state["cafe_level"] = int(state["cafe_level"]) + 1
			return true
		"hire_picker":
			if bool(state["picker_hired"]):
				return false
			var cost := int(level["picker_cost"])
			if int(state["money"]) < cost:
				return false
			state["money"] = int(state["money"]) - cost
			state["picker_hired"] = true
			state["picker_timer"] = int(level["picker_ticks"])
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

	# 2. Ovens brew.
	var timers: Array = state["brew_timers"]
	var machines := int(state["machines"])
	var pass_slots_arr: Array = state["pass"]
	var slots := pass_slots(level, state)
	var brew_ticks := int(level["brew_ticks"])
	for i in machines:
		if int(timers[i]) > 0:
			timers[i] = int(timers[i]) - 1
		if int(timers[i]) == 0 and int(state["grounds"]) > 0:
			var slot := _lowest_free_slot(pass_slots_arr, slots)
			if slot >= 0:
				state["grounds"] = int(state["grounds"]) - 1
				pass_slots_arr.append(slot)
				pass_slots_arr.sort()
				state["coffees_brewed"] = int(state["coffees_brewed"]) + 1
				timers[i] = brew_ticks

	# 3. Picker: auto-collect and restock grounds.
	if bool(state["picker_hired"]):
		if int(state["picker_timer"]) > 0:
			state["picker_timer"] = int(state["picker_timer"]) - 1
		if int(state["picker_timer"]) == 0 and not pass_slots_arr.is_empty() and int(state["tray"]) < tray_capacity(level, state):
			pass_slots_arr.pop_front()
			state["tray"] = int(state["tray"]) + 1
			state["coffees_collected"] = int(state["coffees_collected"]) + 1
			state["picker_timer"] = int(level["picker_ticks"])
		if int(state["grounds"]) <= int(level["grounds_restock_at"]) and int(state["money"]) >= int(level["grounds_bag_cost"]):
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
	state["money"] = int(state["money"]) - int(level["grounds_bag_cost"])
	state["grounds"] = int(state["grounds"]) + int(level["grounds_bag_size"])
	state["grounds_batches_bought"] = int(state["grounds_batches_bought"]) + 1


static func _sell_tray(level: Dictionary, state: Dictionary) -> void:
	var tray := int(state["tray"])
	var amount := tray * int(level["coffee_value"])
	state["money"] = int(state["money"]) + amount
	state["earned"] = int(state["earned"]) + amount
	state["coffees_sold"] = int(state["coffees_sold"]) + tray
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
##  (a) machines exist, the cafe has no grounds, no coin for a batch and nothing
##      on the pass or in the tray to sell; or
##  (b) there are no machines and no coin to buy the first one.
static func is_stuck(level: Dictionary, state: Dictionary) -> bool:
	if is_won(level, state):
		return false
	if not (state["pass"] as Array).is_empty() or int(state["tray"]) > 0:
		return false
	if int(state["machines"]) > 0:
		return int(state["grounds"]) == 0 and int(state["money"]) < int(level["grounds_bag_cost"])
	var costs: Array = level["machine_costs"]
	if costs.is_empty():
		return true
	return int(state["money"]) < int(costs[0])
