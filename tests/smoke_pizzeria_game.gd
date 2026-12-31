extends Node
## Headless end-to-end smoke test of Pizza Tycoon (movement prototype).
## Run: godot --headless --path . tests/smoke_pizzeria_game.tscn

const Gen := preload("res://games/pizzeria/pizzeria_generator.gd")
const WorldView := preload("res://games/pizzeria/pizzeria_world_view.gd")
const Art := preload("res://games/pizzeria/pizzeria_art.gd")
const Registry := preload("res://core/game_registry.gd")
const TEST_SAVE := "user://test_tycoon_progress.json"
const TEST_DATE := "2001-01-01"
const PIZZERIA_SCENE := "res://games/pizzeria/pizzeria_game.tscn"
const HUD_START := 30
const EXPECTED_ART := [
	"pizzeria_chef", "pizzeria_chef_front",
	"pizzeria_chef_gardener", "pizzeria_chef_gardener_front",
	"pizzeria_chef_runner", "pizzeria_chef_runner_front",
	"pizzeria_cashier",
	"pizzeria_customer_a", "pizzeria_customer_b", "pizzeria_customer_c",
	"pizzeria_customer_a_back", "pizzeria_customer_b_back", "pizzeria_customer_c_back",
	"pizzeria_oven", "pizzeria_pizza", "pizzeria_prep_table", "pizzeria_counter",
	"pizzeria_tomato_ripe", "pizzeria_tomato_grow", "pizzeria_pad",
]

var _failures := 0


