extends SceneTree
## Headless tests for Carpentry Tycoon rules, policy, generator and validator.
## Run: godot --headless --path . -s tests/test_carpentry_generator.gd

const Gen := preload("res://games/carpentry/carpentry_generator.gd")
const Rules := preload("res://games/carpentry/carpentry_rules.gd")
const Policy := preload("res://games/carpentry/carpentry_policy.gd")
const Validator := preload("res://games/carpentry/carpentry_validator.gd")
const Registry := preload("res://core/game_registry.gd")
const Daily := preload("res://core/daily_seed.gd")

const SEEDS_PER_DIFFICULTY := 60
const LOCKED_SEED_2026_12_28 := 1435882696

var _failures := 0
var _checks := 0


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_config()
	test_costs()
	test_actions()
	test_three_stage_chain()
	test_helpers()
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
		"version": 1, "game": "carpentry", "seed": 7, "difficulty": 4, "tick_ms": 100,
		"starting_money": 30, "starting_workbenches": 1, "starting_logs": 6,
		"furniture_value": 10, "timber_plots": 3, "regrow_ticks": 3,
		"log_capacity": 10, "plank_capacity": 4, "counter_capacity": 3,
		"queue_capacity": 4, "carry_capacity": 4, "furniture_carry": 2,
		"craft_ticks": 5, "max_workbenches": 2, "workbench_base_cost": 25,
		"workbench_cost_growth": 1.25, "workbench_costs": [25, 32, 40, 49],
		"logger_cost": 30, "logger_ticks": 2, "sawyer_ticks": 2,
		"runner_ticks": 2, "cashier_cost": 40, "cashier_ticks": 5,
		"workshop_upgrade_costs": [20, 30], "workshop_upgrade_workbenches": 1,
		"workshop_upgrade_planks": 1, "workshop_upgrade_counter": 1,
		"workshop_upgrade_carry": 1,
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
	print("== carpentry config ==")
	var cfg := Gen.load_config()
	check(int(cfg["max_difficulty"]) == 6, "max_difficulty 6")
	check(int(cfg["daily_difficulty"]) == 4, "daily default level 4")
	check(int(cfg["tick_ms"]) == 100, "tick_ms 100")
	check(int(cfg["starting_money"]) == 30, "starts with 30 coins")
	check(int(cfg["starting_workbenches"]) == 1, "starts with one workbench")
	check(int(cfg["starting_logs"]) == 6, "starts with six logs")
	check(int(cfg["furniture_value"]) == 10, "furniture value 10")
	check(int(cfg["timber_plots"]) == 6, "six timber plots")
	check(int(cfg["regrow_ticks"]) == 10, "plots regrow in 10 ticks")
	check(int(cfg["log_capacity"]) == 10, "log pile capacity 10")
	check(int(cfg["plank_capacity"]) == 6, "plank rack capacity 6")
	check(int(cfg["counter_capacity"]) == 4, "counter capacity 4")
	check(int(cfg["queue_capacity"]) == 4, "queue capacity 4")
	check(int(cfg["carry_capacity"]) == 4, "carry capacity 4")
	check(int(cfg["furniture_carry"]) == 2, "furniture carry capacity 2")
	check(int(cfg["logger_ticks"]) == 2, "logger interval 2 ticks")
	check(int(cfg["sawyer_ticks"]) == 2, "sawyer interval 2 ticks")
	check(int(cfg["runner_ticks"]) == 2, "runner interval 2 ticks")
	check(int(cfg["cashier_ticks"]) == 10, "cashier interval 10 ticks")
	check(absf(float(cfg["workbench_cost_growth"]) - 1.25) < 0.0001, "workbench cost growth 1.25")
	check(int(cfg["workshop_upgrade_workbenches"]) == 1, "workshop upgrade +1 workbench cap")
	check(int(cfg["workshop_upgrade_planks"]) == 2, "workshop upgrade +2 plank rack")
	check(int(cfg["workshop_upgrade_counter"]) == 2, "workshop upgrade +2 counter")
	check(int(cfg["workshop_upgrade_carry"]) == 1, "workshop upgrade +1 carry")
	check((cfg["difficulties"] as Array).size() == 6, "6 difficulty rows")
	for d in range(1, 7):
		var params := Gen.difficulty_params(d)
		check(int(params["level"]) == d, "params %d level" % d)
		check(int(params["goal_coins"]) % 10 == 0, "d=%d goal multiple of 10" % d)
		check(int(params["par_min_ticks"]) < int(params["par_max_ticks"]), "d=%d par window ordered" % d)
		check((params["workshop_upgrade_costs"] as Array).size() == 2, "d=%d two workshop upgrade tiers" % d)
		var upgrades: Array = params["workshop_upgrade_costs"]
		check(int(upgrades[0]) > 0 and int(upgrades[1]) > int(upgrades[0]), "d=%d workshop costs increasing" % d)
		check(int(params["max_workbenches"]) >= int(params["starting_workbenches"]) + 1, "d=%d room to buy workbenches" % d)
		check(int(params["craft_ticks"]) > 0, "d=%d craft_ticks positive" % d)
	check(int(Gen.difficulty_params(1)["goal_coins"]) == 100, "row 1 goal 100")
	check(int(Gen.difficulty_params(6)["goal_coins"]) == 6000, "row 6 goal 6000")
	check(int(Gen.difficulty_params(1)["craft_ticks"]) == 45, "row 1 craft_ticks 45")
	check(int(Gen.difficulty_params(6)["craft_ticks"]) == 28, "row 6 craft_ticks 28")
	check(Gen.difficulty_params(0)["level"] == 1 and Gen.difficulty_params(99)["level"] == 6, "difficulty clamps")
	check(Registry.title("carpentry") == "CARPENTRY TYCOON", "registry title")
	check(Registry.has_game("carpentry"), "registry has carpentry")
	check(ResourceLoader.exists(Registry.scene_path("carpentry")), "carpentry scene exists")
	check(Registry.resolve_difficulty("carpentry", "daily", 0) == 4, "registry daily default")
	check(Registry.practice_difficulty("carpentry") == 3, "practice default one notch lower")
	check(Registry.resolve_difficulty("carpentry", "practice", 0) == 3, "registry practice default")
	check(Registry.max_difficulty("carpentry") == 6, "registry max difficulty")


