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
	test_benches()
	test_saw_holding()
	test_river()
	test_chain()
	test_upgrade()
	test_machines()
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
		"chair_value": 12, "table_value": 30,
		"pond_capacity": 10, "river_ticks": 2, "river_window_ticks": 16,
		"log_capacity": 10,
		"plank_capacity": 4, "chair_capacity": 3, "table_capacity": 3,
		"queue_capacity": 4, "carry_capacity": 4, "plank_carry": 4,
		"saw_ticks": 5, "chair_ticks": 3, "table_ticks": 5, "max_saws": 2,
		"saw_base_cost": 25, "saw_cost_growth": 1.25, "saw_costs": [25, 32, 40, 49],
		"conveyor_cost": 30, "conveyor_ticks": 2, "feeder_ticks": 2,
		"craftbot_ticks": 2, "loader_cost": 40, "dam_cost": 40,
		"loader_ticks": 5, "server_ticks": 5,
		"yard_upgrade_costs": [20, 30], "yard_upgrade_saws": 1,
		"yard_upgrade_planks": 1, "yard_upgrade_chairs": 1,
		"yard_upgrade_tables": 1, "yard_upgrade_carry": 1,
		"yard_upgrade_plank_carry": 1,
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
	check(int(cfg["river_window_ticks"]) == 16, "logs stay catchable for 16 ticks")
	check(int(cfg["chair_value"]) == 12, "chair value 12")
	check(int(cfg["table_value"]) == 30, "table value 30")
	check(int(cfg["pond_capacity"]) == 10, "pond capacity 10")
	check(int(cfg["river_ticks"]) == 2, "river flows every 2 ticks")
	check(int(cfg["log_capacity"]) == 10, "intake capacity 10")
	check(int(cfg["plank_capacity"]) == 6, "stack capacity 6")
	check(int(cfg["chair_capacity"]) == 4, "shop chair capacity 4")
	check(int(cfg["table_capacity"]) == 4, "dock table capacity 4")
	check(int(cfg["queue_capacity"]) == 4, "queue capacity 4")
	check(int(cfg["carry_capacity"]) == 4, "log carry capacity 4")
	check(int(cfg["plank_carry"]) == 4, "plank carry capacity 4")
	check(int(cfg["conveyor_ticks"]) == 2, "conveyor interval 2 ticks")
	check(int(cfg["feeder_ticks"]) == 2, "feeder interval 2 ticks")
	check(int(cfg["craftbot_ticks"]) == 2, "craftbot interval 2 ticks")
	check(int(cfg["loader_ticks"]) == 10, "loader interval 10 ticks")
	check(int(cfg["server_ticks"]) == 8, "server interval 8 ticks")
	check(absf(float(cfg["saw_cost_growth"]) - 1.25) < 0.0001, "saw cost growth 1.25")
	check(int(cfg["yard_upgrade_saws"]) == 1, "yard upgrade +1 saw cap")
	check(int(cfg["yard_upgrade_planks"]) == 2, "yard upgrade +2 stack")
	check(int(cfg["yard_upgrade_chairs"]) == 1, "yard upgrade +1 chair capacity")
	check(int(cfg["yard_upgrade_tables"]) == 2, "yard upgrade +2 table capacity")
	check(int(cfg["yard_upgrade_carry"]) == 1, "yard upgrade +1 log carry")
	check(int(cfg["yard_upgrade_plank_carry"]) == 1, "yard upgrade +1 plank carry")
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
		check(int(params["saw_ticks"]) > 0 and int(params["chair_ticks"]) > 0 and int(params["table_ticks"]) > 0, "d=%d crafting ticks positive" % d)
	check(int(Gen.difficulty_params(1)["goal_coins"]) == 150, "row 1 goal 150")
	check(int(Gen.difficulty_params(6)["goal_coins"]) == 9000, "row 6 goal 9000")
	check(int(Gen.difficulty_params(1)["chair_ticks"]) == 10 and int(Gen.difficulty_params(1)["table_ticks"]) == 20, "row 1 bench ticks")
	check(int(Gen.difficulty_params(1)["dam_cost"]) == 90 and int(Gen.difficulty_params(6)["dam_cost"]) == 500, "row dam costs")
	check(int(Gen.difficulty_params(6)["chair_ticks"]) == 5 and int(Gen.difficulty_params(6)["table_ticks"]) == 10, "row 6 bench ticks")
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
	for n in range(1, 16):
		check(Rules.saw_cost(28, n) > Rules.saw_cost(28, n - 1), "saw_cost increases at %d" % n)
	var level := make_level()
	check(Rules.conveyor_cost(level) == 30, "conveyor cost from level")
	check(Rules.feeder_cost(level) == 35, "feeder cost round5(1.2 * conveyor)")
	check(Rules.craftbot_cost(level) == 40, "craftbot cost round5(1.4 * conveyor)")
	check(Rules.loader_cost(level) == 40, "loader cost from level")
	check(Rules.server_cost(level) == 50, "server cost round5(1.2 * loader)")
	check(Rules.dam_cost(level) == 40, "dam cost from level")
	var state := Rules.new_state(level)
	check(Rules.next_saw_cost(level, state) == 32, "next saw cost uses owned-saw index")
	check(Rules.next_yard_upgrade_cost(level, state) == 20, "next yard cost first tier")


