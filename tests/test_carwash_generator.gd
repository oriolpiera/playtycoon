extends SceneTree
## Headless tests for Car Wash Tycoon rules, policy, generator and validator.
## Run: godot --headless --path . -s tests/test_carwash_generator.gd

const Gen := preload("res://games/carwash/carwash_generator.gd")
const Rules := preload("res://games/carwash/carwash_rules.gd")
const Policy := preload("res://games/carwash/carwash_policy.gd")
const Validator := preload("res://games/carwash/carwash_validator.gd")
const Registry := preload("res://core/game_registry.gd")
const Daily := preload("res://core/daily_seed.gd")

const SEEDS_PER_DIFFICULTY := 60
const LOCKED_SEED_2026_12_28 := 270473913

var _failures := 0
var _checks := 0


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_config()
	test_bay_costs()
	test_actions()
	test_tick_flow()
	test_automations()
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
		"version": 1, "game": "carwash", "seed": 7, "difficulty": 4, "tick_ms": 100,
		"starting_money": 30, "starting_bays": 1, "queue_capacity": 4,
		"car_value": 10, "cashier_bonus": 5, "detailer_ticks": 2,
		"first_arrival_ticks": 2, "equipment_upgrade_ticks": 1,
		"equipment_upgrade_queue": 1, "bay_cost_growth": 1.25,
		"stage_ticks": 10, "arrival_ticks": 5, "bay_base_cost": 25,
		"max_bays": 2, "bay_costs": [25, 32],
		"detailer_cost": 30, "attendant_cost": 35, "cashier_cost": 40,
		"equipment_upgrade_costs": [20, 30],
		"goal_coins": 100, "par_ticks": 100, "solution": [],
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
	print("== carwash config ==")
	var cfg := Gen.load_config()
	check(int(cfg["max_difficulty"]) == 6, "max_difficulty 6")
	check(int(cfg["daily_difficulty"]) == 4, "daily default level 4")
	check(int(cfg["tick_ms"]) == 100, "tick_ms 100")
	check(int(cfg["starting_bays"]) == 1, "starts with one bay")
	check(int(cfg["starting_money"]) == 30, "starts with 30 coins")
	check(int(cfg["queue_capacity"]) == 4, "queue capacity 4")
	check(int(cfg["car_value"]) == 10, "car value 10")
	check(int(cfg["cashier_bonus"]) == 5, "cashier bonus 5")
	check(int(cfg["detailer_ticks"]) == 2, "detailer interval 2 ticks")
	check(int(cfg["first_arrival_ticks"]) == 2, "first arrival after 2 ticks")
	check(int(cfg["equipment_upgrade_ticks"]) == 1, "equipment upgrade -1 stage tick")
	check(int(cfg["equipment_upgrade_queue"]) == 1, "equipment upgrade +1 queue slot")
	check((cfg["difficulties"] as Array).size() == 6, "6 difficulty rows")
	for d in range(1, 7):
		var params := Gen.difficulty_params(d)
		check(int(params["level"]) == d, "params %d level" % d)
		check(int(params["goal_coins"]) % 10 == 0, "d=%d goal multiple of 10" % d)
		check(int(params["par_min_ticks"]) < int(params["par_max_ticks"]), "d=%d par window ordered" % d)
		check((params["equipment_upgrade_costs"] as Array).size() == 2, "d=%d two equipment upgrade tiers" % d)
		var upgrades: Array = params["equipment_upgrade_costs"]
		check(int(upgrades[0]) > 0 and int(upgrades[1]) > int(upgrades[0]), "d=%d equipment costs increasing" % d)
		check(int(params["max_bays"]) >= int(params["starting_bays"]) + 1, "d=%d room to buy bays" % d)
		check(int(params["max_bays"]) <= 3, "d=%d bay cap fits the world" % d)
		check(int(params["arrival_ticks"]) >= 1, "d=%d arrival interval positive" % d)
	check(int(Gen.difficulty_params(1)["goal_coins"]) == 100, "row 1 goal 100")
	check(int(Gen.difficulty_params(6)["goal_coins"]) == 6000, "row 6 goal 6000")
	check(Gen.difficulty_params(0)["level"] == 1 and Gen.difficulty_params(99)["level"] == 6, "difficulty clamps")
	check(Registry.title("carwash") == "CAR WASH TYCOON", "registry title")
	check(Registry.has_game("carwash"), "registry has carwash")
	check(ResourceLoader.exists(Registry.scene_path("carwash")), "carwash scene exists")
	check(Registry.resolve_difficulty("carwash", "daily", 0) == 4, "registry daily default")
	check(Registry.practice_difficulty("carwash") == 3, "practice default one notch lower")
	check(Registry.resolve_difficulty("carwash", "practice", 0) == 3, "registry practice default")
	check(Registry.max_difficulty("carwash") == 6, "registry max difficulty")


func test_bay_costs() -> void:
	print("== carwash bay costs ==")
	var expected_28 := [28, 35, 44, 55, 69, 86, 107, 134, 167, 209, 261]
	for n in expected_28.size():
		check(Rules.bay_cost(28, n) == int(expected_28[n]), "bay_cost(28, %d) == %d" % [n, expected_28[n]])
	var expected_25 := [25, 32, 40, 49, 62]
	for n in expected_25.size():
		check(Rules.bay_cost(25, n) == int(expected_25[n]), "bay_cost(25, %d) == %d" % [n, expected_25[n]])
	check(Rules.bay_cost(32, 13) == 583, "bay_cost(32, 13) == 583")
	check(Rules.bay_cost(28, 0) == 28, "first bay costs base cost")
	for n in range(1, 16):
		check(Rules.bay_cost(28, n) > Rules.bay_cost(28, n - 1), "bay_cost increases at %d" % n)


