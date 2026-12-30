class_name LaundryRules
extends RefCounted
## Pure rules for Laundry Tycoon.
## A deterministic 100 ms tick simulation of the laundry chain:
##   dirty drop-off (free, renewable) -> washer (wash timer, consumes soap)
##   -> wet laundry moved into a dryer (dry timer) -> dry laundry folded at the
##   folding table (limited folded-stack capacity) -> sold for coins.
## The player also buys soap bags, washers, laundry upgrades (extra dryer
## slots, folded-stack capacity and carry capacity in the movement game) and
## automations (picker, runner, folder, cashier). Winning means reaching
## `goal_coins` in cumulative gross revenue (`earned`); the run deadlocks
## economically when there is no soap, no coin for a soap bag and nothing left
## in the pipeline to fold/sell (stuck).
##
## `state` is a plain Dictionary mutated in place by `apply_action`/`step`.

const GAME_ID := "laundry"
const ACTIONS := [
	"load_washer", "move_to_dryer", "fold_dry", "sell", "buy_soap",
	"buy_washer", "upgrade_laundry", "hire_picker", "hire_runner",
	"hire_folder", "hire_cashier",
]


static func new_state(level: Dictionary) -> Dictionary:
	var start_washers := int(level["starting_washers"])
	var wash_timers: Array = []
	for _i in start_washers:
		wash_timers.append(0)
	var start_dryers := int(level["starting_dryers"])
	var dry_timers: Array = []
	for _i in start_dryers:
		dry_timers.append(0)
	return {
		"tick": 0,
		"money": int(level["starting_money"]),
		"earned": 0,
		"soap": int(level["starting_soap"]),
		"washers": start_washers,
		"wash_timers": wash_timers,
		"washed": [],
		"dryers": start_dryers,
		"dry_timers": dry_timers,
		"dried": [],
		"folded": 0,
		"laundry_level": 0,
		"picker_hired": false,
		"picker_timer": 0,
		"runner_hired": false,
		"runner_timer": 0,
		"folder_hired": false,
		"folder_timer": 0,
		"cashier_hired": false,
		"cashier_timer": 0,
		"loads_started": 0,
		"loads_washed": 0,
		"loads_dried": 0,
		"loads_folded": 0,
		"items_sold": 0,
		"washers_bought": 0,
		"soap_batches_bought": 0,
	}


## Exact price of washer number `n` (0-based) for `base_cost` with 1.25 growth.
static func washer_cost(base_cost: int, n: int) -> int:
	return TycoonMath.cost_growth(base_cost, n)


## Derived price of the runner helper from the picker price.
static func runner_cost(level: Dictionary) -> int:
	return TycoonMath.round5(float(int(level["picker_cost"])) * 1.4)


## Derived price of the folder helper from the picker price.
static func folder_cost(level: Dictionary) -> int:
	return TycoonMath.round5(float(int(level["picker_cost"])) * 1.2)


static func clone_state(state: Dictionary) -> Dictionary:
	var out: Dictionary = state.duplicate()
	out["wash_timers"] = (state["wash_timers"] as Array).duplicate()
	out["washed"] = (state["washed"] as Array).duplicate()
	out["dry_timers"] = (state["dry_timers"] as Array).duplicate()
	out["dried"] = (state["dried"] as Array).duplicate()
	return out


# --- effective capacities / prices -----------------------------------------

static func laundry_upgrade_count(level: Dictionary) -> int:
	return (level["laundry_upgrade_costs"] as Array).size()


static func max_washers(level: Dictionary, state: Dictionary) -> int:
	return int(level["max_washers"]) + int(state["laundry_level"]) * int(level["laundry_upgrade_washers"])


static func display_capacity(level: Dictionary, state: Dictionary) -> int:
	return int(level["display_capacity"]) + int(state["laundry_level"]) * int(level["laundry_upgrade_slots"])


## Price of the next washer, or -1 when at the current washer cap.
static func next_washer_cost(level: Dictionary, state: Dictionary) -> int:
	var owned := int(state["washers"])
	if owned >= max_washers(level, state):
		return -1
	var costs: Array = level["washer_costs"]
	if owned < 0 or owned >= costs.size():
		return -1
	return int(costs[owned])


## Price of the next laundry upgrade, or -1 when fully upgraded.
static func next_laundry_upgrade_cost(level: Dictionary, state: Dictionary) -> int:
	var costs: Array = level["laundry_upgrade_costs"]
	var lvl := int(state["laundry_level"])
	if lvl < 0 or lvl >= costs.size():
		return -1
	return int(costs[lvl])


