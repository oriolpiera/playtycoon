extends SceneTree
## Headless tests for Hotel Tycoon rules, policy, generator and validator.
## Run: godot --headless --path . -s tests/test_hotel_generator.gd

const Gen := preload("res://games/hotel/hotel_generator.gd")
const Rules := preload("res://games/hotel/hotel_rules.gd")
const Policy := preload("res://games/hotel/hotel_policy.gd")
const Validator := preload("res://games/hotel/hotel_validator.gd")
const Registry := preload("res://core/game_registry.gd")
const Daily := preload("res://core/daily_seed.gd")

const SEEDS_PER_DIFFICULTY := 60
const LOCKED_SEED_2026_12_28 := 1983233772

var _failures := 0
var _checks := 0


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	test_config()
	test_room_costs()
	test_actions()
	test_laying()
	test_housekeeper_and_receptionist()
	test_hotel_upgrade()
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
		"version": 1, "game": "hotel", "seed": 7, "difficulty": 4, "tick_ms": 100,
		"starting_money": 30, "starting_rooms": 1, "starting_supplies": 10,
		"room_rate": 10, "supplies_bag_size": 10, "supplies_bag_cost": 8, "supplies_restock_at": 2,
		"key_capacity": 4, "clean_ticks": 10, "ready_capacity": 2,
		"room_base_cost": 25, "room_cost_growth": 1.25,
		"max_rooms": 2,
		"room_costs": [25, 32, 40, 49],
		"housekeeper_cost": 30, "housekeeper_ticks": 2,
		"receptionist_cost": 40, "receptionist_ticks": 5,
		"hotel_upgrade_costs": [20, 30], "hotel_upgrade_rooms": 1,
		"hotel_upgrade_slots": 1, "hotel_upgrade_keys": 1,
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
	print("== hotel config ==")
	var cfg := Gen.load_config()
	check(int(cfg["max_difficulty"]) == 6, "max_difficulty 6")
	check(int(cfg["daily_difficulty"]) == 4, "daily default level 4")
	check(int(cfg["tick_ms"]) == 100, "tick_ms 100")
	check(int(cfg["starting_rooms"]) == 2, "starts with two rooms")
	check(int(cfg["starting_money"]) == 30, "starts with 30 coins")
	check(int(cfg["starting_supplies"]) == 10, "starts with 10 supplies")
	check(int(cfg["room_rate"]) == 10, "room value 10")
	check(int(cfg["supplies_bag_size"]) == 10, "supplies bag size 10")
	check(int(cfg["supplies_bag_cost"]) == 8, "supplies bag cost 8")
	check(int(cfg["supplies_restock_at"]) == 2, "supplies restock threshold 2")
	check(int(cfg["key_capacity"]) == 6, "keys capacity 6")
	check(int(cfg["housekeeper_ticks"]) == 2, "housekeeper interval 2 ticks")
	check(int(cfg["receptionist_ticks"]) == 10, "receptionist interval 10 ticks")
	check(int(cfg["hotel_upgrade_rooms"]) == 2, "hotel upgrade +2 rooms")
	check(int(cfg["hotel_upgrade_slots"]) == 2, "hotel upgrade +2 ready_rooms slots")
	check(int(cfg["hotel_upgrade_keys"]) == 2, "hotel upgrade +2 keys sockets")
	check((cfg["difficulties"] as Array).size() == 6, "6 difficulty rows")
	for d in range(1, 7):
		var params := Gen.difficulty_params(d)
		check(int(params["level"]) == d, "params %d level" % d)
		check(int(params["goal_coins"]) % 10 == 0, "d=%d goal multiple of 10" % d)
		check(int(params["par_min_ticks"]) < int(params["par_max_ticks"]), "d=%d par window ordered" % d)
		check((params["hotel_upgrade_costs"] as Array).size() == 2, "d=%d two hotel upgrade tiers" % d)
		var upgrades: Array = params["hotel_upgrade_costs"]
		check(int(upgrades[0]) > 0 and int(upgrades[1]) > int(upgrades[0]), "d=%d hotel costs increasing" % d)
		check(int(params["max_rooms"]) >= int(params["starting_rooms"]) + 1, "d=%d room to buy rooms" % d)
	check(int(Gen.difficulty_params(1)["goal_coins"]) == 100, "row 1 goal 100")
	check(int(Gen.difficulty_params(6)["goal_coins"]) == 6000, "row 6 goal 6000")
	check(Gen.difficulty_params(0)["level"] == 1 and Gen.difficulty_params(99)["level"] == 6, "difficulty clamps")
	check(Registry.title("hotel") == "HOTEL TYCOON", "registry title")
	check(Registry.has_game("hotel"), "registry has hotel")
	check(ResourceLoader.exists(Registry.scene_path("hotel")), "hotel scene exists")
	check(Registry.resolve_difficulty("hotel", "daily", 0) == 4, "registry daily default")
	check(Registry.practice_difficulty("hotel") == 3, "practice default one notch lower")
	check(Registry.resolve_difficulty("hotel", "practice", 0) == 3, "registry practice default")
	check(Registry.max_difficulty("hotel") == 6, "registry max difficulty")


