extends SceneTree
## Headless tests for Lumber Tycoon rules, policy, generator and validator.
## Run: godot --headless --path . -s tests/test_lumber_generator.gd

const Gen := preload("res://games/lumber/lumber_generator.gd")
const Rules := preload("res://games/lumber/lumber_rules.gd")
const Policy := preload("res://games/lumber/lumber_policy.gd")
const Validator := preload("res://games/lumber/lumber_validator.gd")
const Registry := preload("res://core/game_registry.gd")
const Daily := preload("res://core/daily_seed.gd")

const SEEDS_PER_DIFFICULTY := 60
const LOCKED_SEED_2026_12_28 := 1994730455

var _failures := 0
var _checks := 0


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_config()
	test_costs()
	test_actions()
	test_chain()
	test_saw_holding()
	test_river()
	test_upgrade()
	test_helpers()
	test_win_and_stuck()
	test_policy()
	test_determinism()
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
		"version": 1, "game": "lumber", "seed": 7, "difficulty": 4, "tick_ms": 100,
		"starting_money": 30, "starting_saws": 1, "starting_logs": 6,
		"starting_pond_logs": 6, "plank_value": 10, "pond_capacity": 10,
		"river_ticks": 2, "log_capacity": 10, "plank_capacity": 4,
		"dock_capacity": 3, "queue_capacity": 4, "carry_capacity": 4,
		"plank_carry": 2, "saw_ticks": 5, "max_saws": 2, "saw_base_cost": 25,
		"saw_cost_growth": 1.25, "saw_costs": [25, 32, 40, 49],
		"gatherer_cost": 30, "gatherer_ticks": 2, "sawyer_ticks": 2,
		"forklift_ticks": 2, "dispatcher_cost": 40, "dispatcher_ticks": 5,
		"yard_upgrade_costs": [20, 30], "yard_upgrade_saws": 1,
		"yard_upgrade_planks": 1, "yard_upgrade_dock": 1,
		"yard_upgrade_carry": 1,
		"goal_coins": 100, "par_ticks": 100, "solution": [],
	}
	for k in over:
		lvl[k] = over[k]
	return lvl


