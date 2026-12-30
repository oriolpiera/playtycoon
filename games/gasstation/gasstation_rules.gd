class_name GasstationRules
extends RefCounted
## Pure rules for Gas Station Tycoon.
## A deterministic 100 ms tick simulation: cars arrive into a queue, are loaded
## into fuel pumps (consuming one fuel unit per car from the tanker storage),
## and get their tank filled by working the pump one tick at a time. A filled
## car waits at the pump for payment; serving it pays `fuel_value` (+ the
## cashier bonus once the cashier/kiosk helper is hired) and frees the pump.
## Players buy fuel batches from the tanker, build pumps, upgrade the canopy
## (more pumps, queue and tank capacity) and hire the pump attendant, kiosk
## cashier and tanker supplier automations. Winning means reaching `goal_coins`
## in cumulative gross revenue (`earned`); stuck means no active car can pay
## and no fuel can be obtained to serve future cars.
##
## `state` is a plain Dictionary mutated in place by `apply_action`/`step`.

const GAME_ID := "gasstation"
const ACTIONS := [
	"load_pump", "fill", "serve", "buy_fuel", "buy_pump", "upgrade_canopy",
	"hire_attendant", "hire_cashier", "hire_supplier",
]


static func new_state(level: Dictionary) -> Dictionary:
	var start_pumps := int(level["starting_pumps"])
	var pump_state: Array = []
	var pump_progress: Array = []
	var pump_work_tick: Array = []
	for _i in start_pumps:
		pump_state.append(-1)
		pump_progress.append(0)
		pump_work_tick.append(-1)
	return {
		"tick": 0,
		"money": int(level["starting_money"]),
		"earned": 0,
		"pumps": start_pumps,
		"pump_state": pump_state,
		"pump_progress": pump_progress,
		"pump_work_tick": pump_work_tick,
		"queue": 0,
		"arrival_timer": int(level["first_arrival_ticks"]),
		"fuel": int(level["starting_fuel"]),
		"canopy_level": 0,
		"attendant_hired": false,
		"attendant_timer": 0,
		"cashier_hired": false,
		"cashier_timer": 0,
		"supplier_hired": false,
		"cars_spawned": 0,
		"cars_loaded": 0,
		"cars_filled": 0,
		"cars_paid": 0,
		"fill_works": 0,
		"pumps_bought": 0,
		"canopy_upgrades_bought": 0,
		"fuel_batches_bought": 0,
	}


## Exact price of pump number `n` (0-based) for `base_cost` with the 1.25
## growth: ceil(base * 1.25^n).
static func pump_cost(base_cost: int, n: int) -> int:
	return TycoonMath.cost_growth(base_cost, n)


static func clone_state(state: Dictionary) -> Dictionary:
	var out: Dictionary = state.duplicate()
	out["pump_state"] = (state["pump_state"] as Array).duplicate()
	out["pump_progress"] = (state["pump_progress"] as Array).duplicate()
	out["pump_work_tick"] = (state["pump_work_tick"] as Array).duplicate()
	return out


# --- effective capacities / prices -----------------------------------------

static func canopy_upgrade_count(level: Dictionary) -> int:
	return (level["canopy_upgrade_costs"] as Array).size()


static func max_pumps(level: Dictionary, state: Dictionary) -> int:
	return int(level["max_pumps"]) + int(state["canopy_level"]) * int(level["canopy_upgrade_pumps"])


static func queue_capacity(level: Dictionary, state: Dictionary) -> int:
	return int(level["queue_capacity"]) + int(state["canopy_level"]) * int(level["canopy_upgrade_queue"])


static func tank_capacity(level: Dictionary, state: Dictionary) -> int:
	return int(level["tank_capacity"]) + int(state["canopy_level"]) * int(level["canopy_upgrade_tank"])


## Price of the next pump, or -1 when the station is at its current pump cap.
static func next_pump_cost(level: Dictionary, state: Dictionary) -> int:
	var owned := int(state["pumps"])
	if owned < 0 or owned >= max_pumps(level, state):
		return -1
	var costs: Array = level["pump_costs"]
	if owned >= costs.size():
		return -1
	return int(costs[owned])


## Price of the next canopy upgrade, or -1 when fully expanded.
static func next_canopy_upgrade_cost(level: Dictionary, state: Dictionary) -> int:
	var costs: Array = level["canopy_upgrade_costs"]
	var lvl := int(state["canopy_level"])
	if lvl < 0 or lvl >= costs.size():
		return -1
	return int(costs[lvl])


