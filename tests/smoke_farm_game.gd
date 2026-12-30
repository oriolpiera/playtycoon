extends Node
## Headless end-to-end smoke test of Farm Tycoon (movement prototype).
## Run: godot --headless --path . tests/smoke_farm_game.tscn

const Gen := preload("res://games/farm/farm_generator.gd")
const WorldView := preload("res://games/farm/farm_world_view.gd")
const Registry := preload("res://core/game_registry.gd")
const TEST_SAVE := "user://test_tycoon_progress.json"
const TEST_DATE := "2001-01-01"
const FARM_SCENE := "res://games/farm/farm_game.tscn"
const HUD_START := 30

var _failures := 0


func _ready() -> void:
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	await _test_daily_and_joystick()
	await _test_camera_follow()
	await _test_wheat_to_feed()
	await _test_eggs_and_customer_queue()
	await _test_customer_advance_walk_reset()
	await _test_signposts()
	await _test_hire_helpers()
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


func _practice_session(seed_value: int) -> void:
	GameSession.game_id = "farm"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = seed_value
	GameSession.difficulty = 1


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
	check(g.player_pos == Vector2(430.0, 740.0), "player starts in the yard")
	check(g.chicken_views.size() == 1, "one chicken view")
	check(g.world_camera != null and g.world_camera.zoom.x > 1.0, "playfield camera is zoomed in to reveal the world while walking")
	check(g.world_viewport != null and g.world_viewport.size == Vector2i(952, 1180), "playfield renders through a viewport camera")
	check(g.world_view.max_coop_levels == g.coop_upgrade_count(), "future coop wing slots are tracked for reserved outlines")
	check(g.egg_views.is_empty() and g.eggs.is_empty(), "no eggs at start")
	check(g.plot_timers.size() == 9, "nine wheat plots")
	var all_ripe := true
	for t in g.plot_timers:
		if int(t) != 0:
			all_ripe = false
	check(all_ripe, "plots start ripe")
	check(g.coop_level == 0 and g.nest_count() == int(g.level["coop_capacity"]), "base coop")
	check(not g.finished, "not finished at start")
	check(g.stall_stock == 0 and g.queue.is_empty(), "empty crate and queue at start")
	check(g.next_chicken_cost() == int((g.level["chicken_costs"] as Array)[1]), "next chicken cost from table")
	check(g.chicken_pad_label.visible and g.chicken_pad_label.text == "CHICKEN\n%d" % g.next_chicken_cost(), "chicken pad label")
	check(g.coop_pad_label.visible and g.coop_pad_label.text == "COOP\n%d" % int((g.level["coop_upgrade_costs"] as Array)[0]), "coop pad label")
	check(g.farmhand_pad_label.visible and g.farmhand_pad_label.text == "FARMHAND\n%d" % g.farmhand_cost(), "farmhand pad label")
	check(g.collector_pad_label.visible and g.collector_pad_label.text == "COLLECTOR\n%d" % g.collector_cost(), "collector pad label")
	check(g.seller_pad_label.visible and g.seller_pad_label.text == "SELLER\n%d" % g.seller_cost(), "seller pad label")
	check(g.world_view.pads.size() == 5, "five purchase pads drawn in the world")
	check(g.pad_chicken_pos() != g.pad_coop_pos() and g.pad_farmhand_pos() != g.pad_collector_pos(), "pads sit at different world spots")
	check(g.pad_chicken_pos().y > 700.0 and g.pad_chicken_pos().x < 300.0, "chicken pad lives by the coop")
	check(g.pad_farmhand_pos().y > 1000.0 and g.pad_farmhand_pos().x < 700.0, "farmhand pad lives by the wheat field")
	check(g.pad_seller_pos().y > 1200.0, "seller pad lives by the market stall")
	check(g.farmhand_cost() == int(g.level["farmer_cost"]), "farmhand costs farmer_cost")
	check(g.seller_cost() == int(g.level["seller_cost"]), "seller costs seller_cost")
	check(g.collector_cost() > 0 and g.collector_cost() % 5 == 0, "collector cost rounded to 5")
	check(g.stall_label.text == "CRATE 0  QUEUE 0", "stall label")
	check(g.coins_label.text == "30" and g.feed_label.text == "10", "HUD labels")
	check(not g.workers["farmhand"]["hired"] and not g.workers["collector"]["hired"] and not g.seller_hired, "no helpers hired")
	check(g.hint_label.text.contains("FEED BIN") or g.hint_label.text.contains("wheat"), "initial hint mentions wheat/feed")

	# Joystick: HUD strip rejected, drag clamps to radius, movement at 430 px/s.
	check(not g._joystick_press(Vector2(540.0, 100.0)), "joystick press in the top HUD ignored")
	check(g._joystick_press(Vector2(540.0, 1300.0)), "joystick press accepted in play area")
	g._joystick_drag(Vector2(540.0 + 400.0, 1300.0))
	check(g.joystick_knob == Vector2(110.0, 0.0), "knob offset clamped to radius")
	var x0: float = g.player_pos.x
	g._move_player(0.5)
	check(absf(g.player_pos.x - (x0 + 215.0)) < 0.01 and absf(g.player_pos.y - 740.0) < 0.01, "walks right at 430 px/s")
	check(g.moving, "moving flag set")
	g._joystick_drag(Vector2(540.0 + 10.0, 1300.0))
	var pos_before: Vector2 = g.player_pos
	g._move_player(0.5)
	check(g.player_pos == pos_before and not g.moving, "deadzone stops movement")
	g._joystick_drag(Vector2(540.0 - 400.0, 1300.0 - 400.0))
	check(g.joystick_knob.length() <= 110.01 and g.joystick_knob.length() > 109.9, "diagonal knob clamped to radius")
	g._move_player(3.0)
	check(g.player_pos == Vector2(112.0, 440.0), "player clamped to playfield bounds")
	# Facing: walking down shows the front sprite, walking up shows the back.
	g._joystick_drag(Vector2(540.0, 1300.0 + 110.0))
	g._move_player(0.1)
	check(g.player_view.facing == "front", "walking down faces the camera")
	g._joystick_drag(Vector2(540.0, 1300.0 - 110.0))
	g._move_player(0.1)
	check(g.player_view.facing == "back", "walking up shows the back")
	check(ResourceLoader.exists("res://games/farm/assets/farmer_front.png"), "front farmer sprite exists")
	check(ResourceLoader.exists("res://games/farm/assets/customer_a_back.png"), "back customer sprite exists")
	g._joystick_release()
	check(not g.joystick_active and g.joystick_knob == Vector2.ZERO and not g.moving, "release resets joystick")
	g.queue_free()
	await get_tree().process_frame


