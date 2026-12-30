extends SceneTree
## Headless tests for Supermarket Tycoon rules, policy, generator and validator.
## Run: godot --headless --path . -s tests/test_supermarket_generator.gd

const Gen := preload("res://games/supermarket/supermarket_generator.gd")
const Rules := preload("res://games/supermarket/supermarket_rules.gd")
const Policy := preload("res://games/supermarket/supermarket_policy.gd")
const Validator := preload("res://games/supermarket/supermarket_validator.gd")
const Registry := preload("res://core/game_registry.gd")
const Daily := preload("res://core/daily_seed.gd")

const SEEDS_PER_DIFFICULTY := 60
const LOCKED_SEED_2026_12_28 := 1081763235

var _failures := 0
var _checks := 0


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_config()
	test_shelf_costs()
	test_actions()
	test_shopping()
	test_stocker_and_cashier()
	test_market_upgrade()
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
		"version": 1, "game": "supermarket", "seed": 7, "difficulty": 4, "tick_ms": 100,
		"starting_money": 30, "starting_shelves": 1, "starting_boxes": 10,
		"item_value": 10, "box_batch_size": 10, "box_batch_cost": 8, "boxes_restock_at": 2,
		"shop_ticks": 10, "shelf_capacity": 2, "queue_capacity": 2,
		"shelf_base_cost": 25, "shelf_cost_growth": 1.25,
		"max_shelves": 2, "shelf_costs": [25, 32, 40, 49],
		"stocker_cost": 30, "stocker_ticks": 2,
		"cashier_cost": 40, "cashier_ticks": 5,
		"market_upgrade_costs": [20, 30], "market_upgrade_shelves": 1,
		"market_upgrade_capacity": 1, "market_upgrade_queue": 1, "market_upgrade_carry": 1,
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
	print("== supermarket config ==")
	var cfg := Gen.load_config()
	check(int(cfg["max_difficulty"]) == 6, "max_difficulty 6")
	check(int(cfg["daily_difficulty"]) == 4, "daily default level 4")
	check(int(cfg["tick_ms"]) == 100, "tick_ms 100")
	check(int(cfg["starting_shelves"]) == 2, "starts with two shelves")
	check(int(cfg["starting_money"]) == 30, "starts with 30 coins")
	check(int(cfg["starting_boxes"]) == 10, "starts with 10 warehouse boxes")
	check(int(cfg["item_value"]) == 10, "item value 10")
	check(int(cfg["box_batch_size"]) == 10, "box batch size 10")
	check(int(cfg["box_batch_cost"]) == 8, "box batch cost 8")
	check(int(cfg["boxes_restock_at"]) == 2, "box restock threshold 2")
	check(int(cfg["stocker_ticks"]) == 2, "stocker interval 2 ticks")
	check(int(cfg["cashier_ticks"]) == 10, "cashier interval 10 ticks")
	check(int(cfg["market_upgrade_shelves"]) == 2, "market upgrade +2 shelves")
	check(int(cfg["market_upgrade_capacity"]) == 1, "market upgrade +1 shelf capacity")
	check(int(cfg["market_upgrade_queue"]) == 2, "market upgrade +2 queue capacity")
	check(int(cfg["market_upgrade_carry"]) == 1, "market upgrade +1 carry cap")
	check((cfg["difficulties"] as Array).size() == 6, "6 difficulty rows")
	for d in range(1, 7):
		var params := Gen.difficulty_params(d)
		check(int(params["level"]) == d, "params %d level" % d)
		check(int(params["goal_coins"]) % 10 == 0, "d=%d goal multiple of 10" % d)
		check(int(params["par_min_ticks"]) < int(params["par_max_ticks"]), "d=%d par window ordered" % d)
		check((params["market_upgrade_costs"] as Array).size() == 2, "d=%d two market upgrade tiers" % d)
		var upgrades: Array = params["market_upgrade_costs"]
		check(int(upgrades[0]) > 0 and int(upgrades[1]) > int(upgrades[0]), "d=%d market costs increasing" % d)
		check(int(params["max_shelves"]) >= int(params["starting_shelves"]) + 1, "d=%d shelf to buy" % d)
	check(int(Gen.difficulty_params(1)["goal_coins"]) == 100, "row 1 goal 100")
	check(int(Gen.difficulty_params(6)["goal_coins"]) == 6000, "row 6 goal 6000")
	check(Gen.difficulty_params(0)["level"] == 1 and Gen.difficulty_params(99)["level"] == 6, "difficulty clamps")
	check(Registry.title("supermarket") == "SUPERMARKET TYCOON", "registry title")
	check(Registry.has_game("supermarket"), "registry has supermarket")
	check(ResourceLoader.exists(Registry.scene_path("supermarket")), "supermarket scene exists")
	check(Registry.resolve_difficulty("supermarket", "daily", 0) == 4, "registry daily default")
	check(Registry.practice_difficulty("supermarket") == 3, "practice default one notch lower")
	check(Registry.resolve_difficulty("supermarket", "practice", 0) == 3, "registry practice default")
	check(Registry.max_difficulty("supermarket") == 6, "registry max difficulty")