func test_costs() -> void:
	print("== carpentry costs ==")
	var expected_28 := [28, 35, 44, 55, 69, 86, 107, 134, 167, 209, 261]
	for n in expected_28.size():
		check(Rules.workbench_cost(28, n) == int(expected_28[n]), "workbench_cost(28, %d) == %d" % [n, expected_28[n]])
	var expected_25 := [25, 32, 40, 49, 62]
	for n in expected_25.size():
		check(Rules.workbench_cost(25, n) == int(expected_25[n]), "workbench_cost(25, %d) == %d" % [n, expected_25[n]])
	check(Rules.workbench_cost(32, 13) == 583, "workbench_cost(32, 13) == 583")
	check(Rules.workbench_cost(28, 0) == 28, "first workbench costs base cost")
	for n in range(1, 16):
		check(Rules.workbench_cost(28, n) > Rules.workbench_cost(28, n - 1), "workbench_cost increases at %d" % n)
	var level := make_level()
	check(Rules.logger_cost(level) == 30, "logger cost from level")
	check(Rules.sawyer_cost(level) == 35, "sawyer cost round5(1.2 * logger)")
	check(Rules.runner_cost(level) == 40, "runner cost round5(1.4 * logger)")
	check(Rules.cashier_cost(level) == 40, "cashier cost from level")
	var level2 := make_level({"logger_cost": 45, "cashier_cost": 60})
	check(Rules.sawyer_cost(level2) == 55, "sawyer cost derived 45 -> 55")
	check(Rules.runner_cost(level2) == 65, "runner cost derived 45 -> 65")