func test_config() -> void:
	print("== lumber config ==")
	var cfg := Gen.load_config()
	check(int(cfg["max_difficulty"]) == 6, "max_difficulty 6")
	check(int(cfg["daily_difficulty"]) == 4, "daily default level 4")
	check(int(cfg["tick_ms"]) == 100, "tick_ms 100")
	check(int(cfg["starting_money"]) == 30, "starts with 30 coins")
	check(int(cfg["starting_saws"]) == 1, "starts with one saw")
	check(int(cfg["starting_logs"]) == 6, "starts with six intake logs")
	check(int(cfg["starting_pond_logs"]) == 6, "starts with six pond logs")
	check(int(cfg["plank_value"]) == 10, "plank value 10")
	check(int(cfg["pond_capacity"]) == 10, "pond capacity 10")
	check(int(cfg["river_ticks"]) == 2, "river flows every 2 ticks")
	check(int(cfg["log_capacity"]) == 10, "intake capacity 10")
	check(int(cfg["plank_capacity"]) == 6, "stack capacity 6")
	check(int(cfg["dock_capacity"]) == 4, "dock capacity 4")
	check(int(cfg["queue_capacity"]) == 4, "queue capacity 4")
	check(int(cfg["carry_capacity"]) == 4, "log carry capacity 4")
	check(int(cfg["plank_carry"]) == 2, "plank carry capacity 2")
	check(int(cfg["gatherer_ticks"]) == 2, "gatherer interval 2 ticks")
	check(int(cfg["sawyer_ticks"]) == 2, "sawyer interval 2 ticks")
	check(int(cfg["forklift_ticks"]) == 2, "forklift interval 2 ticks")
	check(int(cfg["dispatcher_ticks"]) == 10, "dispatcher interval 10 ticks")
	check(absf(float(cfg["saw_cost_growth"]) - 1.25) < 0.0001, "saw cost growth 1.25")
	check(int(cfg["yard_upgrade_saws"]) == 1, "yard upgrade +1 saw cap")
	check(int(cfg["yard_upgrade_planks"]) == 2, "yard upgrade +2 stack")
	check(int(cfg["yard_upgrade_dock"]) == 2, "yard upgrade +2 dock")
	check(int(cfg["yard_upgrade_carry"]) == 1, "yard upgrade +1 carry")
	check((cfg["difficulties"] as Array).size() == 6, "6 difficulty rows")
	for d in range(1, 7):
		var params := Gen.difficulty_params(d)
		check(int(params["level"]) == d, "params %d level" % d)
		check(int(params["goal_coins"]) % 10 == 0, "d=%d goal multiple of 10" % d)
		check(int(params["par_min_ticks"]) < int(params["par_max_ticks"]), "d=%d par window ordered" % d)
		check((params["yard_upgrade_costs"] as Array).size() == 2, "d=%d two yard upgrade tiers" % d)
		var upgrades: Array = params["yard_upgrade_costs"]
		check(int(upgrades[0]) > 0 and int(upgrades[1]) > int(upgrades[0]), "d=%d yard costs increasing" % d)
		check(int(params["max_saws"]) >= int(params["starting_saws"]) + 1, "d=%d room to buy saws" % d)
		check(int(params["saw_ticks"]) > 0, "d=%d saw_ticks positive" % d)
	check(int(Gen.difficulty_params(1)["goal_coins"]) == 100, "row 1 goal 100")
	check(int(Gen.difficulty_params(6)["goal_coins"]) == 6000, "row 6 goal 6000")
	check(int(Gen.difficulty_params(1)["saw_ticks"]) == 45, "row 1 saw_ticks 45")
	check(int(Gen.difficulty_params(6)["saw_ticks"]) == 28, "row 6 saw_ticks 28")
	check(Gen.difficulty_params(0)["level"] == 1 and Gen.difficulty_params(99)["level"] == 6, "difficulty clamps")
	check(Registry.title("lumber") == "LUMBER TYCOON", "registry title")
	check(Registry.has_game("lumber"), "registry has lumber")
	check(ResourceLoader.exists(Registry.scene_path("lumber")), "lumber scene exists")
	check(Registry.resolve_difficulty("lumber", "daily", 0) == 4, "registry daily default")
	check(Registry.practice_difficulty("lumber") == 3, "practice default one notch lower")
	check(Registry.resolve_difficulty("lumber", "practice", 0) == 3, "registry practice default")
	check(Registry.max_difficulty("lumber") == 6, "registry max difficulty")


func test_costs() -> void:
	print("== lumber costs ==")
	var expected_28 := [28, 35, 44, 55, 69, 86, 107, 134, 167, 209, 261]
	for n in expected_28.size():
		check(Rules.saw_cost(28, n) == int(expected_28[n]), "saw_cost(28, %d) == %d" % [n, expected_28[n]])
	var expected_25 := [25, 32, 40, 49, 62]
	for n in expected_25.size():
		check(Rules.saw_cost(25, n) == int(expected_25[n]), "saw_cost(25, %d) == %d" % [n, expected_25[n]])
	check(Rules.saw_cost(28, 0) == 28, "first saw costs base cost")
	for n in range(1, 16):
		check(Rules.saw_cost(28, n) > Rules.saw_cost(28, n - 1), "saw_cost increases at %d" % n)
	var level := make_level()
	check(Rules.gatherer_cost(level) == 30, "gatherer cost from level")
	check(Rules.sawyer_cost(level) == 35, "sawyer cost round5(1.2 * gatherer)")
	check(Rules.forklift_cost(level) == 40, "forklift cost round5(1.4 * gatherer)")
	check(Rules.dispatcher_cost(level) == 40, "dispatcher cost from level")
	var state := Rules.new_state(level)
	check(Rules.next_saw_cost(level, state) == 32, "next saw cost uses the owned-saw index")
	check(Rules.next_yard_upgrade_cost(level, state) == 20, "next yard cost first tier")


