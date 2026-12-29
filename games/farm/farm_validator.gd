class_name FarmValidator
extends RefCounted
## Pure validator for Farm Tycoon levels: schema, economy invariants and a
## full replay of `solution` through FarmRules to a win at `par_ticks`.

const Rules := preload("res://games/farm/farm_rules.gd")
const GROWTH := 1.25
const REQUIRED_KEYS := [
	"version", "game", "seed", "difficulty", "tick_ms", "starting_money",
	"starting_chickens", "starting_feed", "egg_value", "feed_bag_size",
	"feed_bag_cost", "feed_restock_at", "tray_capacity", "lay_ticks",
	"coop_capacity", "chicken_base_cost", "chicken_cost_growth", "max_chickens",
	"chicken_costs", "farmer_cost", "farmer_ticks", "seller_cost", "seller_ticks",
	"coop_upgrade_costs", "coop_upgrade_chickens", "coop_upgrade_slots",
	"coop_upgrade_tray", "goal_coins", "par_ticks", "solution",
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
	var starting_chickens := int(level["starting_chickens"])
	var starting_feed := int(level["starting_feed"])
	var egg_value := int(level["egg_value"])
	var feed_bag_size := int(level["feed_bag_size"])
	var feed_bag_cost := int(level["feed_bag_cost"])
	var feed_restock_at := int(level["feed_restock_at"])
	var tray_capacity := int(level["tray_capacity"])
	var lay_ticks := int(level["lay_ticks"])
	var coop_capacity := int(level["coop_capacity"])
	var chicken_base_cost := int(level["chicken_base_cost"])
	var growth := float(level["chicken_cost_growth"])
	var max_chickens := int(level["max_chickens"])
	var farmer_cost := int(level["farmer_cost"])
	var farmer_ticks := int(level["farmer_ticks"])
	var seller_cost := int(level["seller_cost"])
	var seller_ticks := int(level["seller_ticks"])
	var upgrade_chickens := int(level["coop_upgrade_chickens"])
	var upgrade_slots := int(level["coop_upgrade_slots"])
	var upgrade_tray := int(level["coop_upgrade_tray"])
	var goal_coins := int(level["goal_coins"])
	var par_ticks := int(level["par_ticks"])

	if starting_money < 0:
		errors.append("starting_money negative: %d" % starting_money)
	if starting_chickens < 0 or starting_chickens > 20:
		errors.append("starting_chickens out of range: %d" % starting_chickens)
	if starting_feed < 0:
		errors.append("starting_feed negative: %d" % starting_feed)
	if egg_value <= 0 or egg_value > 1000:
		errors.append("egg_value out of range: %d" % egg_value)
	if feed_bag_size <= 0 or feed_bag_size > 1000:
		errors.append("feed_bag_size out of range: %d" % feed_bag_size)
	if feed_bag_cost <= 0 or feed_bag_cost > 10000:
		errors.append("feed_bag_cost out of range: %d" % feed_bag_cost)
	if feed_restock_at < 0 or feed_restock_at >= feed_bag_size:
		errors.append("feed_restock_at out of range: %d" % feed_restock_at)
	if tray_capacity < 1 or tray_capacity > 20:
		errors.append("tray_capacity out of range: %d" % tray_capacity)
	if coop_capacity < 1 or coop_capacity > 20:
		errors.append("coop_capacity out of range: %d" % coop_capacity)
	if lay_ticks < 1 or lay_ticks > 200:
		errors.append("lay_ticks out of range: %d" % lay_ticks)
	if absf(growth - GROWTH) > 0.0001:
		errors.append("chicken_cost_growth must be 1.25: %s" % str(growth))
	if max_chickens < starting_chickens or max_chickens > 20:
		errors.append("max_chickens out of range: %d" % max_chickens)
	if chicken_base_cost <= 0 or chicken_base_cost > 10000:
		errors.append("chicken_base_cost out of range: %d" % chicken_base_cost)
	if farmer_cost <= 0 or farmer_cost > 100000:
		errors.append("farmer_cost out of range: %d" % farmer_cost)
	if seller_cost <= 0 or seller_cost > 100000:
		errors.append("seller_cost out of range: %d" % seller_cost)
	if farmer_ticks < 1 or farmer_ticks > 100:
		errors.append("farmer_ticks out of range: %d" % farmer_ticks)
	if seller_ticks < 1 or seller_ticks > 100:
		errors.append("seller_ticks out of range: %d" % seller_ticks)
	if upgrade_chickens < 0 or upgrade_slots < 0 or upgrade_tray < 0:
		errors.append("coop upgrade bonuses must be >= 0")
	if goal_coins <= 0 or goal_coins > 1000000:
		errors.append("goal_coins out of range: %d" % goal_coins)
	elif goal_coins % 10 != 0:
		errors.append("goal_coins must be a multiple of 10: %d" % goal_coins)

	# Coop upgrade prices.
	var upgrade_costs: Array = []
	var upgrades_v: Variant = level["coop_upgrade_costs"]
	if not (upgrades_v is Array):
		errors.append("coop_upgrade_costs is not an array")
	else:
		upgrade_costs = upgrades_v
		if upgrade_costs.size() > 5:
			errors.append("too many coop upgrades: %d" % upgrade_costs.size())
		var prev := 0
		for i in upgrade_costs.size():
			var c := int(upgrade_costs[i])
			if c <= 0:
				errors.append("coop upgrade %d cost must be positive: %d" % [i, c])
			elif c <= prev:
				errors.append("coop upgrade costs must be strictly increasing at %d" % i)
			prev = c

	# Chicken costs table: one per purchasable chicken up to max upgraded coop.
	var total_chickens := max_chickens + upgrade_costs.size() * upgrade_chickens
	if total_chickens > 30:
		errors.append("total chicken capacity too high: %d" % total_chickens)
	var costs_v: Variant = level["chicken_costs"]
	if not (costs_v is Array):
		errors.append("chicken_costs is not an array")
	else:
		var costs: Array = costs_v
		if costs.size() != total_chickens:
			errors.append("chicken_costs size %d != %d" % [costs.size(), total_chickens])
		else:
			var prev_cost := 0
			for n in costs.size():
				var c := int(costs[n])
				var expected := Rules.chicken_cost(chicken_base_cost, n)
				if c != expected:
					errors.append("chicken_costs[%d] %d != %d" % [n, c, expected])
				elif n > 0 and c <= prev_cost:
					errors.append("chicken_costs must be strictly increasing at %d" % n)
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
