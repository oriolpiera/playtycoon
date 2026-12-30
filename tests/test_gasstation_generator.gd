extends SceneTree
## Headless tests for Gas Station Tycoon rules, policy, generator and validator.
## Run: godot --headless --path . -s tests/test_gasstation_generator.gd

const Gen := preload("res://games/gasstation/gasstation_generator.gd")
const Rules := preload("res://games/gasstation/gasstation_rules.gd")
const Policy := preload("res://games/gasstation/gasstation_policy.gd")
const Validator := preload("res://games/gasstation/gasstation_validator.gd")
const Registry := preload("res://core/game_registry.gd")
const Daily := preload("res://core/daily_seed.gd")

const SEEDS_PER_DIFFICULTY := 60
const LOCKED_SEED_2026_12_28 := 1250668205

var _failures := 0
var _checks := 0


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_config()
	test_pump_costs()
	test_actions()
	test_fuel_and_canopy()
	test_arrivals_and_filling()
	test_automation()
	test_win_and_stuck()
	test_policy()
	test_determinism()
	test_invariants()
	test_rejects_bad_levels()
	test_sweep()
	test_daily()
	print("\n%d checks, %d failures, %d ms" % [_checks, _failures, Time.get_ticks_msec() - t0])
	quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func make_level(over: Dictionary = {}) -> Dictionary:
	var lvl := {
		"version": 1, "game": "gasstation", "seed": 7, "difficulty": 4, "tick_ms": 100,
		"starting_money": 30, "starting_pumps": 1, "starting_fuel": 10,
		"fuel_value": 10, "cashier_bonus": 5, "fuel_batch_size": 10, "fuel_batch_cost": 8,
		"fuel_restock_at": 2, "queue_capacity": 4, "first_arrival_ticks": 2,
		"attendant_ticks": 2, "cashier_ticks": 2, "tank_capacity": 20,
		"canopy_upgrade_pumps": 1, "canopy_upgrade_queue": 1, "canopy_upgrade_tank": 5,
		"pump_cost_growth": 1.25, "service_ticks": 3, "arrival_ticks": 4,
		"pump_base_cost": 25, "max_pumps": 2, "pump_costs": [25, 32, 40, 49],
		"attendant_cost": 30, "supplier_cost": 25, "cashier_cost": 40,
		"canopy_upgrade_costs": [20, 30], "goal_coins": 100,
		"par_ticks": 100, "solution": [],
	}
	for k in over:
		lvl[k] = over[k]
	return lvl


func deep_copy(v: Variant) -> Variant:
	return JSON.parse_string(JSON.stringify(v))


## Replay a `[tick, action, arg]` solution; returns the final state.
func replay(level: Dictionary, solution: Array) -> Dictionary:
	var state := Rules.new_state(level)
	var idx := 0
	var n := solution.size()
	for t in int(level["par_ticks"]) + 5:
		var acts: Array = []
		while idx < n and int((solution[idx] as Array)[0]) == t:
			var e: Array = solution[idx]
			acts.append([str(e[1]), int(e[2])])
			idx += 1
		Rules.step(level, state, acts)
		if Rules.is_won(level, state) or Rules.is_stuck(level, state):
			break
	return state


func solution_has_action(solution: Array, action: String) -> bool:
	for e in solution:
		if str((e as Array)[1]) == action:
			return true
	return false


func test_config() -> void:
	print("== gasstation config ==")
	var cfg := Gen.load_config()
	check(int(cfg["max_difficulty"]) == 6, "max_difficulty 6")
	check(int(cfg["daily_difficulty"]) == 4, "daily default level 4")
	check(int(cfg["tick_ms"]) == 100, "tick_ms 100")
	check(int(cfg["starting_money"]) == 30, "starts with 30 coins")
	check(int(cfg["starting_pumps"]) == 1, "starts with one pump")
	check(int(cfg["starting_fuel"]) == 10, "starts with 10 fuel")
	check(int(cfg["fuel_value"]) == 10, "fuel_value 10")
	check(int(cfg["cashier_bonus"]) == 5, "cashier bonus 5")
	check(int(cfg["fuel_batch_size"]) == 10, "fuel batch size 10")
	check(int(cfg["fuel_batch_cost"]) == 8, "fuel batch cost 8")
	check(int(cfg["fuel_restock_at"]) == 2, "fuel restock threshold 2")
	check(int(cfg["queue_capacity"]) == 4, "queue capacity 4")
	check(int(cfg["first_arrival_ticks"]) == 2, "first arrival after 2 ticks")
	check(int(cfg["attendant_ticks"]) == 2, "attendant interval 2 ticks")
	check(int(cfg["cashier_ticks"]) == 3, "cashier interval 3 ticks")
	check(int(cfg["tank_capacity"]) == 20, "tank capacity 20")
	check(int(cfg["canopy_upgrade_pumps"]) == 1, "canopy upgrade +1 pump")
	check(int(cfg["canopy_upgrade_queue"]) == 1, "canopy upgrade +1 queue")
	check(int(cfg["canopy_upgrade_tank"]) == 5, "canopy upgrade +5 tank")
	check(absi(float(cfg["pump_cost_growth"]) - 1.25) < 0.0001, "pump cost growth 1.25")
	check((cfg["difficulties"] as Array).size() == 6, "6 difficulty rows")
	for d in range(1, 7):
		var params := Gen.difficulty_params(d)
		check(int(params["level"]) == d, "params %d level" % d)
		check(int(params["goal_coins"]) % 10 == 0, "d=%d goal multiple of 10" % d)
		check(int(params["par_min_ticks"]) < int(params["par_max_ticks"]), "d=%d par window ordered" % d)
		check((params["canopy_upgrade_costs"] as Array).size() == 2, "d=%d two canopy upgrade tiers" % d)
		var upgrades: Array = params["canopy_upgrade_costs"]
		check(int(upgrades[0]) > 0 and int(upgrades[1]) > int(upgrades[0]), "d=%d canopy costs increasing" % d)
		check(int(params["max_pumps"]) > int(params["starting_pumps"]), "d=%d room to buy pumps" % d)
		check(int(params["service_ticks"]) > 0, "d=%d service ticks positive" % d)
	check(int(Gen.difficulty_params(1)["goal_coins"]) == 100, "row 1 goal 100")
	check(int(Gen.difficulty_params(6)["goal_coins"]) == 6000, "row 6 goal 6000")
	check(Gen.difficulty_params(0)["level"] == 1 and Gen.difficulty_params(99)["level"] == 6, "difficulty clamps")
	check(Registry.title("gasstation") == "GAS STATION TYCOON", "registry title")
	check(Registry.has_game("gasstation"), "registry has gasstation")
	check(ResourceLoader.exists(Registry.scene_path("gasstation")), "gasstation scene exists")
	check(Registry.resolve_difficulty("gasstation", "daily", 0) == 4, "registry daily default")
	check(Registry.practice_difficulty("gasstation") == 3, "practice default one notch lower")
	check(Registry.resolve_difficulty("gasstation", "practice", 0) == 3, "registry practice default")
	check(Registry.max_difficulty("gasstation") == 6, "registry max difficulty")