func test_shelf_costs() -> void:
	print("== supermarket shelf costs ==")
	var expected_28 := [28, 35, 44, 55, 69, 86, 107, 134, 167, 209, 261]
	for n in expected_28.size():
		check(Rules.shelf_cost(28, n) == int(expected_28[n]), "shelf_cost(28, %d) == %d" % [n, expected_28[n]])
	var expected_25 := [25, 32, 40, 49, 62]
	for n in expected_25.size():
		check(Rules.shelf_cost(25, n) == int(expected_25[n]), "shelf_cost(25, %d) == %d" % [n, expected_25[n]])
	check(Rules.shelf_cost(32, 13) == 583, "shelf_cost(32, 13) == 583")
	check(Rules.shelf_cost(28, 0) == 28, "first shelf costs base cost")
	for n in range(1, 16):
		check(Rules.shelf_cost(28, n) > Rules.shelf_cost(28, n - 1), "shelf_cost increases at %d" % n)


func test_actions() -> void:
	print("== supermarket actions ==")
	var level := make_level()
	var state := Rules.new_state(level)
	check(int(state["tick"]) == 0, "initial tick")
	check(int(state["money"]) == 30, "initial money")
	check(int(state["earned"]) == 0, "initial earned")
	check(int(state["shelves"]) == 1, "initial shelves")
	check((state["shelf_stock"] as Array) == [0], "initial shelf stock empty")
	check((state["shop_timers"] as Array) == [10], "initial shop timers")
	check(int(state["warehouse_boxes"]) == 10, "initial warehouse boxes")
	check(int(state["queue"]) == 0, "initial queue empty")
	check(int(state["market_level"]) == 0, "initial market level")
	check(not bool(state["stocker_hired"]) and not bool(state["cashier_hired"]), "nobody hired")

	# restock: moves one warehouse box into a shelf up to capacity.
	var s1 := Rules.new_state(level)
	check(Rules.apply_action(level, s1, "restock", 0), "restock shelf 0")
	check(int((s1["shelf_stock"] as Array)[0]) == 1 and int(s1["warehouse_boxes"]) == 9, "restock moves one box")
	check(int(s1["items_shelved"]) == 1, "restock stat")
	check(Rules.apply_action(level, s1, "restock", 0), "restock shelf 0 to capacity")
	check(int((s1["shelf_stock"] as Array)[0]) == 2 and int(s1["warehouse_boxes"]) == 8, "shelf capacity reached")
	check(not Rules.apply_action(level, s1, "restock", 0), "restock rejected when shelf full")
	check(not Rules.apply_action(level, s1, "restock", 1), "restock rejected for unbuilt shelf")
	check(not Rules.apply_action(level, s1, "restock", -1), "restock rejected negative shelf")
	s1["warehouse_boxes"] = 0
	s1["shelf_stock"] = [0]
	check(not Rules.apply_action(level, s1, "restock", 0), "restock rejected with empty warehouse")

	# checkout: serves the whole queue at item_value each.
	var s2 := Rules.new_state(level)
	check(not Rules.apply_action(level, s2, "checkout"), "checkout rejected when queue empty")
	s2["queue"] = 3
	check(Rules.apply_action(level, s2, "checkout"), "checkout with queue")
	check(int(s2["money"]) == 60 and int(s2["earned"]) == 30 and int(s2["items_sold"]) == 3, "checkout pays item_value per shopper")
	check(int(s2["queue"]) == 0, "checkout empties queue")
	check(not Rules.apply_action(level, s2, "checkout"), "checkout rejected after emptying")

	# buy_boxes.
	var s3 := Rules.new_state(level)
	s3["money"] = 8
	check(Rules.apply_action(level, s3, "buy_boxes"), "buy_boxes with exact coins")
	check(int(s3["money"]) == 0 and int(s3["warehouse_boxes"]) == 20 and int(s3["box_batches_bought"]) == 1, "buy_boxes effect")
	s3["money"] = 7
	check(not Rules.apply_action(level, s3, "buy_boxes"), "buy_boxes rejected when broke")
	s3["money"] = 100
	check(Rules.apply_action(level, s3, "buy_boxes"), "buy_boxes with spare coins")
	check(int(s3["warehouse_boxes"]) == 30 and int(s3["money"]) == 92, "boxes stack without cap")

	# build_shelf prices grow and respect the market cap / upgrades.
	var s4 := Rules.new_state(level)
	s4["money"] = 1000
	check(Rules.next_shelf_cost(level, s4) == 32, "next shelf cost at 1 owned")
	check(Rules.apply_action(level, s4, "build_shelf"), "buy second shelf")
	check(int(s4["money"]) == 968 and int(s4["shelves"]) == 2, "second shelf cost 32")
	check((s4["shelf_stock"] as Array) == [0, 0], "new shelf starts empty")
	check((s4["shop_timers"] as Array) == [10, 10], "new shelf starts with full shop timer")
	check(int(s4["shelves_built"]) == 1, "shelves_built stat")
	check(not Rules.apply_action(level, s4, "build_shelf"), "market full at base capacity")
	check(Rules.next_shelf_cost(level, s4) == -1, "no next shelf when market full")
	s4["market_level"] = 1
	check(Rules.next_shelf_cost(level, s4) == 40, "next shelf after market upgrade costs 40")
	check(Rules.apply_action(level, s4, "build_shelf"), "buy third shelf with upgraded market")
	check(int(s4["money"]) == 928 and int(s4["shelves"]) == 3, "third shelf cost 40")
	s4["market_level"] = 2
	check(Rules.apply_action(level, s4, "build_shelf"), "buy fourth shelf at max market")
	check(int(s4["money"]) == 879 and int(s4["shelves"]) == 4, "fourth shelf cost 49")
	check(not Rules.apply_action(level, s4, "build_shelf"), "no more shelves at total cap")
	var s4b := Rules.new_state(level)
	s4b["money"] = 31
	check(not Rules.apply_action(level, s4b, "build_shelf"), "build_shelf rejected when one coin short")

	# upgrade_market: cost, tiers, capacities.
	var s5 := Rules.new_state(level)
	s5["money"] = 50
	check(Rules.next_market_upgrade_cost(level, s5) == 20, "first market upgrade costs 20")
	check(Rules.apply_action(level, s5, "upgrade_market"), "first market upgrade")
	check(int(s5["money"]) == 30 and int(s5["market_level"]) == 1, "market level 1")
	check(Rules.max_shelves(level, s5) == 3, "max shelves +1")
	check(Rules.shelf_capacity(level, s5) == 3, "shelf capacity +1")
	check(Rules.queue_capacity(level, s5) == 3, "queue capacity +1")
	check(Rules.next_market_upgrade_cost(level, s5) == 30, "second market upgrade costs 30")
	check(Rules.apply_action(level, s5, "upgrade_market"), "second market upgrade")
	check(int(s5["money"]) == 0 and int(s5["market_level"]) == 2, "market level 2")
	check(Rules.max_shelves(level, s5) == 4 and Rules.shelf_capacity(level, s5) == 4 and Rules.queue_capacity(level, s5) == 4, "level 2 caps")
	check(not Rules.apply_action(level, s5, "upgrade_market"), "no market upgrade beyond final tier")
	check(Rules.next_market_upgrade_cost(level, s5) == -1, "no upgrade cost at max")
	var s5b := Rules.new_state(level)
	s5b["money"] = 19
	check(not Rules.apply_action(level, s5b, "upgrade_market"), "upgrade_market rejected when short")

	# hire_stocker / hire_cashier.
	var s6 := Rules.new_state(level)
	s6["money"] = 100
	check(Rules.apply_action(level, s6, "hire_stocker"), "hire stocker")
	check(int(s6["money"]) == 70 and bool(s6["stocker_hired"]) and int(s6["stocker_timer"]) == 2, "stocker hired with timer")
	check(not Rules.apply_action(level, s6, "hire_stocker"), "cannot hire stocker twice")
	check(Rules.apply_action(level, s6, "hire_cashier"), "hire cashier")
	check(int(s6["money"]) == 30 and bool(s6["cashier_hired"]) and int(s6["cashier_timer"]) == 5, "cashier hired with timer")
	check(not Rules.apply_action(level, s6, "hire_cashier"), "cannot hire cashier twice")
	var s6b := Rules.new_state(level)
	s6b["money"] = 29
	check(not Rules.apply_action(level, s6b, "hire_stocker"), "stocker rejected when short")
	s6b["money"] = 39
	check(not Rules.apply_action(level, s6b, "hire_cashier"), "cashier rejected when short")

	# Invalid actions are strict no-ops.
	var s7 := Rules.new_state(level)
	s7["money"] = 7
	var before := JSON.stringify(s7)
	check(not Rules.apply_action(level, s7, "restock", 1), "invalid restock shelf")
	check(not Rules.apply_action(level, s7, "checkout"), "invalid checkout")
	check(not Rules.apply_action(level, s7, "buy_boxes"), "invalid buy_boxes")
	check(not Rules.apply_action(level, s7, "build_shelf"), "invalid build_shelf")
	check(not Rules.apply_action(level, s7, "upgrade_market"), "invalid upgrade_market")
	check(not Rules.apply_action(level, s7, "hire_stocker"), "invalid hire_stocker")
	check(not Rules.apply_action(level, s7, "hire_cashier"), "invalid hire_cashier")
	check(not Rules.apply_action(level, s7, "dance"), "unknown action rejected")
	check(JSON.stringify(s7) == before, "invalid actions do not mutate state")

	# clone_state is deep.
	var s8 := Rules.new_state(level)
	s8["shelf_stock"] = [2]
	s8["shop_timers"] = [5]
	var cl := Rules.clone_state(s8)
	(cl["shelf_stock"] as Array).append(1)
	(cl["shop_timers"] as Array).append(6)
	cl["money"] = 0
	check((s8["shelf_stock"] as Array) == [2] and s8["money"] != 0 and (s8["shop_timers"] as Array) == [5], "clone_state is deep")


