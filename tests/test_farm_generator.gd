extends SceneTree
## Headless tests for Farm Tycoon rules, policy, generator and validator.
## Run: godot --headless --path . -s tests/test_farm_generator.gd

const Gen := preload("res://games/farm/farm_generator.gd")
const Rules := preload("res://games/farm/farm_rules.gd")
const Policy := preload("res://games/farm/farm_policy.gd")
const Validator := preload("res://games/farm/farm_validator.gd")
const Registry := preload("res://core/game_registry.gd")
const Daily := preload("res://core/daily_seed.gd")

const SEEDS_PER_DIFFICULTY := 60
const LOCKED_SEED_2026_12_28 := 1903674646

var _failures := 0
var _checks := 0


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_config()
	test_chicken_costs()
	test_actions()
	test_laying()
	test_farmer_and_seller()
	test_coop_upgrade()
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
		"version": 1, "game": "farm", "seed": 7, "difficulty": 4, "tick_ms": 100,
		"starting_money": 30, "starting_chickens": 1, "starting_feed": 10,
		"egg_value": 10, "feed_bag_size": 10, "feed_bag_cost": 8, "feed_restock_at": 2,
		"tray_capacity": 4, "lay_ticks": 10, "coop_capacity": 2,
		"chicken_base_cost": 25, "chicken_cost_growth": 1.25,
		"max_chickens": 2,
		"chicken_costs": [25, 32, 40, 49],
		"farmer_cost": 30, "farmer_ticks": 2,
		"seller_cost": 40, "seller_ticks": 5,
		"coop_upgrade_costs": [20, 30], "coop_upgrade_chickens": 1,
		"coop_upgrade_slots": 1, "coop_upgrade_tray": 1,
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
	print("== farm config ==")
	var cfg := Gen.load_config()
	check(int(cfg["max_difficulty"]) == 6, "max_difficulty 6")
	check(int(cfg["daily_difficulty"]) == 4, "daily default level 4")
	check(int(cfg["tick_ms"]) == 100, "tick_ms 100")
	check(int(cfg["starting_chickens"]) == 1, "starts with one chicken")
	check(int(cfg["starting_money"]) == 30, "starts with 30 coins")
	check(int(cfg["starting_feed"]) == 10, "starts with 10 feed")
	check(int(cfg["egg_value"]) == 10, "egg value 10")
	check(int(cfg["feed_bag_size"]) == 10, "feed bag size 10")
	check(int(cfg["feed_bag_cost"]) == 8, "feed bag cost 8")
	check(int(cfg["feed_restock_at"]) == 2, "feed restock threshold 2")
	check(int(cfg["tray_capacity"]) == 6, "tray capacity 6")
	check(int(cfg["farmer_ticks"]) == 2, "farmer interval 2 ticks")
	check(int(cfg["seller_ticks"]) == 10, "seller interval 10 ticks")
	check(int(cfg["coop_upgrade_chickens"]) == 2, "coop upgrade +2 chickens")
	check(int(cfg["coop_upgrade_slots"]) == 2, "coop upgrade +2 ground slots")
	check(int(cfg["coop_upgrade_tray"]) == 2, "coop upgrade +2 tray sockets")
	check((cfg["difficulties"] as Array).size() == 6, "6 difficulty rows")
	for d in range(1, 7):
		var params := Gen.difficulty_params(d)
		check(int(params["level"]) == d, "params %d level" % d)
		check(int(params["goal_coins"]) % 10 == 0, "d=%d goal multiple of 10" % d)
		check(int(params["par_min_ticks"]) < int(params["par_max_ticks"]), "d=%d par window ordered" % d)
		check((params["coop_upgrade_costs"] as Array).size() == 2, "d=%d two coop upgrade tiers" % d)
		var upgrades: Array = params["coop_upgrade_costs"]
		check(int(upgrades[0]) > 0 and int(upgrades[1]) > int(upgrades[0]), "d=%d coop costs increasing" % d)
		check(int(params["max_chickens"]) >= int(params["starting_chickens"]) + 1, "d=%d room to buy chickens" % d)
	check(int(Gen.difficulty_params(1)["goal_coins"]) == 100, "row 1 goal 100")
	check(int(Gen.difficulty_params(6)["goal_coins"]) == 6000, "row 6 goal 6000")
	check(Gen.difficulty_params(0)["level"] == 1 and Gen.difficulty_params(99)["level"] == 6, "difficulty clamps")
	check(Registry.title("farm") == "FARM TYCOON", "registry title")
	check(Registry.has_game("farm"), "registry has farm")
	check(ResourceLoader.exists(Registry.scene_path("farm")), "farm scene exists")
	check(Registry.resolve_difficulty("farm", "daily", 0) == 4, "registry daily default")
	check(Registry.practice_difficulty("farm") == 3, "practice default one notch lower")
	check(Registry.resolve_difficulty("farm", "practice", 0) == 3, "registry practice default")
	check(Registry.max_difficulty("farm") == 6, "registry max difficulty")