func test_actions() -> void:
	print("== carwash actions ==")
	var level := make_level()
	var state := Rules.new_state(level)
	check(int(state["tick"]) == 0, "initial tick")
	check(int(state["money"]) == 30, "initial money")
	check(int(state["earned"]) == 0, "initial earned")
	check(int(state["bays"]) == 1, "initial bays")
	check((state["bay_stage"] as Array) == [-1], "initial bay empty")
	check((state["bay_progress"] as Array) == [0], "initial progress 0")
	check((state["bay_work_tick"] as Array) == [-1], "initial work tick -1")
	check(int(state["queue"]) == 0, "initial queue empty")
	check(int(state["arrival_timer"]) == 2, "initial arrival timer")
	check(int(state["equipment_level"]) == 0, "initial equipment level")
	check(not bool(state["detailer_hired"]) and not bool(state["attendant_hired"]) and not bool(state["cashier_hired"]), "nobody hired")
	check(int(state["cars_washed"]) == 0 and int(state["stage_works"]) == 0, "initial stats zero")

	# load_bay + work through four stages and payment.
	var lv2 := make_level({"stage_ticks": 2})
	var s1 := Rules.new_state(lv2)
	check(not Rules.apply_action(lv2, s1, "load_bay", 0), "load_bay rejected with empty queue")
	s1["queue"] = 1
	check(Rules.apply_action(lv2, s1, "load_bay", 0), "load_bay with queued car")
	check(int(s1["queue"]) == 0 and (s1["bay_stage"] as Array) == [0] and int(s1["cars_loaded"]) == 1, "load_bay effect")
	check(not Rules.apply_action(lv2, s1, "load_bay", 0), "load_bay rejected when bay occupied")
	check(not Rules.apply_action(lv2, s1, "load_bay", 1), "load_bay out-of-range bay rejected")
	check(Rules.apply_action(lv2, s1, "work", 0), "work first tick of pre-rinse")
	check(int((s1["bay_progress"] as Array)[0]) == 1, "progress 1 after first work")
	check(not Rules.apply_action(lv2, s1, "work", 0), "same bay cannot be worked twice in one tick")
	check(not Rules.apply_action(lv2, s1, "work", 1), "work out-of-range bay rejected")
	s1["tick"] = 1
	check(Rules.apply_action(lv2, s1, "work", 0), "work completes pre-rinse stage")
	check((s1["bay_stage"] as Array) == [1] and (s1["bay_progress"] as Array) == [0], "car advances to soap stage")
	# Finish the remaining three stages (2 works each).
	var tick := 2
	for _i in 6:
		s1["tick"] = tick
		check(Rules.apply_action(lv2, s1, "work", 0), "continue watching stage at tick %d" % tick)
		tick += 1
	check((s1["bay_stage"] as Array) == [-1], "bay empty after final stage")
	check(int(s1["earned"]) == 10 and int(s1["money"]) == 40, "completed car pays car_value")
	check(int(s1["cars_washed"]) == 1, "cars_washed stat")
	check(int(s1["stage_works"]) == 8, "stage_works stat")
	check(not Rules.apply_action(lv2, s1, "work", 0), "empty bay cannot be worked")

	# Cashier adds bonus to each completed car.
	var lv_bonus := make_level({"stage_ticks": 1})
	var sb := Rules.new_state(lv_bonus)
	sb["queue"] = 1
	sb["cashier_hired"] = true
	Rules.apply_action(lv_bonus, sb, "load_bay", 0)
	for t in Rules.STAGE_COUNT:
		sb["tick"] = t
		check(Rules.apply_action(lv_bonus, sb, "work", 0), "one-tick stage %d" % t)
	check(int(sb["earned"]) == 15 and int(sb["money"]) == 45, "cashier bonus paid with car")

	# buy_bay prices grow and respect the cap.
	var s2 := Rules.new_state(make_level({"starting_money": 100, "max_bays": 3, "bay_costs": [25, 32, 40]}))
	check(Rules.next_bay_cost(make_level({"max_bays": 3, "bay_costs": [25, 32, 40]}), s2) == 32, "next bay cost at 1 owned")
	check(Rules.apply_action(make_level({"max_bays": 3, "bay_costs": [25, 32, 40]}), s2, "buy_bay"), "buy second bay")
	check(int(s2["money"]) == 68 and int(s2["bays"]) == 2, "second bay cost 32")
	check((s2["bay_stage"] as Array).size() == 2 and (s2["bay_stage"] as Array) == [-1, -1], "new bay arrays appended")
	check(int(s2["bays_bought"]) == 1, "bays_bought stat")
	check(Rules.apply_action(make_level({"max_bays": 3, "bay_costs": [25, 32, 40]}), s2, "buy_bay"), "buy third bay")
	check(int(s2["money"]) == 28 and int(s2["bays"]) == 3 and (s2["bay_stage"] as Array).size() == 3, "third bay cost 40")
	check(not Rules.apply_action(make_level({"max_bays": 3, "bay_costs": [25, 32, 40]}), s2, "buy_bay"), "bay cap blocks buying")
	check(Rules.next_bay_cost(make_level({"max_bays": 3, "bay_costs": [25, 32, 40]}), s2) == -1, "no next bay at cap")
	var s2b := Rules.new_state(make_level())
	s2b["money"] = 31
	check(not Rules.apply_action(make_level(), s2b, "buy_bay"), "buy_bay rejected when one coin short")

	# upgrade_equipment: costs, stage speed, queue capacity.
	var s3 := Rules.new_state(make_level({"starting_money": 100}))
	check(Rules.next_equipment_upgrade_cost(make_level(), s3) == 20, "first equipment upgrade cost 20")
	check(Rules.stage_ticks(make_level(), s3) == 10 and Rules.queue_capacity(make_level(), s3) == 4, "base stage and queue values")
	check(Rules.apply_action(make_level(), s3, "upgrade_equipment"), "first equipment upgrade")
	check(int(s3["money"]) == 80 and int(s3["equipment_level"]) == 1, "equipment level 1")
	check(Rules.stage_ticks(make_level(), s3) == 9 and Rules.queue_capacity(make_level(), s3) == 5, "equipment level 1 bonuses")
	check(int(s3["equipment_upgrades_bought"]) == 1, "equipment upgrade stat")
	check(Rules.apply_action(make_level(), s3, "upgrade_equipment"), "second equipment upgrade")
	check(int(s3["money"]) == 50 and int(s3["equipment_level"]) == 2, "equipment level 2")
	check(Rules.stage_ticks(make_level(), s3) == 8 and Rules.queue_capacity(make_level(), s3) == 6, "equipment level 2 bonuses")
	check(not Rules.apply_action(make_level(), s3, "upgrade_equipment"), "no equipment upgrade beyond final tier")
	check(Rules.next_equipment_upgrade_cost(make_level(), s3) == -1, "no equipment upgrade cost at max")
	var s3b := Rules.new_state(make_level({"starting_money": 19}))
	check(not Rules.apply_action(make_level(), s3b, "upgrade_equipment"), "upgrade_equipment rejected when short")
	# Stage ticks floor at 1.
	var lv_floor := make_level({"stage_ticks": 2, "equipment_upgrade_costs": [10, 20, 30]})
	var s3c := Rules.new_state(make_level({"stage_ticks": 2, "starting_money": 100, "equipment_upgrade_costs": [10, 20, 30]}))
	for _i in 3:
		Rules.apply_action(lv_floor, s3c, "upgrade_equipment")
	check(Rules.stage_ticks(lv_floor, s3c) == 1, "stage_ticks floors at 1")

	# hire_detailer / hire_attendant / hire_cashier.
	var s4 := Rules.new_state(make_level({"starting_money": 200}))
	check(Rules.apply_action(make_level({"starting_money": 200}), s4, "hire_detailer"), "hire detailer")
	check(int(s4["money"]) == 170 and bool(s4["detailer_hired"]) and int(s4["detailer_timer"]) == 2, "detailer hired with timer")
	check(not Rules.apply_action(make_level({"starting_money": 200}), s4, "hire_detailer"), "cannot hire detailer twice")
	check(Rules.apply_action(make_level({"starting_money": 200}), s4, "hire_attendant"), "hire attendant")
	check(int(s4["money"]) == 135 and bool(s4["attendant_hired"]), "attendant hired")
	check(not Rules.apply_action(make_level({"starting_money": 200}), s4, "hire_attendant"), "cannot hire attendant twice")
	check(Rules.apply_action(make_level({"starting_money": 200}), s4, "hire_cashier"), "hire cashier")
	check(int(s4["money"]) == 95 and bool(s4["cashier_hired"]), "cashier hired")
	check(not Rules.apply_action(make_level({"starting_money": 200}), s4, "hire_cashier"), "cannot hire cashier twice")
	var s4b := Rules.new_state(make_level({"starting_money": 29}))
	check(not Rules.apply_action(make_level({"starting_money": 29}), s4b, "hire_detailer"), "detailer rejected when short")
	s4b["money"] = 34
	check(not Rules.apply_action(make_level({"starting_money": 29}), s4b, "hire_attendant"), "attendant rejected when short")
	s4b["money"] = 39
	check(not Rules.apply_action(make_level({"starting_money": 29}), s4b, "hire_cashier"), "cashier rejected when short")

	# Invalid actions are strict no-ops.
	var s5 := Rules.new_state(make_level())
	s5["money"] = 0
	var before := JSON.stringify(s5)
	check(not Rules.apply_action(make_level(), s5, "load_bay", 0), "invalid load_bay")
	check(not Rules.apply_action(make_level(), s5, "work", 0), "invalid work")
	check(not Rules.apply_action(make_level(), s5, "buy_bay"), "invalid buy_bay")
	check(not Rules.apply_action(make_level(), s5, "upgrade_equipment"), "invalid upgrade_equipment")
	check(not Rules.apply_action(make_level(), s5, "hire_detailer"), "invalid hire_detailer")
	check(not Rules.apply_action(make_level(), s5, "hire_attendant"), "invalid hire_attendant")
	check(not Rules.apply_action(make_level(), s5, "hire_cashier"), "invalid hire_cashier")
	check(not Rules.apply_action(make_level(), s5, "dance"), "unknown action rejected")
	check(JSON.stringify(s5) == before, "invalid actions do not mutate state")

	# clone_state is deep.
	var s6 := Rules.new_state(make_level())
	s6["bay_stage"] = [2]
	s6["bay_progress"] = [3]
	s6["bay_work_tick"] = [4]
	var cl := Rules.clone_state(s6)
	(cl["bay_stage"] as Array).append(9)
	(cl["bay_progress"] as Array).append(9)
	(cl["bay_work_tick"] as Array).append(9)
	cl["money"] = 0
	check(s6["money"] != 0 and (s6["bay_stage"] as Array) == [2] and (s6["bay_progress"] as Array) == [3] and (s6["bay_work_tick"] as Array) == [4], "clone_state is deep")