func _ready() -> void:
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	await _test_daily_and_joystick()
	await _test_vector_fallback()
	await _test_camera_follow()
	await _test_tomatoes_to_sauce()
	await _test_pizzas_and_customer_queue()
	await _test_customer_advance_walk_reset()
	await _test_signposts()
	await _test_carry_bonus()
	await _test_hire_helpers()
	await _test_win_and_daily_save()
	await _test_practice_and_menu()
	_test_alternating_streak()

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	Engine.time_scale = 1.0

	print("smoke_pizzeria_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func _tiny_level(over: Dictionary = {}) -> Dictionary:
	var lvl := {
		"version": 1, "game": "pizzeria", "seed": 1, "difficulty": 1, "tick_ms": 100,
		"starting_money": 30, "starting_ovens": 1, "starting_sauce": 10,
		"pizza_value": 10, "sauce_bag_size": 10, "sauce_bag_cost": 8, "sauce_restock_at": 2,
		"tray_capacity": 2, "bake_ticks": 3, "oven_capacity": 1,
		"oven_base_cost": 25, "oven_cost_growth": 1.25, "max_ovens": 3,
		"oven_costs": [25, 32, 40, 49, 62],
		"gardener_cost": 30, "gardener_ticks": 2, "cashier_cost": 40, "cashier_ticks": 5,
		"kitchen_upgrade_costs": [20, 30], "kitchen_upgrade_ovens": 1,
		"kitchen_upgrade_slots": 1, "kitchen_upgrade_tray": 1,
		"goal_coins": 10000, "par_ticks": 100, "solution": [],
	}
	for k in over:
		lvl[k] = over[k]
	return lvl


func _spawn(override_level: Dictionary = {}, skip_reload: bool = false) -> Node:
	var scene: PackedScene = load(PIZZERIA_SCENE)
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
	GameSession.game_id = "pizzeria"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = seed_value
	GameSession.difficulty = 1


func _test_daily_and_joystick() -> void:
	print("== pizzeria smoke: daily load and joystick ==")
	GameSession.game_id = "pizzeria"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g: Node = await _spawn()
	check(g.difficulty == 4, "daily uses daily difficulty 4")
	check(g.mode == "daily", "daily mode")
	check(g.ovens == 1 and g.money == 30 and g.sauce == 10, "initial resources")
	check(g.carry_tomatoes == 0 and g.carry_pizzas == 0, "nothing carried at start")
	check(g.player_pos == Vector2(430.0, 740.0), "player starts in the yard")
	check(g.world_camera != null and g.world_camera.zoom.x > 1.0, "playfield camera is zoomed in to reveal the world while walking")
	check(g.world_viewport != null and g.world_viewport.size == Vector2i(952, 1180), "playfield renders through a viewport camera")
	check(g.world_view.get_parent() == g.world_viewport and g.player_root.get_parent() == g.world_viewport, "world and player live inside the viewport")
	check(g.counter_label.get_parent() == g.world_ui and g.world_ui.get_parent() == g.world_viewport, "world labels move with the viewport camera")
	check(g.joystick_view.get_parent() == g and g.viewport_rect.get_parent() == g, "joystick and playfield frame stay fixed outside the viewport")
	check(g.hud_view != null and g.hud_view.get_parent() == g.ui_layer, "HUD pills draw on the fixed UI canvas layer")
	check(g.screen_fx_layer != null and g.screen_fx_layer.get_parent() == g, "screen-space FX layer is outside the viewport")
	check(g.world_view.max_kitchen_levels == g.kitchen_upgrade_count(), "future kitchen bay slots are tracked for reserved outlines")
	check(g.world_view.reserved_kitchen_bay_count() == 2, "unbuilt kitchen bays draw reserved footprints")
	check(g.oven_views.size() == 1, "one oven view")
	check(g.pizza_views.is_empty() and g.ready_pizzas.is_empty(), "no ready_pizzas at start")
	check(g.plot_timers.size() == 9, "nine tomato plots")
	var all_ripe := true
	for t in g.plot_timers:
		if int(t) != 0:
			all_ripe = false
	check(all_ripe, "plots start ripe")
	check(g.kitchen_level == 0 and g.pass_slot_count() == int(g.level["oven_capacity"]), "base kitchen")
	check(not g.finished, "not finished at start")
	check(g.counter_stock == 0 and g.queue.is_empty(), "empty counter and queue at start")
	check(g.next_oven_cost() == int((g.level["oven_costs"] as Array)[1]), "next oven cost from table")
	check(g.oven_pad_label.visible and g.oven_pad_label.text == "OVEN\n%d" % g.next_oven_cost(), "oven pad label")
	check(g.kitchen_pad_label.visible and g.kitchen_pad_label.text == "KITCHEN\n%d" % int((g.level["kitchen_upgrade_costs"] as Array)[0]), "kitchen pad label")
	check(g.gardener_pad_label.visible and g.gardener_pad_label.text == "GARDENER\n%d" % g.gardener_cost(), "gardener pad label")
	check(g.runner_pad_label.visible and g.runner_pad_label.text == "RUNNER\n%d" % g.runner_cost(), "runner pad label")
	check(g.cashier_pad_label.visible and g.cashier_pad_label.text == "CASHIER\n%d" % g.cashier_cost(), "cashier pad label")
	check(g.world_view.pads.size() == 5, "five purchase pads drawn in the world")
	check(g.pad_oven_pos() != g.pad_kitchen_pos() and g.pad_gardener_pos() != g.pad_runner_pos(), "pads sit at different world spots")
	check(g.pad_oven_pos().y > 700.0 and g.pad_oven_pos().x < 300.0, "oven pad lives by the kitchen")
	check(g.pad_gardener_pos().y > 1000.0 and g.pad_gardener_pos().x < 700.0, "gardener pad lives by the tomatoes field")
	check(g.pad_cashier_pos().y > 1200.0, "cashier pad lives by the market counter")
	check(g.gardener_cost() == int(g.level["gardener_cost"]), "gardener costs pizzeriaer_cost")
	check(g.cashier_cost() == int(g.level["cashier_cost"]), "cashier costs cashier_cost")
	check(g.runner_cost() > 0 and g.runner_cost() % 5 == 0, "runner cost rounded to 5")
	check(g.counter_label.text == "PASS 0  QUEUE 0", "counter label")
	check(g.coins_label.text == "30" and g.sauce_label.text == "10", "HUD labels")
	check(not g.workers["gardener"]["hired"] and not g.workers["runner"]["hired"] and not g.cashier_hired, "no helpers hired")
	check(g.hint_label.text.contains("PREP TABLE") or g.hint_label.text.contains("tomatoes"), "initial hint mentions tomatoes/sauce")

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
	# Facing: moving up shows the back, moving down shows the front, horizontal keeps facing.
	g._joystick_drag(Vector2(540.0, 1300.0 + 110.0))
	g._move_player(0.1)
	check(g.player_view.facing == "front", "walking down faces the camera")
	g._joystick_drag(Vector2(540.0, 1300.0 - 110.0))
	g._move_player(0.1)
	check(g.player_view.facing == "back", "walking up shows the back")
	g._joystick_drag(Vector2(540.0 + 110.0, 1300.0))
	g._move_player(0.1)
	check(g.player_view.facing == "back", "horizontal movement keeps the current facing")
	check(g.player_view.has_method("set_facing"), "player view exposes directional facing")
	# Art loader: the generated sprite kit loads when use_art is on, while the
	# flag off and missing textures keep the vector fallback.
	var prev_use_art: bool = Art.use_art
	Art.clear_cache()
	check(Art.use_art, "pizzeria art loader defaults to use_art on")
	check(EXPECTED_ART.size() == 20, "pizzeria sprite kit expects 20 assets")
	var assets_list := FileAccess.get_file_as_string("res://tools/art/assets.txt")
	var missing_art: Array = []
	var missing_prompts: Array = []
	for asset_name in EXPECTED_ART:
		var tex: Texture2D = Art.texture(asset_name)
		var import_path := "res://games/pizzeria/assets/%s.png.import" % asset_name
		if tex == null or tex.get_width() <= 0 or tex.get_height() <= 0:
			missing_art.append(asset_name)
		elif not Art.TARGET_HEIGHT.has(asset_name) or not FileAccess.file_exists(import_path):
			missing_art.append(asset_name + "(meta)")
		if not assets_list.contains(asset_name):
			missing_prompts.append(asset_name)
	check(missing_art.is_empty(), "all pizzeria sprites load with target heights and .import sidecars (%s)" % ", ".join(missing_art))
	check(missing_prompts.is_empty(), "every pizzeria sprite prompt is listed in tools/art/assets.txt (%s)" % ", ".join(missing_prompts))
	check(Art.texture("__missing_pizzeria_sprite__") == null, "missing pizzeria sprite falls back to vector")
	Art.use_art = false
	Art.clear_cache()
	var leaked_art: Array = []
	for asset_name in EXPECTED_ART:
		if Art.texture(asset_name) != null:
			leaked_art.append(asset_name)
	check(leaked_art.is_empty(), "art loader forces vector fallback when use_art is off (%s)" % ", ".join(leaked_art))
	Art.use_art = prev_use_art
	Art.clear_cache()
	check(ResourceLoader.exists("res://games/pizzeria/pizzeria_art.gd") and ResourceLoader.exists("res://games/pizzeria/pizzeria_hud_view.gd"), "sprite loader and HUD view scripts exist")
	g._joystick_release()
	check(not g.joystick_active and g.joystick_knob == Vector2.ZERO and not g.moving, "release resets joystick")
	g.queue_free()
	await get_tree().process_frame


func _test_vector_fallback() -> void:
	print("== pizzeria smoke: vector fallback with use_art off ==")
	_practice_session(55556)
	Art.use_art = false
	Art.clear_cache()
	var g: Node = await _spawn(_tiny_level({"bake_ticks": 1}))
	check(g.player_view != null and g.world_view != null, "views still build on the vector fallback path")
	g._move_to(g.world_view.plot_center(0))
	g._interact()
	check(g.carry_tomatoes == 1, "vector fallback still harvests tomatoes")
	g._move_to(WorldView.PREP_CENTER)
	g._interact()
	check(g.sauce == 11 and g.carry_tomatoes == 0, "vector fallback still turns tomatoes into sauce")
	g._move_to(Vector2(560.0, 760.0))
	g._world_tick()
	check(g.ready_pizzas == [0] and g.pizza_views.has(0), "vector fallback still bakes a pizza on the pass")
	g.queue_free()
	await get_tree().process_frame
	Art.use_art = true
	Art.clear_cache()


func _test_camera_follow() -> void:
	print("== pizzeria smoke: camera follows player at playfield edges ==")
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
	_check_pizzaiolo_in_view(g, center_tl, bounds, zoom, "top-left")
	g._move_to(Vector2(968.0, 1530.0))
	g._process(0.016)
	await get_tree().process_frame
	var center_br: Vector2 = g.world_camera.get_screen_center_position()
	check(center_br.x > center_tl.x and center_br.y > center_tl.y, "camera pans across the kitchen")
	_check_pizzaiolo_in_view(g, center_br, bounds, zoom, "bottom-right")
	g.queue_free()
	await get_tree().process_frame


func _check_pizzaiolo_in_view(g: Node, center: Vector2, bounds: Vector2, zoom: float, edge: String) -> void:
	# Conservative drawing bounds of the 114 px chef vector sprite around player_root.
	var half_w := 114.0 * 0.38
	var top_off := -114.0 * 0.86
	var bottom_off := 114.0 * 0.52
	var root_screen: Vector2 = (g.player_pos - center) * zoom + bounds * 0.5
	var left := root_screen.x - half_w * zoom
	var right := root_screen.x + half_w * zoom
	var top := root_screen.y + top_off * zoom
	var bottom := root_screen.y + bottom_off * zoom
	check(left >= -0.01 and right <= bounds.x + 0.01 and top >= -0.01 and bottom <= bounds.y + 0.01,
		"pizzaiolo fully visible at %s edge (l=%.1f r=%.1f t=%.1f b=%.1f)" % [edge, left, right, top, bottom])


func _test_tomatoes_to_sauce() -> void:
	print("== pizzeria smoke: tomatoes -> sauce ==")
	_practice_session(22222)
	var g: Node = await _spawn(_tiny_level())
	g._interact()
	check(g.carry_tomatoes == 0 and g.carry_pizzas == 0, "nothing to interact with at start")

	for i in 4:
		g._move_to(g.world_view.plot_center(i))
		g._interact()
	check(g.carry_tomatoes == 4 and g.tomatoes_harvested == 4, "four tomatoes harvested")
	check(int(g.plot_timers[0]) == 20, "harvested plot starts regrowing (20 ticks)")
	check(g.carry_label.visible and g.carry_label.text == "T4", "carry badge shows W4")
	g._move_to(g.world_view.plot_center(4))
	g._interact()
	check(g.carry_tomatoes == 4 and int(g.plot_timers[4]) == 0, "carry full leaves the fifth plot untouched")

	var feed_before: int = g.sauce
	g._move_to(WorldView.PREP_CENTER)
	g._interact()
	check(g.sauce == feed_before + 4 and g.carry_tomatoes == 0 and g.sauce_deposits == 4, "tomatoes become sauce at the prep table")
	check(not g.carry_label.visible, "carry badge hidden when empty")
	# Tomatoes regrow after the regrow ticks.
	g._move_to(Vector2(560.0, 760.0))
	for _i in 20:
		g._world_tick()
	check(int(g.plot_timers[0]) == 0, "tomato plot ripe again after regrow ticks")
	g.queue_free()
	await get_tree().process_frame


func _test_pizzas_and_customer_queue() -> void:
	print("== pizzeria smoke: ready_pizzas, counter, customer queue ==")
	_practice_session(22223)
	var g: Node = await _spawn(_tiny_level({"bake_ticks": 3, "oven_capacity": 1, "starting_sauce": 10}))
	g._move_to(Vector2(560.0, 760.0))
	for _i in 3:
		g._world_tick()
	check(g.ready_pizzas == [0], "pizza laid after lay_ticks")
	check(g.pizza_views.has(0), "pizza view spawned")
	check(g.sauce == 9, "laying consumed one sauce")
	g._move_to(g.world_view.pass_center(0))
	g._interact()
	check(g.ready_pizzas.is_empty() and g.carry_pizzas == 1, "pizza picked up")
	check(not g.pizza_views.has(0), "pizza view removed")
	check(g.carry_label.visible and g.carry_label.text == "P1", "carry badge shows E1")

	# Dropping ready_pizzas at the counter fills the counter; customers buy from it.
	g._move_to(WorldView.COUNTER_CENTER)
	g._interact()
	check(g.carry_pizzas == 0 and g.counter_stock == 1, "pizza dropped into the counter counter")
	check(g.money == 30 and g.earned == 0, "dropping does not pay until a customer is served")
	check(g.counter_label.text == "PASS 1  QUEUE 0", "counter label shows counter stock")
	var served := false
	for _i in 40:
		g._world_tick()
		g._update_customers(10.0)
		if g.earned >= 10:
			served = true
			break
	check(served, "customer arrived and bought the pizza")
	check(g.pizzas_sold == 1 and g.counter_stock == 0 and g.money == 40 and g.earned == 10, "sale paid 10 coins")
	check(g.progress_label.text == "Earned 10 / 10000", "progress label updates")
	check(not g.leavers.is_empty() or g.customer_served_count == 1, "served customer walks away")

	# Queue fills to the cap without a cashier and nobody serves while away.
	g._move_to(Vector2(560.0, 760.0))
	g.counter_stock = 3
	var earned_before: int = g.earned
	for _i in 60:
		g._world_tick()
		g._update_customers(10.0)
	check(g.queue.size() == 4, "queue fills to MAX_QUEUE")
	check(g.earned == earned_before and g.counter_stock == 3, "no sales without cashier or player at the counter")
	check(bool((g.queue[0] as Dictionary)["arrived"]), "front customer arrived")
	check((g.queue[0] as Dictionary)["pos"] == Vector2(840.0, 1425.0), "front customer at queue slot 0")
	check((g.queue[3] as Dictionary)["pos"] == Vector2(564.0, 1494.0), "fourth customer at queue slot 3")
	for _i in 20:
		g._world_tick()
		g._update_customers(10.0)
	check(g.queue.size() == 4, "queue stays capped at 4")

	# The player standing at the counter serves the waiting customers faster.
	g._move_to(WorldView.COUNTER_CENTER)
	g._interact()
	for _i in 40:
		g._world_tick()
		g._update_customers(10.0)
		if g.counter_stock == 0:
			break
	check(g.counter_stock == 0, "player served all counterd ready_pizzas")
	check(g.pizzas_sold == 4 and g.earned == earned_before + 30, "three more sales at 10 coins each")
	g.queue_free()
	await get_tree().process_frame


func _test_customer_advance_walk_reset() -> void:
	print("== pizzeria smoke: customer walk pose resets after advancing ==")
	_practice_session(22225)
	var g: Node = await _spawn(_tiny_level())
	g._move_to(Vector2(560.0, 760.0))
	g.counter_stock = 1
	for _i in 4:
		g._spawn_customer()
	for _i in 40:
		g._update_customers(0.1)
	check(bool((g.queue[0] as Dictionary)["arrived"]), "front customer reaches slot 0")
	var second: Dictionary = g.queue[1]
	var second_view = second["view"]
	check(second_view.has_method("set_facing"), "customer view supports directional facing")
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
	print("== pizzeria smoke: signposts (buy oven, upgrade kitchen) ==")
	_practice_session(33333)
	var g: Node = await _spawn(_tiny_level({"starting_money": 200, "bake_ticks": 50}))
	check(g.ovens == 1 and g.money == 200, "starts with one oven and 200 coins")

	g._move_to(g.pad_oven_pos())
	g._interact()
	check(g.ovens == 2 and g.money == 168 and g.ovens_bought == 1, "second oven bought at the pad")
	check(g.oven_views.size() == 2, "oven view added")
	check(g.oven_pad_label.text == "OVEN\n40", "oven pad shows the next price")
	g._interact()
	check(g.ovens == 2 and g.money == 168, "no repeat purchase while lingering in the zone")
	g._move_to(Vector2(560.0, 760.0))
	g._interact()
	g._move_to(g.pad_oven_pos())
	g._interact()
	check(g.ovens == 3 and g.money == 128 and g.ovens_bought == 2, "third oven bought")
	g._move_to(Vector2(560.0, 760.0))
	g._interact()
	g._move_to(g.pad_oven_pos())
	g._interact()
	check(g.ovens == 3 and g.money == 128, "kitchen full blocks the purchase")
	check(not g.oven_pad_label.visible, "oven pad hides when the kitchen is full")

	check(g.pass_slot_count() == 1 and g.max_ovens_cap() == 3, "base capacities")
	var kitchen_pad_before: Vector2 = g.pad_kitchen_pos()
	g._move_to(kitchen_pad_before)
	g._interact()
	check(g.kitchen_level == 1 and g.money == 108, "first kitchen upgrade bought")
	check(g.pass_slot_count() == 2 and g.max_ovens_cap() == 4, "kitchen upgrade raises pass slots and oven cap")
	check(g.world_view.reserved_kitchen_bay_count() == 1, "built kitchen bay disappears from reserved slots")
	check(g.pad_kitchen_pos() != kitchen_pad_before, "kitchen pad moves to the next wing spot")
	check(g.oven_pad_label.visible, "oven pad reappears after the kitchen upgrade")
	g._interact()
	check(g.kitchen_level == 1 and g.money == 108, "no repeat upgrade while lingering in the zone")
	g._move_to(Vector2(560.0, 760.0))
	g._interact()
	g._move_to(g.pad_kitchen_pos())
	g._interact()
	check(g.kitchen_level == 2 and g.money == 78 and g.pass_slot_count() == 3 and g.max_ovens_cap() == 5, "second kitchen upgrade bought")
	check(g.world_view.reserved_kitchen_bay_count() == 0, "all reserved kitchen bays built")
	check(not g.kitchen_pad_label.visible, "kitchen pad hides when maxed out")

	g._move_to(Vector2(560.0, 760.0))
	g._interact()
	g._move_to(g.pad_oven_pos())
	g._interact()
	check(g.ovens == 4 and g.money == 29, "fourth oven bought after the kitchen upgrade")
	g._move_to(Vector2(560.0, 760.0))
	g._interact()
	g._move_to(g.pad_oven_pos())
	g._interact()
	check(g.ovens == 4 and g.money == 29, "unaffordable oven rejected")
	check(g.oven_pad_label.text == "OVEN\n62", "pad shows the next price")
	g.queue_free()
	await get_tree().process_frame


func _test_carry_bonus() -> void:
	print("== pizzeria smoke: carry bonus ==")
	_practice_session(33334)
	var g: Node = await _spawn(_tiny_level({"starting_money": 200, "kitchen_upgrade_tray": 1}))
	for i in 4:
		g._move_to(g.world_view.plot_center(i))
		g._interact()
	check(g.carry_tomatoes == 4 and g.carry_cap() == 4, "base carry cap is 4")
	g._move_to(g.world_view.plot_center(4))
	g._interact()
	check(g.carry_tomatoes == 4 and int(g.plot_timers[4]) == 0, "fifth tomato blocked at the base cap")
	g._move_to(Vector2(560.0, 760.0))
	g._interact()
	g._move_to(g.pad_kitchen_pos())
	g._interact()
	check(g.kitchen_level == 1 and g.carry_cap() == 5, "kitchen upgrade raises the carry cap")
	g._move_to(g.world_view.plot_center(4))
	g._interact()
	check(g.carry_tomatoes == 5, "harvest allowed past the old cap after the upgrade")
	# Pizza pickup at the old limit (4) with the upgraded bag.
	g.carry_tomatoes = 0
	g.carry_pizzas = 0
	g.ready_pizzas = [0, 1, 2, 3, 4]
	for slot in 5:
		g._move_to(g.world_view.pass_center(slot))
		g._interact()
	check(g.carry_pizzas == 5, "pizza pickup fills the upgraded carry cap")
	g.queue_free()
	await get_tree().process_frame


func _test_hire_helpers() -> void:
	print("== pizzeria smoke: hire gardener, runner, cashier ==")
	_practice_session(44444)
	var g: Node = await _spawn(_tiny_level({"starting_money": 500, "bake_ticks": 3, "oven_capacity": 3, "goal_coins": 10000}))
	g._move_to(Vector2(560.0, 760.0))

	# --- Pizzeriahand: harvests tomatoes and fills the sauce bin.
	check(g.gardener_cost() == 30 and g.runner_cost() == 40 and g.cashier_cost() == 40, "helper prices")
	g._move_to(g.pad_gardener_pos())
	g._interact()
	check(bool(g.workers["gardener"]["hired"]), "gardener hired")
	check(g.money == 470, "gardener cost paid")
	check(g.workers["gardener"]["view"] != null, "gardener view spawned")
	check(g.workers["gardener"]["view"].has_method("set_facing"), "gardener view supports directional facing")
	check(not g.gardener_pad_label.visible, "gardener pad disappears once hired")
	g._interact()
	check(g.money == 470, "no repeat gardener hire while in zone")
	g._move_to(Vector2(560.0, 760.0))
	g._interact()
	g._move_to(g.pad_gardener_pos())
	g._interact()
	check(g.money == 470, "already-hired gardener is not charged again")
	var feed_before: int = g.sauce
	for _i in 80:
		g._update_workers(5.0)
	check(g.sauce_deposits >= 4, "gardener harvested and delivered tomatoes (deposits=%d)" % g.sauce_deposits)
	check(g.sauce > feed_before, "gardener filled the sauce stock")
	check(g.tomatoes_harvested >= 4, "gardener harvested plots")
	var any_cut := false
	for timer in g.plot_timers:
		if int(timer) > 0:
			any_cut = true
	check(any_cut, "gardener left cut plots regrowing")

	# --- Runner: picks cooked pizzas from the pass and brings them to the counter.
	g._move_to(Vector2(560.0, 760.0))
	for _i in 6:
		g._world_tick()
	check(g.ready_pizzas.size() >= 2, "ovens laid ready_pizzas")
	var laid: int = g.ready_pizzas.size()
	g._move_to(g.pad_runner_pos())
	g._interact()
	check(bool(g.workers["runner"]["hired"]), "runner hired")
	check(g.money == 430, "runner cost paid")
	check(g.workers["runner"]["view"] != null, "runner view spawned")
	check(not g.runner_pad_label.visible, "runner pad disappears once hired")
	var stock_before: int = g.counter_stock
	for _i in 80:
		g._update_workers(5.0)
	check(g.ready_pizzas.is_empty(), "runner emptied the pass (%d pizzas baked)" % laid)
	check(g.pizza_views.is_empty(), "collected pizza views removed")
	check(g.counter_stock == stock_before + laid, "runner delivered ready_pizzas to the counter counter")

	# --- Cashier: serves the customer queue from the counter on its own.
	g._move_to(g.pad_cashier_pos())
	g._interact()
	check(g.cashier_hired, "cashier hired")
	check(g.money == 390, "cashier cost paid")
	check(not g.cashier_pad_label.visible, "cashier pad disappears once hired")
	check(bool(g.world_view.cashier_hired), "vendor drawn behind the counter counter")
	g._move_to(Vector2(560.0, 760.0))  # player away: only the cashier works
	var earned_before: int = g.earned
	for _i in 160:
		g._world_tick()
		g._update_customers(10.0)
		if g.counter_stock == 0 and g.earned > earned_before:
			break
	check(g.earned > earned_before, "cashier sold ready_pizzas to waiting customers without the player")
	check(g.counter_stock == 0, "counter emptied by the cashier")
	check(g.earned == g.pizzas_sold * 10, "each served customer paid pizza_value")
	g.queue_free()
	await get_tree().process_frame


func _test_win_and_daily_save() -> void:
	print("== pizzeria smoke: win and daily save ==")
	GameSession.game_id = "pizzeria"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g: Node = await _spawn(_tiny_level({"goal_coins": 10, "bake_ticks": 1, "oven_capacity": 1, "starting_sauce": 5}))
	g._move_to(Vector2(560.0, 760.0))
	g._world_tick()
	check(g.ready_pizzas == [0], "pizza laid on the first tick")
	g._move_to(g.world_view.pass_center(0))
	g._interact()
	check(g.carry_pizzas == 1, "pizza picked up")
	g._move_to(WorldView.COUNTER_CENTER)
	g._interact()
	check(g.counter_stock == 1, "pizza dropped in the counter")
	for _i in 40:
		g._world_tick()
		g._update_customers(10.0)
		if g.finished:
			break
	check(g.finished, "win when a customer pays and earned reaches the goal")
	check(g.ready_pizzas == [0], "second pizza laid but nothing sold after the winning tick")
	check(not g._joystick_press(Vector2(540.0, 1300.0)), "joystick disabled after winning")
	check(g.screen_fx_layer.get_child_count() > 0, "win confetti plays on the fixed screen-space FX layer")
	var queue_before: int = g.queue.size()
	g._world_tick()
	check(g.queue.size() == queue_before, "world frozen after winning")

	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(g, "win_overlay.gd"), "win overlay shown")
	var saved := SaveManager.get_daily_result("pizzeria", TEST_DATE)
	check(not saved.is_empty(), "pizzeria daily result saved")
	check(int(saved.get("goal_coins", 0)) == 10, "goal saved")
	check(int(saved.get("tomatoes", -1)) == 0, "tomatoes stat saved")
	check(int(saved.get("time_ms", 0)) > 0, "time saved")
	check(SaveManager.current_streak("pizzeria", TEST_DATE) == 1, "pizzeria streak is 1")
	g.queue_free()
	await get_tree().process_frame