func test_pump_costs() -> void:
	print("== gasstation pump costs ==")
	var expected_28 := [28, 35, 44, 55, 69, 86, 107, 134, 167, 209, 261]
	for n in expected_28.size():
		check(Rules.pump_cost(28, n) == int(expected_28[n]), "pump_cost(28, %d) == %d" % [n, expected_28[n]])
	var expected_25 := [25, 32, 40, 49, 62]
	for n in expected_25.size():
		check(Rules.pump_cost(25, n) == int(expected_25[n]), "pump_cost(25, %d) == %d" % [n, expected_25[n]])
	check(Rules.pump_cost(32, 13) == 583, "pump_cost(32, 13) == 583")
	check(Rules.pump_cost(28, 0) == 28, "first pump costs base cost")
	for n in range(1, 16):
		check(Rules.pump_cost(28, n) > Rules.pump_cost(28, n - 1), "pump_cost increases at %d" % n)


func test_actions() -> void:
	print("== gasstation actions ==")
	var level := make_level()
	var state := Rules.new_state(level)
	check(int(state["tick"]) == 0, "initial tick")
	check(int(state["money"]) == 30, "initial money")
	check(int(state["earned"]) == 0, "initial earned")
	check(int(state["pumps"]) == 1, "initial pumps")
	check((state["pump_state"] as Array) == [-1], "initial pump empty")
	check((state["pump_progress"] as Array) == [0], "initial progress zero")
	check((state["pump_work_tick"] as Array) == [-1], "initial work tick unset")
	check(int(state["queue"]) == 0, "initial queue empty")
	check(int(state["arrival_timer"]) == 2, "initial arrival timer")
	check(int(state["fuel"]) == 10, "initial fuel")
	check(int(state["canopy_level"]) == 0, "initial canopy level")
	check(not bool(state["attendant_hired"]) and not bool(state["cashier_hired"]) and not bool(state["supplier_hired"]), "nobody hired")

	# load_pump.
	var s1 := Rules.new_state(level)
	s1["queue"] = 1
	check(Rules.apply_action(level, s1, "load_pump", 0), "load_pump with queued car")
	check(int(s1["queue"]) == 0 and int(s1["fuel"]) == 9, "load consumes queue car and one fuel")
	check(int((s1["pump_state"] as Array)[0]) == 0 and int((s1["pump_progress"] as Array)[0]) == 0, "loaded pump starts filling")
	check((s1["pump_work_tick"] as Array)[0] == -1, "loaded pump work tick reset")
	check(int(s1["cars_loaded"]) == 1, "cars_loaded stat")
	check(not Rules.apply_action(level, s1, "load_pump", 0), "load rejected on occupied pump")
	check(not Rules.apply_action(level, s1, "load_pump", 1), "load rejected on invalid pump index")
	s1["queue"] = 1
	check(not Rules.apply_action(level, s1, "load_pump", -1), "load rejected on negative pump index")
	var s1b := Rules.new_state(level)
	check(not Rules.apply_action(level, s1b, "load_pump", 0), "load rejected with empty queue")
	s1b["queue"] = 1
	s1b["fuel"] = 0
	check(not Rules.apply_action(level, s1b, "load_pump", 0), "load rejected without fuel")

	# fill.
	var s2 := Rules.new_state(level)
	s2["queue"] = 1
	Rules.apply_action(level, s2, "load_pump", 0)
	check(Rules.apply_action(level, s2, "fill", 0), "fill first tick")
	check(int((s2["pump_progress"] as Array)[0]) == 1 and int((s2["pump_state"] as Array)[0]) == 0, "fill accumulates progress")
	check(int(s2["fill_works"]) == 1, "fill_works stat")
	check(not Rules.apply_action(level, s2, "fill", 0), "same pump cannot be filled twice in one tick")
	check(int((s2["pump_progress"] as Array)[0]) == 1, "rejected second fill does not change progress")
	s2["tick"] = 1
	check(Rules.apply_action(level, s2, "fill", 0), "second tick fill")
	check(int((s2["pump_progress"] as Array)[0]) == 2 and int((s2["pump_state"] as Array)[0]) == 0, "still filling after two work ticks")
	s2["tick"] = 2
	check(Rules.apply_action(level, s2, "fill", 0), "third tick fill completes the tank")
	check(int((s2["pump_state"] as Array)[0]) == 1 and int((s2["pump_progress"] as Array)[0]) == 0, "full tank waits for payment")
	check(int(s2["cars_filled"]) == 1 and int(s2["earned"]) == 0, "filling does not pay yet")
	check(not Rules.apply_action(level, s2, "fill", 0), "fill rejected on full pump")
	check(not Rules.apply_action(level, s2, "fill", 5), "fill rejected on invalid pump")
	var s2b := Rules.new_state(level)
	check(not Rules.apply_action(level, s2b, "fill", 0), "fill rejected on empty pump")

	# serve.
	var s3 := Rules.new_state(level)
	(s3["pump_state"] as Array)[0] = 1
	check(Rules.apply_action(level, s3, "serve", 0), "serve full pump")
	check(int(s3["money"]) == 40 and int(s3["earned"]) == 10, "serve pays fuel_value")
	check(int(s3["cars_paid"]) == 1 and int((s3["pump_state"] as Array)[0]) == -1, "serve frees pump")
	check(not Rules.apply_action(level, s3, "serve", 0), "serve rejected on empty pump")
	check(not Rules.apply_action(level, s3, "serve", 4), "serve rejected on invalid pump")
	var s3b := Rules.new_state(level)
	(s3b["pump_state"] as Array)[0] = 1
	s3b["cashier_hired"] = true
	check(Rules.apply_action(level, s3b, "serve", 0), "serve with cashier hired")
	check(int(s3b["earned"]) == 15 and int(s3b["money"]) == 45, "cashier bonus applies to payment")

	# buy_fuel.
	var s4 := Rules.new_state(level)
	s4["money"] = 8
	check(Rules.apply_action(level, s4, "buy_fuel"), "buy fuel with exact coins")
	check(int(s4["money"]) == 0 and int(s4["fuel"]) == 20 and int(s4["fuel_batches_bought"]) == 1, "fuel batch fills the tank")
	s4["money"] = 7
	check(not Rules.apply_action(level, s4, "buy_fuel"), "buy fuel rejected when broke")
	var s4b := Rules.new_state(level)
	s4b["fuel"] = 15
	s4b["money"] = 100
	check(Rules.apply_action(level, s4b, "buy_fuel"), "buy fuel near tank cap")
	check(int(s4b["fuel"]) == 20 and int(s4b["money"]) == 92, "fuel is clamped to tank capacity")
	var s4c := Rules.new_state(level)
	s4c["fuel"] = 20
	s4c["money"] = 100
	check(not Rules.apply_action(level, s4c, "buy_fuel"), "buy fuel rejected on full tank")

	# clone_state is deep.
	var s8 := Rules.new_state(level)
	s8["pump_state"] = [0]
	s8["pump_progress"] = [2]
	s8["pump_work_tick"] = [4]
	var cl := Rules.clone_state(s8)
	(cl["pump_state"] as Array).append(1)
	(cl["pump_progress"] as Array).append(3)
	(cl["pump_work_tick"] as Array).append(5)
	cl["money"] = 0
	check((s8["pump_state"] as Array) == [0] and s8["money"] != 0 and (s8["pump_progress"] as Array) == [2] and (s8["pump_work_tick"] as Array) == [4], "clone_state is deep")

	# Invalid actions are strict no-ops.
	var s7 := Rules.new_state(level)
	s7["money"] = 7
	var before := JSON.stringify(s7)
	check(not Rules.apply_action(level, s7, "load_pump", 0), "invalid load_pump")
	check(not Rules.apply_action(level, s7, "fill", 0), "invalid fill")
	check(not Rules.apply_action(level, s7, "serve", 0), "invalid serve")
	check(not Rules.apply_action(level, s7, "buy_fuel"), "invalid buy_fuel")
	check(not Rules.apply_action(level, s7, "buy_pump"), "invalid buy_pump")
	check(not Rules.apply_action(level, s7, "upgrade_canopy"), "invalid upgrade_canopy")
	check(not Rules.apply_action(level, s7, "hire_attendant"), "invalid hire_attendant")
	check(not Rules.apply_action(level, s7, "hire_cashier"), "invalid hire_cashier")
	check(not Rules.apply_action(level, s7, "hire_supplier"), "invalid hire_supplier")
	check(not Rules.apply_action(level, s7, "dance"), "unknown action rejected")
	check(JSON.stringify(s7) == before, "invalid actions do not mutate state")