func test_room_costs() -> void:
	print("== hotel room costs ==")
	var expected_28 := [28, 35, 44, 55, 69, 86, 107, 134, 167, 209, 261]
	for n in expected_28.size():
		check(Rules.room_cost(28, n) == int(expected_28[n]), "room_cost(28, %d) == %d" % [n, expected_28[n]])
	var expected_25 := [25, 32, 40, 49, 62]
	for n in expected_25.size():
		check(Rules.room_cost(25, n) == int(expected_25[n]), "room_cost(25, %d) == %d" % [n, expected_25[n]])
	check(Rules.room_cost(32, 13) == 583, "room_cost(32, 13) == 583")
	check(Rules.room_cost(28, 0) == 28, "first room costs base cost")
	for n in range(1, 16):
		check(Rules.room_cost(28, n) > Rules.room_cost(28, n - 1), "room_cost increases at %d" % n)


func test_actions() -> void:
	print("== hotel actions ==")
	var level := make_level()
	var state := Rules.new_state(level)
	check(int(state["tick"]) == 0, "initial tick")
	check(int(state["money"]) == 30, "initial money")
	check(int(state["earned"]) == 0, "initial earned")
	check(int(state["rooms"]) == 1, "initial rooms")
	check((state["clean_timers"] as Array) == [10], "initial prepare timers")
	check(int(state["supplies"]) == 10, "initial supplies")
	check((state["ready_rooms"] as Array).is_empty(), "initial ready_rooms empty")
	check(int(state["keys"]) == 0, "initial keys empty")
	check(int(state["hotel_level"]) == 0, "initial hotel level")
	check(not bool(state["housekeeper_hired"]) and not bool(state["receptionist_hired"]), "nobody hired")

	# collect + rent_room.
	var s1 := Rules.new_state(level)
	s1["ready_rooms"] = [0, 1]
	check(Rules.apply_action(level, s1, "collect", 0), "collect slot 0")
	check((s1["ready_rooms"] as Array) == [1], "slot 0 removed")
	check(int(s1["keys"]) == 1 and int(s1["keys_collected"]) == 1, "keys incremented")
	check(Rules.apply_action(level, s1, "collect", 1), "collect slot 1")
	check(int(s1["keys"]) == 2 and int(s1["keys_collected"]) == 2, "keys 2")
	check(not Rules.apply_action(level, s1, "collect", 0), "collect empty slot rejected")
	check(not Rules.apply_action(level, s1, "collect", 7), "collect out-of-range slot rejected")
	check(Rules.apply_action(level, s1, "rent_room"), "rent_room keys")
	check(int(s1["money"]) == 50, "rent_room adds money")
	check(int(s1["earned"]) == 20, "rent_room adds earned")
	check(int(s1["keys"]) == 0 and int(s1["rooms_rented"]) == 2, "keys emptied")
	check(not Rules.apply_action(level, s1, "rent_room"), "rent_room empty keys rejected")

	# keys capacity (base 4, +1 per hotel level).
	var s2 := Rules.new_state(level)
	s2["keys"] = 4
	s2["ready_rooms"] = [0]
	check(not Rules.apply_action(level, s2, "collect", 0), "collect rejected when keys full")
	s2["hotel_level"] = 1
	check(Rules.apply_action(level, s2, "collect", 0), "collect allowed after hotel upgrade")
	check(int(s2["keys"]) == 5, "keys exceeds base cap with upgraded hotel")

	# buy_supplies.
	var s3 := Rules.new_state(level)
	s3["money"] = 8
	check(Rules.apply_action(level, s3, "buy_supplies"), "buy_supplies with exact coins")
	check(int(s3["money"]) == 0 and int(s3["supplies"]) == 20 and int(s3["supplies_batches_bought"]) == 1, "buy_supplies effect")
	s3["money"] = 7
	check(not Rules.apply_action(level, s3, "buy_supplies"), "buy_supplies rejected when broke")
	s3["money"] = 100
	check(Rules.apply_action(level, s3, "buy_supplies"), "buy_supplies with spare coins")
	check(int(s3["supplies"]) == 30 and int(s3["money"]) == 92, "supplies stacks without cap")

	# build_room prices grow and respect the hotel cap / upgrades.
	var s4 := Rules.new_state(level)
	s4["money"] = 1000
	check(Rules.next_room_cost(level, s4) == 32, "next room cost at 1 owned")
	check(Rules.apply_action(level, s4, "build_room"), "buy second room")
	check(int(s4["money"]) == 968 and int(s4["rooms"]) == 2, "second room cost 32")
	check((s4["clean_timers"] as Array) == [10, 10], "new room starts with full timer")
	check(int(s4["rooms_built"]) == 1, "rooms_built stat")
	check(not Rules.apply_action(level, s4, "build_room"), "hotel full at base capacity")
	check(Rules.next_room_cost(level, s4) == -1, "no next room when hotel full")
	s4["hotel_level"] = 1
	check(Rules.next_room_cost(level, s4) == 40, "next room after hotel upgrade costs 40")
	check(Rules.apply_action(level, s4, "build_room"), "buy third room with upgraded hotel")
	check(int(s4["money"]) == 928 and int(s4["rooms"]) == 3, "third room cost 40")
	s4["hotel_level"] = 2
	check(Rules.apply_action(level, s4, "build_room"), "buy fourth room at max hotel")
	check(int(s4["money"]) == 879 and int(s4["rooms"]) == 4, "fourth room cost 49")
	check(not Rules.apply_action(level, s4, "build_room"), "no more rooms at total cap")
	var s4b := Rules.new_state(level)
	s4b["money"] = 31
	check(not Rules.apply_action(level, s4b, "build_room"), "build_room rejected when one coin short")

	# upgrade_hotel: cost, tiers, caps.
	var s5 := Rules.new_state(level)
	s5["money"] = 50
	check(Rules.next_hotel_upgrade_cost(level, s5) == 20, "first hotel upgrade costs 20")
	check(Rules.apply_action(level, s5, "upgrade_hotel"), "first hotel upgrade")
	check(int(s5["money"]) == 30 and int(s5["hotel_level"]) == 1, "hotel level 1")
	check(Rules.ready_slots(level, s5) == 3, "hotel slots +1")
	check(Rules.key_capacity(level, s5) == 5, "keys capacity +1")
	check(Rules.max_rooms(level, s5) == 3, "max rooms +1")
	check(Rules.next_hotel_upgrade_cost(level, s5) == 30, "second hotel upgrade costs 30")
	check(Rules.apply_action(level, s5, "upgrade_hotel"), "second hotel upgrade")
	check(int(s5["money"]) == 0 and int(s5["hotel_level"]) == 2, "hotel level 2")
	check(Rules.ready_slots(level, s5) == 4 and Rules.key_capacity(level, s5) == 6 and Rules.max_rooms(level, s5) == 4, "level 2 caps")
	check(not Rules.apply_action(level, s5, "upgrade_hotel"), "no hotel upgrade beyond final tier")
	check(Rules.next_hotel_upgrade_cost(level, s5) == -1, "no upgrade cost at max")
	var s5b := Rules.new_state(level)
	s5b["money"] = 19
	check(not Rules.apply_action(level, s5b, "upgrade_hotel"), "upgrade_hotel rejected when short")

	# hire_housekeeper / hire_receptionist.
	var s6 := Rules.new_state(level)
	s6["money"] = 100
	check(Rules.apply_action(level, s6, "hire_housekeeper"), "hire housekeeper")
	check(int(s6["money"]) == 70 and bool(s6["housekeeper_hired"]) and int(s6["housekeeper_timer"]) == 2, "housekeeper hired with timer")
	check(not Rules.apply_action(level, s6, "hire_housekeeper"), "cannot hire housekeeper twice")
	check(Rules.apply_action(level, s6, "hire_receptionist"), "hire receptionist")
	check(int(s6["money"]) == 30 and bool(s6["receptionist_hired"]) and int(s6["receptionist_timer"]) == 5, "receptionist hired with timer")
	check(not Rules.apply_action(level, s6, "hire_receptionist"), "cannot hire receptionist twice")
	var s6b := Rules.new_state(level)
	s6b["money"] = 29
	check(not Rules.apply_action(level, s6b, "hire_housekeeper"), "housekeeper rejected when short")
	s6b["money"] = 39
	check(not Rules.apply_action(level, s6b, "hire_receptionist"), "receptionist rejected when short")

	# Invalid actions are strict no-ops.
	var s7 := Rules.new_state(level)
	s7["money"] = 7
	s7["ready_rooms"] = [0]
	var before := JSON.stringify(s7)
	check(not Rules.apply_action(level, s7, "collect", 1), "invalid collect slot")
	check(not Rules.apply_action(level, s7, "rent_room"), "invalid rent_room")
	check(not Rules.apply_action(level, s7, "buy_supplies"), "invalid buy_supplies")
	check(not Rules.apply_action(level, s7, "build_room"), "invalid build_room")
	check(not Rules.apply_action(level, s7, "upgrade_hotel"), "invalid upgrade_hotel")
	check(not Rules.apply_action(level, s7, "hire_housekeeper"), "invalid hire_housekeeper")
	check(not Rules.apply_action(level, s7, "hire_receptionist"), "invalid hire_receptionist")
	check(not Rules.apply_action(level, s7, "dance"), "unknown action rejected")
	check(JSON.stringify(s7) == before, "invalid actions do not mutate state")

	# clone_state is deep.
	var s8 := Rules.new_state(level)
	s8["ready_rooms"] = [0]
	s8["clean_timers"] = [5]
	var cl := Rules.clone_state(s8)
	(cl["ready_rooms"] as Array).append(1)
	(cl["clean_timers"] as Array).append(6)
	cl["money"] = 0
	check((s8["ready_rooms"] as Array) == [0] and s8["money"] != 0 and (s8["clean_timers"] as Array) == [5], "clone_state is deep")


