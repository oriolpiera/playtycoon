extends SceneTree
## Headless tests for Bakery Tycoon rules, policy, generator and validator.
## Run: godot --headless --path . -s tests/test_bakery_generator.gd

const Gen := preload("res://games/bakery/bakery_generator.gd")
const Rules := preload("res://games/bakery/bakery_rules.gd")
const Policy := preload("res://games/bakery/bakery_policy.gd")
const Validator := preload("res://games/bakery/bakery_validator.gd")
const Registry := preload("res://core/game_registry.gd")
const Daily := preload("res://core/daily_seed.gd")

const SEEDS_PER_DIFFICULTY := 60
const LOCKED_SEED_2026_12_28 := 266878158

var _failures := 0
var _checks := 0


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_config()
	test_costs()
	test_actions()
	test_two_stage_chain()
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
		"version": 1, "game": "bakery", "seed": 7, "difficulty": 4, "tick_ms": 100,
		"starting_money": 30, "starting_ovens": 1, "starting_proof": 2, "starting_dough": 10,
		"bread_value": 10, "dough_bag_size": 10, "dough_bag_cost": 8, "dough_restock_at": 2,
		"carry_capacity": 4, "proof_ticks": 5, "bake_ticks": 4, "display_capacity": 2,
		"oven_base_cost": 25, "proof_base_cost": 20, "cost_growth": 1.25,
		"max_ovens": 2, "max_proof": 3,
		"oven_costs": [25, 32, 40, 49],
		"proof_costs": [20, 25, 32, 40, 49],
		"baker_cost": 30, "baker_ticks": 2, "packer_ticks": 2,
		"cashier_cost": 40, "cashier_ticks": 5,
		"bakery_upgrade_costs": [20, 30], "bakery_upgrade_ovens": 1,
		"bakery_upgrade_proof": 1, "bakery_upgrade_slots": 1,
		"bakery_upgrade_carry": 1,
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
	print("== bakery config ==")
	var cfg := Gen.load_config()
	check(int(cfg["max_difficulty"]) == 6, "max_difficulty 6")
	check(int(cfg["daily_difficulty"]) == 4, "daily default level 4")
	check(int(cfg["tick_ms"]) == 100, "tick_ms 100")
	check(int(cfg["starting_ovens"]) == 1, "starts with one oven")
	check(int(cfg["starting_proof"]) == 3, "starts with three proof trays")
	check(int(cfg["starting_money"]) == 30, "starts with 30 coins")
	check(int(cfg["starting_dough"]) == 10, "starts with 10 dough")
	check(int(cfg["bread_value"]) == 10, "bread value 10")
	check(int(cfg["dough_bag_size"]) == 10, "dough bag size 10")
	check(int(cfg["dough_bag_cost"]) == 8, "dough bag cost 8")
	check(int(cfg["dough_restock_at"]) == 2, "dough restock threshold 2")
	check(int(cfg["carry_capacity"]) == 4, "carry capacity 4")
	check(int(cfg["baker_ticks"]) == 2, "baker interval 2 ticks")
	check(int(cfg["packer_ticks"]) == 2, "packer interval 2 ticks")
	check(int(cfg["cashier_ticks"]) == 10, "cashier interval 10 ticks")
	check(int(cfg["bakery_upgrade_ovens"]) == 2, "bakery upgrade +2 ovens")
	check(int(cfg["bakery_upgrade_proof"]) == 2, "bakery upgrade +2 proof trays")
	check(int(cfg["bakery_upgrade_slots"]) == 2, "bakery upgrade +2 display slots")
	check(int(cfg["bakery_upgrade_carry"]) == 2, "bakery upgrade +2 carry")
	check((cfg["difficulties"] as Array).size() == 6, "6 difficulty rows")
	for d in range(1, 7):
		var params := Gen.difficulty_params(d)
		check(int(params["level"]) == d, "params %d level" % d)
		check(int(params["goal_coins"]) % 10 == 0, "d=%d goal multiple of 10" % d)
		check(int(params["par_min_ticks"]) < int(params["par_max_ticks"]), "d=%d par window ordered" % d)
		check((params["bakery_upgrade_costs"] as Array).size() == 2, "d=%d two bakery upgrade tiers" % d)
		var upgrades: Array = params["bakery_upgrade_costs"]
		check(int(upgrades[0]) > 0 and int(upgrades[1]) > int(upgrades[0]), "d=%d bakery costs increasing" % d)
		check(int(params["max_ovens"]) >= int(params["starting_ovens"]) + 1, "d=%d room to buy ovens" % d)
		check(int(params["max_proof"]) >= int(params["starting_proof"]) + 1, "d=%d room to buy proof trays" % d)
		check(int(params["proof_ticks"]) > 0 and int(params["bake_ticks"]) > 0, "d=%d timers positive" % d)
	check(int(Gen.difficulty_params(1)["goal_coins"]) == 100, "row 1 goal 100")
	check(int(Gen.difficulty_params(6)["goal_coins"]) == 6000, "row 6 goal 6000")
	check(Gen.difficulty_params(0)["level"] == 1 and Gen.difficulty_params(99)["level"] == 6, "difficulty clamps")
	check(Registry.title("bakery") == "BAKERY TYCOON", "registry title")
	check(Registry.has_game("bakery"), "registry has bakery")
	check(ResourceLoader.exists(Registry.scene_path("bakery")), "bakery scene exists")
	check(Registry.resolve_difficulty("bakery", "daily", 0) == 4, "registry daily default")
	check(Registry.practice_difficulty("bakery") == 3, "practice default one notch lower")
	check(Registry.resolve_difficulty("bakery", "practice", 0) == 3, "registry practice default")
	check(Registry.max_difficulty("bakery") == 6, "registry max difficulty")