func test_shopping() -> void:
	print("== supermarket shopping ==")
	var level := make_level()
	var state := Rules.new_state(level)
	state["shelf_stock"] = [1]
	for _i in 9:
		Rules.step(level, state)
	check(int(state["items_shopped"]) == 0 and int(state["queue"]) == 0, "no shopper before shop_ticks")
	Rules.step(level, state)
	check(int(state["tick"]) == 10, "tick 10")
	check(int(state["items_shopped"]) == 1, "shopper takes an item at tick 10")
	check(int(state["queue"]) == 1, "item enters checkout queue")
	check(int((state["shelf_stock"] as Array)[0]) == 0, "shelf stock decremented")
	check(int((state["shop_timers"] as Array)[0]) == 10, "shop timer resets to shop_ticks")
	for _i in 10:
		Rules.step(level, state)
	check(int(state["items_shopped"]) == 1, "empty shelf does not produce shoppers")

	# Restock action feeds a shelf; it empties into the queue on the next timer.
	var l2 := make_level({"shop_ticks": 1, "shelf_capacity": 2, "queue_capacity": 2})
	var s2 := Rules.new_state(l2)
	s2["shelf_stock"] = [2]
	Rules.step(l2, s2)
	check(int(s2["queue"]) == 1 and int((s2["shelf_stock"] as Array)[0]) == 1, "shopper took first item")
	Rules.step(l2, s2)
	check(int(s2["queue"]) == 2 and int((s2["shelf_stock"] as Array)[0]) == 0, "shopper took second item")
	check(int(s2["items_shopped"]) == 2, "two items shopped")

	# Full queue blocks shelf shoppers; freeing the queue resumes same tick.
	var l3 := make_level({"shop_ticks": 1, "shelf_capacity": 2, "queue_capacity": 1})
	var s3 := Rules.new_state(l3)
	s3["shelf_stock"] = [2]
	s3["queue"] = 1
	Rules.step(l3, s3)
	check(int(s3["queue"]) == 1 and int((s3["shelf_stock"] as Array)[0]) == 2, "full queue blocks shopper")
	check((s3["shop_timers"] as Array) == [0], "blocked shelf waits with timer 0")
	Rules.step(l3, s3, [["checkout", 0]])
	check(int(s3["queue"]) == 1 and int((s3["shelf_stock"] as Array)[0]) == 1, "shopper resumes after checkout")
	check(int(s3["items_shopped"]) == 1 and int(s3["items_sold"]) == 1, "checkout and shopping both ran")
	check(int(s3["earned"]) == 10, "checkout paid item_value")

	# Multiple shelves shop independently in index order.
	var l4 := make_level({"starting_shelves": 2, "shop_ticks": 1, "shelf_capacity": 2, "queue_capacity": 2})
	var s4 := Rules.new_state(l4)
	s4["shelf_stock"] = [1, 1]
	Rules.step(l4, s4)
	check(int(s4["queue"]) == 2 and int(s4["items_shopped"]) == 2, "two shelves fill the queue")
	check((s4["shelf_stock"] as Array) == [0, 0], "both shelves emptied")


