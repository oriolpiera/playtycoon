extends SceneTree
## Headless tests for Laundry Tycoon rules, policy, generator and validator.
## Run: godot --headless --path . -s tests/test_laundry_generator.gd

const Gen := preload("res://games/laundry/laundry_generator.gd")
const Rules := preload("res://games/laundry/laundry_rules.gd")
const Policy := preload("res://games/laundry/laundry_policy.gd")
const Validator := preload("res://games/laundry/laundry_validator.gd")
const Registry := preload("res://core/game_registry.gd")
const Daily := preload("res://core/daily_seed.gd")

const SEEDS_PER_DIFFICULTY := 60
const LOCKED_SEED_2026_12_28 := 2022554255

var _failures := 0
var _checks := 0


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_config()
	test_washer_costs()
	test_actions()
	test_pipeline()
	test_automations()
	test_upgrade()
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
		"version": 1, "game": "laundry", "seed": 7, "difficulty": 4, "tick_ms": 100,
		"starting_money": 30, "starting_washers": 1, "starting_dryers": 2,
		"starting_soap": 10, "laundry_value": 10, "soap_bag_size": 10,
		"soap_bag_cost": 8, "soap_restock_at": 2, "carry_capacity": 4,
		"wash_ticks": 10, "dry_ticks": 6, "display_capacity": 2,
		"washer_base_cost": 25, "cost_growth": 1.25, "max_washers": 2,
		"washer_costs": [25, 32, 40, 49],
		"picker_cost": 30, "picker_ticks": 2, "runner_ticks": 2,
		"folder_ticks": 2, "cashier_cost": 40, "cashier_ticks": 5,
		"laundry_upgrade_costs": [20, 30],
		"laundry_upgrade_washers": 1, "laundry_upgrade_dryers": 1,
		"laundry_upgrade_slots": 1, "laundry_upgrade_carry": 1,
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
	print("== laundry config ==")
	var cfg := Gen.load_config()
	check(int(cfg["max_difficulty"]) == 6, "max_difficulty 6")
	check(int(cfg["daily_difficulty"]) == 4, "daily default level 4")
	check(int(cfg["tick_ms"]) == 100, "tick_ms 100")
	check(int(cfg["starting_washers"]) == 1, "starts with one washer")
	check(int(cfg["starting_dryers"]) == 2, "starts with two dryers")
	check(int(cfg["starting_money"]) == 30, "starts with 30 coins")
	check(int(cfg["starting_soap"]) == 10, "starts with 10 soap")
	check(int(cfg["laundry_value"]) == 10, "laundry value 10")
	check(int(cfg["soap_bag_size"]) == 10, "soap bag size 10")
	check(int(cfg["soap_bag_cost"]) == 8, "soap bag cost 8")
	check(int(cfg["soap_restock_at"]) == 2, "soap restock threshold 2")
	check(int(cfg["carry_capacity"]) == 4, "carry capacity 4")
	check(int(cfg["picker_ticks"]) == 2, "picker interval 2 ticks")
	check(int(cfg["runner_ticks"]) == 2, "runner interval 2 ticks")
	check(int(cfg["folder_ticks"]) == 2, "folder interval 2 ticks")
	check(int(cfg["cashier_ticks"]) == 10, "cashier interval 10 ticks")
	check(int(cfg["laundry_upgrade_washers"]) == 2, "laundry upgrade +2 washers cap")
	check(int(cfg["laundry_upgrade_dryers"]) == 2, "laundry upgrade +2 dryers")
	check(int(cfg["laundry_upgrade_slots"]) == 2, "laundry upgrade +2 folded slots")
	check(int(cfg["laundry_upgrade_carry"]) == 2, "laundry upgrade +2 carry")
	check((cfg["difficulties"] as Array).size() == 6, "6 difficulty rows")
	for d in range(1, 7):
		var params := Gen.difficulty_params(d)
		check(int(params["level"]) == d, "params %d level" % d)
		check(int(params["goal_coins"]) % 10 == 0, "d=%d goal multiple of 10" % d)
		check(int(params["par_min_ticks"]) < int(params["par_max_ticks"]), "d=%d par window ordered" % d)
		check((params["laundry_upgrade_costs"] as Array).size() == 2, "d=%d two laundry upgrade tiers" % d)
		var upgrades: Array = params["laundry_upgrade_costs"]
		check(int(upgrades[0]) > 0 and int(upgrades[1]) > int(upgrades[0]), "d=%d upgrade costs increasing" % d)
		check(int(params["max_washers"]) >= int(params["starting_washers"]) + 1, "d=%d washer to buy" % d)
		check(int(params["wash_ticks"]) > int(params["dry_ticks"]), "d=%d wash slower than dry" % d)
	check(int(Gen.difficulty_params(1)["goal_coins"]) == 100, "row 1 goal 100")
	check(int(Gen.difficulty_params(6)["goal_coins"]) == 6000, "row 6 goal 6000")
	check(Gen.difficulty_params(0)["level"] == 1 and Gen.difficulty_params(99)["level"] == 6, "difficulty clamps")
	check(Registry.title("laundry") == "LAUNDRY TYCOON", "registry title")
	check(Registry.has_game("laundry"), "registry has laundry")
	check(ResourceLoader.exists(Registry.scene_path("laundry")), "laundry scene exists")
	check(Registry.resolve_difficulty("laundry", "daily", 0) == 4, "registry daily default")
	check(Registry.practice_difficulty("laundry") == 3, "practice default one notch lower")
	check(Registry.resolve_difficulty("laundry", "practice", 0) == 3, "registry practice default")
	check(Registry.max_difficulty("laundry") == 6, "registry max difficulty")


func test_washer_costs() -> void:
	print("== laundry washer costs ==")
	var expected_28 := [28, 35, 44, 55, 69, 86, 107, 134, 167, 209, 261]
	for n in expected_28.size():
		check(Rules.washer_cost(28, n) == int(expected_28[n]), "washer_cost(28, %d) == %d" % [n, expected_28[n]])
	var expected_25 := [25, 32, 40, 49, 62]
	for n in expected_25.size():
		check(Rules.washer_cost(25, n) == int(expected_25[n]), "washer_cost(25, %d) == %d" % [n, expected_25[n]])
	check(Rules.washer_cost(32, 13) == 583, "washer_cost(32, 13) == 583")
	check(Rules.washer_cost(28, 0) == 28, "first washer costs base cost")
	for n in range(1, 16):
		check(Rules.washer_cost(28, n) > Rules.washer_cost(28, n - 1), "washer_cost increases at %d" % n)
	var lvl := make_level()
	check(Rules.runner_cost(lvl) == 40, "runner cost derives from picker cost")
	check(Rules.folder_cost(lvl) == 35, "folder cost derives from picker cost")


