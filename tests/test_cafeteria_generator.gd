extends SceneTree
## Headless tests for Cafeteria Tycoon rules, policy, generator and validator.
## Run: godot --headless --path . -s tests/test_cafeteria_generator.gd

const Gen := preload("res://games/cafeteria/cafeteria_generator.gd")
const Rules := preload("res://games/cafeteria/cafeteria_rules.gd")
const Policy := preload("res://games/cafeteria/cafeteria_policy.gd")
const Validator := preload("res://games/cafeteria/cafeteria_validator.gd")
const Registry := preload("res://core/game_registry.gd")
const Daily := preload("res://core/daily_seed.gd")

const SEEDS_PER_DIFFICULTY := 60
const LOCKED_SEED_2026_12_28 := 2132891572

var _failures := 0
var _checks := 0


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_config()
	test_machine_costs()
	test_actions()
	test_laying()
	test_picker_and_cashier()
	test_cafe_upgrade()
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
		"version": 1, "game": "cafeteria", "seed": 7, "difficulty": 4, "tick_ms": 100,
		"starting_money": 30, "starting_machines": 1, "starting_grounds": 10,
		"coffee_value": 10, "grounds_bag_size": 10, "grounds_bag_cost": 8, "grounds_restock_at": 2,
		"tray_capacity": 4, "brew_ticks": 10, "pickup_capacity": 2,
		"machine_base_cost": 25, "machine_cost_growth": 1.25,
		"max_machines": 2,
		"machine_costs": [25, 32, 40, 49],
		"picker_cost": 30, "picker_ticks": 2,
		"cashier_cost": 40, "cashier_ticks": 5,
		"cafe_upgrade_costs": [20, 30], "cafe_upgrade_machines": 1,
		"cafe_upgrade_slots": 1, "cafe_upgrade_tray": 1,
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
	print("== cafeteria config ==")
	var cfg := Gen.load_config()
	check(int(cfg["max_difficulty"]) == 6, "max_difficulty 6")
	check(int(cfg["daily_difficulty"]) == 4, "daily default level 4")
	check(int(cfg["tick_ms"]) == 100, "tick_ms 100")
	check(int(cfg["starting_machines"]) == 1, "starts with one machine")
	check(int(cfg["starting_money"]) == 30, "starts with 30 coins")
	check(int(cfg["starting_grounds"]) == 10, "starts with 10 grounds")
	check(int(cfg["coffee_value"]) == 10, "coffee value 10")
	check(int(cfg["grounds_bag_size"]) == 10, "grounds bag size 10")
	check(int(cfg["grounds_bag_cost"]) == 8, "grounds bag cost 8")
	check(int(cfg["grounds_restock_at"]) == 2, "grounds restock threshold 2")
	check(int(cfg["tray_capacity"]) == 6, "tray capacity 6")
	check(int(cfg["picker_ticks"]) == 2, "picker interval 2 ticks")
	check(int(cfg["cashier_ticks"]) == 10, "cashier interval 10 ticks")
	check(int(cfg["cafe_upgrade_machines"]) == 2, "cafe upgrade +2 machines")
	check(int(cfg["cafe_upgrade_slots"]) == 2, "cafe upgrade +2 pass slots")
	check(int(cfg["cafe_upgrade_tray"]) == 2, "cafe upgrade +2 tray sockets")
	check((cfg["difficulties"] as Array).size() == 6, "6 difficulty rows")
	for d in range(1, 7):
		var params := Gen.difficulty_params(d)
		check(int(params["level"]) == d, "params %d level" % d)
		check(int(params["goal_coins"]) % 10 == 0, "d=%d goal multiple of 10" % d)
		check(int(params["par_min_ticks"]) < int(params["par_max_ticks"]), "d=%d par window ordered" % d)
		check((params["cafe_upgrade_costs"] as Array).size() == 2, "d=%d two cafe upgrade tiers" % d)
		var upgrades: Array = params["cafe_upgrade_costs"]
		check(int(upgrades[0]) > 0 and int(upgrades[1]) > int(upgrades[0]), "d=%d cafe costs increasing" % d)
		check(int(params["max_machines"]) >= int(params["starting_machines"]) + 1, "d=%d room to buy machines" % d)
	check(int(Gen.difficulty_params(1)["goal_coins"]) == 100, "row 1 goal 100")
	check(int(Gen.difficulty_params(6)["goal_coins"]) == 6000, "row 6 goal 6000")
	check(Gen.difficulty_params(0)["level"] == 1 and Gen.difficulty_params(99)["level"] == 6, "difficulty clamps")
	check(Registry.title("cafeteria") == "CAFETERIA TYCOON", "registry title")
	check(Registry.has_game("cafeteria"), "registry has cafeteria")
	check(ResourceLoader.exists(Registry.scene_path("cafeteria")), "cafeteria scene exists")
	check(Registry.resolve_difficulty("cafeteria", "daily", 0) == 4, "registry daily default")
	check(Registry.practice_difficulty("cafeteria") == 3, "practice default one notch lower")
	check(Registry.resolve_difficulty("cafeteria", "practice", 0) == 3, "registry practice default")
	check(Registry.max_difficulty("cafeteria") == 6, "registry max difficulty")