func test_fuel_and_canopy() -> void:
	print("== gasstation fuel & canopy ==")
	var level := make_level()
	# Pump costs, cap and canopy expansion.
	var s := Rules.new_state(level)
	s["money"] = 1000
	check(Rules.next_pump_cost(level, s) == 32, "next pump cost at 1 owned")
	check(Rules.apply_action(level, s, "buy_pump"), "buy second pump")
	check(int(s["pumps"]) == 2 and int(s["money"]) == 968 and int(s["pumps_bought"]) == 1, "second pump cost 32")
	check((s["pump_state"] as Array) == [-1, -1], "new pump starts empty")
	check(Rules.next_pump_cost(level, s) == -1, "no next pump at base canopy cap")
	check(not Rules.apply_action(level, s, "buy_pump"), "buy_pump rejected at cap")
	check(Rules.next_canopy_upgrade_cost(level, s) == 20, "first canopy upgrade costs 20")
	check(Rules.apply_action(level, s, "upgrade_canopy"), "first canopy upgrade")
	check(int(s["canopy_level"]) == 1 and int(s["money"]) == 948, "canopy level 1")
	check(Rules.max_pumps(level, s) == 3 and Rules.queue_capacity(level, s) == 5 and Rules.tank_capacity(level, s) == 25, "canopy level 1 capacities")
	check(Rules.next_pump_cost(level, s) == 40, "third pump cost after canopy")
	check(Rules.apply_action(level, s, "buy_pump"), "buy third pump")
	check(int(s["pumps"]) == 3 and int(s["money"]) == 908, "third pump cost 40")
	check(Rules.next_canopy_upgrade_cost(level, s) == 30, "second canopy upgrade costs 30")
	check(Rules.apply_action(level, s, "upgrade_canopy"), "second canopy upgrade")
	check(Rules.tank_capacity(level, s) == 30 and Rules.queue_capacity(level, s) == 6 and Rules.max_pumps(level, s) == 4, "canopy level 2 capacities")
	check(Rules.apply_action(level, s, "buy_pump"), "buy fourth pump")
	check(int(s["pumps"]) == 4 and int(s["money"]) == 829, "fourth pump cost 49")
	check(Rules.next_pump_cost(level, s) == -1 and Rules.next_canopy_upgrade_cost(level, s) == -1, "no upgrades past max")
	check(not Rules.apply_action(level, s, "upgrade_canopy"), "canopy upgrade rejected at max")
	var s_short := Rules.new_state(level)
	s_short["money"] = 19
	check(not Rules.apply_action(level, s_short, "upgrade_canopy"), "canopy rejected when short")
	s_short["money"] = 31
	check(not Rules.apply_action(level, s_short, "buy_pump"), "pump rejected when one coin short")

	# Mid-tick canopy upgrade widens the queue before arrivals in the same step.
	var l2 := make_level({"first_arrival_ticks": 1, "arrival_ticks": 4})
	var s2 := Rules.new_state(l2)
	s2["money"] = 100
	s2["queue"] = 4
	Rules.step(l2, s2, [["upgrade_canopy", 0]])
	check(int(s2["canopy_level"]) == 1 and int(s2["queue"]) == 5, "canopy upgrade unlocks queue slot for same-tick arrival")
	check(int(s2["cars_spawned"]) == 1, "arrival counted")
	check(Rules.tank_capacity(l2, s2) == 25, "tank capacity grows on upgrade")