func test_tick_flow() -> void:
	print("== carwash tick flow ==")
	var level := make_level({"arrival_ticks": 3, "first_arrival_ticks": 2, "queue_capacity": 2})
	var state := Rules.new_state(level)
	Rules.step(level, state)
	check(int(state["tick"]) == 1 and int(state["cars_spawned"]) == 0 and int(state["queue"]) == 0, "no arrival before first_arrival_ticks")
	Rules.step(level, state)
	check(int(state["tick"]) == 2 and int(state["cars_spawned"]) == 1 and int(state["queue"]) == 1, "first car arrives on tick 2")
	Rules.step(level, state)
	check(int(state["cars_spawned"]) == 1 and int(state["queue"]) == 1, "no arrival on the next tick")
	Rules.step(level, state)
	Rules.step(level, state)
	check(int(state["cars_spawned"]) == 2 and int(state["queue"]) == 2, "second car arrives after arrival_ticks")
	Rules.step(level, state)
	Rules.step(level, state)
	Rules.step(level, state)
	Rules.step(level, state)
	check(int(state["queue"]) == 2 and int(state["cars_spawned"]) == 2, "queue caps at queue_capacity")

	# Player actions run before arrivals; duplicate work on one bay in a tick is ignored.
	var lv2 := make_level({"stage_ticks": 2, "arrival_ticks": 50, "first_arrival_ticks": 50})
	var s2 := Rules.new_state(lv2)
	s2["queue"] = 2
	Rules.step(lv2, s2, [["load_bay", 0], ["work", 0], ["work", 0]])
	check(int(s2["queue"]) == 1 and (s2["bay_stage"] as Array) == [0], "load_bay applied in action phase")
	check(int((s2["bay_progress"] as Array)[0]) == 1, "only one work applied to a bay per tick")
	check(int(s2["stage_works"]) == 1, "stage_works counts accepted work")
	Rules.step(lv2, s2, [["work", 0]])
	check((s2["bay_stage"] as Array) == [1], "second work advances stage")
	Rules.step(lv2, s2)
	Rules.step(lv2, s2, [["work", 0]])
	Rules.step(lv2, s2, [["work", 0]])
	check((s2["bay_stage"] as Array) == [2], "stage progress holds when away")
	Rules.step(lv2, s2, [["work", 0]])
	Rules.step(lv2, s2, [["work", 0]])
	check((s2["bay_stage"] as Array) == [3], "third stage done")
	Rules.step(lv2, s2, [["work", 0]])
	Rules.step(lv2, s2, [["work", 0]])
	check((s2["bay_stage"] as Array) == [-1], "final stage frees the bay")
	check(int(s2["earned"]) == 10 and int(s2["cars_washed"]) == 1, "car pays on final stage tick")

	# Loading and working in the same tick advances the freshly loaded bay by
	# one stage; a one-tick car then needs one work per remaining stage.
	var lv3 := make_level({"stage_ticks": 1, "arrival_ticks": 50, "first_arrival_ticks": 50})
	var s3 := Rules.new_state(lv3)
	s3["queue"] = 1
	Rules.step(lv3, s3, [["load_bay", 0], ["work", 0]])
	check((s3["bay_stage"] as Array) == [1] and int(s3["earned"]) == 0, "load + work completes only the first stage")
	for _i in 3:
		Rules.step(lv3, s3, [["work", 0]])
	check(int(s3["earned"]) == 10 and int(s3["cars_washed"]) == 1, "one-tick car washed once after four stages")
	check((s3["bay_stage"] as Array) == [-1], "one-tick car frees the bay")


