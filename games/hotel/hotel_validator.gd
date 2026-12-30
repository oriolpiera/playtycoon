class_name HotelValidator
extends RefCounted
## Pure validator for Hotel Tycoon levels: schema, economy invariants and a
## full replay of `solution` through HotelRules to a win at `par_ticks`.

const Rules := preload("res://games/hotel/hotel_rules.gd")
const GROWTH := 1.25
const REQUIRED_KEYS := [
	"version", "game", "seed", "difficulty", "tick_ms", "starting_money",
	"starting_rooms", "starting_supplies", "room_rate", "supplies_bag_size",
	"supplies_bag_cost", "supplies_restock_at", "key_capacity", "clean_ticks",
	"ready_capacity", "room_base_cost", "room_cost_growth", "max_rooms",
	"room_costs", "housekeeper_cost", "housekeeper_ticks", "receptionist_cost",
	"receptionist_ticks", "hotel_upgrade_costs", "hotel_upgrade_rooms",
	"hotel_upgrade_slots", "hotel_upgrade_keys", "goal_coins",
	"par_ticks", "solution",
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
	var starting_rooms := int(level["starting_rooms"])
	var starting_supplies := int(level["starting_supplies"])
	var room_rate := int(level["room_rate"])
	var supplies_bag_size := int(level["supplies_bag_size"])
	var supplies_bag_cost := int(level["supplies_bag_cost"])
	var supplies_restock_at := int(level["supplies_restock_at"])
	var key_capacity := int(level["key_capacity"])
	var clean_ticks := int(level["clean_ticks"])
	var ready_capacity := int(level["ready_capacity"])
	var room_base_cost := int(level["room_base_cost"])
	var growth := float(level["room_cost_growth"])
	var max_rooms := int(level["max_rooms"])
	var housekeeper_cost := int(level["housekeeper_cost"])
	var housekeeper_ticks := int(level["housekeeper_ticks"])
	var receptionist_cost := int(level["receptionist_cost"])
	var receptionist_ticks := int(level["receptionist_ticks"])
	var upgrade_rooms := int(level["hotel_upgrade_rooms"])
	var upgrade_slots := int(level["hotel_upgrade_slots"])
	var upgrade_keys := int(level["hotel_upgrade_keys"])
	var goal_coins := int(level["goal_coins"])
	var par_ticks := int(level["par_ticks"])

	if starting_money < 0:
		errors.append("starting_money negative: %d" % starting_money)
	if starting_rooms < 0 or starting_rooms > 20:
		errors.append("starting_rooms out of range: %d" % starting_rooms)
	if starting_supplies < 0:
		errors.append("starting_supplies negative: %d" % starting_supplies)
	if room_rate <= 0 or room_rate > 1000:
		errors.append("room_rate out of range: %d" % room_rate)
	if supplies_bag_size <= 0 or supplies_bag_size > 1000:
		errors.append("supplies_bag_size out of range: %d" % supplies_bag_size)
	if supplies_bag_cost <= 0 or supplies_bag_cost > 10000:
		errors.append("supplies_bag_cost out of range: %d" % supplies_bag_cost)
	if supplies_restock_at < 0 or supplies_restock_at >= supplies_bag_size:
		errors.append("supplies_restock_at out of range: %d" % supplies_restock_at)
	if key_capacity < 1 or key_capacity > 20:
		errors.append("key_capacity out of range: %d" % key_capacity)
	if ready_capacity < 1 or ready_capacity > 20:
		errors.append("ready_capacity out of range: %d" % ready_capacity)
	if clean_ticks < 1 or clean_ticks > 200:
		errors.append("clean_ticks out of range: %d" % clean_ticks)
	if absf(growth - GROWTH) > 0.0001:
		errors.append("room_cost_growth must be 1.25: %s" % str(growth))
	if max_rooms < starting_rooms or max_rooms > 20:
		errors.append("max_rooms out of range: %d" % max_rooms)
	if room_base_cost <= 0 or room_base_cost > 10000:
		errors.append("room_base_cost out of range: %d" % room_base_cost)
	if housekeeper_cost <= 0 or housekeeper_cost > 100000:
		errors.append("housekeeper_cost out of range: %d" % housekeeper_cost)
	if receptionist_cost <= 0 or receptionist_cost > 100000:
		errors.append("receptionist_cost out of range: %d" % receptionist_cost)
	if housekeeper_ticks < 1 or housekeeper_ticks > 100:
		errors.append("housekeeper_ticks out of range: %d" % housekeeper_ticks)
	if receptionist_ticks < 1 or receptionist_ticks > 100:
		errors.append("receptionist_ticks out of range: %d" % receptionist_ticks)
	if upgrade_rooms < 0 or upgrade_slots < 0 or upgrade_keys < 0:
		errors.append("hotel upgrade bonuses must be >= 0")
	if goal_coins <= 0 or goal_coins > 1000000:
		errors.append("goal_coins out of range: %d" % goal_coins)
	elif goal_coins % 10 != 0:
		errors.append("goal_coins must be a multiple of 10: %d" % goal_coins)

	# Kitchen upgrade prices.
	var upgrade_costs: Array = []
	var upgrades_v: Variant = level["hotel_upgrade_costs"]
	if not (upgrades_v is Array):
		errors.append("hotel_upgrade_costs is not an array")
	else:
		upgrade_costs = upgrades_v
		if upgrade_costs.size() > 5:
			errors.append("too many hotel upgrades: %d" % upgrade_costs.size())
		var prev := 0
		for i in upgrade_costs.size():
			var c := int(upgrade_costs[i])
			if c <= 0:
				errors.append("hotel upgrade %d cost must be positive: %d" % [i, c])
			elif c <= prev:
				errors.append("hotel upgrade costs must be strictly increasing at %d" % i)
			prev = c

	# Oven costs table: one per purchasable room up to the fully upgraded hotel.
	var total_rooms := max_rooms + upgrade_costs.size() * upgrade_rooms
	if total_rooms > 30:
		errors.append("total room capacity too high: %d" % total_rooms)
	var costs_v: Variant = level["room_costs"]
	if not (costs_v is Array):
		errors.append("room_costs is not an array")
	else:
		var costs: Array = costs_v
		if costs.size() != total_rooms:
			errors.append("room_costs size %d != %d" % [costs.size(), total_rooms])
		else:
			var prev_cost := 0
			for n in costs.size():
				var c := int(costs[n])
				var expected := Rules.room_cost(room_base_cost, n)
				if c != expected:
					errors.append("room_costs[%d] %d != %d" % [n, c, expected])
				elif n > 0 and c <= prev_cost:
					errors.append("room_costs must be strictly increasing at %d" % n)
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
