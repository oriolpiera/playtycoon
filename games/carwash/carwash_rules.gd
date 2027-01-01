class_name CarwashRules
extends RefCounted
## Pure rules for Car Wash Tycoon.
## A deterministic 100 ms tick simulation: cars arrive into a queue, are loaded
## into wash bays, and advance through four stages (pre-rinse, soap, rinse,
## polish). The player spends one action per tick loading a bay or working its
## current stage; a stage completes after `stage_ticks` work units and the final
## stage pays `car_value` (+ `polish_bonus` once the polish helper is hired).
## Players can buy bays (cost grows 1.25x) and hire one station helper per wash
## stage. The pre-rinse helper also auto-loads queued cars into empty bays; the
## polish helper also adds the payment bonus. Each hired helper works its own
## stage on one eligible bay per tick. Winning means reaching `goal_coins` in
## cumulative gross revenue (`earned`); stuck means owning no bays and being
## unable to buy one (or having no queue capacity and no active car).
##
## `state` is a plain Dictionary mutated in place by `apply_action`/`step`.

const GAME_ID := "carwash"
const STAGE_COUNT := 4
const HELPER_COUNT := 4
const PRE_RINSE := 0
const SOAP := 1
const RINSE := 2
const POLISH := 3
const ACTIONS := ["load_bay", "work", "buy_bay", "hire_helper"]


static func new_state(level: Dictionary) -> Dictionary:
	var start_bays := int(level["starting_bays"])
	var stages: Array = []
	var progress: Array = []
	var work_ticks: Array = []
	for _i in start_bays:
		stages.append(-1)
		progress.append(0)
		work_ticks.append(-1)
	return {
		"tick": 0,
		"money": int(level["starting_money"]),
		"earned": 0,
		"bays": start_bays,
		"bay_stage": stages,
		"bay_progress": progress,
		"bay_work_tick": work_ticks,
		"queue": 0,
		"arrival_timer": int(level["first_arrival_ticks"]),
		"helper_hired": [false, false, false, false],
		"helpers_hired": 0,
		"cars_spawned": 0,
		"cars_loaded": 0,
		"cars_washed": 0,
		"stage_works": 0,
		"bays_bought": 0,
	}


## Exact price of bay number `n` (0-based) for `base_cost` with the 1.25
## growth: ceil(base * 1.25^n).
static func bay_cost(base_cost: int, n: int) -> int:
	return TycoonMath.cost_growth(base_cost, n)


static func clone_state(state: Dictionary) -> Dictionary:
	var out: Dictionary = state.duplicate()
	out["bay_stage"] = (state["bay_stage"] as Array).duplicate()
	out["bay_progress"] = (state["bay_progress"] as Array).duplicate()
	out["bay_work_tick"] = (state["bay_work_tick"] as Array).duplicate()
	out["helper_hired"] = (state["helper_hired"] as Array).duplicate()
	return out


# --- effective capacities / prices -----------------------------------------

static func queue_capacity(level: Dictionary, _state: Dictionary) -> int:
	return int(level["queue_capacity"])


static func stage_ticks(level: Dictionary, _state: Dictionary) -> int:
	return maxi(1, int(level["stage_ticks"]))


static func max_bays(level: Dictionary, _state: Dictionary) -> int:
	return int(level["max_bays"])


## Price of the next bay, or -1 when the car wash is full.
static func next_bay_cost(level: Dictionary, state: Dictionary) -> int:
	var owned := int(state["bays"])
	if owned < 0 or owned >= max_bays(level, state):
		return -1
	var costs: Array = level["bay_costs"]
	if owned >= costs.size():
		return -1
	return int(costs[owned])


## Price of the helper for `stage` (0 pre-rinse, 1 soap, 2 rinse, 3 polish).
static func helper_cost(level: Dictionary, stage: int) -> int:
	if stage < 0 or stage >= HELPER_COUNT:
		return -1
	var costs: Array = level["helper_costs"]
	if stage >= costs.size():
		return -1
	return int(costs[stage])


# --- actions ---------------------------------------------------------------