func test_actions() -> void:
	print("== carpentry actions ==")
	var level := make_level()
	var state := Rules.new_state(level)
	check(int(state["tick"]) == 0, "initial tick")
	check(int(state["money"]) == 30, "initial money")
	check(int(state["earned"]) == 0, "initial earned")
	check(int(state["plots"]) == 3, "initial plots")
	check((state["plot_timers"] as Array) == [0, 0, 0], "plots start ripe")
	check(int(state["logs"]) == 6, "initial logs")
	check(int(state["planks"]) == 0, "initial planks")
	check(int(state["workbenches"]) == 1, "initial workbenches")
	check((state["craft_timers"] as Array) == [0], "initial craft timers free")
	check((state["crafted"] as Array).is_empty(), "initial crafted empty")
	check(int(state["counter"]) == 0, "initial counter empty")
	check(int(state["workshop_level"]) == 0, "initial workshop level")
	check(not bool(state["logger_hired"]) and not bool(state["sawyer_hired"]) \
		and not bool(state["runner_hired"]) and not bool(state["cashier_hired"]), "nobody hired")

	# harvest: first ripe plot, logs pile space and regrow timer.
	var s1 := Rules.new_state(level)
	check(Rules.apply_action(level, s1, "harvest"), "harvest ripe plot")
	check(int(s1["logs"]) == 7 and int(s1["logs_harvested"]) == 1, "harvest adds one log")
	check((s1["plot_timers"] as Array) == [3, 0, 0], "harvest resets first plot timer")
	check(Rules.apply_action(level, s1, "harvest"), "harvest second ripe plot")
	check((s1["plot_timers"] as Array) == [3, 3, 0], "harvest picks next ripe plot")
	var s1b := Rules.new_state(level)
	s1b["logs"] = 10
	check(not Rules.apply_action(level, s1b, "harvest"), "harvest rejected when log pile full")
	s1b["logs"] = 0
	s1b["plot_timers"] = [3, 3, 3]
	check(not Rules.apply_action(level, s1b, "harvest"), "harvest rejected when all plots regrowing")

	# saw: converts one log into one plank up to rack capacity.
	var s2 := Rules.new_state(level)
	check(Rules.apply_action(level, s2, "saw"), "saw one log")
	check(int(s2["logs"]) == 5 and int(s2["planks"]) == 1 and int(s2["planks_sawn"]) == 1, "saw converts log to plank")
	s2["planks"] = 4
	check(not Rules.apply_action(level, s2, "saw"), "saw rejected when plank rack full")
	s2["planks"] = 0
	s2["logs"] = 0
	check(not Rules.apply_action(level, s2, "saw"), "saw rejected with no logs")

	# craft: consumes one plank and starts the first free workbench timer.
	var s3 := Rules.new_state(level)
	s3["planks"] = 2
	check(Rules.apply_action(level, s3, "craft"), "craft starts workbench")
	check(int(s3["planks"]) == 1 and (s3["craft_timers"] as Array) == [5], "craft consumes plank and sets timer")
	check(not Rules.apply_action(level, s3, "craft"), "craft rejected while only workbench busy")
	var level2 := make_level({"starting_workbenches": 2})
	var s3b := Rules.new_state(level2)
	s3b["planks"] = 2
	check(Rules.apply_action(level2, s3b, "craft"), "craft first of two benches")
	check(Rules.apply_action(level2, s3b, "craft"), "craft second of two benches")
	check((s3b["craft_timers"] as Array) == [5, 5] and int(s3b["planks"]) == 0, "both benches crafting")
	check(not Rules.apply_action(level2, s3b, "craft"), "craft rejected when all benches busy and no planks")

	# deliver: crafted furniture moves to the counter up to capacity.
	var s4 := Rules.new_state(level)
	check(not Rules.apply_action(level, s4, "deliver"), "deliver rejected with nothing crafted")
	s4["crafted"] = [0]
	check(Rules.apply_action(level, s4, "deliver"), "deliver crafted furniture")
	check((s4["crafted"] as Array).is_empty(), "crafted slot cleared")
	check(int(s4["counter"]) == 1 and int(s4["furniture_delivered"]) == 1, "counter incremented")
	s4["counter"] = 3
	s4["crafted"] = [0]
	check(not Rules.apply_action(level, s4, "deliver"), "deliver rejected when counter full")

	# serve: sells all counter furniture for furniture_value.
	var s5 := Rules.new_state(level)
	check(not Rules.apply_action(level, s5, "serve"), "serve rejected empty")
	s5["counter"] = 2
	check(Rules.apply_action(level, s5, "serve"), "serve counter stock")
	check(int(s5["money"]) == 50 and int(s5["earned"]) == 20, "serve pays furniture_value each")
	check(int(s5["furniture_sold"]) == 2 and int(s5["counter"]) == 0, "serve empties counter and counts sold")

	# buy_workbench prices grow and respect the workshop cap / upgrades.
	var s6 := Rules.new_state(level)
	s6["money"] = 1000
	check(Rules.next_workbench_cost(level, s6) == 32, "next workbench cost at 1 owned")
	check(Rules.apply_action(level, s6, "buy_workbench"), "buy second workbench")
	check(int(s6["money"]) == 968 and int(s6["workbenches"]) == 2, "second workbench cost 32")
	check((s6["craft_timers"] as Array) == [0, 0], "new workbench starts free")
	check(int(s6["workbenches_bought"]) == 1, "workbenches_bought stat")
	check(not Rules.apply_action(level, s6, "buy_workbench"), "workbench cap at base level")
	check(Rules.next_workbench_cost(level, s6) == -1, "no next workbench at cap")
	s6["workshop_level"] = 1
	check(Rules.next_workbench_cost(level, s6) == 40, "next workbench cost after workshop upgrade")
	check(Rules.apply_action(level, s6, "buy_workbench"), "buy third workbench with upgraded workshop")
	check(int(s6["money"]) == 928 and int(s6["workbenches"]) == 3, "third workbench cost 40")
	s6["workshop_level"] = 2
	check(Rules.apply_action(level, s6, "buy_workbench"), "buy fourth workbench at max workshop")
	check(int(s6["money"]) == 879 and int(s6["workbenches"]) == 4, "fourth workbench cost 49")
	check(not Rules.apply_action(level, s6, "buy_workbench"), "no more workbenches at total cap")
	var s6b := Rules.new_state(level)
	s6b["money"] = 31
	check(not Rules.apply_action(level, s6b, "buy_workbench"), "buy_workbench rejected when one coin short")

	# upgrade_workshop costs, tiers and bonuses.
	var s7 := Rules.new_state(level)
	s7["money"] = 50
	check(Rules.next_workshop_upgrade_cost(level, s7) == 20, "first workshop upgrade costs 20")
	check(Rules.plank_capacity(level, s7) == 4 and Rules.counter_capacity(level, s7) == 3, "base capacities")
	check(Rules.apply_action(level, s7, "upgrade_workshop"), "first workshop upgrade")
	check(int(s7["money"]) == 30 and int(s7["workshop_level"]) == 1, "workshop level 1")
	check(Rules.max_workbenches(level, s7) == 3, "workbench cap +1")
	check(Rules.plank_capacity(level, s7) == 5, "plank rack +1")
	check(Rules.counter_capacity(level, s7) == 4, "counter +1")
	check(Rules.carry_capacity(level, s7) == 5, "carry +1")
	check(Rules.next_workshop_upgrade_cost(level, s7) == 30, "second workshop upgrade costs 30")
	check(Rules.apply_action(level, s7, "upgrade_workshop"), "second workshop upgrade")
	check(int(s7["money"]) == 0 and int(s7["workshop_level"]) == 2, "workshop level 2")
	check(Rules.max_workbenches(level, s7) == 4 and Rules.plank_capacity(level, s7) == 6, "level 2 caps")
	check(Rules.counter_capacity(level, s7) == 5 and Rules.carry_capacity(level, s7) == 6, "level 2 counter/carry")
	check(not Rules.apply_action(level, s7, "upgrade_workshop"), "no workshop upgrade beyond final tier")
	check(Rules.next_workshop_upgrade_cost(level, s7) == -1, "no upgrade cost at max")
	var s7b := Rules.new_state(level)
	s7b["money"] = 19
	check(not Rules.apply_action(level, s7b, "upgrade_workshop"), "upgrade rejected when short")

	# hire_logger / hire_sawyer / hire_runner / hire_cashier.
	var s8 := Rules.new_state(level)
	s8["money"] = 200
	check(Rules.apply_action(level, s8, "hire_logger"), "hire logger")
	check(int(s8["money"]) == 170 and bool(s8["logger_hired"]) and int(s8["logger_timer"]) == 2, "logger hired with timer")
	check(not Rules.apply_action(level, s8, "hire_logger"), "cannot hire logger twice")
	check(Rules.apply_action(level, s8, "hire_sawyer"), "hire sawyer")
	check(int(s8["money"]) == 135 and bool(s8["sawyer_hired"]) and int(s8["sawyer_timer"]) == 2, "sawyer hired with timer")
	check(not Rules.apply_action(level, s8, "hire_sawyer"), "cannot hire sawyer twice")
	check(Rules.apply_action(level, s8, "hire_runner"), "hire runner")
	check(int(s8["money"]) == 95 and bool(s8["runner_hired"]) and int(s8["runner_timer"]) == 2, "runner hired with timer")
	check(not Rules.apply_action(level, s8, "hire_runner"), "cannot hire runner twice")
	check(Rules.apply_action(level, s8, "hire_cashier"), "hire cashier")
	check(int(s8["money"]) == 55 and bool(s8["cashier_hired"]) and int(s8["cashier_timer"]) == 5, "cashier hired with timer")
	check(not Rules.apply_action(level, s8, "hire_cashier"), "cannot hire cashier twice")
	var s8b := Rules.new_state(level)
	s8b["money"] = 29
	check(not Rules.apply_action(level, s8b, "hire_logger"), "logger rejected when short")
	s8b["money"] = 34
	check(not Rules.apply_action(level, s8b, "hire_sawyer"), "sawyer rejected when short")
	s8b["money"] = 39
	check(not Rules.apply_action(level, s8b, "hire_runner"), "runner rejected when short")
	check(not Rules.apply_action(level, s8b, "hire_cashier"), "cashier rejected when short")

	# Invalid actions are strict no-ops.
	var s9 := Rules.new_state(level)
	s9["money"] = 7
	s9["logs"] = 0
	s9["planks"] = 0
	s9["plot_timers"] = [3, 3, 3]
	s9["craft_timers"] = [5]
	s9["counter"] = 0
	var before := JSON.stringify(s9)
	check(not Rules.apply_action(level, s9, "harvest", 0), "invalid harvest")
	check(not Rules.apply_action(level, s9, "saw", 0), "invalid saw")
	check(not Rules.apply_action(level, s9, "craft", 0), "invalid craft")
	check(not Rules.apply_action(level, s9, "deliver", 0), "invalid deliver")
	check(not Rules.apply_action(level, s9, "serve", 0), "invalid serve")
	check(not Rules.apply_action(level, s9, "buy_workbench", 0), "invalid buy_workbench")
	check(not Rules.apply_action(level, s9, "upgrade_workshop", 0), "invalid upgrade_workshop")
	check(not Rules.apply_action(level, s9, "hire_logger", 0), "invalid hire_logger")
	check(not Rules.apply_action(level, s9, "hire_sawyer", 0), "invalid hire_sawyer")
	check(not Rules.apply_action(level, s9, "hire_runner", 0), "invalid hire_runner")
	check(not Rules.apply_action(level, s9, "hire_cashier", 0), "invalid hire_cashier")
	check(not Rules.apply_action(level, s9, "dance", 0), "unknown action rejected")
	check(JSON.stringify(s9) == before, "invalid actions do not mutate state")

	# clone_state is deep.
	var s10 := Rules.new_state(level)
	s10["crafted"] = [0]
	s10["plot_timers"] = [2, 3, 0]
	s10["craft_timers"] = [4]
	var cl := Rules.clone_state(s10)
	(cl["crafted"] as Array).append(1)
	(cl["plot_timers"] as Array)[0] = 9
	(cl["craft_timers"] as Array)[0] = 9
	cl["money"] = 0
	check((s10["crafted"] as Array) == [0] and s10["money"] != 0, "clone_state copies crafted and scalars")
	check((s10["plot_timers"] as Array) == [2, 3, 0] and (s10["craft_timers"] as Array)[0] == 4, "clone_state copies timer arrays")