func test_costs() -> void:
	print("== bakery costs ==")
	var expected_oven_28 := [28, 35, 44, 55, 69, 86, 107, 134, 167, 209, 261]
	for n in expected_oven_28.size():
		check(Rules.oven_cost(28, n) == int(expected_oven_28[n]), "oven_cost(28, %d) == %d" % [n, expected_oven_28[n]])
	var expected_proof_20 := [20, 25, 32, 40, 49, 62, 77, 96, 120]
	for n in expected_proof_20.size():
		check(Rules.proof_cost(20, n) == int(expected_proof_20[n]), "proof_cost(20, %d) == %d" % [n, expected_proof_20[n]])
	check(Rules.oven_cost(28, 0) == 28 and Rules.proof_cost(20, 0) == 20, "first purchase costs base cost")
	check(Rules.oven_cost(32, 13) == 583, "oven_cost(32, 13) == 583")
	for n in range(1, 16):
		check(Rules.oven_cost(28, n) > Rules.oven_cost(28, n - 1), "oven_cost increases at %d" % n)
		check(Rules.proof_cost(20, n) > Rules.proof_cost(20, n - 1), "proof_cost increases at %d" % n)


func test_actions() -> void:
	print("== bakery actions ==")
	var level := make_level()
	var state := Rules.new_state(level)
	check(int(state["tick"]) == 0, "initial tick")
	check(int(state["money"]) == 30, "initial money")
	check(int(state["earned"]) == 0, "initial earned")
	check(int(state["dough"]) == 10, "initial dough")
	check(int(state["proof_slots"]) == 2, "initial proof slots")
	check((state["proof_timers"] as Array) == [0, 0], "initial proof timers empty")
	check((state["proofed"] as Array).is_empty(), "initial proofed empty")
	check(int(state["ovens"]) == 1, "initial ovens")
	check((state["oven_timers"] as Array) == [0], "initial oven timers free")
	check((state["baked"] as Array).is_empty(), "initial baked empty")
	check(int(state["baskets"]) == 0, "initial baskets empty")
	check(int(state["bakery_level"]) == 0, "initial bakery level")
	check(not bool(state["baker_hired"]) and not bool(state["packer_hired"]) and not bool(state["cashier_hired"]), "nobody hired")

	# prep_tray fills free proof slots in order and consumes dough.
	var s1 := Rules.new_state(level)
	check(Rules.apply_action(level, s1, "prep_tray"), "prep first tray")
	check(int(s1["dough"]) == 9 and int(s1["trays_prepped"]) == 1, "prep consumes one dough")
	check((s1["proof_timers"] as Array) == [5, 0], "prep sets first proof timer")
	check(Rules.apply_action(level, s1, "prep_tray"), "prep second tray")
	check((s1["proof_timers"] as Array) == [5, 5], "prep sets second proof timer")
	check(not Rules.apply_action(level, s1, "prep_tray"), "prep rejected when proof full")
	var s1b := Rules.new_state(level)
	s1b["dough"] = 0
	check(not Rules.apply_action(level, s1b, "prep_tray"), "prep rejected with no dough")

	# move_to_oven needs a proofed tray and a free oven.
	var s2 := Rules.new_state(level)
	check(not Rules.apply_action(level, s2, "move_to_oven"), "move_to_oven rejected with nothing proofed")
	s2["proofed"] = [0]
	check(Rules.apply_action(level, s2, "move_to_oven"), "move_to_oven with proofed tray")
	check((s2["proofed"] as Array).is_empty(), "proofed slot consumed")
	check(int((s2["proof_timers"] as Array)[0]) == 0, "proof slot cleared")
	check(int((s2["oven_timers"] as Array)[0]) == 4, "oven timer started")
	check(int(s2["trays_moved"]) == 1, "trays_moved stat")
	s2["proofed"] = [1]
	check(not Rules.apply_action(level, s2, "move_to_oven"), "move_to_oven rejected when oven busy")

	# collect_bread moves baked loaves into display capacity.
	var s3 := Rules.new_state(level)
	check(not Rules.apply_action(level, s3, "collect_bread"), "collect_bread rejected when nothing baked")
	s3["baked"] = [0]
	check(Rules.apply_action(level, s3, "collect_bread"), "collect_bread with baked loaf")
	check(int(s3["baskets"]) == 1 and int(s3["loaves_collected"]) == 1, "baskets incremented")
	check((s3["baked"] as Array).is_empty() and int((s3["oven_timers"] as Array)[0]) == 0, "oven cleared after collect")
	s3["baked"] = [0]
	check(Rules.apply_action(level, s3, "collect_bread"), "collect second loaf up to capacity")
	check(int(s3["baskets"]) == 2, "baskets at display capacity")
	s3["baked"] = [0]
	check(not Rules.apply_action(level, s3, "collect_bread"), "collect_bread rejected when display full")

	# sell converts all baskets into coins.
	var s4 := Rules.new_state(level)
	check(not Rules.apply_action(level, s4, "sell"), "sell rejected empty")
	s4["baskets"] = 2
	check(Rules.apply_action(level, s4, "sell"), "sell baskets")
	check(int(s4["money"]) == 50 and int(s4["earned"]) == 20, "sell pays bread_value each")
	check(int(s4["bread_sold"]) == 2 and int(s4["baskets"]) == 0, "sell empties baskets and counts sold")

	# buy_dough.
	var s5 := Rules.new_state(level)
	s5["money"] = 8
	check(Rules.apply_action(level, s5, "buy_dough"), "buy_dough with exact coins")
	check(int(s5["money"]) == 0 and int(s5["dough"]) == 20 and int(s5["dough_batches_bought"]) == 1, "buy_dough effect")
	s5["money"] = 7
	check(not Rules.apply_action(level, s5, "buy_dough"), "buy_dough rejected when broke")

	# buy_oven prices grow and respect cap / upgrades.
	var s6 := Rules.new_state(level)
	s6["money"] = 1000
	check(Rules.next_oven_cost(level, s6) == 32, "next oven cost at 1 owned")
	check(Rules.apply_action(level, s6, "buy_oven"), "buy second oven")
	check(int(s6["money"]) == 968 and int(s6["ovens"]) == 2, "second oven cost 32")
	check((s6["oven_timers"] as Array) == [0, 0], "new oven starts free")
	check(int(s6["ovens_bought"]) == 1, "ovens_bought stat")
	check(not Rules.apply_action(level, s6, "buy_oven"), "oven cap at base level")
	check(Rules.next_oven_cost(level, s6) == -1, "no next oven at cap")
	s6["bakery_level"] = 1
	check(Rules.next_oven_cost(level, s6) == 40, "next oven cost after bakery upgrade")
	check(Rules.apply_action(level, s6, "buy_oven"), "buy third oven with upgraded bakery")
	check(int(s6["money"]) == 928 and int(s6["ovens"]) == 3, "third oven cost 40")
	s6["bakery_level"] = 2
	check(Rules.apply_action(level, s6, "buy_oven"), "buy fourth oven at max bakery")
	check(int(s6["money"]) == 879 and int(s6["ovens"]) == 4, "fourth oven cost 49")
	check(not Rules.apply_action(level, s6, "buy_oven"), "no more ovens at total cap")
	var s6b := Rules.new_state(level)
	s6b["money"] = 31
	check(not Rules.apply_action(level, s6b, "buy_oven"), "buy_oven rejected when one coin short")

	# buy_proof prices grow and respect cap / upgrades.
	var s7 := Rules.new_state(level)
	s7["money"] = 1000
	check(Rules.next_proof_cost(level, s7) == 32, "next proof cost at 2 owned")
	check(Rules.apply_action(level, s7, "buy_proof"), "buy third proof slot")
	check(int(s7["money"]) == 968 and int(s7["proof_slots"]) == 3, "third proof cost 32")
	check((s7["proof_timers"] as Array) == [0, 0, 0], "new proof slot starts empty")
	check(int(s7["proof_bought"]) == 1, "proof_bought stat")
	check(not Rules.apply_action(level, s7, "buy_proof"), "proof cap at base level")
	check(Rules.next_proof_cost(level, s7) == -1, "no next proof at cap")
	s7["bakery_level"] = 1
	check(Rules.next_proof_cost(level, s7) == 40, "next proof cost after upgrade")
	check(Rules.apply_action(level, s7, "buy_proof"), "buy fourth proof slot")
	check(int(s7["money"]) == 928 and int(s7["proof_slots"]) == 4, "fourth proof cost 40")
	s7["bakery_level"] = 2
	check(Rules.apply_action(level, s7, "buy_proof"), "buy fifth proof slot")
	check(int(s7["money"]) == 879 and int(s7["proof_slots"]) == 5, "fifth proof cost 49")
	check(not Rules.apply_action(level, s7, "buy_proof"), "no more proof slots at total cap")

	# upgrade_bakery costs, tiers and bonuses.
	var s8 := Rules.new_state(level)
	s8["money"] = 50
	check(Rules.next_bakery_upgrade_cost(level, s8) == 20, "first bakery upgrade costs 20")
	check(Rules.display_capacity(level, s8) == 2, "base display capacity")
	check(Rules.max_ovens(level, s8) == 2 and Rules.max_proof(level, s8) == 3, "base caps")
	check(Rules.apply_action(level, s8, "upgrade_bakery"), "first bakery upgrade")
	check(int(s8["money"]) == 30 and int(s8["bakery_level"]) == 1, "bakery level 1")
	check(Rules.display_capacity(level, s8) == 3, "display capacity +1")
	check(Rules.max_ovens(level, s8) == 3 and Rules.max_proof(level, s8) == 4, "caps +1 each")
	check(Rules.next_bakery_upgrade_cost(level, s8) == 30, "second bakery upgrade costs 30")
	check(Rules.apply_action(level, s8, "upgrade_bakery"), "second bakery upgrade")
	check(int(s8["money"]) == 0 and int(s8["bakery_level"]) == 2, "bakery level 2")
	check(Rules.display_capacity(level, s8) == 4, "display capacity level 2")
	check(not Rules.apply_action(level, s8, "upgrade_bakery"), "no bakery upgrade beyond final tier")
	check(Rules.next_bakery_upgrade_cost(level, s8) == -1, "no upgrade cost at max")
	var s8b := Rules.new_state(level)
	s8b["money"] = 19
	check(not Rules.apply_action(level, s8b, "upgrade_bakery"), "upgrade rejected when short")

	# hire_baker / hire_packer / hire_cashier.
	var s9 := Rules.new_state(level)
	s9["money"] = 200
	check(Rules.packer_cost(level) == 40, "packer cost derived round5(1.4*baker)")
	check(Rules.apply_action(level, s9, "hire_baker"), "hire baker")
	check(int(s9["money"]) == 170 and bool(s9["baker_hired"]) and int(s9["baker_timer"]) == 2, "baker hired with timer")
	check(not Rules.apply_action(level, s9, "hire_baker"), "cannot hire baker twice")
	check(Rules.apply_action(level, s9, "hire_packer"), "hire packer")
	check(int(s9["money"]) == 130 and bool(s9["packer_hired"]) and int(s9["packer_timer"]) == 2, "packer hired with timer")
	check(not Rules.apply_action(level, s9, "hire_packer"), "cannot hire packer twice")
	check(Rules.apply_action(level, s9, "hire_cashier"), "hire cashier")
	check(int(s9["money"]) == 90 and bool(s9["cashier_hired"]) and int(s9["cashier_timer"]) == 5, "cashier hired with timer")
	check(not Rules.apply_action(level, s9, "hire_cashier"), "cannot hire cashier twice")
	var s9b := Rules.new_state(level)
	s9b["money"] = 29
	check(not Rules.apply_action(level, s9b, "hire_baker"), "baker rejected when short")
	s9b["money"] = 39
	check(not Rules.apply_action(level, s9b, "hire_packer"), "packer rejected when short")
	s9b["money"] = 39
	check(not Rules.apply_action(level, s9b, "hire_cashier"), "cashier rejected when short")

	# Invalid actions are strict no-ops.
	var s10 := Rules.new_state(level)
	s10["money"] = 7
	s10["dough"] = 0
	s10["proofed"] = [0]
	s10["proof_timers"] = [0, 5]
	s10["oven_timers"] = [5]
	var before := JSON.stringify(s10)
	check(not Rules.apply_action(level, s10, "prep_tray"), "prep rejected when no free slot")
	check(not Rules.apply_action(level, s10, "move_to_oven"), "move_to_oven rejected when oven busy")
	check(not Rules.apply_action(level, s10, "collect_bread"), "collect_bread rejected when nothing baked")
	check(not Rules.apply_action(level, s10, "sell"), "sell rejected empty")
	check(not Rules.apply_action(level, s10, "buy_dough"), "buy_dough rejected short")
	check(not Rules.apply_action(level, s10, "buy_oven"), "buy_oven rejected short")
	check(not Rules.apply_action(level, s10, "buy_proof"), "buy_proof rejected short")
	check(not Rules.apply_action(level, s10, "upgrade_bakery"), "upgrade_bakery rejected short")
	check(not Rules.apply_action(level, s10, "hire_baker"), "hire_baker rejected short")
	check(not Rules.apply_action(level, s10, "hire_packer"), "hire_packer rejected short")
	check(not Rules.apply_action(level, s10, "hire_cashier"), "hire_cashier rejected short")
	check(not Rules.apply_action(level, s10, "dance"), "unknown action rejected")
	check(JSON.stringify(s10) == before, "invalid actions do not mutate state")

	# clone_state is deep.
	var s11 := Rules.new_state(level)
	s11["proofed"] = [0]
	s11["baked"] = [0]
	var cl := Rules.clone_state(s11)
	(cl["proofed"] as Array).append(1)
	(cl["baked"] as Array).append(1)
	(cl["proof_timers"] as Array)[0] = 9
	(cl["oven_timers"] as Array)[0] = 9
	check((s11["proofed"] as Array) == [0] and (s11["baked"] as Array) == [0], "clone_state copies slot arrays")
	check((s11["proof_timers"] as Array)[0] == 0 and (s11["oven_timers"] as Array)[0] == 0, "clone_state copies timers")