func test_actions() -> void:
	print("== lumber actions ==")
	var level := make_level()
	var st := Rules.new_state(level)
	check(int(st["money"]) == 30 and int(st["earned"]) == 0, "new state money/earned")
	check(int(st["pond"]) == 0 and st["river_logs"] == [] and not bool(st["dam_bought"]), "new state river/dam")
	check(int(st["logs"]) == 6 and int(st["planks"]) == 0 and int(st["chairs"]) == 0 and int(st["tables"]) == 0, "new state stocks")
	check(int(st["saws"]) == 1 and st["saw_timers"] == [0], "new state saws")
	check(int(st["chair_timer"]) == 0 and int(st["table_timer"]) == 0, "benches idle at start")
	check(not bool(st["conveyor_bought"]) and not bool(st["feeder_bought"]) and not bool(st["craftbot_bought"]) and not bool(st["loader_bought"]) and not bool(st["server_bought"]), "no machines bought")

	# Gather: catch a floating river log -> intake.
	st["river_logs"] = [10]
	check(Rules.apply_action(level, st, "gather"), "gather catches one river log")
	check(st["river_logs"] == [] and int(st["logs"]) == 7 and int(st["logs_gathered"]) == 1, "gather stock and stat")
	check(not Rules.apply_action(level, st, "gather"), "gather rejected when no river log is passing")
	st["river_logs"] = [10]
	st["logs"] = int(level["log_capacity"])
	check(not Rules.apply_action(level, st, "gather"), "gather rejected when intake full")
	# Dam: buys a pond that retains logs without expiry.
	st["money"] = 100
	check(Rules.apply_action(level, st, "buy_dam"), "buy dam succeeds")
	check(bool(st["dam_bought"]) and int(st["money"]) == 100 - int(level["dam_cost"]), "dam sets flag and charges cost")
	st["logs"] = 0
	st["pond"] = 2
	check(Rules.apply_action(level, st, "gather"), "gather takes a log from dam pond")
	check(int(st["pond"]) == 1 and int(st["logs"]) == 1, "dam pond stock moves to intake")
	st["pond"] = 0
	check(not Rules.apply_action(level, st, "gather"), "gather rejected when dam pond empty")
	check(not Rules.apply_action(level, st, "buy_dam"), "dam rejected when already built")
	var poor_dam := Rules.new_state(level)
	poor_dam["money"] = 0
	check(not Rules.apply_action(level, poor_dam, "buy_dam"), "dam rejected when unaffordable")

	# Cut: intake -> saw timer.
	st = Rules.new_state(level)
	check(Rules.apply_action(level, st, "cut"), "cut starts a saw")
	check(int(st["logs"]) == 5 and st["saw_timers"] == [5], "cut consumes log and sets timer")
	check(not Rules.apply_action(level, st, "cut"), "cut rejected when no free saw")
	st["logs"] = 0
	st["saw_timers"] = [0]
	check(not Rules.apply_action(level, st, "cut"), "cut rejected without intake log")

	# Craft chair/table from the plank stack.
	st = Rules.new_state(level)
	st["planks"] = 3
	check(Rules.apply_action(level, st, "craft_chair"), "craft chair consumes one plank")
	check(int(st["planks"]) == 2 and int(st["chair_timer"]) == 3, "chair timer starts")
	check(not Rules.apply_action(level, st, "craft_chair"), "chair bench rejects while busy")
	check(Rules.apply_action(level, st, "craft_table"), "craft table consumes two planks")
	check(int(st["planks"]) == 0 and int(st["table_timer"]) == 5, "table timer starts")
	check(not Rules.apply_action(level, st, "craft_table"), "table bench rejects while busy")
	st["planks"] = 1
	check(not Rules.apply_action(level, st, "craft_table"), "table rejected with one plank")
	st["planks"] = 0
	st["chair_timer"] = 0
	check(not Rules.apply_action(level, st, "craft_chair"), "chair rejected without planks")

	# Serve channels.
	st = Rules.new_state(level)
	st["chairs"] = 3
	check(Rules.apply_action(level, st, "serve_shop"), "serve_shop sells chairs")
	check(int(st["chairs"]) == 0 and int(st["money"]) == 66 and int(st["earned"]) == 36 and int(st["chairs_sold"]) == 3, "shop pays chair_value")
	check(not Rules.apply_action(level, st, "serve_shop"), "serve_shop rejected when empty")
	st = Rules.new_state(level)
	st["tables"] = 2
	check(Rules.apply_action(level, st, "serve_dock"), "serve_dock sells tables")
	check(int(st["tables"]) == 0 and int(st["money"]) == 90 and int(st["earned"]) == 60 and int(st["tables_sold"]) == 2, "dock pays table_value")
	check(not Rules.apply_action(level, st, "serve_dock"), "serve_dock rejected when empty")

	# Buy saw.
	st = Rules.new_state(level)
	st["money"] = 100
	check(Rules.apply_action(level, st, "buy_saw"), "buy first extra saw")
	check(int(st["saws"]) == 2 and int(st["money"]) == 68 and int(st["saws_bought"]) == 1, "buy saw cost and count")
	check((st["saw_timers"] as Array).size() == 2, "saw timer slot appended")
	check(not Rules.apply_action(level, st, "buy_saw"), "buy saw rejected at cap")
	var poor_saw := Rules.new_state(level)
	poor_saw["money"] = 10
	check(not Rules.apply_action(level, poor_saw, "buy_saw"), "buy saw rejected when unaffordable")

	# Buy machines.
	for item in [["buy_conveyor", "conveyor_bought", 30], ["buy_feeder", "feeder_bought", 35], ["buy_craftbot", "craftbot_bought", 40], ["buy_loader", "loader_bought", 40], ["buy_server", "server_bought", 50]]:
		st = Rules.new_state(level)
		st["money"] = 100
		var act := str(item[0])
		var flag := str(item[1])
		var cost := int(item[2])
		check(Rules.apply_action(level, st, act), "%s succeeds" % act)
		check(bool(st[flag]) and int(st["money"]) == 100 - cost, "%s sets flag and charges cost" % act)
		check(not Rules.apply_action(level, st, act), "%s rejected twice" % act)
		st = Rules.new_state(level)
		st["money"] = cost - 1
		check(not Rules.apply_action(level, st, act), "%s rejected when unaffordable" % act)
	check(int(Rules.new_state(level)["machines_bought"]) == 0, "machines_bought starts at 0")