func test_machine_costs() -> void:
	print("== cafeteria machine costs ==")
	var expected_28 := [28, 35, 44, 55, 69, 86, 107, 134, 167, 209, 261]
	for n in expected_28.size():
		check(Rules.machine_cost(28, n) == int(expected_28[n]), "machine_cost(28, %d) == %d" % [n, expected_28[n]])
	var expected_25 := [25, 32, 40, 49, 62]
	for n in expected_25.size():
		check(Rules.machine_cost(25, n) == int(expected_25[n]), "machine_cost(25, %d) == %d" % [n, expected_25[n]])
	check(Rules.machine_cost(32, 13) == 583, "machine_cost(32, 13) == 583")
	check(Rules.machine_cost(28, 0) == 28, "first machine costs base cost")
	for n in range(1, 16):
		check(Rules.machine_cost(28, n) > Rules.machine_cost(28, n - 1), "machine_cost increases at %d" % n)


func test_actions() -> void:
	print("== cafeteria actions ==")
	var level := make_level()
	var state := Rules.new_state(level)
	check(int(state["tick"]) == 0, "initial tick")
	check(int(state["money"]) == 30, "initial money")
	check(int(state["earned"]) == 0, "initial earned")
	check(int(state["machines"]) == 1, "initial machines")
	check((state["brew_timers"] as Array) == [10], "initial lay timers")
	check(int(state["grounds"]) == 10, "initial grounds")
	check((state["pass"] as Array).is_empty(), "initial pass empty")
	check(int(state["tray"]) == 0, "initial tray empty")
	check(int(state["cafe_level"]) == 0, "initial cafe level")
	check(not bool(state["picker_hired"]) and not bool(state["cashier_hired"]), "nobody hired")

	# collect + sell.
	var s1 := Rules.new_state(level)
	s1["pass"] = [0, 1]
	check(Rules.apply_action(level, s1, "collect", 0), "collect slot 0")
	check((s1["pass"] as Array) == [1], "slot 0 removed")
	check(int(s1["tray"]) == 1 and int(s1["coffees_collected"]) == 1, "tray incremented")
	check(Rules.apply_action(level, s1, "collect", 1), "collect slot 1")
	check(int(s1["tray"]) == 2 and int(s1["coffees_collected"]) == 2, "tray 2")
	check(not Rules.apply_action(level, s1, "collect", 0), "collect empty slot rejected")
	check(not Rules.apply_action(level, s1, "collect", 7), "collect out-of-range slot rejected")
	check(Rules.apply_action(level, s1, "sell"), "sell tray")
	check(int(s1["money"]) == 50, "sell adds money")
	check(int(s1["earned"]) == 20, "sell adds earned")
	check(int(s1["tray"]) == 0 and int(s1["coffees_sold"]) == 2, "tray emptied")
	check(not Rules.apply_action(level, s1, "sell"), "sell empty tray rejected")

	# tray capacity (base 4, +1 per cafe level).
	var s2 := Rules.new_state(level)
	s2["tray"] = 4
	s2["pass"] = [0]
	check(not Rules.apply_action(level, s2, "collect", 0), "collect rejected when tray full")
	s2["cafe_level"] = 1
	check(Rules.apply_action(level, s2, "collect", 0), "collect allowed after cafe upgrade")
	check(int(s2["tray"]) == 5, "tray exceeds base cap with upgraded cafe")

	# buy_grounds.
	var s3 := Rules.new_state(level)
	s3["money"] = 8
	check(Rules.apply_action(level, s3, "buy_grounds"), "buy_grounds with exact coins")
	check(int(s3["money"]) == 0 and int(s3["grounds"]) == 20 and int(s3["grounds_batches_bought"]) == 1, "buy_grounds effect")
	s3["money"] = 7
	check(not Rules.apply_action(level, s3, "buy_grounds"), "buy_grounds rejected when broke")
	s3["money"] = 100
	check(Rules.apply_action(level, s3, "buy_grounds"), "buy_grounds with spare coins")
	check(int(s3["grounds"]) == 30 and int(s3["money"]) == 92, "grounds stacks without cap")

	# buy_machine prices grow and respect the cafe cap / upgrades.
	var s4 := Rules.new_state(level)
	s4["money"] = 1000
	check(Rules.next_machine_cost(level, s4) == 32, "next machine cost at 1 owned")
	check(Rules.apply_action(level, s4, "buy_machine"), "buy second machine")
	check(int(s4["money"]) == 968 and int(s4["machines"]) == 2, "second machine cost 32")
	check((s4["brew_timers"] as Array) == [10, 10], "new machine starts with full timer")
	check(int(s4["machines_bought"]) == 1, "machines_bought stat")
	check(not Rules.apply_action(level, s4, "buy_machine"), "cafe full at base capacity")
	check(Rules.next_machine_cost(level, s4) == -1, "no next machine when cafe full")
	s4["cafe_level"] = 1
	check(Rules.next_machine_cost(level, s4) == 40, "next machine after cafe upgrade costs 40")
	check(Rules.apply_action(level, s4, "buy_machine"), "buy third machine with upgraded cafe")
	check(int(s4["money"]) == 928 and int(s4["machines"]) == 3, "third machine cost 40")
	s4["cafe_level"] = 2
	check(Rules.apply_action(level, s4, "buy_machine"), "buy fourth machine at max cafe")
	check(int(s4["money"]) == 879 and int(s4["machines"]) == 4, "fourth machine cost 49")
	check(not Rules.apply_action(level, s4, "buy_machine"), "no more machines at total cap")
	var s4b := Rules.new_state(level)
	s4b["money"] = 31
	check(not Rules.apply_action(level, s4b, "buy_machine"), "buy_machine rejected when one coin short")

	# upgrade_cafe: cost, tiers, caps.
	var s5 := Rules.new_state(level)
	s5["money"] = 50
	check(Rules.next_cafe_upgrade_cost(level, s5) == 20, "first cafe upgrade costs 20")
	check(Rules.apply_action(level, s5, "upgrade_cafe"), "first cafe upgrade")
	check(int(s5["money"]) == 30 and int(s5["cafe_level"]) == 1, "cafe level 1")
	check(Rules.pass_slots(level, s5) == 3, "cafe slots +1")
	check(Rules.tray_capacity(level, s5) == 5, "tray capacity +1")
	check(Rules.max_machines(level, s5) == 3, "max machines +1")
	check(Rules.next_cafe_upgrade_cost(level, s5) == 30, "second cafe upgrade costs 30")
	check(Rules.apply_action(level, s5, "upgrade_cafe"), "second cafe upgrade")
	check(int(s5["money"]) == 0 and int(s5["cafe_level"]) == 2, "cafe level 2")
	check(Rules.pass_slots(level, s5) == 4 and Rules.tray_capacity(level, s5) == 6 and Rules.max_machines(level, s5) == 4, "level 2 caps")
	check(not Rules.apply_action(level, s5, "upgrade_cafe"), "no cafe upgrade beyond final tier")
	check(Rules.next_cafe_upgrade_cost(level, s5) == -1, "no upgrade cost at max")
	var s5b := Rules.new_state(level)
	s5b["money"] = 19
	check(not Rules.apply_action(level, s5b, "upgrade_cafe"), "upgrade_cafe rejected when short")

	# hire_picker / hire_cashier.
	var s6 := Rules.new_state(level)
	s6["money"] = 100
	check(Rules.apply_action(level, s6, "hire_picker"), "hire picker")
	check(int(s6["money"]) == 70 and bool(s6["picker_hired"]) and int(s6["picker_timer"]) == 2, "picker hired with timer")
	check(not Rules.apply_action(level, s6, "hire_picker"), "cannot hire picker twice")
	check(Rules.apply_action(level, s6, "hire_cashier"), "hire cashier")
	check(int(s6["money"]) == 30 and bool(s6["cashier_hired"]) and int(s6["cashier_timer"]) == 5, "cashier hired with timer")
	check(not Rules.apply_action(level, s6, "hire_cashier"), "cannot hire cashier twice")
	var s6b := Rules.new_state(level)
	s6b["money"] = 29
	check(not Rules.apply_action(level, s6b, "hire_picker"), "picker rejected when short")
	s6b["money"] = 39
	check(not Rules.apply_action(level, s6b, "hire_cashier"), "cashier rejected when short")

	# Invalid actions are strict no-ops.
	var s7 := Rules.new_state(level)
	s7["money"] = 7
	s7["pass"] = [0]
	var before := JSON.stringify(s7)
	check(not Rules.apply_action(level, s7, "collect", 1), "invalid collect slot")
	check(not Rules.apply_action(level, s7, "sell"), "invalid sell")
	check(not Rules.apply_action(level, s7, "buy_grounds"), "invalid buy_grounds")
	check(not Rules.apply_action(level, s7, "buy_machine"), "invalid buy_machine")
	check(not Rules.apply_action(level, s7, "upgrade_cafe"), "invalid upgrade_cafe")
	check(not Rules.apply_action(level, s7, "hire_picker"), "invalid hire_picker")
	check(not Rules.apply_action(level, s7, "hire_cashier"), "invalid hire_cashier")
	check(not Rules.apply_action(level, s7, "dance"), "unknown action rejected")
	check(JSON.stringify(s7) == before, "invalid actions do not mutate state")

	# clone_state is deep.
	var s8 := Rules.new_state(level)
	s8["pass"] = [0]
	s8["brew_timers"] = [5]
	var cl := Rules.clone_state(s8)
	(cl["pass"] as Array).append(1)
	(cl["brew_timers"] as Array).append(6)
	cl["money"] = 0
	check((s8["pass"] as Array) == [0] and s8["money"] != 0 and (s8["brew_timers"] as Array) == [5], "clone_state is deep")