func test_stocker_and_cashier() -> void:
	print("== supermarket stocker & cashier ==")
	var level := make_level({"shop_ticks": 50})
	var s1 := Rules.new_state(level)
	s1["money"] = 100
	Rules.apply_action(level, s1, "hire_stocker")
	check(int(s1["stocker_timer"]) == 2, "stocker timer starts at stocker_ticks")
	Rules.step(level, s1)
	check(int((s1["shelf_stock"] as Array)[0]) == 0, "stocker idle on first tick")
	Rules.step(level, s1)
	check(int((s1["shelf_stock"] as Array)[0]) == 1 and int(s1["warehouse_boxes"]) == 9, "stocker restocks one box per interval")
	check(int(s1["items_shelved"]) == 1 and int(s1["stocker_timer"]) == 2, "stocker restock stats")
	Rules.step(level, s1)
	Rules.step(level, s1)
	check(int((s1["shelf_stock"] as Array)[0]) == 2, "stocker fills shelf to capacity")
	Rules.step(level, s1)
	Rules.step(level, s1)
	check(int((s1["shelf_stock"] as Array)[0]) == 2 and int(s1["stocker_timer"]) == 0, "stocker waits when shelf full")
	check(int(s1["items_shelved"]) == 2, "stocker stops at shelf capacity")
	# Freeing a shelf slot lets the waiting stocker restock same tick.
	var s2 := Rules.new_state(level)
	s2["stocker_hired"] = true
	s2["stocker_timer"] = 0
	s2["shelf_stock"] = [0]
	Rules.step(level, s2)
	check(int((s2["shelf_stock"] as Array)[0]) == 1 and int(s2["stocker_timer"]) == 2, "waiting stocker restocks immediately")

	# Stocker auto-buy boxes at threshold.
	var l3 := make_level({"shop_ticks": 50})
	var s3 := Rules.new_state(l3)
	s3["stocker_hired"] = true
	s3["stocker_timer"] = 2
	s3["shelf_stock"] = [2]
	s3["warehouse_boxes"] = 2
	s3["money"] = 8
	Rules.step(l3, s3)
	check(int(s3["warehouse_boxes"]) == 12 and int(s3["money"]) == 0, "stocker buys box batch at threshold")
	check(int(s3["box_batches_bought"]) == 1, "stocker restock counts a batch")
	Rules.step(l3, s3)
	check(int(s3["warehouse_boxes"]) == 12 and int(s3["money"]) == 0, "no restock above threshold")
	var s3b := Rules.new_state(l3)
	s3b["stocker_hired"] = true
	s3b["stocker_timer"] = 2
	s3b["shelf_stock"] = [2]
	s3b["warehouse_boxes"] = 2
	s3b["money"] = 7
	Rules.step(l3, s3b)
	check(int(s3b["warehouse_boxes"]) == 2 and int(s3b["box_batches_bought"]) == 0, "no auto-buy without coins")
	var s3c := Rules.new_state(l3)
	s3c["shelf_stock"] = [2]
	s3c["warehouse_boxes"] = 2
	s3c["money"] = 8
	Rules.step(l3, s3c)
	check(int(s3c["warehouse_boxes"]) == 2 and int(s3c["box_batches_bought"]) == 0, "auto-buy requires stocker hired")

	# Cashier auto-checkout on its interval and idles when queue empty.
	var l5 := make_level({"shop_ticks": 50, "cashier_ticks": 5})
	var s5 := Rules.new_state(l5)
	s5["money"] = 100
	Rules.apply_action(l5, s5, "hire_cashier")
	check(int(s5["cashier_timer"]) == 5 and int(s5["money"]) == 60, "cashier hired")
	s5["queue"] = 3
	for _i in 4:
		Rules.step(l5, s5)
	check(int(s5["earned"]) == 0 and int(s5["queue"]) == 3, "cashier has not acted yet")
	Rules.step(l5, s5)
	check(int(s5["earned"]) == 30 and int(s5["queue"]) == 0, "cashier checkouts after cashier_ticks")
	check(int(s5["money"]) == 90 and int(s5["cashier_timer"]) == 5, "cashier proceeds and resets")
	check(int(s5["items_sold"]) == 3, "cashier counts items sold")
	var s5b := Rules.new_state(l5)
	s5b["cashier_hired"] = true
	s5b["cashier_timer"] = 0
	Rules.step(l5, s5b)
	check(int(s5b["cashier_timer"]) == 0 and int(s5b["earned"]) == 0, "cashier idles on empty queue")
	s5b["queue"] = 2
	Rules.step(l5, s5b)
	check(int(s5b["earned"]) == 20 and int(s5b["queue"]) == 0, "idle cashier serves as soon as queue has shoppers")
	check(int(s5b["cashier_timer"]) == 5, "cashier timer resets after checkout")