func test_arrivals_and_filling() -> void:
	print("== gasstation arrivals & pumping ==")
	var level := make_level({"service_ticks": 3, "arrival_ticks": 4, "first_arrival_ticks": 2, "queue_capacity": 2})
	var s := Rules.new_state(level)
	Rules.step(level, s)
	check(int(s["queue"]) == 0 and int(s["cars_spawned"]) == 0 and int(s["arrival_timer"]) == 1, "no car on tick 1")
	Rules.step(level, s)
	check(int(s["queue"]) == 1 and int(s["cars_spawned"]) == 1 and int(s["arrival_timer"]) == 4, "first car arrives at first_arrival_ticks")
	for _i in 3:
		Rules.step(level, s)
	check(int(s["queue"]) == 1, "timer counts down before next arrival")
	Rules.step(level, s)
	check(int(s["queue"]) == 2 and int(s["cars_spawned"]) == 2, "second car arrives after arrival_ticks")
	for _i in 10:
		Rules.step(level, s)
	check(int(s["queue"]) == 2 and int(s["cars_spawned"]) == 2, "queue stays capped")

	# Pump workflow: load consumes fuel, fill ticks progress, then payment.
	var l2 := make_level({"service_ticks": 3})
	var st := Rules.new_state(l2)
	st["queue"] = 1
	check(Rules.apply_action(l2, st, "load_pump", 0), "load car into pump")
	check(int(st["fuel"]) == 9, "loading consumes one fuel unit")
	Rules.step(l2, st)
	check(int((st["pump_progress"] as Array)[0]) == 0 and int((st["pump_state"] as Array)[0]) == 0, "waiting does not fill the tank")
	Rules.step(l2, st, [["fill", 0], ["fill", 0]])
	check(int((st["pump_progress"] as Array)[0]) == 1 and int(st["fill_works"]) == 1, "one fill work per tick even with duplicate actions")
	Rules.step(l2, st, [["fill", 0]])
	check(int((st["pump_progress"] as Array)[0]) == 2 and int((st["pump_state"] as Array)[0]) == 0, "second fill tick")
	check(int(st["cars_filled"]) == 0 and int(st["earned"]) == 0, "no fill before service_ticks")
	Rules.step(l2, st, [["fill", 0]])
	check(int((st["pump_state"] as Array)[0]) == 1 and int(st["cars_filled"]) == 1, "tank full after service_ticks")
	check(int(st["earned"]) == 0, "full tank still unpaid")
	Rules.step(l2, st, [["serve", 0]])
	check(int(st["earned"]) == 10 and int(st["cars_paid"]) == 1, "serve pays the car")
	check(int((st["pump_state"] as Array)[0]) == -1, "served pump freed for the next car")
	check(int(st["fill_works"]) == 3, "three fill works total")


func test_automation() -> void:
	print("== gasstation automation ==")
	var level := make_level({"service_ticks": 2, "arrival_ticks": 10, "first_arrival_ticks": 5, "attendant_ticks": 2, "cashier_ticks": 2})
	# Attendant auto-loads and fills on its interval.
	var s1 := Rules.new_state(level)
	s1["money"] = 100
	check(Rules.apply_action(level, s1, "hire_attendant"), "hire attendant")
	check(int(s1["money"]) == 70 and int(s1["attendant_timer"]) == 2, "attendant hired with timer")
	check(not Rules.apply_action(level, s1, "hire_attendant"), "cannot hire attendant twice")
	s1["queue"] = 1
	Rules.step(level, s1)
	check(int((s1["pump_state"] as Array)[0]) == 0 and int(s1["cars_loaded"]) == 1 and int(s1["queue"]) == 0, "attendant auto-loads queued car")
	check(int(s1["fuel"]) == 9 and int(s1["attendant_timer"]) == 1, "attendant load consumes fuel before work interval")
	check(int((s1["pump_progress"] as Array)[0]) == 0, "attendant waits for its interval")
	Rules.step(level, s1)
	check(int((s1["pump_progress"] as Array)[0]) == 1 and int(s1["attendant_timer"]) == 2 and int(s1["fill_works"]) == 1, "attendant works on interval")
	Rules.step(level, s1)
	check(int((s1["pump_progress"] as Array)[0]) == 1 and int(s1["attendant_timer"]) == 1, "attendant interval ticks down")
	Rules.step(level, s1)
	check(int((s1["pump_state"] as Array)[0]) == 1 and int(s1["cars_filled"]) == 1, "attendant completes the tank")

	# Player and attendant never double-work the same pump in a tick.
	var l_double := make_level({"attendant_ticks": 1})
	var s2 := Rules.new_state(l_double)
	s2["attendant_hired"] = true
	s2["attendant_timer"] = 0
	s2["queue"] = 1
	Rules.apply_action(l_double, s2, "load_pump", 0)
	Rules.step(l_double, s2, [["fill", 0]])
	check(int((s2["pump_progress"] as Array)[0]) == 1 and int(s2["fill_works"]) == 1, "attendant skips pump already worked by player")
	check(int(s2["attendant_timer"]) == 0, "attendant timer stays ready when skipped")
	Rules.step(l_double, s2)
	check(int((s2["pump_progress"] as Array)[0]) == 2 and int(s2["fill_works"]) == 2, "attendant retries next tick")

	# Attendant loads multiple empty pumps.
	var l_multi := make_level({"starting_pumps": 2, "pump_costs": [25, 32, 40, 49], "service_ticks": 5})
	var s3 := Rules.new_state(l_multi)
	s3["attendant_hired"] = true
	s3["attendant_timer"] = 5
	s3["queue"] = 2
	Rules.step(l_multi, s3)
	check((s3["pump_state"] as Array) == [0, 0], "attendant fills every empty pump from the queue")
	check(int(s3["queue"]) == 0 and int(s3["fuel"]) == 8 and int(s3["cars_loaded"]) == 2, "two cars loaded, two fuel used")

	# Cashier auto-serves a full pump with the bonus.
	var s4 := Rules.new_state(level)
	s4["money"] = 100
	check(Rules.apply_action(level, s4, "hire_cashier"), "hire cashier")
	check(int(s4["money"]) == 60 and int(s4["cashier_timer"]) == 2, "cashier hired with timer")
	check(not Rules.apply_action(level, s4, "hire_cashier"), "cannot hire cashier twice")
	(s4["pump_state"] as Array)[0] = 1
	Rules.step(level, s4)
	check(int(s4["cashier_timer"]) == 1 and int(s4["earned"]) == 0, "cashier not ready yet")
	Rules.step(level, s4)
	check(int(s4["earned"]) == 15 and int(s4["money"]) == 75 and int(s4["cars_paid"]) == 1, "cashier serves with bonus")
	check(int((s4["pump_state"] as Array)[0]) == -1 and int(s4["cashier_timer"]) == 2, "cashier frees pump and resets timer")
	var s4b := Rules.new_state(level)
	s4b["cashier_hired"] = true
	s4b["cashier_timer"] = 0
	Rules.step(level, s4b)
	check(int(s4b["earned"]) == 0 and int(s4b["cashier_timer"]) == 0, "idle cashier waits on empty pumps")
	(s4b["pump_state"] as Array)[0] = 1
	Rules.step(level, s4b)
	check(int(s4b["earned"]) == 15 and int(s4b["cashier_timer"]) == 2, "idle cashier serves as soon as a pump is full")

	# Supplier auto-restocks fuel at threshold.
	var s5 := Rules.new_state(level)
	s5["supplier_hired"] = true
	s5["fuel"] = 2
	s5["money"] = 8
	Rules.step(level, s5)
	check(int(s5["fuel"]) == 12 and int(s5["money"]) == 0 and int(s5["fuel_batches_bought"]) == 1, "supplier buys fuel at threshold")
	Rules.step(level, s5)
	check(int(s5["fuel"]) == 12 and int(s5["fuel_batches_bought"]) == 1, "supplier does not overbuy")
	var s5b := Rules.new_state(level)
	s5b["supplier_hired"] = true
	s5b["fuel"] = 2
	s5b["money"] = 7
	Rules.step(level, s5b)
	check(int(s5b["fuel"]) == 2 and int(s5b["fuel_batches_bought"]) == 0, "supplier cannot buy without coins")
	var s5c := Rules.new_state(level)
	s5c["supplier_hired"] = true
	s5c["attendant_hired"] = true
	s5c["attendant_timer"] = 2
	s5c["queue"] = 1
	s5c["fuel"] = 0
	s5c["money"] = 8
	Rules.step(level, s5c)
	check(int(s5c["pump_state"][0]) == 0 and int(s5c["fuel"]) == 9 and int(s5c["fuel_batches_bought"]) == 1, "supplier restocks before attendant loads")


