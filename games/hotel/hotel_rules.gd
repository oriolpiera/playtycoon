class_name HotelRules
extends RefCounted
## Pure rules for Hotel Tycoon.
## A deterministic 100 ms tick simulation: rooms prepare rentable keys on a
## timer (consuming supplies), the player collects keys into a key rack and
## rents rooms for coins, buys supplies, builds rooms, automations
## (housekeeper/receptionist) and hotel upgrades. Winning means reaching
## `goal_coins` in cumulative gross revenue (`earned`); the run can deadlock
## economically when the hotel has no supplies, no coins for a supplies batch
## and nothing left to rent (stuck).
##
## `state` is a plain Dictionary mutated in place by `apply_action`/`step`.

const GAME_ID := "hotel"
const ACTIONS := ["collect", "rent_room", "buy_supplies", "build_room", "upgrade_hotel", "hire_housekeeper", "hire_receptionist"]


static func new_state(level: Dictionary) -> Dictionary:
	var start_rooms := int(level["starting_rooms"])
	var timers: Array = []
	for _i in start_rooms:
		timers.append(int(level["clean_ticks"]))
	return {
		"tick": 0,
		"money": int(level["starting_money"]),
		"earned": 0,
		"rooms": start_rooms,
		"clean_timers": timers,
		"supplies": int(level["starting_supplies"]),
		"ready_rooms": [],
		"keys": 0,
		"hotel_level": 0,
		"housekeeper_hired": false,
		"housekeeper_timer": 0,
		"receptionist_hired": false,
		"receptionist_timer": 0,
		"rooms_prepared": 0,
		"keys_collected": 0,
		"rooms_rented": 0,
		"rooms_built": 0,
		"supplies_batches_bought": 0,
	}


## Exact price of room number `n` (0-based) for `base_cost` with the 1.25
## growth: ceil(base * 1.25^n).
static func room_cost(base_cost: int, n: int) -> int:
	return TycoonMath.cost_growth(base_cost, n)


static func clone_state(state: Dictionary) -> Dictionary:
	var out: Dictionary = state.duplicate()
	out["clean_timers"] = (state["clean_timers"] as Array).duplicate()
	out["ready_rooms"] = (state["ready_rooms"] as Array).duplicate()
	return out


# --- effective capacities / prices -----------------------------------------

static func hotel_upgrade_count(level: Dictionary) -> int:
	return (level["hotel_upgrade_costs"] as Array).size()


static func ready_slots(level: Dictionary, state: Dictionary) -> int:
	return int(level["ready_capacity"]) + int(state["hotel_level"]) * int(level["hotel_upgrade_slots"])


static func key_capacity(level: Dictionary, state: Dictionary) -> int:
	return int(level["key_capacity"]) + int(state["hotel_level"]) * int(level["hotel_upgrade_keys"])


static func max_rooms(level: Dictionary, state: Dictionary) -> int:
	return int(level["max_rooms"]) + int(state["hotel_level"]) * int(level["hotel_upgrade_rooms"])


## Price of the next hotel upgrade, or -1 when the hotel is fully upgraded.
static func next_hotel_upgrade_cost(level: Dictionary, state: Dictionary) -> int:
	var costs: Array = level["hotel_upgrade_costs"]
	var lvl := int(state["hotel_level"])
	if lvl < 0 or lvl >= costs.size():
		return -1
	return int(costs[lvl])


## Price of the next room, or -1 when the hotel is full.
static func next_room_cost(level: Dictionary, state: Dictionary) -> int:
	var owned := int(state["rooms"])
	if owned >= max_rooms(level, state):
		return -1
	var costs: Array = level["room_costs"]
	if owned < 0 or owned >= costs.size():
		return -1
	return int(costs[owned])


# --- actions ---------------------------------------------------------------