## First washer that is idle (timer 0 and no wet laundry waiting on it).
static func first_free_washer(state: Dictionary) -> int:
	var timers: Array = state["wash_timers"]
	var washed: Array = state["washed"]
	for i in timers.size():
		if int(timers[i]) == 0 and not washed.has(i):
			return i
	return -1


## First dryer that is idle (timer 0 and no dry laundry waiting inside).
static func first_free_dryer(state: Dictionary) -> int:
	var timers: Array = state["dry_timers"]
	var dried: Array = state["dried"]
	for i in timers.size():
		if int(timers[i]) == 0 and not dried.has(i):
			return i
	return -1


# --- actions ---------------------------------------------------------------

## Apply one player action. Mutates `state` only when the action is valid.
## Returns true if it was applied, false if it was rejected (no-op).
static func apply_action(level: Dictionary, state: Dictionary, action: String, arg: int = 0) -> bool:
	match action:
		"load_washer":
			if int(state["soap"]) <= 0:
				return false
			var slot := first_free_washer(state)
			if slot < 0:
				return false
			state["soap"] = int(state["soap"]) - 1
			(state["wash_timers"] as Array)[slot] = int(level["wash_ticks"])
			state["loads_started"] = int(state["loads_started"]) + 1
			return true
		"move_to_dryer":
			var washed: Array = state["washed"]
			if washed.is_empty():
				return false
			var dryer := first_free_dryer(state)
			if dryer < 0:
				return false
			var washer_idx := int(washed[0])
			washed.remove_at(0)
			(state["wash_timers"] as Array)[washer_idx] = 0
			(state["dry_timers"] as Array)[dryer] = int(level["dry_ticks"])
			return true
		"fold_dry":
			var dried: Array = state["dried"]
			if dried.is_empty():
				return false
			if int(state["folded"]) >= display_capacity(level, state):
				return false
			var dryer_idx := int(dried[0])
			dried.remove_at(0)
			(state["dry_timers"] as Array)[dryer_idx] = 0
			state["folded"] = int(state["folded"]) + 1
			state["loads_folded"] = int(state["loads_folded"]) + 1
			return true
		"sell":
			var folded := int(state["folded"])
			if folded <= 0:
				return false
			var amount := folded * int(level["laundry_value"])
			state["money"] = int(state["money"]) + amount
			state["earned"] = int(state["earned"]) + amount
			state["items_sold"] = int(state["items_sold"]) + folded
			state["folded"] = 0
			return true
		"buy_soap":
			var bag_cost := int(level["soap_bag_cost"])
			if int(state["money"]) < bag_cost:
				return false
			state["money"] = int(state["money"]) - bag_cost
			state["soap"] = int(state["soap"]) + int(level["soap_bag_size"])
			state["soap_batches_bought"] = int(state["soap_batches_bought"]) + 1
			return true
		"buy_washer":
			var cost := next_washer_cost(level, state)
			if cost < 0 or int(state["money"]) < cost:
				return false
			state["money"] = int(state["money"]) - cost
			state["washers"] = int(state["washers"]) + 1
			(state["wash_timers"] as Array).append(0)
			state["washers_bought"] = int(state["washers_bought"]) + 1
			return true
		"upgrade_laundry":
			var upgrade_cost := next_laundry_upgrade_cost(level, state)
			if upgrade_cost < 0 or int(state["money"]) < upgrade_cost:
				return false
			state["money"] = int(state["money"]) - upgrade_cost
			state["laundry_level"] = int(state["laundry_level"]) + 1
			var added_dryers := int(level["laundry_upgrade_dryers"])
			for _i in added_dryers:
				state["dryers"] = int(state["dryers"]) + 1
				(state["dry_timers"] as Array).append(0)
			return true
		"hire_picker":
			if bool(state["picker_hired"]):
				return false
			var picker_cost_value := int(level["picker_cost"])
			if int(state["money"]) < picker_cost_value:
				return false
			state["money"] = int(state["money"]) - picker_cost_value
			state["picker_hired"] = true
			state["picker_timer"] = int(level["picker_ticks"])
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
		"hire_folder":
			if bool(state["folder_hired"]):
				return false
			var folder_cost_value := folder_cost(level)
			if int(state["money"]) < folder_cost_value:
				return false
			state["money"] = int(state["money"]) - folder_cost_value
			state["folder_hired"] = true
			state["folder_timer"] = int(level["folder_ticks"])
			return true
		"hire_cashier":
			if bool(state["cashier_hired"]):
				return false
			var cashier_cost_value := int(level["cashier_cost"])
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

	# 2. Washers run their wash timer, then hold wet laundry until moved.
	var wash_timers: Array = state["wash_timers"]
	var washed: Array = state["washed"]
	for i in wash_timers.size():
		if int(wash_timers[i]) > 0:
			wash_timers[i] = int(wash_timers[i]) - 1
			if int(wash_timers[i]) == 0 and not washed.has(i):
				washed.append(i)
				state["loads_washed"] = int(state["loads_washed"]) + 1
	washed.sort()

	# 3. Dryers run their dry timer, then hold dry laundry until folded.
	var dry_timers: Array = state["dry_timers"]
	var dried: Array = state["dried"]
	for i in dry_timers.size():
		if int(dry_timers[i]) > 0:
			dry_timers[i] = int(dry_timers[i]) - 1
			if int(dry_timers[i]) == 0 and not dried.has(i):
				dried.append(i)
				state["loads_dried"] = int(state["loads_dried"]) + 1
	dried.sort()

	# 4. Picker: loads free washers from the renewable drop-off and restocks soap.
	if bool(state["picker_hired"]):
		if int(state["picker_timer"]) > 0:
			state["picker_timer"] = int(state["picker_timer"]) - 1
		if int(state["picker_timer"]) == 0 and first_free_washer(state) >= 0 and int(state["soap"]) > 0:
			if apply_action(level, state, "load_washer"):
				state["picker_timer"] = int(level["picker_ticks"])
		if int(state["soap"]) <= int(level["soap_restock_at"]) \
				and int(state["money"]) >= int(level["soap_bag_cost"]):
			_restock_soap(state, level)

	# 5. Runner: moves wet laundry from finished washers into free dryers.
	if bool(state["runner_hired"]):
		if int(state["runner_timer"]) > 0:
			state["runner_timer"] = int(state["runner_timer"]) - 1
		if int(state["runner_timer"]) == 0 and not (state["washed"] as Array).is_empty() \
				and first_free_dryer(state) >= 0:
			if apply_action(level, state, "move_to_dryer"):
				state["runner_timer"] = int(level["runner_ticks"])

	# 6. Folder: folds dry laundry into the folded stack.
	if bool(state["folder_hired"]):
		if int(state["folder_timer"]) > 0:
			state["folder_timer"] = int(state["folder_timer"]) - 1
		if int(state["folder_timer"]) == 0 and not (state["dried"] as Array).is_empty() \
				and int(state["folded"]) < display_capacity(level, state):
			if apply_action(level, state, "fold_dry"):
				state["folder_timer"] = int(level["folder_ticks"])

	# 7. Cashier: sells the folded stack.
	if bool(state["cashier_hired"]):
		if int(state["cashier_timer"]) > 0:
			state["cashier_timer"] = int(state["cashier_timer"]) - 1
		if int(state["cashier_timer"]) == 0 and int(state["folded"]) > 0:
			_sell_folded(level, state)
			state["cashier_timer"] = int(level["cashier_ticks"])

	# 8. Tick counter.
	state["tick"] = int(state["tick"]) + 1