func test_three_stage_chain() -> void:
	print("== carpentry three-stage chain ==")
	var level := make_level({
		"craft_ticks": 3, "regrow_ticks": 2, "starting_logs": 0,
		"timber_plots": 2, "plank_capacity": 4, "starting_workbenches": 1,
	})
	var s := Rules.new_state(level)
	# Tick 1: harvest both ripe plots and saw one log into a plank.
	Rules.step(level, s, [["harvest", 0], ["harvest", 0], ["saw", 0]])
	check(int(s["tick"]) == 1, "tick advances")
	check(int(s["logs"]) == 1 and int(s["planks"]) == 1, "harvest 2 logs and saw 1 plank")
	check(int(s["logs_harvested"]) == 2 and int(s["planks_sawn"]) == 1, "harvest/saw stats")
	check((s["plot_timers"] as Array) == [1, 1], "plots regrew one tick")
	# Tick 2: load the plank into the workbench (timed crafting starts).
	Rules.step(level, s, [["craft", 0], ["craft", 0]])
	check(int(s["planks"]) == 0, "craft consumed the plank")
	check((s["craft_timers"] as Array) == [2], "craft timer started and ticked once")
	check((s["plot_timers"] as Array) == [0, 0], "plots ripe again after regrow_ticks")
	check((s["crafted"] as Array).is_empty(), "not crafted early")
	# Tick 3: still crafting.
	Rules.step(level, s)
	check((s["craft_timers"] as Array) == [1], "craft timer ticks down")
	check((s["crafted"] as Array).is_empty() and int(s["furniture_crafted"]) == 0, "not crafted at timer 1")
	# Tick 4: finished furniture appears on the workbench.
	Rules.step(level, s)
	check((s["crafted"] as Array) == [0], "furniture crafted when timer hits zero")
	check(int(s["furniture_crafted"]) == 1, "furniture_crafted stat")
	check((s["craft_timers"] as Array) == [0], "workbench timer zero once crafted")
	# Deliver and serve.
	Rules.step(level, s, [["deliver", 0]])
	check((s["crafted"] as Array).is_empty() and int(s["counter"]) == 1, "crafted delivered to counter")
	check(int(s["furniture_delivered"]) == 1, "furniture_delivered stat")
	Rules.step(level, s, [["serve", 0]])
	check(int(s["earned"]) == 10 and int(s["furniture_sold"]) == 1, "counter served for coins")
	check(int(s["counter"]) == 0, "counter emptied on serve")

	# Stage stalls: full plank rack blocks sawing, busy bench blocks crafting and
	# a full counter blocks delivery until space is freed.
	var s2 := Rules.new_state(level)
	s2["logs"] = 2
	s2["planks"] = 4
	check(not Rules.apply_action(level, s2, "saw"), "saw stalls at plank capacity")
	s2["craft_timers"] = [3]
	check(not Rules.apply_action(level, s2, "craft"), "craft stalls while bench busy")
	var s3 := Rules.new_state(level)
	s3["crafted"] = [0]
	s3["counter"] = 3
	check(not Rules.apply_action(level, s3, "deliver"), "deliver stalls at counter capacity")
	Rules.apply_action(level, s3, "serve")
	check(Rules.apply_action(level, s3, "deliver"), "deliver resumes after serve frees counter")

	# Two workbenches craft in parallel and finish in index order.
	var l2 := make_level({"starting_workbenches": 2, "craft_ticks": 2})
	var s4 := Rules.new_state(l2)
	s4["planks"] = 2
	Rules.step(l2, s4, [["craft", 0], ["craft", 0]])
	check((s4["craft_timers"] as Array) == [1, 1], "both workbenches crafting in parallel")
	check((s4["crafted"] as Array).is_empty(), "neither finished after one tick")
	Rules.step(l2, s4)
	check((s4["crafted"] as Array) == [0, 1], "both workbenches finish together")
	check(int(s4["furniture_crafted"]) == 2, "two furniture crafted")