func test_actions() -> void:
	print("== laundry actions ==")
	var level := make_level()
	var state := Rules.new_state(level)
	check(int(state["tick"]) == 0, "initial tick")
	check(int(state["money"]) == 30, "initial money")
	check(int(state["earned"]) == 0, "initial earned")
	check(int(state["soap"]) == 10, "initial soap")
	check(int(state["washers"]) == 1, "initial washers")
	check((state["wash_timers"] as Array) == [0], "initial wash timers")
	check((state["washed"] as Array).is_empty(), "initial washed empty")
	check(int(state["dryers"]) == 2, "initial dryers")
	check((state["dry_timers"] as Array) == [0, 0], "initial dry timers")
	check((state["dried"] as Array).is_empty(), "initial dried empty")
	check(int(state["folded"]) == 0, "initial folded empty")
	check(int(state["laundry_level"]) == 0, "initial laundry level")
	check(not bool(state["picker_hired"]) and not bool(state["runner_hired"]) \
		and not bool(state["folder_hired"]) and not bool(state["cashier_hired"]), "nobody hired")

	# load_washer consumes soap and starts the wash timer.
	var s1 := Rules.new_state(level)
	check(Rules.apply_action(level, s1, "load_washer"), "load_washer")
	check(int(s1["soap"]) == 9 and (s1["wash_timers"] as Array) == [10], "load starts timer and soap")
	check(int(s1["loads_started"]) == 1 and int(s1["loads_washed"]) == 0, "load counts")
	check(not Rules.apply_action(level, s1, "load_washer"), "no free washer second load")
	s1["money"] = 100
	check(Rules.apply_action(level, s1, "buy_washer"), "buy second washer")
	check(int(s1["washers"]) == 2 and int(s1["money"]) == 68 and (s1["wash_timers"] as Array) == [10, 0], "second washer effect")
	check(int(s1["washers_bought"]) == 1, "washers_bought stat")
	check(Rules.apply_action(level, s1, "load_washer"), "load second washer")
	check(int(s1["soap"]) == 8 and (s1["wash_timers"] as Array) == [10, 10], "second load uses soap")
	check(not Rules.apply_action(level, s1, "load_washer"), "both washers busy")

	# Empty soap blocks load_washer.
	var s1b := Rules.new_state(level)
	s1b["soap"] = 0
	check(not Rules.apply_action(level, s1b, "load_washer"), "load_washer needs soap")

	# move_to_dryer moves wet laundry into a free dryer.
	var s2 := Rules.new_state(level)
	s2["washed"] = [0]
	s2["wash_timers"] = [10]
	check(Rules.apply_action(level, s2, "move_to_dryer"), "move_to_dryer")
	check((s2["washed"] as Array).is_empty(), "washed removed")
	check((s2["wash_timers"] as Array) == [0], "washer freed")
	check((s2["dry_timers"] as Array) == [6, 0], "dryer started")
	check(not Rules.apply_action(level, s2, "move_to_dryer"), "move_to_dryer requires washed")
	var s2b := Rules.new_state(level)
	s2b["washed"] = [0, 1]
	s2b["dry_timers"] = [4, 4]
	check(not Rules.apply_action(level, s2b, "move_to_dryer"), "move_to_dryer requires free dryer")
	s2b["dry_timers"] = [0, 4]
	check(Rules.apply_action(level, s2b, "move_to_dryer"), "move_to_dryer free slot")
	check((s2b["dry_timers"] as Array) == [6, 4] and (s2b["washed"] as Array) == [1], "first free dryer used")

	# fold_dry moves dry laundry into the folded stack with capacity.
	var s3 := Rules.new_state(level)
	s3["folded"] = 0
	check(not Rules.apply_action(level, s3, "fold_dry"), "fold_dry requires dried laundry")
	s3["dried"] = [0]
	s3["dry_timers"] = [6, 0]
	check(Rules.apply_action(level, s3, "fold_dry"), "fold_dry")
	check((s3["dried"] as Array).is_empty() and (s3["dry_timers"] as Array) == [0, 0], "dryer freed after fold")
	check(int(s3["folded"]) == 1 and int(s3["loads_folded"]) == 1, "folded incremented")
	var s3b := Rules.new_state(level)
	s3b["dried"] = [0, 1]
	s3b["folded"] = 2
	check(not Rules.apply_action(level, s3b, "fold_dry"), "fold_dry blocked when folded stack full")
	s3b["folded"] = 0
	check(Rules.apply_action(level, s3b, "fold_dry"), "fold_dry works when space")
	check(int(s3b["folded"]) == 1 and (s3b["dried"] as Array) == [1], "folded stack grows")

	# sell converts the folded stack into coins.
	var s4 := Rules.new_state(level)
	s4["folded"] = 2
	check(Rules.apply_action(level, s4, "sell"), "sell folded")
	check(int(s4["money"]) == 50 and int(s4["earned"]) == 20 and int(s4["items_sold"]) == 2 and int(s4["folded"]) == 0, "sell effect")
	check(not Rules.apply_action(level, s4, "sell"), "sell requires folded")
	var s4b := Rules.new_state(level)
	s4b["folded"] = 1
	s4b["money"] = 7
	# even with bad money sell is allowed; reset money for buy_soap test.
	s4b = Rules.new_state(level)
	s4b["money"] = 8
	check(Rules.apply_action(level, s4b, "buy_soap"), "buy_soap exact coins")
	check(int(s4b["money"]) == 0 and int(s4b["soap"]) == 20 and int(s4b["soap_batches_bought"]) == 1, "buy_soap effect")
	s4b["money"] = 7
	check(not Rules.apply_action(level, s4b, "buy_soap"), "buy_soap rejected when broke")
	s4b["money"] = 100
	check(Rules.apply_action(level, s4b, "buy_soap"), "buy_soap with spare coins")
	check(int(s4b["soap"]) == 30 and int(s4b["money"]) == 92, "soap stacks without cap")

	# Washer purchases grow in price and respect caps / upgrades.
	var s5 := Rules.new_state(level)
	s5["money"] = 1000
	check(Rules.next_washer_cost(level, s5) == 32, "next washer cost at 1 owned")
	check(Rules.apply_action(level, s5, "buy_washer"), "buy second washer")
	check(int(s5["money"]) == 968 and int(s5["washers"]) == 2, "second washer cost 32")
	check(not Rules.apply_action(level, s5, "buy_washer"), "washer cap at base level")
	check(Rules.next_washer_cost(level, s5) == -1, "no next washer at base cap")
	s5["laundry_level"] = 1
	check(Rules.max_washers(level, s5) == 3 and Rules.display_capacity(level, s5) == 3, "level 1 caps")
	check(Rules.next_washer_cost(level, s5) == 40, "next washer after upgrade costs 40")
	check(Rules.apply_action(level, s5, "buy_washer"), "buy washer with upgrade")
	check(int(s5["money"]) == 928 and int(s5["washers"]) == 3 and (s5["wash_timers"] as Array).size() == 3, "third washer cost 40")
	s5["laundry_level"] = 2
	check(Rules.apply_action(level, s5, "buy_washer"), "buy fourth washer at max upgrade")
	check(int(s5["money"]) == 879 and int(s5["washers"]) == 4, "fourth washer cost 49")
	check(not Rules.apply_action(level, s5, "buy_washer"), "no more washers at total cap")
	var s5b := Rules.new_state(level)
	s5b["money"] = 31
	check(not Rules.apply_action(level, s5b, "buy_washer"), "buy_washer rejected when one coin short")

	# upgrade_laundry adds dryers and grows caps.
	var s6 := Rules.new_state(level)
	s6["money"] = 50
	check(Rules.next_laundry_upgrade_cost(level, s6) == 20, "first laundry upgrade costs 20")
	check(Rules.apply_action(level, s6, "upgrade_laundry"), "first laundry upgrade")
	check(int(s6["money"]) == 30 and int(s6["laundry_level"]) == 1, "laundry level 1")
	check(int(s6["dryers"]) == 3 and (s6["dry_timers"] as Array) == [0, 0, 0], "upgrade adds a dryer")
	check(Rules.max_washers(level, s6) == 3 and Rules.display_capacity(level, s6) == 3, "upgrade grows caps")
	check(Rules.next_laundry_upgrade_cost(level, s6) == 30, "second laundry upgrade costs 30")
	check(Rules.apply_action(level, s6, "upgrade_laundry"), "second laundry upgrade")
	check(int(s6["money"]) == 0 and int(s6["laundry_level"]) == 2 and int(s6["dryers"]) == 4, "laundry level 2")
	check(not Rules.apply_action(level, s6, "upgrade_laundry"), "no upgrade beyond final tier")
	check(Rules.next_laundry_upgrade_cost(level, s6) == -1, "no upgrade cost at max")
	var s6b := Rules.new_state(level)
	s6b["money"] = 19
	check(not Rules.apply_action(level, s6b, "upgrade_laundry"), "upgrade_laundry rejected when short")

	# Hire helpers: costs, timers and one-time checks.
	var s7 := Rules.new_state(level)
	s7["money"] = 200
	check(Rules.apply_action(level, s7, "hire_picker"), "hire picker")
	check(int(s7["money"]) == 170 and bool(s7["picker_hired"]) and int(s7["picker_timer"]) == 2, "picker hired with timer")
	check(not Rules.apply_action(level, s7, "hire_picker"), "cannot hire picker twice")
	check(Rules.apply_action(level, s7, "hire_runner"), "hire runner")
	check(int(s7["money"]) == 130 and bool(s7["runner_hired"]) and int(s7["runner_timer"]) == 2, "runner hired with timer")
	check(not Rules.apply_action(level, s7, "hire_runner"), "cannot hire runner twice")
	check(Rules.apply_action(level, s7, "hire_folder"), "hire folder")
	check(int(s7["money"]) == 95 and bool(s7["folder_hired"]) and int(s7["folder_timer"]) == 2, "folder hired with timer")
	check(not Rules.apply_action(level, s7, "hire_folder"), "cannot hire folder twice")
	check(Rules.apply_action(level, s7, "hire_cashier"), "hire cashier")
	check(int(s7["money"]) == 55 and bool(s7["cashier_hired"]) and int(s7["cashier_timer"]) == 5, "cashier hired with timer")
	check(not Rules.apply_action(level, s7, "hire_cashier"), "cannot hire cashier twice")
	var s7b := Rules.new_state(level)
	s7b["money"] = 29
	check(not Rules.apply_action(level, s7b, "hire_picker"), "picker rejected when short")
	s7b["money"] = 39
	check(not Rules.apply_action(level, s7b, "hire_runner"), "runner rejected when short")
	s7b["money"] = 34
	check(not Rules.apply_action(level, s7b, "hire_folder"), "folder rejected when short")
	s7b["money"] = 39
	check(not Rules.apply_action(level, s7b, "hire_cashier"), "cashier rejected when short")

	# Invalid actions are strict no-ops.
	var s8 := Rules.new_state(level)
	s8["soap"] = 0
	s8["money"] = 7
	var before := JSON.stringify(s8)
	check(not Rules.apply_action(level, s8, "load_washer"), "invalid load_washer")
	check(not Rules.apply_action(level, s8, "move_to_dryer"), "invalid move_to_dryer")
	check(not Rules.apply_action(level, s8, "fold_dry"), "invalid fold_dry")
	check(not Rules.apply_action(level, s8, "sell"), "invalid sell")
	check(not Rules.apply_action(level, s8, "buy_soap"), "invalid buy_soap")
	check(not Rules.apply_action(level, s8, "buy_washer"), "invalid buy_washer")
	check(not Rules.apply_action(level, s8, "upgrade_laundry"), "invalid upgrade_laundry")
	check(not Rules.apply_action(level, s8, "hire_picker"), "invalid hire_picker")
	check(not Rules.apply_action(level, s8, "hire_runner"), "invalid hire_runner")
	check(not Rules.apply_action(level, s8, "hire_folder"), "invalid hire_folder")
	check(not Rules.apply_action(level, s8, "hire_cashier"), "invalid hire_cashier")
	check(not Rules.apply_action(level, s8, "dance"), "unknown action rejected")
	check(JSON.stringify(s8) == before, "invalid actions do not mutate state")

	# clone_state is deep.
	var s9 := Rules.new_state(level)
	s9["washed"] = [0]
	s9["dried"] = [1]
	s9["wash_timers"] = [5, 0]
	s9["dry_timers"] = [0, 4]
	var cl := Rules.clone_state(s9)
	(cl["washed"] as Array).append(1)
	(cl["dried"] as Array).append(0)
	(cl["wash_timers"] as Array).append(6)
	(cl["dry_timers"] as Array).append(7)
	cl["money"] = 0
	check((s9["washed"] as Array) == [0] and (s9["dried"] as Array) == [1] and s9["money"] != 0 \
		and (s9["wash_timers"] as Array) == [5, 0] and (s9["dry_timers"] as Array) == [0, 4], "clone_state is deep")