func test_automations() -> void:
	print("== carwash automations ==")
	# Detailer works on its interval, always on the first eligible active bay.
	var level := make_level({"stage_ticks": 2, "starting_money": 100, "first_arrival_ticks": 50, "arrival_ticks": 50})
	var s1 := Rules.new_state(level)
	check(Rules.apply_action(level, s1, "hire_detailer"), "detailer hired for automation test")
	check(int(s1["detailer_timer"]) == 2, "detailer timer starts full")
	s1["queue"] = 2
	Rules.apply_action(level, s1, "load_bay", 0)
	Rules.step(level, s1)
	check(int((s1["bay_progress"] as Array)[0]) == 0 and int(s1["detailer_timer"]) == 1, "detailer not ready on first tick")
	Rules.step(level, s1)
	check(int((s1["bay_progress"] as Array)[0]) == 1 and int(s1["detailer_timer"]) == 2, "detailer works after detailer_ticks")
	check(int(s1["detailer_timer"]) == 2, "detailer timer resets after working")
	Rules.step(level, s1)
	check(int((s1["bay_progress"] as Array)[0]) == 1 and int(s1["detailer_timer"]) == 1, "detailer cools down")
	Rules.step(level, s1)
	check((s1["bay_stage"] as Array) == [1] and int((s1["bay_progress"] as Array)[0]) == 0, "detailer completes stage")

	# Detailer skips the bay worked by the player and hits the other bay.
	var lv2 := make_level({"stage_ticks": 5, "starting_money": 100, "max_bays": 2, "bay_costs": [25, 32], "first_arrival_ticks": 50, "arrival_ticks": 50})
	var s2 := Rules.new_state(lv2)
	check(Rules.apply_action(lv2, s2, "hire_detailer"), "detailer hired")
	s2["detailer_timer"] = 0
	s2["bays"] = 2
	s2["bay_stage"] = [0, 0]
	s2["bay_progress"] = [0, 0]
	s2["bay_work_tick"] = [-1, -1]
	Rules.step(lv2, s2, [["work", 0]])
	check(int((s2["bay_progress"] as Array)[0]) == 1, "player worked bay 0")
	check(int((s2["bay_progress"] as Array)[1]) == 1, "detailer worked bay 1 in parallel")
	check(int(s2["stage_works"]) == 2, "two works in the tick across bays")

	# Detailer waits when only the player-worked bay is active, then fires next tick.
	var lv3 := make_level({"stage_ticks": 5, "starting_money": 100, "first_arrival_ticks": 50, "arrival_ticks": 50})
	var s3 := Rules.new_state(lv3)
	Rules.apply_action(lv3, s3, "hire_detailer")
	s3["detailer_timer"] = 0
	s3["bay_stage"] = [0]
	s3["bay_progress"] = [0]
	Rules.step(lv3, s3, [["work", 0]])
	check(int((s3["bay_progress"] as Array)[0]) == 1 and int(s3["detailer_timer"]) == 0, "detailer skips player-worked single bay")
	Rules.step(lv3, s3)
	check(int((s3["bay_progress"] as Array)[0]) == 2 and int(s3["detailer_timer"]) == 2, "detailer works when player is away")

	# Attendant auto-loads every empty bay from the queue.
	var lv4 := make_level({"starting_money": 100, "max_bays": 2, "bay_costs": [25, 32], "first_arrival_ticks": 50, "arrival_ticks": 50})
	var s4 := Rules.new_state(lv4)
	check(Rules.apply_action(lv4, s4, "hire_attendant"), "attendant hired")
	s4["bays"] = 2
	s4["bay_stage"] = [-1, -1]
	s4["bay_progress"] = [0, 0]
	s4["bay_work_tick"] = [-1, -1]
	s4["queue"] = 3
	Rules.step(lv4, s4)
	check((s4["bay_stage"] as Array) == [0, 0], "attendant loaded both empty bays")
	check(int(s4["queue"]) == 1 and int(s4["cars_loaded"]) == 2, "attendant consumed two queued cars")
	Rules.step(lv4, s4)
	check((s4["bay_stage"] as Array) == [0, 0] and int(s4["queue"]) == 1, "attendant leaves busy bays alone")

	# Equipment upgrade reduces stage ticks for active work and grows queue cap.
	var lv5 := make_level({"stage_ticks": 3, "starting_money": 100, "first_arrival_ticks": 50, "arrival_ticks": 50})
	var s5 := Rules.new_state(lv5)
	check(Rules.apply_action(lv5, s5, "upgrade_equipment"), "equipment upgraded")
	check(Rules.stage_ticks(lv5, s5) == 2, "equipment reduces stage ticks")
	check(Rules.queue_capacity(lv5, s5) == 5, "equipment grows queue capacity")
	s5["queue"] = 1
	Rules.apply_action(lv5, s5, "load_bay", 0)
	Rules.step(lv5, s5, [["work", 0]])
	Rules.step(lv5, s5, [["work", 0]])
	check((s5["bay_stage"] as Array) == [1], "two works complete a stage with upgraded equipment")