func test_win_and_stuck() -> void:
	print("== gasstation win & stuck ==")
	var level := make_level({"goal_coins": 100})
	var s1 := Rules.new_state(level)
	s1["earned"] = 99
	check(not Rules.is_won(level, s1), "not won below goal")
	s1["earned"] = 100
	check(Rules.is_won(level, s1), "won at goal")
	var s1b := Rules.new_state(level)
	s1b["earned"] = 90
	(s1b["pump_state"] as Array)[0] = 1
	Rules.step(level, s1b, [["serve", 0]])
	check(int(s1b["earned"]) == 100 and Rules.is_won(level, s1b), "serve action can win on the tick")

	# Stuck: no active car, no fuel and no coin for a fuel batch.
	var s2 := Rules.new_state(level)
	s2["fuel"] = 0
	s2["money"] = 7
	check(Rules.is_stuck(level, s2), "stuck: no fuel and no coins for a batch")
	(s2["pump_state"] as Array)[0] = 0
	check(not Rules.is_stuck(level, s2), "not stuck while a car is being filled")
	(s2["pump_state"] as Array)[0] = 1
	check(not Rules.is_stuck(level, s2), "not stuck while a car is ready to pay")
	(s2["pump_state"] as Array)[0] = -1
	s2["money"] = 8
	check(not Rules.is_stuck(level, s2), "not stuck when a fuel batch is affordable")
	s2["money"] = 0
	s2["fuel"] = 1
	check(not Rules.is_stuck(level, s2), "not stuck while fuel remains for a car")
	s2["fuel"] = 0
	s2["queue"] = 2
	check(Rules.is_stuck(level, s2), "stuck with queued cars but no fuel")
	s2["money"] = 8
	check(not Rules.is_stuck(level, s2), "not stuck with queued cars and affordable fuel")
	s2["earned"] = 100
	check(not Rules.is_stuck(level, s2), "won is never stuck")

	# Stuck: no pumps and cannot afford the first one.
	var s3 := Rules.new_state(level)
	s3["pumps"] = 0
	s3["pump_state"] = []
	s3["pump_progress"] = []
	s3["pump_work_tick"] = []
	s3["money"] = 24
	check(Rules.is_stuck(level, s3), "stuck: no pumps and cannot buy one")
	s3["money"] = 25
	check(not Rules.is_stuck(level, s3), "not stuck when first pump is affordable")
	s3["money"] = 0
	(s3["pump_state"] as Array).append(1)
	s3["pumps"] = 1
	check(not Rules.is_stuck(level, s3), "not stuck with a payable car")

	# Simulation drifts into stuck when fuel is empty and coins are short.
	var l4 := make_level({"starting_fuel": 0, "starting_money": 7})
	var s4 := Rules.new_state(l4)
	Rules.step(l4, s4)
	check(Rules.is_stuck(l4, s4), "simulation drifts into stuck")