func test_pipeline() -> void:
	print("== laundry two-stage pipeline ==")
	var level := make_level({"wash_ticks": 4, "dry_ticks": 3, "display_capacity": 2})
	var state := Rules.new_state(level)
	check(Rules.first_free_washer(state) == 0, "washer 0 free")
	# Load at tick 0: action phase starts timer 4, production decrements to 3.
	Rules.step(level, state, [["load_washer", 0]])
	check(int(state["tick"]) == 1 and (state["wash_timers"] as Array) == [3], "wash timer starts and ticks once")
	check(int(state["soap"]) == 9 and int(state["loads_started"]) == 1, "load consumed soap")
	check((state["washed"] as Array).is_empty(), "not washed before timer")
	Rules.step(level, state)
	Rules.step(level, state)
	check((state["wash_timers"] as Array) == [1] and (state["washed"] as Array).is_empty(), "still washing at tick 3")
	Rules.step(level, state)
	check(int(state["tick"]) == 4 and (state["wash_timers"] as Array) == [0], "wash timer reaches 0")
	check((state["washed"] as Array) == [0] and int(state["loads_washed"]) == 1, "wet laundry waits on washer")
	check(not Rules.apply_action(level, state, "load_washer"), "washer occupied by wet laundry")
	# Move wet laundry to dryer: action happens before dryer production tick.
	Rules.step(level, state, [["move_to_dryer", 0]])
	check((state["washed"] as Array).is_empty() and (state["wash_timers"] as Array) == [0], "washer freed after move")
	check((state["dry_timers"] as Array) == [2, 0], "dryer timer started and ticked")
	check(Rules.first_free_dryer(state) == 1, "dryer 1 is the free one while dryer 0 dries")
	Rules.step(level, state)
	check((state["dry_timers"] as Array) == [1, 0], "dryer tick 2")
	check((state["dried"] as Array).is_empty(), "not dried yet")
	Rules.step(level, state)
	check((state["dry_timers"] as Array) == [0, 0], "dryer reaches 0")
	check((state["dried"] as Array) == [0] and int(state["loads_dried"]) == 1, "dry laundry waits on dryer")
	# Fold and sell.
	Rules.step(level, state, [["fold_dry", 0]])
	check((state["dried"] as Array).is_empty() and int(state["folded"]) == 1, "folded into stack")
	check(int(state["loads_folded"]) == 1, "loads_folded stat")
	Rules.step(level, state, [["sell", 0]])
	check(int(state["folded"]) == 0 and int(state["earned"]) == 10 and int(state["items_sold"]) == 1, "sold folded laundry")
	# Full hand-run chain: dirty -> wash -> wet -> dry -> dry item -> fold -> sell.
	var state2 := Rules.new_state(level)
	var acts2: Array = [["load_washer", 0]]
	Rules.step(level, state2, acts2)
	for _i in 3:
		Rules.step(level, state2)
	check((state2["washed"] as Array) == [0], "full chain wash done")
	Rules.step(level, state2, [["move_to_dryer", 0]])
	for _i in 2:
		Rules.step(level, state2)
	check((state2["dried"] as Array) == [0], "full chain dry done")
	Rules.step(level, state2, [["fold_dry", 0], ["sell", 0]])
	check(int(state2["earned"]) == 10 and int(state2["items_sold"]) == 1, "full chain sold")