func _test_practice_and_menu() -> void:
	print("== pizzeria smoke: practice + difficulty menu ==")
	GameSession.game_id = "pizzeria"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 12345
	GameSession.difficulty = 1
	var g: Node = await _spawn()
	var dp1 := Gen.difficulty_params(1)
	check(g.difficulty == 1, "practice difficulty 1")
	check(int(g.level["max_ovens"]) == int(dp1["max_ovens"]), "practice d1 level from generator")
	check((g.level["kitchen_upgrade_costs"] as Array).size() == 2, "practice d1 has two kitchen upgrades")
	g.earned = int(g.level["goal_coins"])
	g._interact()
	check(g.finished, "practice finishes on the goal")
	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(g, "win_overlay.gd"), "practice win overlay shown")
	check(SaveManager.practice_best_time_ms("pizzeria") > 0, "practice best recorded")
	g.queue_free()
	await get_tree().process_frame

	SaveManager.set_difficulty_override(0)
	GameSession.game_id = "pizzeria"
	GameSession.mode = "daily"
	GameSession.date_string = "2001-01-02"
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g2: Node = await _spawn({}, true)
	var menu = _find_menu(g2)
	check(menu != null, "pizzeria scene has hamburger menu")
	if menu != null:
		check(menu.game_id == "pizzeria" and menu.mode == "daily", "menu wired for pizzeria daily")
		menu.open_drawer()
		check(menu.is_open(), "menu drawer opens")
		check(menu._options_box.get_child_count() == 7, "menu lists Default + levels 1..6")
		menu.select_level(2)
		check(SaveManager.get_difficulty_override() == 2, "menu saves difficulty override")
		check(not menu.is_open(), "menu closes after selection")
		check(GameSession.difficulty == Registry.resolve_difficulty("pizzeria", "daily", 2), "callback resolves pizzeria difficulty")
		check(GameSession.difficulty == 2, "pizzeria daily override level 2")
	var g3: Node = await _spawn()
	check(g3.difficulty == 2, "restarted game uses new difficulty")
	check(int(g3.level["max_ovens"]) == int(Gen.difficulty_params(2)["max_ovens"]), "restarted game has level 2 kitchen")
	g2.queue_free()
	g3.queue_free()
	await get_tree().process_frame