func test_policy() -> void:
	print("== gasstation policy ==")
	var level := make_level()
	# Crafted priority order: serve, hire helper, keep fuel reserve.
	var s1 := Rules.new_state(level)
	s1["money"] = 100
	s1["fuel"] = 3
	(s1["pump_state"] as Array)[0] = 1
	var acts := Policy.actions_for_tick(level, s1)
	var got: Array = []
	for a in acts:
		got.append("%s:%d" % [str((a as Array)[0]), int((a as Array)[1])])
	var expected := ["serve:0", "hire_attendant:0", "hire_supplier:0", "hire_cashier:0"]
	check(got == expected, "policy priority order: %s" % str(got))
	check((s1["pump_state"] as Array) == [1] and int(s1["fuel"]) == 3 and int(s1["money"]) == 100, "policy does not mutate the input state")

	# Movement action order.
	var l_load := make_level({"starting_money": 0})
	var s_load := Rules.new_state(l_load)
	s_load["queue"] = 1
	var got_load: Array = []
	for a in Policy.actions_for_tick(l_load, s_load):
		got_load.append("%s:%d" % [str((a as Array)[0]), int((a as Array)[1])])
	check(got_load == ["load_pump:0"], "policy loads an empty pump when a car waits: %s" % str(got_load))
	var l_fill := make_level({"starting_money": 0})
	var s_fill := Rules.new_state(l_fill)
	(s_fill["pump_state"] as Array)[0] = 0
	var got_fill: Array = []
	for a in Policy.actions_for_tick(l_fill, s_fill):
		got_fill.append("%s:%d" % [str((a as Array)[0]), int((a as Array)[1])])
	check(got_fill == ["fill:0"], "policy fills an active pump: %s" % str(got_fill))

	# Manual fuel purchase when low and no supplier.
	var l_fuel := make_level({"starting_money": 20, "starting_fuel": 1})
	var s_fuel := Rules.new_state(l_fuel)
	var got_fuel: Array = []
	for a in Policy.actions_for_tick(l_fuel, s_fuel):
		got_fuel.append(str((a as Array)[0]))
	check(got_fuel == ["buy_fuel"], "policy buys fuel manually when low: %s" % str(got_fuel))

	# Canopy upgrade only once the base pumps are full.
	var l_canopy := make_level({"max_pumps": 2})
	var s_canopy := Rules.new_state(l_canopy)
	s_canopy["money"] = 100
	(s_canopy["pumps"]) = 2
	(s_canopy["pump_state"] as Array).append(-1)
	(s_canopy["pump_progress"] as Array).append(0)
	(s_canopy["pump_work_tick"] as Array).append(-1)
	var acts2 := Policy.actions_for_tick(l_canopy, s_canopy)
	var has_up := false
	for a in acts2:
		if str((a as Array)[0]) == "upgrade_canopy":
			has_up = true
	check(has_up, "policy upgrades canopy when pumps are full")
	var s_no_up := Rules.new_state(l_canopy)
	s_no_up["money"] = 100
	var acts3 := Policy.actions_for_tick(l_canopy, s_no_up)
	var has_up3 := false
	for a in acts3:
		if str((a as Array)[0]) == "upgrade_canopy":
			has_up3 = true
	check(not has_up3, "no canopy upgrade while the base station has room")

	# End-to-end: the policy solves generated levels and uses the helpers.
	for d in [2, 4, 6]:
		var lvl := Gen.generate(4242, d)
		var res := Policy.solve(lvl)
		check(bool(res["won"]), "d=%d policy wins" % d)
		check(int(res["par_ticks"]) == int(lvl["par_ticks"]), "d=%d policy par matches level" % d)
		check(solution_has_action(lvl["solution"], "upgrade_canopy"), "d=%d solution upgrades the canopy" % d)
		check(solution_has_action(lvl["solution"], "hire_attendant"), "d=%d solution hires the attendant" % d)
		check(solution_has_action(lvl["solution"], "hire_supplier"), "d=%d solution hires the supplier" % d)
		check(solution_has_action(lvl["solution"], "hire_cashier"), "d=%d solution hires the cashier" % d)
		var final_state := replay(lvl, lvl["solution"])
		check(Rules.is_won(lvl, final_state), "d=%d replay wins" % d)
		check(not Rules.is_stuck(lvl, final_state), "d=%d replay never stuck" % d)
		if d >= 4:
			check(int(final_state["canopy_level"]) == Rules.canopy_upgrade_count(lvl), "d=%d replay finishes canopy upgrades" % d)
		else:
			check(int(final_state["canopy_level"]) >= 1, "d=%d replay uses at least one canopy upgrade" % d)


func test_determinism() -> void:
	print("== gasstation determinism ==")
	for d in range(1, 7):
		for seed_value in [0, 1, 42, 20261228, 0x7fffffff]:
			var a := Gen.generate(seed_value, d)
			var b := Gen.generate(seed_value, d)
			check(JSON.stringify(a) == JSON.stringify(b), "same seed+difficulty identical (seed=%d d=%d)" % [seed_value, d])
	check(JSON.stringify(Gen.generate(111, 3)) != JSON.stringify(Gen.generate(112, 3)), "different seeds differ")
	check(JSON.stringify(Gen.generate(5, 0)) == JSON.stringify(Gen.generate(5, 1)), "difficulty clamped low")
	check(JSON.stringify(Gen.generate(5, 99)) == JSON.stringify(Gen.generate(5, 6)), "difficulty clamped high")