func test_laying() -> void:
	print("== hotel preparing ==")
	var level := make_level()
	var state := Rules.new_state(level)
	for _i in 9:
		Rules.step(level, state)
	check(int(state["rooms_prepared"]) == 0 and (state["ready_rooms"] as Array).is_empty(), "no room before clean_ticks")
	Rules.step(level, state)
	check(int(state["tick"]) == 10, "tick 10")
	check(int(state["rooms_prepared"]) == 1, "room appears exactly at tick 10")
	check((state["ready_rooms"] as Array) == [0], "room placed in lowest free slot")
	check(int(state["supplies"]) == 9, "preparing consumes one supplies")
	check((state["clean_timers"] as Array) == [10], "timer resets to clean_ticks")
	for _i in 10:
		Rules.step(level, state)
	check(int(state["tick"]) == 20 and (state["ready_rooms"] as Array) == [0, 1], "second room fills next slot")
	check(int(state["supplies"]) == 8, "second room consumes supplies")

	# Pass full: rooms wait without consuming supplies; freeing a slot resumes.
	var l2 := make_level({"clean_ticks": 1, "ready_capacity": 2})
	var s2 := Rules.new_state(l2)
	Rules.step(l2, s2)
	Rules.step(l2, s2)
	check((s2["ready_rooms"] as Array) == [0, 1] and int(s2["rooms_prepared"]) == 2, "hotel filled")
	check(int(s2["supplies"]) == 8, "two supplies consumed")
	Rules.step(l2, s2)
	check(int(s2["rooms_prepared"]) == 2 and int(s2["supplies"]) == 8, "hotel full stalls preparing without supplies cost")
	check((s2["clean_timers"] as Array) == [0], "ready room keeps timer 0")
	Rules.step(l2, s2, [["collect", 0]])
	check(int(s2["keys"]) == 1, "collected slot 0")
	check((s2["ready_rooms"] as Array) == [0, 1], "ready room lays into the freed slot")
	check(int(s2["rooms_prepared"]) == 3 and int(s2["supplies"]) == 7, "ready room lays immediately")
	check((s2["clean_timers"] as Array) == [1], "timer reset after waiting")

	# No supplies: room stays ready; buy_supplies action before preparing lets it prepare same tick.
	var l3 := make_level({"starting_supplies": 0, "clean_ticks": 1})
	var s3 := Rules.new_state(l3)
	Rules.step(l3, s3)
	check((s3["ready_rooms"] as Array).is_empty() and int(s3["rooms_prepared"]) == 0 and (s3["clean_timers"] as Array) == [0], "no supplies means no room")
	Rules.step(l3, s3, [["buy_supplies", 0]])
	check(int(s3["supplies"]) == 9 and (s3["ready_rooms"] as Array) == [0], "buy_supplies action applies before preparing")
	check(int(s3["money"]) == 22, "buy_supplies paid before preparing")

	# Ovens clean in index order when ready_rooms slots are scarce.
	var l4 := make_level({"starting_rooms": 2, "clean_ticks": 1, "ready_capacity": 1})
	var s4 := Rules.new_state(l4)
	Rules.step(l4, s4)
	check((s4["clean_timers"] as Array) == [1, 0], "first room lays, second waits")
	check((s4["ready_rooms"] as Array) == [0] and int(s4["rooms_prepared"]) == 1, "only one slot")
	Rules.step(l4, s4, [["collect", 0]])
	check((s4["clean_timers"] as Array) == [1, 0] and int(s4["rooms_prepared"]) == 2, "freed slot goes to first ready room")
	check((s4["ready_rooms"] as Array) == [0] and int(s4["supplies"]) == 8, "second room consumed one supplies")