func test_benches() -> void:
	print("== lumber chair and table benches ==")
	var level := make_level({"chair_capacity": 1, "table_capacity": 1})
	var st := Rules.new_state(level)
	st["planks"] = 4
	check(Rules.apply_action(level, st, "craft_chair"), "start chair")
	Rules.step(level, st)
	check(int(st["chair_timer"]) == 2, "chair timer counts down")
	Rules.step(level, st)
	Rules.step(level, st)
	check(int(st["chairs"]) == 1 and int(st["chairs_made"]) == 1 and int(st["chair_timer"]) == 0, "chair finished into shop stock")
	# Shop full: a finished chair holds until space appears.
	check(Rules.apply_action(level, st, "craft_chair"), "start second chair")
	for _i in 3:
		Rules.step(level, st)
	check(int(st["chair_timer"]) == -1 and int(st["chairs"]) == 1, "finished chair holds when shop is full")
	check(int(st["chairs_made"]) == 1, "held chair not counted until placed")
	st["chairs"] = 0
	Rules.step(level, st)
	check(int(st["chair_timer"]) == 0 and int(st["chairs"]) == 1 and int(st["chairs_made"]) == 2, "held chair releases when shop has room")
	# Table bench equivalent.
	check(Rules.apply_action(level, st, "craft_table"), "start table")
	for _i in 5:
		Rules.step(level, st)
	check(int(st["tables"]) == 1 and int(st["tables_made"]) == 1, "table finished into dock stock")