func _test_camera_follow() -> void:
	print("== farm smoke: camera follows player at farm edges ==")
	_practice_session(55555)
	var g: Node = await _spawn(_tiny_level())
	g.manual_sim = false
	g.world_camera.position_smoothing_enabled = false
	var start_center: Vector2 = g.world_camera.get_screen_center_position()
	var bounds := Vector2(g.world_viewport.size)
	var zoom: float = g.world_camera.zoom.x
	g._move_to(Vector2(112.0, 440.0))
	g._process(0.016)
	await get_tree().process_frame
	var center_tl: Vector2 = g.world_camera.get_screen_center_position()
	check(center_tl != start_center, "camera follows the player when walking")
	_check_farmer_in_view(g, center_tl, bounds, zoom, "top-left")
	g._move_to(Vector2(968.0, 1530.0))
	g._process(0.016)
	await get_tree().process_frame
	var center_br: Vector2 = g.world_camera.get_screen_center_position()
	check(center_br.x > center_tl.x and center_br.y > center_tl.y, "camera pans across the farm")
	_check_farmer_in_view(g, center_br, bounds, zoom, "bottom-right")
	g.queue_free()
	await get_tree().process_frame


func _check_farmer_in_view(g: Node, center: Vector2, bounds: Vector2, zoom: float, edge: String) -> void:
	var sprite_h := 114.0 * 1.14
	var sprite_w := sprite_h * (295.0 / 452.0)
	var feet_world: Vector2 = g.player_pos + Vector2(0.0, 114.0 * 0.46)
	var feet_screen: Vector2 = (feet_world - center) * zoom + bounds * 0.5
	var left := feet_screen.x - sprite_w * 0.5 * zoom
	var right := feet_screen.x + sprite_w * 0.5 * zoom
	var top := feet_screen.y - sprite_h * zoom
	var bottom := feet_screen.y
	check(left >= -0.01 and right <= bounds.x + 0.01 and top >= -0.01 and bottom <= bounds.y + 0.01,
		"farmer fully visible at %s edge (l=%.1f r=%.1f t=%.1f b=%.1f)" % [edge, left, right, top, bottom])