## Apply one player action. Mutates `state` only when the action is valid.
## Returns true if it was applied, false if it was rejected (no-op).
static func apply_action(level: Dictionary, state: Dictionary, action: String, arg: int = 0) -> bool:
	match action:
		"load_bay":
			var bays := int(state["bays"])
			if arg < 0 or arg >= bays:
				return false
			var stages: Array = state["bay_stage"]
			if int(stages[arg]) >= 0:
				return false
			if int(state["queue"]) <= 0:
				return false
			state["queue"] = int(state["queue"]) - 1
			stages[arg] = 0
			(state["bay_progress"] as Array)[arg] = 0
			# Keep bay_work_tick so a bay that just finished and reloaded in the
			# same tick cannot be worked twice by a stage helper.
			state["cars_loaded"] = int(state["cars_loaded"]) + 1
			return true
		"work":
			var bays_w := int(state["bays"])
			if arg < 0 or arg >= bays_w:
				return false
			var stages_w: Array = state["bay_stage"]
			if int(stages_w[arg]) < 0:
				return false
			var work_ticks: Array = state["bay_work_tick"]
			if int(work_ticks[arg]) == int(state["tick"]):
				return false
			work_ticks[arg] = int(state["tick"])
			var progress: Array = state["bay_progress"]
			var p := int(progress[arg]) + 1
			state["stage_works"] = int(state["stage_works"]) + 1
			if p >= stage_ticks(level, state):
				progress[arg] = 0
				var next_stage := int(stages_w[arg]) + 1
				if next_stage >= STAGE_COUNT:
					_finish_car(level, state, arg)
				else:
					stages_w[arg] = next_stage
			else:
				progress[arg] = p
			return true
		"buy_bay":
			var cost := next_bay_cost(level, state)
			if cost < 0 or int(state["money"]) < cost:
				return false
			state["money"] = int(state["money"]) - cost
			state["bays"] = int(state["bays"]) + 1
			(state["bay_stage"] as Array).append(-1)
			(state["bay_progress"] as Array).append(0)
			(state["bay_work_tick"] as Array).append(-1)
			state["bays_bought"] = int(state["bays_bought"]) + 1
			return true
		"hire_helper":
			if arg < 0 or arg >= HELPER_COUNT:
				return false
			var hired: Array = state["helper_hired"]
			if bool(hired[arg]):
				return false
			var cost := helper_cost(level, arg)
			if cost < 0 or int(state["money"]) < cost:
				return false
			state["money"] = int(state["money"]) - cost
			hired[arg] = true
			state["helpers_hired"] = int(state["helpers_hired"]) + 1
			return true
	return false


# --- simulation ------------------------------------------------------------

## Advance the simulation one tick. `actions` is an ordered Array of
## `[action, arg]` pairs applied before arrivals and helper automation.
## Mutates `state`.
static func step(level: Dictionary, state: Dictionary, actions: Array = []) -> void:
	# 1. Player actions.
	for a in actions:
		var pair: Array = a
		var action := str(pair[0])
		var arg := int(pair[1]) if pair.size() > 1 else 0
		apply_action(level, state, action, arg)

	# 2. A new car arrives into the queue when there is room.
	state["arrival_timer"] = int(state["arrival_timer"]) - 1
	if int(state["arrival_timer"]) <= 0:
		state["arrival_timer"] = int(level["arrival_ticks"])
		if int(state["queue"]) < queue_capacity(level, state):
			state["queue"] = int(state["queue"]) + 1
			state["cars_spawned"] = int(state["cars_spawned"]) + 1

	# 3. Pre-rinse helper: auto-loads queued cars into every empty bay.
	var hired: Array = state["helper_hired"]
	if bool(hired[PRE_RINSE]):
		for i in int(state["bays"]):
			if int((state["bay_stage"] as Array)[i]) < 0 and int(state["queue"]) > 0:
				apply_action(level, state, "load_bay", i)

	# 4. Station helpers: each works one eligible bay at its own stage per tick.
	for h in HELPER_COUNT:
		if not bool(hired[h]):
			continue
		var stages: Array = state["bay_stage"]
		for i in int(state["bays"]):
			if int(stages[i]) != h:
				continue
			if int((state["bay_work_tick"] as Array)[i]) == int(state["tick"]):
				continue
			if apply_action(level, state, "work", i):
				break

	# 5. Tick counter.
	state["tick"] = int(state["tick"]) + 1


static func _finish_car(level: Dictionary, state: Dictionary, bay: int) -> void:
	var amount := int(level["car_value"])
	if bool((state["helper_hired"] as Array)[POLISH]):
		amount += int(level["polish_bonus"])
	state["money"] = int(state["money"]) + amount
	state["earned"] = int(state["earned"]) + amount
	state["cars_washed"] = int(state["cars_washed"]) + 1
	(state["bay_stage"] as Array)[bay] = -1
	(state["bay_progress"] as Array)[bay] = 0


# --- win / stuck -----------------------------------------------------------

static func is_won(level: Dictionary, state: Dictionary) -> bool:
	return int(state["earned"]) >= int(level["goal_coins"])


## True when no future money can ever be earned:
##  (a) there are no bays and the first bay is unaffordable/unavailable; or
##  (b) the queue has zero capacity, no car is waiting and no bay has a car.
static func is_stuck(level: Dictionary, state: Dictionary) -> bool:
	if is_won(level, state):
		return false
	if int(state["bays"]) <= 0:
		var cost := next_bay_cost(level, state)
		return cost < 0 or int(state["money"]) < cost
	if queue_capacity(level, state) <= 0 and int(state["queue"]) == 0:
		var stages: Array = state["bay_stage"]
		for i in int(state["bays"]):
			if int(stages[i]) >= 0:
				return false
		return true
	return false