func test_market_upgrade() -> void:
	print("== supermarket market upgrade ==")
	# Upgrading mid-tick grows capacity before shoppers run that tick.
	var level := make_level({"starting_shelves": 1, "shelf_capacity": 2, "queue_capacity": 2, "shop_ticks": 1})
	var state := Rules.new_state(level)
	state["money"] = 100
	state["shelf_stock"] = [2]
	state["shop_timers"] = [0]
	Rules.step(level, state, [["upgrade_market", 0]])
	check(int(state["market_level"]) == 1, "market upgraded during action phase")
	check(int(state["money"]) == 80, "upgrade cost 20 paid")
	check(Rules.shelf_capacity(level, state) == 3 and Rules.queue_capacity(level, state) == 3, "capacities grew during tick")
	check(int(state["items_shopped"]) == 1 and int(state["queue"]) == 1, "shopper used the upgraded queue")
	check(int((state["shelf_stock"] as Array)[0]) == 1, "shelf stock decremented")

	# Queue capacity grows with market level for shopping.
	var s2 := Rules.new_state(level)
	s2["shelf_stock"] = [1]
	s2["queue"] = 2
	s2["shop_timers"] = [0]
	Rules.step(level, s2)
	check(int(s2["queue"]) == 2 and int((s2["shelf_stock"] as Array)[0]) == 1, "base queue capacity blocks shopper")
	s2["market_level"] = 1
	Rules.step(level, s2)
	check(int(s2["queue"]) == 3 and int((s2["shelf_stock"] as Array)[0]) == 0, "upgraded queue cap accepts shopper")


