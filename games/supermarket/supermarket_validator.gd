class_name SupermarketValidator
extends RefCounted
## Pure validator for Supermarket Tycoon levels: schema, economy invariants
## and a full replay of `solution` through SupermarketRules to a win at
## `par_ticks`.

const Rules := preload("res://games/supermarket/supermarket_rules.gd")
const GROWTH := 1.25
const REQUIRED_KEYS := [
	"version", "game", "seed", "difficulty", "tick_ms", "starting_money",
	"starting_shelves", "starting_boxes", "item_value", "box_batch_size",
	"box_batch_cost", "boxes_restock_at", "shop_ticks", "shelf_capacity",
	"queue_capacity", "shelf_base_cost", "shelf_cost_growth", "max_shelves",
	"shelf_costs", "stocker_cost", "stocker_ticks", "cashier_cost",
	"cashier_ticks", "market_upgrade_costs", "market_upgrade_shelves",
	"market_upgrade_capacity", "market_upgrade_queue", "market_upgrade_carry",
	"goal_coins", "par_ticks", "solution",
]


static func validate(level: Dictionary) -> Dictionary:
	var errors: Array[String] = []
	for key in REQUIRED_KEYS:
		if not level.has(key):
			errors.append("missing key: %s" % key)
	if not errors.is_empty():
		return {"ok": false, "errors": errors}

	if int(level["version"]) != 1:
		errors.append("version must be 1")
	if str(level["game"]) != Rules.GAME_ID:
		errors.append("wrong game id: %s" % str(level["game"]))
	if int(level["tick_ms"]) != 100:
		errors.append("tick_ms must be 100: %d" % int(level["tick_ms"]))

	var starting_money := int(level["starting_money"])
	var starting_shelves := int(level["starting_shelves"])
	var starting_boxes := int(level["starting_boxes"])
	var item_value := int(level["item_value"])
	var box_batch_size := int(level["box_batch_size"])
	var box_batch_cost := int(level["box_batch_cost"])
	var boxes_restock_at := int(level["boxes_restock_at"])
	var shop_ticks := int(level["shop_ticks"])
	var shelf_capacity := int(level["shelf_capacity"])
	var queue_capacity := int(level["queue_capacity"])
	var shelf_base_cost := int(level["shelf_base_cost"])
	var growth := float(level["shelf_cost_growth"])
	var max_shelves := int(level["max_shelves"])
	var stocker_cost := int(level["stocker_cost"])
	var stocker_ticks := int(level["stocker_ticks"])
	var cashier_cost := int(level["cashier_cost"])
	var cashier_ticks := int(level["cashier_ticks"])
	var upgrade_shelves := int(level["market_upgrade_shelves"])
	var upgrade_capacity := int(level["market_upgrade_capacity"])
	var upgrade_queue := int(level["market_upgrade_queue"])
	var upgrade_carry := int(level["market_upgrade_carry"])
	var goal_coins := int(level["goal_coins"])
	var par_ticks := int(level["par_ticks"])

	if starting_money < 0:
		errors.append("starting_money negative: %d" % starting_money)
	if starting_shelves < 0 or starting_shelves > 20:
		errors.append("starting_shelves out of range: %d" % starting_shelves)
	if starting_boxes < 0:
		errors.append("starting_boxes negative: %d" % starting_boxes)
	if item_value <= 0 or item_value > 1000:
		errors.append("item_value out of range: %d" % item_value)
	if box_batch_size <= 0 or box_batch_size > 1000:
		errors.append("box_batch_size out of range: %d" % box_batch_size)
	if box_batch_cost <= 0 or box_batch_cost > 10000:
		errors.append("box_batch_cost out of range: %d" % box_batch_cost)
	if boxes_restock_at < 0 or boxes_restock_at >= box_batch_size:
		errors.append("boxes_restock_at out of range: %d" % boxes_restock_at)
	if shop_ticks < 1 or shop_ticks > 200:
		errors.append("shop_ticks out of range: %d" % shop_ticks)
	if shelf_capacity < 1 or shelf_capacity > 20:
		errors.append("shelf_capacity out of range: %d" % shelf_capacity)
	if queue_capacity < 1 or queue_capacity > 20:
		errors.append("queue_capacity out of range: %d" % queue_capacity)
	if absf(growth - GROWTH) > 0.0001:
		errors.append("shelf_cost_growth must be 1.25: %s" % str(growth))
	if max_shelves < starting_shelves or max_shelves > 20:
		errors.append("max_shelves out of range: %d" % max_shelves)
	if shelf_base_cost <= 0 or shelf_base_cost > 10000:
		errors.append("shelf_base_cost out of range: %d" % shelf_base_cost)
	if stocker_cost <= 0 or stocker_cost > 100000:
		errors.append("stocker_cost out of range: %d" % stocker_cost)
	if cashier_cost <= 0 or cashier_cost > 100000:
		errors.append("cashier_cost out of range: %d" % cashier_cost)
	if stocker_ticks < 1 or stocker_ticks > 100:
		errors.append("stocker_ticks out of range: %d" % stocker_ticks)
	if cashier_ticks < 1 or cashier_ticks > 100:
		errors.append("cashier_ticks out of range: %d" % cashier_ticks)
	if upgrade_shelves < 0 or upgrade_capacity < 0 or upgrade_queue < 0 or upgrade_carry < 0:
		errors.append("market upgrade bonuses must be >= 0")
	if goal_coins <= 0 or goal_coins > 1000000:
		errors.append("goal_coins out of range: %d" % goal_coins)
	elif goal_coins % 10 != 0:
		errors.append("goal_coins must be a multiple of 10: %d" % goal_coins)

	# Market upgrade prices.
	var upgrade_costs: Array = []
	var upgrades_v: Variant = level["market_upgrade_costs"]
	if not (upgrades_v is Array):
		errors.append("market_upgrade_costs is not an array")
	else:
		upgrade_costs = upgrades_v
		if upgrade_costs.size() > 5:
			errors.append("too many market upgrades: %d" % upgrade_costs.size())
		var prev := 0
		for i in upgrade_costs.size():
			var c := int(upgrade_costs[i])
			if c <= 0:
				errors.append("market upgrade %d cost must be positive: %d" % [i, c])
			elif c <= prev:
				errors.append("market upgrade costs must be strictly increasing at %d" % i)
			prev = c

	# Shelf costs table: one per purchasable shelf up to the fully upgraded market.
	var total_shelves := max_shelves + upgrade_costs.size() * upgrade_shelves
	if total_shelves > 30:
		errors.append("total shelf capacity too high: %d" % total_shelves)
	var costs_v: Variant = level["shelf_costs"]
	if not (costs_v is Array):
		errors.append("shelf_costs is not an array")
	else:
		var costs: Array = costs_v
		if costs.size() != total_shelves:
			errors.append("shelf_costs size %d != %d" % [costs.size(), total_shelves])
		else:
			var prev_cost := 0
			for n in costs.size():
				var c := int(costs[n])
				var expected := Rules.shelf_cost(shelf_base_cost, n)
				if c != expected:
					errors.append("shelf_costs[%d] %d != %d" % [n, c, expected])
				elif n > 0 and c <= prev_cost:
					errors.append("shelf_costs must be strictly increasing at %d" % n)
				prev_cost = c

	if par_ticks < 1:
		errors.append("par_ticks must be positive: %d" % par_ticks)

	# Solution structure.
	var solution_v: Variant = level["solution"]
	if not (solution_v is Array):
		errors.append("solution is not an array")
		return {"ok": errors.is_empty(), "errors": errors}
	var solution: Array = solution_v
	if solution.is_empty():
		errors.append("solution is empty")
	var prev_tick := -1
	var structural_ok := true
	for i in solution.size():
		var entry_v: Variant = solution[i]
		if not (entry_v is Array) or (entry_v as Array).size() != 3:
			errors.append("solution[%d] is not [tick, action, arg]" % i)
			structural_ok = false
			break
		var entry: Array = entry_v
		var tick := int(entry[0])
		var action := str(entry[1])
		if tick < 0:
			errors.append("solution[%d] has negative tick" % i)
			structural_ok = false
			break
		if tick < prev_tick:
			errors.append("solution ticks are not non-decreasing at %d" % i)
			structural_ok = false
			break
		if tick >= par_ticks:
			errors.append("solution[%d] tick %d is not before par_ticks %d" % [i, tick, par_ticks])
			structural_ok = false
			break
		if not (action in Rules.ACTIONS):
			errors.append("solution[%d] unknown action: %s" % [i, action])
			structural_ok = false
			break
		prev_tick = tick

	if errors.is_empty() and structural_ok:
		_replay(level, solution, par_ticks, errors)

	return {"ok": errors.is_empty(), "errors": errors}