func test_win_and_stuck() -> void:
	print("== carwash win & stuck ==")
	var level := make_level({"goal_coins": 100})
	var s1 := Rules.new_state(level)
	s1["earned"] = 99
	check(not Rules.is_won(level, s1), "not won below goal")
	s1["earned"] = 100
	check(Rules.is_won(level, s1), "won at goal")
	var lv_win := make_level({"goal_coins": 10, "stage_ticks": 1, "first_arrival_ticks": 50, "arrival_ticks": 50})
	var s1b := Rules.new_state(lv_win)
	s1b["queue"] = 1
	Rules.step(lv_win, s1b, [["load_bay", 0], ["work", 0]])
	check(int(s1b["earned"]) == 0 and (s1b["bay_stage"] as Array) == [1], "first stage done before winning stage")
	Rules.step(lv_win, s1b, [["work", 0]])
	Rules.step(lv_win, s1b, [["work", 0]])
	check(int(s1b["earned"]) == 0 and (s1b["bay_stage"] as Array) == [3], "final stage ready")
	Rules.step(lv_win, s1b, [["work", 0]])
	check(int(s1b["earned"]) == 10 and Rules.is_won(lv_win, s1b), "final stage pays and wins on the tick")

	# Stuck (a): no bays and cannot afford the first one.
	var lv2 := make_level({"starting_bays": 0, "starting_money": 24, "max_bays": 2, "bay_costs": [25, 32]})
	var s2 := Rules.new_state(lv2)
	check(Rules.is_stuck(lv2, s2), "stuck: no bays and cannot buy the first")
	s2["money"] = 25
	check(not Rules.is_stuck(lv2, s2), "not stuck when first bay is affordable")
	s2["money"] = 0
	s2["earned"] = 100
	check(not Rules.is_stuck(lv2, s2), "won is never stuck")
	# A max_bays=0 level with no bay costs is also stuck.
	var lv_nobay := make_level({"starting_bays": 0, "max_bays": 0, "bay_costs": [], "starting_money": 999})
	check(Rules.is_stuck(lv_nobay, Rules.new_state(lv_nobay)), "stuck: no bay costs at all")

	# Stuck (b): zero queue capacity with no active or queued car.
	var lv3 := make_level({"queue_capacity": 0, "starting_money": 0})
	var s3 := Rules.new_state(lv3)
	check(Rules.is_stuck(lv3, s3), "stuck: zero queue capacity and empty bay")
	s3["queue"] = 1
	check(not Rules.is_stuck(lv3, s3), "not stuck with a queued car")
	s3["queue"] = 0
	s3["bay_stage"] = [0]
	check(not Rules.is_stuck(lv3, s3), "not stuck with an active car")

	# Stuck state is reached by simulation when no bays exist.
	var lv4 := make_level({"starting_bays": 0, "starting_money": 0, "max_bays": 2, "bay_costs": [25, 32]})
	var s4 := Rules.new_state(lv4)
	Rules.step(lv4, s4)
	check(Rules.is_stuck(lv4, s4), "simulation drifts into stuck with no bays")