func test_housekeeper_and_receptionist() -> void:
	print("== hotel housekeeper & receptionist ==")
	var level := make_level()
	var s1 := Rules.new_state(level)
	s1["money"] = 100
	Rules.apply_action(level, s1, "hire_housekeeper")
	check(int(s1["housekeeper_timer"]) == 2, "housekeeper timer starts at housekeeper_ticks")
	for _i in 9:
		Rules.step(level, s1)
	check(int(s1["keys"]) == 0 and (s1["ready_rooms"] as Array).is_empty(), "housekeeper idle before any room")
	Rules.step(level, s1)
	check(int(s1["rooms_prepared"]) == 1, "room prepared at tick 10")
	check(int(s1["keys"]) == 1 and (s1["ready_rooms"] as Array).is_empty(), "housekeeper collects same tick as the prepare")
	check(int(s1["housekeeper_timer"]) == 2, "housekeeper timer reset after collecting")
	check(int(s1["keys_collected"]) == 1, "keys_collected stat")

	# Hoteler waits while the keys is full, then collects once a slot frees.
	var l2 := make_level({"clean_ticks": 50})
	var s2 := Rules.new_state(l2)
	s2["housekeeper_hired"] = true
	s2["housekeeper_timer"] = 0
	s2["keys"] = 4
	s2["ready_rooms"] = [0]
	Rules.step(l2, s2)
	check(int(s2["keys"]) == 4 and (s2["ready_rooms"] as Array) == [0], "housekeeper waits when keys full")
	check(int(s2["housekeeper_timer"]) == 0, "housekeeper timer stays 0 while waiting")
	Rules.step(l2, s2, [["rent_room", 0]])
	check(int(s2["keys"]) == 1 and (s2["ready_rooms"] as Array).is_empty(), "housekeeper collects after manual rent_room")
	check(int(s2["earned"]) == 40, "manual rent_room earned 40")
	check(int(s2["housekeeper_timer"]) == 2, "housekeeper timer reset on collect")

	# Hoteler restock: supplies <= threshold and coins >= bag cost, no timer.
	var l3 := make_level({"clean_ticks": 50})
	var s3 := Rules.new_state(l3)
	s3["housekeeper_hired"] = true
	s3["housekeeper_timer"] = 0
	s3["supplies"] = 2
	s3["money"] = 8
	Rules.step(l3, s3)
	check(int(s3["supplies"]) == 12 and int(s3["money"]) == 0, "housekeeper buys supplies at threshold")
	check(int(s3["supplies_batches_bought"]) == 1, "restock counts a bag")
	Rules.step(l3, s3)
	check(int(s3["supplies"]) == 12 and int(s3["money"]) == 0, "no restock above threshold")
	var s3b := Rules.new_state(l3)
	s3b["housekeeper_hired"] = true
	s3b["housekeeper_timer"] = 0
	s3b["supplies"] = 2
	s3b["money"] = 7
	Rules.step(l3, s3b)
	check(int(s3b["supplies"]) == 2 and int(s3b["rooms_prepared"]) == 0, "no restock without coins")

	# Restock happens after preparing within the same tick.
	var l4 := make_level({"starting_supplies": 2, "clean_ticks": 10})
	var s4 := Rules.new_state(l4)
	s4["clean_timers"] = [1]
	s4["money"] = 8
	s4["housekeeper_hired"] = true
	s4["housekeeper_timer"] = 0
	Rules.step(l4, s4)
	check(int(s4["rooms_prepared"]) == 1 and int(s4["supplies"]) == 11, "prepare consumes supplies before restock")
	check(int(s4["money"]) == 0 and int(s4["supplies_batches_bought"]) == 1, "restock paid after prepare")
	check(int(s4["keys"]) == 1 and (s4["ready_rooms"] as Array).is_empty(), "ready housekeeper collects the fresh room the same tick")

	# Cashier auto-sells on its interval and idles when the keys is empty.
	var l5 := make_level({"clean_ticks": 50, "receptionist_ticks": 5})
	var s5 := Rules.new_state(l5)
	s5["money"] = 100
	Rules.apply_action(l5, s5, "hire_receptionist")
	check(int(s5["receptionist_timer"]) == 5 and int(s5["money"]) == 60, "receptionist hired")
	s5["keys"] = 3
	for _i in 4:
		Rules.step(l5, s5)
	check(int(s5["earned"]) == 0 and int(s5["keys"]) == 3, "receptionist has not acted yet")
	Rules.step(l5, s5)
	check(int(s5["earned"]) == 30 and int(s5["keys"]) == 0, "receptionist sells after receptionist_ticks")
	check(int(s5["money"]) == 90 and int(s5["receptionist_timer"]) == 5, "receptionist proceeds and resets")
	check(int(s5["rooms_rented"]) == 3, "receptionist counts keys sold")
	var s5b := Rules.new_state(l5)
	s5b["receptionist_hired"] = true
	s5b["receptionist_timer"] = 0
	Rules.step(l5, s5b)
	check(int(s5b["receptionist_timer"]) == 0 and int(s5b["earned"]) == 0, "receptionist idles on empty keys")
	s5b["keys"] = 2
	Rules.step(l5, s5b)
	check(int(s5b["earned"]) == 20 and int(s5b["keys"]) == 0, "idle receptionist sells as soon as keys has keys")
	check(int(s5b["receptionist_timer"]) == 5, "receptionist timer resets after selling")