func test_helpers() -> void:
	print("== carpentry helpers ==")
	# Logger auto-harvests ripe plots into the log pile.
	var l1 := make_level({"starting_logs": 0, "regrow_ticks": 3, "logger_ticks": 2, "timber_plots": 2})
	var s1 := Rules.new_state(l1)
	s1["money"] = 100
	check(Rules.apply_action(l1, s1, "hire_logger"), "hire logger")
	check(int(s1["money"]) == 70 and int(s1["logger_timer"]) == 2, "logger paid and timer armed")
	Rules.step(l1, s1)
	check(int(s1["logs"]) == 0 and int(s1["logger_timer"]) == 1, "logger waits for interval")
	Rules.step(l1, s1)
	check(int(s1["logs"]) == 1 and int(s1["logs_harvested"]) == 1, "logger harvests a ripe plot")
	check((s1["plot_timers"] as Array) == [3, 0], "logger resets harvested plot regrow")
	check(int(s1["logger_timer"]) == 2, "logger timer resets after harvest")
	Rules.step(l1, s1)
	Rules.step(l1, s1)
	check(int(s1["logs"]) == 2, "logger harvests the next ripe plot")
	# Logger waits when log pile full, then harvests when space opens.
	var s1b := Rules.new_state(l1)
	s1b["logger_hired"] = true
	s1b["logger_timer"] = 0
	s1b["logs"] = 10
	Rules.step(l1, s1b)
	check(int(s1b["logs"]) == 10 and int(s1b["logs_harvested"]) == 0 and int(s1b["logger_timer"]) == 0, "logger waits at full log pile")
	s1b["logs"] = 9
	Rules.step(l1, s1b)
	check(int(s1b["logs"]) == 10 and int(s1b["logs_harvested"]) == 1 and int(s1b["logger_timer"]) == 2, "logger harvests once pile has space")

	# Sawyer auto-converts logs into planks on its interval.
	var l2 := make_level({"sawyer_ticks": 2})
	var s2 := Rules.new_state(l2)
	s2["money"] = 100
	s2["logs"] = 3
	s2["planks"] = 0
	check(Rules.apply_action(l2, s2, "hire_sawyer"), "hire sawyer")
	check(int(s2["money"]) == 65 and int(s2["sawyer_timer"]) == 2, "sawyer paid and timer armed")
	Rules.step(l2, s2)
	check(int(s2["logs"]) == 3 and int(s2["planks"]) == 0 and int(s2["sawyer_timer"]) == 1, "sawyer waits for interval")
	Rules.step(l2, s2)
	check(int(s2["logs"]) == 2 and int(s2["planks"]) == 1 and int(s2["planks_sawn"]) == 1, "sawyer converts a log")
	check(int(s2["sawyer_timer"]) == 2, "sawyer timer resets after sawing")
	Rules.step(l2, s2)
	Rules.step(l2, s2)
	check(int(s2["logs"]) == 1 and int(s2["planks"]) == 2 and int(s2["planks_sawn"]) == 2, "sawyer converts on next interval")
	# Sawyer waits when rack full or logs empty.
	var s2b := Rules.new_state(l2)
	s2b["sawyer_hired"] = true
	s2b["sawyer_timer"] = 0
	s2b["logs"] = 2
	s2b["planks"] = 4
	Rules.step(l2, s2b)
	check(int(s2b["logs"]) == 2 and int(s2b["planks"]) == 4 and int(s2b["sawyer_timer"]) == 0, "sawyer waits at full plank rack")
	s2b["planks"] = 0
	s2b["logs"] = 0
	Rules.step(l2, s2b)
	check(int(s2b["planks"]) == 0 and int(s2b["sawyer_timer"]) == 0, "sawyer waits with no logs")
	s2b["logs"] = 1
	Rules.step(l2, s2b)
	check(int(s2b["planks"]) == 1 and int(s2b["logs"]) == 0, "sawyer acts once logs arrive")

	# Runner auto-delivers crafted furniture to the counter.
	var l3 := make_level({"runner_ticks": 2})
	var s3 := Rules.new_state(l3)
	s3["money"] = 100
	s3["crafted"] = [0]
	s3["counter"] = 0
	check(Rules.apply_action(l3, s3, "hire_runner"), "hire runner")
	check(int(s3["money"]) == 60 and int(s3["runner_timer"]) == 2, "runner paid and timer armed")
	Rules.step(l3, s3)
	check((s3["crafted"] as Array) == [0] and int(s3["counter"]) == 0 and int(s3["runner_timer"]) == 1, "runner waits for interval")
	Rules.step(l3, s3)
	check((s3["crafted"] as Array).is_empty() and int(s3["counter"]) == 1, "runner delivers crafted furniture")
	check(int(s3["furniture_delivered"]) == 1 and int(s3["runner_timer"]) == 2, "deliver stat and timer reset")
	var s3b := Rules.new_state(l3)
	s3b["runner_hired"] = true
	s3b["runner_timer"] = 0
	s3b["crafted"] = [0]
	s3b["counter"] = 3
	Rules.step(l3, s3b)
	check((s3b["crafted"] as Array) == [0] and int(s3b["counter"]) == 3 and int(s3b["runner_timer"]) == 0, "runner waits when counter full")
	s3b["counter"] = 2
	Rules.step(l3, s3b)
	check((s3b["crafted"] as Array).is_empty() and int(s3b["counter"]) == 3 and int(s3b["furniture_delivered"]) == 1, "runner delivers once counter has space")

	# Cashier auto-sells counter stock on its interval.
	var l4 := make_level({"cashier_ticks": 5})
	var s4 := Rules.new_state(l4)
	s4["money"] = 100
	s4["counter"] = 2
	check(Rules.apply_action(l4, s4, "hire_cashier"), "hire cashier")
	check(int(s4["money"]) == 60 and int(s4["cashier_timer"]) == 5, "cashier paid and timer armed")
	for _i in 4:
		Rules.step(l4, s4)
	check(int(s4["earned"]) == 0 and int(s4["counter"]) == 2 and int(s4["cashier_timer"]) == 1, "cashier has not acted yet")
	Rules.step(l4, s4)
	check(int(s4["earned"]) == 20 and int(s4["counter"]) == 0 and int(s4["furniture_sold"]) == 2, "cashier sells counter stock")
	check(int(s4["money"]) == 80 and int(s4["cashier_timer"]) == 5, "cashier proceeds and timer resets")
	var s4b := Rules.new_state(l4)
	s4b["cashier_hired"] = true
	s4b["cashier_timer"] = 0
	s4b["counter"] = 0
	Rules.step(l4, s4b)
	check(int(s4b["earned"]) == 0 and int(s4b["cashier_timer"]) == 0, "cashier idles on empty counter")
	s4b["counter"] = 1
	Rules.step(l4, s4b)
	check(int(s4b["earned"]) == 10 and int(s4b["cashier_timer"]) == 5, "idle cashier serves as soon as stock arrives")


func test_upgrade() -> void:
	print("== carpentry workshop upgrade ==")
	# Upgrading mid-tick grows the plank rack before later actions that tick.
	var level := make_level({"plank_capacity": 1, "starting_logs": 2, "starting_workbenches": 1})
	var state := Rules.new_state(level)
	state["money"] = 100
	state["planks"] = 1
	Rules.step(level, state, [["saw", 0], ["upgrade_workshop", 0], ["saw", 0]])
	check(int(state["workshop_level"]) == 1, "workshop upgraded during action phase")
	check(int(state["money"]) == 80, "workshop upgrade cost 20 paid")
	check(int(state["planks"]) == 2 and int(state["logs"]) == 1, "first saw blocked at base cap, second saw allowed after upgrade")
	check(int(state["planks_sawn"]) == 1, "only the post-upgrade saw counted")

	# Capacity helpers scale with workshop level.
	var s2 := Rules.new_state(level)
	check(Rules.max_workbenches(level, s2) == 2, "base max workbenches 2")
	check(Rules.plank_capacity(level, s2) == 1, "base plank capacity 1")
	check(Rules.counter_capacity(level, s2) == 3, "base counter capacity 3")
	check(Rules.carry_capacity(level, s2) == 4, "base carry capacity 4")
	s2["workshop_level"] = 1
	check(Rules.max_workbenches(level, s2) == 3 and Rules.plank_capacity(level, s2) == 2, "level 1 max benches/planks")
	check(Rules.counter_capacity(level, s2) == 4 and Rules.carry_capacity(level, s2) == 5, "level 1 counter/carry")
	s2["workshop_level"] = 2
	check(Rules.max_workbenches(level, s2) == 4 and Rules.plank_capacity(level, s2) == 3, "level 2 max benches/planks")
	check(Rules.counter_capacity(level, s2) == 5 and Rules.carry_capacity(level, s2) == 6, "level 2 counter/carry")