func test_automations() -> void:
	print("== laundry automations ==")
	# --- Picker: loads washers on its interval and restocks soap. ---
	var l1 := make_level({"wash_ticks": 10, "dry_ticks": 5, "picker_ticks": 2, "soap_restock_at": 2, "soap_bag_cost": 8})
	var s1 := Rules.new_state(l1)
	s1["money"] = 100
	Rules.apply_action(l1, s1, "hire_picker")
	check(int(s1["picker_timer"]) == 2, "picker timer starts at picker_ticks")
	s1["money"] = 4
	Rules.step(l1, s1)
	check(int(s1["loads_started"]) == 0 and int(s1["picker_timer"]) == 1, "picker has not acted yet")
	Rules.step(l1, s1)
	check(int(s1["loads_started"]) == 1 and int(s1["soap"]) == 9, "picker loads a free washer")
	check((s1["wash_timers"] as Array) == [10], "picker-started wash timer not ticked same tick")
	check(int(s1["picker_timer"]) == 2, "picker timer resets after loading")
	# Picker waits while all washers are busy.
	Rules.step(l1, s1)
	Rules.step(l1, s1)
	check(int(s1["loads_started"]) == 1, "picker waits when washer is busy")
	check(int(s1["picker_timer"]) == 0, "picker timer stays 0 while waiting")
	# Restock happens when soap is low and coins are available.
	var s2 := Rules.new_state(l1)
	s2["money"] = 8
	s2["soap"] = 2
	s2["picker_hired"] = true
	s2["picker_timer"] = 0
	s2["wash_timers"] = [10]
	Rules.step(l1, s2)
	check(int(s2["soap"]) == 12 and int(s2["money"]) == 0, "picker buys soap at threshold")
	check(int(s2["soap_batches_bought"]) == 1, "picker restock counts batch")
	var s2b := Rules.new_state(l1)
	s2b["money"] = 7
	s2b["soap"] = 2
	s2b["picker_hired"] = true
	s2b["picker_timer"] = 0
	s2b["wash_timers"] = [10]
	Rules.step(l1, s2b)
	check(int(s2b["soap"]) == 2 and int(s2b["loads_started"]) == 0, "picker cannot restock without coins")

	# --- Runner: moves wet laundry into free dryers. ---
	var l3 := make_level({"wash_ticks": 10, "dry_ticks": 5, "runner_ticks": 2})
	var s3 := Rules.new_state(l3)
	s3["money"] = 100
	s3["washed"] = [0]
	s3["wash_timers"] = [10]
	Rules.apply_action(l3, s3, "hire_runner")
	check(int(s3["runner_timer"]) == 2, "runner timer starts at runner_ticks")
	Rules.step(l3, s3)
	check((s3["washed"] as Array) == [0] and int(s3["runner_timer"]) == 1, "runner has not moved yet")
	Rules.step(l3, s3)
	check((s3["washed"] as Array).is_empty() and (s3["wash_timers"] as Array) == [0], "runner moves wet laundry")
	check((s3["dry_timers"] as Array) == [5, 0], "runner starts dryer timer")
	check(int(s3["runner_timer"]) == 2, "runner timer resets after move")
	# Runner waits when no free dryer.
	var s4 := Rules.new_state(l3)
	s4["runner_hired"] = true
	s4["runner_timer"] = 0
	s4["washed"] = [0]
	s4["dry_timers"] = [5, 5]
	s4["dried"] = []
	Rules.step(l3, s4)
	check((s4["washed"] as Array) == [0] and int(s4["runner_timer"]) == 0, "runner waits when dryers are busy")
	check(int(s4["wash_timers"][0]) == 0, "runner did not free washer while waiting")

	# --- Folder: folds dried laundry into the folded stack. ---
	var l5 := make_level({"fold_ticks": 2, "folder_ticks": 2, "display_capacity": 2})
	var s5 := Rules.new_state(l5)
	s5["money"] = 100
	s5["dried"] = [0]
	s5["dry_timers"] = [6, 0]
	Rules.apply_action(l5, s5, "hire_folder")
	check(int(s5["folder_timer"]) == 2, "folder timer starts at folder_ticks")
	Rules.step(l5, s5)
	check(int(s5["folded"]) == 0 and int(s5["folder_timer"]) == 1, "folder has not folded yet")
	Rules.step(l5, s5)
	check(int(s5["folded"]) == 1 and int(s5["loads_folded"]) == 1, "folder folds dry laundry")
	check((s5["dried"] as Array).is_empty() and (s5["dry_timers"] as Array) == [0, 0], "folder frees dryer")
	check(int(s5["folder_timer"]) == 2, "folder timer resets after folding")
	# Folder waits when the folded stack is full.
	var s6 := Rules.new_state(l5)
	s6["folder_hired"] = true
	s6["folder_timer"] = 0
	s6["dried"] = [0]
	s6["folded"] = 2
	Rules.step(l5, s6)
	check(int(s6["folded"]) == 2 and (s6["dried"] as Array) == [0] and int(s6["folder_timer"]) == 0, "folder waits when folded stack full")

	# --- Cashier: sells the folded stack on its interval. ---
	var l7 := make_level({"cashier_ticks": 5})
	var s7 := Rules.new_state(l7)
	s7["money"] = 100
	Rules.apply_action(l7, s7, "hire_cashier")
	check(int(s7["cashier_timer"]) == 5 and int(s7["money"]) == 60, "cashier hired")
	s7["folded"] = 3
	for _i in 4:
		Rules.step(l7, s7)
	check(int(s7["earned"]) == 0 and int(s7["folded"]) == 3, "cashier has not acted yet")
	Rules.step(l7, s7)
	check(int(s7["earned"]) == 30 and int(s7["folded"]) == 0, "cashier sells folded stack")
	check(int(s7["money"]) == 90 and int(s7["items_sold"]) == 3 and int(s7["cashier_timer"]) == 5, "cashier proceeds and resets")
	var s7b := Rules.new_state(l7)
	s7b["cashier_hired"] = true
	s7b["cashier_timer"] = 0
	Rules.step(l7, s7b)
	check(int(s7b["cashier_timer"]) == 0 and int(s7b["earned"]) == 0, "cashier idles on empty stack")
	s7b["folded"] = 2
	Rules.step(l7, s7b)
	check(int(s7b["earned"]) == 20 and int(s7b["folded"]) == 0, "idle cashier sells as soon as stack has items")
	check(int(s7b["cashier_timer"]) == 5, "cashier timer resets after selling")

	# Full automated chain: picker -> washer -> runner -> dryer -> folder -> cashier.
	var l8 := make_level({
		"wash_ticks": 3, "dry_ticks": 2, "display_capacity": 2,
		"picker_ticks": 1, "runner_ticks": 1, "folder_ticks": 1, "cashier_ticks": 2,
		"goal_coins": 100000,
	})
	var s8 := Rules.new_state(l8)
	s8["money"] = 1000
	for action in ["hire_picker", "hire_runner", "hire_folder", "hire_cashier"]:
		check(Rules.apply_action(l8, s8, action), "automation chain hire %s" % action)
	for _i in 40:
		Rules.step(l8, s8)
	check(int(s8["items_sold"]) > 0 and int(s8["earned"]) > 0, "full automation chain sells laundry")
	check(int(s8["loads_started"]) > 0 and int(s8["loads_washed"]) > 0 \
		and int(s8["loads_dried"]) > 0 and int(s8["loads_folded"]) > 0, "full automation chain runs every stage")
	check(not Rules.is_stuck(l8, s8), "automated chain never deadlocks")