func test_win_and_stuck() -> void:
	print("== supermarket win & stuck ==")
	var level := make_level({"goal_coins": 100})
	var s1 := Rules.new_state(level)
	s1["earned"] = 99
	check(not Rules.is_won(level, s1), "not won below goal")
	s1["earned"] = 100
	check(Rules.is_won(level, s1), "won at goal")
	var s1b := Rules.new_state(level)
	s1b["queue"] = 10
	Rules.step(level, s1b, [["checkout", 0]])
	check(int(s1b["earned"]) == 100 and Rules.is_won(level, s1b), "checkout action can win on the tick")

	# Stuck (a): shelves exist, no stock/queue/warehouse boxes and no coin for a batch.
	var s2 := Rules.new_state(level)
	s2["warehouse_boxes"] = 0
	s2["money"] = 7
	check(Rules.is_stuck(level, s2), "stuck: no boxes and no coins for a batch")
	s2["money"] = 8
	check(not Rules.is_stuck(level, s2), "not stuck when a box batch is affordable")
	s2["money"] = 0
	s2["warehouse_boxes"] = 1
	check(not Rules.is_stuck(level, s2), "not stuck while warehouse has boxes")
	s2["warehouse_boxes"] = 0
	s2["shelf_stock"] = [1]
	check(not Rules.is_stuck(level, s2), "not stuck with shelf stock")
	s2["shelf_stock"] = [0]
	s2["queue"] = 1
	check(not Rules.is_stuck(level, s2), "not stuck with a shopper in the queue")
	s2["queue"] = 0
	s2["earned"] = 100
	check(not Rules.is_stuck(level, s2), "won is never stuck")
	check(not Rules.is_stuck(level, s1b), "checkout-to-win state not stuck")

	# Stuck (b): no shelves and cannot afford the first one.
	var s3 := Rules.new_state(level)
	s3["shelves"] = 0
	s3["shelf_stock"] = []
	s3["shop_timers"] = []
	s3["money"] = 24
	s3["warehouse_boxes"] = 0
	check(Rules.is_stuck(level, s3), "stuck: no shelves and cannot buy one")
	s3["money"] = 25
	check(not Rules.is_stuck(level, s3), "not stuck when first shelf is affordable")
	s3["money"] = 0
	s3["queue"] = 1
	check(not Rules.is_stuck(level, s3), "not stuck when queue can still be checked out")

	# Stuck state is reached by simulation once boxes and money run out.
	var l4 := make_level({"starting_boxes": 0})
	var s4 := Rules.new_state(l4)
	s4["money"] = 7
	Rules.step(l4, s4)
	check(Rules.is_stuck(l4, s4), "simulation drifts into stuck")


func test_policy() -> void:
	print("== supermarket policy ==")
	# Priority order on a crafted state.
	var level := make_level()
	var s1 := Rules.new_state(level)
	s1["money"] = 1000
	s1["warehouse_boxes"] = 3
	s1["shelves"] = 2
	s1["shelf_stock"] = [0, 0]
	s1["shop_timers"] = [10, 10]
	s1["queue"] = 3
	var acts := Policy.actions_for_tick(level, s1)
	var got: Array = []
	for a in acts:
		got.append("%s:%d" % [str((a as Array)[0]), int((a as Array)[1])])
	var expected := [
		"checkout:0", "restock:0", "restock:0", "restock:1",
		"buy_boxes:0", "hire_stocker:0", "hire_cashier:0", "upgrade_market:0", "build_shelf:0",
	]
	check(got == expected, "policy priority order: %s" % str(got))
	check((s1["shelf_stock"] as Array) == [0, 0] and int(s1["warehouse_boxes"]) == 3 and int(s1["money"]) == 1000, "policy does not mutate the input state")

	# Market upgrade is bought when the base shelves are full, then a new shelf follows.
	var l2 := make_level({"max_shelves": 2})
	var s2 := Rules.new_state(l2)
	s2["money"] = 100
	s2["warehouse_boxes"] = 10
	s2["shelves"] = 2
	s2["shelf_stock"] = [2, 2]
	s2["shop_timers"] = [10, 10]
	var acts2 := Policy.actions_for_tick(l2, s2)
	var got2: Array = []
	for a in acts2:
		got2.append(str((a as Array)[0]))
	check(got2 == ["hire_stocker", "hire_cashier", "upgrade_market"], "market upgrade when shelves full: %s" % str(got2))

	# Upgrade not bought while the market still has shelf room.
	var s3 := Rules.new_state(level)
	s3["money"] = 100
	s3["warehouse_boxes"] = 10
	s3["shelf_stock"] = [2]
	var acts3 := Policy.actions_for_tick(level, s3)
	var has_up := false
	for a in acts3:
		if str((a as Array)[0]) == "upgrade_market":
			has_up = true
	check(not has_up, "no market upgrade while base market has room")

	# End-to-end: the policy solves generated levels and uses the market upgrade.
	for d in [2, 4, 6]:
		var lvl := Gen.generate(4242, d)
		var res := Policy.solve(lvl)
		check(bool(res["won"]), "d=%d policy wins" % d)
		check(int(res["par_ticks"]) == int(lvl["par_ticks"]), "d=%d policy par matches level" % d)
		check(solution_has_action(lvl["solution"], "upgrade_market"), "d=%d solution upgrades the market" % d)
		check(solution_has_action(lvl["solution"], "hire_stocker"), "d=%d solution hires the stocker" % d)
		check(solution_has_action(lvl["solution"], "build_shelf"), "d=%d solution builds shelves" % d)
		var final_state := replay(lvl, lvl["solution"])
		check(Rules.is_won(lvl, final_state), "d=%d replay wins" % d)
		check(not Rules.is_stuck(lvl, final_state), "d=%d replay never stuck" % d)
		if d >= 4:
			check(int(final_state["market_level"]) == Rules.market_upgrade_count(lvl), "d=%d replay finishes upgraded market" % d)
		else:
			check(int(final_state["market_level"]) >= 1, "d=%d replay uses at least one market upgrade" % d)