func test_two_stage_chain() -> void:
	print("== bakery two-stage prodution ==")
	var level := make_level({"proof_ticks": 3, "bake_ticks": 2, "starting_dough": 10})
	var s := Rules.new_state(level)
	# Prep 2 trays at tick 0 and 1; proofing takes 3 ticks after each prep.
	Rules.step(level, s, [["prep_tray", 0], ["prep_tray", 0]])
	check(int(s["tick"]) == 1, "tick advances")
	check((s["proof_timers"] as Array) == [2, 2], "both trays ticking in parallel")
	Rules.step(level, s)
	check((s["proof_timers"] as Array) == [1, 1] and (s["proofed"] as Array).is_empty(), "not proofed early")
	Rules.step(level, s)
	check((s["proof_timers"] as Array) == [0, 0], "timers hit zero")
	check((s["proofed"] as Array) == [0, 1], "proofed slots filled")
	# One oven: move one proofed tray, second waits.
	Rules.step(level, s, [["move_to_oven", 0]])
	check((s["proofed"] as Array) == [1], "one proofed tray moved, one waits")
	check(int((s["oven_timers"] as Array)[0]) == 1, "oven bake timer started and decremented on tick")
	check(not Rules.apply_action(level, s, "move_to_oven"), "waiting tray blocked while oven busy")
	Rules.step(level, s)
	check((s["baked"] as Array) == [0] and int(s["loaves_baked"]) == 1, "loaf baked after bake_ticks")
	check(int((s["oven_timers"] as Array)[0]) == 0, "oven timer zero once baked")
	# Collect into display then sell.
	Rules.step(level, s, [["collect_bread", 0], ["sell", 0]])
	check(int(s["earned"]) == 10 and int(s["baskets"]) == 0, "baked loaf collected and sold")
	# Baked waits if display full.
	var l2 := make_level({"proof_ticks": 1, "bake_ticks": 1, "display_capacity": 1, "starting_dough": 4})
	var s2 := Rules.new_state(l2)
	Rules.step(l2, s2, [["prep_tray", 0], ["prep_tray", 0]])
	Rules.step(l2, s2)
	Rules.step(l2, s2, [["move_to_oven", 0]])
	Rules.step(l2, s2, [["collect_bread", 0]])
	check(int(s2["baskets"]) == 1, "display filled")
	Rules.step(l2, s2, [["move_to_oven", 0]])
	check((s2["proofed"] as Array).is_empty(), "second proofed tray moved")
	Rules.step(l2, s2)
	check((s2["baked"] as Array) == [0], "second loaf baked")
	check(not Rules.apply_action(l2, s2, "collect_bread"), "baked loaf waits when display full")
	Rules.step(l2, s2, [["sell", 0]])
	check(int(s2["baskets"]) == 0, "display sold")
	check(Rules.apply_action(l2, s2, "collect_bread"), "baked loaf collected after space frees")
	check(int(s2["loaves_collected"]) == 2, "loaves_collected stat")