func test_chicken_costs() -> void:
	print("== farm chicken costs ==")
	var expected_28 := [28, 35, 44, 55, 69, 86, 107, 134, 167, 209, 261]
	for n in expected_28.size():
		check(Rules.chicken_cost(28, n) == int(expected_28[n]), "chicken_cost(28, %d) == %d" % [n, expected_28[n]])
	var expected_25 := [25, 32, 40, 49, 62]
	for n in expected_25.size():
		check(Rules.chicken_cost(25, n) == int(expected_25[n]), "chicken_cost(25, %d) == %d" % [n, expected_25[n]])
	check(Rules.chicken_cost(32, 13) == 583, "chicken_cost(32, 13) == 583")
	check(Rules.chicken_cost(28, 0) == 28, "first chicken costs base cost")
	for n in range(1, 16):
		check(Rules.chicken_cost(28, n) > Rules.chicken_cost(28, n - 1), "chicken_cost increases at %d" % n)


func test_actions() -> void:
	print("== farm actions ==")
	var level := make_level()
	var state := Rules.new_state(level)
	check(int(state["tick"]) == 0, "initial tick")
	check(int(state["money"]) == 30, "initial money")
	check(int(state["earned"]) == 0, "initial earned")
	check(int(state["chickens"]) == 1, "initial chickens")
	check((state["lay_timers"] as Array) == [10], "initial lay timers")
	check(int(state["feed"]) == 10, "initial feed")
	check((state["ground"] as Array).is_empty(), "initial ground empty")
	check(int(state["tray"]) == 0, "initial tray empty")
	check(int(state["coop_level"]) == 0, "initial coop level")
	check(not bool(state["farmer_hired"]) and not bool(state["seller_hired"]), "nobody hired")

	# collect + sell.
	var s1 := Rules.new_state(level)
	s1["ground"] = [0, 1]
	check(Rules.apply_action(level, s1, "collect", 0), "collect slot 0")
	check((s1["ground"] as Array) == [1], "slot 0 removed")
	check(int(s1["tray"]) == 1 and int(s1["eggs_collected"]) == 1, "tray incremented")
	check(Rules.apply_action(level, s1, "collect", 1), "collect slot 1")
	check(int(s1["tray"]) == 2 and int(s1["eggs_collected"]) == 2, "tray 2")
	check(not Rules.apply_action(level, s1, "collect", 0), "collect empty slot rejected")
	check(not Rules.apply_action(level, s1, "collect", 7), "collect out-of-range slot rejected")
	check(Rules.apply_action(level, s1, "sell"), "sell tray")
	check(int(s1["money"]) == 50, "sell adds money")
	check(int(s1["earned"]) == 20, "sell adds earned")
	check(int(s1["tray"]) == 0 and int(s1["eggs_sold"]) == 2, "tray emptied")
	check(not Rules.apply_action(level, s1, "sell"), "sell empty tray rejected")

	# tray capacity (base 4, +1 per coop level).
	var s2 := Rules.new_state(level)
	s2["tray"] = 4
	s2["ground"] = [0]
	check(not Rules.apply_action(level, s2, "collect", 0), "collect rejected when tray full")
	s2["coop_level"] = 1
	check(Rules.apply_action(level, s2, "collect", 0), "collect allowed after coop upgrade")
	check(int(s2["tray"]) == 5, "tray exceeds base cap with upgraded coop")

	# buy_feed.
	var s3 := Rules.new_state(level)
	s3["money"] = 8
	check(Rules.apply_action(level, s3, "buy_feed"), "buy_feed with exact coins")
	check(int(s3["money"]) == 0 and int(s3["feed"]) == 20 and int(s3["feed_bags_bought"]) == 1, "buy_feed effect")
	s3["money"] = 7
	check(not Rules.apply_action(level, s3, "buy_feed"), "buy_feed rejected when broke")
	s3["money"] = 100
	check(Rules.apply_action(level, s3, "buy_feed"), "buy_feed with spare coins")
	check(int(s3["feed"]) == 30 and int(s3["money"]) == 92, "feed stacks without cap")

	# buy_chicken prices grow and respect the coop cap / upgrades.
	var s4 := Rules.new_state(level)
	s4["money"] = 1000
	check(Rules.next_chicken_cost(level, s4) == 32, "next chicken cost at 1 owned")
	check(Rules.apply_action(level, s4, "buy_chicken"), "buy second chicken")
	check(int(s4["money"]) == 968 and int(s4["chickens"]) == 2, "second chicken cost 32")
	check((s4["lay_timers"] as Array) == [10, 10], "new chicken starts with full timer")
	check(int(s4["chickens_bought"]) == 1, "chickens_bought stat")
	check(not Rules.apply_action(level, s4, "buy_chicken"), "coop full at base capacity")
	check(Rules.next_chicken_cost(level, s4) == -1, "no next chicken when coop full")
	s4["coop_level"] = 1
	check(Rules.next_chicken_cost(level, s4) == 40, "next chicken after coop upgrade costs 40")
	check(Rules.apply_action(level, s4, "buy_chicken"), "buy third chicken with upgraded coop")
	check(int(s4["money"]) == 928 and int(s4["chickens"]) == 3, "third chicken cost 40")
	s4["coop_level"] = 2
	check(Rules.apply_action(level, s4, "buy_chicken"), "buy fourth chicken at max coop")
	check(int(s4["money"]) == 879 and int(s4["chickens"]) == 4, "fourth chicken cost 49")
	check(not Rules.apply_action(level, s4, "buy_chicken"), "no more chickens at total cap")
	var s4b := Rules.new_state(level)
	s4b["money"] = 31
	check(not Rules.apply_action(level, s4b, "buy_chicken"), "buy_chicken rejected when one coin short")

	# upgrade_coop: cost, tiers, caps.
	var s5 := Rules.new_state(level)
	s5["money"] = 50
	check(Rules.next_coop_upgrade_cost(level, s5) == 20, "first coop upgrade costs 20")
	check(Rules.apply_action(level, s5, "upgrade_coop"), "first coop upgrade")
	check(int(s5["money"]) == 30 and int(s5["coop_level"]) == 1, "coop level 1")
	check(Rules.coop_slots(level, s5) == 3, "coop slots +1")
	check(Rules.tray_capacity(level, s5) == 5, "tray capacity +1")
	check(Rules.max_chickens(level, s5) == 3, "max chickens +1")
	check(Rules.next_coop_upgrade_cost(level, s5) == 30, "second coop upgrade costs 30")
	check(Rules.apply_action(level, s5, "upgrade_coop"), "second coop upgrade")
	check(int(s5["money"]) == 0 and int(s5["coop_level"]) == 2, "coop level 2")
	check(Rules.coop_slots(level, s5) == 4 and Rules.tray_capacity(level, s5) == 6 and Rules.max_chickens(level, s5) == 4, "level 2 caps")
	check(not Rules.apply_action(level, s5, "upgrade_coop"), "no coop upgrade beyond final tier")
	check(Rules.next_coop_upgrade_cost(level, s5) == -1, "no upgrade cost at max")
	var s5b := Rules.new_state(level)
	s5b["money"] = 19
	check(not Rules.apply_action(level, s5b, "upgrade_coop"), "upgrade_coop rejected when short")

	# hire_farmer / hire_seller.
	var s6 := Rules.new_state(level)
	s6["money"] = 100
	check(Rules.apply_action(level, s6, "hire_farmer"), "hire farmer")
	check(int(s6["money"]) == 70 and bool(s6["farmer_hired"]) and int(s6["farmer_timer"]) == 2, "farmer hired with timer")
	check(not Rules.apply_action(level, s6, "hire_farmer"), "cannot hire farmer twice")
	check(Rules.apply_action(level, s6, "hire_seller"), "hire seller")
	check(int(s6["money"]) == 30 and bool(s6["seller_hired"]) and int(s6["seller_timer"]) == 5, "seller hired with timer")
	check(not Rules.apply_action(level, s6, "hire_seller"), "cannot hire seller twice")
	var s6b := Rules.new_state(level)
	s6b["money"] = 29
	check(not Rules.apply_action(level, s6b, "hire_farmer"), "farmer rejected when short")
	s6b["money"] = 39
	check(not Rules.apply_action(level, s6b, "hire_seller"), "seller rejected when short")

	# Invalid actions are strict no-ops.
	var s7 := Rules.new_state(level)
	s7["money"] = 7
	s7["ground"] = [0]
	var before := JSON.stringify(s7)
	check(not Rules.apply_action(level, s7, "collect", 1), "invalid collect slot")
	check(not Rules.apply_action(level, s7, "sell"), "invalid sell")
	check(not Rules.apply_action(level, s7, "buy_feed"), "invalid buy_feed")
	check(not Rules.apply_action(level, s7, "buy_chicken"), "invalid buy_chicken")
	check(not Rules.apply_action(level, s7, "upgrade_coop"), "invalid upgrade_coop")
	check(not Rules.apply_action(level, s7, "hire_farmer"), "invalid hire_farmer")
	check(not Rules.apply_action(level, s7, "hire_seller"), "invalid hire_seller")
	check(not Rules.apply_action(level, s7, "dance"), "unknown action rejected")
	check(JSON.stringify(s7) == before, "invalid actions do not mutate state")

	# clone_state is deep.
	var s8 := Rules.new_state(level)
	s8["ground"] = [0]
	s8["lay_timers"] = [5]
	var cl := Rules.clone_state(s8)
	(cl["ground"] as Array).append(1)
	(cl["lay_timers"] as Array).append(6)
	cl["money"] = 0
	check((s8["ground"] as Array) == [0] and s8["money"] != 0 and (s8["lay_timers"] as Array) == [5], "clone_state is deep")