func test_laying() -> void:
	print("== cafeteria laying ==")
	var level := make_level()
	var state := Rules.new_state(level)
	for _i in 9:
		Rules.step(level, state)
	check(int(state["coffees_brewed"]) == 0 and (state["pass"] as Array).is_empty(), "no coffee before brew_ticks")
	Rules.step(level, state)
	check(int(state["tick"]) == 10, "tick 10")
	check(int(state["coffees_brewed"]) == 1, "coffee appears exactly at tick 10")
	check((state["pass"] as Array) == [0], "coffee placed in lowest free slot")
	check(int(state["grounds"]) == 9, "laying consumes one grounds")
	check((state["brew_timers"] as Array) == [10], "timer resets to brew_ticks")
	for _i in 10:
		Rules.step(level, state)
	check(int(state["tick"]) == 20 and (state["pass"] as Array) == [0, 1], "second coffee fills next slot")
	check(int(state["grounds"]) == 8, "second coffee consumes grounds")

	# Pass full: machines wait without consuming grounds; freeing a slot resumes.
	var l2 := make_level({"brew_ticks": 1, "pickup_capacity": 2})
	var s2 := Rules.new_state(l2)
	Rules.step(l2, s2)
	Rules.step(l2, s2)
	check((s2["pass"] as Array) == [0, 1] and int(s2["coffees_brewed"]) == 2, "cafe filled")
	check(int(s2["grounds"]) == 8, "two grounds consumed")
	Rules.step(l2, s2)
	check(int(s2["coffees_brewed"]) == 2 and int(s2["grounds"]) == 8, "cafe full stalls laying without grounds cost")
	check((s2["brew_timers"] as Array) == [0], "ready machine keeps timer 0")
	Rules.step(l2, s2, [["collect", 0]])
	check(int(s2["tray"]) == 1, "collected slot 0")
	check((s2["pass"] as Array) == [0, 1], "ready machine lays into the freed slot")
	check(int(s2["coffees_brewed"]) == 3 and int(s2["grounds"]) == 7, "ready machine lays immediately")
	check((s2["brew_timers"] as Array) == [1], "timer reset after waiting")

	# No grounds: machine stays ready; buy_grounds action before laying lets it lay same tick.
	var l3 := make_level({"starting_grounds": 0, "brew_ticks": 1})
	var s3 := Rules.new_state(l3)
	Rules.step(l3, s3)
	check((s3["pass"] as Array).is_empty() and int(s3["coffees_brewed"]) == 0 and (s3["brew_timers"] as Array) == [0], "no grounds means no coffee")
	Rules.step(l3, s3, [["buy_grounds", 0]])
	check(int(s3["grounds"]) == 9 and (s3["pass"] as Array) == [0], "buy_grounds action applies before laying")
	check(int(s3["money"]) == 22, "buy_grounds paid before laying")

	# Ovens brew in index order when pass slots are scarce.
	var l4 := make_level({"starting_machines": 2, "brew_ticks": 1, "pickup_capacity": 1})
	var s4 := Rules.new_state(l4)
	Rules.step(l4, s4)
	check((s4["brew_timers"] as Array) == [1, 0], "first machine lays, second waits")
	check((s4["pass"] as Array) == [0] and int(s4["coffees_brewed"]) == 1, "only one slot")
	Rules.step(l4, s4, [["collect", 0]])
	check((s4["brew_timers"] as Array) == [1, 0] and int(s4["coffees_brewed"]) == 2, "freed slot goes to first ready machine")
	check((s4["pass"] as Array) == [0] and int(s4["grounds"]) == 8, "second coffee consumed one grounds")


