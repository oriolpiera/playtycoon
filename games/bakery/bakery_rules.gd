class_name BakeryRules
extends RefCounted
## Pure rules for Bakery Tycoon.
## A deterministic 100 ms tick simulation of two-stage bread making:
## portioned dough is loaded into proofing trays and proofs on a timer, the
## proofed trays are moved into ovens (bake timer), baked loaves are collected
## into display baskets and sold for coins. The player also buys dough bags,
## ovens, proofing capacity, automations (baker/packer/cashier) and bakery
## upgrades. Winning means reaching `goal_coins` in cumulative gross revenue
## (`earned`); the run can deadlock economically when the bakery has no dough,
## no coins for a dough bag and nothing left in the pipeline to sell (stuck).
##
## `state` is a plain Dictionary mutated in place by `apply_action`/`step`.

const GAME_ID := "bakery"
const ACTIONS := [
	"prep_tray", "move_to_oven", "collect_bread", "sell", "buy_dough",
	"buy_oven", "buy_proof", "upgrade_bakery", "hire_baker", "hire_packer",
	"hire_cashier",
]


static func new_state(level: Dictionary) -> Dictionary:
	var start_ovens := int(level["starting_ovens"])
	var oven_timers: Array = []
	for _i in start_ovens:
		oven_timers.append(0)
	var start_proof := int(level["starting_proof"])
	var proof_timers: Array = []
	for _i in start_proof:
		proof_timers.append(0)
	return {
		"tick": 0,
		"money": int(level["starting_money"]),
		"earned": 0,
		"dough": int(level["starting_dough"]),
		"proof_slots": start_proof,
		"proof_timers": proof_timers,
		"proofed": [],
		"ovens": start_ovens,
		"oven_timers": oven_timers,
		"baked": [],
		"baskets": 0,
		"bakery_level": 0,
		"baker_hired": false,
		"baker_timer": 0,
		"packer_hired": false,
		"packer_timer": 0,
		"cashier_hired": false,
		"cashier_timer": 0,
		"trays_prepped": 0,
		"trays_moved": 0,
		"loaves_baked": 0,
		"loaves_collected": 0,
		"bread_sold": 0,
		"ovens_bought": 0,
		"proof_bought": 0,
		"dough_batches_bought": 0,
	}


## Exact price of oven number `n` (0-based) for `base_cost` with 1.25 growth.
static func oven_cost(base_cost: int, n: int) -> int:
	return TycoonMath.cost_growth(base_cost, n)


## Exact price of proof-slot number `n` (0-based) for `base_cost` with 1.25 growth.
static func proof_cost(base_cost: int, n: int) -> int:
	return TycoonMath.cost_growth(base_cost, n)


## Derived price of the packer helper from the baker price.
static func packer_cost(level: Dictionary) -> int:
	return TycoonMath.round5(float(int(level["baker_cost"])) * 1.4)


static func clone_state(state: Dictionary) -> Dictionary:
	var out: Dictionary = state.duplicate()
	out["proof_timers"] = (state["proof_timers"] as Array).duplicate()
	out["proofed"] = (state["proofed"] as Array).duplicate()
	out["oven_timers"] = (state["oven_timers"] as Array).duplicate()
	out["baked"] = (state["baked"] as Array).duplicate()
	return out


# --- effective capacities / prices -----------------------------------------

static func bakery_upgrade_count(level: Dictionary) -> int:
	return (level["bakery_upgrade_costs"] as Array).size()


static func display_capacity(level: Dictionary, state: Dictionary) -> int:
	return int(level["display_capacity"]) + int(state["bakery_level"]) * int(level["bakery_upgrade_slots"])


static func max_ovens(level: Dictionary, state: Dictionary) -> int:
	return int(level["max_ovens"]) + int(state["bakery_level"]) * int(level["bakery_upgrade_ovens"])


static func max_proof(level: Dictionary, state: Dictionary) -> int:
	return int(level["max_proof"]) + int(state["bakery_level"]) * int(level["bakery_upgrade_proof"])


## Price of the next bakery upgrade, or -1 when fully upgraded.
static func next_bakery_upgrade_cost(level: Dictionary, state: Dictionary) -> int:
	var costs: Array = level["bakery_upgrade_costs"]
	var lvl := int(state["bakery_level"])
	if lvl < 0 or lvl >= costs.size():
		return -1
	return int(costs[lvl])


## Price of the next oven, or -1 when at the current oven cap.
static func next_oven_cost(level: Dictionary, state: Dictionary) -> int:
	var owned := int(state["ovens"])
	if owned >= max_ovens(level, state):
		return -1
	var costs: Array = level["oven_costs"]
	if owned < 0 or owned >= costs.size():
		return -1
	return int(costs[owned])