func test_laying() -> void:
	print("== farm laying ==")
	var level := make_level()
	var state := Rules.new_state(level)
	for _i in 9:
		Rules.step(level, state)
	check(int(state["eggs_laid"]) == 0 and (state["ground"] as Array).is_empty(), "no egg before lay_ticks")
	Rules.step(level, state)
	check(int(state["tick"]) == 10, "tick 10")
	check(int(state["eggs_laid"]) == 1, "egg appears exactly at tick 10")
	check((state["ground"] as Array) == [0], "egg placed in lowest free slot")
	check(int(state["feed"]) == 9, "laying consumes one feed")
	check((state["lay_timers"] as Array) == [10], "timer resets to lay_ticks")
	for _i in 10:
		Rules.step(level, state)
	check(int(state["tick"]) == 20 and (state["ground"] as Array) == [0, 1], "second egg fills next slot")
	check(int(state["feed"]) == 8, "second egg consumes feed")

	# Coop full: chickens wait without consuming feed; freeing a slot resumes.
	var l2 := make_level({"lay_ticks": 1, "coop_capacity": 2})
	var s2 := Rules.new_state(l2)
	Rules.step(l2, s2)
	Rules.step(l2, s2)
	check((s2["ground"] as Array) == [0, 1] and int(s2["eggs_laid"]) == 2, "coop filled")
	check(int(s2["feed"]) == 8, "two feed consumed")
	Rules.step(l2, s2)
	check(int(s2["eggs_laid"]) == 2 and int(s2["feed"]) == 8, "coop full stalls laying without feed cost")
	check((s2["lay_timers"] as Array) == [0], "ready chicken keeps timer 0")
	Rules.step(l2, s2, [["collect", 0]])
	check(int(s2["tray"]) == 1, "collected slot 0")
	check((s2["ground"] as Array) == [0, 1], "ready chicken lays into the freed slot")
	check(int(s2["eggs_laid"]) == 3 and int(s2["feed"]) == 7, "ready chicken lays immediately")
	check((s2["lay_timers"] as Array) == [1], "timer reset after waiting")

	# No feed: chicken stays ready; buy_feed action before laying lets it lay same tick.
	var l3 := make_level({"starting_feed": 0, "lay_ticks": 1})
	var s3 := Rules.new_state(l3)
	Rules.step(l3, s3)
	check((s3["ground"] as Array).is_empty() and int(s3["eggs_laid"]) == 0 and (s3["lay_timers"] as Array) == [0], "no feed means no egg")
	Rules.step(l3, s3, [["buy_feed", 0]])
	check(int(s3["feed"]) == 9 and (s3["ground"] as Array) == [0], "buy_feed action applies before laying")
	check(int(s3["money"]) == 22, "buy_feed paid before laying")

	# Chickens lay in index order when slots are scarce.
	var l4 := make_level({"starting_chickens": 2, "lay_ticks": 1, "coop_capacity": 1})
	var s4 := Rules.new_state(l4)
	Rules.step(l4, s4)
	check((s4["lay_timers"] as Array) == [1, 0], "first chicken lays, second waits")
	check((s4["ground"] as Array) == [0] and int(s4["eggs_laid"]) == 1, "only one slot")
	Rules.step(l4, s4, [["collect", 0]])
	check((s4["lay_timers"] as Array) == [1, 0] and int(s4["eggs_laid"]) == 2, "freed slot goes to first ready chicken")
	check((s4["ground"] as Array) == [0] and int(s4["feed"]) == 8, "second egg consumed one feed")