static func _restock_soap(state: Dictionary, level: Dictionary) -> void:
	state["money"] = int(state["money"]) - int(level["soap_bag_cost"])
	state["soap"] = int(state["soap"]) + int(level["soap_bag_size"])
	state["soap_batches_bought"] = int(state["soap_batches_bought"]) + 1


static func _sell_folded(level: Dictionary, state: Dictionary) -> void:
	var folded := int(state["folded"])
	var amount := folded * int(level["laundry_value"])
	state["money"] = int(state["money"]) + amount
	state["earned"] = int(state["earned"]) + amount
	state["items_sold"] = int(state["items_sold"]) + folded
	state["folded"] = 0


# --- win / stuck -----------------------------------------------------------

static func is_won(level: Dictionary, state: Dictionary) -> bool:
	return int(state["earned"]) >= int(level["goal_coins"])


## True when no future money can ever be earned:
##  (a) laundry is still in the pipeline (washed, dried, folded or any timer);
##  (b) washers exist, there is no soap, no coin for a bag and an empty
##      pipeline; or
##  (c) there are no washers and no coin to buy the first one.
static func is_stuck(level: Dictionary, state: Dictionary) -> bool:
	if is_won(level, state):
		return false
	if int(state["folded"]) > 0:
		return false
	if not (state["washed"] as Array).is_empty() or not (state["dried"] as Array).is_empty():
		return false
	for t in (state["wash_timers"] as Array):
		if int(t) > 0:
			return false
	for t in (state["dry_timers"] as Array):
		if int(t) > 0:
			return false
	if int(state["washers"]) > 0:
		if int(state["soap"]) > 0:
			return false
		return int(state["money"]) < int(level["soap_bag_cost"])
	var costs: Array = level["washer_costs"]
	if costs.is_empty():
		return true
	return int(state["money"]) < int(costs[0])