func _test_alternating_streak() -> void:
	print("== pizzeria smoke: alternating daily streak ==")
	SaveManager.data = SaveManager._default_data()
	# Rotation history: 12-28 pizzeria, 12-29 farm (two-game), 12-30 farm
	# (three-game), 12-31 cafeteria (four-game), then from 2027-01-01 the
	# ten-game cycle (gasstation 01-01, farm 01-02, pizzeria 01-03, ...,
	# farm 01-12, pizzeria 01-13, ...).
	var farm_days := ["2026-12-29", "2026-12-30", "2027-01-02"]
	for i in farm_days.size():
		var rec := SaveManager.record_daily_win("farm", farm_days[i], {"time_ms": 1000})
		check(int(rec["streak"]) == i + 1, "farm streak increments across scheduled appearances (%d)" % (i + 1))
	check(SaveManager.current_streak("farm", "2027-01-02") == 3, "farm streak 3 after three appearances")
	check(SaveManager.current_streak("farm", "2027-01-03") == 3, "streak stays alive on another game's day")
	var piz_days := ["2026-12-28", "2027-01-03", "2027-01-13"]
	for i in piz_days.size():
		var rec := SaveManager.record_daily_win("pizzeria", piz_days[i], {"time_ms": 1000})
		check(int(rec["streak"]) == i + 1, "pizzeria streak increments independently (%d)" % (i + 1))
	check(SaveManager.current_streak("pizzeria", "2027-01-14") == 3, "pizzeria streak alive on cafeteria day")
	check(SaveManager.current_streak("farm", "2027-01-13") == 0, "missed scheduled appearance expires streak")
	var skipped := SaveManager.record_daily_win("farm", "2027-01-22", {"time_ms": 1000})
	check(int(skipped["streak"]) == 1, "streak resets after skipping a scheduled day")