func test_farmer_and_seller() -> void:
	print("== farm farmer & seller ==")
	var level := make_level()
	var s1 := Rules.new_state(level)
	s1["money"] = 100
	Rules.apply_action(level, s1, "hire_farmer")
	check(int(s1["farmer_timer"]) == 2, "farmer timer starts at farmer_ticks")
	for _i in 9:
		Rules.step(level, s1)
	check(int(s1["tray"]) == 0 and (s1["ground"] as Array).is_empty(), "farmer idle before any egg")
	Rules.step(level, s1)
	check(int(s1["eggs_laid"]) == 1, "egg laid at tick 10")
	check(int(s1["tray"]) == 1 and (s1["ground"] as Array).is_empty(), "farmer collects same tick as the lay")
	check(int(s1["farmer_timer"]) == 2, "farmer timer reset after collecting")
	check(int(s1["eggs_collected"]) == 1, "eggs_collected stat")

	# Farmer waits while the tray is full, then collects once a slot frees.
	var l2 := make_level({"lay_ticks": 50})
	var s2 := Rules.new_state(l2)
	s2["farmer_hired"] = true
	s2["farmer_timer"] = 0
	s2["tray"] = 4
	s2["ground"] = [0]
	Rules.step(l2, s2)
	check(int(s2["tray"]) == 4 and (s2["ground"] as Array) == [0], "farmer waits when tray full")
	check(int(s2["farmer_timer"]) == 0, "farmer timer stays 0 while waiting")
	Rules.step(l2, s2, [["sell", 0]])
	check(int(s2["tray"]) == 1 and (s2["ground"] as Array).is_empty(), "farmer collects after manual sell")
	check(int(s2["earned"]) == 40, "manual sell earned 40")
	check(int(s2["farmer_timer"]) == 2, "farmer timer reset on collect")

	# Farmer restock: feed <= threshold and coins >= bag cost, no timer.
	var l3 := make_level({"lay_ticks": 50})
	var s3 := Rules.new_state(l3)
	s3["farmer_hired"] = true
	s3["farmer_timer"] = 0
	s3["feed"] = 2
	s3["money"] = 8
	Rules.step(l3, s3)
	check(int(s3["feed"]) == 12 and int(s3["money"]) == 0, "farmer buys feed at threshold")
	check(int(s3["feed_bags_bought"]) == 1, "restock counts a bag")
	Rules.step(l3, s3)
	check(int(s3["feed"]) == 12 and int(s3["money"]) == 0, "no restock above threshold")
	var s3b := Rules.new_state(l3)
	s3b["farmer_hired"] = true
	s3b["farmer_timer"] = 0
	s3b["feed"] = 2
	s3b["money"] = 7
	Rules.step(l3, s3b)
	check(int(s3b["feed"]) == 2 and int(s3b["eggs_laid"]) == 0, "no restock without coins")

	# Restock happens after laying within the same tick.
	var l4 := make_level({"starting_feed": 2, "lay_ticks": 10})
	var s4 := Rules.new_state(l4)
	s4["lay_timers"] = [1]
	s4["money"] = 8
	s4["farmer_hired"] = true
	s4["farmer_timer"] = 0
	Rules.step(l4, s4)
	check(int(s4["eggs_laid"]) == 1 and int(s4["feed"]) == 11, "lay consumes feed before restock")
	check(int(s4["money"]) == 0 and int(s4["feed_bags_bought"]) == 1, "restock paid after lay")
	check(int(s4["tray"]) == 1 and (s4["ground"] as Array).is_empty(), "ready farmer collects the fresh egg the same tick")

	# Seller auto-sells on its interval and idles when the tray is empty.
	var l5 := make_level({"lay_ticks": 50, "seller_ticks": 5})
	var s5 := Rules.new_state(l5)
	s5["money"] = 100
	Rules.apply_action(l5, s5, "hire_seller")
	check(int(s5["seller_timer"]) == 5 and int(s5["money"]) == 60, "seller hired")
	s5["tray"] = 3
	for _i in 4:
		Rules.step(l5, s5)
	check(int(s5["earned"]) == 0 and int(s5["tray"]) == 3, "seller has not acted yet")
	Rules.step(l5, s5)
	check(int(s5["earned"]) == 30 and int(s5["tray"]) == 0, "seller sells after seller_ticks")
	check(int(s5["money"]) == 90 and int(s5["seller_timer"]) == 5, "seller proceeds and resets")
	check(int(s5["eggs_sold"]) == 3, "seller counts eggs sold")
	var s5b := Rules.new_state(l5)
	s5b["seller_hired"] = true
	s5b["seller_timer"] = 0
	Rules.step(l5, s5b)
	check(int(s5b["seller_timer"]) == 0 and int(s5b["earned"]) == 0, "seller idles on empty tray")
	s5b["tray"] = 2
	Rules.step(l5, s5b)
	check(int(s5b["earned"]) == 20 and int(s5b["tray"]) == 0, "idle seller sells as soon as tray has eggs")
	check(int(s5b["seller_timer"]) == 5, "seller timer resets after selling")


