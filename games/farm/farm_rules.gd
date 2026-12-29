class_name FarmRules
extends RefCounted
## Pure rules for Farm Tycoon.
## A deterministic 100 ms tick simulation: chickens lay eggs (consuming feed),
## the player collects eggs into a tray and sells them for coins, buys feed,
## chickens, automations (farmer/seller) and coop upgrades. Winning means
## reaching `goal_coins` in cumulative gross revenue (`earned`); the run can
## deadlock economically when the farm has no feed, no coins for a feed bag and
## nothing left to sell (stuck).
##
## `state` is a plain Dictionary mutated in place by `apply_action`/`step`.

const GAME_ID := "farm"
const ACTIONS := ["collect", "sell", "buy_feed", "buy_chicken", "upgrade_coop", "hire_farmer", "hire_seller"]


static func new_state(level: Dictionary) -> Dictionary:
	var start_chickens := int(level["starting_chickens"])
	var timers: Array = []
	for _i in start_chickens:
		timers.append(int(level["lay_ticks"]))
	return {
		"tick": 0,
		"money": int(level["starting_money"]),
		"earned": 0,
		"chickens": start_chickens,
		"lay_timers": timers,
		"feed": int(level["starting_feed"]),
		"ground": [],
		"tray": 0,
		"coop_level": 0,
		"farmer_hired": false,
		"farmer_timer": 0,
		"seller_hired": false,
		"seller_timer": 0,
		"eggs_laid": 0,
		"eggs_collected": 0,
		"eggs_sold": 0,
		"chickens_bought": 0,
		"feed_bags_bought": 0,
	}


## Exact price of chicken number `n` (0-based) for `base_cost` with the 1.25
## growth: ceil(base * 1.25^n) computed in integers as (base*5^n + 4^n - 1)/4^n.
@warning_ignore("integer_division")
static func chicken_cost(base_cost: int, n: int) -> int:
	var num := base_cost * _ipow(5, n)
	var den := _ipow(4, n)
	return int((num + den - 1) / den)


static func _ipow(base: int, exp: int) -> int:
	var out := 1
	for _i in exp:
		out *= base
	return out


static func clone_state(state: Dictionary) -> Dictionary:
	var out: Dictionary = state.duplicate()
	out["lay_timers"] = (state["lay_timers"] as Array).duplicate()
	out["ground"] = (state["ground"] as Array).duplicate()
	return out


# --- effective capacities / prices -----------------------------------------

static func coop_upgrade_count(level: Dictionary) -> int:
	return (level["coop_upgrade_costs"] as Array).size()


static func coop_slots(level: Dictionary, state: Dictionary) -> int:
	return int(level["coop_capacity"]) + int(state["coop_level"]) * int(level["coop_upgrade_slots"])


static func tray_capacity(level: Dictionary, state: Dictionary) -> int:
	return int(level["tray_capacity"]) + int(state["coop_level"]) * int(level["coop_upgrade_tray"])


static func max_chickens(level: Dictionary, state: Dictionary) -> int:
	return int(level["max_chickens"]) + int(state["coop_level"]) * int(level["coop_upgrade_chickens"])


## Price of the next coop upgrade, or -1 when the coop is fully upgraded.
static func next_coop_upgrade_cost(level: Dictionary, state: Dictionary) -> int:
	var costs: Array = level["coop_upgrade_costs"]
	var lvl := int(state["coop_level"])
	if lvl < 0 or lvl >= costs.size():
		return -1
	return int(costs[lvl])