func test_upgrade() -> void:
	print("== laundry upgrade ==")
	var level := make_level({"starting_money": 100, "wash_ticks": 5, "dry_ticks": 3})
	var state := Rules.new_state(level)
	state["money"] = 100
	state["washers"] = 2
	state["wash_timers"] = [4, 0]
	state["washed"] = []
	state["dry_timers"] = [0, 0]
	state["dried"] = []
	# Upgrade during the action phase grows washer caps before later checks.
	Rules.step(level, state, [["upgrade_laundry", 0]])
	check(int(state["laundry_level"]) == 1 and int(state["money"]) == 80, "upgrade paid")
	check(int(state["dryers"]) == 3 and (state["dry_timers"] as Array).size() == 3, "upgrade appended a dryer")
	check(Rules.max_washers(level, state) == 3 and Rules.display_capacity(level, state) == 3, "upgrade caps applied")
	check(Rules.next_washer_cost(level, state) == 40, "next washer after upgrade uses cost table")
	check(Rules.first_free_washer(state) == 1, "new washer slots usable immediately")
	# Upgrade adds dryers even during the action phase of the same tick.
	var s2 := Rules.new_state(level)
	s2["money"] = 100
	s2["washed"] = [0]
	s2["wash_timers"] = [10]
	s2["dry_timers"] = [0, 0]
	Rules.step(level, s2, [["upgrade_laundry", 0], ["move_to_dryer", 0]])
	check(int(s2["laundry_level"]) == 1 and int(s2["dryers"]) == 3, "upgrade level 1")
	check((s2["washed"] as Array).is_empty() and (s2["dry_timers"] as Array)[0] == 2, "upgrade dryers exist before move")
	# Folded stack capacity grows with upgrade.
	var s3 := Rules.new_state(level)
	s3["laundry_level"] = 2
	check(Rules.display_capacity(level, s3) == 4, "level 2 folded capacity 4")
	s3["dried"] = [0, 1]
	s3["folded"] = 2
	check(Rules.apply_action(level, s3, "fold_dry"), "upgraded folded capacity accepts more")
	check(int(s3["folded"]) == 3, "folded count 3")