func test_coop_upgrade() -> void:
	print("== farm coop upgrade ==")
	# Upgrading mid-tick grows the ground capacity before laying later that tick.
	var level := make_level({"starting_chickens": 2, "lay_ticks": 1, "coop_capacity": 2})
	var state := Rules.new_state(level)
	state["money"] = 100
	state["coop_level"] = 0
	state["ground"] = [0, 1]
	state["tray"] = 0
	state["lay_timers"] = [0, 0]
	Rules.step(level, state, [["collect", 0], ["upgrade_coop", 0]])
	check(int(state["coop_level"]) == 1, "coop upgraded during action phase")
	check(int(state["tray"]) == 1, "collected one egg first")
	check((state["ground"] as Array) == [0, 1, 2], "new ground slot used by laying same tick")
	check(int(state["feed"]) == 8, "two chickens laid")
	check(int(state["money"]) == 80, "upgrade cost 20 paid")

	# Tray capacity grows with coop level for collection too.
	var s2 := Rules.new_state(level)
	s2["ground"] = [0]
	s2["tray"] = 4
	check(not Rules.apply_action(level, s2, "collect", 0), "base tray full at 4")
	s2["coop_level"] = 1
	check(Rules.apply_action(level, s2, "collect", 0), "upgraded tray accepts another egg")