func test_policy() -> void:
	print("== carwash policy ==")
	# Priority order on a crafted state.
	var level := make_level({"starting_money": 30})
	var s1 := Rules.new_state(level)
	s1["money"] = 100
	s1["queue"] = 2
	var acts := Policy.actions_for_tick(level, s1)
	var got: Array = []
	for a in acts:
		got.append("%s:%d" % [str((a as Array)[0]), int((a as Array)[1])])
	var expected := ["load_bay:0", "buy_bay:0", "hire_detailer:0", "upgrade_equipment:0"]
	check(got == expected, "policy priority order: %s" % str(got))
	check(int(s1["queue"]) == 2 and int(s1["money"]) == 100 and int(s1["bays"]) == 1, "policy does not mutate the input state")

	# Policy with the attendant works instead of loading manually.
	var s2 := Rules.new_state(level)
	s2["money"] = 0
	s2["queue"] = 1
	s2["bay_stage"] = [0]
	s2["attendant_hired"] = true
	var acts2 := Policy.actions_for_tick(level, s2)
	var got2: Array = []
	for a in acts2:
		got2.append("%s:%d" % [str((a as Array)[0]), int((a as Array)[1])])
	check(got2 == ["work:0"], "policy works while attendant handles the queue: %s" % str(got2))

	# Policy splits player and detailer across two active bays.
	var s3 := Rules.new_state(level)
	s3["money"] = 0
	s3["bays"] = 2
	s3["bay_stage"] = [0, 0]
	s3["bay_progress"] = [0, 0]
	s3["bay_work_tick"] = [-1, -1]
	s3["detailer_hired"] = true
	var acts3 := Policy.actions_for_tick(level, s3)
	check(acts3.size() == 1, "policy emits one move action for two active bays")
	if not acts3.is_empty():
		check(str((acts3[0] as Array)[0]) == "work" and int((acts3[0] as Array)[1]) == 1, "policy works the second bay so the detailer gets the first")

	# End-to-end: policy solves generated levels and uses the upgrades/helpers.
	for d in [2, 4, 6]:
		var lvl := Gen.generate(4242, d)
		var res := Policy.solve(lvl)
		check(bool(res["won"]), "d=%d policy wins" % d)
		check(int(res["par_ticks"]) == int(lvl["par_ticks"]), "d=%d policy par matches level" % d)
		check(solution_has_action(lvl["solution"], "buy_bay"), "d=%d solution buys a bay" % d)
		check(solution_has_action(lvl["solution"], "hire_detailer"), "d=%d solution hires the detailer" % d)
		check(solution_has_action(lvl["solution"], "upgrade_equipment"), "d=%d solution upgrades equipment" % d)
		check(solution_has_action(lvl["solution"], "hire_cashier"), "d=%d solution hires the cashier" % d)
		check(solution_has_action(lvl["solution"], "hire_attendant"), "d=%d solution hires the attendant" % d)
		var final_state := replay(lvl, lvl["solution"])
		check(Rules.is_won(lvl, final_state), "d=%d replay wins" % d)
		check(not Rules.is_stuck(lvl, final_state), "d=%d replay never stuck" % d)
		check(int(final_state["equipment_level"]) >= 1, "d=%d replay upgrades equipment" % d)
		check(int(final_state["bays"]) >= 2, "d=%d replay uses at least two bays" % d)
		check(bool(final_state["cashier_hired"]) and bool(final_state["detailer_hired"]) and bool(final_state["attendant_hired"]), "d=%d replay hires all helpers" % d)


func test_determinism() -> void:
	print("== carwash determinism ==")
	for d in range(1, 7):
		for seed_value in [0, 1, 42, 20261228, 0x7fffffff]:
			var a := Gen.generate(seed_value, d)
			var b := Gen.generate(seed_value, d)
			check(JSON.stringify(a) == JSON.stringify(b), "same seed+difficulty identical (seed=%d d=%d)" % [seed_value, d])
	check(JSON.stringify(Gen.generate(111, 3)) != JSON.stringify(Gen.generate(112, 3)), "different seeds differ")
	check(JSON.stringify(Gen.generate(5, 0)) == JSON.stringify(Gen.generate(5, 1)), "difficulty clamped low")
	check(JSON.stringify(Gen.generate(5, 99)) == JSON.stringify(Gen.generate(5, 6)), "difficulty clamped high")