func test_win_and_stuck() -> void:
	print("== carpentry win & stuck ==")
	var level := make_level({"goal_coins": 100})
	var s1 := Rules.new_state(level)
	s1["earned"] = 99
	check(not Rules.is_won(level, s1), "not won below goal")
	s1["earned"] = 100
	check(Rules.is_won(level, s1), "won at goal")
	var s1b := Rules.new_state(level)
	s1b["counter"] = 10
	Rules.step(level, s1b, [["serve", 0]])
	check(int(s1b["earned"]) == 100 and Rules.is_won(level, s1b), "serve action can win on the tick")

	# Stuck (a): no workbenches and cannot afford the first one.
	var s2 := Rules.new_state(level)
	s2["workbenches"] = 0
	s2["craft_timers"] = []
	s2["money"] = 24
	s2["logs"] = 0
	s2["planks"] = 0
	check(Rules.is_stuck(level, s2), "stuck: no workbench and cannot buy one")
	s2["money"] = 25
	check(not Rules.is_stuck(level, s2), "not stuck when first workbench affordable")
	s2["money"] = 0
	s2["counter"] = 1
	check(not Rules.is_stuck(level, s2), "not stuck with counter stock to serve")
	s2["counter"] = 0
	s2["crafted"] = [0]
	check(not Rules.is_stuck(level, s2), "not stuck with crafted furniture to deliver")
	s2["crafted"] = []
	s2["planks"] = 1
	check(Rules.is_stuck(level, s2), "planks alone without a workbench cannot earn")
	s2["earned"] = 100
	check(not Rules.is_stuck(level, s2), "won is never stuck")

	# Stuck (b): workbenches exist but no timber and an empty pipeline.
	var s3 := Rules.new_state(level)
	s3["plots"] = 0
	s3["plot_timers"] = []
	s3["logs"] = 0
	s3["planks"] = 0
	s3["counter"] = 0
	s3["crafted"] = []
	s3["craft_timers"] = [0]
	check(Rules.is_stuck(level, s3), "stuck: no plots and empty pipeline")
	s3["logs"] = 1
	check(not Rules.is_stuck(level, s3), "not stuck with a log left")
	s3["logs"] = 0
	s3["planks"] = 1
	check(not Rules.is_stuck(level, s3), "not stuck with a plank left")
	s3["planks"] = 0
	s3["counter"] = 1
	check(not Rules.is_stuck(level, s3), "not stuck with counter stock")
	s3["counter"] = 0
	s3["crafted"] = [0]
	check(not Rules.is_stuck(level, s3), "not stuck with crafted furniture")
	s3["crafted"] = []
	s3["craft_timers"] = [2]
	check(not Rules.is_stuck(level, s3), "not stuck with crafting in progress")
	s3["craft_timers"] = [0]
	s3["plots"] = 1
	s3["plot_timers"] = [0]
	check(not Rules.is_stuck(level, s3), "not stuck while a plot remains")

	# Stuck state is reached by simulation when no workbenches and no coins exist.
	var l4 := make_level({
		"starting_workbenches": 0, "starting_logs": 0, "timber_plots": 0,
		"starting_money": 0,
	})
	var s4 := Rules.new_state(l4)
	Rules.step(l4, s4)
	check(Rules.is_stuck(l4, s4), "simulation drifts into stuck")


func test_policy() -> void:
	print("== carpentry policy ==")
	# Priority order on a crafted tight state (no money for helpers/upgrades).
	var level := make_level({"starting_workbenches": 2, "workbench_costs": [25, 32, 40, 49]})
	var s1 := Rules.new_state(level)
	s1["money"] = 0
	s1["crafted"] = [0]
	s1["counter"] = 0
	s1["planks"] = 1
	s1["logs"] = 2
	s1["plot_timers"] = [0, 3, 3]
	var acts := Policy.actions_for_tick(level, s1)
	var got: Array = []
	for a in acts:
		got.append("%s:%d" % [str((a as Array)[0]), int((a as Array)[1])])
	var expected := ["deliver:0", "craft:0", "saw:0", "saw:0", "harvest:0"]
	check(got == expected, "policy priority order: %s" % str(got))
	check((s1["crafted"] as Array) == [0] and int(s1["counter"]) == 0 and int(s1["money"]) == 0, "policy does not mutate the input state")

	# Upgrade when the workbench cap is full, then buy a workbench, then helpers.
	var l2 := make_level({"starting_workbenches": 2, "workbench_costs": [25, 32, 40, 49]})
	var s2 := Rules.new_state(l2)
	s2["money"] = 500
	s2["plot_timers"] = [3, 3, 3]
	s2["logs"] = 0
	s2["planks"] = 0
	var acts2 := Policy.actions_for_tick(l2, s2)
	var got2: Array = []
	for a in acts2:
		got2.append(str((a as Array)[0]))
	check(got2 == ["upgrade_workshop", "buy_workbench", "hire_logger", "hire_sawyer", "hire_runner", "hire_cashier"], "policy upgrade/helpers order: %s" % str(got2))

	# Upgrade not bought while the base workbench cap has room.
	var s3 := Rules.new_state(make_level({"workbench_costs": [25, 32, 40, 49]}))
	s3["money"] = 500
	s3["plot_timers"] = [3, 3, 3]
	s3["logs"] = 0
	s3["planks"] = 0
	var acts3 := Policy.actions_for_tick(make_level({"workbench_costs": [25, 32, 40, 49]}), s3)
	var has_up := false
	var has_buy := false
	for a in acts3:
		if str((a as Array)[0]) == "upgrade_workshop":
			has_up = true
		if str((a as Array)[0]) == "buy_workbench":
			has_buy = true
	check(not has_up, "no workshop upgrade while base workbench cap has room")
	check(has_buy, "policy buys a workbench before upgrading")

	# End-to-end: the policy solves generated levels and uses the automation chain.
	for d in [2, 4, 6]:
		var lvl := Gen.generate(4242, d)
		var res := Policy.solve(lvl)
		check(bool(res["won"]), "d=%d policy wins" % d)
		check(int(res["par_ticks"]) == int(lvl["par_ticks"]), "d=%d policy par matches level" % d)
		check(solution_has_action(lvl["solution"], "harvest"), "d=%d solution harvests logs" % d)
		check(solution_has_action(lvl["solution"], "saw"), "d=%d solution saws planks" % d)
		check(solution_has_action(lvl["solution"], "craft"), "d=%d solution crafts furniture" % d)
		check(solution_has_action(lvl["solution"], "deliver"), "d=%d solution delivers furniture" % d)
		check(solution_has_action(lvl["solution"], "serve"), "d=%d solution serves furniture" % d)
		check(solution_has_action(lvl["solution"], "buy_workbench"), "d=%d solution buys workbenches" % d)
		check(solution_has_action(lvl["solution"], "upgrade_workshop"), "d=%d solution upgrades workshop" % d)
		check(solution_has_action(lvl["solution"], "hire_logger"), "d=%d solution hires logger" % d)
		check(solution_has_action(lvl["solution"], "hire_sawyer"), "d=%d solution hires sawyer" % d)
		check(solution_has_action(lvl["solution"], "hire_runner"), "d=%d solution hires runner" % d)
		check(solution_has_action(lvl["solution"], "hire_cashier"), "d=%d solution hires cashier" % d)
		var final_state := replay(lvl, lvl["solution"])
		check(Rules.is_won(lvl, final_state), "d=%d replay wins" % d)
		check(not Rules.is_stuck(lvl, final_state), "d=%d replay never stuck" % d)
		check(int(final_state["workshop_level"]) >= 1, "d=%d replay upgrades at least once" % d)
		if d >= 4:
			check(int(final_state["workshop_level"]) == Rules.workshop_upgrade_count(lvl), "d=%d replay finishes upgraded workshop" % d)