func test_win_and_stuck() -> void:
	print("== farm win & stuck ==")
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

	# Stuck (a): chickens exist, no feed, no coin for feed, nothing to sell.
	var s2 := Rules.new_state(level)
	s2["feed"] = 0
	s2["money"] = 7
	check(Rules.is_stuck(level, s2), "stuck: no feed and no coins for a bag")
	s2["money"] = 8
	check(not Rules.is_stuck(level, s2), "not stuck when a bag is affordable")
	s2["money"] = 0
	s2["feed"] = 1
	check(not Rules.is_stuck(level, s2), "not stuck while feed remains")
	s2["feed"] = 0
	s2["ground"] = [0]
	check(not Rules.is_stuck(level, s2), "not stuck with an egg on the ground")
	s2["ground"] = []
	s2["tray"] = 1
	check(not Rules.is_stuck(level, s2), "not stuck with an egg in the tray")
	s2["tray"] = 0
	s2["earned"] = 100
	check(not Rules.is_stuck(level, s2), "won is never stuck")
	check(not Rules.is_stuck(level, s1b), "sold-to-win state not stuck")

	# Stuck (b): no chickens and cannot afford the first one.
	var s3 := Rules.new_state(level)
	s3["chickens"] = 0
	s3["lay_timers"] = []
	s3["money"] = 24
	s3["feed"] = 0
	check(Rules.is_stuck(level, s3), "stuck: no chickens and cannot buy one")
	s3["money"] = 25
	check(not Rules.is_stuck(level, s3), "not stuck when first chicken is affordable")
	s3["money"] = 0
	s3["tray"] = 1
	check(not Rules.is_stuck(level, s3), "not stuck when tray can still be sold")

	# Stuck state is reached by simulation once feed and money run out.
	var l4 := make_level({"starting_feed": 0})
	var s4 := Rules.new_state(l4)
	s4["money"] = 7
	Rules.step(l4, s4)
	check(Rules.is_stuck(l4, s4), "simulation drifts into stuck")


func test_policy() -> void:
	print("== farm policy ==")
	# Priority order on a crafted state.
	var level := make_level()
	var s1 := Rules.new_state(level)
	s1["money"] = 100
	s1["feed"] = 1
	s1["tray"] = 2
	s1["ground"] = [0]
	var acts := Policy.actions_for_tick(level, s1)
	var got: Array = []
	for a in acts:
		got.append("%s:%d" % [str((a as Array)[0]), int((a as Array)[1])])
	var expected := ["sell:0", "collect:0", "buy_feed:0", "hire_farmer:0", "hire_seller:0", "buy_chicken:0"]
	check(got == expected, "policy priority order: %s" % str(got))
	check((s1["ground"] as Array) == [0] and int(s1["tray"]) == 2 and int(s1["money"]) == 100, "policy does not mutate the input state")

	# Coop upgrade is bought when the base coop is full, then a new chicken follows.
	var l2 := make_level({"max_chickens": 2})
	var s2 := Rules.new_state(l2)
	s2["money"] = 100
	s2["feed"] = 10
	s2["chickens"] = 2
	s2["lay_timers"] = [10, 10]
	var acts2 := Policy.actions_for_tick(l2, s2)
	var got2: Array = []
	for a in acts2:
		got2.append(str((a as Array)[0]))
	check(got2 == ["hire_farmer", "hire_seller", "upgrade_coop"], "coop upgrade when coop full: %s" % str(got2))

	# Upgrade not bought while the coop still has room.
	var s3 := Rules.new_state(level)
	s3["money"] = 100
	var acts3 := Policy.actions_for_tick(level, s3)
	var has_up := false
	for a in acts3:
		if str((a as Array)[0]) == "upgrade_coop":
			has_up = true
	check(not has_up, "no coop upgrade while base coop has room")

	# End-to-end: the policy solves generated levels and uses the coop upgrade.
	for d in [2, 4, 6]:
		var lvl := Gen.generate(4242, d)
		var res := Policy.solve(lvl)
		check(bool(res["won"]), "d=%d policy wins" % d)
		check(int(res["par_ticks"]) == int(lvl["par_ticks"]), "d=%d policy par matches level" % d)
		check(solution_has_action(lvl["solution"], "upgrade_coop"), "d=%d solution upgrades the coop" % d)
		check(solution_has_action(lvl["solution"], "hire_farmer"), "d=%d solution hires the farmer" % d)
		var final_state := replay(lvl, lvl["solution"])
		check(Rules.is_won(lvl, final_state), "d=%d replay wins" % d)
		check(not Rules.is_stuck(lvl, final_state), "d=%d replay never stuck" % d)
		if d >= 4:
			check(int(final_state["coop_level"]) == Rules.coop_upgrade_count(lvl), "d=%d replay finishes upgraded coop" % d)
		else:
			check(int(final_state["coop_level"]) >= 1, "d=%d replay uses at least one coop upgrade" % d)