func test_actions() -> void:
	print("== lumber actions ==")
	var level := make_level()
	var st := Rules.new_state(level)
	check(int(st["money"]) == 30 and int(st["earned"]) == 0, "new state money/earned")
	check(int(st["pond"]) == 6 and int(st["logs"]) == 6 and int(st["planks"]) == 0 and int(st["dock"]) == 0, "new state stocks")
	check(int(st["saws"]) == 1 and st["saw_timers"] == [0], "new state saws")
	check(not bool(st["gatherer_hired"]) and not bool(st["sawyer_hired"]) and not bool(st["forklift_hired"]) and not bool(st["dispatcher_hired"]), "no helpers hired")

	# Gather: pond -> intake.
	check(Rules.apply_action(level, st, "gather"), "gather moves one log")
	check(int(st["pond"]) == 5 and int(st["logs"]) == 7 and int(st["logs_gathered"]) == 1, "gather stock and stat")
	st["pond"] = 0
	check(not Rules.apply_action(level, st, "gather"), "gather rejected when pond empty")
	st["pond"] = 2
	st["logs"] = int(level["log_capacity"])
	check(not Rules.apply_action(level, st, "gather"), "gather rejected when intake full")

	# Cut: intake -> saw timer.
	st = Rules.new_state(level)
	check(Rules.apply_action(level, st, "cut"), "cut starts a saw")
	check(int(st["logs"]) == 5 and st["saw_timers"] == [5], "cut consumes log and sets timer")
	check(not Rules.apply_action(level, st, "cut"), "cut rejected when no free saw")
	st["logs"] = 0
	st["saw_timers"] = [0]
	check(not Rules.apply_action(level, st, "cut"), "cut rejected without intake log")

	# Haul: stack -> dock.
	st = Rules.new_state(level)
	st["planks"] = 2
	check(Rules.apply_action(level, st, "haul"), "haul moves one plank")
	check(int(st["planks"]) == 1 and int(st["dock"]) == 1 and int(st["planks_hauled"]) == 1, "haul stock and stat")
	st["dock"] = int(level["dock_capacity"])
	check(not Rules.apply_action(level, st, "haul"), "haul rejected when dock full")
	st["planks"] = 0
	st["dock"] = 0
	check(not Rules.apply_action(level, st, "haul"), "haul rejected without stack planks")

	# Serve: dock -> coins.
	st = Rules.new_state(level)
	st["dock"] = 3
	check(Rules.apply_action(level, st, "serve"), "serve sells dock stock")
	check(int(st["dock"]) == 0 and int(st["money"]) == 60 and int(st["earned"]) == 30, "serve pays plank_value per plank")
	check(int(st["planks_sold"]) == 3, "serve counts sold planks")
	check(not Rules.apply_action(level, st, "serve"), "serve rejected when dock empty")

	# Buy saw (the second saw costs saw_costs[1] = 32).
	st = Rules.new_state(level)
	st["money"] = 100
	check(Rules.apply_action(level, st, "buy_saw"), "buy first extra saw")
	check(int(st["saws"]) == 2 and int(st["money"]) == 68 and int(st["saws_bought"]) == 1, "buy saw cost and count")
	check((st["saw_timers"] as Array).size() == 2, "saw timer slot appended")
	check(Rules.next_saw_cost(level, st) == -1, "next saw is -1 at base cap")
	st["money"] = 100
	check(not Rules.apply_action(level, st, "buy_saw"), "buy saw rejected at cap")
	var poor_saw := Rules.new_state(level)
	poor_saw["money"] = 10
	check(not Rules.apply_action(level, poor_saw, "buy_saw"), "buy saw rejected when unaffordable")

	# Hire helpers.
	for pair in [["hire_gatherer", "gatherer_hired"], ["hire_sawyer", "sawyer_hired"], ["hire_forklift", "forklift_hired"], ["hire_dispatcher", "dispatcher_hired"]]:
		st = Rules.new_state(level)
		st["money"] = 100
		var act := str(pair[0])
		var flag := str(pair[1])
		check(Rules.apply_action(level, st, act), "%s succeeds" % act)
		check(bool(st[flag]), "%s sets flag" % act)
		check(not Rules.apply_action(level, st, act), "%s rejected twice" % act)
		st = Rules.new_state(level)
		st["money"] = 0
		check(not Rules.apply_action(level, st, act), "%s rejected when unaffordable" % act)