func test_hotel_upgrade() -> void:
	print("== hotel hotel upgrade ==")
	# Upgrading mid-tick grows the ready_rooms capacity before preparing later that tick.
	var level := make_level({"starting_rooms": 2, "clean_ticks": 1, "ready_capacity": 2})
	var state := Rules.new_state(level)
	state["money"] = 100
	state["hotel_level"] = 0
	state["ready_rooms"] = [0, 1]
	state["keys"] = 0
	state["clean_timers"] = [0, 0]
	Rules.step(level, state, [["collect", 0], ["upgrade_hotel", 0]])
	check(int(state["hotel_level"]) == 1, "hotel upgraded during action phase")
	check(int(state["keys"]) == 1, "collected one room first")
	check((state["ready_rooms"] as Array) == [0, 1, 2], "new ready_rooms slot used by preparing same tick")
	check(int(state["supplies"]) == 8, "two rooms prepared")
	check(int(state["money"]) == 80, "upgrade cost 20 paid")

	# Tray capacity grows with hotel level for collection too.
	var s2 := Rules.new_state(level)
	s2["ready_rooms"] = [0]
	s2["keys"] = 4
	check(not Rules.apply_action(level, s2, "collect", 0), "base keys full at 4")
	s2["hotel_level"] = 1
	check(Rules.apply_action(level, s2, "collect", 0), "upgraded keys accepts another room")