func test_determinism() -> void:
	print("== farm determinism ==")
	for d in range(1, 7):
		for seed_value in [0, 1, 42, 20261228, 0x7fffffff]:
			var a := Gen.generate(seed_value, d)
			var b := Gen.generate(seed_value, d)
			check(JSON.stringify(a) == JSON.stringify(b), "same seed+difficulty identical (seed=%d d=%d)" % [seed_value, d])
	check(JSON.stringify(Gen.generate(111, 3)) != JSON.stringify(Gen.generate(112, 3)), "different seeds differ")
	check(JSON.stringify(Gen.generate(5, 0)) == JSON.stringify(Gen.generate(5, 1)), "difficulty clamped low")
	check(JSON.stringify(Gen.generate(5, 99)) == JSON.stringify(Gen.generate(5, 6)), "difficulty clamped high")


func test_invariants() -> void:
	print("== farm invariants ==")
	for d in range(1, 7):
		var params := Gen.difficulty_params(d)
		var lvl := Gen.generate(4242, d)
		check(str(lvl["game"]) == "farm", "d=%d game id" % d)
		check(int(lvl["version"]) == 1, "d=%d version" % d)
		check(int(lvl["seed"]) == 4242, "d=%d seed echoed" % d)
		check(int(lvl["difficulty"]) == d, "d=%d difficulty" % d)
		check(int(lvl["tick_ms"]) == 100, "d=%d tick_ms" % d)
		check(int(lvl["starting_money"]) == int(params["starting_money"]), "d=%d starting_money" % d)
		check(int(lvl["starting_chickens"]) == 1, "d=%d starting_chickens" % d)
		check(int(lvl["starting_feed"]) == int(params["starting_feed"]), "d=%d starting_feed" % d)
		check(int(lvl["egg_value"]) == int(params["egg_value"]), "d=%d egg_value" % d)
		check(int(lvl["feed_bag_size"]) == int(params["feed_bag_size"]), "d=%d feed_bag_size" % d)
		check(int(lvl["feed_bag_cost"]) == int(params["feed_bag_cost"]), "d=%d feed_bag_cost" % d)
		check(int(lvl["feed_restock_at"]) == int(params["feed_restock_at"]), "d=%d feed_restock_at" % d)
		check(int(lvl["tray_capacity"]) == int(params["tray_capacity"]), "d=%d tray_capacity" % d)
		check(int(lvl["coop_capacity"]) == int(params["coop_capacity"]), "d=%d coop_capacity" % d)
		check(int(lvl["max_chickens"]) == int(params["max_chickens"]), "d=%d max_chickens" % d)
		check(int(lvl["farmer_ticks"]) == int(params["farmer_ticks"]), "d=%d farmer_ticks" % d)
		check(int(lvl["seller_ticks"]) == int(params["seller_ticks"]), "d=%d seller_ticks" % d)
		check(int(lvl["coop_upgrade_chickens"]) == int(params["coop_upgrade_chickens"]), "d=%d upgrade_chickens" % d)
		check(int(lvl["coop_upgrade_slots"]) == int(params["coop_upgrade_slots"]), "d=%d upgrade_slots" % d)
		check(int(lvl["coop_upgrade_tray"]) == int(params["coop_upgrade_tray"]), "d=%d upgrade_tray" % d)

		# Jitter stays in the documented ranges.
		var goal := int(lvl["goal_coins"])
		var base_goal := int(params["goal_coins"])
		check(goal % 10 == 0 and goal >= 50, "d=%d goal multiple of 10" % d)
		check(absf(float(goal - base_goal)) <= float(base_goal) * 0.10 + 10.0, "d=%d goal within jitter" % d)
		check(absi(int(lvl["lay_ticks"]) - int(params["lay_ticks"])) <= 2, "d=%d lay_ticks within jitter" % d)
		check(absi(int(lvl["chicken_base_cost"]) - int(params["chicken_base_cost"])) <= 2, "d=%d base cost within jitter" % d)
		check(int(lvl["farmer_cost"]) % 5 == 0 and absi(int(lvl["farmer_cost"]) - int(params["farmer_cost"])) <= 5, "d=%d farmer cost within jitter" % d)
		check(int(lvl["seller_cost"]) % 5 == 0 and absi(int(lvl["seller_cost"]) - int(params["seller_cost"])) <= 5, "d=%d seller cost within jitter" % d)
		check(lvl["coop_upgrade_costs"] == params["coop_upgrade_costs"], "d=%d coop upgrade costs from table" % d)

		# Derived tables and par window.
		var costs: Array = lvl["chicken_costs"]
		var total := int(lvl["max_chickens"]) + (params["coop_upgrade_costs"] as Array).size() * int(lvl["coop_upgrade_chickens"])
		check(costs.size() == total, "d=%d chicken_costs length" % d)
		for n in costs.size():
			check(int(costs[n]) == Rules.chicken_cost(int(lvl["chicken_base_cost"]), n), "d=%d chicken_costs[%d] formula" % [d, n])
		var par := int(lvl["par_ticks"])
		check(par >= int(params["par_min_ticks"]) and par <= int(params["par_max_ticks"]), "d=%d par inside window (%d)" % [d, par])
		check((lvl["solution"] as Array).size() > 0, "d=%d solution non-empty" % d)
		check(bool(Validator.validate(lvl)["ok"]), "d=%d level validates" % d)

	# Per-seed jitter really varies.
	var goals := {}
	var farmer_costs := {}
	for i in 20:
		var lvl2 := Gen.generate(1000 + i, 4)
		goals[int(lvl2["goal_coins"])] = true
		farmer_costs[int(lvl2["farmer_cost"])] = true
	check(goals.size() > 3, "goal jitters across seeds (%d values)" % goals.size())
	check(farmer_costs.size() > 1, "farmer cost jitters across seeds")