func test_saw_holding() -> void:
	print("== lumber saw timing and holding ==")
	var level := make_level({"saw_ticks": 3, "plank_capacity": 1})
	var st := Rules.new_state(level)
	st["planks"] = 1
	st["logs"] = 2
	st["plank_stack"] = 0
	check(Rules.apply_action(level, st, "cut"), "cut starts while stack full")
	Rules.step(level, st)
	check(st["saw_timers"] == [2], "saw timer counts down")
	Rules.step(level, st)
	check(st["saw_timers"] == [1], "saw timer keeps counting")
	Rules.step(level, st)
	check(st["saw_timers"] == [-1], "finished saw holds when stack full")
	check(int(st["planks"]) == 1 and int(st["planks_cut"]) == 0, "no plank lost when stack full")
	# Free one stack slot and step: the held plank lands.
	check(Rules.apply_action(level, st, "haul"), "haul frees stack slot")
	Rules.step(level, st)
	check(st["saw_timers"] == [0], "held saw releases into stack")
	check(int(st["planks"]) == 1 and int(st["planks_cut"]) == 1, "held plank counted on deposit")
	check(int(st["dock"]) == 1, "hauled plank sits at dock")


func test_river() -> void:
	print("== lumber river inflow ==")
	var level := make_level({"river_ticks": 2, "pond_capacity": 4})
	var st := Rules.new_state(level)
	st["pond"] = 0
	st["river_timer"] = 2
	Rules.step(level, st)
	check(int(st["pond"]) == 0, "river waits its interval")
	Rules.step(level, st)
	check(int(st["pond"]) == 1, "river adds one log on interval")
	check(int(st["river_timer"]) == 2, "river timer reloads")
	for _i in 20:
		Rules.step(level, st)
	check(int(st["pond"]) == 4, "river stops at pond capacity")
	check(int(st["pond"]) <= int(level["pond_capacity"]), "pond never exceeds capacity")


func test_chain() -> void:
	print("== lumber full chain ==")
	var level := make_level({"saw_ticks": 3})
	var st := Rules.new_state(level)
	st["pond"] = 1
	st["logs"] = 0
	check(Rules.apply_action(level, st, "gather"), "gather")
	check(Rules.apply_action(level, st, "cut"), "cut")
	for _i in 3:
		Rules.step(level, st)
	check(int(st["planks"]) == 1, "saw deposited one plank")
	check(Rules.apply_action(level, st, "haul"), "haul")
	check(Rules.apply_action(level, st, "serve"), "serve")
	check(int(st["earned"]) == 10, "plank sold for 10 coins")


func test_upgrade() -> void:
	print("== lumber yard upgrade ==")
	var level := make_level({"yard_upgrade_costs": [20, 30], "max_saws": 2})
	var st := Rules.new_state(level)
	# Buy enough saws to hit base cap first.
	st["money"] = 500
	check(Rules.apply_action(level, st, "buy_saw"), "buy second saw")
	check(Rules.next_saw_cost(level, st) == -1, "saw cap reached before upgrade")
	check(Rules.apply_action(level, st, "upgrade_yard"), "yard tier 1")
	check(int(st["yard_level"]) == 1, "yard level 1")
	check(Rules.max_saws(level, st) == 3, "yard tier unlocks one more saw")
	check(Rules.plank_capacity(level, st) == int(level["plank_capacity"]) + 1, "stack capacity bonus")
	check(Rules.dock_capacity(level, st) == int(level["dock_capacity"]) + 1, "dock capacity bonus")
	check(Rules.carry_capacity(level, st) == int(level["carry_capacity"]) + 1, "log carry bonus")
	check(Rules.plank_carry_capacity(level, st) == int(level["plank_carry"]) + 1, "plank carry bonus")
	check(Rules.next_saw_cost(level, st) == 40, "next saw cost follows costs table")
	check(Rules.apply_action(level, st, "upgrade_yard"), "yard tier 2")
	check(Rules.next_yard_upgrade_cost(level, st) == -1, "yard maxed")
	check(not Rules.apply_action(level, st, "upgrade_yard"), "no upgrade past max")
	var poor := Rules.new_state(level)
	poor["money"] = 5
	check(not Rules.apply_action(level, poor, "upgrade_yard"), "upgrade rejected when unaffordable")


