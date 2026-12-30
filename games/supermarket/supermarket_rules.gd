class_name SupermarketRules
extends RefCounted
## Pure rules for Supermarket Tycoon.
## A deterministic 100 ms tick simulation: warehouse boxes are moved onto
## shelves (each shelf has stock capacity), stocked shelves serve shoppers who
## take one item into the checkout queue, and the checkout converts the queue
## into coins. The player buys boxes, builds shelves, expands the market and
## hires the stocker/cashier automations. Winning means reaching `goal_coins`
## in cumulative gross revenue (`earned`); the run can deadlock economically
## when shelves and queue are empty, the warehouse has no boxes and there are
## no coins for a box batch (stuck).
##
## `state` is a plain Dictionary mutated in place by `apply_action`/`step`.

const GAME_ID := "supermarket"
const ACTIONS := ["restock", "checkout", "buy_boxes", "build_shelf", "upgrade_market", "hire_stocker", "hire_cashier"]


static func new_state(level: Dictionary) -> Dictionary:
	var start_shelves := int(level["starting_shelves"])
	var stock: Array = []
	var timers: Array = []
	for _i in start_shelves:
		stock.append(0)
		timers.append(int(level["shop_ticks"]))
	return {
		"tick": 0,
		"money": int(level["starting_money"]),
		"earned": 0,
		"shelves": start_shelves,
		"shelf_stock": stock,
		"shop_timers": timers,
		"warehouse_boxes": int(level["starting_boxes"]),
		"queue": 0,
		"market_level": 0,
		"stocker_hired": false,
		"stocker_timer": 0,
		"cashier_hired": false,
		"cashier_timer": 0,
		"items_shopped": 0,
		"items_shelved": 0,
		"items_sold": 0,
		"shelves_built": 0,
		"box_batches_bought": 0,
	}


## Exact price of shelf number `n` (0-based) for `base_cost` with the 1.25
## growth: ceil(base * 1.25^n).
static func shelf_cost(base_cost: int, n: int) -> int:
	return TycoonMath.cost_growth(base_cost, n)


static func clone_state(state: Dictionary) -> Dictionary:
	var out: Dictionary = state.duplicate()
	out["shelf_stock"] = (state["shelf_stock"] as Array).duplicate()
	out["shop_timers"] = (state["shop_timers"] as Array).duplicate()
	return out


# --- effective capacities / prices -----------------------------------------

static func market_upgrade_count(level: Dictionary) -> int:
	return (level["market_upgrade_costs"] as Array).size()


static func max_shelves(level: Dictionary, state: Dictionary) -> int:
	return int(level["max_shelves"]) + int(state["market_level"]) * int(level["market_upgrade_shelves"])


static func shelf_capacity(level: Dictionary, state: Dictionary) -> int:
	return int(level["shelf_capacity"]) + int(state["market_level"]) * int(level["market_upgrade_capacity"])


static func queue_capacity(level: Dictionary, state: Dictionary) -> int:
	return int(level["queue_capacity"]) + int(state["market_level"]) * int(level["market_upgrade_queue"])


## Price of the next market expansion, or -1 when fully expanded.
static func next_market_upgrade_cost(level: Dictionary, state: Dictionary) -> int:
	var costs: Array = level["market_upgrade_costs"]
	var lvl := int(state["market_level"])
	if lvl < 0 or lvl >= costs.size():
		return -1
	return int(costs[lvl])


## Price of the next shelf, or -1 when the market is full.
static func next_shelf_cost(level: Dictionary, state: Dictionary) -> int:
	var owned := int(state["shelves"])
	if owned >= max_shelves(level, state):
		return -1
	var costs: Array = level["shelf_costs"]
	if owned < 0 or owned >= costs.size():
		return -1
	return int(costs[owned])


# --- actions ---------------------------------------------------------------