func test_determinism() -> void:
	print("== supermarket determinism ==")
	for d in range(1, 7):
		for seed_value in [0, 1, 42, 20261228, 0x7fffffff]:
			var a := Gen.generate(seed_value, d)
			var b := Gen.generate(seed_value, d)
			check(JSON.stringify(a) == JSON.stringify(b), "same seed+difficulty identical (seed=%d d=%d)" % [seed_value, d])
	check(JSON.stringify(Gen.generate(111, 3)) != JSON.stringify(Gen.generate(112, 3)), "different seeds differ")
	check(JSON.stringify(Gen.generate(5, 0)) == JSON.stringify(Gen.generate(5, 1)), "difficulty clamped low")
	check(JSON.stringify(Gen.generate(5, 99)) == JSON.stringify(Gen.generate(5, 6)), "difficulty clamped high")


func test_invariants() -> void:
	print("== supermarket invariants ==")
	for d in range(1, 7):
		var params := Gen.difficulty_params(d)
		var lvl := Gen.generate(4242, d)
		check(str(lvl["game"]) == "supermarket", "d=%d game id" % d)
		check(int(lvl["version"]) == 1, "d=%d version" % d)
		check(int(lvl["seed"]) == 4242, "d=%d seed echoed" % d)
		check(int(lvl["difficulty"]) == d, "d=%d difficulty" % d)
		check(int(lvl["tick_ms"]) == 100, "d=%d tick_ms" % d)
		check(int(lvl["starting_money"]) == int(params["starting_money"]), "d=%d starting_money" % d)
		check(int(lvl["starting_shelves"]) == int(params["starting_shelves"]), "d=%d starting_shelves" % d)
		check(int(lvl["starting_boxes"]) == int(params["starting_boxes"]), "d=%d starting_boxes" % d)
		check(int(lvl["item_value"]) == int(params["item_value"]), "d=%d item_value" % d)
		check(int(lvl["box_batch_size"]) == int(params["box_batch_size"]), "d=%d box_batch_size" % d)
		check(int(lvl["box_batch_cost"]) == int(params["box_batch_cost"]), "d=%d box_batch_cost" % d)
		check(int(lvl["boxes_restock_at"]) == int(params["boxes_restock_at"]), "d=%d boxes_restock_at" % d)
		check(int(lvl["shelf_capacity"]) == int(params["shelf_capacity"]), "d=%d shelf_capacity" % d)
		check(int(lvl["queue_capacity"]) == int(params["queue_capacity"]), "d=%d queue_capacity" % d)
		check(int(lvl["max_shelves"]) == int(params["max_shelves"]), "d=%d max_shelves" % d)
		check(int(lvl["stocker_ticks"]) == int(params["stocker_ticks"]), "d=%d stocker_ticks" % d)
		check(int(lvl["cashier_ticks"]) == int(params["cashier_ticks"]), "d=%d cashier_ticks" % d)
		check(int(lvl["market_upgrade_shelves"]) == int(params["market_upgrade_shelves"]), "d=%d upgrade_shelves" % d)
		check(int(lvl["market_upgrade_capacity"]) == int(params["market_upgrade_capacity"]), "d=%d upgrade_capacity" % d)
		check(int(lvl["market_upgrade_queue"]) == int(params["market_upgrade_queue"]), "d=%d upgrade_queue" % d)
		check(int(lvl["market_upgrade_carry"]) == int(params["market_upgrade_carry"]), "d=%d upgrade_carry" % d)

		# Jitter stays in the documented ranges.
		var goal := int(lvl["goal_coins"])
		var base_goal := int(params["goal_coins"])
		check(goal % 10 == 0 and goal >= 50, "d=%d goal multiple of 10" % d)
		check(absf(float(goal - base_goal)) <= float(base_goal) * 0.10 + 10.0, "d=%d goal within jitter" % d)
		check(absi(int(lvl["shop_ticks"]) - int(params["shop_ticks"])) <= 2, "d=%d shop_ticks within jitter" % d)
		check(absi(int(lvl["shelf_base_cost"]) - int(params["shelf_base_cost"])) <= 2, "d=%d base cost within jitter" % d)
		check(int(lvl["stocker_cost"]) % 5 == 0 and absi(int(lvl["stocker_cost"]) - int(params["stocker_cost"])) <= 5, "d=%d stocker cost within jitter" % d)
		check(int(lvl["cashier_cost"]) % 5 == 0 and absi(int(lvl["cashier_cost"]) - int(params["cashier_cost"])) <= 5, "d=%d cashier cost within jitter" % d)
		check(lvl["market_upgrade_costs"] == params["market_upgrade_costs"], "d=%d market upgrade costs from table" % d)

		# Derived tables and par window.
		var costs: Array = lvl["shelf_costs"]
		var total := int(lvl["max_shelves"]) + (params["market_upgrade_costs"] as Array).size() * int(lvl["market_upgrade_shelves"])
		check(costs.size() == total, "d=%d shelf_costs length" % d)
		for n in costs.size():
			check(int(costs[n]) == Rules.shelf_cost(int(lvl["shelf_base_cost"]), n), "d=%d shelf_costs[%d] formula" % [d, n])
		var par := int(lvl["par_ticks"])
		check(par >= int(params["par_min_ticks"]) and par <= int(params["par_max_ticks"]), "d=%d par inside window (%d)" % [d, par])
		check((lvl["solution"] as Array).size() > 0, "d=%d solution non-empty" % d)
		check(bool(Validator.validate(lvl)["ok"]), "d=%d level validates" % d)

	# Per-seed jitter really varies.
	var goals := {}
	var stocker_costs := {}
	for i in 20:
		var lvl2 := Gen.generate(1000 + i, 4)
		goals[int(lvl2["goal_coins"])] = true
		stocker_costs[int(lvl2["stocker_cost"])] = true
	check(goals.size() > 3, "goal jitters across seeds (%d values)" % goals.size())
	check(stocker_costs.size() > 1, "stocker cost jitters across seeds")