func test_helpers() -> void:
	print("== lumber helpers ==")
	var level := make_level({"saw_ticks": 2, "gatherer_ticks": 2, "sawyer_ticks": 2, "forklift_ticks": 2, "dispatcher_ticks": 2})
	var st := Rules.new_state(level)
	st["money"] = 1000
	st["pond"] = 10
	st["logs"] = 0
	for act in ["hire_gatherer", "hire_sawyer", "hire_forklift", "hire_dispatcher"]:
		check(Rules.apply_action(level, st, act), "%s" % act)
	for _i in 120:
		Rules.step(level, st)
	check(int(st["logs_gathered"]) > 0, "gatherer moves pond logs")
	check(int(st["planks_cut"]) > 0, "sawyer starts saws that produce planks")
	check(int(st["planks_hauled"]) > 0, "forklift moves planks to dock")
	check(int(st["planks_sold"]) > 0, "dispatcher sells dock stock")
	check(int(st["earned"]) >= 10, "helpers earn coins")
	# Explicit helper timing: dispatcher only sells on its interval.
	var level2 := make_level({"dispatcher_ticks": 5})
	var st2 := Rules.new_state(level2)
	st2["money"] = 100
	check(Rules.apply_action(level2, st2, "hire_dispatcher"), "hire dispatcher")
	st2["dock"] = 2
	Rules.step(level2, st2)
	check(int(st2["dock"]) == 2, "dispatcher waits for interval")
	for _i in 5:
		Rules.step(level2, st2)
	check(int(st2["dock"]) == 0 and int(st2["earned"]) == 20, "dispatcher sells after interval")


func test_win_and_stuck() -> void:
	print("== lumber win and stuck ==")
	var level := make_level({"goal_coins": 100})
	var st := Rules.new_state(level)
	check(not Rules.is_won(level, st), "not won at start")
	check(not Rules.is_stuck(level, st), "one saw means never stuck")
	st["saws"] = 0
	st["saw_timers"] = []
	st["money"] = 0
	st["planks"] = 0
	st["dock"] = 0
	check(Rules.is_stuck(level, st), "no saws and broke is stuck")
	st["money"] = 25
	check(not Rules.is_stuck(level, st), "can still afford first saw")
	st["money"] = 0
	st["planks"] = 1
	check(not Rules.is_stuck(level, st), "planks left can be sold")
	st["planks"] = 0
	st["dock"] = 1
	check(not Rules.is_stuck(level, st), "dock stock left can be sold")
	st["dock"] = 0
	st["earned"] = 100
	check(Rules.is_won(level, st) and not Rules.is_stuck(level, st), "won state is not stuck")


func test_policy() -> void:
	print("== lumber policy ==")
	var level := make_level({"goal_coins": 100, "saw_ticks": 4})
	var st := Rules.new_state(level)
	var acts := Policy.actions_for_tick(level, st)
	check(not acts.is_empty(), "policy emits actions")
	var has_cut := false
	var has_gather := false
	for a in acts:
		if str((a as Array)[0]) == "cut":
			has_cut = true
		if str((a as Array)[0]) == "gather":
			has_gather = true
	check(has_cut, "policy starts saws with intake logs")
	check(has_gather, "policy gathers pond logs")
	var solved := Policy.solve(level)
	check(bool(solved["won"]), "policy wins the sample level")
	check(int(solved["par_ticks"]) > 0, "policy par ticks positive")
	check(bool(Validator.validate(make_level({"goal_coins": 100, "saw_ticks": 4, "par_ticks": int(solved["par_ticks"]), "solution": solved["solution"]}))["ok"]), "validator accepts policy solution")