func test_picker_and_cashier() -> void:
	print("== cafeteria picker & cashier ==")
	var level := make_level()
	var s1 := Rules.new_state(level)
	s1["money"] = 100
	Rules.apply_action(level, s1, "hire_picker")
	check(int(s1["picker_timer"]) == 2, "picker timer starts at picker_ticks")
	for _i in 9:
		Rules.step(level, s1)
	check(int(s1["tray"]) == 0 and (s1["pass"] as Array).is_empty(), "picker idle before any coffee")
	Rules.step(level, s1)
	check(int(s1["coffees_brewed"]) == 1, "coffee laid at tick 10")
	check(int(s1["tray"]) == 1 and (s1["pass"] as Array).is_empty(), "picker collects same tick as the lay")
	check(int(s1["picker_timer"]) == 2, "picker timer reset after collecting")
	check(int(s1["coffees_collected"]) == 1, "coffees_collected stat")

	# Cafeteriaer waits while the tray is full, then collects once a slot frees.
	var l2 := make_level({"brew_ticks": 50})
	var s2 := Rules.new_state(l2)
	s2["picker_hired"] = true
	s2["picker_timer"] = 0
	s2["tray"] = 4
	s2["pass"] = [0]
	Rules.step(l2, s2)
	check(int(s2["tray"]) == 4 and (s2["pass"] as Array) == [0], "picker waits when tray full")
	check(int(s2["picker_timer"]) == 0, "picker timer stays 0 while waiting")
	Rules.step(l2, s2, [["sell", 0]])
	check(int(s2["tray"]) == 1 and (s2["pass"] as Array).is_empty(), "picker collects after manual sell")
	check(int(s2["earned"]) == 40, "manual sell earned 40")
	check(int(s2["picker_timer"]) == 2, "picker timer reset on collect")

	# Cafeteriaer restock: grounds <= threshold and coins >= bag cost, no timer.
	var l3 := make_level({"brew_ticks": 50})
	var s3 := Rules.new_state(l3)
	s3["picker_hired"] = true
	s3["picker_timer"] = 0
	s3["grounds"] = 2
	s3["money"] = 8
	Rules.step(l3, s3)
	check(int(s3["grounds"]) == 12 and int(s3["money"]) == 0, "picker buys grounds at threshold")
	check(int(s3["grounds_batches_bought"]) == 1, "restock counts a bag")
	Rules.step(l3, s3)
	check(int(s3["grounds"]) == 12 and int(s3["money"]) == 0, "no restock above threshold")
	var s3b := Rules.new_state(l3)
	s3b["picker_hired"] = true
	s3b["picker_timer"] = 0
	s3b["grounds"] = 2
	s3b["money"] = 7
	Rules.step(l3, s3b)
	check(int(s3b["grounds"]) == 2 and int(s3b["coffees_brewed"]) == 0, "no restock without coins")

	# Restock happens after laying within the same tick.
	var l4 := make_level({"starting_grounds": 2, "brew_ticks": 10})
	var s4 := Rules.new_state(l4)
	s4["brew_timers"] = [1]
	s4["money"] = 8
	s4["picker_hired"] = true
	s4["picker_timer"] = 0
	Rules.step(l4, s4)
	check(int(s4["coffees_brewed"]) == 1 and int(s4["grounds"]) == 11, "lay consumes grounds before restock")
	check(int(s4["money"]) == 0 and int(s4["grounds_batches_bought"]) == 1, "restock paid after lay")
	check(int(s4["tray"]) == 1 and (s4["pass"] as Array).is_empty(), "ready picker collects the fresh coffee the same tick")

	# Cashier auto-sells on its interval and idles when the tray is empty.
	var l5 := make_level({"brew_ticks": 50, "cashier_ticks": 5})
	var s5 := Rules.new_state(l5)
	s5["money"] = 100
	Rules.apply_action(l5, s5, "hire_cashier")
	check(int(s5["cashier_timer"]) == 5 and int(s5["money"]) == 60, "cashier hired")
	s5["tray"] = 3
	for _i in 4:
		Rules.step(l5, s5)
	check(int(s5["earned"]) == 0 and int(s5["tray"]) == 3, "cashier has not acted yet")
	Rules.step(l5, s5)
	check(int(s5["earned"]) == 30 and int(s5["tray"]) == 0, "cashier sells after cashier_ticks")
	check(int(s5["money"]) == 90 and int(s5["cashier_timer"]) == 5, "cashier proceeds and resets")
	check(int(s5["coffees_sold"]) == 3, "cashier counts coffees sold")
	var s5b := Rules.new_state(l5)
	s5b["cashier_hired"] = true
	s5b["cashier_timer"] = 0
	Rules.step(l5, s5b)
	check(int(s5b["cashier_timer"]) == 0 and int(s5b["earned"]) == 0, "cashier idles on empty tray")
	s5b["tray"] = 2
	Rules.step(l5, s5b)
	check(int(s5b["earned"]) == 20 and int(s5b["tray"]) == 0, "idle cashier sells as soon as tray has coffees")
	check(int(s5b["cashier_timer"]) == 5, "cashier timer resets after selling")