func test_invariants() -> void:
	print("== gasstation invariants ==")
	for d in range(1, 7):
		var params := Gen.difficulty_params(d)
		var lvl := Gen.generate(4242, d)
		check(str(lvl["game"]) == "gasstation", "d=%d game id" % d)
		check(int(lvl["version"]) == 1, "d=%d version" % d)
		check(int(lvl["seed"]) == 4242, "d=%d seed echoed" % d)
		check(int(lvl["difficulty"]) == d, "d=%d difficulty" % d)
		check(int(lvl["tick_ms"]) == 100, "d=%d tick_ms" % d)
		check(int(lvl["starting_money"]) == int(params["starting_money"]), "d=%d starting_money" % d)
		check(int(lvl["starting_pumps"]) == int(params["starting_pumps"]), "d=%d starting_pumps" % d)
		check(int(lvl["starting_fuel"]) == int(params["starting_fuel"]), "d=%d starting_fuel" % d)
		check(int(lvl["fuel_value"]) == int(params["fuel_value"]), "d=%d fuel_value" % d)
		check(int(lvl["cashier_bonus"]) == int(params["cashier_bonus"]), "d=%d cashier_bonus" % d)
		check(int(lvl["fuel_batch_size"]) == int(params["fuel_batch_size"]), "d=%d fuel_batch_size" % d)
		check(int(lvl["fuel_batch_cost"]) == int(params["fuel_batch_cost"]), "d=%d fuel_batch_cost" % d)
		check(int(lvl["fuel_restock_at"]) == int(params["fuel_restock_at"]), "d=%d fuel_restock_at" % d)
		check(int(lvl["queue_capacity"]) == int(params["queue_capacity"]), "d=%d queue_capacity" % d)
		check(int(lvl["first_arrival_ticks"]) == int(params["first_arrival_ticks"]), "d=%d first_arrival_ticks" % d)
		check(int(lvl["attendant_ticks"]) == int(params["attendant_ticks"]), "d=%d attendant_ticks" % d)
		check(int(lvl["cashier_ticks"]) == int(params["cashier_ticks"]), "d=%d cashier_ticks" % d)
		check(int(lvl["tank_capacity"]) == int(params["tank_capacity"]), "d=%d tank_capacity" % d)
		check(int(lvl["canopy_upgrade_pumps"]) == int(params["canopy_upgrade_pumps"]), "d=%d canopy_upgrade_pumps" % d)
		check(int(lvl["canopy_upgrade_queue"]) == int(params["canopy_upgrade_queue"]), "d=%d canopy_upgrade_queue" % d)
		check(int(lvl["canopy_upgrade_tank"]) == int(params["canopy_upgrade_tank"]), "d=%d canopy_upgrade_tank" % d)
		check(absf(float(lvl["pump_cost_growth"]) - 1.25) < 0.0001, "d=%d pump_cost_growth" % d)
		check(int(lvl["arrival_ticks"]) == int(params["arrival_ticks"]), "d=%d arrival_ticks" % d)
		check(int(lvl["max_pumps"]) == int(params["max_pumps"]), "d=%d max_pumps" % d)

		# Jitter stays in the documented ranges.
		var goal := int(lvl["goal_coins"])
		var base_goal := int(params["goal_coins"])
		check(goal % 10 == 0 and goal >= 50, "d=%d goal multiple of 10" % d)
		check(absf(float(goal - base_goal)) <= float(base_goal) * 0.10 + 10.0, "d=%d goal within jitter" % d)
		check(absi(int(lvl["service_ticks"]) - int(params["service_ticks"])) <= 1, "d=%d service_ticks within jitter" % d)
		check(absi(int(lvl["pump_base_cost"]) - int(params["pump_base_cost"])) <= 2, "d=%d pump base cost within jitter" % d)
		check(int(lvl["attendant_cost"]) % 5 == 0 and absi(int(lvl["attendant_cost"]) - int(params["attendant_cost"])) <= 5, "d=%d attendant cost within jitter" % d)
		check(int(lvl["supplier_cost"]) % 5 == 0 and absi(int(lvl["supplier_cost"]) - int(params["supplier_cost"])) <= 5, "d=%d supplier cost within jitter" % d)
		check(int(lvl["cashier_cost"]) % 5 == 0 and absi(int(lvl["cashier_cost"]) - int(params["cashier_cost"])) <= 5, "d=%d cashier cost within jitter" % d)
		check(lvl["canopy_upgrade_costs"] == params["canopy_upgrade_costs"], "d=%d canopy upgrade costs from table" % d)

		# Derived tables and par window.
		var costs: Array = lvl["pump_costs"]
		var total := int(lvl["max_pumps"]) + (params["canopy_upgrade_costs"] as Array).size() * int(lvl["canopy_upgrade_pumps"])
		check(costs.size() == total, "d=%d pump_costs length" % d)
		for n in costs.size():
			check(int(costs[n]) == Rules.pump_cost(int(lvl["pump_base_cost"]), n), "d=%d pump_costs[%d] formula" % [d, n])
		var par := int(lvl["par_ticks"])
		check(par >= int(params["par_min_ticks"]) and par <= int(params["par_max_ticks"]), "d=%d par inside window (%d)" % [d, par])
		check((lvl["solution"] as Array).size() > 0, "d=%d solution non-empty" % d)
		check(bool(Validator.validate(lvl)["ok"]), "d=%d level validates" % d)

	# Per-seed jitter really varies.
	var goals := {}
	var attendant_costs := {}
	for i in 20:
		var lvl2 := Gen.generate(1000 + i, 4)
		goals[int(lvl2["goal_coins"])] = true
		attendant_costs[int(lvl2["attendant_cost"])] = true
	check(goals.size() > 3, "goal jitters across seeds (%d values)" % goals.size())
	check(attendant_costs.size() > 1, "attendant cost jitters across seeds")