func test_win_and_stuck() -> void:
	print("== hotel win & stuck ==")
	var level := make_level({"goal_coins": 100})
	var s1 := Rules.new_state(level)
	s1["earned"] = 99
	check(not Rules.is_won(level, s1), "not won below goal")
	s1["earned"] = 100
	check(Rules.is_won(level, s1), "won at goal")
	var s1b := Rules.new_state(level)
	s1b["keys"] = 10
	Rules.step(level, s1b, [["rent_room", 0]])
	check(int(s1b["earned"]) == 100 and Rules.is_won(level, s1b), "rent_room action can win on the tick")

	# Stuck (a): rooms exist, no supplies, no coin for supplies, nothing to rent_room.
	var s2 := Rules.new_state(level)
	s2["supplies"] = 0
	s2["money"] = 7
	check(Rules.is_stuck(level, s2), "stuck: no supplies and no coins for a bag")
	s2["money"] = 8
	check(not Rules.is_stuck(level, s2), "not stuck when a bag is affordable")
	s2["money"] = 0
	s2["supplies"] = 1
	check(not Rules.is_stuck(level, s2), "not stuck while supplies remains")
	s2["supplies"] = 0
	s2["ready_rooms"] = [0]
	check(not Rules.is_stuck(level, s2), "not stuck with an room on the ready_rooms")
	s2["ready_rooms"] = []
	s2["keys"] = 1
	check(not Rules.is_stuck(level, s2), "not stuck with an room in the keys")
	s2["keys"] = 0
	s2["earned"] = 100
	check(not Rules.is_stuck(level, s2), "won is never stuck")
	check(not Rules.is_stuck(level, s1b), "sold-to-win state not stuck")

	# Stuck (b): no rooms and cannot afford the first one.
	var s3 := Rules.new_state(level)
	s3["rooms"] = 0
	s3["clean_timers"] = []
	s3["money"] = 24
	s3["supplies"] = 0
	check(Rules.is_stuck(level, s3), "stuck: no rooms and cannot buy one")
	s3["money"] = 25
	check(not Rules.is_stuck(level, s3), "not stuck when first room is affordable")
	s3["money"] = 0
	s3["keys"] = 1
	check(not Rules.is_stuck(level, s3), "not stuck when keys can still be sold")

	# Stuck state is reached by simulation once supplies and money run out.
	var l4 := make_level({"starting_supplies": 0})
	var s4 := Rules.new_state(l4)
	s4["money"] = 7
	Rules.step(l4, s4)
	check(Rules.is_stuck(l4, s4), "simulation drifts into stuck")


func test_policy() -> void:
	print("== hotel policy ==")
	# Priority order on a crafted state.
	var level := make_level()
	var s1 := Rules.new_state(level)
	s1["money"] = 100
	s1["supplies"] = 1
	s1["keys"] = 2
	s1["ready_rooms"] = [0]
	var acts := Policy.actions_for_tick(level, s1)
	var got: Array = []
	for a in acts:
		got.append("%s:%d" % [str((a as Array)[0]), int((a as Array)[1])])
	var expected := ["rent_room:0", "collect:0", "buy_supplies:0", "hire_housekeeper:0", "hire_receptionist:0", "build_room:0"]
	check(got == expected, "policy priority order: %s" % str(got))
	check((s1["ready_rooms"] as Array) == [0] and int(s1["keys"]) == 2 and int(s1["money"]) == 100, "policy does not mutate the input state")

	# Kitchen upgrade is bought when the base hotel is full, then a new room follows.
	var l2 := make_level({"max_rooms": 2})
	var s2 := Rules.new_state(l2)
	s2["money"] = 100
	s2["supplies"] = 10
	s2["rooms"] = 2
	s2["clean_timers"] = [10, 10]
	var acts2 := Policy.actions_for_tick(l2, s2)
	var got2: Array = []
	for a in acts2:
		got2.append(str((a as Array)[0]))
	check(got2 == ["hire_housekeeper", "hire_receptionist", "upgrade_hotel"], "hotel upgrade when hotel full: %s" % str(got2))

	# Upgrade not bought while the hotel still has room.
	var s3 := Rules.new_state(level)
	s3["money"] = 100
	var acts3 := Policy.actions_for_tick(level, s3)
	var has_up := false
	for a in acts3:
		if str((a as Array)[0]) == "upgrade_hotel":
			has_up = true
	check(not has_up, "no hotel upgrade while base hotel has room")

	# End-to-end: the policy solves generated levels and uses the hotel upgrade.
	for d in [2, 4, 6]:
		var lvl := Gen.generate(4242, d)
		var res := Policy.solve(lvl)
		check(bool(res["won"]), "d=%d policy wins" % d)
		check(int(res["par_ticks"]) == int(lvl["par_ticks"]), "d=%d policy par matches level" % d)
		check(solution_has_action(lvl["solution"], "upgrade_hotel"), "d=%d solution upgrades the hotel" % d)
		check(solution_has_action(lvl["solution"], "hire_housekeeper"), "d=%d solution hires the housekeeper" % d)
		var final_state := replay(lvl, lvl["solution"])
		check(Rules.is_won(lvl, final_state), "d=%d replay wins" % d)
		check(not Rules.is_stuck(lvl, final_state), "d=%d replay never stuck" % d)
		if d >= 4:
			check(int(final_state["hotel_level"]) == Rules.hotel_upgrade_count(lvl), "d=%d replay finishes upgraded hotel" % d)
		else:
			check(int(final_state["hotel_level"]) >= 1, "d=%d replay uses at least one hotel upgrade" % d)