func test_saw_holding() -> void:
	print("== lumber saw timing and holding ==")
	var level := make_level({"saw_ticks": 3, "plank_capacity": 1})
	var st := Rules.new_state(level)
	st["planks"] = 1
	st["logs"] = 2
	check(Rules.apply_action(level, st, "cut"), "cut starts while stack full")
	Rules.step(level, st)
	check(st["saw_timers"] == [2], "saw timer counts down")
	Rules.step(level, st)
	check(st["saw_timers"] == [1], "saw timer keeps counting")
	Rules.step(level, st)
	check(st["saw_timers"] == [-1], "finished saw holds when stack full")
	check(int(st["planks"]) == 1 and int(st["planks_cut"]) == 0, "no plank lost when stack full")
	st["planks"] = 0
	Rules.step(level, st)
	check(st["saw_timers"] == [0], "held saw releases into stack")
	check(int(st["planks"]) == 1 and int(st["planks_cut"]) == 1, "held plank counted on deposit")


func test_river() -> void:
	print("== lumber river stream, expiry and dam ==")
	var level := make_level({"river_ticks": 2, "river_window_ticks": 3, "pond_capacity": 4})
	var st := Rules.new_state(level)
	Rules.step(level, st)
	check(st["river_logs"] == [3], "first river log arrives immediately and is catchable")
	check(int(st["river_timer"]) == 2, "river spawn timer reloads")
	Rules.step(level, st)
	check(st["river_logs"] == [2], "river log ages while floating")
	Rules.step(level, st)
	check(st["river_logs"] == [1, 3], "second log arrives while first still floats")
	Rules.step(level, st)
	check(st["river_logs"] == [2], "first missed river log flows past and expires")
	var slow_level := make_level({"river_ticks": 100, "river_window_ticks": 3})
	var slow := Rules.new_state(slow_level)
	for _i in 3:
		Rules.step(slow_level, slow)
	check(slow["river_logs"] == [1], "slow river log ages to its last tick")
	Rules.step(slow_level, slow)
	check((slow["river_logs"] as Array).is_empty(), "uncaught river log expires after its window")
	# Dam retains logs in the pond instead of expiring.
	var st2 := Rules.new_state(level)
	st2["money"] = 100
	check(Rules.apply_action(level, st2, "buy_dam"), "buy dam")
	for _i in 20:
		Rules.step(level, st2)
	check(int(st2["pond"]) == 4, "dam pond fills up to capacity and keeps logs")
	check(int(st2["pond"]) <= int(level["pond_capacity"]), "dam pond never exceeds capacity")
	check((st2["river_logs"] as Array).is_empty(), "dam removes the flowing river log stream")