func test_win_and_stuck() -> void:
	print("== laundry win & stuck ==")
	var level := make_level({"goal_coins": 100})
	var s1 := Rules.new_state(level)
	s1["earned"] = 99
	check(not Rules.is_won(level, s1), "not won below goal")
	s1["earned"] = 100
	check(Rules.is_won(level, s1), "won at goal")
	var s1b := Rules.new_state(level)
	s1b["folded"] = 10
	Rules.step(level, s1b, [["sell", 0]])
	check(int(s1b["earned"]) == 100 and Rules.is_won(level, s1b), "sell action can win on the tick")

	# Stuck (a): washers exist, no soap, no coin for a bag, empty pipeline.
	var s2 := Rules.new_state(level)
	s2["soap"] = 0
	s2["money"] = 7
	check(Rules.is_stuck(level, s2), "stuck: no soap and no coins for a bag")
	s2["money"] = 8
	check(not Rules.is_stuck(level, s2), "not stuck when a soap bag is affordable")
	s2["money"] = 0
	s2["soap"] = 1
	check(not Rules.is_stuck(level, s2), "not stuck while soap remains")
	s2["soap"] = 0
	s2["folded"] = 1
	check(not Rules.is_stuck(level, s2), "not stuck with folded stack")
	s2["folded"] = 0
	s2["washed"] = [0]
	check(not Rules.is_stuck(level, s2), "not stuck with washed laundry")
	s2["washed"] = []
	s2["dried"] = [0]
	check(not Rules.is_stuck(level, s2), "not stuck with dried laundry")
	s2["dried"] = []
	s2["wash_timers"] = [1, 0]
	check(not Rules.is_stuck(level, s2), "not stuck while washing")
	s2["wash_timers"] = [0, 0]
	s2["dry_timers"] = [1, 0]
	check(not Rules.is_stuck(level, s2), "not stuck while drying")
	s2["dry_timers"] = [0, 0]
	s2["earned"] = 100
	check(not Rules.is_stuck(level, s2), "won is never stuck")
	check(not Rules.is_stuck(level, s1b), "sold-to-win state not stuck")

	# Stuck (b): no washers and cannot afford the first one.
	var s3 := Rules.new_state(level)
	s3["washers"] = 0
	s3["wash_timers"] = []
	s3["soap"] = 0
	s3["money"] = 24
	s3["dry_timers"] = [0, 0]
	check(Rules.is_stuck(level, s3), "stuck: no washers and cannot buy one")
	s3["money"] = 25
	check(not Rules.is_stuck(level, s3), "not stuck when first washer is affordable")
	s3["money"] = 0
	s3["folded"] = 1
	check(not Rules.is_stuck(level, s3), "not stuck when folded stack can still be sold")

	# Stuck state is reached by simulation once soap and money run out.
	var l4 := make_level({"starting_soap": 0})
	var s4 := Rules.new_state(l4)
	s4["money"] = 7
	Rules.step(l4, s4)
	check(Rules.is_stuck(l4, s4), "simulation drifts into stuck")


func test_policy() -> void:
	print("== laundry policy ==")
	# Priority order on a crafted state.
	var level := make_level()
	var s1 := Rules.new_state(level)
	s1["money"] = 100
	s1["soap"] = 1
	s1["folded"] = 1
	s1["washers"] = 2
	s1["wash_timers"] = [0, 0]
	s1["washed"] = [1]
	s1["dry_timers"] = [0, 0]
	s1["dried"] = [0]
	var acts := Policy.actions_for_tick(level, s1)
	var got: Array = []
	for a in acts:
		got.append("%s:%d" % [str((a as Array)[0]), int((a as Array)[1])])
	var expected := [
		"sell:0", "fold_dry:0", "move_to_dryer:0", "load_washer:0",
		"buy_soap:0", "hire_picker:0", "hire_runner:0", "upgrade_laundry:0",
	]
	check(got == expected, "policy priority order: %s" % str(got))
	check(int(s1["folded"]) == 1 and int(s1["money"]) == 100 and (s1["dried"] as Array) == [0] \
		and (s1["washed"] as Array) == [1] and int(s1["soap"]) == 1, "policy does not mutate input state")

	# Upgrade is bought when the washer cap is full, then a washer follows next tick.
	var s2 := Rules.new_state(level)
	s2["money"] = 200
	s2["soap"] = 20
	s2["washers"] = 2
	s2["wash_timers"] = [0, 0]
	var acts2 := Policy.actions_for_tick(level, s2)
	var got2: Array = []
	for a in acts2:
		got2.append(str((a as Array)[0]))
	check(got2.has("upgrade_laundry"), "upgrade when washer cap full: %s" % str(got2))
	# Upgrade not bought while washers still have room.
	var s3 := Rules.new_state(level)
	s3["money"] = 200
	s3["soap"] = 20
	var acts3 := Policy.actions_for_tick(level, s3)
	var has_up := false
	for a in acts3:
		if str((a as Array)[0]) == "upgrade_laundry":
			has_up = true
	check(not has_up, "no upgrade while washer cap has room")

	# End-to-end: the policy solves generated levels and uses upgrades/helpers.
	for d in [2, 4, 6]:
		var lvl := Gen.generate(4242, d)
		var res := Policy.solve(lvl)
		check(bool(res["won"]), "d=%d policy wins" % d)
		check(int(res["par_ticks"]) == int(lvl["par_ticks"]), "d=%d policy par matches level" % d)
		check(solution_has_action(lvl["solution"], "upgrade_laundry"), "d=%d solution upgrades the laundry" % d)
		check(solution_has_action(lvl["solution"], "hire_picker"), "d=%d solution hires the picker" % d)
		if d >= 4:
			check(solution_has_action(lvl["solution"], "hire_runner"), "d=%d solution hires the runner" % d)
			check(solution_has_action(lvl["solution"], "hire_folder"), "d=%d solution hires the folder" % d)
			check(solution_has_action(lvl["solution"], "hire_cashier"), "d=%d solution hires the cashier" % d)
		var final_state := replay(lvl, lvl["solution"])
		check(Rules.is_won(lvl, final_state), "d=%d replay wins" % d)
		check(not Rules.is_stuck(lvl, final_state), "d=%d replay never stuck" % d)
		if d >= 4:
			check(int(final_state["laundry_level"]) == Rules.laundry_upgrade_count(lvl), "d=%d replay finishes upgraded laundry" % d)
		else:
			check(int(final_state["laundry_level"]) >= 1, "d=%d replay uses at least one upgrade" % d)