func test_determinism() -> void:
	print("== hotel determinism ==")
	for d in range(1, 7):
		for seed_value in [0, 1, 42, 20261228, 0x7fffffff]:
			var a := Gen.generate(seed_value, d)
			var b := Gen.generate(seed_value, d)
			check(JSON.stringify(a) == JSON.stringify(b), "same seed+difficulty identical (seed=%d d=%d)" % [seed_value, d])
	check(JSON.stringify(Gen.generate(111, 3)) != JSON.stringify(Gen.generate(112, 3)), "different seeds differ")
	check(JSON.stringify(Gen.generate(5, 0)) == JSON.stringify(Gen.generate(5, 1)), "difficulty clamped low")
	check(JSON.stringify(Gen.generate(5, 99)) == JSON.stringify(Gen.generate(5, 6)), "difficulty clamped high")


func test_invariants() -> void:
	print("== hotel invariants ==")
	for d in range(1, 7):
		var params := Gen.difficulty_params(d)
		var lvl := Gen.generate(4242, d)
		check(str(lvl["game"]) == "hotel", "d=%d game id" % d)
		check(int(lvl["version"]) == 1, "d=%d version" % d)
		check(int(lvl["seed"]) == 4242, "d=%d seed echoed" % d)
		check(int(lvl["difficulty"]) == d, "d=%d difficulty" % d)
		check(int(lvl["tick_ms"]) == 100, "d=%d tick_ms" % d)
		check(int(lvl["starting_money"]) == int(params["starting_money"]), "d=%d starting_money" % d)
		check(int(lvl["starting_rooms"]) == int(params["starting_rooms"]), "d=%d starting_rooms" % d)
		check(int(lvl["starting_supplies"]) == int(params["starting_supplies"]), "d=%d starting_supplies" % d)
		check(int(lvl["room_rate"]) == int(params["room_rate"]), "d=%d room_rate" % d)
		check(int(lvl["supplies_bag_size"]) == int(params["supplies_bag_size"]), "d=%d supplies_bag_size" % d)
		check(int(lvl["supplies_bag_cost"]) == int(params["supplies_bag_cost"]), "d=%d supplies_bag_cost" % d)
		check(int(lvl["supplies_restock_at"]) == int(params["supplies_restock_at"]), "d=%d supplies_restock_at" % d)
		check(int(lvl["key_capacity"]) == int(params["key_capacity"]), "d=%d key_capacity" % d)
		check(int(lvl["ready_capacity"]) == int(params["ready_capacity"]), "d=%d ready_capacity" % d)
		check(int(lvl["max_rooms"]) == int(params["max_rooms"]), "d=%d max_rooms" % d)
		check(int(lvl["housekeeper_ticks"]) == int(params["housekeeper_ticks"]), "d=%d housekeeper_ticks" % d)
		check(int(lvl["receptionist_ticks"]) == int(params["receptionist_ticks"]), "d=%d receptionist_ticks" % d)
		check(int(lvl["hotel_upgrade_rooms"]) == int(params["hotel_upgrade_rooms"]), "d=%d upgrade_machines" % d)
		check(int(lvl["hotel_upgrade_slots"]) == int(params["hotel_upgrade_slots"]), "d=%d upgrade_slots" % d)
		check(int(lvl["hotel_upgrade_keys"]) == int(params["hotel_upgrade_keys"]), "d=%d upgrade_keys" % d)

		# Jitter stays in the documented ranges.
		var goal := int(lvl["goal_coins"])
		var base_goal := int(params["goal_coins"])
		check(goal % 10 == 0 and goal >= 50, "d=%d goal multiple of 10" % d)
		check(absf(float(goal - base_goal)) <= float(base_goal) * 0.10 + 10.0, "d=%d goal within jitter" % d)
		check(absi(int(lvl["clean_ticks"]) - int(params["clean_ticks"])) <= 2, "d=%d clean_ticks within jitter" % d)
		check(absi(int(lvl["room_base_cost"]) - int(params["room_base_cost"])) <= 2, "d=%d base cost within jitter" % d)
		check(int(lvl["housekeeper_cost"]) % 5 == 0 and absi(int(lvl["housekeeper_cost"]) - int(params["housekeeper_cost"])) <= 5, "d=%d housekeeper cost within jitter" % d)
		check(int(lvl["receptionist_cost"]) % 5 == 0 and absi(int(lvl["receptionist_cost"]) - int(params["receptionist_cost"])) <= 5, "d=%d receptionist cost within jitter" % d)
		check(lvl["hotel_upgrade_costs"] == params["hotel_upgrade_costs"], "d=%d hotel upgrade costs from table" % d)

		# Derived tables and par window.
		var costs: Array = lvl["room_costs"]
		var total := int(lvl["max_rooms"]) + (params["hotel_upgrade_costs"] as Array).size() * int(lvl["hotel_upgrade_rooms"])
		check(costs.size() == total, "d=%d room_costs length" % d)
		for n in costs.size():
			check(int(costs[n]) == Rules.room_cost(int(lvl["room_base_cost"]), n), "d=%d room_costs[%d] formula" % [d, n])
		var par := int(lvl["par_ticks"])
		check(par >= int(params["par_min_ticks"]) and par <= int(params["par_max_ticks"]), "d=%d par inside window (%d)" % [d, par])
		check((lvl["solution"] as Array).size() > 0, "d=%d solution non-empty" % d)
		check(bool(Validator.validate(lvl)["ok"]), "d=%d level validates" % d)

	# Per-seed jitter really varies.
	var goals := {}
	var housekeeper_costs := {}
	for i in 20:
		var lvl2 := Gen.generate(1000 + i, 4)
		goals[int(lvl2["goal_coins"])] = true
		housekeeper_costs[int(lvl2["housekeeper_cost"])] = true
	check(goals.size() > 3, "goal jitters across seeds (%d values)" % goals.size())
	check(housekeeper_costs.size() > 1, "housekeeper cost jitters across seeds")