## Price of the next proofing slot, or -1 when at the current proof cap.
static func next_proof_cost(level: Dictionary, state: Dictionary) -> int:
	var owned := int(state["proof_slots"])
	if owned >= max_proof(level, state):
		return -1
	var costs: Array = level["proof_costs"]
	if owned < 0 or owned >= costs.size():
		return -1
	return int(costs[owned])


## First empty proof slot (timer 0 and not proofed), or -1 when full.
static func first_free_proof_slot(state: Dictionary) -> int:
	var timers: Array = state["proof_timers"]
	var proofed: Array = state["proofed"]
	for i in timers.size():
		if int(timers[i]) == 0 and not proofed.has(i):
			return i
	return -1


## First free oven (timer 0 and no baked loaf waiting), or -1 when busy.
static func first_free_oven(state: Dictionary) -> int:
	var timers: Array = state["oven_timers"]
	var baked: Array = state["baked"]
	for i in timers.size():
		if int(timers[i]) == 0 and not baked.has(i):
			return i
	return -1


# --- actions ---------------------------------------------------------------

## Apply one player action. Mutates `state` only when the action is valid.
## Returns true if it was applied, false if it was rejected (no-op).
static func apply_action(level: Dictionary, state: Dictionary, action: String, arg: int = 0) -> bool:
	match action:
		"prep_tray":
			if int(state["dough"]) <= 0:
				return false
			var slot := first_free_proof_slot(state)
			if slot < 0:
				return false
			state["dough"] = int(state["dough"]) - 1
			(state["proof_timers"] as Array)[slot] = int(level["proof_ticks"])
			state["trays_prepped"] = int(state["trays_prepped"]) + 1
			return true
		"move_to_oven":
			var proofed: Array = state["proofed"]
			if proofed.is_empty():
				return false
			var oven := first_free_oven(state)
			if oven < 0:
				return false
			var proof_slot := int(proofed[0])
			proofed.remove_at(0)
			(state["proof_timers"] as Array)[proof_slot] = 0
			(state["oven_timers"] as Array)[oven] = int(level["bake_ticks"])
			state["trays_moved"] = int(state["trays_moved"]) + 1
			return true
		"collect_bread":
			var baked: Array = state["baked"]
			if baked.is_empty():
				return false
			if int(state["baskets"]) >= display_capacity(level, state):
				return false
			var oven_idx := int(baked[0])
			baked.remove_at(0)
			(state["oven_timers"] as Array)[oven_idx] = 0
			state["baskets"] = int(state["baskets"]) + 1
			state["loaves_collected"] = int(state["loaves_collected"]) + 1
			return true
		"sell":
			var baskets := int(state["baskets"])
			if baskets <= 0:
				return false
			var amount := baskets * int(level["bread_value"])
			state["money"] = int(state["money"]) + amount
			state["earned"] = int(state["earned"]) + amount
			state["bread_sold"] = int(state["bread_sold"]) + baskets
			state["baskets"] = 0
			return true
		"buy_dough":
			var batch_cost := int(level["dough_bag_cost"])
			if int(state["money"]) < batch_cost:
				return false
			state["money"] = int(state["money"]) - batch_cost
			state["dough"] = int(state["dough"]) + int(level["dough_bag_size"])
			state["dough_batches_bought"] = int(state["dough_batches_bought"]) + 1
			return true
		"buy_oven":
			var cost := next_oven_cost(level, state)
			if cost < 0 or int(state["money"]) < cost:
				return false
			state["money"] = int(state["money"]) - cost
			state["ovens"] = int(state["ovens"]) + 1
			(state["oven_timers"] as Array).append(0)
			state["ovens_bought"] = int(state["ovens_bought"]) + 1
			return true
		"buy_proof":
			var proof_cost_value := next_proof_cost(level, state)
			if proof_cost_value < 0 or int(state["money"]) < proof_cost_value:
				return false
			state["money"] = int(state["money"]) - proof_cost_value
			state["proof_slots"] = int(state["proof_slots"]) + 1
			(state["proof_timers"] as Array).append(0)
			state["proof_bought"] = int(state["proof_bought"]) + 1
			return true
		"upgrade_bakery":
			var upgrade_cost := next_bakery_upgrade_cost(level, state)
			if upgrade_cost < 0 or int(state["money"]) < upgrade_cost:
				return false
			state["money"] = int(state["money"]) - upgrade_cost
			state["bakery_level"] = int(state["bakery_level"]) + 1
			return true
		"hire_baker":
			if bool(state["baker_hired"]):
				return false
			var baker_cost_value := int(level["baker_cost"])
			if int(state["money"]) < baker_cost_value:
				return false
			state["money"] = int(state["money"]) - baker_cost_value
			state["baker_hired"] = true
			state["baker_timer"] = int(level["baker_ticks"])
			return true
		"hire_packer":
			if bool(state["packer_hired"]):
				return false
			var packer_cost_value := packer_cost(level)
			if int(state["money"]) < packer_cost_value:
				return false
			state["money"] = int(state["money"]) - packer_cost_value
			state["packer_hired"] = true
			state["packer_timer"] = int(level["packer_ticks"])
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

	# 2. Proofing trays rise on their timer, becoming ready to bake.
	var proof_timers: Array = state["proof_timers"]
	var proofed: Array = state["proofed"]
	for i in proof_timers.size():
		if int(proof_timers[i]) > 0:
			proof_timers[i] = int(proof_timers[i]) - 1
			if int(proof_timers[i]) == 0 and not proofed.has(i):
				proofed.append(i)
	proofed.sort()

	# 3. Ovens bake loaves on their timer, leaving them ready to collect.
	var oven_timers: Array = state["oven_timers"]
	var baked: Array = state["baked"]
	for i in oven_timers.size():
		if int(oven_timers[i]) > 0:
			oven_timers[i] = int(oven_timers[i]) - 1
			if int(oven_timers[i]) == 0 and not baked.has(i):
				baked.append(i)
				state["loaves_baked"] = int(state["loaves_baked"]) + 1
	baked.sort()

	# 4. Baker: moves proofed trays to free ovens, otherwise preps trays, and
	#    restocks dough bags when low (like the pizzeria gardener).
	if bool(state["baker_hired"]):
		if int(state["baker_timer"]) > 0:
			state["baker_timer"] = int(state["baker_timer"]) - 1
		if int(state["baker_timer"]) == 0:
			var acted := false
			if not (state["proofed"] as Array).is_empty() and first_free_oven(state) >= 0:
				acted = apply_action(level, state, "move_to_oven")
			elif int(state["dough"]) > 0 and first_free_proof_slot(state) >= 0:
				acted = apply_action(level, state, "prep_tray")
			if acted:
				state["baker_timer"] = int(level["baker_ticks"])
		if int(state["dough"]) <= int(level["dough_restock_at"]) \
				and int(state["money"]) >= int(level["dough_bag_cost"]):
			_restock_dough(state, level)

	# 5. Packer: moves baked loaves from ovens into the display baskets.
	if bool(state["packer_hired"]):
		if int(state["packer_timer"]) > 0:
			state["packer_timer"] = int(state["packer_timer"]) - 1
		if int(state["packer_timer"]) == 0 and not (state["baked"] as Array).is_empty() \
				and int(state["baskets"]) < display_capacity(level, state):
			if apply_action(level, state, "collect_bread"):
				state["packer_timer"] = int(level["packer_ticks"])

	# 6. Cashier: sells the display baskets.
	if bool(state["cashier_hired"]):
		if int(state["cashier_timer"]) > 0:
			state["cashier_timer"] = int(state["cashier_timer"]) - 1
		if int(state["cashier_timer"]) == 0 and int(state["baskets"]) > 0:
			_sell_baskets(level, state)
			state["cashier_timer"] = int(level["cashier_ticks"])

	# 7. Tick counter.
	state["tick"] = int(state["tick"]) + 1