func test_helpers() -> void:
	print("== bakery helpers ==")
	# Baker: auto-preps, moves proofed trays to ovens, and restocks dough.
	var level := make_level({"proof_ticks": 3, "bake_ticks": 2, "baker_ticks": 2})
	var s1 := Rules.new_state(level)
	s1["money"] = 100
	Rules.apply_action(level, s1, "hire_baker")
	check(int(s1["baker_timer"]) == 2, "baker timer starts at baker_ticks")
	# With a proofed tray waiting, the baker moves it before prepping another.
	s1["proofed"] = [0]
	Rules.step(level, s1)
	check(int(s1["baker_timer"]) == 1, "baker timer ticks down")
	Rules.step(level, s1)
	check((s1["proofed"] as Array).is_empty() and int((s1["oven_timers"] as Array)[0]) == 2, "baker moved proofed tray into oven")
	check(int(s1["trays_prepped"]) == 0, "baker prefers moving proofed trays")
	check(int(s1["baker_timer"]) == 2, "baker timer resets after acting")
	# Next fire: no proofed, baker preps a tray.
	Rules.step(level, s1)
	Rules.step(level, s1)
	check(int(s1["trays_prepped"]) == 1, "baker preps a tray when none proofed")
	check((s1["proof_timers"] as Array) == [3, 0], "baker filled first free proof slot")
	# Baker restocks dough when low and affordable; not without coins.
	var l2 := make_level({"proof_ticks": 50, "bake_ticks": 50, "baker_ticks": 50})
	var s2 := Rules.new_state(l2)
	s2["money"] = 20
	s2["dough"] = 2
	s2["baker_hired"] = true
	s2["baker_timer"] = 50
	Rules.step(l2, s2)
	check(int(s2["dough"]) == 12 and int(s2["money"]) == 12, "baker restocks dough at threshold")
	check(int(s2["dough_batches_bought"]) == 1, "baker restock counts a batch")
	Rules.step(l2, s2)
	check(int(s2["dough"]) == 12 and int(s2["money"]) == 12, "no restock above threshold")
	var s2b := Rules.new_state(l2)
	s2b["money"] = 7
	s2b["dough"] = 2
	s2b["baker_hired"] = true
	s2b["baker_timer"] = 50
	Rules.step(l2, s2b)
	check(int(s2b["dough"]) == 2 and int(s2b["dough_batches_bought"]) == 0, "no restock without coins")

	# Packer: moves baked loaves into display on interval, waits when display full.
	var l3 := make_level({"packer_ticks": 2, "display_capacity": 1})
	var s3 := Rules.new_state(l3)
	s3["money"] = 100
	Rules.apply_action(l3, s3, "hire_packer")
	s3["baked"] = [0]
	Rules.step(l3, s3)
	check(int(s3["packer_timer"]) == 1 and int(s3["baskets"]) == 0, "packer timer ticks down")
	Rules.step(l3, s3)
	check(int(s3["baskets"]) == 1 and (s3["baked"] as Array).is_empty(), "packer collected baked loaf")
	check(int(s3["loaves_collected"]) == 1, "packer counts collected loaves")
	check(int(s3["packer_timer"]) == 2, "packer timer resets after acting")
	# Display full: packer waits with timer 0 and acts as soon as space frees.
	var s3b := Rules.new_state(l3)
	s3b["packer_hired"] = true
	s3b["packer_timer"] = 0
	s3b["baskets"] = 1
	s3b["baked"] = [0]
	Rules.step(l3, s3b)
	check(int(s3b["baskets"]) == 1 and (s3b["baked"] as Array) == [0], "packer waits when display full")
	check(int(s3b["packer_timer"]) == 0, "packer timer stays 0 while waiting")
	Rules.step(l3, s3b, [["sell", 0]])
	check(int(s3b["baskets"]) == 1 and (s3b["baked"] as Array).is_empty(), "packer collects after sell frees display")
	check(int(s3b["packer_timer"]) == 2, "packer timer resets after waiting")

	# Cashier: sells baskets on interval and idles empty.
	var l4 := make_level({"cashier_ticks": 5, "starting_dough": 0})
	var s4 := Rules.new_state(l4)
	s4["money"] = 100
	Rules.apply_action(l4, s4, "hire_cashier")
	check(int(s4["cashier_timer"]) == 5 and int(s4["money"]) == 60, "cashier hired")
	s4["baskets"] = 2
	for _i in 4:
		Rules.step(l4, s4)
	check(int(s4["earned"]) == 0 and int(s4["baskets"]) == 2, "cashier has not acted yet")
	Rules.step(l4, s4)
	check(int(s4["earned"]) == 20 and int(s4["baskets"]) == 0, "cashier sells after cashier_ticks")
	check(int(s4["money"]) == 80 and int(s4["cashier_timer"]) == 5, "cashier proceeds and resets")
	check(int(s4["bread_sold"]) == 2, "cashier counts sold loaves")
	var s4b := Rules.new_state(l4)
	s4b["cashier_hired"] = true
	s4b["cashier_timer"] = 0
	Rules.step(l4, s4b)
	check(int(s4b["cashier_timer"]) == 0 and int(s4b["earned"]) == 0, "cashier idles on empty display")
	s4b["baskets"] = 1
	Rules.step(l4, s4b)
	check(int(s4b["earned"]) == 10 and int(s4b["baskets"]) == 0, "idle cashier sells as soon as baskets has loaves")
	check(int(s4b["cashier_timer"]) == 5, "cashier timer resets after selling")