static func _replay(level: Dictionary, solution: Array, par_ticks: int, errors: Array[String]) -> void:
	var state := Rules.new_state(level)
	var idx := 0
	var n := solution.size()
	for t in par_ticks:
		var acts: Array = []
		while idx < n and int((solution[idx] as Array)[0]) == t:
			var e: Array = solution[idx]
			acts.append([str(e[1]), int(e[2])])
			idx += 1
		if idx < n and int((solution[idx] as Array)[0]) < t:
			errors.append("solution action out of order at tick %d" % t)
			return
		# Probe the actions on a clone to report invalid ones precisely.
		var probe := Rules.clone_state(state)
		for a in acts:
			var pair: Array = a
			if not Rules.apply_action(level, probe, str(pair[0]), int(pair[1])):
				errors.append("solution action %s(%d) at tick %d is invalid" % [str(pair[0]), int(pair[1]), t])
				return
		Rules.step(level, state, acts)
		if Rules.is_won(level, state):
			if t + 1 != par_ticks:
				errors.append("solution wins at tick %d != par_ticks %d" % [t + 1, par_ticks])
			elif idx < n:
				errors.append("solution has actions after the winning tick")
			return
		if Rules.is_stuck(level, state):
			errors.append("solution gets stuck at tick %d" % (t + 1))
			return
	errors.append("solution does not reach goal_coins by par_ticks (%d)" % par_ticks)