func test_chain() -> void:
	print("== lumber full chain ==")
	var level := make_level({"saw_ticks": 2, "chair_ticks": 2, "table_ticks": 2})
	var st := Rules.new_state(level)
	st["river_logs"] = [5]
	st["logs"] = 0
	check(Rules.apply_action(level, st, "gather"), "gather")
	check(Rules.apply_action(level, st, "cut"), "cut")
	for _i in 2:
		Rules.step(level, st)
	check(int(st["planks"]) == 1, "saw deposited one plank")
	check(Rules.apply_action(level, st, "craft_chair"), "craft chair")
	for _i in 2:
		Rules.step(level, st)
	check(int(st["chairs"]) == 1, "chair reaches shop stock")
	check(Rules.apply_action(level, st, "serve_shop"), "serve shop")
	check(int(st["earned"]) == 12, "chair sold for 12 coins")
	# Now a table consumes two planks and sells at the dock for 30.
	st["planks"] = 2
	st["chair_timer"] = 0
	check(Rules.apply_action(level, st, "craft_table"), "craft table")
	for _i in 2:
		Rules.step(level, st)
	check(int(st["tables"]) == 1, "table reaches dock stock")
	check(Rules.apply_action(level, st, "serve_dock"), "serve dock")
	check(int(st["earned"]) == 42, "table sold for 30 coins")


func test_upgrade() -> void:
	print("== lumber yard upgrade ==")
	var level := make_level({"yard_upgrade_costs": [20, 30], "max_saws": 2})
	var st := Rules.new_state(level)
	st["money"] = 500
	check(Rules.apply_action(level, st, "buy_saw"), "buy second saw")
	check(Rules.next_saw_cost(level, st) == -1, "saw cap reached before upgrade")
	check(Rules.apply_action(level, st, "upgrade_yard"), "yard tier 1")
	check(int(st["yard_level"]) == 1, "yard level 1")
	check(Rules.max_saws(level, st) == 3, "yard tier unlocks one more saw")
	check(Rules.plank_capacity(level, st) == int(level["plank_capacity"]) + 1, "stack capacity bonus")
	check(Rules.chair_capacity(level, st) == int(level["chair_capacity"]) + 1, "chair capacity bonus")
	check(Rules.table_capacity(level, st) == int(level["table_capacity"]) + 1, "table capacity bonus")
	check(Rules.carry_capacity(level, st) == int(level["carry_capacity"]) + 1, "log carry bonus")
	check(Rules.plank_carry_capacity(level, st) == int(level["plank_carry"]) + 1, "plank carry bonus")
	check(Rules.next_saw_cost(level, st) == 40, "next saw cost follows costs table")
	check(Rules.apply_action(level, st, "upgrade_yard"), "yard tier 2")
	check(Rules.next_yard_upgrade_cost(level, st) == -1, "yard maxed")
	check(not Rules.apply_action(level, st, "upgrade_yard"), "no upgrade past max")
	var poor := Rules.new_state(level)
	poor["money"] = 5
	check(not Rules.apply_action(level, poor, "upgrade_yard"), "upgrade rejected when unaffordable")