func _test_wheat_to_feed() -> void:
	print("== farm smoke: wheat -> feed ==")
	_practice_session(22222)
	var g: Node = await _spawn(_tiny_level())
	g._interact()
	check(g.carry_wheat == 0 and g.carry_eggs == 0, "nothing to interact with at start")

	for i in 4:
		g._move_to(g.world_view.plot_center(i))
		g._interact()
	check(g.carry_wheat == 4 and g.wheat_harvested == 4, "four wheat harvested")
	check(int(g.plot_timers[0]) == 20, "harvested plot starts regrowing (20 ticks)")
	check(g.carry_label.visible and g.carry_label.text == "W4", "carry badge shows W4")
	g._move_to(g.world_view.plot_center(4))
	g._interact()
	check(g.carry_wheat == 4 and int(g.plot_timers[4]) == 0, "carry full leaves the fifth plot untouched")

	var feed_before: int = g.feed
	g._move_to(WorldView.TROUGH_CENTER)
	g._interact()
	check(g.feed == feed_before + 4 and g.carry_wheat == 0 and g.feed_deposits == 4, "wheat becomes feed at the bin")
	check(not g.carry_label.visible, "carry badge hidden when empty")
	# Wheat regrows after the regrow ticks.
	g._move_to(Vector2(560.0, 760.0))
	for _i in 20:
		g._world_tick()
	check(int(g.plot_timers[0]) == 0, "wheat plot ripe again after regrow ticks")
	g.queue_free()
	await get_tree().process_frame


func _test_eggs_and_customer_queue() -> void:
	print("== farm smoke: eggs, crate, customer queue ==")
	_practice_session(22223)
	var g: Node = await _spawn(_tiny_level({"lay_ticks": 3, "coop_capacity": 1, "starting_feed": 10}))
	g._move_to(Vector2(560.0, 760.0))
	for _i in 3:
		g._world_tick()
	check(g.eggs == [0], "egg laid after lay_ticks")
	check(g.egg_views.has(0), "egg view spawned")
	check(g.feed == 9, "laying consumed one feed")
	g._move_to(g.world_view.nest_center(0))
	g._interact()
	check(g.eggs.is_empty() and g.carry_eggs == 1, "egg picked up")
	check(not g.egg_views.has(0), "egg view removed")
	check(g.carry_label.visible and g.carry_label.text == "E1", "carry badge shows E1")

	# Dropping eggs at the stall fills the crate; customers buy from it.
	g._move_to(WorldView.STALL_CENTER)
	g._interact()
	check(g.carry_eggs == 0 and g.stall_stock == 1, "egg dropped into the stall crate")
	check(g.money == 30 and g.earned == 0, "dropping does not pay until a customer is served")
	check(g.stall_label.text == "CRATE 1  QUEUE 0", "stall label shows crate stock")
	var served := false
	for _i in 40:
		g._world_tick()
		g._update_customers(10.0)
		if g.earned >= 10:
			served = true
			break
	check(served, "customer arrived and bought the egg")
	check(g.eggs_sold == 1 and g.stall_stock == 0 and g.money == 40 and g.earned == 10, "sale paid 10 coins")
	check(g.progress_label.text == "Earned 10 / 10000", "progress label updates")
	check(not g.leavers.is_empty() or g.customer_served_count == 1, "served customer walks away")

	# Queue fills to the cap without a seller and nobody serves while away.
	g._move_to(Vector2(560.0, 760.0))
	g.stall_stock = 3
	var earned_before: int = g.earned
	for _i in 60:
		g._world_tick()
		g._update_customers(10.0)
	check(g.queue.size() == 4, "queue fills to MAX_QUEUE")
	check(g.earned == earned_before and g.stall_stock == 3, "no sales without seller or player at the stall")
	check(bool((g.queue[0] as Dictionary)["arrived"]), "front customer arrived")
	check((g.queue[0] as Dictionary)["pos"] == Vector2(840.0, 1425.0), "front customer at queue slot 0")
	check((g.queue[3] as Dictionary)["pos"] == Vector2(564.0, 1494.0), "fourth customer at queue slot 3")
	for _i in 20:
		g._world_tick()
		g._update_customers(10.0)
	check(g.queue.size() == 4, "queue stays capped at 4")

	# The player standing at the stall serves the waiting customers faster.
	g._move_to(WorldView.STALL_CENTER)
	g._interact()
	for _i in 40:
		g._world_tick()
		g._update_customers(10.0)
		if g.stall_stock == 0:
			break
	check(g.stall_stock == 0, "player served all crated eggs")
	check(g.eggs_sold == 4 and g.earned == earned_before + 30, "three more sales at 10 coins each")
	g.queue_free()
	await get_tree().process_frame