func test_determinism() -> void:
	print("== lumber determinism ==")
	for d in range(1, 7):
		var a := Gen.generate(12345 + d, d)
		var b := Gen.generate(12345 + d, d)
		check(not a.is_empty() and not b.is_empty(), "d=%d generates" % d)
		check(JSON.stringify(a) == JSON.stringify(b), "d=%d deterministic" % d)
		check(str(a["game"]) == "lumber", "d=%d game id" % d)
		check(int(a["goal_coins"]) % 10 == 0, "d=%d goal multiple of 10" % d)
		check(int(a["saw_costs"][0]) == Rules.saw_cost(int(a["saw_base_cost"]), 0), "d=%d first saw cost" % d)
		check(int(a["par_ticks"]) >= int(Gen.difficulty_params(d)["par_min_ticks"]), "d=%d par >= min" % d)
		check(int(a["par_ticks"]) <= int(Gen.difficulty_params(d)["par_max_ticks"]), "d=%d par <= max" % d)
		check(bool(Validator.validate(a)["ok"]), "d=%d validator accepts generated level" % d)
		check(not (a["solution"] as Array).is_empty(), "d=%d has solution" % d)


func test_rejects_bad_levels() -> void:
	print("== lumber validator rejections ==")
	var good := Gen.generate(4242, 2)
	check(bool(Validator.validate(good)["ok"]), "good level validates")
	var bad := good.duplicate(true)
	bad.erase("saw_costs")
	check(not bool(Validator.validate(bad)["ok"]), "missing key rejected")
	bad = good.duplicate(true)
	bad["game"] = "farm"
	check(not bool(Validator.validate(bad)["ok"]), "wrong game id rejected")
	bad = good.duplicate(true)
	bad["tick_ms"] = 50
	check(not bool(Validator.validate(bad)["ok"]), "wrong tick rejected")
	bad = good.duplicate(true)
	bad["saw_cost_growth"] = 1.5
	check(not bool(Validator.validate(bad)["ok"]), "wrong growth rejected")
	bad = good.duplicate(true)
	bad["goal_coins"] = 105
	check(not bool(Validator.validate(bad)["ok"]), "non-multiple-of-10 goal rejected")
	bad = good.duplicate(true)
	bad["saw_costs"] = (good["saw_costs"] as Array).duplicate()
	bad["saw_costs"][0] = 999
	check(not bool(Validator.validate(bad)["ok"]), "wrong saw cost table rejected")
	bad = good.duplicate(true)
	bad["solution"] = []
	check(not bool(Validator.validate(bad)["ok"]), "empty solution rejected")
	bad = good.duplicate(true)
	var sol: Array = (good["solution"] as Array).duplicate(true)
	sol.append([999999, "serve", 0])
	bad["solution"] = sol
	check(not bool(Validator.validate(bad)["ok"]), "solution action past par rejected")
	bad = good.duplicate(true)
	bad["solution"] = [[0, "dance", 0]]
	check(not bool(Validator.validate(bad)["ok"]), "unknown action rejected")
	bad = good.duplicate(true)
	bad["solution"] = [[0, "serve", 0]]
	check(not bool(Validator.validate(bad)["ok"]), "invalid action / no win rejected")


func test_sweep() -> void:
	print("== lumber 360-seed sweep ==")
	var failures := 0
	for d in range(1, 7):
		for s in SEEDS_PER_DIFFICULTY:
			var seed_value := 1000 + s * 37 + d
			var lvl := Gen.generate(seed_value, d)
			if lvl.is_empty() or not bool(Validator.validate(lvl)["ok"]):
				failures += 1
	check(failures == 0, "360 generated levels validate (failures: %d)" % failures)


func test_daily() -> void:
	print("== lumber daily ==")
	check(Daily.for_date("lumber", "2026-12-28") == LOCKED_SEED_2026_12_28, "lumber locked seed 2026-12-28")
	var start_unix := int(Time.get_unix_time_from_datetime_string("2027-01-01T00:00:00"))
	var failures := 0
	for i in 50:
		var date_string: String = Time.get_date_string_from_unix_time(start_unix + i * 86400)
		var seed_value := Daily.for_date("lumber", date_string)
		var lvl := Gen.generate(seed_value, 4)
		if lvl.is_empty() or not bool(Validator.validate(lvl)["ok"]):
			failures += 1
	check(failures == 0, "50 daily dates generate and validate (failures: %d)" % failures)