func test_cafe_upgrade() -> void:
	print("== cafeteria cafe upgrade ==")
	# Upgrading mid-tick grows the pass capacity before laying later that tick.
	var level := make_level({"starting_machines": 2, "brew_ticks": 1, "pickup_capacity": 2})
	var state := Rules.new_state(level)
	state["money"] = 100
	state["cafe_level"] = 0
	state["pass"] = [0, 1]
	state["tray"] = 0
	state["brew_timers"] = [0, 0]
	Rules.step(level, state, [["collect", 0], ["upgrade_cafe", 0]])
	check(int(state["cafe_level"]) == 1, "cafe upgraded during action phase")
	check(int(state["tray"]) == 1, "collected one coffee first")
	check((state["pass"] as Array) == [0, 1, 2], "new pass slot used by laying same tick")
	check(int(state["grounds"]) == 8, "two machines laid")
	check(int(state["money"]) == 80, "upgrade cost 20 paid")

	# Tray capacity grows with cafe level for collection too.
	var s2 := Rules.new_state(level)
	s2["pass"] = [0]
	s2["tray"] = 4
	check(not Rules.apply_action(level, s2, "collect", 0), "base tray full at 4")
	s2["cafe_level"] = 1
	check(Rules.apply_action(level, s2, "collect", 0), "upgraded tray accepts another coffee")


