extends Node
## Headless end-to-end smoke test of Farm Tycoon (movement prototype).
## Run: godot --headless --path . tests/smoke_farm_game.tscn

const Gen := preload("res://games/farm/farm_generator.gd")
const WorldView := preload("res://games/farm/farm_world_view.gd")
const Registry := preload("res://core/game_registry.gd")
const TEST_SAVE := "user://test_tycoon_progress.json"
const TEST_DATE := "2001-01-01"
const FARM_SCENE := "res://games/farm/farm_game.tscn"

var _failures := 0


func _ready() -> void:
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	await _test_daily_and_joystick()
	await _test_wheat_feed_eggs_sell()
	await _test_signposts()
	await _test_win_and_daily_save()
	await _test_practice_and_menu()

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	Engine.time_scale = 1.0

	print("smoke_farm_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func _tiny_level(over: Dictionary = {}) -> Dictionary:
	var lvl := {
		"version": 1, "game": "farm", "seed": 1, "difficulty": 1, "tick_ms": 100,
		"starting_money": 30, "starting_chickens": 1, "starting_feed": 10,
		"egg_value": 10, "feed_bag_size": 10, "feed_bag_cost": 8, "feed_restock_at": 2,
		"tray_capacity": 2, "lay_ticks": 3, "coop_capacity": 1,
		"chicken_base_cost": 25, "chicken_cost_growth": 1.25, "max_chickens": 3,
		"chicken_costs": [25, 32, 40, 49, 62],
		"farmer_cost": 30, "farmer_ticks": 2, "seller_cost": 40, "seller_ticks": 5,
		"coop_upgrade_costs": [20, 30], "coop_upgrade_chickens": 1,
		"coop_upgrade_slots": 1, "coop_upgrade_tray": 1,
		"goal_coins": 10000, "par_ticks": 100, "solution": [],
	}
	for k in over:
		lvl[k] = over[k]
	return lvl


func _spawn(override_level: Dictionary = {}, skip_reload: bool = false) -> Node:
	var scene: PackedScene = load(FARM_SCENE)
	var game: Node = scene.instantiate()
	if not override_level.is_empty():
		game.level_override = override_level
	game.manual_sim = true
	game.test_skip_reload = skip_reload
	add_child(game)
	await get_tree().process_frame
	return game


func _has_overlay(game: Node, script_file: String) -> bool:
	for child in game.ui_layer.get_children():
		var s = child.get_script()
		if s != null and str(s.resource_path).ends_with(script_file):
			return true
	return false


func _find_menu(root: Node) -> Node:
	for c in root.get_children():
		var s = c.get_script()
		if s != null and str(s.resource_path).ends_with("hamburger_menu.gd"):
			return c
	return null


func _test_daily_and_joystick() -> void:
	print("== farm smoke: daily load and joystick ==")
	GameSession.game_id = "farm"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g: Node = await _spawn()
	check(g.difficulty == 4, "daily uses daily difficulty 4")
	check(g.mode == "daily", "daily mode")
	check(g.chickens == 1 and g.money == 30 and g.feed == 10, "initial resources")
	check(g.carry_wheat == 0 and g.carry_eggs == 0, "nothing carried at start")
	check(g.player_pos == Vector2(540.0, 700.0), "player starts in the yard")
	check(g.chicken_views.size() == 1, "one chicken view")
	check(g.egg_views.is_empty() and g.eggs.is_empty(), "no eggs at start")
	check(g.plot_timers.size() == 9, "nine wheat plots")
	var all_ripe := true
	for t in g.plot_timers:
		if int(t) != 0:
			all_ripe = false
	check(all_ripe, "plots start ripe")
	check(g.coop_level == 0 and g.nest_count() == int(g.level["coop_capacity"]), "base coop")
	check(not g.finished, "not finished at start")
	check(g.next_chicken_cost() == int((g.level["chicken_costs"] as Array)[1]), "next chicken cost from table")
	check(g.chicken_sign_label.text == "BUY CHICKEN %d" % g.next_chicken_cost(), "chicken sign label")
	check(g.coop_sign_label.text == "UPGRADE COOP %d" % int((g.level["coop_upgrade_costs"] as Array)[0]), "coop sign label")
	check(g.coins_label.text == "30" and g.feed_label.text == "10", "HUD labels")
	check(g.hint_label.text.contains("FEED BIN") or g.hint_label.text.contains("wheat"), "initial hint mentions wheat/feed")

	# Joystick: HUD strip rejected, drag clamps to radius, movement at 430 px/s.
	check(not g._joystick_press(Vector2(540.0, 100.0)), "joystick press in the top HUD ignored")
	check(g._joystick_press(Vector2(540.0, 1300.0)), "joystick press accepted in play area")
	g._joystick_drag(Vector2(540.0 + 400.0, 1300.0))
	check(g.joystick_knob == Vector2(110.0, 0.0), "knob offset clamped to radius")
	var x0: float = g.player_pos.x
	g._move_player(0.5)
	check(absf(g.player_pos.x - (x0 + 215.0)) < 0.01 and absf(g.player_pos.y - 700.0) < 0.01, "walks right at 430 px/s")
	check(g.moving, "moving flag set")
	# Small drag inside the deadzone does not move.
	g._joystick_drag(Vector2(540.0 + 10.0, 1300.0))
	var pos_before: Vector2 = g.player_pos
	g._move_player(0.5)
	check(g.player_pos == pos_before and not g.moving, "deadzone stops movement")
	# Diagonal drag is normalized to the radius and clamped to the playfield.
	g._joystick_drag(Vector2(540.0 - 400.0, 1300.0 - 400.0))
	check(g.joystick_knob.length() <= 110.01 and g.joystick_knob.length() > 109.9, "diagonal knob clamped to radius")
	g._move_player(3.0)
	check(g.player_pos == Vector2(112.0, 440.0), "player clamped to playfield bounds")
	g._joystick_release()
	check(not g.joystick_active and g.joystick_knob == Vector2.ZERO and not g.moving, "release resets joystick")
	g.queue_free()
	await get_tree().process_frame


func _test_wheat_feed_eggs_sell() -> void:
	print("== farm smoke: wheat -> feed -> eggs -> sell ==")
	GameSession.game_id = "farm"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 22222
	GameSession.difficulty = 1
	var g: Node = await _spawn(_tiny_level())
	g._interact()
	check(g.carry_wheat == 0 and g.carry_eggs == 0, "nothing to interact with at start")

	# Harvest four ripe wheat plots (carry capacity 4).
	for i in 4:
		g._move_to(g.world_view.plot_center(i))
		g._interact()
	check(g.carry_wheat == 4 and g.wheat_harvested == 4, "four wheat harvested")
	check(int(g.plot_timers[0]) == 20, "harvested plot starts regrowing (20 ticks)")
	check(g.carry_label.visible and g.carry_label.text == "W4", "carry badge shows W4")
	# Full carry: fifth plot stays ripe.
	g._move_to(g.world_view.plot_center(4))
	g._interact()
	check(g.carry_wheat == 4 and int(g.plot_timers[4]) == 0, "carry full leaves the fifth plot untouched")

	# Feed bin turns carried wheat into feed.
	var feed_before: int = g.feed
	g._move_to(WorldView.TROUGH_CENTER)
	g._interact()
	check(g.feed == feed_before + 4 and g.carry_wheat == 0 and g.feed_deposits == 4, "wheat becomes feed at the bin")
	check(not g.carry_label.visible, "carry badge hidden when empty")

	# Chickens lay after lay_ticks world ticks, consuming feed.
	g._move_to(Vector2(540.0, 700.0))
	for _i in 3:
		g._world_tick()
	check(g.eggs == [0], "egg laid after lay_ticks")
	check(g.egg_views.has(0), "egg view spawned")
	check(g.feed == feed_before + 3, "laying consumed one feed")

	# Pick the egg by walking onto the nest.
	g._move_to(g.world_view.nest_center(0))
	g._interact()
	check(g.eggs.is_empty() and g.carry_eggs == 1, "egg picked up")
	check(not g.egg_views.has(0), "egg view removed")
	check(g.carry_label.visible and g.carry_label.text == "E1", "carry badge shows E1")

	# Sell it at the market stall.
	g._move_to(WorldView.STALL_CENTER)
	g._interact()
	check(g.carry_eggs == 0 and g.eggs_sold == 1 and g.earned == 10 and g.money == 40, "egg sold for 10 coins")
	check(g.progress_label.text == "Earned 10 / 10000", "progress label updates")

	# Wheat regrows after the regrow ticks.
	g._move_to(Vector2(540.0, 700.0))
	for _i in 20:
		g._world_tick()
	check(int(g.plot_timers[0]) == 0, "wheat plot ripe again after regrow ticks")

	# Nests cap laying: base coop has a single nest.
	check(g.eggs == [0], "nest occupied after regrowth ticks")
	g.feed = 10
	for _i in 6:
		g._world_tick()
	check(g.eggs == [0], "nest full: no extra eggs")

	# Pick that egg, then starve the farm: no laying and hungry badge.
	g._move_to(g.world_view.nest_center(0))
	g._interact()
	check(g.carry_eggs == 1, "picked the waiting egg")
	g.feed = 0
	for _i in 6:
		g._world_tick()
	check(g.eggs.is_empty(), "no laying without feed")
	check(g.chicken_views[0].hungry, "hungry badge shown on chickens")

	# One feed is enough to resume laying on the next tick.
	g.feed = 1
	g._world_tick()
	check(g.eggs == [0], "laying resumes when feed arrives")
	g.queue_free()
	await get_tree().process_frame


func _test_signposts() -> void:
	print("== farm smoke: signposts (buy chicken, upgrade coop) ==")
	GameSession.game_id = "farm"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 33333
	GameSession.difficulty = 1
	var g: Node = await _spawn(_tiny_level({"starting_money": 200, "lay_ticks": 50}))
	check(g.chickens == 1 and g.money == 200, "starts with one chicken and 200 coins")

	# Buy a second chicken at the chicken sign (cost 32).
	g._move_to(WorldView.CHICKEN_SIGN_CENTER)
	g._interact()
	check(g.chickens == 2 and g.money == 168 and g.chickens_bought == 1, "second chicken bought at the sign")
	check(g.chicken_views.size() == 2, "chicken view added")
	g._interact()
	check(g.chickens == 2 and g.money == 168, "no repeat purchase while lingering in the zone")
	# Step out and back in: third chicken (cost 40).
	g._move_to(Vector2(540.0, 700.0))
	g._interact()
	g._move_to(WorldView.CHICKEN_SIGN_CENTER)
	g._interact()
	check(g.chickens == 3 and g.money == 128 and g.chickens_bought == 2, "third chicken bought")
	# Base coop is full (cap 3): next entry is rejected.
	g._move_to(Vector2(540.0, 700.0))
	g._interact()
	g._move_to(WorldView.CHICKEN_SIGN_CENTER)
	g._interact()
	check(g.chickens == 3 and g.money == 128, "coop full blocks the purchase")
	check(g.chicken_sign_label.text == "COOP FULL", "sign shows COOP FULL")

	# First coop upgrade (cost 20) unlocks a nest and another chicken slot.
	check(g.nest_count() == 1 and g.max_chickens_cap() == 3, "base capacities")
	g._move_to(WorldView.COOP_SIGN_CENTER)
	g._interact()
	check(g.coop_level == 1 and g.money == 108, "first coop upgrade bought")
	check(g.nest_count() == 2 and g.max_chickens_cap() == 4, "coop upgrade raises nests and chicken cap")
	g._interact()
	check(g.coop_level == 1 and g.money == 108, "no repeat upgrade while lingering in the zone")
	g._move_to(Vector2(540.0, 700.0))
	g._interact()
	g._move_to(WorldView.COOP_SIGN_CENTER)
	g._interact()
	check(g.coop_level == 2 and g.money == 78 and g.nest_count() == 3 and g.max_chickens_cap() == 5, "second coop upgrade bought")
	g._move_to(Vector2(540.0, 700.0))
	g._interact()
	g._move_to(WorldView.COOP_SIGN_CENTER)
	g._interact()
	check(g.coop_level == 2 and g.money == 78 and g.coop_sign_label.text == "COOP MAX", "coop maxed out")

	# Upgraded coop lets you buy a fourth chicken (cost 49).
	g._move_to(Vector2(540.0, 700.0))
	g._interact()
	g._move_to(WorldView.CHICKEN_SIGN_CENTER)
	g._interact()
	check(g.chickens == 4 and g.money == 29, "fourth chicken bought after the coop upgrade")
	g._move_to(Vector2(540.0, 700.0))
	g._interact()
	g._move_to(WorldView.CHICKEN_SIGN_CENTER)
	g._interact()
	check(g.chickens == 4 and g.money == 29, "unaffordable chicken rejected")
	check(g.chicken_sign_label.text == "BUY CHICKEN 62", "sign shows the next price")
	g.queue_free()
	await get_tree().process_frame


func _test_win_and_daily_save() -> void:
	print("== farm smoke: win and daily save ==")
	GameSession.game_id = "farm"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g: Node = await _spawn(_tiny_level({"goal_coins": 10, "lay_ticks": 1, "coop_capacity": 1, "starting_feed": 5}))
	g._world_tick()
	check(g.eggs == [0], "egg laid on the first tick")
	g._move_to(g.world_view.nest_center(0))
	g._interact()
	check(g.carry_eggs == 1, "egg picked up")
	g._move_to(WorldView.STALL_CENTER)
	g._interact()
	check(g.finished, "win when earned reaches the goal")
	check(not g._joystick_press(Vector2(540.0, 1300.0)), "joystick disabled after winning")
	g._world_tick()
	check(g.eggs.is_empty() and g.egg_views.is_empty(), "world frozen after winning")

	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(g, "win_overlay.gd"), "win overlay shown")
	var saved := SaveManager.get_daily_result("farm", TEST_DATE)
	check(not saved.is_empty(), "farm daily result saved")
	check(int(saved.get("goal_coins", 0)) == 10, "goal saved")
	check(int(saved.get("wheat", -1)) == 0, "wheat stat saved")
	check(int(saved.get("time_ms", 0)) > 0, "time saved")
	check(SaveManager.current_streak("farm", TEST_DATE) == 1, "farm streak is 1")
	g.queue_free()
	await get_tree().process_frame