## Apply one player action. Mutates `state` only when the action is valid.
## Returns true if it was applied, false if it was rejected (no-op).
static func apply_action(level: Dictionary, state: Dictionary, action: String, arg: int = 0) -> bool:
	match action:
		"collect":
			if int(state["keys"]) >= key_capacity(level, state):
				return false
			var ready_arr: Array = state["ready_rooms"]
			var idx := ready_arr.find(arg)
			if idx < 0:
				return false
			ready_arr.remove_at(idx)
			state["keys"] = int(state["keys"]) + 1
			state["keys_collected"] = int(state["keys_collected"]) + 1
			return true
		"rent_room":
			var keys := int(state["keys"])
			if keys <= 0:
				return false
			var amount := keys * int(level["room_rate"])
			state["money"] = int(state["money"]) + amount
			state["earned"] = int(state["earned"]) + amount
			state["rooms_rented"] = int(state["rooms_rented"]) + keys
			state["keys"] = 0
			return true
		"buy_supplies":
			var batch_cost := int(level["supplies_bag_cost"])
			if int(state["money"]) < batch_cost:
				return false
			state["money"] = int(state["money"]) - batch_cost
			state["supplies"] = int(state["supplies"]) + int(level["supplies_bag_size"])
			state["supplies_batches_bought"] = int(state["supplies_batches_bought"]) + 1
			return true
		"build_room":
			var cost := next_room_cost(level, state)
			if cost < 0 or int(state["money"]) < cost:
				return false
			var owned := int(state["rooms"])
			state["money"] = int(state["money"]) - cost
			state["rooms"] = owned + 1
			(state["clean_timers"] as Array).append(int(level["clean_ticks"]))
			state["rooms_built"] = int(state["rooms_built"]) + 1
			return true
		"upgrade_hotel":
			var cost := next_hotel_upgrade_cost(level, state)
			if cost < 0 or int(state["money"]) < cost:
				return false
			state["money"] = int(state["money"]) - cost
			state["hotel_level"] = int(state["hotel_level"]) + 1
			return true
		"hire_housekeeper":
			if bool(state["housekeeper_hired"]):
				return false
			var cost := int(level["housekeeper_cost"])
			if int(state["money"]) < cost:
				return false
			state["money"] = int(state["money"]) - cost
			state["housekeeper_hired"] = true
			state["housekeeper_timer"] = int(level["housekeeper_ticks"])
			return true
		"hire_receptionist":
			if bool(state["receptionist_hired"]):
				return false
			var cost := int(level["receptionist_cost"])
			if int(state["money"]) < cost:
				return false
			state["money"] = int(state["money"]) - cost
			state["receptionist_hired"] = true
			state["receptionist_timer"] = int(level["receptionist_ticks"])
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

	# 2. Rooms prepare keys.
	var timers: Array = state["clean_timers"]
	var rooms := int(state["rooms"])
	var ready_arr: Array = state["ready_rooms"]
	var slots := ready_slots(level, state)
	var clean_ticks := int(level["clean_ticks"])
	for i in rooms:
		if int(timers[i]) > 0:
			timers[i] = int(timers[i]) - 1
		if int(timers[i]) == 0 and int(state["supplies"]) > 0:
			var slot := _lowest_free_slot(ready_arr, slots)
			if slot >= 0:
				state["supplies"] = int(state["supplies"]) - 1
				ready_arr.append(slot)
				ready_arr.sort()
				state["rooms_prepared"] = int(state["rooms_prepared"]) + 1
				timers[i] = clean_ticks

	# 3. Housekeeper: auto-collect and restock supplies.
	if bool(state["housekeeper_hired"]):
		if int(state["housekeeper_timer"]) > 0:
			state["housekeeper_timer"] = int(state["housekeeper_timer"]) - 1
		if int(state["housekeeper_timer"]) == 0 and not ready_arr.is_empty() and int(state["keys"]) < key_capacity(level, state):
			ready_arr.pop_front()
			state["keys"] = int(state["keys"]) + 1
			state["keys_collected"] = int(state["keys_collected"]) + 1
			state["housekeeper_timer"] = int(level["housekeeper_ticks"])
		if int(state["supplies"]) <= int(level["supplies_restock_at"]) and int(state["money"]) >= int(level["supplies_bag_cost"]):
			_restock(state, level)

	# 4. Receptionist: auto-rent the keys.
	if bool(state["receptionist_hired"]):
		if int(state["receptionist_timer"]) > 0:
			state["receptionist_timer"] = int(state["receptionist_timer"]) - 1
		if int(state["receptionist_timer"]) == 0 and int(state["keys"]) > 0:
			_rent_keys(level, state)
			state["receptionist_timer"] = int(level["receptionist_ticks"])

	# 5. Tick counter.
	state["tick"] = int(state["tick"]) + 1


static func _restock(state: Dictionary, level: Dictionary) -> void:
	state["money"] = int(state["money"]) - int(level["supplies_bag_cost"])
	state["supplies"] = int(state["supplies"]) + int(level["supplies_bag_size"])
	state["supplies_batches_bought"] = int(state["supplies_batches_bought"]) + 1


static func _rent_keys(level: Dictionary, state: Dictionary) -> void:
	var keys := int(state["keys"])
	var amount := keys * int(level["room_rate"])
	state["money"] = int(state["money"]) + amount
	state["earned"] = int(state["earned"]) + amount
	state["rooms_rented"] = int(state["rooms_rented"]) + keys
	state["keys"] = 0


static func _lowest_free_slot(occupied: Array, slots: int) -> int:
	for slot in slots:
		if not occupied.has(slot):
			return slot
	return -1


# --- win / stuck -----------------------------------------------------------

static func is_won(level: Dictionary, state: Dictionary) -> bool:
	return int(state["earned"]) >= int(level["goal_coins"])


## True when no future money can ever be earned:
##  (a) rooms exist, the hotel has no supplies, no coin for a batch and nothing
##      in ready_rooms or the key rack to rent; or
##  (b) there are no rooms and no coin to buy the first one.
static func is_stuck(level: Dictionary, state: Dictionary) -> bool:
	if is_won(level, state):
		return false
	if not (state["ready_rooms"] as Array).is_empty() or int(state["keys"]) > 0:
		return false
	if int(state["rooms"]) > 0:
		return int(state["supplies"]) == 0 and int(state["money"]) < int(level["supplies_bag_cost"])
	var costs: Array = level["room_costs"]
	if costs.is_empty():
		return true
	return int(state["money"]) < int(costs[0])