func test_win_and_stuck() -> void:
	print("== cafeteria win & stuck ==")
	var level := make_level({"goal_coins": 100})
	var s1 := Rules.new_state(level)
	s1["earned"] = 99
	check(not Rules.is_won(level, s1), "not won below goal")
	s1["earned"] = 100
	check(Rules.is_won(level, s1), "won at goal")
	var s1b := Rules.new_state(level)
	s1b["tray"] = 10
	Rules.step(level, s1b, [["sell", 0]])
	check(int(s1b["earned"]) == 100 and Rules.is_won(level, s1b), "sell action can win on the tick")

	# Stuck (a): machines exist, no grounds, no coin for grounds, nothing to sell.
	var s2 := Rules.new_state(level)
	s2["grounds"] = 0
	s2["money"] = 7
	check(Rules.is_stuck(level, s2), "stuck: no grounds and no coins for a bag")
	s2["money"] = 8
	check(not Rules.is_stuck(level, s2), "not stuck when a bag is affordable")
	s2["money"] = 0
	s2["grounds"] = 1
	check(not Rules.is_stuck(level, s2), "not stuck while grounds remains")
	s2["grounds"] = 0
	s2["pass"] = [0]
	check(not Rules.is_stuck(level, s2), "not stuck with an coffee on the pass")
	s2["pass"] = []
	s2["tray"] = 1
	check(not Rules.is_stuck(level, s2), "not stuck with an coffee in the tray")
	s2["tray"] = 0
	s2["earned"] = 100
	check(not Rules.is_stuck(level, s2), "won is never stuck")
	check(not Rules.is_stuck(level, s1b), "sold-to-win state not stuck")

	# Stuck (b): no machines and cannot afford the first one.
	var s3 := Rules.new_state(level)
	s3["machines"] = 0
	s3["brew_timers"] = []
	s3["money"] = 24
	s3["grounds"] = 0
	check(Rules.is_stuck(level, s3), "stuck: no machines and cannot buy one")
	s3["money"] = 25
	check(not Rules.is_stuck(level, s3), "not stuck when first machine is affordable")
	s3["money"] = 0
	s3["tray"] = 1
	check(not Rules.is_stuck(level, s3), "not stuck when tray can still be sold")

	# Stuck state is reached by simulation once grounds and money run out.
	var l4 := make_level({"starting_grounds": 0})
	var s4 := Rules.new_state(l4)
	s4["money"] = 7
	Rules.step(l4, s4)
	check(Rules.is_stuck(l4, s4), "simulation drifts into stuck")


func test_policy() -> void:
	print("== cafeteria policy ==")
	# Priority order on a crafted state.
	var level := make_level()
	var s1 := Rules.new_state(level)
	s1["money"] = 100
	s1["grounds"] = 1
	s1["tray"] = 2
	s1["pass"] = [0]
	var acts := Policy.actions_for_tick(level, s1)
	var got: Array = []
	for a in acts:
		got.append("%s:%d" % [str((a as Array)[0]), int((a as Array)[1])])
	var expected := ["sell:0", "collect:0", "buy_grounds:0", "hire_picker:0", "hire_cashier:0", "buy_machine:0"]
	check(got == expected, "policy priority order: %s" % str(got))
	check((s1["pass"] as Array) == [0] and int(s1["tray"]) == 2 and int(s1["money"]) == 100, "policy does not mutate the input state")

	# Kitchen upgrade is bought when the base cafe is full, then a new machine follows.
	var l2 := make_level({"max_machines": 2})
	var s2 := Rules.new_state(l2)
	s2["money"] = 100
	s2["grounds"] = 10
	s2["machines"] = 2
	s2["brew_timers"] = [10, 10]
	var acts2 := Policy.actions_for_tick(l2, s2)
	var got2: Array = []
	for a in acts2:
		got2.append(str((a as Array)[0]))
	check(got2 == ["hire_picker", "hire_cashier", "upgrade_cafe"], "cafe upgrade when cafe full: %s" % str(got2))

	# Upgrade not bought while the cafe still has room.
	var s3 := Rules.new_state(level)
	s3["money"] = 100
	var acts3 := Policy.actions_for_tick(level, s3)
	var has_up := false
	for a in acts3:
		if str((a as Array)[0]) == "upgrade_cafe":
			has_up = true
	check(not has_up, "no cafe upgrade while base cafe has room")

	# End-to-end: the policy solves generated levels and uses the cafe upgrade.
	for d in [2, 4, 6]:
		var lvl := Gen.generate(4242, d)
		var res := Policy.solve(lvl)
		check(bool(res["won"]), "d=%d policy wins" % d)
		check(int(res["par_ticks"]) == int(lvl["par_ticks"]), "d=%d policy par matches level" % d)
		check(solution_has_action(lvl["solution"], "upgrade_cafe"), "d=%d solution upgrades the cafe" % d)
		check(solution_has_action(lvl["solution"], "hire_picker"), "d=%d solution hires the picker" % d)
		var final_state := replay(lvl, lvl["solution"])
		check(Rules.is_won(lvl, final_state), "d=%d replay wins" % d)
		check(not Rules.is_stuck(lvl, final_state), "d=%d replay never stuck" % d)
		if d >= 4:
			check(int(final_state["cafe_level"]) == Rules.cafe_upgrade_count(lvl), "d=%d replay finishes upgraded cafe" % d)
		else:
			check(int(final_state["cafe_level"]) >= 1, "d=%d replay uses at least one cafe upgrade" % d)