func test_machines() -> void:
	print("== lumber machine automations ==")
	var level := make_level({"saw_ticks": 2, "chair_ticks": 2, "table_ticks": 2, "conveyor_ticks": 2, "feeder_ticks": 2, "craftbot_ticks": 2, "loader_ticks": 2, "server_ticks": 2})
	var st := Rules.new_state(level)
	st["money"] = 1000
	st["river_logs"] = [16, 16, 16, 16, 16]
	st["logs"] = 0
	for act in ["buy_conveyor", "buy_feeder", "buy_craftbot", "buy_loader", "buy_server"]:
		check(Rules.apply_action(level, st, act), "%s" % act)
	check(int(st["machines_bought"]) == 5, "machines_bought counts all five")
	for _i in 240:
		Rules.step(level, st)
	check(int(st["logs_gathered"]) > 0, "conveyor moves pond logs")
	check(int(st["planks_cut"]) > 0, "feeder starts saws that produce planks")
	check(int(st["chairs_made"]) > 0, "craftbot loads the chair bench")
	check(int(st["tables_made"]) > 0, "craftbot loads the table bench")
	check(int(st["chairs_sold"]) > 0, "server sells shop chairs")
	check(int(st["tables_sold"]) > 0, "loader sells dock tables")
	check(int(st["earned"]) >= 42, "machines earn coins on both channels")
	# Conveyor timer respects its interval.
	var level2 := make_level({"conveyor_ticks": 5})
	var st2 := Rules.new_state(level2)
	st2["money"] = 100
	st2["river_logs"] = [16, 16, 16]
	st2["logs"] = 0
	check(Rules.apply_action(level2, st2, "buy_conveyor"), "buy conveyor")
	for _i in 5:
		Rules.step(level2, st2)
	check(int(st2["logs"]) == 1 and int(st2["logs_gathered"]) == 1, "conveyor gathers once per interval")


func test_win_and_stuck() -> void:
	print("== lumber win and stuck ==")
	var level := make_level({"goal_coins": 100})
	var st := Rules.new_state(level)
	check(not Rules.is_won(level, st), "not won at start")
	check(not Rules.is_stuck(level, st), "one saw means never stuck")
	st["saws"] = 0
	st["saw_timers"] = []
	st["money"] = 0
	check(Rules.is_stuck(level, st), "no saws and broke is stuck")
	st["money"] = 25
	check(not Rules.is_stuck(level, st), "can still afford first saw")
	st["money"] = 0
	st["planks"] = 1
	check(not Rules.is_stuck(level, st), "planks can still be crafted and sold")
	st["planks"] = 0
	st["chairs"] = 1
	check(not Rules.is_stuck(level, st), "shop stock can still be sold")
	st["chairs"] = 0
	st["tables"] = 1
	check(not Rules.is_stuck(level, st), "dock stock can still be sold")
	st["tables"] = 0
	st["chair_timer"] = 2
	check(not Rules.is_stuck(level, st), "running bench is not stuck")
	st["chair_timer"] = 0
	st["earned"] = 100
	check(Rules.is_won(level, st) and not Rules.is_stuck(level, st), "won state is not stuck")


func test_policy() -> void:
	print("== lumber policy ==")
	var level := make_level({"goal_coins": 100, "saw_ticks": 4, "chair_ticks": 2, "table_ticks": 3})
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
	st["river_logs"] = [5]
	acts = Policy.actions_for_tick(level, st)
	has_gather = false
	for a in acts:
		if str((a as Array)[0]) == "gather":
			has_gather = true
	check(has_gather, "policy catches river logs")
	var solved := Policy.solve(level)
	check(bool(solved["won"]), "policy wins the sample level")
	check(int(solved["par_ticks"]) > 0, "policy par ticks positive")
	var replay := make_level({"goal_coins": 100, "saw_ticks": 4, "chair_ticks": 2, "table_ticks": 3, "par_ticks": int(solved["par_ticks"]), "solution": solved["solution"]})
	check(bool(Validator.validate(replay)["ok"]), "validator accepts policy solution")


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
	sol.append([999999, "serve_shop", 0])
	bad["solution"] = sol
	check(not bool(Validator.validate(bad)["ok"]), "solution action past par rejected")
	bad = good.duplicate(true)
	bad["solution"] = [[0, "dance", 0]]
	check(not bool(Validator.validate(bad)["ok"]), "unknown action rejected")
	bad = good.duplicate(true)
	bad["solution"] = [[0, "serve_shop", 0]]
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