func test_determinism() -> void:
	print("== carpentry determinism ==")
	for d in range(1, 7):
		for seed_value in [0, 1, 42, 20261228, 0x7fffffff]:
			var a := Gen.generate(seed_value, d)
			var b := Gen.generate(seed_value, d)
			check(JSON.stringify(a) == JSON.stringify(b), "same seed+difficulty identical (seed=%d d=%d)" % [seed_value, d])
	check(JSON.stringify(Gen.generate(111, 3)) != JSON.stringify(Gen.generate(112, 3)), "different seeds differ")
	check(JSON.stringify(Gen.generate(5, 0)) == JSON.stringify(Gen.generate(5, 1)), "difficulty clamped low")
	check(JSON.stringify(Gen.generate(5, 99)) == JSON.stringify(Gen.generate(5, 6)), "difficulty clamped high")


func test_invariants() -> void:
	print("== carpentry invariants ==")
	for d in range(1, 7):
		var params := Gen.difficulty_params(d)
		var lvl := Gen.generate(4242, d)
		check(str(lvl["game"]) == "carpentry", "d=%d game id" % d)
		check(int(lvl["version"]) == 1, "d=%d version" % d)
		check(int(lvl["seed"]) == 4242, "d=%d seed echoed" % d)
		check(int(lvl["difficulty"]) == d, "d=%d difficulty" % d)
		check(int(lvl["tick_ms"]) == 100, "d=%d tick_ms" % d)
		check(int(lvl["starting_money"]) == int(params["starting_money"]), "d=%d starting_money" % d)
		check(int(lvl["starting_workbenches"]) == int(params["starting_workbenches"]), "d=%d starting_workbenches" % d)
		check(int(lvl["starting_logs"]) == int(params["starting_logs"]), "d=%d starting_logs" % d)
		check(int(lvl["furniture_value"]) == int(params["furniture_value"]), "d=%d furniture_value" % d)
		check(int(lvl["timber_plots"]) == int(params["timber_plots"]), "d=%d timber_plots" % d)
		check(int(lvl["regrow_ticks"]) == int(params["regrow_ticks"]), "d=%d regrow_ticks" % d)
		check(int(lvl["log_capacity"]) == int(params["log_capacity"]), "d=%d log_capacity" % d)
		check(int(lvl["plank_capacity"]) == int(params["plank_capacity"]), "d=%d plank_capacity" % d)
		check(int(lvl["counter_capacity"]) == int(params["counter_capacity"]), "d=%d counter_capacity" % d)
		check(int(lvl["queue_capacity"]) == int(params["queue_capacity"]), "d=%d queue_capacity" % d)
		check(int(lvl["carry_capacity"]) == int(params["carry_capacity"]), "d=%d carry_capacity" % d)
		check(int(lvl["furniture_carry"]) == int(params["furniture_carry"]), "d=%d furniture_carry" % d)
		check(int(lvl["max_workbenches"]) == int(params["max_workbenches"]), "d=%d max_workbenches" % d)
		check(int(lvl["logger_ticks"]) == int(params["logger_ticks"]), "d=%d logger_ticks" % d)
		check(int(lvl["sawyer_ticks"]) == int(params["sawyer_ticks"]), "d=%d sawyer_ticks" % d)
		check(int(lvl["runner_ticks"]) == int(params["runner_ticks"]), "d=%d runner_ticks" % d)
		check(int(lvl["cashier_ticks"]) == int(params["cashier_ticks"]), "d=%d cashier_ticks" % d)
		check(int(lvl["workshop_upgrade_workbenches"]) == int(params["workshop_upgrade_workbenches"]), "d=%d upgrade_workbenches" % d)
		check(int(lvl["workshop_upgrade_planks"]) == int(params["workshop_upgrade_planks"]), "d=%d upgrade_planks" % d)
		check(int(lvl["workshop_upgrade_counter"]) == int(params["workshop_upgrade_counter"]), "d=%d upgrade_counter" % d)
		check(int(lvl["workshop_upgrade_carry"]) == int(params["workshop_upgrade_carry"]), "d=%d upgrade_carry" % d)

		# Jitter stays in the documented ranges.
		var goal := int(lvl["goal_coins"])
		var base_goal := int(params["goal_coins"])
		check(goal % 10 == 0 and goal >= 50, "d=%d goal multiple of 10" % d)
		check(absf(float(goal - base_goal)) <= float(base_goal) * 0.10 + 10.0, "d=%d goal within jitter" % d)
		check(absi(int(lvl["craft_ticks"]) - int(params["craft_ticks"])) <= 2, "d=%d craft_ticks within jitter" % d)
		check(absi(int(lvl["workbench_base_cost"]) - int(params["workbench_base_cost"])) <= 2, "d=%d base cost within jitter" % d)
		check(int(lvl["logger_cost"]) % 5 == 0 and absi(int(lvl["logger_cost"]) - int(params["logger_cost"])) <= 5, "d=%d logger cost within jitter" % d)
		check(int(lvl["cashier_cost"]) % 5 == 0 and absi(int(lvl["cashier_cost"]) - int(params["cashier_cost"])) <= 5, "d=%d cashier cost within jitter" % d)
		check(lvl["workshop_upgrade_costs"] == params["workshop_upgrade_costs"], "d=%d workshop upgrade costs from table" % d)
		check(absf(float(lvl["workbench_cost_growth"]) - 1.25) < 0.0001, "d=%d cost growth 1.25" % d)

		# Derived tables and par window.
		var upgrades: Array = params["workshop_upgrade_costs"]
		var total_benches := int(lvl["max_workbenches"]) + upgrades.size() * int(lvl["workshop_upgrade_workbenches"])
		var costs: Array = lvl["workbench_costs"]
		check(costs.size() == total_benches, "d=%d workbench_costs length" % d)
		for n in costs.size():
			check(int(costs[n]) == Rules.workbench_cost(int(lvl["workbench_base_cost"]), n), "d=%d workbench_costs[%d] formula" % [d, n])
		var par := int(lvl["par_ticks"])
		check(par >= int(params["par_min_ticks"]) and par <= int(params["par_max_ticks"]), "d=%d par inside window (%d)" % [d, par])
		check((lvl["solution"] as Array).size() > 0, "d=%d solution non-empty" % d)
		check(bool(Validator.validate(lvl)["ok"]), "d=%d level validates" % d)

	# Per-seed jitter really varies.
	var goals := {}
	var logger_costs := {}
	for i in 20:
		var lvl2 := Gen.generate(1000 + i, 4)
		goals[int(lvl2["goal_coins"])] = true
		logger_costs[int(lvl2["logger_cost"])] = true
	check(goals.size() > 3, "goal jitters across seeds (%d values)" % goals.size())
	check(logger_costs.size() > 1, "logger cost jitters across seeds")