func test_invariants() -> void:
	print("== carwash invariants ==")
	for d in range(1, 7):
		var params := Gen.difficulty_params(d)
		var lvl := Gen.generate(4242, d)
		check(str(lvl["game"]) == "carwash", "d=%d game id" % d)
		check(int(lvl["version"]) == 1, "d=%d version" % d)
		check(int(lvl["seed"]) == 4242, "d=%d seed echoed" % d)
		check(int(lvl["difficulty"]) == d, "d=%d difficulty" % d)
		check(int(lvl["tick_ms"]) == 100, "d=%d tick_ms" % d)
		check(int(lvl["starting_money"]) == int(params["starting_money"]), "d=%d starting_money" % d)
		check(int(lvl["starting_bays"]) == int(params["starting_bays"]), "d=%d starting_bays" % d)
		check(int(lvl["queue_capacity"]) == int(params["queue_capacity"]), "d=%d queue_capacity" % d)
		check(int(lvl["car_value"]) == int(params["car_value"]), "d=%d car_value" % d)
		check(int(lvl["cashier_bonus"]) == int(params["cashier_bonus"]), "d=%d cashier_bonus" % d)
		check(int(lvl["detailer_ticks"]) == int(params["detailer_ticks"]), "d=%d detailer_ticks" % d)
		check(int(lvl["first_arrival_ticks"]) == int(params["first_arrival_ticks"]), "d=%d first_arrival_ticks" % d)
		check(int(lvl["equipment_upgrade_ticks"]) == int(params["equipment_upgrade_ticks"]), "d=%d equipment_upgrade_ticks" % d)
		check(int(lvl["equipment_upgrade_queue"]) == int(params["equipment_upgrade_queue"]), "d=%d equipment_upgrade_queue" % d)
		check(int(lvl["arrival_ticks"]) == int(params["arrival_ticks"]), "d=%d arrival_ticks" % d)
		check(int(lvl["max_bays"]) == int(params["max_bays"]), "d=%d max_bays" % d)

		# Jitter stays in the documented ranges.
		var goal := int(lvl["goal_coins"])
		var base_goal := int(params["goal_coins"])
		check(goal % 10 == 0 and goal >= 50, "d=%d goal multiple of 10" % d)
		check(absf(float(goal - base_goal)) <= float(base_goal) * 0.10 + 10.0, "d=%d goal within jitter" % d)
		check(absi(int(lvl["stage_ticks"]) - int(params["stage_ticks"])) <= 1, "d=%d stage_ticks within jitter" % d)
		check(absi(int(lvl["bay_base_cost"]) - int(params["bay_base_cost"])) <= 2, "d=%d bay_base_cost within jitter" % d)
		check(int(lvl["detailer_cost"]) % 5 == 0 and absi(int(lvl["detailer_cost"]) - int(params["detailer_cost"])) <= 5, "d=%d detailer cost within jitter" % d)
		check(int(lvl["attendant_cost"]) % 5 == 0 and absi(int(lvl["attendant_cost"]) - int(params["attendant_cost"])) <= 5, "d=%d attendant cost within jitter" % d)
		check(int(lvl["cashier_cost"]) % 5 == 0 and absi(int(lvl["cashier_cost"]) - int(params["cashier_cost"])) <= 5, "d=%d cashier cost within jitter" % d)
		check(lvl["equipment_upgrade_costs"] == params["equipment_upgrade_costs"], "d=%d equipment costs from table" % d)

		# Derived tables and par window.
		var costs: Array = lvl["bay_costs"]
		check(costs.size() == int(lvl["max_bays"]), "d=%d bay_costs length" % d)
		for n in costs.size():
			check(int(costs[n]) == Rules.bay_cost(int(lvl["bay_base_cost"]), n), "d=%d bay_costs[%d] formula" % [d, n])
		var par := int(lvl["par_ticks"])
		check(par >= int(params["par_min_ticks"]) and par <= int(params["par_max_ticks"]), "d=%d par inside window (%d)" % [d, par])
		check((lvl["solution"] as Array).size() > 0, "d=%d solution non-empty" % d)
		check(bool(Validator.validate(lvl)["ok"]), "d=%d level validates" % d)

	# Per-seed jitter really varies.
	var goals := {}
	var stage_values := {}
	var helper_costs := {}
	for i in 20:
		var lvl2 := Gen.generate(1000 + i, 4)
		goals[int(lvl2["goal_coins"])] = true
		stage_values[int(lvl2["stage_ticks"])] = true
		helper_costs[int(lvl2["cashier_cost"])] = true
	check(goals.size() > 3, "goal jitters across seeds (%d values)" % goals.size())
	check(stage_values.size() > 1, "stage_ticks jitters across seeds")
	check(helper_costs.size() > 1, "helper cost jitters across seeds")