func _test_customer_advance_walk_reset() -> void:
	print("== farm smoke: customer walk pose resets after advancing ==")
	_practice_session(22224)
	var g: Node = await _spawn(_tiny_level())
	g._move_to(Vector2(560.0, 760.0))
	g.stall_stock = 1
	for _i in 4:
		g._spawn_customer()
	for _i in 40:
		g._update_customers(0.1)
	check(bool((g.queue[0] as Dictionary)["arrived"]), "front customer reaches slot 0")
	var second: Dictionary = g.queue[1]
	var second_view = second["view"]
	g._serve_customer()
	var saw_moving := false
	for _i in 20:
		g._update_customers(0.1)
		if not bool(second["arrived"]):
			saw_moving = true
		if bool(second["arrived"]):
			break
	check(saw_moving, "second customer walks to the front slot")
	check(bool(second["arrived"]) and (second["pos"] as Vector2) == Vector2(840.0, 1425.0), "second customer reaches slot 0")
	check(absf(second_view.rotation) < 0.001, "advancing customer rotation resets on arrival")
	check(second_view.scale.is_equal_approx(Vector2(0.95, 0.95)), "advancing customer scale resets on arrival")
	g.queue_free()
	await get_tree().process_frame


func _test_signposts() -> void:
	print("== farm smoke: signposts (buy chicken, upgrade coop) ==")
	_practice_session(33333)
	var g: Node = await _spawn(_tiny_level({"starting_money": 200, "lay_ticks": 50}))
	check(g.chickens == 1 and g.money == 200, "starts with one chicken and 200 coins")

	g._move_to(g.pad_chicken_pos())
	g._interact()
	check(g.chickens == 2 and g.money == 168 and g.chickens_bought == 1, "second chicken bought at the pad")
	check(g.chicken_views.size() == 2, "chicken view added")
	check(g.chicken_pad_label.text == "CHICKEN\n40", "chicken pad shows the next price")
	g._interact()
	check(g.chickens == 2 and g.money == 168, "no repeat purchase while lingering in the zone")
	g._move_to(Vector2(560.0, 760.0))
	g._interact()
	g._move_to(g.pad_chicken_pos())
	g._interact()
	check(g.chickens == 3 and g.money == 128 and g.chickens_bought == 2, "third chicken bought")
	g._move_to(Vector2(560.0, 760.0))
	g._interact()
	g._move_to(g.pad_chicken_pos())
	g._interact()
	check(g.chickens == 3 and g.money == 128, "coop full blocks the purchase")
	check(not g.chicken_pad_label.visible, "chicken pad hides when the coop is full")

	check(g.nest_count() == 1 and g.max_chickens_cap() == 3, "base capacities")
	var coop_pad_before: Vector2 = g.pad_coop_pos()
	g._move_to(coop_pad_before)
	g._interact()
	check(g.coop_level == 1 and g.money == 108, "first coop upgrade bought")
	check(g.nest_count() == 2 and g.max_chickens_cap() == 4, "coop upgrade raises nests and chicken cap")
	check(g.pad_coop_pos() != coop_pad_before, "coop pad moves to the next wing spot")
	check(g.chicken_pad_label.visible, "chicken pad reappears after the coop upgrade")
	g._interact()
	check(g.coop_level == 1 and g.money == 108, "no repeat upgrade while lingering in the zone")
	g._move_to(Vector2(560.0, 760.0))
	g._interact()
	g._move_to(g.pad_coop_pos())
	g._interact()
	check(g.coop_level == 2 and g.money == 78 and g.nest_count() == 3 and g.max_chickens_cap() == 5, "second coop upgrade bought")
	check(not g.coop_pad_label.visible, "coop pad hides when maxed out")

	g._move_to(Vector2(560.0, 760.0))
	g._interact()
	g._move_to(g.pad_chicken_pos())
	g._interact()
	check(g.chickens == 4 and g.money == 29, "fourth chicken bought after the coop upgrade")
	g._move_to(Vector2(560.0, 760.0))
	g._interact()
	g._move_to(g.pad_chicken_pos())
	g._interact()
	check(g.chickens == 4 and g.money == 29, "unaffordable chicken rejected")
	check(g.chicken_pad_label.text == "CHICKEN\n62", "pad shows the next price")
	g.queue_free()
	await get_tree().process_frame