func test_determinism() -> void:
	print("== cafeteria determinism ==")
	for d in range(1, 7):
		for seed_value in [0, 1, 42, 20261228, 0x7fffffff]:
			var a := Gen.generate(seed_value, d)
			var b := Gen.generate(seed_value, d)
			check(JSON.stringify(a) == JSON.stringify(b), "same seed+difficulty identical (seed=%d d=%d)" % [seed_value, d])
	check(JSON.stringify(Gen.generate(111, 3)) != JSON.stringify(Gen.generate(112, 3)), "different seeds differ")
	check(JSON.stringify(Gen.generate(5, 0)) == JSON.stringify(Gen.generate(5, 1)), "difficulty clamped low")
	check(JSON.stringify(Gen.generate(5, 99)) == JSON.stringify(Gen.generate(5, 6)), "difficulty clamped high")


func test_invariants() -> void:
	print("== cafeteria invariants ==")
	for d in range(1, 7):
		var params := Gen.difficulty_params(d)
		var lvl := Gen.generate(4242, d)
		check(str(lvl["game"]) == "cafeteria", "d=%d game id" % d)
		check(int(lvl["version"]) == 1, "d=%d version" % d)
		check(int(lvl["seed"]) == 4242, "d=%d seed echoed" % d)
		check(int(lvl["difficulty"]) == d, "d=%d difficulty" % d)
		check(int(lvl["tick_ms"]) == 100, "d=%d tick_ms" % d)
		check(int(lvl["starting_money"]) == int(params["starting_money"]), "d=%d starting_money" % d)
		check(int(lvl["starting_machines"]) == 1, "d=%d starting_machines" % d)
		check(int(lvl["starting_grounds"]) == int(params["starting_grounds"]), "d=%d starting_grounds" % d)
		check(int(lvl["coffee_value"]) == int(params["coffee_value"]), "d=%d coffee_value" % d)
		check(int(lvl["grounds_bag_size"]) == int(params["grounds_bag_size"]), "d=%d grounds_bag_size" % d)
		check(int(lvl["grounds_bag_cost"]) == int(params["grounds_bag_cost"]), "d=%d grounds_bag_cost" % d)
		check(int(lvl["grounds_restock_at"]) == int(params["grounds_restock_at"]), "d=%d grounds_restock_at" % d)
		check(int(lvl["tray_capacity"]) == int(params["tray_capacity"]), "d=%d tray_capacity" % d)
		check(int(lvl["pickup_capacity"]) == int(params["pickup_capacity"]), "d=%d pickup_capacity" % d)
		check(int(lvl["max_machines"]) == int(params["max_machines"]), "d=%d max_machines" % d)
		check(int(lvl["picker_ticks"]) == int(params["picker_ticks"]), "d=%d picker_ticks" % d)
		check(int(lvl["cashier_ticks"]) == int(params["cashier_ticks"]), "d=%d cashier_ticks" % d)
		check(int(lvl["cafe_upgrade_machines"]) == int(params["cafe_upgrade_machines"]), "d=%d upgrade_machines" % d)
		check(int(lvl["cafe_upgrade_slots"]) == int(params["cafe_upgrade_slots"]), "d=%d upgrade_slots" % d)
		check(int(lvl["cafe_upgrade_tray"]) == int(params["cafe_upgrade_tray"]), "d=%d upgrade_tray" % d)

		# Jitter stays in the documented ranges.
		var goal := int(lvl["goal_coins"])
		var base_goal := int(params["goal_coins"])
		check(goal % 10 == 0 and goal >= 50, "d=%d goal multiple of 10" % d)
		check(absf(float(goal - base_goal)) <= float(base_goal) * 0.10 + 10.0, "d=%d goal within jitter" % d)
		check(absi(int(lvl["brew_ticks"]) - int(params["brew_ticks"])) <= 2, "d=%d brew_ticks within jitter" % d)
		check(absi(int(lvl["machine_base_cost"]) - int(params["machine_base_cost"])) <= 2, "d=%d base cost within jitter" % d)
		check(int(lvl["picker_cost"]) % 5 == 0 and absi(int(lvl["picker_cost"]) - int(params["picker_cost"])) <= 5, "d=%d picker cost within jitter" % d)
		check(int(lvl["cashier_cost"]) % 5 == 0 and absi(int(lvl["cashier_cost"]) - int(params["cashier_cost"])) <= 5, "d=%d cashier cost within jitter" % d)
		check(lvl["cafe_upgrade_costs"] == params["cafe_upgrade_costs"], "d=%d cafe upgrade costs from table" % d)

		# Derived tables and par window.
		var costs: Array = lvl["machine_costs"]
		var total := int(lvl["max_machines"]) + (params["cafe_upgrade_costs"] as Array).size() * int(lvl["cafe_upgrade_machines"])
		check(costs.size() == total, "d=%d machine_costs length" % d)
		for n in costs.size():
			check(int(costs[n]) == Rules.machine_cost(int(lvl["machine_base_cost"]), n), "d=%d machine_costs[%d] formula" % [d, n])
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
	print("== cafeteria validator negatives ==")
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
	bad["machine_cost_growth"] = 1.5
	check(not bool(Validator.validate(bad)["ok"]), "growth != 1.25 rejected")

	var bad_costs: Array = (deep_copy(good["machine_costs"]) as Array)
	bad_costs[1] = int(bad_costs[1]) + 1
	bad = deep_copy(good)
	bad["machine_costs"] = bad_costs
	check(not bool(Validator.validate(bad)["ok"]), "machine_costs off formula rejected")

	bad = deep_copy(good)
	(bad["machine_costs"] as Array).append(999)
	check(not bool(Validator.validate(bad)["ok"]), "machine_costs wrong length rejected")

	bad = deep_copy(good)
	bad["cafe_upgrade_costs"] = [190, 100]
	check(not bool(Validator.validate(bad)["ok"]), "cafe upgrade costs not increasing rejected")

	bad = deep_copy(good)
	bad["max_machines"] = 50
	bad["machine_costs"] = []
	check(not bool(Validator.validate(bad)["ok"]), "oversized cafe rejected")

	bad = deep_copy(good)
	bad["cafe_upgrade_slots"] = -1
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

	# A valid-looking solution that deadlocks the cafeteria (buy a machine, no grounds left).
	var stuck_level: Dictionary = deep_copy(good)
	stuck_level["starting_money"] = 32
	stuck_level["starting_grounds"] = 0
	stuck_level["starting_machines"] = 1
	stuck_level["machine_base_cost"] = 25
	stuck_level["max_machines"] = 2
	stuck_level["machine_costs"] = [25, 32]
	stuck_level["cafe_upgrade_costs"] = []
	stuck_level["cafe_upgrade_machines"] = 0
	stuck_level["cafe_upgrade_slots"] = 0
	stuck_level["cafe_upgrade_tray"] = 0
	stuck_level["brew_ticks"] = 10
	stuck_level["goal_coins"] = 100
	stuck_level["par_ticks"] = 20
	stuck_level["solution"] = [[0, "buy_machine", 0]]
	var stuck_res := Validator.validate(stuck_level)
	check(not bool(stuck_res["ok"]), "solution that deadlocks the cafeteria rejected")
	var stuck_msg := str(stuck_res["errors"])
	check(stuck_msg.find("stuck") >= 0, "deadlock error mentions stuck: %s" % stuck_msg)


