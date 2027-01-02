extends Node
## Headless end-to-end smoke test of Lumber Tycoon.
## Run: godot --headless --path . tests/smoke_lumber_game.tscn

const Gen := preload("res://games/lumber/lumber_generator.gd")
const Iso := preload("res://games/lumber/lumber_iso.gd")
const WorldView := preload("res://games/lumber/lumber_world_view.gd")
const Art := preload("res://games/lumber/lumber_art.gd")
const Registry := preload("res://core/game_registry.gd")
const TEST_SAVE := "user://test_lumber_progress.json"
const TEST_DATE := "2001-01-01"
const LUMBER_SCENE := "res://games/lumber/lumber_game.tscn"
const EXPECTED_ART := [
	"lumber_sawmill", "lumber_plank_stack", "lumber_log", "lumber_chair", "lumber_table",
	"lumber_robot_arm", "lumber_worker_front", "lumber_worker_back",
	"lumber_customer_a", "lumber_customer_b", "lumber_truck",
]

var _failures := 0


func _ready() -> void:
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	await _test_daily_load_and_guide()
	await _test_joystick_and_camera()
	await _test_full_guided_chain()
	await _test_guide_waits_for_affordable_conveyor()
	await _test_carry_max_indicators()
	await _test_dam_and_fishing()
	await _test_pads_and_capacities()
	await _test_machines_and_automated_guides()
	await _test_stuck_overlay()
	await _test_win_and_daily_save()
	await _test_practice_and_menu()

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	Engine.time_scale = 1.0

	print("smoke_lumber_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func _tiny_level(over: Dictionary = {}) -> Dictionary:
	var lvl := {
		"version": 1, "game": "lumber", "seed": 1, "difficulty": 1, "tick_ms": 100,
		"starting_money": 30, "starting_saws": 1, "starting_logs": 2,
		"chair_value": 12, "table_value": 30,
		"pond_capacity": 6, "river_ticks": 2, "river_window_ticks": 16, "log_capacity": 6,
		"plank_capacity": 4, "chair_capacity": 2, "table_capacity": 2,
		"queue_capacity": 2, "carry_capacity": 2, "plank_carry": 4,
		"saw_ticks": 2, "chair_ticks": 2, "table_ticks": 2, "max_saws": 2,
		"saw_base_cost": 25, "saw_cost_growth": 1.25, "saw_costs": [25, 32, 40, 49],
		"conveyor_cost": 30, "conveyor_ticks": 2, "feeder_ticks": 2,
		"craftbot_ticks": 2, "loader_cost": 40, "dam_cost": 40,
		"loader_ticks": 2, "server_ticks": 2,
		"yard_upgrade_costs": [20, 30], "yard_upgrade_saws": 1,
		"yard_upgrade_planks": 1, "yard_upgrade_chairs": 1,
		"yard_upgrade_tables": 1, "yard_upgrade_carry": 1,
		"yard_upgrade_plank_carry": 1,
		"goal_coins": 10000, "par_ticks": 100, "solution": [],
	}
	for k in over:
		lvl[k] = over[k]
	return lvl


func _spawn(override_level: Dictionary = {}, skip_reload: bool = false) -> Node:
	var scene: PackedScene = load(LUMBER_SCENE)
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
	GameSession.game_id = "lumber"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = seed_value
	GameSession.difficulty = 1


func _advance(g: Node, ticks: int) -> void:
	for _i in ticks:
		g._world_tick()
		g._update_trucks(8.0)
		g._update_customers(8.0)


func _wait_for(g: Node, predicate: Callable, max_ticks: int = 160) -> bool:
	var n := 0
	while n < max_ticks:
		if bool(predicate.call()):
			return true
		_advance(g, 1)
		n += 1
	return bool(predicate.call())


func _gather_log(g: Node) -> bool:
	if g.carry_logs > 0:
		return true
	g._move_to(WorldView.RIVER_CENTER)
	var n := 0
	while g.carry_logs <= 0 and n < 160:
		_advance(g, 1)
		g._interact()
		n += 1
	return g.carry_logs > 0


func _craft_chair_cycle(g: Node) -> void:
	# Assumes the player is near the mill; catches a river log, saws a plank,
	# picks it and crafts a chair.
	if g.carry_logs <= 0:
		_gather_log(g)
	g._move_to(WorldView.SAWMILL_CENTER)
	g._interact()
	_start_saw_until_planks(g, 1)
	while g.carry_planks < 1:
		g.pickup_cd = 0
		g._move_to(WorldView.STACK_CENTER)
		g._interact()
		if g.carry_planks < 1:
			_advance(g, 1)
	g._move_to(WorldView.CHAIR_BENCH_POS)
	g._interact()
	_wait_for(g, func() -> bool: return g.chairs >= 1, 80)


func _craft_table_cycle(g: Node) -> void:
	_start_saw_until_planks(g, 2)
	while g.carry_planks < 2:
		g.pickup_cd = 0
		g._move_to(WorldView.STACK_CENTER)
		g._interact()
		if g.carry_planks < 2:
			_advance(g, 2)
	g._move_to(WorldView.TABLE_BENCH_POS)
	g._interact()
	_wait_for(g, func() -> bool: return g.tables >= 1, 80)


func _start_saw_until_planks(g: Node, count: int) -> void:
	var n := 0
	while g.plank_stack < count and n < 240:
		if g.log_pile <= 0:
			if g.carry_logs <= 0:
				_gather_log(g)
			g._move_to(WorldView.SAWMILL_CENTER)
			g._interact()
		else:
			g._move_to(WorldView.SAWMILL_CENTER)
		_advance(g, 1)
		n += 1


func _serve_chair(g: Node) -> bool:
	_wait_for(g, func() -> bool: return not g.customers.is_empty(), 80)
	g._update_customers(8.0)
	g._move_to(WorldView.SHOP_COUNTER_CENTER)
	var before: int = g.chairs_sold
	_wait_for(g, func() -> bool: return g.chairs_sold > before, 80)
	return g.chairs_sold > before


func _serve_table(g: Node) -> bool:
	_wait_for(g, func() -> bool: return not g.trucks.is_empty(), 100)
	g._update_trucks(8.0)
	g._move_to(WorldView.DOCK_CENTER)
	var before: int = g.tables_sold
	_wait_for(g, func() -> bool: return g.tables_sold > before, 80)
	return g.tables_sold > before


func _test_daily_load_and_guide() -> void:
	print("== lumber smoke: daily load and guided objective card ==")
	GameSession.game_id = "lumber"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g: Node = await _spawn()
	check(g.difficulty == 4, "daily uses daily difficulty 4")
	check(g.mode == "daily", "daily mode")
	check(g.money == 30 and g.earned == 0, "initial coins and earned")
	check(g.saws == int(g.level["starting_saws"]), "starting saws")
	check(g.saw_timers == [0], "saw timers initialised")
	check(g.pond == 0 and g.river_logs == [] and not g.dam_bought, "river flows, no pond or dam yet")
	check(g.log_pile == int(g.level["starting_logs"]), "intake starts stocked")
	check(g.plank_stack == 0 and g.chairs == 0 and g.tables == 0, "empty stack and shops")
	check(g.carry_logs == 0 and g.carry_planks == 0, "empty carry")
	check(g.yard_level == 0 and g.chair_timer == 0 and g.table_timer == 0, "base yard and idle benches")
	check(not g.conveyor_bought and not g.feeder_bought and not g.craftbot_bought and not g.loader_bought and not g.server_bought, "no machines bought")
	check(Iso.iso(0.0, 0.0) == Vector2(540.0, 960.0), "isometric projection origin")
	check(is_equal_approx(Iso.HALF_W / Iso.HALF_H, 2.0), "isometric board uses a 2:1 tile ratio matching the sprites")
	check(WorldView.POND_CENTER.distance_to(Iso.iso(-10.0, -4.0)) < 1.0, "pond sits on its isometric tile")
	check(WorldView.SAWMILL_CENTER.distance_to(Iso.iso(-3.5, -3.5)) < 1.0, "sawmill sits on its isometric tile centre")
	check(WorldView.STACK_CENTER.distance_to(Iso.iso(2.5, -3.5)) < 1.0, "plank stack sits on its isometric tile")
	check(WorldView.DOCK_CENTER.distance_to(Iso.iso(9.6, 5.1)) < 1.0, "truck dock sits on its isometric tile")
	check(WorldView.SHOP_COUNTER_CENTER.distance_to(Iso.iso(4.0, 10.0)) < 1.0, "shop counter sits on its isometric tile")
	check(WorldView.TRUCK_QUEUE_SLOTS[1].x < WorldView.TRUCK_QUEUE_SLOTS[0].x and WorldView.TRUCK_QUEUE_SLOTS[1].y > WorldView.TRUCK_QUEUE_SLOTS[0].y, "truck queue runs diagonally along the isometric road")
	check(WorldView.SHOP_QUEUE_SLOTS[1].x > WorldView.SHOP_QUEUE_SLOTS[0].x and WorldView.SHOP_QUEUE_SLOTS[1].y > WorldView.SHOP_QUEUE_SLOTS[0].y, "people queue runs diagonally along the plaza")
	check(g.player_pos == Vector2(540.0, 1110.0), "player starts between the stations")
	check(g.world_camera != null and g.world_camera.zoom.x > 1.0, "playfield camera is zoomed")
	check(g.world_viewport != null and g.world_viewport.size == Vector2i(952, 1180), "playfield renders through a viewport")
	check(g.world_camera.position_smoothing_enabled, "camera follow is smoothed")
	check(g.river_flow != null and g.river_flow.get_parent() == g.world_viewport, "animated river flow layer is in the playfield")
	check(g.machine_view != null and g.machine_view.get_parent() == g.world_viewport, "machine layer is in the playfield")
	check(g.river_flow != null and g.river_flow.log_progresses == [], "river flow starts without catchable logs")
	check(g.world_view.reserved_yard_bay_count() == 2, "both yard bays reserved at start")
	check(g.hud_view != null and g.hud_view.get_parent() == g.ui_layer, "HUD pills live on the fixed UI layer")
	check(g.coins_label.get_parent() == g.ui_layer and g.carry_hud_label.get_parent() == g.ui_layer, "HUD labels stay fixed")
	check(g.sawmill_label.get_parent() == g.world_ui and g.saw_pad_label.get_parent() == g.world_ui, "world labels move with the camera")
	check(g.world_ui.get_parent() == g.world_viewport, "world labels render inside the playfield viewport")
	check(g.guide_marker.get_parent() == g.world_viewport, "guide marker renders in the world viewport")
	check(g.guide_view != null and g.guide_view.get_parent() == g.guide_root, "guide card is in the fixed UI layer")
	check(g.guide_step_label.text == "STEP 1/9", "guide starts at step 1 of 9")
	check(g.guide_title_label.text.contains("RIVER"), "first objective is catching logs from the river")
	check(g.guide_active and g.guide_route_visible and g.guide_marker.active, "guide marker active at start")
	check(g.guide_target == WorldView.RIVER_CENTER, "first guide target is the river flow")
	check(g.guide_index == 0 and g.guide_marker.target == WorldView.RIVER_CENTER, "guide index and marker target")
	check(g.coins_label.text == "30", "coins HUD label")
	check(g.carry_hud_label.text == "L0 P0", "carry HUD label")
	check(g.yard_label.text == "LV 0/2", "yard HUD label")
	check(g.pond_label.text == "RIVER LOGS 0", "river label")
	check(g.sawmill_label.text == "INTAKE 6/10  SAWS 1", "sawmill label")
	check(g.stack_label.text == "STACK 0/6", "stack label")
	check(g.shop_label.text == "SHOP 0/4  PEOPLE 0", "shop label")
	check(g.dock_label.text.contains("DOCK 0/4"), "dock label")
	check(not g.conveyor_label.visible, "conveyor label hidden until bought")
	check(g.world_view.pads.size() == 8, "eight purchase pads visible at start")
	check(g.conveyor_pad_label.visible and g.conveyor_pad_label.text == "CONVEYOR\n%d" % g.conveyor_cost(), "conveyor pad label")
	check(g.dam_pad_label.visible and g.dam_pad_label.text == "DAM\n%d" % g.dam_cost(), "dam pad label")
	check(g.saw_pad_label.visible and g.saw_pad_label.text == "SAW\n%d" % g.next_saw_cost(), "saw pad label")
	check(g.feeder_pad_label.visible and g.feeder_pad_label.text == "FEEDER\n%d" % g.feeder_cost(), "feeder pad label")
	check(g.yard_pad_label.visible and g.yard_pad_label.text == "YARD\n%d" % g.next_yard_cost(), "yard pad label")
	check(g.craftbot_pad_label.visible and g.craftbot_pad_label.text == "CRAFTBOT\n%d" % g.craftbot_cost(), "craftbot pad label")
	check(g.server_pad_label.visible and g.server_pad_label.text == "SERVER\n%d" % g.server_cost(), "server pad label")
	check(g.loader_pad_label.visible and g.loader_pad_label.text == "LOADER\n%d" % g.loader_cost(), "loader pad label")
	# Pads sit next to the action they upgrade.
	check(g.pad_conveyor_pos().distance_to(WorldView.RIVER_CENTER) < 300.0, "conveyor pad is near the river action")
	check(g.pad_dam_pos().distance_to(WorldView.RIVER_CENTER) < 220.0, "dam pad sits on the river bank")
	check(g.pad_feeder_pos().distance_to(WorldView.SAWMILL_CENTER) < 230.0, "feeder pad is near the sawmill")
	check(g.pad_craftbot_pos().distance_to(WorldView.TABLE_BENCH_POS) < 180.0, "craftbot pad is near the workshop benches")
	check(g.pad_server_pos().distance_to(WorldView.SHOP_COUNTER_CENTER) < 230.0, "server pad is near the shop counter")
	check(g.pad_loader_pos().distance_to(WorldView.DOCK_CENTER) < 230.0, "loader pad is near the truck dock")
	Art.use_art = false
	check(Art.texture("lumber_sawmill") == null, "use_art flag disables sprite lookup")
	Art.use_art = true
	Art.clear_cache()
	check(Art.texture("__missing_lumber_asset__") == null, "missing sprite falls back to vector art")
	for asset_name in EXPECTED_ART:
		var asset_path := "res://games/lumber/assets/%s.png" % asset_name
		check(ResourceLoader.exists(asset_path), "%s sprite exists" % asset_name)
		var tex := Art.texture(asset_name)
		check(tex != null and tex.get_width() > 0 and tex.get_height() > 0, "%s sprite loads" % asset_name)
		check(Art.TARGET_HEIGHT.has(asset_name), "%s has a target height" % asset_name)
	g.player_view.set_facing("front")
	check(g.player_view._art_key() == "lumber_worker_front", "player front sprite key")
	g.player_view.set_facing("back")
	check(g.player_view._art_key() == "lumber_worker_back", "player back sprite key")
	_advance(g, 6)
	check(g.river_logs.size() > 0, "river stream spawns catchable logs")
	check(g.river_flow.log_progresses.size() == g.river_logs.size(), "river flow view mirrors active river logs")
	check(g.guide_target != WorldView.RIVER_CENTER or g.logs_gathered > 0 or g.guide_index > 0, "guide follows the passing river log")
	check(Registry.title("lumber") == "LUMBER TYCOON", "registry title")
	check(ResourceLoader.exists(Registry.scene_path("lumber")), "lumber scene registered")
	g.queue_free()
	await get_tree().process_frame


func _test_joystick_and_camera() -> void:
	print("== lumber smoke: joystick, guided camera and target framing ==")
	_practice_session(55556)
	var g: Node = await _spawn(_tiny_level())
	check(not g._joystick_press(Vector2(540.0, 100.0)), "joystick press in the top HUD ignored")
	check(g._joystick_press(Vector2(540.0, 1300.0)), "joystick press accepted in the play area")
	g._joystick_drag(Vector2(940.0, 1300.0))
	check(g.joystick_knob == Vector2(110.0, 0.0), "knob offset clamped to radius")
	var x0: float = g.player_pos.x
	g._move_player(0.5)
	check(absf(g.player_pos.x - (x0 + 215.0)) < 0.01, "walks right at 430 px/s")
	check(g.moving, "moving flag set")
	g._joystick_drag(Vector2(550.0, 1300.0))
	var before: Vector2 = g.player_pos
	g._move_player(0.5)
	check(g.player_pos == before and not g.moving, "deadzone stops movement")
	g._joystick_release()
	check(not g.joystick_active and g.joystick_knob == Vector2.ZERO, "release resets joystick")

	g.manual_sim = false
	g.world_camera.position_smoothing_enabled = false
	g._move_to(Vector2(900.0, 1500.0))
	for _i in 40:
		g._update_camera(0.05)
	check(g.guide_target == WorldView.RIVER_CENTER, "guide target is the river flow")
	check(g.world_camera.position.distance_to(g.player_pos) > 120.0, "guided camera frames player together with the next objective")
	check(g.world_camera.zoom.x < 1.49 and g.world_camera.zoom.x >= 1.15, "guided camera zooms out to fit the target")
	g._move_to(WorldView.RIVER_CENTER + Vector2(0.0, 90.0))
	for _i in 40:
		g._update_camera(0.05)
	check(absf(g.world_camera.zoom.x - 1.5) < 0.03, "camera returns to close follow zoom near the objective")
	g.guide_index = 9
	for _i in 40:
		g._update_camera(0.05)
	check(absf(g.world_camera.zoom.x - 1.5) < 0.03, "free-play camera stays at follow zoom near the target")
	g.queue_free()
	await get_tree().process_frame


func _test_full_guided_chain() -> void:
	print("== lumber smoke: guided chain log -> saw -> chair & table -> two shops ==")
	_practice_session(77777)
	var g: Node = await _spawn(_tiny_level({"starting_money": 30, "goal_coins": 10000}))
	# Step 1: catch a floating log from the flowing river.
	g._move_to(WorldView.RIVER_CENTER)
	var caught := _wait_for(g, func() -> bool: return g.carry_logs >= 1, 120)
	check(caught and g.logs_gathered >= 1, "catching a passing river log adds it to carry")
	check(g.guide_index == 1, "guide advances to step 2 after first catch")
	check(g.guide_title_label.text.contains("SAWMILL"), "guide card shows the sawmill step")
	check(g.guide_marker.target == WorldView.SAWMILL_CENTER, "marker moves to the sawmill")
	var carry_before: int = g.carry_logs
	g._interact()
	check(g.carry_logs == carry_before, "catch cooldown stops instant double catch")
	_advance(g, 1)
	# Step 2: deliver to sawmill.
	g._move_to(WorldView.SAWMILL_CENTER)
	g._interact()
	check(g.carry_logs == 0 and g.log_pile == 3 and g.logs_deposited >= 1, "logs dropped into sawmill intake")
	check(g.guide_index == 2, "guide advances to step 3 after deposit")
	check(g.guide_title_label.text.contains("PLANK"), "guide card asks to cut a plank")
	# Step 3: start saw and wait for a plank stack.
	g._world_tick()
	check(g.saw_timers[0] == 2 and g.log_pile == 2, "standing at the sawmill starts a saw")
	_advance(g, 2)
	check(g.plank_stack >= 1 and g.planks_cut >= 1, "saw deposits a plank in the yard stack")
	check(g.guide_index >= 3, "guide reaches the plank pickup step")
	# Step 4: pick a plank from the stack.
	g._move_to(Vector2(540.0, 1110.0))
	_advance(g, 2)
	g.pickup_cd = 0
	g._move_to(WorldView.STACK_CENTER)
	g._interact()
	check(g.carry_planks == 1 and g.planks_picked == 1, "picked a plank from the yard stack")
	check(g.guide_index == 4, "guide advances to the chair crafting step")
	check(g.guide_target == WorldView.CHAIR_BENCH_POS, "guide targets the chair bench with a carried plank")
	# Step 5: craft chair at the chair bench.
	g._move_to(WorldView.CHAIR_BENCH_POS)
	g._interact()
	check(g.carry_planks == 0 and g.chair_timer == 2, "chair bench consumes one plank and starts crafting")
	_advance(g, 2)
	check(g.chairs == 1 and g.chairs_made == 1, "chair reaches the shop stock")
	check(g.guide_index == 5, "guide advances to the chair serving step")
	# Step 6: serve a chair to a person at the shop counter.
	check(_serve_chair(g), "person served a chair at the shop counter")
	check(g.chairs == 0 and g.chairs_sold == 1 and g.earned == 12 and g.money == 42, "chair pays 12 coins")
	check(g.guide_index == 6, "guide advances to the table crafting step")
	# Produce two planks and craft a table.
	_start_saw_until_planks(g, 2)
	while g.carry_planks < 2:
		g.pickup_cd = 0
		g._move_to(WorldView.STACK_CENTER)
		g._interact()
		if g.carry_planks < 2:
			_advance(g, 2)
	check(g.carry_planks >= 2, "carried two planks for a table")
	check(g.guide_target == WorldView.TABLE_BENCH_POS, "guide targets the table bench with two carried planks")
	g._move_to(WorldView.TABLE_BENCH_POS)
	g._interact()
	check(g.carry_planks <= 0 and g.table_timer == 2, "table bench consumes two planks and starts crafting")
	_advance(g, 2)
	check(g.tables == 1 and g.tables_made == 1, "table reaches the dock stock")
	check(g.guide_index == 7, "guide advances to the table serving step")
	# Step 8: serve table to a truck.
	check(_serve_table(g), "truck served a table at the dock")
	check(g.tables == 0 and g.tables_sold == 1 and g.earned == 42 and g.money == 72, "table pays 30 coins")
	check(g.guide_index == 8, "guide advances to the conveyor step")
	check(g.guide_title_label.text == "Buy a CONVEYOR at the river bank pad", "guide asks for the conveyor machine")
	check(g.guide_progress_label.text.contains("72") and g.guide_progress_label.text.contains("30"), "guide shows saved coins vs conveyor cost")
	check(g.guide_target == g.pad_conveyor_pos(), "guide target is the conveyor pad")
	g._move_to(g.pad_conveyor_pos())
	g._interact()
	check(g.conveyor_bought and g.money == 42, "conveyor machine bought")
	check(g.guide_index == 9, "guide completes all 9 tutorial steps")
	check(g.guide_step_label.text == "GOAL", "guide card switches to the coin goal")
	check(g.guide_title_label.text.contains("coins"), "goal card shows coin target")
	check(g.guide_progress_label.text.begins_with("Earned"), "goal card shows earned progress")
	g.queue_free()
	await get_tree().process_frame


func _test_guide_waits_for_affordable_conveyor() -> void:
	print("== lumber smoke: guide waits until the conveyor is affordable ==")
	_practice_session(13579)
	var lvl := _tiny_level({"starting_money": 30, "conveyor_cost": 80, "goal_coins": 10000})
	var g: Node = await _spawn(lvl)
	_craft_chair_cycle(g)
	check(_serve_chair(g), "first chair sale leaves 42 coins")
	check(g.money == 42, "42 coins after one chair sale")
	check(g.guide_index == 6, "guide still needs crafting/serving steps")
	_craft_table_cycle(g)
	check(_serve_table(g), "first table sale leaves 72 coins")
	check(g.money == 72 and g.guide_index == 8, "guide reaches the conveyor step at 72 coins")
	check(g.guide_title_label.text.contains("more coins"), "card asks for missing conveyor coins")
	check(g.guide_progress_label.text.begins_with("Coins 72 / 80"), "card shows coin progress toward the conveyor")
	check(g.guide_target != g.pad_conveyor_pos(), "marker does not target an unaffordable conveyor pad")
	check(g.guide_route_visible and g.guide_marker.active, "route line guides the production loop while saving for the conveyor")
	# One more chair sale makes the conveyor affordable without adding money.
	_craft_chair_cycle(g)
	check(_serve_chair(g), "second chair sale makes the conveyor affordable")
	check(g.money == 84 and g.guide_index == 8, "guide remains on conveyor step at 84 coins")
	check(g.guide_title_label.text == "Buy a CONVEYOR at the river bank pad", "card switches to the conveyor pad once affordable")
	check(g.guide_target == g.pad_conveyor_pos(), "marker targets the conveyor pad once affordable")
	check(g.guide_marker.active, "route line shows for the affordable pad")
	g._move_to(g.pad_conveyor_pos())
	g._interact()
	check(g.conveyor_bought and g.money == 4, "conveyor bought from earned coins only")
	check(g.guide_index == 9, "guide completes after buying the conveyor")
	g.queue_free()
	await get_tree().process_frame


func _test_carry_max_indicators() -> void:
	print("== lumber smoke: carry MAX indicators ==")
	_practice_session(24680)
	var g: Node = await _spawn(_tiny_level({"starting_money": 300, "carry_capacity": 2, "plank_carry": 2, "pond_capacity": 10}))
	# Fill log carry to the cap by catching logs from the river.
	g._move_to(WorldView.RIVER_CENTER)
	var fill_n := 0
	while g.carry_logs < 2 and fill_n < 180:
		_advance(g, 1)
		g._interact()
		fill_n += 1
	check(g.carry_logs == 2, "log carry filled to cap from the river")
	g.manual_sim = true
	g._sync_labels()
	check(g.carry_label.text.contains("MAX") and g.carry_label.text.contains("L2"), "player carry label shows MAX at log cap")
	check(g.carry_label.get_theme_color("font_color") == Color("#ff9f43"), "player carry label changes color at cap")
	check(g.carry_hud_label.get_theme_color("font_color") == Color("#ff9f43"), "HUD carry number changes color at cap")
	# Full plank carry with stocked manual channels must not point at the stack.
	g.carry_logs = 0
	g.carry_planks = g.plank_carry_cap()
	g.chairs = g.chair_capacity()
	g.tables = g.table_capacity()
	g.plank_stack = 1
	g.guide_index = 9
	g._sync_labels()
	check(g.guide_target == WorldView.SHOP_COUNTER_CENTER, "full-carry guide points at the stocked shop counter")
	g.chairs = 0
	g.chair_timer = -1
	g._sync_labels()
	check(g.guide_target == WorldView.DOCK_CENTER, "full-carry guide points at the stocked truck dock")
	g.chairs = 0
	g.tables = 0
	g.chair_timer = 0
	g.carry_planks = 0
	g.plank_stack = 0
	g._sync_labels()
	# Conveyor MAX: full belt with a full intake holds 4 logs and shows MAX.
	g._move_to(Vector2(540.0, 1110.0))
	g.log_pile = g.log_capacity()
	g.money = 300
	g._move_to(g.pad_conveyor_pos())
	g._interact()
	check(g.conveyor_bought, "conveyor bought for MAX test")
	for _i in 30:
		_advance(g, 1)
		if g.conveyor_items.size() >= 4:
			break
	check(g.conveyor_items.size() == 4, "conveyor carries its full cap of 4 logs")
	check(g.conveyor_label.visible and g.conveyor_label.text == "CONVEYOR 4/4 MAX", "conveyor label shows MAX at cap")
	check(g.conveyor_label.get_theme_color("font_color") == Color("#ff9f43"), "conveyor label changes color at cap")
	g.queue_free()
	await get_tree().process_frame


func _test_dam_and_fishing() -> void:
	print("== lumber smoke: flowing river, expiry and DAM pond upgrade ==")
	_practice_session(11223)
	var g: Node = await _spawn(_tiny_level({
		"starting_money": 200, "river_ticks": 2, "river_window_ticks": 4,
		"pond_capacity": 4, "dam_cost": 40,
	}))
	_advance(g, 1)
	check(g.river_logs.size() == 1 and g.river_logs[0] == 4, "river spawns a catchable log with its window")
	_advance(g, 8)
	check(g.river_logs.size() <= 3, "missed river logs expire after their window")
	var all_valid := true
	for t in g.river_logs:
		if int(t) <= 0 or int(t) > int(g.level["river_window_ticks"]):
			all_valid = false
	check(all_valid, "active river log timers stay within the catch window")
	check(g.river_flow.log_progresses.size() == g.river_logs.size(), "river flow mirrors active logs")
	# Buy the DAM upgrade on the river bank pad.
	check(g.dam_cost() == 40, "dam cost from level")
	g._move_to(g.pad_dam_pos())
	g._interact()
	check(g.dam_bought and g.money == 160, "dam bought from its river bank pad")
	check(not g.dam_pad_label.visible, "dam pad hides once built")
	check(g.world_view.dam_bought, "world view shows the dam and pond")
	check(g.river_logs.is_empty(), "dam replaces the flowing river stream")
	check(g.guide_target == WorldView.POND_CENTER, "guide moves to the dam pond")
	_advance(g, 12)
	check(g.pond == 4, "dam pond fills up to its capacity and retains logs")
	check(g.pond_label.text == "POND 4/4", "pond label shows retained logs")
	g.pickup_cd = 0
	g._move_to(WorldView.POND_CENTER)
	g._interact()
	check(g.carry_logs == 1 and g.pond == 3 and g.logs_gathered == 1, "picking from the dam pond adds a carried log")
	check(g.pond_label.text == "POND 3/4", "pond label updates after picking")
	check(g.guide_index >= 1, "first caught log advances the guide")
	g.queue_free()
	await get_tree().process_frame


func _test_pads_and_capacities() -> void:
	print("== lumber smoke: pads, caps and yard upgrade ==")
	_practice_session(88888)
	var lvl := _tiny_level({"starting_money": 200})
	var g: Node = await _spawn(lvl)
	check(g.max_saws_cap() == 2, "base saw cap")
	check(g.plank_capacity() == 4 and g.chair_capacity() == 2 and g.table_capacity() == 2, "base stock capacities")
	check(g.carry_cap() == 2 and g.plank_carry_cap() == 4, "base carry capacities")
	check(g.next_saw_cost() == 32, "next saw cost at index 1")
	g._move_to(g.pad_saw_pos())
	g._interact()
	check(g.saws == 2 and g.money == 168, "saw bought and charged")
	check(g.next_saw_cost() == -1, "saw pad hidden at cap")
	g._move_to(g.pad_yard_pos())
	g._interact()
	check(g.yard_level == 1, "yard upgraded")
	check(g.max_saws_cap() == 3, "yard upgrade adds a saw slot")
	check(g.plank_capacity() == 5 and g.chair_capacity() == 3 and g.table_capacity() == 3, "yard upgrade expands stocks")
	check(g.carry_cap() == 3 and g.plank_carry_cap() == 5, "yard upgrade expands carries")
	check(g.world_view.reserved_yard_bay_count() == 1, "one reserved yard bay remains")
	g._move_to(g.pad_yard_pos() + Vector2(10.0, 0.0))
	g.money = 0
	g.pad_yard.reset()
	g._interact()
	check(g.yard_level == 1 and g.money == 0, "unaffordable yard upgrade rejected")
	g.money = 1000
	g._interact()
	check(g.yard_level == 1, "pad purchase is edge triggered")
	g.queue_free()
	await get_tree().process_frame


func _test_machines_and_automated_guides() -> void:
	print("== lumber smoke: machines automate the chain and hide automated route lines ==")
	_practice_session(99999)
	var lvl := _tiny_level({"starting_money": 800, "pond_capacity": 10})
	var g: Node = await _spawn(lvl)
	# Buys all five machines through their nearby pads.
	g._move_to(g.pad_conveyor_pos())
	g._interact()
	check(g.conveyor_bought, "conveyor bought")
	g._move_to(g.pad_feeder_pos())
	g._interact()
	check(g.feeder_bought, "feeder bought")
	g._move_to(g.pad_craftbot_pos())
	g._interact()
	check(g.craftbot_bought, "craftbot bought")
	g._move_to(g.pad_server_pos())
	g._interact()
	check(g.server_bought, "server bought")
	g._move_to(g.pad_loader_pos())
	g._interact()
	check(g.loader_bought, "loader bought")
	check(g.machines_bought == 5, "machines_bought counts all five")
	g._sync_labels()
	check(g.machine_view.conveyor_bought and g.machine_view.feeder_bought and g.machine_view.craftbot_bought and g.machine_view.server_bought and g.machine_view.loader_bought, "machine view mirrors bought machines")
	# Automated guide steps hide the dashed route line.
	for pair in [[0, "conveyor"], [2, "feeder"], [4, "craftbot"], [5, "server"], [7, "loader"]]:
		var idx := int(pair[0])
		g.guide_index = idx
		g._sync_labels()
		check(not g.guide_route_visible and not g.guide_marker.active, "route line hidden for automated step %d" % idx)
		check(g.guide_step_label.text.contains("AUTO"), "step card marks step %d automated" % idx)
	# The player is far away: machines must run the whole chain.
	g._move_to(Vector2(540.0, 1110.0))
	var earned_before: int = g.earned
	var n := 0
	while (g.chairs_sold <= 0 or g.tables_sold <= 0) and n < 600:
		_advance(g, 1)
		n += 1
	check(g.logs_gathered > 0 and g.planks_cut > 0, "conveyor and feeder run the early chain")
	check(g.chairs_made > 0 and g.tables_made > 0, "craftbot runs both benches")
	check(g.chairs_sold > 0 and g.tables_sold > 0, "server and loader serve both channels")
	check(g.earned > earned_before, "machines earn coins without the player")
	g.queue_free()
	await get_tree().process_frame


func _test_stuck_overlay() -> void:
	print("== lumber smoke: stuck overlay ==")
	_practice_session(12121)
	var lvl := _tiny_level({"starting_saws": 0, "starting_money": 0, "starting_logs": 0, "goal_coins": 10000})
	var g: Node = await _spawn(lvl)
	check(g.saws == 0 and g._is_stuck(), "no saws and broke is stuck")
	g._check_end()
	await get_tree().process_frame
	check(g.stuck_shown and _has_overlay(g, "stuck_overlay.gd"), "stuck overlay shown")
	check(g.hint_label.text.contains("TRY AGAIN") or g.hint_label.text.contains("No saws"), "stuck hint explains reset")
	g.queue_free()
	await get_tree().process_frame


func _test_win_and_daily_save() -> void:
	print("== lumber smoke: win, daily save and streak ==")
	GameSession.game_id = "lumber"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var lvl := _tiny_level({"starting_money": 30, "goal_coins": 12, "starting_logs": 0})
	var g: Node = await _spawn(lvl)
	check(g.money == 30, "override level used")
	_craft_chair_cycle(g)
	check(g.chairs == 1 and g.chairs_made == 1, "chair crafted before win")
	check(_serve_chair(g), "chair sold to hit the 12-coin goal")
	await get_tree().create_timer(0.5).timeout
	check(g.finished, "win reached when earned reaches goal")
	check(g.earned >= 12, "earned meets goal")
	check(_has_overlay(g, "win_overlay.gd"), "win overlay shown")
	var res: Dictionary = SaveManager.get_daily_result("lumber", TEST_DATE)
	check(not res.is_empty(), "daily result saved for lumber")
	check(int(res.get("goal_coins", -1)) == 12, "saved goal coins")
	check(int(res.get("time_ms", 0)) > 0, "saved time")
	check(res.has("chairs_made") and res.has("tables_made") and res.has("chairs_sold") and res.has("tables_sold") and res.has("machines_bought") and res.has("planks_cut"), "saved lumber stats")
	check(SaveManager.current_streak("lumber", TEST_DATE) == 1, "streak starts at 1")
	g.queue_free()
	await get_tree().process_frame


func _test_practice_and_menu() -> void:
	print("== lumber smoke: practice mode and menu ==")
	_practice_session(54321)
	var g: Node = await _spawn(_tiny_level({"starting_money": 40, "goal_coins": 10, "starting_logs": 0}))
	check(g.mode == "practice", "practice mode")
	check(g.difficulty == 1, "practice difficulty from session")
	var menu: Node = _find_menu(g)
	check(menu != null, "hamburger menu attached")
	g.test_skip_reload = true
	g._on_difficulty_changed(5)
	check(GameSession.difficulty == 5, "difficulty override resolved through registry")
	g.earned = int(g.level["goal_coins"])
	g._check_end()
	await get_tree().create_timer(0.5).timeout
	check(g.finished, "practice win")
	check(SaveManager.practice_best_time_ms("lumber") > 0, "practice best time saved")
	g.queue_free()
	await get_tree().process_frame