func test_upgrade() -> void:
	print("== bakery upgrade ==")
	var level := make_level({"proof_ticks": 1, "bake_ticks": 1, "display_capacity": 1})
	var state := Rules.new_state(level)
	state["money"] = 100
	state["baskets"] = 1
	state["baked"] = [0]
	# Upgrade mid-tick grows display capacity before packer/collection later in the tick.
	Rules.step(level, state, [["upgrade_bakery", 0], ["sell", 0], ["collect_bread", 0]])
	check(int(state["bakery_level"]) == 1, "bakery upgraded during action phase")
	check(int(state["baskets"]) == 1, "collect worked into expanded display capacity")
	check(int(state["earned"]) == 10, "first basket sold")
	check(int(state["money"]) == 90, "upgrade cost paid and sale added")
	# Display capacity grows for packer too.
	var st2 := Rules.new_state(level)
	st2["bakery_level"] = 1
	st2["baskets"] = 1
	st2["baked"] = [0]
	st2["packer_hired"] = true
	st2["packer_timer"] = 0
	Rules.step(level, st2)
	check(int(st2["baskets"]) == 2, "packer uses upgraded display capacity")


func test_win_and_stuck() -> void:
	print("== bakery win & stuck ==")
	var level := make_level({"goal_coins": 100})
	var s1 := Rules.new_state(level)
	s1["earned"] = 99
	check(not Rules.is_won(level, s1), "not won below goal")
	s1["earned"] = 100
	check(Rules.is_won(level, s1), "won at goal")
	var s1b := Rules.new_state(level)
	s1b["baskets"] = 10
	Rules.step(level, s1b, [["sell", 0]])
	check(int(s1b["earned"]) == 100 and Rules.is_won(level, s1b), "sell action can win on the tick")

	# Stuck (a): ovens exist, no dough, no coin for a bag, empty pipeline.
	var s2 := Rules.new_state(level)
	s2["dough"] = 0
	s2["money"] = 7
	check(Rules.is_stuck(level, s2), "stuck: no dough and no coins for a bag")
	s2["money"] = 8
	check(not Rules.is_stuck(level, s2), "not stuck when a dough bag is affordable")
	s2["money"] = 0
	s2["dough"] = 1
	check(not Rules.is_stuck(level, s2), "not stuck while dough remains")
	s2["dough"] = 0
	s2["baskets"] = 1
	check(not Rules.is_stuck(level, s2), "not stuck with bread in baskets")
	s2["baskets"] = 0
	s2["baked"] = [0]
	check(not Rules.is_stuck(level, s2), "not stuck with a baked loaf waiting")
	s2["baked"] = []
	s2["proofed"] = [0]
	check(not Rules.is_stuck(level, s2), "not stuck with a proofed tray")
	s2["proofed"] = []
	s2["proof_timers"] = [3, 0]
	check(not Rules.is_stuck(level, s2), "not stuck with a proofing tray")
	s2["proof_timers"] = [0, 0]
	s2["oven_timers"] = [2]
	check(not Rules.is_stuck(level, s2), "not stuck with an oven baking")
	s2["oven_timers"] = [0]
	s2["earned"] = 100
	check(not Rules.is_stuck(level, s2), "won is never stuck")

	# Stuck (b): no ovens and cannot afford the first one.
	var s3 := Rules.new_state(level)
	s3["ovens"] = 0
	s3["oven_timers"] = []
	s3["dough"] = 0
	s3["money"] = 24
	check(Rules.is_stuck(level, s3), "stuck: no ovens and cannot buy one")
	s3["money"] = 25
	check(not Rules.is_stuck(level, s3), "not stuck when first oven is affordable")
	s3["money"] = 0
	s3["baskets"] = 1
	check(not Rules.is_stuck(level, s3), "not stuck when baskets can still be sold")

	# Stuck state is reached by simulation once dough and coins run out.
	var l4 := make_level({"starting_dough": 0})
	var s4 := Rules.new_state(l4)
	s4["money"] = 7
	Rules.step(l4, s4)
	check(Rules.is_stuck(l4, s4), "simulation drifts into stuck")