func test_determinism() -> void:
	print("== laundry determinism ==")
	for d in range(1, 7):
		for seed_value in [0, 1, 42, 20261228, 0x7fffffff]:
			var a := Gen.generate(seed_value, d)
			var b := Gen.generate(seed_value, d)
			check(JSON.stringify(a) == JSON.stringify(b), "same seed+difficulty identical (seed=%d d=%d)" % [seed_value, d])
	check(JSON.stringify(Gen.generate(111, 3)) != JSON.stringify(Gen.generate(112, 3)), "different seeds differ")
	check(JSON.stringify(Gen.generate(5, 0)) == JSON.stringify(Gen.generate(5, 1)), "difficulty clamped low")
	check(JSON.stringify(Gen.generate(5, 99)) == JSON.stringify(Gen.generate(5, 6)), "difficulty clamped high")


func test_invariants() -> void:
	print("== laundry invariants ==")
	for d in range(1, 7):
		var params := Gen.difficulty_params(d)
		var lvl := Gen.generate(4242, d)
		check(str(lvl["game"]) == "laundry", "d=%d game id" % d)
		check(int(lvl["version"]) == 1, "d=%d version" % d)
		check(int(lvl["seed"]) == 4242, "d=%d seed echoed" % d)
		check(int(lvl["difficulty"]) == d, "d=%d difficulty" % d)
		check(int(lvl["tick_ms"]) == 100, "d=%d tick_ms" % d)
		check(int(lvl["starting_money"]) == int(params["starting_money"]), "d=%d starting_money" % d)
		check(int(lvl["starting_washers"]) == int(params["starting_washers"]), "d=%d starting_washers" % d)
		check(int(lvl["starting_dryers"]) == int(params["starting_dryers"]), "d=%d starting_dryers" % d)
		check(int(lvl["starting_soap"]) == int(params["starting_soap"]), "d=%d starting_soap" % d)
		check(int(lvl["laundry_value"]) == int(params["laundry_value"]), "d=%d laundry_value" % d)
		check(int(lvl["soap_bag_size"]) == int(params["soap_bag_size"]), "d=%d soap_bag_size" % d)
		check(int(lvl["soap_bag_cost"]) == int(params["soap_bag_cost"]), "d=%d soap_bag_cost" % d)
		check(int(lvl["soap_restock_at"]) == int(params["soap_restock_at"]), "d=%d soap_restock_at" % d)
		check(int(lvl["carry_capacity"]) == int(params["carry_capacity"]), "d=%d carry_capacity" % d)
		check(int(lvl["display_capacity"]) == int(params["display_capacity"]), "d=%d display_capacity" % d)
		check(int(lvl["max_washers"]) == int(params["max_washers"]), "d=%d max_washers" % d)
		check(int(lvl["picker_ticks"]) == int(params["picker_ticks"]), "d=%d picker_ticks" % d)
		check(int(lvl["runner_ticks"]) == int(params["runner_ticks"]), "d=%d runner_ticks" % d)
		check(int(lvl["folder_ticks"]) == int(params["folder_ticks"]), "d=%d folder_ticks" % d)
		check(int(lvl["cashier_ticks"]) == int(params["cashier_ticks"]), "d=%d cashier_ticks" % d)
		check(int(lvl["laundry_upgrade_washers"]) == int(params["laundry_upgrade_washers"]), "d=%d upgrade_washers" % d)
		check(int(lvl["laundry_upgrade_dryers"]) == int(params["laundry_upgrade_dryers"]), "d=%d upgrade_dryers" % d)
		check(int(lvl["laundry_upgrade_slots"]) == int(params["laundry_upgrade_slots"]), "d=%d upgrade_slots" % d)
		check(int(lvl["laundry_upgrade_carry"]) == int(params["laundry_upgrade_carry"]), "d=%d upgrade_carry" % d)

		# Jitter stays in the documented ranges.
		var goal := int(lvl["goal_coins"])
		var base_goal := int(params["goal_coins"])
		check(goal % 10 == 0 and goal >= 50, "d=%d goal multiple of 10" % d)
		check(absf(float(goal - base_goal)) <= float(base_goal) * 0.10 + 10.0, "d=%d goal within jitter" % d)
		check(absi(int(lvl["wash_ticks"]) - int(params["wash_ticks"])) <= 2, "d=%d wash_ticks within jitter" % d)
		check(absi(int(lvl["dry_ticks"]) - int(params["dry_ticks"])) <= 2, "d=%d dry_ticks within jitter" % d)
		check(absi(int(lvl["washer_base_cost"]) - int(params["washer_base_cost"])) <= 2, "d=%d base cost within jitter" % d)
		check(int(lvl["picker_cost"]) % 5 == 0 and absi(int(lvl["picker_cost"]) - int(params["picker_cost"])) <= 5, "d=%d picker cost within jitter" % d)
		check(int(lvl["cashier_cost"]) % 5 == 0 and absi(int(lvl["cashier_cost"]) - int(params["cashier_cost"])) <= 5, "d=%d cashier cost within jitter" % d)
		check(lvl["laundry_upgrade_costs"] == params["laundry_upgrade_costs"], "d=%d upgrade costs from table" % d)

		# Derived tables and par window.
		var costs: Array = lvl["washer_costs"]
		var total := int(lvl["max_washers"]) + (params["laundry_upgrade_costs"] as Array).size() * int(lvl["laundry_upgrade_washers"])
		check(costs.size() == total, "d=%d washer_costs length" % d)
		for n in costs.size():
			check(int(costs[n]) == Rules.washer_cost(int(lvl["washer_base_cost"]), n), "d=%d washer_costs[%d] formula" % [d, n])
		var par := int(lvl["par_ticks"])
		check(par >= int(params["par_min_ticks"]) and par <= int(params["par_max_ticks"]), "d=%d par inside window (%d)" % [d, par])
		check((lvl["solution"] as Array).size() > 0, "d=%d solution non-empty" % d)
		check(bool(Validator.validate(lvl)["ok"]), "d=%d level validates" % d)

	# Per-seed jitter really varies.
	var goals := {}
	var picker_costs := {}
	for i in 20:
		var lvl2 := Gen.generate(1000 + i, 4)
		goals[int(lvl2["goal_coins"])] = true
		picker_costs[int(lvl2["picker_cost"])] = true
	check(goals.size() > 3, "goal jitters across seeds (%d values)" % goals.size())
	check(picker_costs.size() > 1, "picker cost jitters across seeds")