func _test_practice_and_menu() -> void:
	print("== farm smoke: practice + difficulty menu ==")
	GameSession.game_id = "farm"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 12345
	GameSession.difficulty = 1
	var g: Node = await _spawn()
	var dp1 := Gen.difficulty_params(1)
	check(g.difficulty == 1, "practice difficulty 1")
	check(int(g.level["max_chickens"]) == int(dp1["max_chickens"]), "practice d1 level from generator")
	check((g.level["coop_upgrade_costs"] as Array).size() == 2, "practice d1 has two coop upgrades")
	g.earned = int(g.level["goal_coins"])
	g._interact()
	check(g.finished, "practice finishes on the goal")
	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(g, "win_overlay.gd"), "practice win overlay shown")
	check(SaveManager.practice_best_time_ms("farm") > 0, "practice best recorded")
	g.queue_free()
	await get_tree().process_frame

	SaveManager.set_difficulty_override(0)
	GameSession.game_id = "farm"
	GameSession.mode = "daily"
	GameSession.date_string = "2001-01-02"
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g2: Node = await _spawn({}, true)
	var menu = _find_menu(g2)
	check(menu != null, "farm scene has hamburger menu")
	if menu != null:
		check(menu.game_id == "farm" and menu.mode == "daily", "menu wired for farm daily")
		menu.open_drawer()
		check(menu.is_open(), "menu drawer opens")
		check(menu._options_box.get_child_count() == 7, "menu lists Default + levels 1..6")
		menu.select_level(2)
		check(SaveManager.get_difficulty_override() == 2, "menu saves difficulty override")
		check(not menu.is_open(), "menu closes after selection")
		check(GameSession.difficulty == Registry.resolve_difficulty("farm", "daily", 2), "callback resolves farm difficulty")
		check(GameSession.difficulty == 2, "farm daily override level 2")
	var g3: Node = await _spawn()
	check(g3.difficulty == 2, "restarted game uses new difficulty")
	check(int(g3.level["max_chickens"]) == int(Gen.difficulty_params(2)["max_chickens"]), "restarted game has level 2 coop")
	g2.queue_free()
	g3.queue_free()
	await get_tree().process_frame