func test_policy() -> void:
	print("== bakery policy ==")
	# Priority order on a crafted tight state (no money for helpers/upgrades).
	var level := make_level({"max_proof": 2})
	var s1 := Rules.new_state(level)
	s1["money"] = 0
	s1["baskets"] = 1
	s1["baked"] = [0]
	s1["proofed"] = [0]
	s1["dough"] = 2
	var acts := Policy.actions_for_tick(level, s1)
	var got: Array = []
	for a in acts:
		got.append("%s:%d" % [str((a as Array)[0]), int((a as Array)[1])])
	var expected := ["sell:0", "collect_bread:0", "move_to_oven:0", "prep_tray:0", "prep_tray:0", "buy_dough:0"]
	check(got == expected, "policy priority order: %s" % str(got))
	check((s1["proofed"] as Array) == [0] and int(s1["baskets"]) == 1 and int(s1["money"]) == 0, "policy does not mutate the input state")

	# Helpers, upgrade, then ovens/proof alternation.
	var l2 := make_level({"max_proof": 2, "max_ovens": 2})
	var s2 := Rules.new_state(l2)
	s2["money"] = 500
	s2["dough"] = 10
	s2["proof_timers"] = [5, 5]
	s2["ovens"] = 2
	s2["oven_timers"] = [0, 0]
	var acts2 := Policy.actions_for_tick(l2, s2)
	var got2: Array = []
	for a in acts2:
		got2.append(str((a as Array)[0]))
	check(got2 == ["hire_baker", "hire_packer", "hire_cashier", "upgrade_bakery", "buy_oven", "buy_proof"], "policy helpers/upgrade order: %s" % str(got2))

	# Upgrade not bought while ovens/proof still have room.
	var s3 := Rules.new_state(level)
	s3["money"] = 500
	s3["proof_timers"] = [5, 5]
	var acts3 := Policy.actions_for_tick(level, s3)
	var has_up := false
	for a in acts3:
		if str((a as Array)[0]) == "upgrade_bakery":
			has_up = true
	check(not has_up, "no bakery upgrade while base caps have room")

	# End-to-end: the policy solves generated levels and uses the automation chain.
	for d in [2, 4, 6]:
		var lvl := Gen.generate(4242, d)
		var res := Policy.solve(lvl)
		check(bool(res["won"]), "d=%d policy wins" % d)
		check(int(res["par_ticks"]) == int(lvl["par_ticks"]), "d=%d policy par matches level" % d)
		check(solution_has_action(lvl["solution"], "prep_tray"), "d=%d solution preps trays" % d)
		check(solution_has_action(lvl["solution"], "move_to_oven"), "d=%d solution moves trays to ovens" % d)
		check(solution_has_action(lvl["solution"], "collect_bread"), "d=%d solution collects bread" % d)
		check(solution_has_action(lvl["solution"], "sell"), "d=%d solution sells bread" % d)
		check(solution_has_action(lvl["solution"], "hire_baker"), "d=%d solution hires the baker" % d)
		if d >= 4:
			check(solution_has_action(lvl["solution"], "hire_packer"), "d=%d solution hires the packer" % d)
			check(solution_has_action(lvl["solution"], "hire_cashier"), "d=%d solution hires the cashier" % d)
			check(solution_has_action(lvl["solution"], "upgrade_bakery"), "d=%d solution upgrades the bakery" % d)
		var final_state := replay(lvl, lvl["solution"])
		check(Rules.is_won(lvl, final_state), "d=%d replay wins" % d)
		check(not Rules.is_stuck(lvl, final_state), "d=%d replay never stuck" % d)
		if d >= 5:
			check(int(final_state["bakery_level"]) == Rules.bakery_upgrade_count(lvl), "d=%d replay finishes upgraded bakery" % d)
		elif d >= 4:
			check(int(final_state["bakery_level"]) >= 1, "d=%d replay uses at least one bakery upgrade" % d)


func test_determinism() -> void:
	print("== bakery determinism ==")
	for d in range(1, 7):
		for seed_value in [0, 1, 42, 20261228, 0x7fffffff]:
			var a := Gen.generate(seed_value, d)
			var b := Gen.generate(seed_value, d)
			check(JSON.stringify(a) == JSON.stringify(b), "same seed+difficulty identical (seed=%d d=%d)" % [seed_value, d])
	check(JSON.stringify(Gen.generate(111, 3)) != JSON.stringify(Gen.generate(112, 3)), "different seeds differ")
	check(JSON.stringify(Gen.generate(5, 0)) == JSON.stringify(Gen.generate(5, 1)), "difficulty clamped low")
	check(JSON.stringify(Gen.generate(5, 99)) == JSON.stringify(Gen.generate(5, 6)), "difficulty clamped high")