# --- actions ---------------------------------------------------------------

## Apply one player action. Mutates `state` only when the action is valid.
## Returns true if it was applied, false if it was rejected (no-op).
static func apply_action(level: Dictionary, state: Dictionary, action: String, arg: int = 0) -> bool:
	match action:
		"load_pump":
			var pumps := int(state["pumps"])
			if arg < 0 or arg >= pumps:
				return false
			if int((state["pump_state"] as Array)[arg]) >= 0:
				return false
			if int(state["queue"]) <= 0:
				return false
			if int(state["fuel"]) <= 0:
				return false
			state["queue"] = int(state["queue"]) - 1
			state["fuel"] = int(state["fuel"]) - 1
			(state["pump_state"] as Array)[arg] = 0
			(state["pump_progress"] as Array)[arg] = 0
			(state["pump_work_tick"] as Array)[arg] = -1
			state["cars_loaded"] = int(state["cars_loaded"]) + 1
			return true
		"fill":
			var pumps_f := int(state["pumps"])
			if arg < 0 or arg >= pumps_f:
				return false
			var states: Array = state["pump_state"]
			if int(states[arg]) != 0:
				return false
			var work_ticks: Array = state["pump_work_tick"]
			if int(work_ticks[arg]) == int(state["tick"]):
				return false
			work_ticks[arg] = int(state["tick"])
			var progress: Array = state["pump_progress"]
			var p := int(progress[arg]) + 1
			state["fill_works"] = int(state["fill_works"]) + 1
			if p >= int(level["service_ticks"]):
				progress[arg] = 0
				states[arg] = 1
				state["cars_filled"] = int(state["cars_filled"]) + 1
			else:
				progress[arg] = p
			return true
		"serve":
			var pumps_s := int(state["pumps"])
			if arg < 0 or arg >= pumps_s:
				return false
			var states_s: Array = state["pump_state"]
			if int(states_s[arg]) != 1:
				return false
			var amount := int(level["fuel_value"])
			if bool(state["cashier_hired"]):
				amount += int(level["cashier_bonus"])
			state["money"] = int(state["money"]) + amount
			state["earned"] = int(state["earned"]) + amount
			state["cars_paid"] = int(state["cars_paid"]) + 1
			states_s[arg] = -1
			(state["pump_progress"] as Array)[arg] = 0
			(state["pump_work_tick"] as Array)[arg] = -1
			return true
		"buy_fuel":
			var cap := tank_capacity(level, state)
			if int(state["fuel"]) >= cap:
				return false
			var batch_cost := int(level["fuel_batch_cost"])
			if int(state["money"]) < batch_cost:
				return false
			state["money"] = int(state["money"]) - batch_cost
			state["fuel"] = mini(cap, int(state["fuel"]) + int(level["fuel_batch_size"]))
			state["fuel_batches_bought"] = int(state["fuel_batches_bought"]) + 1
			return true
		"buy_pump":
			var cost := next_pump_cost(level, state)
			if cost < 0 or int(state["money"]) < cost:
				return false
			state["money"] = int(state["money"]) - cost
			state["pumps"] = int(state["pumps"]) + 1
			(state["pump_state"] as Array).append(-1)
			(state["pump_progress"] as Array).append(0)
			(state["pump_work_tick"] as Array).append(-1)
			state["pumps_bought"] = int(state["pumps_bought"]) + 1
			return true
		"upgrade_canopy":
			var cost_c := next_canopy_upgrade_cost(level, state)
			if cost_c < 0 or int(state["money"]) < cost_c:
				return false
			state["money"] = int(state["money"]) - cost_c
			state["canopy_level"] = int(state["canopy_level"]) + 1
			state["canopy_upgrades_bought"] = int(state["canopy_upgrades_bought"]) + 1
			return true
		"hire_attendant":
			if bool(state["attendant_hired"]):
				return false
			var a_cost := int(level["attendant_cost"])
			if int(state["money"]) < a_cost:
				return false
			state["money"] = int(state["money"]) - a_cost
			state["attendant_hired"] = true
			state["attendant_timer"] = int(level["attendant_ticks"])
			return true
		"hire_cashier":
			if bool(state["cashier_hired"]):
				return false
			var c_cost := int(level["cashier_cost"])
			if int(state["money"]) < c_cost:
				return false
			state["money"] = int(state["money"]) - c_cost
			state["cashier_hired"] = true
			state["cashier_timer"] = int(level["cashier_ticks"])
			return true
		"hire_supplier":
			if bool(state["supplier_hired"]):
				return false
			var s_cost := int(level["supplier_cost"])
			if int(state["money"]) < s_cost:
				return false
			state["money"] = int(state["money"]) - s_cost
			state["supplier_hired"] = true
			return true
	return false