func test_rejects_bad_levels() -> void:
	print("== farm validator negatives ==")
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
	bad["chicken_cost_growth"] = 1.5
	check(not bool(Validator.validate(bad)["ok"]), "growth != 1.25 rejected")

	var bad_costs: Array = (deep_copy(good["chicken_costs"]) as Array)
	bad_costs[1] = int(bad_costs[1]) + 1
	bad = deep_copy(good)
	bad["chicken_costs"] = bad_costs
	check(not bool(Validator.validate(bad)["ok"]), "chicken_costs off formula rejected")

	bad = deep_copy(good)
	(bad["chicken_costs"] as Array).append(999)
	check(not bool(Validator.validate(bad)["ok"]), "chicken_costs wrong length rejected")

	bad = deep_copy(good)
	bad["coop_upgrade_costs"] = [190, 100]
	check(not bool(Validator.validate(bad)["ok"]), "coop upgrade costs not increasing rejected")

	bad = deep_copy(good)
	bad["max_chickens"] = 50
	bad["chicken_costs"] = []
	check(not bool(Validator.validate(bad)["ok"]), "oversized coop rejected")

	bad = deep_copy(good)
	bad["coop_upgrade_slots"] = -1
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

	# A valid-looking solution that deadlocks the farm (buy a chicken, no feed left).
	var stuck_level: Dictionary = deep_copy(good)
	stuck_level["starting_money"] = 32
	stuck_level["starting_feed"] = 0
	stuck_level["starting_chickens"] = 1
	stuck_level["chicken_base_cost"] = 25
	stuck_level["max_chickens"] = 2
	stuck_level["chicken_costs"] = [25, 32]
	stuck_level["coop_upgrade_costs"] = []
	stuck_level["coop_upgrade_chickens"] = 0
	stuck_level["coop_upgrade_slots"] = 0
	stuck_level["coop_upgrade_tray"] = 0
	stuck_level["lay_ticks"] = 10
	stuck_level["goal_coins"] = 100
	stuck_level["par_ticks"] = 20
	stuck_level["solution"] = [[0, "buy_chicken", 0]]
	var stuck_res := Validator.validate(stuck_level)
	check(not bool(stuck_res["ok"]), "solution that deadlocks the farm rejected")
	var stuck_msg := str(stuck_res["errors"])
	check(stuck_msg.find("stuck") >= 0, "deadlock error mentions stuck: %s" % stuck_msg)


func test_sweep() -> void:
	print("== farm sweep: %d seeds x 6 difficulties ==" % SEEDS_PER_DIFFICULTY)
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
			if d >= 2 and not solution_has_action(lvl["solution"], "upgrade_coop"):
				unupgraded += 1
		check(bad == 0, "farm d=%d all seeds valid (bad=%d)" % [d, bad])
		if d >= 2:
			check(unupgraded == 0, "farm d=%d sweep exercises coop upgrade (%d missing)" % [d, unupgraded])
		print("  d=%d  par=%d..%d ticks (%.1fs..%.1fs)  total=%d ms  invalid=%d" % [
			d, min_par, max_par, min_par * 0.1, max_par * 0.1, Time.get_ticks_msec() - t0, bad])


func test_daily() -> void:
	var daily_d := int(Gen.load_config()["daily_difficulty"])
	var params := Gen.difficulty_params(daily_d)
	print("== farm daily (50 dates, difficulty %d) ==" % daily_d)
	for i in 50:
		var dt := "2026-%02d-%02d" % [1 + i / 28, 1 + i % 28]
		var seed_value := Daily.for_date("farm", dt)
		var lvl := Gen.generate(seed_value, daily_d)
		var par := int(lvl["par_ticks"])
		check(int(lvl["difficulty"]) == daily_d, "daily difficulty (%s)" % dt)
		check(par >= int(params["par_min_ticks"]) and par <= int(params["par_max_ticks"]), "daily par in window (%s)" % dt)
		check(bool(Validator.validate(lvl)["ok"]), "daily farm level valid (%s)" % dt)
	var locked_seed := Daily.for_date("farm", "2026-12-28")
	check(locked_seed == LOCKED_SEED_2026_12_28, "farm locked seed 2026-12-28 unchanged")
	print("  farm seed 2026-12-28 = %d" % locked_seed)