func test_invariants() -> void:
	print("== bakery invariants ==")
	for d in range(1, 7):
		var params := Gen.difficulty_params(d)
		var lvl := Gen.generate(4242, d)
		check(str(lvl["game"]) == "bakery", "d=%d game id" % d)
		check(int(lvl["version"]) == 1, "d=%d version" % d)
		check(int(lvl["seed"]) == 4242, "d=%d seed echoed" % d)
		check(int(lvl["difficulty"]) == d, "d=%d difficulty" % d)
		check(int(lvl["tick_ms"]) == 100, "d=%d tick_ms" % d)
		check(int(lvl["starting_money"]) == int(params["starting_money"]), "d=%d starting_money" % d)
		check(int(lvl["starting_ovens"]) == int(params["starting_ovens"]), "d=%d starting_ovens" % d)
		check(int(lvl["starting_proof"]) == int(params["starting_proof"]), "d=%d starting_proof" % d)
		check(int(lvl["starting_dough"]) == int(params["starting_dough"]), "d=%d starting_dough" % d)
		check(int(lvl["bread_value"]) == int(params["bread_value"]), "d=%d bread_value" % d)
		check(int(lvl["dough_bag_size"]) == int(params["dough_bag_size"]), "d=%d dough_bag_size" % d)
		check(int(lvl["dough_bag_cost"]) == int(params["dough_bag_cost"]), "d=%d dough_bag_cost" % d)
		check(int(lvl["dough_restock_at"]) == int(params["dough_restock_at"]), "d=%d dough_restock_at" % d)
		check(int(lvl["carry_capacity"]) == int(params["carry_capacity"]), "d=%d carry_capacity" % d)
		check(int(lvl["display_capacity"]) == int(params["display_capacity"]), "d=%d display_capacity" % d)
		check(int(lvl["max_ovens"]) == int(params["max_ovens"]), "d=%d max_ovens" % d)
		check(int(lvl["max_proof"]) == int(params["max_proof"]), "d=%d max_proof" % d)
		check(int(lvl["baker_ticks"]) == int(params["baker_ticks"]), "d=%d baker_ticks" % d)
		check(int(lvl["packer_ticks"]) == int(params["packer_ticks"]), "d=%d packer_ticks" % d)
		check(int(lvl["cashier_ticks"]) == int(params["cashier_ticks"]), "d=%d cashier_ticks" % d)
		check(int(lvl["bakery_upgrade_ovens"]) == int(params["bakery_upgrade_ovens"]), "d=%d upgrade_ovens" % d)
		check(int(lvl["bakery_upgrade_proof"]) == int(params["bakery_upgrade_proof"]), "d=%d upgrade_proof" % d)
		check(int(lvl["bakery_upgrade_slots"]) == int(params["bakery_upgrade_slots"]), "d=%d upgrade_slots" % d)
		check(int(lvl["bakery_upgrade_carry"]) == int(params["bakery_upgrade_carry"]), "d=%d upgrade_carry" % d)

		# Jitter stays in the documented ranges.
		var goal := int(lvl["goal_coins"])
		var base_goal := int(params["goal_coins"])
		check(goal % 10 == 0 and goal >= 50, "d=%d goal multiple of 10" % d)
		check(absf(float(goal - base_goal)) <= float(base_goal) * 0.10 + 10.0, "d=%d goal within jitter" % d)
		check(absi(int(lvl["proof_ticks"]) - int(params["proof_ticks"])) <= 2, "d=%d proof_ticks within jitter" % d)
		check(absi(int(lvl["bake_ticks"]) - int(params["bake_ticks"])) <= 2, "d=%d bake_ticks within jitter" % d)
		check(absi(int(lvl["oven_base_cost"]) - int(params["oven_base_cost"])) <= 2, "d=%d oven base cost within jitter" % d)
		check(absi(int(lvl["proof_base_cost"]) - int(params["proof_base_cost"])) <= 2, "d=%d proof base cost within jitter" % d)
		check(int(lvl["baker_cost"]) % 5 == 0 and absi(int(lvl["baker_cost"]) - int(params["baker_cost"])) <= 5, "d=%d baker cost within jitter" % d)
		check(int(lvl["cashier_cost"]) % 5 == 0 and absi(int(lvl["cashier_cost"]) - int(params["cashier_cost"])) <= 5, "d=%d cashier cost within jitter" % d)
		check(lvl["bakery_upgrade_costs"] == params["bakery_upgrade_costs"], "d=%d bakery upgrade costs from table" % d)

		# Derived tables and par window.
		var upgrades: Array = params["bakery_upgrade_costs"]
		var total_ovens := int(lvl["max_ovens"]) + upgrades.size() * int(lvl["bakery_upgrade_ovens"])
		var oven_costs: Array = lvl["oven_costs"]
		check(oven_costs.size() == total_ovens, "d=%d oven_costs length" % d)
		for n in oven_costs.size():
			check(int(oven_costs[n]) == Rules.oven_cost(int(lvl["oven_base_cost"]), n), "d=%d oven_costs[%d] formula" % [d, n])
		var total_proof := int(lvl["max_proof"]) + upgrades.size() * int(lvl["bakery_upgrade_proof"])
		var proof_costs: Array = lvl["proof_costs"]
		check(proof_costs.size() == total_proof, "d=%d proof_costs length" % d)
		for n in proof_costs.size():
			check(int(proof_costs[n]) == Rules.proof_cost(int(lvl["proof_base_cost"]), n), "d=%d proof_costs[%d] formula" % [d, n])
		check(absf(float(lvl["cost_growth"]) - 1.25) < 0.0001, "d=%d cost growth 1.25" % d)
		var par := int(lvl["par_ticks"])
		check(par >= int(params["par_min_ticks"]) and par <= int(params["par_max_ticks"]), "d=%d par inside window (%d)" % [d, par])
		check((lvl["solution"] as Array).size() > 0, "d=%d solution non-empty" % d)
		check(bool(Validator.validate(lvl)["ok"]), "d=%d level validates" % d)

	# Per-seed jitter really varies.
	var goals := {}
	var baker_costs := {}
	for i in 20:
		var lvl2 := Gen.generate(1000 + i, 4)
		goals[int(lvl2["goal_coins"])] = true
		baker_costs[int(lvl2["baker_cost"])] = true
	check(goals.size() > 3, "goal jitters across seeds (%d values)" % goals.size())
	check(baker_costs.size() > 1, "baker cost jitters across seeds")


