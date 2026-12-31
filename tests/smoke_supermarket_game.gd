extends Node
## Headless end-to-end smoke test of Supermarket Tycoon (movement prototype).
## Run: godot --headless --path . tests/smoke_supermarket_game.tscn

const Gen := preload("res://games/supermarket/supermarket_generator.gd")
const WorldView := preload("res://games/supermarket/supermarket_world_view.gd")
const WorkerView := preload("res://games/supermarket/supermarket_worker_view.gd")
const CustomerView := preload("res://games/supermarket/supermarket_customer_view.gd")
const Art := preload("res://games/supermarket/supermarket_art.gd")
const Registry := preload("res://core/game_registry.gd")
const TEST_SAVE := "user://test_tycoon_progress.json"
const TEST_DATE := "2001-01-01"
const SUPERMARKET_SCENE := "res://games/supermarket/supermarket_game.tscn"

var _failures := 0
var _bot_pad_cooldown := 0


func _ready() -> void:
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	await _test_daily_and_joystick()
	await _test_art_assets_and_fallback()
	await _test_camera_follow()
	await _test_warehouse_shelves_and_boxes()
	await _test_shoppers_and_checkout()
	await _test_customer_advance_walk_reset()
	await _test_waiting_shopper_pose_reset()
	await _test_pads_and_expand()
	await _test_helpers()
	await _test_normal_speed_rounds()
	await _test_win_and_daily_save()
	await _test_practice_and_menu()

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	Engine.time_scale = 1.0

	print("smoke_supermarket_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func _tiny_level(over: Dictionary = {}) -> Dictionary:
	var lvl := {
		"version": 1, "game": "supermarket", "seed": 1, "difficulty": 1, "tick_ms": 100,
		"starting_money": 30, "starting_shelves": 2, "starting_boxes": 10,
		"item_value": 10, "box_batch_size": 10, "box_batch_cost": 8, "boxes_restock_at": 2,
		"shop_ticks": 3, "shelf_capacity": 2, "queue_capacity": 2,
		"shelf_base_cost": 25, "shelf_cost_growth": 1.25, "max_shelves": 3,
		"shelf_costs": [25, 32, 40, 49, 62],
		"stocker_cost": 30, "stocker_ticks": 2, "cashier_cost": 40, "cashier_ticks": 5,
		"market_upgrade_costs": [20, 30], "market_upgrade_shelves": 1,
		"market_upgrade_capacity": 1, "market_upgrade_queue": 1, "market_upgrade_carry": 1,
		"goal_coins": 10000, "par_ticks": 100, "solution": [],
	}
	for k in over:
		lvl[k] = over[k]
	return lvl


func _spawn(override_level: Dictionary = {}, skip_reload: bool = false) -> Node:
	var scene: PackedScene = load(SUPERMARKET_SCENE)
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


func _has_ui_label(game: Node, needle: String) -> bool:
	for c in game.ui_layer.get_children():
		if c is Label and (c as Label).text.contains(needle):
			return true
	return false


func _practice_session(seed_value: int) -> void:
	GameSession.game_id = "supermarket"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = seed_value
	GameSession.difficulty = 1


func _stock_shelves(game: Node, amounts: Array) -> void:
	game.shelf_stock = amounts.duplicate()
	game._sync_shelves_view()


func _test_daily_and_joystick() -> void:
	print("== supermarket smoke: daily load and joystick ==")
	GameSession.game_id = "supermarket"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g: Node = await _spawn()
	check(g.difficulty == 4, "daily uses daily difficulty 4")
	check(g.mode == "daily", "daily mode")
	check(g.money == 30 and g.market_level == 0, "initial resources")
	check(g.shelves == 2 and g.shelf_stock == [0, 0], "two empty base shelves")
	check(g.warehouse_boxes == 10 and g.carry_boxes == 0, "ten warehouse boxes, nothing carried")
	check(g.carry_cap() == 4, "base carry cap is 4")
	check(g.queue_cap() == int(g.level["queue_capacity"]), "base queue cap from level")
	check(g.player_pos == Vector2(500.0, 960.0), "player starts in the shop aisle")
	check(g.world_camera != null and g.world_camera.zoom.x > 1.0, "playfield camera is zoomed in to reveal the world while walking")
	check(g.world_viewport != null and g.world_viewport.size == Vector2i(952, 1180), "playfield renders through a viewport camera")
	check(g.world_view.max_market_levels == g.market_upgrade_count(), "future market bay slots are tracked for reserved outlines")
	check(g.hud_view != null and g.viewport_rect != null and g.world_ui != null, "fixed HUD and world label layers exist")
	check(g.screen_fx_layer != null, "screen-space FX layer exists")
	check(g.world_view.market_level == 0, "world view market level 0")
	check(g.world_view.unlocked_shelf_slots() == g.max_shelves_cap(), "shelf slots mirror level cap")
	check(g.world_view.shelf_center(0) == WorldView.SHELF_POSITIONS[0], "shelf center helper")
	check(g.world_view.shelf_front_point(0) == WorldView.SHELF_POSITIONS[0] + Vector2(0.0, WorldView.SHELF_FRONT_OFFSET), "shelf front point helper")
	check(g.max_shelves_cap() == int(g.level["max_shelves"]), "base shelf cap mirrors level max")
	check(g.shelf_pad_label.visible and g.shelf_pad_label.text == "SHELF\n%d" % int((g.level["shelf_costs"] as Array)[2]), "shelf pad visible at base cap")
	check(g.expand_pad_label.visible and g.expand_pad_label.text == "EXPAND\n%d" % g.next_expand_cost(), "expand pad label")
	check(g.boxes_pad_label.visible and g.boxes_pad_label.text == "BOXES\n%d" % int(g.level["box_batch_cost"]), "boxes pad label")
	check(g.stocker_pad_label.visible and g.stocker_pad_label.text == "STOCKER\n%d" % g.stocker_cost(), "stocker pad label")
	check(g.cashier_pad_label.visible and g.cashier_pad_label.text == "CASHIER\n%d" % g.cashier_cost(), "cashier pad label")
	check(g.world_view.pads.size() == 5, "five purchase pads visible at start")
	check(g.coins_label.text == "30" and g.boxes_label.text == "0/4" and g.market_label.text == "LV 0/2", "HUD labels")
	check(g.warehouse_label.text == "BOXES 10", "warehouse label")
	check(g.checkout_label.text == "QUEUE 0  SOLD 0", "checkout label")
	check(not bool(g.workers["stocker"]["hired"]) and not g.cashier_hired, "no helpers hired")
	check(g.hint_label.text.contains("WAREHOUSE") or g.hint_label.text.contains("boxes"), "initial hint mentions warehouse boxes")

	# Joystick: HUD strip rejected, drag clamps to radius, movement at 430 px/s.
	check(not g._joystick_press(Vector2(540.0, 100.0)), "joystick press in the top HUD ignored")
	check(g._joystick_press(Vector2(540.0, 1300.0)), "joystick press accepted in play area")
	g._joystick_drag(Vector2(540.0 + 400.0, 1300.0))
	check(g.joystick_knob == Vector2(110.0, 0.0), "knob offset clamped to radius")
	var x0: float = g.player_pos.x
	g._move_player(0.5)
	check(absf(g.player_pos.x - (x0 + 215.0)) < 0.01 and absf(g.player_pos.y - 960.0) < 0.01, "walks right at 430 px/s")
	check(g.moving, "moving flag set")
	g._joystick_drag(Vector2(540.0 + 10.0, 1300.0))
	var pos_before: Vector2 = g.player_pos
	g._move_player(0.5)
	check(g.player_pos == pos_before and not g.moving, "deadzone stops movement")
	g._joystick_drag(Vector2(540.0 - 400.0, 1300.0 - 400.0))
	check(g.joystick_knob.length() <= 110.01 and g.joystick_knob.length() > 109.9, "diagonal knob clamped to radius")
	g._move_player(3.0)
	check(g.player_pos == Vector2(112.0, 440.0), "player clamped to playfield bounds")
	# Facing: walking down shows the front, walking up shows the back.
	g._joystick_drag(Vector2(540.0, 1300.0 + 110.0))
	g._move_player(0.1)
	await get_tree().process_frame
	check(g.player_view.facing == "front", "walking down faces the camera")
	check(g.player_view.last_drawn_facing == "front", "front vector pose is actually drawn")
	g._joystick_drag(Vector2(540.0, 1300.0 - 110.0))
	g._move_player(0.1)
	await get_tree().process_frame
	check(g.player_view.facing == "back", "walking up shows the back")
	check(g.player_view.last_drawn_facing == "back", "back vector pose is actually drawn")
	g._joystick_drag(Vector2(540.0 + 110.0, 1300.0))
	g._move_player(0.1)
	await get_tree().process_frame
	check(g.player_view.facing == "back", "horizontal movement keeps current facing")
	check(g.player_view.last_drawn_facing == "back", "horizontal movement keeps the back vector pose")
	# Sprite loader toggles cleanly and missing sprites keep the vector fallback.
	check(Art.use_art, "supermarket art loader enabled by default")
	Art.use_art = false
	check(Art.texture("supermarket_storefront") == null, "use_art flag disables sprite loading")
	Art.use_art = true
	check(Art.texture("__missing_supermarket_sprite__") == null, "missing sprite returns null for vector fallback")
	Art.clear_cache()
	g._joystick_release()
	check(not g.joystick_active and g.joystick_knob == Vector2.ZERO and not g.moving, "release resets joystick")
	g.queue_free()
	await get_tree().process_frame


func _test_art_assets_and_fallback() -> void:
	print("== supermarket smoke: sprite assets and vector fallback ==")
	var expected_assets := [
		"supermarket_storefront", "supermarket_bay", "supermarket_warehouse",
		"supermarket_checkout", "supermarket_cashier", "supermarket_pad",
		"supermarket_manager", "supermarket_manager_front",
		"supermarket_manager_stocker", "supermarket_manager_front_stocker",
		"supermarket_customer_a", "supermarket_customer_b", "supermarket_customer_c",
		"supermarket_customer_a_back", "supermarket_customer_b_back", "supermarket_customer_c_back",
	]
	Art.use_art = true
	Art.clear_cache()
	for key in expected_assets:
		check(Art.TARGET_HEIGHT.has(key), "%s has a target display height" % key)
		check(ResourceLoader.exists(Art.DIR + key + ".png"), "%s sprite PNG exists" % key)
		var tex := Art.texture(key)
		check(tex != null, "%s sprite loads" % key)
		if tex != null:
			check(tex.get_width() > 0 and tex.get_height() > 0, "%s sprite has pixels" % key)
	check(Art.texture("__missing_supermarket_sprite__") == null, "missing sprite returns null for vector fallback")

	# Vector fallback renders every view when the sprite flag is off.
	Art.use_art = false
	Art.clear_cache()
	check(Art.texture("supermarket_storefront") == null, "use_art off disables committed sprite lookup")
	var world = WorldView.new()
	world.configure(2, [{"stock": 2, "capacity": 4}, {"stock": 1, "capacity": 4}], 4, 2)
	world.set_cashier(true)
	world.set_pads([
		{"id": "shelf", "center": Vector2(600.0, 1240.0), "affordable": true},
		{"id": "expand", "center": Vector2(498.0, 624.0), "affordable": false},
	])
	add_child(world)
	var worker = WorkerView.new()
	worker.setup(114.0, 0)
	add_child(worker)
	var stocker = WorkerView.new()
	stocker.setup(96.0, 1)
	add_child(stocker)
	var customer = CustomerView.new()
	customer.setup(3)
	customer.set_has_item(true)
	customer.set_waiting(true)
	customer.set_facing("back")
	add_child(customer)
	await get_tree().process_frame
	world.queue_redraw()
	worker.queue_redraw()
	stocker.queue_redraw()
	customer.queue_redraw()
	await get_tree().process_frame
	check(customer.last_drawn_facing == "back", "vector fallback still tracks facing")
	check(world.last_drawn_art.is_empty(), "vector fallback draws no world sprites")
	check(worker.last_drawn_sprite == "" and stocker.last_drawn_sprite == "" and customer.last_drawn_sprite == "",
		"vector fallback draws characters without sprites")

	# Sprite pass redraws the same views and uses the actual sprite textures.
	Art.use_art = true
	Art.clear_cache()
	worker.set_facing("back")
	customer.set_facing("front")
	world.queue_redraw()
	worker.queue_redraw()
	stocker.queue_redraw()
	customer.queue_redraw()
	await get_tree().process_frame
	for key in [
		"supermarket_storefront", "supermarket_bay", "supermarket_warehouse",
		"supermarket_checkout", "supermarket_cashier", "supermarket_pad",
	]:
		check(world.last_drawn_art.has(key), "sprite pass draws %s" % key)
	check(world.last_drawn_art.size() == 6, "sprite pass draws only the six world sprites")
	check(worker.last_drawn_facing == "back" and customer.last_drawn_facing == "front",
		"sprite pass tracks directional facing")
	check(worker.last_drawn_sprite == "supermarket_manager",
		"player back draws the manager back sprite")
	check(stocker.last_drawn_sprite == "supermarket_manager_front_stocker",
		"stocker front draws the recoloured front sprite")
	check(customer.last_drawn_sprite == "supermarket_customer_a",
		"customer front draws the shopper front sprite")
	stocker.set_facing("back")
	customer.set_facing("back")
	stocker.queue_redraw()
	customer.queue_redraw()
	await get_tree().process_frame
	check(stocker.last_drawn_sprite == "supermarket_manager_stocker",
		"stocker back draws the recoloured back sprite")
	check(customer.last_drawn_sprite == "supermarket_customer_a_back",
		"customer back draws the shopper back sprite")
	world.queue_free()
	worker.queue_free()
	stocker.queue_free()
	customer.queue_free()
	await get_tree().process_frame
	Art.use_art = true
	Art.clear_cache()


func _test_camera_follow() -> void:
	print("== supermarket smoke: camera follows player at shop edges ==")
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
	_check_player_in_view(g, center_tl, bounds, zoom, "top-left")
	g.moving = true
	for phase in [PI * 0.5, PI * 1.5]:
		g.walk_phase = phase
		g._animate_player(0.0)
		_check_player_in_view(g, center_tl, bounds, zoom, "top-left walking")
	g.moving = false
	g.player_view.position = Vector2.ZERO
	g.player_view.rotation = 0.0
	g.player_view.scale = Vector2.ONE
	g._move_to(Vector2(968.0, 1530.0))
	g._process(0.016)
	await get_tree().process_frame
	var center_br: Vector2 = g.world_camera.get_screen_center_position()
	check(center_br.x > center_tl.x and center_br.y > center_tl.y, "camera pans across the supermarket")
	_check_player_in_view(g, center_br, bounds, zoom, "bottom-right")
	g.moving = true
	for phase in [PI * 0.5, PI * 1.5]:
		g.walk_phase = phase
		g._animate_player(0.0)
		_check_player_in_view(g, center_br, bounds, zoom, "bottom-right walking")
	g.queue_free()
	await get_tree().process_frame


func _check_player_in_view(g: Node, center: Vector2, bounds: Vector2, zoom: float, edge: String) -> void:
	var local_rect: Rect2 = g.player_view.visual_local_rect()
	var corners := [
		local_rect.position,
		Vector2(local_rect.end.x, local_rect.position.y),
		local_rect.end,
		Vector2(local_rect.position.x, local_rect.end.y),
	]
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for corner in corners:
		var world: Vector2 = g.player_pos + g.player_view.transform * (corner as Vector2)
		var screen: Vector2 = (world - center) * zoom + bounds * 0.5
		lo.x = minf(lo.x, screen.x)
		lo.y = minf(lo.y, screen.y)
		hi.x = maxf(hi.x, screen.x)
		hi.y = maxf(hi.y, screen.y)
	check(lo.x >= -0.01 and hi.x <= bounds.x + 0.01 and lo.y >= -0.01 and hi.y <= bounds.y + 0.01,
		"manager fully visible at %s edge (l=%.1f t=%.1f r=%.1f b=%.1f)" % [edge, lo.x, lo.y, hi.x, hi.y])


func _test_warehouse_shelves_and_boxes() -> void:
	print("== supermarket smoke: warehouse boxes -> shelf stock, BOXES pad ==")
	_practice_session(22222)
	var g: Node = await _spawn(_tiny_level())
	g._interact()
	check(g.carry_boxes == 0 and g.warehouse_boxes == 10, "nothing to interact with at start")

	# Pick up boxes at the warehouse while standing there.
	g._move_to(g.WAREHOUSE_POINT)
	g._interact()
	check(g.carry_boxes == 4 and g.warehouse_boxes == 6, "warehouse fills carry to cap")
	check(g.boxes_label.text == "4/4" and g.carry_label.visible and g.carry_label.text == "B4", "carry HUD and badge")
	check(g.warehouse_label.text == "BOXES 6", "warehouse label updates")
	g._interact()
	check(g.carry_boxes == 4 and g.warehouse_boxes == 6, "full carry does not take more while lingering")
	check(g.hint_label.text.contains("shelf"), "hint explains carrying boxes to a shelf")

	# Drop boxes at shelves up to shelf capacity.
	g._move_to(g.world_view.shelf_center(0))
	g._interact()
	check(g.shelf_stock[0] == 2 and g.carry_boxes == 2, "first shelf fills to capacity 2")
	check(g.items_shelved == 2, "items_shelved stat")
	check(int(g.world_view.shelves_info[0]["stock"]) == 2, "world view shelf stock synced")
	check(g.carry_label.text == "B2", "carry badge updates after drop")
	g._interact()
	check(g.shelf_stock[0] == 2 and g.carry_boxes == 2, "full shelf does not take more boxes")
	g._move_to(g.world_view.shelf_center(1))
	g._interact()
	check(g.shelf_stock[1] == 2 and g.carry_boxes == 0, "second shelf takes the rest")
	check(g.items_shelved == 4 and not g.carry_label.visible, "carry empty after second shelf")
	# A full shelf keeps carried boxes in hand.
	g._move_to(g.WAREHOUSE_POINT)
	g._interact()
	check(g.carry_boxes == 4 and g.warehouse_boxes == 2, "second trip picks up four more boxes")
	g._move_to(g.world_view.shelf_center(0))
	g._interact()
	check(g.carry_boxes == 4 and g.shelf_stock[0] == 2, "full shelf leaves carried boxes untouched")

	# BOXES pad buys a warehouse batch (edge-triggered).
	g._move_to(g.pad_boxes_pos())
	g._interact()
	check(g.money == 22 and g.warehouse_boxes == 12 and g.boxes_bought == 1, "BOXES pad buys a batch")
	check(g.boxes_pad_label.text == "BOXES\n8", "BOXES pad price stays visible")
	g._interact()
	check(g.money == 22 and g.warehouse_boxes == 12, "no repeat purchase while lingering")
	g._move_to(Vector2(500.0, 960.0))
	g._interact()

	# Empty warehouse gives nothing; boxes arriving later are picked up if still standing there.
	g.carry_boxes = 0
	g.warehouse_boxes = 0
	g._sync_labels()
	g._move_to(g.WAREHOUSE_POINT)
	g._interact()
	check(g.carry_boxes == 0, "empty warehouse cannot fill carry")
	g.warehouse_boxes = 3
	g._interact()
	check(g.carry_boxes == 3 and g.warehouse_boxes == 0, "standing at warehouse picks up boxes arriving later")

	# Deadlock: no boxes/coins and empty shelves/aisle shows restart guidance.
	g.carry_boxes = 0
	g.warehouse_boxes = 0
	g.shelf_stock = [0, 0]
	g.queue.clear()
	g.shoppers.clear()
	g.money = 7
	g._interact()
	check(g._is_stuck(), "empty market with no coins for boxes is stuck")
	check(g.hint_label.text.contains("restart") or g.hint_label.text.contains("TRY AGAIN"), "stuck hint explains how to restart")
	check(_has_overlay(g, "stuck_overlay.gd"), "stuck overlay shown")
	g.queue_free()
	await get_tree().process_frame


func _test_shoppers_and_checkout() -> void:
	print("== supermarket smoke: shoppers take shelf stock, checkout queue ==")
	_practice_session(22223)
	var g: Node = await _spawn(_tiny_level({"shop_ticks": 3, "shelf_capacity": 3, "queue_capacity": 2}))
	# Stock the shelves through the real warehouse loop.
	g._move_to(g.WAREHOUSE_POINT)
	g._interact()
	g._move_to(g.world_view.shelf_center(0))
	g._interact()
	check(g.shelf_stock[0] == 3 and g.carry_boxes == 1, "shelf 0 filled to capacity 3")
	g._move_to(g.world_view.shelf_center(1))
	g._interact()
	check(g.shelf_stock[1] == 1 and g.carry_boxes == 0, "shelf 1 takes the remaining box")
	var total_stock: int = g._total_shelf_stock()
	check(total_stock == 4, "four items on shelves")

	# Shoppers arrive on the queue flow cadence and take an item.
	g._move_to(Vector2(500.0, 960.0))
	g._interact()
	for _i in 30:
		g._world_tick()
		if g.shoppers.size() > 0:
			break
	check(g.shoppers.size() == 1, "shopper spawned when shelves have stock")
	check(g.shoppers[0]["target_shelf"] >= 0, "shopper picked a stocked shelf")
	g._update_customers(0.1)
	await get_tree().process_frame
	check(g.shoppers[0]["view"].facing == "back", "shopper walking up an aisle shows the back")
	check(g.shoppers[0]["view"].last_drawn_facing == "back", "shopper back vector pose is actually drawn")
	g._update_customers(10.0)
	await get_tree().process_frame
	check(g.shoppers.is_empty() and g.queue.size() == 1, "shopper took an item and joined the queue")
	check(g._total_shelf_stock() == total_stock - 1 and g.items_shopped == 1, "shelf stock decremented into queue")
	check(g.queue[0]["view"].has_item, "shopper view carries the item")
	check(g.queue[0]["view"].facing == "front", "shopper walking down to checkout faces the camera")
	check(g.queue[0]["view"].last_drawn_facing == "front", "shopper front vector pose is actually drawn")
	check(g.checkout_label.text == "QUEUE 1  SOLD 0", "queue label updates")
	g._update_customers(10.0)
	check(bool(g.queue[0]["arrived"]), "front shopper reached queue slot")
	check(g.queue[0]["pos"] == WorldView.QUEUE_SLOTS[0], "front shopper at queue slot 0")
	check(g.queue[0]["view"].waiting, "waiting shopper shows checkout bubble")

	# Nobody serves while the player is away and no cashier is hired.
	g._move_to(Vector2(500.0, 1200.0))
	var earned_before: int = g.earned
	for _i in 10:
		g._world_tick()
	check(g.earned == earned_before and g.queue.size() == 1, "no sale without player or cashier")

	# The player standing at checkout serves the front shopper.
	g._move_to(g.CHECKOUT_CENTER)
	g._world_tick()
	check(g.earned == 10 and g.money == 40 and g.items_sold == 1, "checkout pays item_value")
	check(g.queue.is_empty(), "served shopper removed from queue")
	check(g.checkout_label.text == "QUEUE 0  SOLD 1", "checkout label shows sale")
	check(g.progress_label.text == "Earned 10 / 10000", "progress label updates")
	check(g.customer_served_count >= 1 and not g.leavers.is_empty(), "served shopper walks away")

	# Queue cap limits the arrived queue; checkout serves the arrived queue in a batch.
	_stock_shelves(g, [3, 3])
	g._move_to(Vector2(500.0, 1200.0))
	for _i in 120:
		g._world_tick()
		g._update_customers(10.0)
		g._update_customers(10.0)
		if g.queue.size() >= g.queue_cap():
			break
	check(g.queue.size() == g.queue_cap(), "queue fills to queue_cap")
	check(g.queue.size() == 2, "queue respects tiny level cap 2")
	for _i in 4:
		g._world_tick()
	# Clean up extra waiting shoppers so the cooldown test is deterministic.
	for s in g.shoppers:
		if s["view"] != null and is_instance_valid(s["view"]):
			s["view"].queue_free()
	g.shoppers.clear()
	g._move_to(g.CHECKOUT_CENTER)
	g._world_tick()
	check(g.items_sold == 3 and g.earned == 30, "batch checkout serves both arrived shoppers")
	check(g.queue.is_empty(), "arrived queue cleared in one batch")
	check(g.queue_flow.serve_cooldown == g.PLAYER_SERVE_TICKS, "player serve cooldown starts")
	# A shopper arriving during cooldown waits for the next batch.
	_stock_shelves(g, [3, 3])
	g._spawn_shopper()
	g._update_customers(10.0)
	check(g.queue.size() == 1 and bool(g.queue[0]["arrived"]), "new shopper queued during cooldown")
	g._world_tick()
	check(g.items_sold == 3 and g.queue.size() == 1, "serve cooldown blocks immediate second batch")
	for _i in 3:
		g._world_tick()
	check(g.items_sold == 4 and g.queue.is_empty(), "next batch served after cooldown")

	# A shelf with no stock produces no shoppers.
	_stock_shelves(g, [0, 0])
	g.queue.clear()
	g.shoppers.clear()
	for _i in 40:
		g._world_tick()
	check(g.shoppers.is_empty(), "empty shelves spawn no shoppers")
	g.queue_free()
	await get_tree().process_frame


func _test_customer_advance_walk_reset() -> void:
	print("== supermarket smoke: shopper walk pose resets after advancing ==")
	_practice_session(22224)
	var g: Node = await _spawn(_tiny_level({"shop_ticks": 50, "shelf_capacity": 2, "queue_capacity": 4}))
	_stock_shelves(g, [2, 2])
	g._spawn_shopper()
	g._spawn_shopper()
	g._update_customers(10.0)
	check(g.queue.size() == 2, "two shoppers joined the queue")
	var first: Dictionary = g.queue[0]
	var second: Dictionary = g.queue[1]
	first["pos"] = WorldView.QUEUE_SLOTS[0]
	first["arrived"] = true
	first["view"].position = first["pos"]
	second["pos"] = WorldView.QUEUE_SLOTS[0] + Vector2(0.0, -260.0)
	second["arrived"] = false
	second["view"].position = second["pos"]
	var second_view = second["view"]
	g._update_queue(0.1)
	check(second_view.facing == "front", "advancing shopper turns toward slot 0")
	check(g._serve_ready_queue() == 1, "only the arrived shopper is served")
	var saw_moving := false
	for _i in 20:
		g._update_queue(0.1)
		if not bool(second["arrived"]):
			saw_moving = true
		if bool(second["arrived"]):
			break
	check(saw_moving, "second shopper walks to the front slot")
	check(bool(second["arrived"]) and (second["pos"] as Vector2) == WorldView.QUEUE_SLOTS[0], "second shopper reaches slot 0")
	check(absf(second_view.rotation) < 0.001, "advancing shopper rotation resets on arrival")
	check(second_view.scale.is_equal_approx(Vector2(0.95, 0.95)), "advancing shopper scale resets on arrival")
	g.queue_free()
	await get_tree().process_frame


func _test_waiting_shopper_pose_reset() -> void:
	print("== supermarket smoke: shopper pose resets when waiting at a full queue ==")
	_practice_session(22225)
	var g: Node = await _spawn(_tiny_level({"shop_ticks": 50, "shelf_capacity": 2, "queue_capacity": 2}))
	_stock_shelves(g, [2, 2])
	g.queue = [
		{"view": null, "pos": WorldView.QUEUE_SLOTS[0], "arrived": true, "bob": 0.0},
		{"view": null, "pos": WorldView.QUEUE_SLOTS[1], "arrived": true, "bob": 0.0},
	]
	g._spawn_shopper()
	var view = g.shoppers[0]["view"]
	for _i in 100:
		g._update_shoppers(0.1)
	check(g.shoppers.size() == 1, "shopper waits at the shelf while the checkout queue is full")
	var shelf_idx := int(g.shoppers[0]["target_shelf"])
	check((g.shoppers[0]["pos"] as Vector2).distance_to(g.world_view.shelf_front_point(shelf_idx)) < 0.01,
		"waiting shopper reached the shelf front")
	check(absf(view.rotation) < 0.001, "waiting shopper rotation resets at the shelf")
	check(view.scale.is_equal_approx(Vector2(0.95, 0.95)), "waiting shopper scale resets at the shelf")
	g._update_shoppers(0.1)
	check(absf(view.rotation) < 0.001 and view.scale.is_equal_approx(Vector2(0.95, 0.95)),
		"waiting shopper pose stays reset on later frames")
	g.queue_free()
	await get_tree().process_frame


func _test_pads_and_expand() -> void:
	print("== supermarket smoke: SHELF / EXPAND pads and capacities ==")
	_practice_session(33333)
	var g: Node = await _spawn(_tiny_level({"starting_money": 200, "shop_ticks": 50}))
	check(g.money == 200, "starts with 200 coins")
	check(g.max_shelves_cap() == 3 and g.world_view.unlocked_shelf_slots() == 3, "tiny base shelf cap is 3")
	check(g.shelf_pad_label.visible and g.shelf_pad_label.text == "SHELF\n%d" % int((g.level["shelf_costs"] as Array)[2]), "shelf pad visible at base cap")
	check(g.expand_pad_label.visible and g.expand_pad_label.text == "EXPAND\n20", "expand pad label")
	check(g.world_view.pads.size() == 5, "five purchase pads visible at start")
	# Build the third shelf, reaching the base cap.
	g._move_to(g.pad_shelf_pos())
	g._interact()
	var cost2 := int((g.level["shelf_costs"] as Array)[2])
	check(g.shelves == 3 and g.shelf_stock.size() == 3, "third shelf built at SHELF pad")
	check(g.money == 200 - cost2 and g.shelves_built == 1, "shelf cost paid")
	check(int(g.world_view.shelves_info.size()) == 3, "world view shelf added")
	check(not g.shelf_pad_label.visible, "shelf pad hides at base cap")
	# Hidden SHELF pad at cap does not react.
	var money_at_cap: int = g.money
	g._move_to(Vector2(500.0, 960.0))
	g._interact()
	g._move_to(g.pad_shelf_pos())
	g._interact()
	check(g.money == money_at_cap and not _has_ui_label(g, "EXPAND FIRST"), "hidden SHELF pad stays silent at cap")
	# First market expansion.
	g._move_to(Vector2(500.0, 960.0))
	g._interact()
	var expand_pad_before: Vector2 = g.pad_expand_pos()
	g._move_to(expand_pad_before)
	g._interact()
	check(g.market_level == 1 and g.money == money_at_cap - 20, "first market expansion bought")
	check(g.max_shelves_cap() == 4 and g.carry_cap() == 5, "expansion raises shelf cap and carry cap")
	check(g.shelf_capacity() == 3 and g.queue_cap() == 3, "expansion raises shelf capacity and queue cap")
	check(g.world_view.unlocked_shelf_slots() == 4, "world view unlocks fourth shelf slot")
	check(g.world_view.max_market_levels == g.market_upgrade_count(), "world view still tracks all reserved market bays")
	check(g.pad_expand_pos() != expand_pad_before, "expand pad moves to the next bay footprint")
	check(g.shelf_pad_label.visible and g.shelf_pad_label.text == "SHELF\n%d" % int((g.level["shelf_costs"] as Array)[3]), "shelf pad appears after expansion")
	g._interact()
	check(g.market_level == 1 and g.money == money_at_cap - 20, "no repeat expansion while lingering")
	g._move_to(Vector2(500.0, 960.0))
	g._interact()
	# Build the fourth shelf at the expanded cap.
	g._move_to(g.pad_shelf_pos())
	g._interact()
	check(g.shelves == 4 and g.shelf_stock.size() == 4, "fourth shelf built")
	var money_at_cap2: int = g.money
	check(money_at_cap2 == money_at_cap - 20 - int((g.level["shelf_costs"] as Array)[3]), "fourth shelf cost paid")
	check(not g.shelf_pad_label.visible, "shelf pad hides at expanded cap")
	g._move_to(Vector2(500.0, 960.0))
	g._interact()
	g._move_to(g.pad_shelf_pos())
	g._interact()
	check(g.money == money_at_cap2 and not _has_ui_label(g, "EXPAND FIRST"), "hidden SHELF pad stays silent at expanded cap")
	# Second expansion.
	g._move_to(Vector2(500.0, 960.0))
	g._interact()
	g._move_to(g.pad_expand_pos())
	g._interact()
	check(g.market_level == 2 and g.money == money_at_cap2 - 30, "second market expansion bought")
	check(g.max_shelves_cap() == 5 and g.carry_cap() == 6, "second expansion raises shelf and carry caps")
	check(g.shelf_capacity() == 4 and g.queue_cap() == 4, "second expansion raises capacity and queue caps")
	check(g.world_view.unlocked_shelf_slots() == 5, "world view unlocks fifth shelf slot")
	check(not g.expand_pad_label.visible, "expand pad hides when maxed")
	check(g.shelf_pad_label.visible and g.shelf_pad_label.text == "SHELF\n%d" % int((g.level["shelf_costs"] as Array)[4]), "shelf pad returns at higher cap")
	var money_at_max: int = g.money
	g._move_to(Vector2(500.0, 960.0))
	g._interact()
	g._move_to(g.pad_expand_pos())
	g._interact()
	check(g.money == money_at_max and not _has_ui_label(g, "MARKET MAX"), "hidden EXPAND pad stays silent at max level")
	# BOXES pad + upgraded carry fills and drops up to the new shelf capacity.
	g._move_to(Vector2(500.0, 960.0))
	g._interact()
	g._move_to(g.pad_boxes_pos())
	g._interact()
	check(g.money == money_at_max - 8 and g.warehouse_boxes == 20, "BOXES pad adds a batch")
	g._move_to(g.WAREHOUSE_POINT)
	g._interact()
	check(g.carry_boxes == 6 and g.warehouse_boxes == 14, "upgraded carry fills to cap 6 at warehouse")
	check(g.boxes_label.text == "6/6", "carry HUD shows 6/6")
	g._move_to(g.world_view.shelf_center(0))
	g._interact()
	check(g.shelf_stock[0] == 4 and g.carry_boxes == 2, "upgraded shelf capacity accepts four boxes")
	g.queue_free()
	await get_tree().process_frame


func _test_helpers() -> void:
	print("== supermarket smoke: CASHIER and STOCKER helpers ==")
	# --- Cashier serves the checkout queue without the player. ---
	_practice_session(44444)
	var g: Node = await _spawn(_tiny_level({"starting_money": 500, "goal_coins": 100000, "shop_ticks": 50, "queue_capacity": 4}))
	check(g.stocker_cost() == 30 and g.cashier_cost() == 40, "helper prices")
	g._move_to(g.pad_cashier_pos())
	g._interact()
	check(g.cashier_hired and g.money == 460, "cashier hired")
	check(bool(g.world_view.cashier_hired), "cashier drawn behind the checkout desk")
	check(not g.cashier_pad_label.visible, "cashier pad disappears once hired")
	g._interact()
	check(g.money == 460, "no repeat cashier hire while in zone")
	_stock_shelves(g, [2, 2])
	g._move_to(Vector2(500.0, 960.0))
	var earned_before: int = g.earned
	for _i in 160:
		g._world_tick()
		g._update_customers(10.0)
		g._update_customers(10.0)
		if g.earned > earned_before:
			break
	check(g.earned > earned_before, "cashier served a shopper without the player at checkout")
	check(g.player_pos.distance_to(g.CHECKOUT_CENTER) > g.CHECKOUT_RADIUS, "player stayed away from checkout")
	g.queue_free()
	await get_tree().process_frame

	# --- Stocker moves warehouse boxes to shelves and auto-buys batches. ---
	_practice_session(44445)
	var g2: Node = await _spawn(_tiny_level({"starting_money": 500, "goal_coins": 100000, "starting_boxes": 4, "shelf_capacity": 2, "shop_ticks": 50}))
	g2._move_to(g2.pad_stocker_pos())
	g2._interact()
	check(bool(g2.workers["stocker"]["hired"]) and g2.money == 470, "stocker hired")
	check(g2.workers["stocker"]["view"] != null, "stocker view spawned")
	check(not g2.stocker_pad_label.visible, "stocker pad disappears once hired")
	g2._move_to(Vector2(500.0, 960.0))
	g2._interact()
	var st_view = g2.workers["stocker"]["view"]
	g2._update_workers(0.1)
	await get_tree().process_frame
	check(st_view.facing == "back", "stocker walking up to warehouse shows the back")
	check(st_view.last_drawn_facing == "back", "stocker back vector pose is actually drawn")
	g2._update_workers(5.0)
	check(absf(st_view.rotation) < 0.001 and st_view.scale.is_equal_approx(Vector2.ONE), "stocker pose resets on arrival")
	g2._update_workers(0.1)
	await get_tree().process_frame
	check(st_view.facing == "front", "stocker walking down to a shelf faces the camera")
	check(st_view.last_drawn_facing == "front", "stocker front vector pose is actually drawn")
	var shelved_before: int = g2.items_shelved
	for _i in 80:
		g2._update_workers(5.0)
		g2._world_tick()
		if int(g2.shelf_stock[0]) + int(g2.shelf_stock[1]) > 0:
			break
	check(g2.items_shelved > shelved_before, "stocker restocked a shelf from the warehouse")
	check(g2._total_shelf_stock() > 0, "shelf stock increased via stocker")
	# Auto-buy boxes at threshold when the stocker is working.
	g2.shelf_stock = [g2.shelf_capacity(), g2.shelf_capacity()]
	g2._sync_shelves_view()
	g2.shoppers.clear()
	g2.queue.clear()
	g2.warehouse_boxes = 0
	g2.money = 100
	g2.boxes_bought = 0
	g2._world_tick()
	check(g2.warehouse_boxes == int(g2.level["box_batch_size"]), "stocker auto-buys boxes at threshold")
	check(g2.money == 92 and g2.boxes_bought == 1, "auto-buy pays box batch cost")
	g2.queue_free()
	await get_tree().process_frame


func _test_normal_speed_rounds() -> void:
	print("== supermarket smoke: normal-speed rounds vs par windows ==")
	GameSession.game_id = "supermarket"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 4242
	GameSession.difficulty = 1
	for d in range(1, 7):
		var params := Gen.difficulty_params(d)
		var lvl := Gen.generate(4242, d)
		var g: Node = await _spawn(lvl)
		var res := _run_normal_speed_bot(g, int(params["par_max_ticks"]) + 200)
		var ticks := int(res["ticks"])
		check(bool(res["won"]), "d=%d normal-speed bot wins" % d)
		check(ticks >= int(params["par_min_ticks"]), "d=%d normal-speed round >= par min (%d >= %d)" % [d, ticks, int(params["par_min_ticks"])])
		check(ticks <= int(params["par_max_ticks"]), "d=%d normal-speed round <= par max (%d <= %d)" % [d, ticks, int(params["par_max_ticks"])])
		g.queue_free()
		await get_tree().process_frame
	# A high-goal difficulty 6 level also fits the intended window.
	var params6 := Gen.difficulty_params(6)
	var lvl6 := Gen.generate(5006, 6)
	var g6: Node = await _spawn(lvl6)
	var res6 := _run_normal_speed_bot(g6, int(params6["par_max_ticks"]) + 200)
	var ticks6 := int(res6["ticks"])
	check(bool(res6["won"]), "high-goal d6 normal-speed bot wins")
	check(ticks6 >= int(params6["par_min_ticks"]) and ticks6 <= int(params6["par_max_ticks"]),
		"high-goal d6 normal-speed round in par window (%d in %d..%d)" % [ticks6, int(params6["par_min_ticks"]), int(params6["par_max_ticks"])])
	g6.queue_free()
	await get_tree().process_frame


func _run_normal_speed_bot(g: Node, max_ticks: int) -> Dictionary:
	_bot_pad_cooldown = 0
	var ticks := 0
	for _i in max_ticks:
		if g.finished:
			break
		var target := _bot_decide_target(g)
		_bot_drive_to(g, target, 0.1)
		g._update_workers(0.1)
		g._update_customers(0.1)
		g._interact()
		g._world_tick()
		if _bot_pad_cooldown > 0:
			_bot_pad_cooldown -= 1
		ticks += 1
	return {"won": g.finished, "ticks": ticks}


func _bot_drive_to(g: Node, target: Vector2, delta: float) -> void:
	var to: Vector2 = target - g.player_pos
	if to.length() > 4.0:
		g.joystick_active = true
		g.joystick_knob = to.normalized() * g.JOYSTICK_RADIUS
	else:
		g.joystick_active = false
		g.joystick_knob = Vector2.ZERO
	g._move_player(delta)


func _bot_has_shelf_space(g: Node) -> bool:
	for s in g.shelf_stock:
		if int(s) < g.shelf_capacity():
			return true
	return false


func _bot_nearest_shelf_space(g: Node) -> int:
	var best := -1
	var best_dist := INF
	for i in g.shelves:
		if int(g.shelf_stock[i]) >= g.shelf_capacity():
			continue
		var d: float = g.player_pos.distance_to(g.world_view.shelf_center(i))
		if d < best_dist:
			best_dist = d
			best = i
	return best


func _bot_pad_target(g: Node, pad_pos: Vector2, zone: PadZone) -> Vector2:
	if zone.inside:
		return pad_pos + Vector2(0.0, 130.0)
	return pad_pos


func _bot_want_pad(g: Node) -> Vector2:
	if _bot_pad_cooldown > 0:
		return Vector2.INF
	var stocker_hired: bool = bool(g.workers["stocker"]["hired"])
	if not stocker_hired and g.money >= g.stocker_cost():
		return _bot_pad_target(g, g.pad_stocker_pos(), g.pad_stocker)
	if stocker_hired and not g.cashier_hired and g.money >= g.cashier_cost():
		return _bot_pad_target(g, g.pad_cashier_pos(), g.pad_cashier)
	var expand_cost: int = g.next_expand_cost()
	if expand_cost >= 0 and g.shelves >= g.max_shelves_cap() \
			and g.money >= expand_cost + int(g.level["box_batch_cost"]):
		return _bot_pad_target(g, g.pad_expand_pos(), g.pad_expand)
	var shelf_cost: int = g.next_shelf_cost()
	if shelf_cost >= 0 and g.money >= shelf_cost + int(g.level["box_batch_cost"]):
		return _bot_pad_target(g, g.pad_shelf_pos(), g.pad_shelf)
	if not stocker_hired and g.warehouse_boxes <= int(g.level["boxes_restock_at"]) \
			and g.money >= int(g.level["box_batch_cost"]):
		return _bot_pad_target(g, g.pad_boxes_pos(), g.pad_boxes)
	return Vector2.INF


func _bot_decide_target(g: Node) -> Vector2:
	var pad := _bot_want_pad(g)
	if pad != Vector2.INF:
		return pad
	if g.carry_boxes > 0:
		var si := _bot_nearest_shelf_space(g)
		if si >= 0:
			return g.world_view.shelf_center(si)
	var stock_total: int = g._total_shelf_stock()
	var cap_total: int = int(g.shelves) * int(g.shelf_capacity())
	if g.carry_boxes == 0 and g.warehouse_boxes > 0 and _bot_has_shelf_space(g):
		if stock_total * 10 <= cap_total * 7 or g.queue.size() < 2:
			return g.WAREHOUSE_POINT
	if _bot_has_shelf_space(g) and g.warehouse_boxes > 0 and stock_total * 4 <= cap_total * 2:
		return g.WAREHOUSE_POINT
	return g.CHECKOUT_CENTER


func _test_win_and_daily_save() -> void:
	print("== supermarket smoke: win and daily save ==")
	GameSession.game_id = "supermarket"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g: Node = await _spawn(_tiny_level({
		"goal_coins": 10, "item_value": 10, "starting_boxes": 2,
		"shelf_capacity": 2, "shop_ticks": 2, "queue_capacity": 2,
	}))
	g._move_to(g.WAREHOUSE_POINT)
	g._interact()
	check(g.carry_boxes == 2 and g.warehouse_boxes == 0, "picked up the two starting boxes")
	g._move_to(g.world_view.shelf_center(0))
	g._interact()
	check(g.shelf_stock[0] == 2 and g.carry_boxes == 0, "stocked shelf 0")
	g._move_to(Vector2(500.0, 960.0))
	g._interact()
	for _i in 60:
		g._world_tick()
		g._update_customers(10.0)
		g._update_customers(10.0)
		if not g.queue.is_empty() and bool(g.queue[0]["arrived"]):
			break
	check(not g.queue.is_empty() and bool(g.queue[0]["arrived"]), "shopper reached checkout")
	g._move_to(g.CHECKOUT_CENTER)
	for _i in 80:
		g._world_tick()
		if g.finished:
			break
	check(g.finished, "win when checkout revenue reaches the goal")
	check(g.items_sold == 1 and g.earned == 10, "one item sold on the winning tick")
	check(g.screen_fx_layer.get_child_count() > 0, "win confetti plays on the fixed screen-space FX layer")
	check(not g._joystick_press(Vector2(540.0, 1300.0)), "joystick disabled after winning")
	var q_before: int = g.queue.size()
	g._world_tick()
	check(g.queue.size() == q_before, "world frozen after winning")
	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(g, "win_overlay.gd"), "win overlay shown")
	var saved := SaveManager.get_daily_result("supermarket", TEST_DATE)
	check(not saved.is_empty(), "supermarket daily result saved")
	check(int(saved.get("goal_coins", 0)) == 10, "goal saved")
	check(int(saved.get("market_level", -1)) == 0, "market_level stat saved")
	check(int(saved.get("shelves", -1)) == 2, "shelves stat saved")
	check(int(saved.get("items_sold", -1)) == 1, "items_sold stat saved")
	check(int(saved.get("items_shopped", -1)) == 1, "items_shopped stat saved")
	check(int(saved.get("items_shelved", -1)) == 2, "items_shelved stat saved")
	check(int(saved.get("boxes_bought", -1)) == 0, "boxes_bought stat saved")
	check(int(saved.get("time_ms", 0)) > 0, "time saved")
	check(SaveManager.current_streak("supermarket", TEST_DATE) == 1, "supermarket streak is 1")
	g.queue_free()
	await get_tree().process_frame