func test_rejects_bad_levels() -> void:
	print("== supermarket validator negatives ==")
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
	bad["shelf_cost_growth"] = 1.5
	check(not bool(Validator.validate(bad)["ok"]), "growth != 1.25 rejected")

	var bad_costs: Array = (deep_copy(good["shelf_costs"]) as Array)
	bad_costs[1] = int(bad_costs[1]) + 1
	bad = deep_copy(good)
	bad["shelf_costs"] = bad_costs
	check(not bool(Validator.validate(bad)["ok"]), "shelf_costs off formula rejected")

	bad = deep_copy(good)
	(bad["shelf_costs"] as Array).append(999)
	check(not bool(Validator.validate(bad)["ok"]), "shelf_costs wrong length rejected")

	bad = deep_copy(good)
	bad["market_upgrade_costs"] = [190, 100]
	check(not bool(Validator.validate(bad)["ok"]), "market upgrade costs not increasing rejected")

	bad = deep_copy(good)
	bad["max_shelves"] = 50
	bad["shelf_costs"] = []
	check(not bool(Validator.validate(bad)["ok"]), "oversized market rejected")

	bad = deep_copy(good)
	bad["market_upgrade_queue"] = -1
	check(not bool(Validator.validate(bad)["ok"]), "negative upgrade bonus rejected")

	bad = deep_copy(good)
	bad["solution"] = [[0, "checkout", 0]]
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

	# A valid-looking solution that deadlocks the market (build a shelf, no boxes left).
	var stuck_level: Dictionary = deep_copy(good)
	stuck_level["starting_money"] = 32
	stuck_level["starting_boxes"] = 0
	stuck_level["starting_shelves"] = 1
	stuck_level["shelf_base_cost"] = 25
	stuck_level["max_shelves"] = 2
	stuck_level["shelf_costs"] = [25, 32]
	stuck_level["market_upgrade_costs"] = []
	stuck_level["market_upgrade_shelves"] = 0
	stuck_level["market_upgrade_capacity"] = 0
	stuck_level["market_upgrade_queue"] = 0
	stuck_level["market_upgrade_carry"] = 0
	stuck_level["shop_ticks"] = 10
	stuck_level["goal_coins"] = 100
	stuck_level["par_ticks"] = 20
	stuck_level["solution"] = [[0, "build_shelf", 0]]
	var stuck_res := Validator.validate(stuck_level)
	check(not bool(stuck_res["ok"]), "solution that deadlocks the market rejected")
	var stuck_msg := str(stuck_res["errors"])
	check(stuck_msg.find("stuck") >= 0, "deadlock error mentions stuck: %s" % stuck_msg)


func test_sweep() -> void:
	print("== supermarket sweep: %d seeds x 6 difficulties ==" % SEEDS_PER_DIFFICULTY)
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
			if d >= 2 and not solution_has_action(lvl["solution"], "upgrade_market"):
				unupgraded += 1
		check(bad == 0, "supermarket d=%d all seeds valid (bad=%d)" % [d, bad])
		if d >= 2:
			check(unupgraded == 0, "supermarket d=%d sweep exercises market upgrade (%d missing)" % [d, unupgraded])
		print("  d=%d  par=%d..%d ticks (%.1fs..%.1fs)  total=%d ms  invalid=%d" % [
			d, min_par, max_par, min_par * 0.1, max_par * 0.1, Time.get_ticks_msec() - t0, bad])


func test_daily() -> void:
	var daily_d := int(Gen.load_config()["daily_difficulty"])
	var params := Gen.difficulty_params(daily_d)
	print("== supermarket daily (50 dates, difficulty %d) ==" % daily_d)
	for i in 50:
		var dt := "2026-%02d-%02d" % [1 + i / 28, 1 + i % 28]
		var seed_value := Daily.for_date("supermarket", dt)
		var lvl := Gen.generate(seed_value, daily_d)
		var par := int(lvl["par_ticks"])
		check(int(lvl["difficulty"]) == daily_d, "daily difficulty (%s)" % dt)
		check(par >= int(params["par_min_ticks"]) and par <= int(params["par_max_ticks"]), "daily par in window (%s)" % dt)
		check(bool(Validator.validate(lvl)["ok"]), "daily supermarket level valid (%s)" % dt)
	var locked_seed := Daily.for_date("supermarket", "2026-12-28")
	check(locked_seed == LOCKED_SEED_2026_12_28, "supermarket locked seed 2026-12-28 unchanged")
	var locked_level := Gen.generate(locked_seed, daily_d)
	check(bool(Validator.validate(locked_level)["ok"]), "locked seed level valid")
	print("  supermarket seed 2026-12-28 = %d" % locked_seed)