func test_rejects_bad_levels() -> void:
	print("== gasstation validator negatives ==")
	var good := Gen.generate(4242, 4)
	check(bool(Validator.validate(good)["ok"]), "generated level is valid")

	var bad: Dictionary = deep_copy(good)
	bad["game"] = "farm"
	check(not bool(Validator.validate(bad)["ok"]), "wrong game id rejected")

	bad = deep_copy(good)
	bad.erase("goal_coins")
	check(not bool(Validator.validate(bad)["ok"]), "missing key rejected")

	bad = deep_copy(good)
	bad["tick_ms"] = 50
	check(not bool(Validator.validate(bad)["ok"]), "tick_ms != 100 rejected")

	bad = deep_copy(good)
	bad["goal_coins"] = int(good["goal_coins"]) + 3
	check(not bool(Validator.validate(bad)["ok"]), "goal not multiple of 10 rejected")

	bad = deep_copy(good)
	bad["goal_coins"] = 0
	check(not bool(Validator.validate(bad)["ok"]), "zero goal rejected")

	bad = deep_copy(good)
	bad["pump_cost_growth"] = 1.5
	check(not bool(Validator.validate(bad)["ok"]), "growth != 1.25 rejected")

	bad = deep_copy(good)
	bad["starting_fuel"] = int(good["tank_capacity"]) + 1
	check(not bool(Validator.validate(bad)["ok"]), "starting fuel above tank rejected")

	bad = deep_copy(good)
	bad["fuel_batch_cost"] = 0
	check(not bool(Validator.validate(bad)["ok"]), "zero fuel batch cost rejected")

	var bad_costs: Array = (deep_copy(good["pump_costs"]) as Array)
	bad_costs[1] = int(bad_costs[1]) + 1
	bad = deep_copy(good)
	bad["pump_costs"] = bad_costs
	check(not bool(Validator.validate(bad)["ok"]), "pump_costs off formula rejected")

	bad = deep_copy(good)
	(bad["pump_costs"] as Array).append(999)
	check(not bool(Validator.validate(bad)["ok"]), "pump_costs wrong length rejected")

	bad = deep_copy(good)
	bad["canopy_upgrade_costs"] = [190, 100]
	check(not bool(Validator.validate(bad)["ok"]), "canopy upgrade costs not increasing rejected")

	bad = deep_copy(good)
	bad["max_pumps"] = 50
	bad["pump_costs"] = []
	check(not bool(Validator.validate(bad)["ok"]), "oversized station rejected")

	bad = deep_copy(good)
	bad["canopy_upgrade_pumps"] = -1
	check(not bool(Validator.validate(bad)["ok"]), "negative upgrade bonus rejected")

	bad = deep_copy(good)
	bad["solution"] = [[0, "serve", 0]]
	check(not bool(Validator.validate(bad)["ok"]), "solution with invalid action rejected")

	bad = deep_copy(good)
	bad["solution"] = [[0, "dance", 0]]
	check(not bool(Validator.validate(bad)["ok"]), "solution with unknown action rejected")

	bad = deep_copy(good)
	bad["par_ticks"] = int(good["par_ticks"]) + 1
	check(not bool(Validator.validate(bad)["ok"]), "par_ticks mismatch rejected")

	bad = deep_copy(good)
	bad["par_ticks"] = 50
	var early: Array = []
	for e in (good["solution"] as Array):
		if int((e as Array)[0]) < 50:
			early.append(e)
	bad["solution"] = early
	check(not bool(Validator.validate(bad)["ok"]), "truncated solution rejected")

	bad = deep_copy(good)
	bad["solution"] = []
	check(not bool(Validator.validate(bad)["ok"]), "empty solution rejected")

	# A valid-looking solution that deadlocks the station (buy a pump with dry tank).
	var stuck_level: Dictionary = deep_copy(good)
	stuck_level["starting_money"] = 32
	stuck_level["starting_fuel"] = 0
	stuck_level["starting_pumps"] = 1
	stuck_level["tank_capacity"] = 20
	stuck_level["pump_base_cost"] = 25
	stuck_level["max_pumps"] = 2
	stuck_level["pump_costs"] = [25, 32]
	stuck_level["canopy_upgrade_costs"] = []
	stuck_level["canopy_upgrade_pumps"] = 0
	stuck_level["canopy_upgrade_queue"] = 0
	stuck_level["canopy_upgrade_tank"] = 0
	stuck_level["service_ticks"] = 3
	stuck_level["goal_coins"] = 100
	stuck_level["par_ticks"] = 20
	stuck_level["solution"] = [[0, "buy_pump", 0]]
	var stuck_res := Validator.validate(stuck_level)
	check(not bool(stuck_res["ok"]), "solution that deadlocks the station rejected")
	var stuck_msg := str(stuck_res["errors"])
	check(stuck_msg.find("stuck") >= 0, "deadlock error mentions stuck: %s" % stuck_msg)


func test_sweep() -> void:
	print("== gasstation sweep: %d seeds x 6 difficulties ==" % SEEDS_PER_DIFFICULTY)
	for d in range(1, 7):
		var t0 := Time.get_ticks_msec()
		var bad := 0
		var unupgraded := 0
		var unstaffed := 0
		var min_par := 1000000000
		var max_par := 0
		for i in SEEDS_PER_DIFFICULTY:
			var seed_value: int = i * 7919 + d * 104729 + 1
			var lvl: Dictionary = Gen.generate(seed_value, d)
			if lvl.is_empty():
				bad += 1
				continue
			var res := Validator.validate(lvl)
			if not bool(res["ok"]):
				bad += 1
				if bad <= 3:
					printerr("  seed=%d d=%d errors=%s" % [seed_value, d, str(res["errors"])])
			var par := int(lvl["par_ticks"])
			min_par = mini(min_par, par)
			max_par = maxi(max_par, par)
			if d >= 2 and not solution_has_action(lvl["solution"], "upgrade_canopy"):
				unupgraded += 1
			if d >= 2 and not solution_has_action(lvl["solution"], "hire_attendant"):
				unstaffed += 1
		check(bad == 0, "gasstation d=%d all seeds valid (bad=%d)" % [d, bad])
		if d >= 2:
			check(unupgraded == 0, "gasstation d=%d sweep exercises canopy upgrade (%d missing)" % [d, unupgraded])
			check(unstaffed == 0, "gasstation d=%d sweep exercises attendant (%d missing)" % [d, unstaffed])
		print("  d=%d  par=%d..%d ticks (%.1fs..%.1fs)  total=%d ms  invalid=%d" % [
			d, min_par, max_par, min_par * 0.1, max_par * 0.1, Time.get_ticks_msec() - t0, bad])


func test_daily() -> void:
	var daily_d := int(Gen.load_config()["daily_difficulty"])
	var params := Gen.difficulty_params(daily_d)
	print("== gasstation daily (50 dates, difficulty %d) ==" % daily_d)
	for i in 50:
		var dt := "2026-%02d-%02d" % [1 + i / 28, 1 + i % 28]
		var seed_value := Daily.for_date("gasstation", dt)
		var lvl := Gen.generate(seed_value, daily_d)
		var par := int(lvl["par_ticks"])
		check(int(lvl["difficulty"]) == daily_d, "daily difficulty (%s)" % dt)
		check(par >= int(params["par_min_ticks"]) and par <= int(params["par_max_ticks"]), "daily par in window (%s)" % dt)
		check(bool(Validator.validate(lvl)["ok"]), "daily gasstation level valid (%s)" % dt)
	var locked_seed := Daily.for_date("gasstation", "2026-12-28")
	check(locked_seed == LOCKED_SEED_2026_12_28, "gasstation locked seed 2026-12-28 unchanged")
	var locked_lvl := Gen.generate(locked_seed, daily_d)
	check(bool(Validator.validate(locked_lvl)["ok"]), "locked seed 2026-12-28 level valid")
	print("  gasstation seed 2026-12-28 = %d" % locked_seed)