func _test_practice_and_menu() -> void:
	print("== supermarket smoke: practice + difficulty menu ==")
	GameSession.game_id = "supermarket"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 12345
	GameSession.difficulty = 1
	var g: Node = await _spawn()
	var dp1 := Gen.difficulty_params(1)
	check(g.difficulty == 1, "practice difficulty 1")
	check(int(g.level["max_shelves"]) == int(dp1["max_shelves"]), "practice d1 level from generator")
	check((g.level["market_upgrade_costs"] as Array).size() == 2, "practice d1 has two market upgrades")
	g.earned = int(g.level["goal_coins"])
	g._interact()
	check(g.finished, "practice finishes on the goal")
	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(g, "win_overlay.gd"), "practice win overlay shown")
	check(SaveManager.practice_best_time_ms("supermarket") > 0, "practice best recorded")
	g.queue_free()
	await get_tree().process_frame

	SaveManager.set_difficulty_override(0)
	GameSession.game_id = "supermarket"
	GameSession.mode = "daily"
	GameSession.date_string = "2001-01-02"
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g2: Node = await _spawn({}, true)
	var menu = _find_menu(g2)
	check(menu != null, "supermarket scene has hamburger menu")
	if menu != null:
		check(menu.game_id == "supermarket" and menu.mode == "daily", "menu wired for supermarket daily")
		menu.open_drawer()
		check(menu.is_open(), "menu drawer opens")
		check(menu._options_box.get_child_count() == 7, "menu lists Default + levels 1..6")
		menu.select_level(2)
		check(SaveManager.get_difficulty_override() == 2, "menu saves difficulty override")
		check(not menu.is_open(), "menu closes after selection")
		check(GameSession.difficulty == Registry.resolve_difficulty("supermarket", "daily", 2), "callback resolves supermarket difficulty")
		check(GameSession.difficulty == 2, "supermarket daily override level 2")
	var g3: Node = await _spawn()
	check(g3.difficulty == 2, "restarted game uses new difficulty")
	check(int(g3.level["max_shelves"]) == int(Gen.difficulty_params(2)["max_shelves"]), "restarted game has level 2 market")
	g2.queue_free()
	g3.queue_free()
	await get_tree().process_frame