## Price of the next chicken, or -1 when the coop is full.
static func next_chicken_cost(level: Dictionary, state: Dictionary) -> int:
	var owned := int(state["chickens"])
	if owned >= max_chickens(level, state):
		return -1
	var costs: Array = level["chicken_costs"]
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
			var ground: Array = state["ground"]
			var idx := ground.find(arg)
			if idx < 0:
				return false
			ground.remove_at(idx)
			state["tray"] = int(state["tray"]) + 1
			state["eggs_collected"] = int(state["eggs_collected"]) + 1
			return true
		"sell":
			var tray := int(state["tray"])
			if tray <= 0:
				return false
			var amount := tray * int(level["egg_value"])
			state["money"] = int(state["money"]) + amount
			state["earned"] = int(state["earned"]) + amount
			state["eggs_sold"] = int(state["eggs_sold"]) + tray
			state["tray"] = 0
			return true
		"buy_feed":
			var bag_cost := int(level["feed_bag_cost"])
			if int(state["money"]) < bag_cost:
				return false
			state["money"] = int(state["money"]) - bag_cost
			state["feed"] = int(state["feed"]) + int(level["feed_bag_size"])
			state["feed_bags_bought"] = int(state["feed_bags_bought"]) + 1
			return true
		"buy_chicken":
			var cost := next_chicken_cost(level, state)
			if cost < 0 or int(state["money"]) < cost:
				return false
			var owned := int(state["chickens"])
			state["money"] = int(state["money"]) - cost
			state["chickens"] = owned + 1
			(state["lay_timers"] as Array).append(int(level["lay_ticks"]))
			state["chickens_bought"] = int(state["chickens_bought"]) + 1
			return true
		"upgrade_coop":
			var cost := next_coop_upgrade_cost(level, state)
			if cost < 0 or int(state["money"]) < cost:
				return false
			state["money"] = int(state["money"]) - cost
			state["coop_level"] = int(state["coop_level"]) + 1
			return true
		"hire_farmer":
			if bool(state["farmer_hired"]):
				return false
			var cost := int(level["farmer_cost"])
			if int(state["money"]) < cost:
				return false
			state["money"] = int(state["money"]) - cost
			state["farmer_hired"] = true
			state["farmer_timer"] = int(level["farmer_ticks"])
			return true
		"hire_seller":
			if bool(state["seller_hired"]):
				return false
			var cost := int(level["seller_cost"])
			if int(state["money"]) < cost:
				return false
			state["money"] = int(state["money"]) - cost
			state["seller_hired"] = true
			state["seller_timer"] = int(level["seller_ticks"])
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

	# 2. Chickens lay.
	var timers: Array = state["lay_timers"]
	var chickens := int(state["chickens"])
	var ground: Array = state["ground"]
	var slots := coop_slots(level, state)
	var lay_ticks := int(level["lay_ticks"])
	for i in chickens:
		if int(timers[i]) > 0:
			timers[i] = int(timers[i]) - 1
		if int(timers[i]) == 0 and int(state["feed"]) > 0:
			var slot := _lowest_free_slot(ground, slots)
			if slot >= 0:
				state["feed"] = int(state["feed"]) - 1
				ground.append(slot)
				ground.sort()
				state["eggs_laid"] = int(state["eggs_laid"]) + 1
				timers[i] = lay_ticks

	# 3. Farmer: auto-collect and restock feed.
	if bool(state["farmer_hired"]):
		if int(state["farmer_timer"]) > 0:
			state["farmer_timer"] = int(state["farmer_timer"]) - 1
		if int(state["farmer_timer"]) == 0 and not ground.is_empty() and int(state["tray"]) < tray_capacity(level, state):
			ground.pop_front()
			state["tray"] = int(state["tray"]) + 1
			state["eggs_collected"] = int(state["eggs_collected"]) + 1
			state["farmer_timer"] = int(level["farmer_ticks"])
		if int(state["feed"]) <= int(level["feed_restock_at"]) and int(state["money"]) >= int(level["feed_bag_cost"]):
			_restock(state, level)

	# 4. Seller: auto-sell the tray.
	if bool(state["seller_hired"]):
		if int(state["seller_timer"]) > 0:
			state["seller_timer"] = int(state["seller_timer"]) - 1
		if int(state["seller_timer"]) == 0 and int(state["tray"]) > 0:
			_sell_tray(level, state)
			state["seller_timer"] = int(level["seller_ticks"])

	# 5. Tick counter.
	state["tick"] = int(state["tick"]) + 1


static func _restock(state: Dictionary, level: Dictionary) -> void:
	state["money"] = int(state["money"]) - int(level["feed_bag_cost"])
	state["feed"] = int(state["feed"]) + int(level["feed_bag_size"])
	state["feed_bags_bought"] = int(state["feed_bags_bought"]) + 1


static func _sell_tray(level: Dictionary, state: Dictionary) -> void:
	var tray := int(state["tray"])
	var amount := tray * int(level["egg_value"])
	state["money"] = int(state["money"]) + amount
	state["earned"] = int(state["earned"]) + amount
	state["eggs_sold"] = int(state["eggs_sold"]) + tray
	state["tray"] = 0


static func _lowest_free_slot(ground: Array, slots: int) -> int:
	for slot in slots:
		if not ground.has(slot):
			return slot
	return -1


# --- win / stuck -----------------------------------------------------------

static func is_won(level: Dictionary, state: Dictionary) -> bool:
	return int(state["earned"]) >= int(level["goal_coins"])


## True when no future money can ever be earned:
##  (a) chickens exist, the farm has no feed, no coin for a bag and nothing
##      on the ground or in the tray to sell; or
##  (b) there are no chickens and no coin to buy the first one.
static func is_stuck(level: Dictionary, state: Dictionary) -> bool:
	if is_won(level, state):
		return false
	if not (state["ground"] as Array).is_empty() or int(state["tray"]) > 0:
		return false
	if int(state["chickens"]) > 0:
		return int(state["feed"]) == 0 and int(state["money"]) < int(level["feed_bag_cost"])
	var costs: Array = level["chicken_costs"]
	if costs.is_empty():
		return true
	return int(state["money"]) < int(costs[0])