func _test_hire_helpers() -> void:
	print("== farm smoke: hire farmhand, collector, seller ==")
	_practice_session(44444)
	var g: Node = await _spawn(_tiny_level({"starting_money": 500, "lay_ticks": 3, "coop_capacity": 3, "goal_coins": 10000}))
	g._move_to(Vector2(560.0, 760.0))

	# --- Farmhand: harvests wheat and fills the feed bin.
	check(g.farmhand_cost() == 30 and g.collector_cost() == 40 and g.seller_cost() == 40, "helper prices")
	g._move_to(g.pad_farmhand_pos())
	g._interact()
	check(bool(g.workers["farmhand"]["hired"]), "farmhand hired")
	check(g.money == 470, "farmhand cost paid")
	check(g.workers["farmhand"]["view"] != null, "farmhand view spawned")
	check(not g.farmhand_pad_label.visible, "farmhand pad disappears once hired")
	g._interact()
	check(g.money == 470, "no repeat farmhand hire while in zone")
	g._move_to(Vector2(560.0, 760.0))
	g._interact()
	g._move_to(g.pad_farmhand_pos())
	g._interact()
	check(g.money == 470, "already-hired farmhand is not charged again")
	var feed_before: int = g.feed
	for _i in 80:
		g._update_workers(5.0)
	check(g.feed_deposits >= 4, "farmhand harvested and delivered wheat (deposits=%d)" % g.feed_deposits)
	check(g.feed > feed_before, "farmhand filled the feed bin")
	check(g.wheat_harvested >= 4, "farmhand harvested plots")
	var any_cut := false
	for timer in g.plot_timers:
		if int(timer) > 0:
			any_cut = true
	check(any_cut, "farmhand left cut plots regrowing")

	# --- Collector: picks eggs from nests and brings them to the stall crate.
	g._move_to(Vector2(560.0, 760.0))
	for _i in 6:
		g._world_tick()
	check(g.eggs.size() >= 2, "chickens laid eggs")
	var laid: int = g.eggs.size()
	g._move_to(g.pad_collector_pos())
	g._interact()
	check(bool(g.workers["collector"]["hired"]), "collector hired")
	check(g.money == 430, "collector cost paid")
	check(g.workers["collector"]["view"] != null, "collector view spawned")
	check(not g.collector_pad_label.visible, "collector pad disappears once hired")
	var stock_before: int = g.stall_stock
	for _i in 80:
		g._update_workers(5.0)
	check(g.eggs.is_empty(), "collector emptied the nests (%d eggs laid)" % laid)
	check(g.egg_views.is_empty(), "collected egg views removed")
	check(g.stall_stock == stock_before + laid, "collector delivered eggs to the stall crate")

	# --- Seller: serves the customer queue from the crate on its own.
	g._move_to(g.pad_seller_pos())
	g._interact()
	check(g.seller_hired, "seller hired")
	check(g.money == 390, "seller cost paid")
	check(not g.seller_pad_label.visible, "seller pad disappears once hired")
	check(bool(g.world_view.seller_hired), "vendor drawn behind the stall counter")
	g._move_to(Vector2(560.0, 760.0))  # player away: only the seller works
	var earned_before: int = g.earned
	for _i in 160:
		g._world_tick()
		g._update_customers(10.0)
		if g.stall_stock == 0 and g.earned > earned_before:
			break
	check(g.earned > earned_before, "seller sold eggs to waiting customers without the player")
	check(g.stall_stock == 0, "crate emptied by the seller")
	check(g.earned == g.eggs_sold * 10, "each served customer paid egg_value")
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
	g._move_to(Vector2(560.0, 760.0))
	g._world_tick()
	check(g.eggs == [0], "egg laid on the first tick")
	g._move_to(g.world_view.nest_center(0))
	g._interact()
	check(g.carry_eggs == 1, "egg picked up")
	g._move_to(WorldView.STALL_CENTER)
	g._interact()
	check(g.stall_stock == 1, "egg dropped in the crate")
	for _i in 40:
		g._world_tick()
		g._update_customers(10.0)
		if g.finished:
			break
	check(g.finished, "win when a customer pays and earned reaches the goal")
	check(g.eggs == [0], "second egg laid but nothing sold after the winning tick")
	check(not g._joystick_press(Vector2(540.0, 1300.0)), "joystick disabled after winning")
	var queue_before: int = g.queue.size()
	g._world_tick()
	check(g.queue.size() == queue_before, "world frozen after winning")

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