func test_rejects_bad_levels() -> void:
	print("== carpentry validator negatives ==")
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
	bad["workbench_cost_growth"] = 1.5
	check(not bool(Validator.validate(bad)["ok"]), "growth != 1.25 rejected")

	bad = deep_copy(good)
	bad["starting_logs"] = int(good["log_capacity"]) + 1
	check(not bool(Validator.validate(bad)["ok"]), "starting_logs above log_capacity rejected")

	var bad_costs: Array = (deep_copy(good["workbench_costs"]) as Array)
	bad_costs[1] = int(bad_costs[1]) + 1
	bad = deep_copy(good)
	bad["workbench_costs"] = bad_costs
	check(not bool(Validator.validate(bad)["ok"]), "workbench_costs off formula rejected")

	bad = deep_copy(good)
	(bad["workbench_costs"] as Array).append(999)
	check(not bool(Validator.validate(bad)["ok"]), "workbench_costs wrong length rejected")

	bad = deep_copy(good)
	bad["workshop_upgrade_costs"] = [190, 100]
	check(not bool(Validator.validate(bad)["ok"]), "workshop upgrade costs not increasing rejected")

	bad = deep_copy(good)
	bad["max_workbenches"] = 50
	bad["workbench_costs"] = []
	check(not bool(Validator.validate(bad)["ok"]), "oversized workshop rejected")

	bad = deep_copy(good)
	bad["max_workbenches"] = 0
	bad["workbench_costs"] = [25]
	check(not bool(Validator.validate(bad)["ok"]), "max_workbenches below starting rejected")

	bad = deep_copy(good)
	bad["workshop_upgrade_planks"] = -1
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

	# A valid-looking solution that deadlocks the workshop (no workbench, no coins).
	var stuck_level: Dictionary = deep_copy(good)
	stuck_level["starting_workbenches"] = 0
	stuck_level["starting_logs"] = 1
	stuck_level["starting_money"] = 0
	stuck_level["timber_plots"] = 1
	stuck_level["goal_coins"] = 100
	stuck_level["par_ticks"] = 20
	stuck_level["solution"] = [[0, "saw", 0]]
	var stuck_res := Validator.validate(stuck_level)
	check(not bool(stuck_res["ok"]), "solution that deadlocks the workshop rejected")
	var stuck_msg := str(stuck_res["errors"])
	check(stuck_msg.find("stuck") >= 0, "deadlock error mentions stuck: %s" % stuck_msg)


func test_sweep() -> void:
	print("== carpentry sweep: %d seeds x 6 difficulties ==" % SEEDS_PER_DIFFICULTY)
	for d in range(1, 7):
		var t0 := Time.get_ticks_msec()
		var bad := 0
		var unupgraded := 0
		var missing_helper := 0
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
			if d >= 2 and not solution_has_action(lvl["solution"], "upgrade_workshop"):
				unupgraded += 1
			if d >= 3:
				for act in ["hire_logger", "hire_sawyer", "hire_runner", "hire_cashier"]:
					if not solution_has_action(lvl["solution"], act):
						missing_helper += 1
						break
		check(bad == 0, "carpentry d=%d all seeds valid (bad=%d)" % [d, bad])
		if d >= 2:
			check(unupgraded == 0, "carpentry d=%d sweep exercises workshop upgrade (%d missing)" % [d, unupgraded])
		if d >= 3:
			check(missing_helper == 0, "carpentry d=%d sweep exercises all helpers (%d missing)" % [d, missing_helper])
		print("  d=%d  par=%d..%d ticks (%.1fs..%.1fs)  total=%d ms  invalid=%d" % [
			d, min_par, max_par, min_par * 0.1, max_par * 0.1, Time.get_ticks_msec() - t0, bad])


func test_daily() -> void:
	var daily_d := int(Gen.load_config()["daily_difficulty"])
	var params := Gen.difficulty_params(daily_d)
	print("== carpentry daily (50 dates, difficulty %d) ==" % daily_d)
	for i in 50:
		var dt := "2026-%02d-%02d" % [1 + i / 28, 1 + i % 28]
		var seed_value := Daily.for_date("carpentry", dt)
		var lvl := Gen.generate(seed_value, daily_d)
		var par := int(lvl["par_ticks"])
		check(int(lvl["difficulty"]) == daily_d, "daily difficulty (%s)" % dt)
		check(par >= int(params["par_min_ticks"]) and par <= int(params["par_max_ticks"]), "daily par in window (%s)" % dt)
		check(bool(Validator.validate(lvl)["ok"]), "daily carpentry level valid (%s)" % dt)
	var locked_seed := Daily.for_date("carpentry", "2026-12-28")
	check(locked_seed == LOCKED_SEED_2026_12_28, "carpentry locked seed 2026-12-28 unchanged")
	print("  carpentry seed 2026-12-28 = %d" % locked_seed)