func test_rejects_bad_levels() -> void:
	print("== bakery validator negatives ==")
	var good := Gen.generate(4242, 4)
	check(bool(Validator.validate(good)["ok"]), "generated level is valid")

	var bad: Dictionary = deep_copy(good)
	bad["game"] = "farm"
	check(not bool(Validator.validate(bad)["ok"]), "wrong game id rejected")

	bad = deep_copy(good)
	bad.erase("proof_ticks")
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
	bad["proof_ticks"] = 0
	check(not bool(Validator.validate(bad)["ok"]), "zero proof_ticks rejected")

	bad = deep_copy(good)
	bad["bake_ticks"] = 0
	check(not bool(Validator.validate(bad)["ok"]), "zero bake_ticks rejected")

	var bad_ovens: Array = (deep_copy(good["oven_costs"]) as Array)
	bad_ovens[1] = int(bad_ovens[1]) + 1
	bad = deep_copy(good)
	bad["oven_costs"] = bad_ovens
	check(not bool(Validator.validate(bad)["ok"]), "oven_costs off formula rejected")

	bad = deep_copy(good)
	(bad["oven_costs"] as Array).append(999)
	check(not bool(Validator.validate(bad)["ok"]), "oven_costs wrong length rejected")

	var bad_proof: Array = (deep_copy(good["proof_costs"]) as Array)
	bad_proof[2] = int(bad_proof[2]) + 1
	bad = deep_copy(good)
	bad["proof_costs"] = bad_proof
	check(not bool(Validator.validate(bad)["ok"]), "proof_costs off formula rejected")

	bad = deep_copy(good)
	(bad["proof_costs"] as Array).append(999)
	check(not bool(Validator.validate(bad)["ok"]), "proof_costs wrong length rejected")

	bad = deep_copy(good)
	bad["bakery_upgrade_costs"] = [190, 100]
	check(not bool(Validator.validate(bad)["ok"]), "bakery upgrade costs not increasing rejected")

	bad = deep_copy(good)
	bad["bakery_upgrade_slots"] = -1
	check(not bool(Validator.validate(bad)["ok"]), "negative upgrade bonus rejected")

	bad = deep_copy(good)
	bad["max_ovens"] = 50
	bad["oven_costs"] = []
	check(not bool(Validator.validate(bad)["ok"]), "oversized bakery rejected")

	bad = deep_copy(good)
	bad["solution"] = [[0, "collect_bread", 0]]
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

	# A valid-looking solution that deadlocks the bakery (buy the first oven
	# with the last coins and no dough left to feed it).
	var stuck_level: Dictionary = make_level({
		"starting_money": 25, "starting_ovens": 0, "starting_dough": 0,
		"goal_coins": 100, "par_ticks": 10, "solution": [[0, "buy_oven", 0]],
	})
	var stuck_res := Validator.validate(stuck_level)
	check(not bool(stuck_res["ok"]), "solution that deadlocks the bakery rejected")
	var stuck_msg := str(stuck_res["errors"])
	check(stuck_msg.find("stuck") >= 0, "deadlock error mentions stuck: %s" % stuck_msg)


func test_sweep() -> void:
	print("== bakery sweep: %d seeds x 6 difficulties ==" % SEEDS_PER_DIFFICULTY)
	for d in range(1, 7):
		var t0 := Time.get_ticks_msec()
		var bad := 0
		var no_upgrade := 0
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
			if d >= 4 and not solution_has_action(lvl["solution"], "upgrade_bakery"):
				no_upgrade += 1
			if d >= 4:
				if not solution_has_action(lvl["solution"], "hire_baker") \
						or not solution_has_action(lvl["solution"], "hire_packer") \
						or not solution_has_action(lvl["solution"], "hire_cashier"):
					missing_helpers += 1
		check(bad == 0, "bakery d=%d all seeds valid (bad=%d)" % [d, bad])
		if d >= 4:
			check(no_upgrade == 0, "bakery d=%d sweep exercises bakery upgrade (%d missing)" % [d, no_upgrade])
			check(missing_helpers == 0, "bakery d=%d sweep exercises all helpers (%d missing)" % [d, missing_helpers])
		print("  d=%d  par=%d..%d ticks (%.1fs..%.1fs)  total=%d ms  invalid=%d" % [
			d, min_par, max_par, min_par * 0.1, max_par * 0.1, Time.get_ticks_msec() - t0, bad])


func test_daily() -> void:
	var daily_d := int(Gen.load_config()["daily_difficulty"])
	var params := Gen.difficulty_params(daily_d)
	print("== bakery daily (50 dates, difficulty %d) ==" % daily_d)
	for i in 50:
		var dt := "2026-%02d-%02d" % [1 + i / 28, 1 + i % 28]
		var seed_value := Daily.for_date("bakery", dt)
		var lvl := Gen.generate(seed_value, daily_d)
		var par := int(lvl["par_ticks"])
		check(int(lvl["difficulty"]) == daily_d, "daily difficulty (%s)" % dt)
		check(par >= int(params["par_min_ticks"]) and par <= int(params["par_max_ticks"]), "daily par in window (%s)" % dt)
		check(bool(Validator.validate(lvl)["ok"]), "daily bakery level valid (%s)" % dt)
	var locked_seed := Daily.for_date("bakery", "2026-12-28")
	check(locked_seed == LOCKED_SEED_2026_12_28, "bakery locked seed 2026-12-28 unchanged")
	print("  bakery seed 2026-12-28 = %d" % locked_seed)