# --- simulation ------------------------------------------------------------

## Advance the simulation one tick. `actions` is an ordered Array of
## `[action, arg]` pairs applied before supplier restock, arrivals and helper
## automation. Mutates `state`.
static func step(level: Dictionary, state: Dictionary, actions: Array = []) -> void:
	# 1. Player actions.
	for a in actions:
		var pair: Array = a
		var arg := int(pair[1]) if pair.size() > 1 else 0
		apply_action(level, state, str(pair[0]), arg)

	# 2. Supplier: automatically buys a fuel batch when the tank is low.
	if bool(state["supplier_hired"]) and int(state["fuel"]) <= int(level["fuel_restock_at"]) \
			and int(state["money"]) >= int(level["fuel_batch_cost"]) \
			and int(state["fuel"]) < tank_capacity(level, state):
		_buy_fuel(level, state)

	# 3. A new car arrives into the queue when there is room.
	state["arrival_timer"] = int(state["arrival_timer"]) - 1
	if int(state["arrival_timer"]) <= 0:
		state["arrival_timer"] = int(level["arrival_ticks"])
		if int(state["queue"]) < queue_capacity(level, state):
			state["queue"] = int(state["queue"]) + 1
			state["cars_spawned"] = int(state["cars_spawned"]) + 1

	# 4. Attendant: auto-loads queued cars into every empty pump and works a
	# filling pump on its interval (never the same pump already worked this tick).
	if bool(state["attendant_hired"]):
		for i in int(state["pumps"]):
			if int((state["pump_state"] as Array)[i]) < 0 and int(state["queue"]) > 0 and int(state["fuel"]) > 0:
				apply_action(level, state, "load_pump", i)
		if int(state["attendant_timer"]) > 0:
			state["attendant_timer"] = int(state["attendant_timer"]) - 1
		if int(state["attendant_timer"]) == 0:
			for i in int(state["pumps"]):
				if int((state["pump_state"] as Array)[i]) == 0 \
						and int((state["pump_work_tick"] as Array)[i]) != int(state["tick"]):
					if apply_action(level, state, "fill", i):
						state["attendant_timer"] = int(level["attendant_ticks"])
					break

	# 5. Cashier: auto-serves a full pump on its interval (with kiosk bonus).
	if bool(state["cashier_hired"]):
		if int(state["cashier_timer"]) > 0:
			state["cashier_timer"] = int(state["cashier_timer"]) - 1
		if int(state["cashier_timer"]) == 0:
			for i in int(state["pumps"]):
				if int((state["pump_state"] as Array)[i]) == 1:
					if apply_action(level, state, "serve", i):
						state["cashier_timer"] = int(level["cashier_ticks"])
					break

	# 6. Tick counter.
	state["tick"] = int(state["tick"]) + 1


static func _buy_fuel(level: Dictionary, state: Dictionary) -> void:
	state["money"] = int(state["money"]) - int(level["fuel_batch_cost"])
	state["fuel"] = mini(tank_capacity(level, state), int(state["fuel"]) + int(level["fuel_batch_size"]))
	state["fuel_batches_bought"] = int(state["fuel_batches_bought"]) + 1


# --- win / stuck -----------------------------------------------------------

static func is_won(level: Dictionary, state: Dictionary) -> bool:
	return int(state["earned"]) >= int(level["goal_coins"])


## True when no future money can ever be earned: no pump holds an active or
## payable car, and there is no fuel (nor coins for a fuel batch) to serve the
## queue or future arrivals.
static func is_stuck(level: Dictionary, state: Dictionary) -> bool:
	if is_won(level, state):
		return false
	if int(state["pumps"]) <= 0:
		var cost := next_pump_cost(level, state)
		return cost < 0 or int(state["money"]) < cost
	for st in (state["pump_state"] as Array):
		if int(st) >= 0:
			return false
	if queue_capacity(level, state) <= 0 and int(state["queue"]) == 0:
		return true
	if int(state["fuel"]) > 0:
		return false
	if int(state["fuel"]) >= tank_capacity(level, state):
		return true
	return int(state["money"]) < int(level["fuel_batch_cost"])