func test_rejects_bad_levels() -> void:
	print("== hotel validator negatives ==")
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
	bad["room_cost_growth"] = 1.5
	check(not bool(Validator.validate(bad)["ok"]), "growth != 1.25 rejected")

	var bad_costs: Array = (deep_copy(good["room_costs"]) as Array)
	bad_costs[1] = int(bad_costs[1]) + 1
	bad = deep_copy(good)
	bad["room_costs"] = bad_costs
	check(not bool(Validator.validate(bad)["ok"]), "room_costs off formula rejected")

	bad = deep_copy(good)
	(bad["room_costs"] as Array).append(999)
	check(not bool(Validator.validate(bad)["ok"]), "room_costs wrong length rejected")

	bad = deep_copy(good)
	bad["hotel_upgrade_costs"] = [190, 100]
	check(not bool(Validator.validate(bad)["ok"]), "hotel upgrade costs not increasing rejected")

	bad = deep_copy(good)
	bad["max_rooms"] = 50
	bad["room_costs"] = []
	check(not bool(Validator.validate(bad)["ok"]), "oversized hotel rejected")

	bad = deep_copy(good)
	bad["hotel_upgrade_slots"] = -1
	check(not bool(Validator.validate(bad)["ok"]), "negative upgrade bonus rejected")

	bad = deep_copy(good)
	bad["solution"] = [[0, "rent_room", 0]]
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

	# A valid-looking solution that deadlocks the hotel (buy a room, no supplies left).
	var stuck_level: Dictionary = deep_copy(good)
	stuck_level["starting_money"] = 32
	stuck_level["starting_supplies"] = 0
	stuck_level["starting_rooms"] = 1
	stuck_level["room_base_cost"] = 25
	stuck_level["max_rooms"] = 2
	stuck_level["room_costs"] = [25, 32]
	stuck_level["hotel_upgrade_costs"] = []
	stuck_level["hotel_upgrade_rooms"] = 0
	stuck_level["hotel_upgrade_slots"] = 0
	stuck_level["hotel_upgrade_keys"] = 0
	stuck_level["clean_ticks"] = 10
	stuck_level["goal_coins"] = 100
	stuck_level["par_ticks"] = 20
	stuck_level["solution"] = [[0, "build_room", 0]]
	var stuck_res := Validator.validate(stuck_level)
	check(not bool(stuck_res["ok"]), "solution that deadlocks the hotel rejected")
	var stuck_msg := str(stuck_res["errors"])
	check(stuck_msg.find("stuck") >= 0, "deadlock error mentions stuck: %s" % stuck_msg)


func test_sweep() -> void:
	print("== hotel sweep: %d seeds x 6 difficulties ==" % SEEDS_PER_DIFFICULTY)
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
			if d >= 2 and not solution_has_action(lvl["solution"], "upgrade_hotel"):
				unupgraded += 1
		check(bad == 0, "hotel d=%d all seeds valid (bad=%d)" % [d, bad])
		if d >= 2:
			check(unupgraded == 0, "hotel d=%d sweep exercises hotel upgrade (%d missing)" % [d, unupgraded])
		print("  d=%d  par=%d..%d ticks (%.1fs..%.1fs)  total=%d ms  invalid=%d" % [
			d, min_par, max_par, min_par * 0.1, max_par * 0.1, Time.get_ticks_msec() - t0, bad])


func test_daily() -> void:
	var daily_d := int(Gen.load_config()["daily_difficulty"])
	var params := Gen.difficulty_params(daily_d)
	print("== hotel daily (50 dates, difficulty %d) ==" % daily_d)
	for i in 50:
		var dt := "2026-%02d-%02d" % [1 + i / 28, 1 + i % 28]
		var seed_value := Daily.for_date("hotel", dt)
		var lvl := Gen.generate(seed_value, daily_d)
		var par := int(lvl["par_ticks"])
		check(int(lvl["difficulty"]) == daily_d, "daily difficulty (%s)" % dt)
		check(par >= int(params["par_min_ticks"]) and par <= int(params["par_max_ticks"]), "daily par in window (%s)" % dt)
		check(bool(Validator.validate(lvl)["ok"]), "daily hotel level valid (%s)" % dt)
	var locked_seed := Daily.for_date("hotel", "2026-12-28")
	check(locked_seed == LOCKED_SEED_2026_12_28, "hotel locked seed 2026-12-28 unchanged")
	print("  hotel seed 2026-12-28 = %d" % locked_seed)