## Apply one player action. Mutates `state` only when the action is valid.
## Returns true if it was applied, false if it was rejected (no-op).
static func apply_action(level: Dictionary, state: Dictionary, action: String, arg: int = 0) -> bool:
	match action:
		"restock":
			var shelves := int(state["shelves"])
			if arg < 0 or arg >= shelves:
				return false
			if int(state["warehouse_boxes"]) <= 0:
				return false
			var stock: Array = state["shelf_stock"]
			if int(stock[arg]) >= shelf_capacity(level, state):
				return false
			state["warehouse_boxes"] = int(state["warehouse_boxes"]) - 1
			stock[arg] = int(stock[arg]) + 1
			state["items_shelved"] = int(state["items_shelved"]) + 1
			return true
		"checkout":
			var queue := int(state["queue"])
			if queue <= 0:
				return false
			var amount := queue * int(level["item_value"])
			state["money"] = int(state["money"]) + amount
			state["earned"] = int(state["earned"]) + amount
			state["items_sold"] = int(state["items_sold"]) + queue
			state["queue"] = 0
			return true
		"buy_boxes":
			var batch_cost := int(level["box_batch_cost"])
			if int(state["money"]) < batch_cost:
				return false
			state["money"] = int(state["money"]) - batch_cost
			state["warehouse_boxes"] = int(state["warehouse_boxes"]) + int(level["box_batch_size"])
			state["box_batches_bought"] = int(state["box_batches_bought"]) + 1
			return true
		"build_shelf":
			var cost := next_shelf_cost(level, state)
			if cost < 0 or int(state["money"]) < cost:
				return false
			var owned := int(state["shelves"])
			state["money"] = int(state["money"]) - cost
			state["shelves"] = owned + 1
			(state["shelf_stock"] as Array).append(0)
			(state["shop_timers"] as Array).append(int(level["shop_ticks"]))
			state["shelves_built"] = int(state["shelves_built"]) + 1
			return true
		"upgrade_market":
			var cost := next_market_upgrade_cost(level, state)
			if cost < 0 or int(state["money"]) < cost:
				return false
			state["money"] = int(state["money"]) - cost
			state["market_level"] = int(state["market_level"]) + 1
			return true
		"hire_stocker":
			if bool(state["stocker_hired"]):
				return false
			var cost := int(level["stocker_cost"])
			if int(state["money"]) < cost:
				return false
			state["money"] = int(state["money"]) - cost
			state["stocker_hired"] = true
			state["stocker_timer"] = int(level["stocker_ticks"])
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
## `[action, arg]` pairs applied before shoppers pick items. Mutates `state`.
static func step(level: Dictionary, state: Dictionary, actions: Array = []) -> void:
	# 1. Player actions.
	for a in actions:
		var pair: Array = a
		var arg := int(pair[1]) if pair.size() > 1 else 0
		apply_action(level, state, str(pair[0]), arg)

	# 2. Shoppers take one item from each stocked shelf into the checkout queue.
	var timers: Array = state["shop_timers"]
	var stock: Array = state["shelf_stock"]
	var shelves := int(state["shelves"])
	var shop_ticks := int(level["shop_ticks"])
	var cap := queue_capacity(level, state)
	for i in shelves:
		if int(timers[i]) > 0:
			timers[i] = int(timers[i]) - 1
		if int(timers[i]) == 0 and int(stock[i]) > 0 and int(state["queue"]) < cap:
			stock[i] = int(stock[i]) - 1
			state["queue"] = int(state["queue"]) + 1
			state["items_shopped"] = int(state["items_shopped"]) + 1
			timers[i] = shop_ticks

	# 3. Stocker: auto-restock shelves from warehouse boxes and buy batches.
	if bool(state["stocker_hired"]):
		if int(state["stocker_timer"]) > 0:
			state["stocker_timer"] = int(state["stocker_timer"]) - 1
		if int(state["stocker_timer"]) == 0 and int(state["warehouse_boxes"]) > 0:
			var idx := _first_shelf_with_space(level, state)
			if idx >= 0:
				state["warehouse_boxes"] = int(state["warehouse_boxes"]) - 1
				(stock as Array)[idx] = int((stock as Array)[idx]) + 1
				state["items_shelved"] = int(state["items_shelved"]) + 1
				state["stocker_timer"] = int(level["stocker_ticks"])
		if int(state["warehouse_boxes"]) <= int(level["boxes_restock_at"]) \
				and int(state["money"]) >= int(level["box_batch_cost"]):
			_buy_boxes(level, state)

	# 4. Cashier: auto-checkout the queue on its interval.
	if bool(state["cashier_hired"]):
		if int(state["cashier_timer"]) > 0:
			state["cashier_timer"] = int(state["cashier_timer"]) - 1
		if int(state["cashier_timer"]) == 0 and int(state["queue"]) > 0:
			_checkout(level, state)
			state["cashier_timer"] = int(level["cashier_ticks"])

	# 5. Tick counter.
	state["tick"] = int(state["tick"]) + 1


static func _first_shelf_with_space(level: Dictionary, state: Dictionary) -> int:
	var stock: Array = state["shelf_stock"]
	var cap := shelf_capacity(level, state)
	for i in int(state["shelves"]):
		if int(stock[i]) < cap:
			return i
	return -1


static func _buy_boxes(level: Dictionary, state: Dictionary) -> void:
	state["money"] = int(state["money"]) - int(level["box_batch_cost"])
	state["warehouse_boxes"] = int(state["warehouse_boxes"]) + int(level["box_batch_size"])
	state["box_batches_bought"] = int(state["box_batches_bought"]) + 1


static func _checkout(level: Dictionary, state: Dictionary) -> void:
	var queue := int(state["queue"])
	var amount := queue * int(level["item_value"])
	state["money"] = int(state["money"]) + amount
	state["earned"] = int(state["earned"]) + amount
	state["items_sold"] = int(state["items_sold"]) + queue
	state["queue"] = 0


# --- win / stuck -----------------------------------------------------------

static func is_won(level: Dictionary, state: Dictionary) -> bool:
	return int(state["earned"]) >= int(level["goal_coins"])


## True when no future money can ever be earned:
##  (a) shelves exist, warehouse has no boxes, no coin for a box batch and
##      nothing in any shelf or the checkout queue to sell; or
##  (b) there are no shelves and no coin to build the first one.
static func is_stuck(level: Dictionary, state: Dictionary) -> bool:
	if is_won(level, state):
		return false
	if int(state["queue"]) > 0:
		return false
	for s in (state["shelf_stock"] as Array):
		if int(s) > 0:
			return false
	if int(state["shelves"]) > 0:
		return int(state["warehouse_boxes"]) == 0 and int(state["money"]) < int(level["box_batch_cost"])
	var costs: Array = level["shelf_costs"]
	if costs.is_empty():
		return true
	return int(state["money"]) < int(costs[0])