func test_rejects_bad_levels() -> void:
	print("== carwash validator negatives ==")
	var good := Gen.generate(4242, 4)
	check(bool(Validator.validate(good)["ok"]), "generated level is valid")

	var bad: Dictionary = deep_copy(good)
	bad["game"] = "hotel"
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
	bad["bay_cost_growth"] = 1.5
	check(not bool(Validator.validate(bad)["ok"]), "growth != 1.25 rejected")

	var bad_costs: Array = (deep_copy(good["bay_costs"]) as Array)
	bad_costs[1] = int(bad_costs[1]) + 1
	bad = deep_copy(good)
	bad["bay_costs"] = bad_costs
	check(not bool(Validator.validate(bad)["ok"]), "bay_costs off formula rejected")

	bad = deep_copy(good)
	(bad["bay_costs"] as Array).append(999)
	check(not bool(Validator.validate(bad)["ok"]), "bay_costs wrong length rejected")

	bad = deep_copy(good)
	bad["equipment_upgrade_costs"] = [190, 100]
	check(not bool(Validator.validate(bad)["ok"]), "equipment upgrade costs not increasing rejected")

	bad = deep_copy(good)
	bad["max_bays"] = 50
	bad["bay_costs"] = []
	check(not bool(Validator.validate(bad)["ok"]), "oversized car wash rejected")

	bad = deep_copy(good)
	bad["equipment_upgrade_queue"] = -1
	check(not bool(Validator.validate(bad)["ok"]), "negative upgrade bonus rejected")

	bad = deep_copy(good)
	bad["solution"] = [[0, "work", 0]]
	check(not bool(Validator.validate(bad)["ok"]), "solution with invalid action rejected")

	bad = deep_copy(good)
	bad["solution"] = [[0, "dance", 0]]
	check(not bool(Validator.validate(bad)["ok"]), "solution with unknown action rejected")

	bad = deep_copy(good)
	bad["par_ticks"] = int(good["par_ticks"]) + 1
	check(not bool(Validator.validate(bad)["ok"]), "par_ticks mismatch rejected")

	bad = deep_copy(good)
	var early: Array = []
	for e in (good["solution"] as Array):
		if int((e as Array)[0]) < 50:
			early.append(e)
	bad["par_ticks"] = 50
	bad["solution"] = early
	check(not bool(Validator.validate(bad)["ok"]), "truncated solution rejected")

	bad = deep_copy(good)
	bad["solution"] = []
	check(not bool(Validator.validate(bad)["ok"]), "empty solution rejected")

	# A valid-looking solution that deadlocks the car wash (no bays, upgrade
	# burns the coins needed for the first bay).
	var stuck_level: Dictionary = deep_copy(good)
	stuck_level["starting_bays"] = 0
	stuck_level["starting_money"] = 10
	stuck_level["equipment_upgrade_costs"] = [5]
	stuck_level["bay_base_cost"] = 25
	stuck_level["bay_costs"] = [25, 32, 40]
	stuck_level["max_bays"] = 3
	stuck_level["goal_coins"] = 100
	stuck_level["par_ticks"] = 5
	stuck_level["solution"] = [[0, "upgrade_equipment", 0]]
	var stuck_res := Validator.validate(stuck_level)
	check(not bool(stuck_res["ok"]), "solution that deadlocks the car wash rejected")
	var stuck_msg := str(stuck_res["errors"])
	check(stuck_msg.find("stuck") >= 0, "deadlock error mentions stuck: %s" % stuck_msg)


func test_sweep() -> void:
	print("== carwash sweep: %d seeds x 6 difficulties ==" % SEEDS_PER_DIFFICULTY)
	for d in range(1, 7):
		var t0 := Time.get_ticks_msec()
		var bad := 0
		var missing_bay := 0
		var missing_detailer := 0
		var missing_equipment := 0
		var missing_cashier := 0
		var missing_attendant := 0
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
			if d >= 2:
				if not solution_has_action(lvl["solution"], "buy_bay"):
					missing_bay += 1
				if not solution_has_action(lvl["solution"], "hire_detailer"):
					missing_detailer += 1
				if not solution_has_action(lvl["solution"], "upgrade_equipment"):
					missing_equipment += 1
				if not solution_has_action(lvl["solution"], "hire_cashier"):
					missing_cashier += 1
				if not solution_has_action(lvl["solution"], "hire_attendant"):
					missing_attendant += 1
		check(bad == 0, "carwash d=%d all seeds valid (bad=%d)" % [d, bad])
		if d >= 2:
			check(missing_bay == 0, "carwash d=%d sweep buys bays (%d missing)" % [d, missing_bay])
			check(missing_detailer == 0, "carwash d=%d sweep hires detailer (%d missing)" % [d, missing_detailer])
			check(missing_equipment == 0, "carwash d=%d sweep upgrades equipment (%d missing)" % [d, missing_equipment])
			check(missing_cashier == 0, "carwash d=%d sweep hires cashier (%d missing)" % [d, missing_cashier])
			check(missing_attendant == 0, "carwash d=%d sweep hires attendant (%d missing)" % [d, missing_attendant])
		print("  d=%d  par=%d..%d ticks (%.1fs..%.1fs)  total=%d ms  invalid=%d" % [
			d, min_par, max_par, min_par * 0.1, max_par * 0.1, Time.get_ticks_msec() - t0, bad])


func test_daily() -> void:
	var daily_d := int(Gen.load_config()["daily_difficulty"])
	var params := Gen.difficulty_params(daily_d)
	print("== carwash daily (50 dates, difficulty %d) ==" % daily_d)
	for i in 50:
		var dt := "2026-%02d-%02d" % [1 + i / 28, 1 + i % 28]
		var seed_value := Daily.for_date("carwash", dt)
		var lvl := Gen.generate(seed_value, daily_d)
		var par := int(lvl["par_ticks"])
		check(int(lvl["difficulty"]) == daily_d, "daily difficulty (%s)" % dt)
		check(par >= int(params["par_min_ticks"]) and par <= int(params["par_max_ticks"]), "daily par in window (%s)" % dt)
		check(bool(Validator.validate(lvl)["ok"]), "daily carwash level valid (%s)" % dt)
	var locked_seed := Daily.for_date("carwash", "2026-12-28")
	check(locked_seed == LOCKED_SEED_2026_12_28, "carwash locked seed 2026-12-28 unchanged")
	print("  carwash seed 2026-12-28 = %d" % locked_seed)