static func _restock_dough(state: Dictionary, level: Dictionary) -> void:
	state["money"] = int(state["money"]) - int(level["dough_bag_cost"])
	state["dough"] = int(state["dough"]) + int(level["dough_bag_size"])
	state["dough_batches_bought"] = int(state["dough_batches_bought"]) + 1


static func _sell_baskets(level: Dictionary, state: Dictionary) -> void:
	var baskets := int(state["baskets"])
	var amount := baskets * int(level["bread_value"])
	state["money"] = int(state["money"]) + amount
	state["earned"] = int(state["earned"]) + amount
	state["bread_sold"] = int(state["bread_sold"]) + baskets
	state["baskets"] = 0


# --- win / stuck -----------------------------------------------------------

static func is_won(level: Dictionary, state: Dictionary) -> bool:
	return int(state["earned"]) >= int(level["goal_coins"])


## True when no future money can ever be earned:
##  (a) the bakery still has a loaf in any stage/display to sell, or dough to
##      feed the pipeline, or coin for a dough bag; or
##  (b) there are ovens but no dough, no coin for a dough bag and an empty
##      pipeline; or no ovens and no coin to buy the first one.
static func is_stuck(level: Dictionary, state: Dictionary) -> bool:
	if is_won(level, state):
		return false
	if int(state["baskets"]) > 0:
		return false
	if not (state["baked"] as Array).is_empty() or not (state["proofed"] as Array).is_empty():
		return false
	for t in (state["proof_timers"] as Array):
		if int(t) > 0:
			return false
	for t in (state["oven_timers"] as Array):
		if int(t) > 0:
			return false
	if int(state["ovens"]) > 0:
		if int(state["dough"]) > 0:
			return false
		return int(state["money"]) < int(level["dough_bag_cost"])
	var costs: Array = level["oven_costs"]
	if costs.is_empty():
		return true
	return int(state["money"]) < int(costs[0])