func test_rejects_bad_levels() -> void:
	print("== laundry validator negatives ==")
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
	bad["cost_growth"] = 1.5
	check(not bool(Validator.validate(bad)["ok"]), "growth != 1.25 rejected")

	bad = deep_copy(good)
	bad["starting_dryers"] = 0
	check(not bool(Validator.validate(bad)["ok"]), "zero starting dryers rejected")

	var bad_costs: Array = (deep_copy(good["washer_costs"]) as Array)
	bad_costs[1] = int(bad_costs[1]) + 1
	bad = deep_copy(good)
	bad["washer_costs"] = bad_costs
	check(not bool(Validator.validate(bad)["ok"]), "washer_costs off formula rejected")

	bad = deep_copy(good)
	(bad["washer_costs"] as Array).append(999)
	check(not bool(Validator.validate(bad)["ok"]), "washer_costs wrong length rejected")

	bad = deep_copy(good)
	bad["laundry_upgrade_costs"] = [190, 100]
	check(not bool(Validator.validate(bad)["ok"]), "upgrade costs not increasing rejected")

	bad = deep_copy(good)
	bad["max_washers"] = 50
	bad["washer_costs"] = []
	check(not bool(Validator.validate(bad)["ok"]), "oversized laundry rejected")

	bad = deep_copy(good)
	bad["laundry_upgrade_dryers"] = -1
	check(not bool(Validator.validate(bad)["ok"]), "negative upgrade bonus rejected")

	bad = deep_copy(good)
	bad["solution"] = [[0, "sell", 0]]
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

	# A valid-looking solution that deadlocks the laundry (hired picker, no soap/coins).
	var stuck_level: Dictionary = deep_copy(good)
	stuck_level["starting_money"] = 37
	stuck_level["starting_soap"] = 0
	stuck_level["picker_cost"] = 30
	stuck_level["goal_coins"] = 100000
	stuck_level["par_ticks"] = 20
	stuck_level["solution"] = [[0, "hire_picker", 0]]
	var stuck_res := Validator.validate(stuck_level)
	check(not bool(stuck_res["ok"]), "solution that deadlocks the laundry rejected")
	var stuck_msg := str(stuck_res["errors"])
	check(stuck_msg.find("stuck") >= 0, "deadlock error mentions stuck: %s" % stuck_msg)


func test_sweep() -> void:
	print("== laundry sweep: %d seeds x 6 difficulties ==" % SEEDS_PER_DIFFICULTY)
	for d in range(1, 7):
		var t0 := Time.get_ticks_msec()
		var bad := 0
		var missing_upgrade := 0
		var missing_helpers := 0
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
			if d >= 3 and not solution_has_action(lvl["solution"], "upgrade_laundry"):
				missing_upgrade += 1
			if d >= 3:
				for helper_action in ["hire_picker", "hire_runner", "hire_folder", "hire_cashier"]:
					if not solution_has_action(lvl["solution"], helper_action):
						missing_helpers += 1
		check(bad == 0, "laundry d=%d all seeds valid (bad=%d)" % [d, bad])
		if d >= 3:
			check(missing_upgrade == 0, "laundry d=%d sweep exercises upgrade (%d missing)" % [d, missing_upgrade])
			check(missing_helpers == 0, "laundry d=%d sweep exercises all helpers (%d missing)" % [d, missing_helpers])
		print("  d=%d  par=%d..%d ticks (%.1fs..%.1fs)  total=%d ms  invalid=%d" % [
			d, min_par, max_par, min_par * 0.1, max_par * 0.1, Time.get_ticks_msec() - t0, bad])


func test_daily() -> void:
	var daily_d := int(Gen.load_config()["daily_difficulty"])
	var params := Gen.difficulty_params(daily_d)
	print("== laundry daily (50 dates, difficulty %d) ==" % daily_d)
	for i in 50:
		var dt := "2026-%02d-%02d" % [1 + i / 28, 1 + i % 28]
		var seed_value := Daily.for_date("laundry", dt)
		var lvl := Gen.generate(seed_value, daily_d)
		var par := int(lvl["par_ticks"])
		check(int(lvl["difficulty"]) == daily_d, "daily difficulty (%s)" % dt)
		check(par >= int(params["par_min_ticks"]) and par <= int(params["par_max_ticks"]), "daily par in window (%s)" % dt)
		check(bool(Validator.validate(lvl)["ok"]), "daily laundry level valid (%s)" % dt)
	var locked_seed := Daily.for_date("laundry", "2026-12-28")
	check(locked_seed == LOCKED_SEED_2026_12_28, "laundry locked seed 2026-12-28 unchanged")
	print("  laundry seed 2026-12-28 = %d" % locked_seed)