func test_sweep() -> void:
	print("== cafeteria sweep: %d seeds x 6 difficulties ==" % SEEDS_PER_DIFFICULTY)
	for d in range(1, 7):
		var t0 := Time.get_ticks_msec()
		var bad := 0
		var unupgraded := 0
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
			if d >= 2 and not solution_has_action(lvl["solution"], "upgrade_cafe"):
				unupgraded += 1
		check(bad == 0, "cafeteria d=%d all seeds valid (bad=%d)" % [d, bad])
		if d >= 2:
			check(unupgraded == 0, "cafeteria d=%d sweep exercises cafe upgrade (%d missing)" % [d, unupgraded])
		print("  d=%d  par=%d..%d ticks (%.1fs..%.1fs)  total=%d ms  invalid=%d" % [
			d, min_par, max_par, min_par * 0.1, max_par * 0.1, Time.get_ticks_msec() - t0, bad])


func test_daily() -> void:
	var daily_d := int(Gen.load_config()["daily_difficulty"])
	var params := Gen.difficulty_params(daily_d)
	print("== cafeteria daily (50 dates, difficulty %d) ==" % daily_d)
	for i in 50:
		var dt := "2026-%02d-%02d" % [1 + i / 28, 1 + i % 28]
		var seed_value := Daily.for_date("cafeteria", dt)
		var lvl := Gen.generate(seed_value, daily_d)
		var par := int(lvl["par_ticks"])
		check(int(lvl["difficulty"]) == daily_d, "daily difficulty (%s)" % dt)
		check(par >= int(params["par_min_ticks"]) and par <= int(params["par_max_ticks"]), "daily par in window (%s)" % dt)
		check(bool(Validator.validate(lvl)["ok"]), "daily cafeteria level valid (%s)" % dt)
	var locked_seed := Daily.for_date("cafeteria", "2026-12-28")
	check(locked_seed == LOCKED_SEED_2026_12_28, "cafeteria locked seed 2026-12-28 unchanged")
	print("  cafeteria seed 2026-12-28 = %d" % locked_seed)
