extends Node
## Headless end-to-end smoke test of Cafeteria Tycoon (movement prototype).
## Run: godot --headless --path . tests/smoke_cafeteria_game.tscn

const Gen := preload("res://games/cafeteria/cafeteria_generator.gd")
const WorldView := preload("res://games/cafeteria/cafeteria_world_view.gd")
const Art := preload("res://games/cafeteria/cafeteria_art.gd")
const Registry := preload("res://core/game_registry.gd")
const TEST_SAVE := "user://test_tycoon_progress.json"
const TEST_DATE := "2001-01-01"
const CAFETERIA_SCENE := "res://games/cafeteria/cafeteria_game.tscn"

var _failures := 0


func _ready() -> void:
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	await _test_daily_and_joystick()
	await _test_camera_follow()
	await _test_reserved_slots_and_art()
	await _test_beans_to_grounds()
	await _test_coffee_and_queue()
	await _test_customer_advance_walk_reset()
	await _test_tables_and_cleaning()
	await _test_signposts()
	await _test_carry_bonus()
	await _test_barista_table_priority()
	await _test_barista_target_refresh()
	await _test_hire_helpers()
	await _test_win_and_daily_save()
	await _test_practice_and_menu()

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	Engine.time_scale = 1.0

	print("smoke_cafeteria_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func _tiny_level(over: Dictionary = {}) -> Dictionary:
	var lvl := {
		"version": 1, "game": "cafeteria", "seed": 1, "difficulty": 1, "tick_ms": 100,
		"starting_money": 30, "starting_machines": 1, "starting_grounds": 10,
		"coffee_value": 10, "grounds_bag_size": 10, "grounds_bag_cost": 8, "grounds_restock_at": 2,
		"tray_capacity": 2, "brew_ticks": 3, "pickup_capacity": 1,
		"machine_base_cost": 25, "machine_cost_growth": 1.25, "max_machines": 3,
		"machine_costs": [25, 32, 40, 49, 62],
		"picker_cost": 30, "picker_ticks": 2, "cashier_cost": 40, "cashier_ticks": 5,
		"cafe_upgrade_costs": [20, 30], "cafe_upgrade_machines": 1,
		"cafe_upgrade_slots": 1, "cafe_upgrade_tray": 1,
		"goal_coins": 10000, "par_ticks": 100, "solution": [],
	}
	for k in over:
		lvl[k] = over[k]
	return lvl


func _spawn(override_level: Dictionary = {}, skip_reload: bool = false) -> Node:
	var scene: PackedScene = load(CAFETERIA_SCENE)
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
	GameSession.game_id = "cafeteria"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = seed_value
	GameSession.difficulty = 1


func _test_daily_and_joystick() -> void:
	print("== cafeteria smoke: daily load and joystick ==")
	GameSession.game_id = "cafeteria"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g: Node = await _spawn()
	check(g.difficulty == 4, "daily uses daily difficulty 4")
	check(g.mode == "daily", "daily mode")
	check(g.machines == 1 and g.money == 30 and g.grounds == 10, "initial resources")
	check(g.carry_beans == 0 and g.carry_coffees == 0, "nothing carried at start")
	check(g.player_pos == Vector2(430.0, 740.0), "player starts in the cafe")
	check(g.machine_views.size() == 1, "one machine view")
	check(g.world_camera != null and g.world_camera.zoom.x > 1.0, "playfield camera is zoomed in to reveal the world while walking")
	check(g.world_viewport != null and g.world_viewport.size == Vector2i(952, 1180), "playfield renders through a viewport camera")
	check(g.world_view.max_cafe_levels == g.cafe_upgrade_count(), "future cafe bays are tracked for reserved outlines")
	check(g.hud_view != null and g.hud_view.get_parent() == g.ui_layer, "HUD pills live on the fixed UI layer")
	check(g.field_label.get_parent() == g.world_ui and g.machine_pad_label.get_parent() == g.world_ui, "world labels move with the camera")
	check(g.carry_label.get_parent() == g.world_ui, "carry badge moves with the player in the world")
	check(g.coins_label.get_parent() == g.ui_layer, "stat labels stay fixed in screen space")
	check(g.screen_fx_layer != null and g.screen_fx_layer.get_parent() == g, "screen-space fx layer exists")
	check(g.cup_views.is_empty() and g.ready_coffees.is_empty(), "no brewed coffee at start")
	check(g.plot_timers.size() == 9, "nine coffee plots")
	var all_ripe := true
	for t in g.plot_timers:
		if int(t) != 0:
			all_ripe = false
	check(all_ripe, "plots start ripe")
	check(g.cafe_level == 0 and g.pass_slot_count() == int(g.level["pickup_capacity"]), "base cafe")
	check(g.table_count() == 3 and g.tables.size() == 3, "three base tables")
	for i in 3:
		check(str((g.tables[i] as Dictionary)["state"]) == "free", "table %d starts free" % i)
	check(g.next_machine_cost() == int((g.level["machine_costs"] as Array)[1]), "next machine cost from table")
	check(g.machine_pad_label.visible and g.machine_pad_label.text == "MACHINE\n%d" % g.next_machine_cost(), "machine pad label")
	check(g.upgrade_pad_label.visible and g.upgrade_pad_label.text == "UPGRADE\n%d" % int((g.level["cafe_upgrade_costs"] as Array)[0]), "upgrade pad label")
	check(g.picker_pad_label.visible and g.picker_pad_label.text == "PICKER\n%d" % g.picker_cost(), "picker pad label")
	check(g.barista_pad_label.visible and g.barista_pad_label.text == "BARISTA\n%d" % g.barista_cost(), "barista pad label")
	check(g.cashier_pad_label.visible and g.cashier_pad_label.text == "CASHIER\n%d" % g.cashier_cost(), "cashier pad label")
	check(g.cleaner_pad_label.visible and g.cleaner_pad_label.text == "CLEANER\n%d" % g.cleaner_cost(), "cleaner pad label")
	check(g.world_view.pads.size() == 6, "six purchase pads drawn in the world")
	check(g.pad_machine_pos() != g.pad_upgrade_pos() and g.pad_picker_pos() != g.pad_cleaner_pos(), "pads sit at different world spots")
	check(g.picker_cost() == int(g.level["picker_cost"]), "picker costs picker_cost")
	check(g.cashier_cost() == int(g.level["cashier_cost"]), "cashier costs cashier_cost")
	check(g.barista_cost() % 5 == 0 and g.cleaner_cost() % 5 == 0, "barista and cleaner costs rounded to 5")
	check(g.counter_label.text == "PICKUP 0  QUEUE 0", "counter label")
	check(g.tables_label.text == "TABLES 3/3", "tables label")
	check(g.coins_label.text == "30" and g.grounds_label.text == "10", "HUD labels")
	check(not g.workers["picker"]["hired"] and not g.workers["barista"]["hired"] \
		and not g.workers["cleaner"]["hired"] and not g.cashier_hired, "no helpers hired")
	check(g.hint_label.text.contains("GRINDER") or g.hint_label.text.contains("coffee beans"), "initial hint mentions beans/grinder")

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
	# Facing: moving down shows the front sprite, moving up shows the back,
	# horizontal movement keeps the current facing.
	g._move_to(Vector2(500.0, 800.0))
	g._joystick_drag(Vector2(540.0, 1300.0 + 110.0))
	g._move_player(0.05)
	check(g.player_view.facing == "front", "walking down faces the camera")
	g._joystick_drag(Vector2(540.0, 1300.0 - 110.0))
	g._move_player(0.05)
	check(g.player_view.facing == "back", "walking up shows the back")
	g._joystick_drag(Vector2(540.0 + 110.0, 1300.0))
	g._move_player(0.05)
	check(g.player_view.facing == "back", "horizontal movement keeps the current facing")
	g._joystick_release()
	check(not g.joystick_active and g.joystick_knob == Vector2.ZERO and not g.moving, "release resets joystick")
	g.queue_free()
	await get_tree().process_frame


func _test_camera_follow() -> void:
	print("== cafeteria smoke: camera follows player at cafe edges ==")
	_practice_session(55555)
	var g: Node = await _spawn(_tiny_level())
	g.manual_sim = false
	g.world_camera.position_smoothing_enabled = false
	var start_center: Vector2 = g.world_camera.get_screen_center_position()
	var bounds := Vector2(g.world_viewport.size)
	var zoom: float = g.world_camera.zoom.x
	g.joystick_active = true
	g.joystick_knob = Vector2(-40.0, -110.0)
	g._move_to(Vector2(112.0, 440.0))
	g._process(0.016)
	g.moving = true
	g.walk_phase = PI * 0.5
	g._animate_player(0.0)
	await get_tree().process_frame
	var center_tl: Vector2 = g.world_camera.get_screen_center_position()
	check(center_tl != start_center, "camera follows the player when walking")
	_check_player_in_view(g, center_tl, bounds, zoom, "top-left walking")
	g.joystick_knob = Vector2(40.0, 110.0)
	g._move_to(Vector2(968.0, 1530.0))
	g._process(0.016)
	g.moving = true
	g.walk_phase = PI * 1.5
	g._animate_player(0.0)
	await get_tree().process_frame
	var center_br: Vector2 = g.world_camera.get_screen_center_position()
	check(center_br.x > center_tl.x and center_br.y > center_tl.y, "camera pans across the cafe")
	_check_player_in_view(g, center_br, bounds, zoom, "bottom-right walking")
	g._joystick_release()
	g.queue_free()
	await get_tree().process_frame


func _check_player_in_view(g: Node, center: Vector2, bounds: Vector2, zoom: float, edge: String) -> void:
	# Conservative local bounds around the worker origin covering both the
	# vector fallback (toque + shadow) and sprite art, transformed by the
	# current walk pose (bob, sway, rock and squash).
	var s: float = g.player_view.size
	var local_bounds := Rect2(-0.40 * s, -0.80 * s, 0.80 * s, 1.38 * s)
	var xf: Transform2D = g.player_root.transform * g.player_view.transform
	var min_pt := Vector2(INF, INF)
	var max_pt := Vector2(-INF, -INF)
	for corner in [
		local_bounds.position,
		local_bounds.position + Vector2(local_bounds.size.x, 0.0),
		local_bounds.position + Vector2(0.0, local_bounds.size.y),
		local_bounds.end,
	]:
		var world_pt: Vector2 = xf * corner
		var screen_pt: Vector2 = (world_pt - center) * zoom + bounds * 0.5
		min_pt = Vector2(minf(min_pt.x, screen_pt.x), minf(min_pt.y, screen_pt.y))
		max_pt = Vector2(maxf(max_pt.x, screen_pt.x), maxf(max_pt.y, screen_pt.y))
	check(min_pt.x >= -0.01 and max_pt.x <= bounds.x + 0.01 and min_pt.y >= -0.01 and max_pt.y <= bounds.y + 0.01,
		"barista fully visible at %s edge (l=%.1f r=%.1f t=%.1f b=%.1f)" % [edge, min_pt.x, max_pt.x, min_pt.y, max_pt.y])


func _test_reserved_slots_and_art() -> void:
	print("== cafeteria smoke: reserved expansion slots and art fallback ==")
	_practice_session(55556)
	var g: Node = await _spawn(_tiny_level({"starting_money": 200, "cafe_upgrade_costs": [20, 30]}))
	check(g.world_view.max_cafe_levels == 2, "all cafe upgrade tiers are reserved")
	check(g.world_view.reserved_bay_count() == 2, "two unbuilt cafe bays show reserved footprints")
	check(g.world_view.reserved_table_count() == 2, "two locked table positions show reserved footprints")
	g._move_to(g.pad_upgrade_pos())
	g._interact()
	check(g.cafe_level == 1, "first cafe upgrade bought")
	check(g.world_view.reserved_bay_count() == 1, "one bay footprint left after the first upgrade")
	check(g.world_view.reserved_table_count() == 1, "one table footprint left after the first upgrade")
	g._move_to(Vector2(560.0, 760.0))
	g._interact()
	g._move_to(g.pad_upgrade_pos())
	g._interact()
	check(g.cafe_level == 2, "second cafe upgrade bought")
	check(g.world_view.reserved_bay_count() == 0, "no bay footprints left when maxed")
	check(g.world_view.reserved_table_count() == 0, "no table footprints left when maxed")
	check(Art.use_art, "art kit defaults to sprite mode")
	Art.clear_cache()
	var keys: Array = Art.TARGET_HEIGHT.keys()
	check(keys.size() == 25, "art kit declares 25 cafeteria sprites")
	var present := 0
	for key_v in keys:
		var key := str(key_v)
		if ResourceLoader.exists(Art.DIR + key + ".png"):
			present += 1
			var tex: Texture2D = Art.texture(key)
			check(tex != null, "sprite loads when present: %s" % key)
			if tex != null:
				check(tex.get_width() > 0 and tex.get_height() > 0, "sprite has pixels: %s" % key)
		else:
			check(Art.texture(key) == null, "missing sprite returns null: %s" % key)
	print("  cafeteria sprite assets present: %d/%d" % [present, keys.size()])
	check(present == keys.size(), "all cafeteria sprites are present")
	check(Art.texture("not_a_real_cafeteria_sprite") == null, "unknown sprite falls back to vector")
	Art.use_art = false
	for key_v in keys:
		check(Art.texture(str(key_v)) == null, "use_art=false forces vector fallback: %s" % str(key_v))
	Art.use_art = true
	Art.clear_cache()
	g.queue_free()
	await get_tree().process_frame


func _test_beans_to_grounds() -> void:
	print("== cafeteria smoke: beans -> grounds ==")
	_practice_session(22222)
	var g: Node = await _spawn(_tiny_level())
	g._move_to(Vector2(560.0, 760.0))
	g._interact()
	check(g.carry_beans == 0 and g.carry_coffees == 0, "nothing to interact with at start")

	for i in 4:
		g._move_to(g.world_view.plot_center(i))
		g._interact()
	check(g.carry_beans == 4 and g.beans_harvested == 4, "four beans harvested")
	check(int(g.plot_timers[0]) == 20, "harvested plot starts regrowing (20 ticks)")
	check(g.carry_label.visible and g.carry_label.text == "B4", "carry badge shows B4")
	g._move_to(g.world_view.plot_center(4))
	g._interact()
	check(g.carry_beans == 4 and int(g.plot_timers[4]) == 0, "carry full leaves the fifth plot untouched")

	var grounds_before: int = g.grounds
	g._move_to(WorldView.PREP_CENTER)
	g._interact()
	check(g.grounds == grounds_before + 4 and g.carry_beans == 0 and g.grounds_deposits == 4, "beans become grounds at the grinder")
	check(not g.carry_label.visible, "carry badge hidden when empty")
	g._move_to(Vector2(560.0, 760.0))
	for _i in 20:
		g._world_tick()
	check(int(g.plot_timers[0]) == 0, "coffee plot ripe again after regrow ticks")
	g.queue_free()
	await get_tree().process_frame


func _test_coffee_and_queue() -> void:
	print("== cafeteria smoke: coffee, pickup bar, customer queue ==")
	_practice_session(22223)
	var g: Node = await _spawn(_tiny_level({"brew_ticks": 3, "pickup_capacity": 1, "starting_grounds": 10}))
	g._move_to(Vector2(560.0, 760.0))
	for _i in 3:
		g._world_tick()
	check(g.ready_coffees == [0], "coffee brewed after brew_ticks")
	check(g.cup_views.has(0), "cup view spawned")
	check(g.grounds == 9, "brewing consumed one grounds")
	g._move_to(g.world_view.pass_center(0))
	g._interact()
	check(g.ready_coffees.is_empty() and g.carry_coffees == 1, "cup picked up")
	check(not g.cup_views.has(0), "cup view removed")
	check(g.carry_label.visible and g.carry_label.text == "C1", "carry badge shows C1")

	g._move_to(WorldView.COUNTER_CENTER)
	g._interact()
	check(g.carry_coffees == 0 and g.counter_stock == 1, "coffee dropped at the counter")
	check(g.money == 30 and g.earned == 0, "dropping does not pay until a customer is served")
	check(g.counter_label.text == "PICKUP 1  QUEUE 0", "counter label shows stock")
	var served := false
	for _i in 40:
		g._world_tick()
		g._update_customers(10.0)
		if g.earned >= 10:
			served = true
			break
	check(served, "customer arrived and bought the coffee")
	check(g.coffees_sold == 1 and g.counter_stock == 0 and g.money == 40 and g.earned == 10, "sale paid 10 coins")
	check(g.progress_label.text == "Earned 10 / 10000", "progress label updates")

	# Queue fills to the cap without a cashier and nobody serves while away.
	g._move_to(Vector2(560.0, 760.0))
	g.counter_stock = 3
	var earned_before: int = g.earned
	for _i in 60:
		g._world_tick()
		g._update_customers(10.0)
	check(g.queue.size() == 4, "queue fills to MAX_QUEUE")
	check(g.earned == earned_before and g.counter_stock == 3, "no takeaway sales without cashier or player at the counter")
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
	check(g.counter_stock == 0, "player served all stocked coffees")
	check(g.coffees_sold == 4 and g.earned == earned_before + 30, "three more sales at 10 coins each")
	g.queue_free()
	await get_tree().process_frame


func _test_customer_advance_walk_reset() -> void:
	print("== cafeteria smoke: customer walk pose resets after advancing ==")
	_practice_session(22224)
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
	check(second_view.facing == "back", "walking up the queue faces the back")
	g.queue_free()
	await get_tree().process_frame


func _test_tables_and_cleaning() -> void:
	print("== cafeteria smoke: dine-in tables and cleaning ==")
	_practice_session(22224)
	var g: Node = await _spawn(_tiny_level({"brew_ticks": 50, "starting_grounds": 0}))
	g._move_to(Vector2(560.0, 760.0))
	check(g.tables.size() == 3, "three tables available")
	# Advance until the dine-in spawn timer seats the first guest.
	for _i in 20:
		g._world_tick()
	check(str((g.tables[0] as Dictionary)["state"]) == "waiting", "first guest takes a clean table")
	check(not bool((g.tables[0] as Dictionary)["arrived"]), "guest is still walking to the table")
	# Not arrived yet: carrying a coffee next to the walking guest does not serve.
	g.carry_coffees = 1
	g._move_to(g.world_view.table_center(0))
	g._interact()
	check(str((g.tables[0] as Dictionary)["state"]) == "waiting" and g.carry_coffees == 1, "walking guest cannot be served yet")
	g._update_customers(10.0)
	g._update_customers(10.0)
	check(bool((g.tables[0] as Dictionary)["arrived"]), "guest reached the table")
	var earned_before: int = g.earned
	g._interact()
	check(str((g.tables[0] as Dictionary)["state"]) == "eating", "table served with carried coffee")
	check(g.carry_coffees == 0 and g.tables_served == 1, "one carry coffee consumed and one table served")
	check(g.money == 30 + 15 and g.earned == earned_before + 15, "dine-in pays coffee_value + TABLE_TIP (15)")
	check(g.coffees_sold == 1, "dine-in counts as a coffee sold")

	# Guest finishes: pays already, leaves, table becomes dirty.
	g._move_to(Vector2(560.0, 760.0))
	for _i in g.EAT_TICKS:
		g._world_tick()
		g._update_customers(10.0)
	check(str((g.tables[0] as Dictionary)["state"]) == "dirty", "table becomes dirty after the guest leaves")
	check(int((g.tables[0] as Dictionary)["clean_progress"]) == 0, "dirty table starts with no cleaning progress")

	# Dirty table is skipped when seating new guests.
	g.tables[1]["state"] = "free"
	g.tables[2]["state"] = "free"
	g.dine_spawn_timer = 1
	g._world_tick()
	check(str((g.tables[0] as Dictionary)["state"]) == "dirty", "dirty table stays dirty")
	check(str((g.tables[1] as Dictionary)["state"]) == "waiting", "next guest seats at the free table instead")

	# Dirty table stays dirty while the player is away.
	for _i in 5:
		g._world_tick()
	check(str((g.tables[0] as Dictionary)["state"]) == "dirty" and int((g.tables[0] as Dictionary)["clean_progress"]) == 0, "no cleaning while away")

	# Player cleaning: progress only accumulates while standing near, then frees the table.
	g._move_to(g.world_view.table_center(0))
	for _i in g.CLEAN_TICKS - 1:
		g._world_tick()
	check(str((g.tables[0] as Dictionary)["state"]) == "dirty", "dirty until cleaning ticks complete")
	check(int((g.tables[0] as Dictionary)["clean_progress"]) == g.CLEAN_TICKS - 1, "cleaning progress accumulates while near")
	g._world_tick()
	check(str((g.tables[0] as Dictionary)["state"]) == "free", "table free again after cleaning")
	check(g.tables_cleaned == 1, "tables_cleaned stat")
	check(g.world_view.tables[0]["state"] == "free", "world view table state updated")
	g.queue_free()
	await get_tree().process_frame


func _test_signposts() -> void:
	print("== cafeteria smoke: pads (buy machine, upgrade cafe) ==")
	_practice_session(33333)
	var g: Node = await _spawn(_tiny_level({"starting_money": 200, "brew_ticks": 50}))
	check(g.machines == 1 and g.money == 200, "starts with one machine and 200 coins")

	g._move_to(g.pad_machine_pos())
	g._interact()
	check(g.machines == 2 and g.money == 168 and g.machines_bought == 1, "second machine bought at the pad")
	check(g.machine_views.size() == 2, "machine view added")
	check(g.machine_pad_label.text == "MACHINE\n40", "machine pad shows the next price")
	g._interact()
	check(g.machines == 2 and g.money == 168, "no repeat purchase while lingering in the zone")
	g._move_to(Vector2(560.0, 760.0))
	g._interact()
	g._move_to(g.pad_machine_pos())
	g._interact()
	check(g.machines == 3 and g.money == 128 and g.machines_bought == 2, "third machine bought")
	g._move_to(Vector2(560.0, 760.0))
	g._interact()
	g._move_to(g.pad_machine_pos())
	g._interact()
	check(g.machines == 3 and g.money == 128, "cafe full blocks the machine purchase")
	check(not g.machine_pad_label.visible, "machine pad hides when the cafe is full")

	check(g.pass_slot_count() == 1 and g.max_machines_cap() == 3, "base capacities")
	var upgrade_pad_before: Vector2 = g.pad_upgrade_pos()
	g._move_to(upgrade_pad_before)
	g._interact()
	check(g.cafe_level == 1 and g.money == 108, "first cafe upgrade bought")
	check(g.pass_slot_count() == 2 and g.max_machines_cap() == 4, "cafe upgrade raises pickup slots and machine cap")
	check(g.table_count() == 4 and g.tables.size() == 4, "cafe upgrade adds a table")
	check(str((g.tables[3] as Dictionary)["state"]) == "free", "new table starts free")
	check(g.pad_upgrade_pos() != upgrade_pad_before, "upgrade pad moves to the next bay spot")
	check(g.machine_pad_label.visible, "machine pad reappears after the cafe upgrade")
	g._interact()
	check(g.cafe_level == 1 and g.money == 108, "no repeat upgrade while lingering in the zone")
	g._move_to(Vector2(560.0, 760.0))
	g._interact()
	g._move_to(g.pad_upgrade_pos())
	g._interact()
	check(g.cafe_level == 2 and g.money == 78 and g.pass_slot_count() == 3 and g.max_machines_cap() == 5, "second cafe upgrade bought")
	check(g.table_count() == 5 and g.tables.size() == 5, "second upgrade adds the fifth table")
	check(not g.upgrade_pad_label.visible, "upgrade pad hides when maxed out")

	g._move_to(Vector2(560.0, 760.0))
	g._interact()
	g._move_to(g.pad_machine_pos())
	g._interact()
	check(g.machines == 4 and g.money == 29, "fourth machine bought after the cafe upgrade")
	g._move_to(Vector2(560.0, 760.0))
	g._interact()
	g._move_to(g.pad_machine_pos())
	g._interact()
	check(g.machines == 4 and g.money == 29, "unaffordable machine rejected")
	check(g.machine_pad_label.text == "MACHINE\n62", "pad shows the next price")
	g.queue_free()
	await get_tree().process_frame


func _test_carry_bonus() -> void:
	print("== cafeteria smoke: carry bonus ==")
	_practice_session(33334)
	var g: Node = await _spawn(_tiny_level({"starting_money": 200, "cafe_upgrade_tray": 1}))
	for i in 4:
		g._move_to(g.world_view.plot_center(i))
		g._interact()
	check(g.carry_beans == 4 and g.carry_cap() == 4, "base carry cap is 4")
	g._move_to(g.world_view.plot_center(4))
	g._interact()
	check(g.carry_beans == 4 and int(g.plot_timers[4]) == 0, "fifth bean blocked at the base cap")
	g._move_to(Vector2(560.0, 760.0))
	g._interact()
	g._move_to(g.pad_upgrade_pos())
	g._interact()
	check(g.cafe_level == 1 and g.carry_cap() == 5, "cafe upgrade raises the carry cap")
	g._move_to(g.world_view.plot_center(4))
	g._interact()
	check(g.carry_beans == 5, "harvest allowed past the old cap after the upgrade")
	# Cup pickup at the old limit (4) with the upgraded bag.
	g.carry_beans = 0
	g.carry_coffees = 0
	g.ready_coffees = [0, 1, 2, 3, 4]
	for slot in 5:
		g._move_to(g.world_view.pass_center(slot))
		g._interact()
	check(g.carry_coffees == 5, "cup pickup fills the upgraded carry cap")
	g.queue_free()
	await get_tree().process_frame


func _test_barista_table_priority() -> void:
	print("== cafeteria smoke: barista serves tables before restocking ==")
	_practice_session(44445)
	var g: Node = await _spawn(_tiny_level({
		"starting_money": 500, "brew_ticks": 1, "pickup_capacity": 5,
		"starting_grounds": 50, "goal_coins": 100000,
	}))
	g._move_to(g.pad_barista_pos())
	g._interact()
	check(bool(g.workers["barista"]["hired"]), "barista hired for priority test")
	g.counter_stock = 3
	g.ready_coffees = [0, 1, 2, 3, 4]
	g._spawn_dine_in(0)
	g._update_customers(10.0)
	g._update_customers(10.0)
	check(str((g.tables[0] as Dictionary)["state"]) == "waiting" and bool((g.tables[0] as Dictionary)["arrived"]), "guest waiting at table 0")
	check(not g.ready_coffees.is_empty(), "pickup bar is stocked")
	var served_before: int = g.tables_served
	for _i in 40:
		g._world_tick()
		g._update_customers(10.0)
		g._update_workers(5.0)
		if g.tables_served > served_before:
			break
	check(g.tables_served > served_before, "barista serves a waiting table even while the pickup bar stays stocked")
	check(not g.ready_coffees.is_empty(), "pickup bar was still stocked when the table got served")
	g.queue_free()
	await get_tree().process_frame


func _test_barista_target_refresh() -> void:
	print("== cafeteria smoke: barista target follows pickup relayout ==")
	_practice_session(44446)
	var g: Node = await _spawn(_tiny_level({
		"starting_money": 200, "pickup_capacity": 1, "goal_coins": 100000,
	}))
	g._move_to(g.pad_barista_pos())
	g._interact()
	check(bool(g.workers["barista"]["hired"]), "barista hired for target test")
	var old_target: Vector2 = g.world_view.pass_center(0)
	g.workers["barista"]["state"] = "to_pass"
	g.workers["barista"]["slot"] = 0
	g.workers["barista"]["has_target"] = true
	g.workers["barista"]["target"] = old_target
	g.workers["barista"]["pos"] = Vector2(930.0, 860.0)
	g._move_to(Vector2(560.0, 760.0))
	g._interact()
	g._move_to(g.pad_upgrade_pos())
	g._interact()
	check(g.cafe_level == 1, "cafe upgraded while barista walks to pickup")
	check(g.world_view.pass_center(0) != old_target, "pickup slots move on upgrade")
	check(g.workers["barista"]["target"] == g.world_view.pass_center(0), "barista follows the relocated pickup slot")
	g.queue_free()
	await get_tree().process_frame


func _test_hire_helpers() -> void:
	print("== cafeteria smoke: hire picker, barista, cleaner, cashier ==")
	_practice_session(44444)
	var g: Node = await _spawn(_tiny_level({
		"starting_money": 500, "brew_ticks": 3, "pickup_capacity": 3, "goal_coins": 100000,
	}))
	g._move_to(Vector2(560.0, 760.0))

	# --- Picker: harvests beans and fills the grinder.
	check(g.picker_cost() == 30 and g.barista_cost() == 40 and g.cleaner_cost() == 35 and g.cashier_cost() == 40, "helper prices")
	g._move_to(g.pad_picker_pos())
	g._interact()
	check(bool(g.workers["picker"]["hired"]), "picker hired")
	check(g.money == 470, "picker cost paid")
	check(g.workers["picker"]["view"] != null, "picker view spawned")
	g._update_workers(0.1)
	check(g.workers["picker"]["view"].facing == "back", "picker faces back when walking up to the plots")
	check(not g.picker_pad_label.visible, "picker pad disappears once hired")
	g._interact()
	check(g.money == 470, "no repeat picker hire while in zone")
	g._move_to(Vector2(560.0, 760.0))
	g._interact()
	g._move_to(g.pad_picker_pos())
	g._interact()
	check(g.money == 470, "already-hired picker is not charged again")
	var grounds_before: int = g.grounds
	for _i in 80:
		g._update_workers(5.0)
	check(g.grounds_deposits >= 4, "picker harvested and delivered beans (deposits=%d)" % g.grounds_deposits)
	check(g.grounds > grounds_before, "picker filled the grinder")
	check(g.beans_harvested >= 4, "picker harvested plots")
	var any_cut := false
	for timer in g.plot_timers:
		if int(timer) > 0:
			any_cut = true
	check(any_cut, "picker left cut plots regrowing")

	# --- Barista: picks cups to the counter.
	g._move_to(Vector2(560.0, 760.0))
	for _i in 6:
		g._world_tick()
	check(g.ready_coffees.size() >= 2, "machines brewed cups")
	var brewed: int = g.ready_coffees.size()
	g._move_to(g.pad_barista_pos())
	g._interact()
	check(bool(g.workers["barista"]["hired"]), "barista hired")
	check(g.money == 430, "barista cost paid")
	check(g.workers["barista"]["view"] != null, "barista view spawned")
	check(not g.barista_pad_label.visible, "barista pad disappears once hired")
	var stock_before: int = g.counter_stock
	for _i in 80:
		g._update_workers(5.0)
	check(g.ready_coffees.is_empty(), "barista emptied the pickup bar")
	check(g.cup_views.is_empty(), "picked cup views removed")
	check(g.counter_stock >= stock_before + brewed, "barista delivered cups to the counter")

	# --- Barista serves tables from the counter stock.
	g._move_to(Vector2(560.0, 760.0))
	for _i in 20:
		g._world_tick()
		g._update_customers(10.0)
	check(str((g.tables[0] as Dictionary)["state"]) in ["waiting", "eating"], "a guest is sitting at the first table")
	var served_before: int = g.tables_served
	for _i in 120:
		g._update_workers(5.0)
		g._world_tick()
		g._update_customers(10.0)
		if g.tables_served > served_before:
			break
	check(g.tables_served > served_before, "barista served a waiting table from the counter stock")
	check(g.earned >= 15, "dine-in sale paid at least coffee_value + tip")

	# --- Cleaner: walks to a dirty table and cleans it.
	g.tables[0]["state"] = "dirty"
	g.tables[0]["clean_progress"] = 0
	g.tables[0]["view"] = null
	g.tables[0]["arrived"] = false
	var cleaned_before: int = g.tables_cleaned
	g._move_to(g.pad_cleaner_pos())
	g._interact()
	check(bool(g.workers["cleaner"]["hired"]), "cleaner hired")
	check(not g.cleaner_pad_label.visible, "cleaner pad disappears once hired")
	var cleaner_money: int = g.money
	g._move_to(Vector2(560.0, 760.0))
	for _i in 80:
		g._update_workers(5.0)
		g._world_tick()
		if str((g.tables[0] as Dictionary)["state"]) == "free":
			break
	check(g.tables_cleaned > cleaned_before, "cleaner cleaned the dirty table")
	check(str((g.tables[0] as Dictionary)["state"]) == "free", "table is free after the cleaner finished")
	check(g.money >= cleaner_money - 100, "cleaner hire paid (no negative money)")

	# --- Cashier: serves the takeaway queue from the counter on its own.
	g._move_to(g.pad_cashier_pos())
	g._interact()
	check(g.cashier_hired, "cashier hired")
	check(bool(g.world_view.cashier_hired), "cashier drawn behind the counter")
	check(not g.cashier_pad_label.visible, "cashier pad disappears once hired")
	g._move_to(Vector2(560.0, 760.0))
	g.counter_stock = 5
	var served_count_before: int = g.customer_served_count
	for _i in 160:
		g._world_tick()
		g._update_customers(10.0)
		if g.counter_stock == 0 and g.customer_served_count > served_count_before:
			break
	check(g.customer_served_count > served_count_before, "cashier served the takeaway queue without the player")
	g.queue_free()
	await get_tree().process_frame


func _test_win_and_daily_save() -> void:
	print("== cafeteria smoke: win and daily save ==")
	GameSession.game_id = "cafeteria"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g: Node = await _spawn(_tiny_level({"goal_coins": 10, "brew_ticks": 1, "pickup_capacity": 1, "starting_grounds": 5}))
	g._move_to(Vector2(560.0, 760.0))
	g._world_tick()
	check(g.ready_coffees == [0], "coffee brewed on the first tick")
	g._move_to(g.world_view.pass_center(0))
	g._interact()
	check(g.carry_coffees == 1, "cup picked up")
	g._move_to(WorldView.COUNTER_CENTER)
	g._interact()
	check(g.counter_stock == 1, "coffee dropped at the counter")
	for _i in 40:
		g._world_tick()
		g._update_customers(10.0)
		if g.finished:
			break
	check(g.finished, "win when a customer pays and earned reaches the goal")
	check(g.screen_fx_layer.get_child_count() > 0, "win confetti plays on the fixed screen-space layer")
	check(not g._joystick_press(Vector2(540.0, 1300.0)), "joystick disabled after winning")
	var queue_before: int = g.queue.size()
	g._world_tick()
	check(g.queue.size() == queue_before, "world frozen after winning")

	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(g, "win_overlay.gd"), "win overlay shown")
	var saved := SaveManager.get_daily_result("cafeteria", TEST_DATE)
	check(not saved.is_empty(), "cafeteria daily result saved")
	check(int(saved.get("goal_coins", 0)) == 10, "goal saved")
	check(int(saved.get("beans", -1)) == 0, "beans stat saved")
	check(int(saved.get("tables_served", -1)) == 0, "tables_served stat saved")
	check(int(saved.get("tables_cleaned", -1)) == 0, "tables_cleaned stat saved")
	check(int(saved.get("time_ms", 0)) > 0, "time saved")
	check(SaveManager.current_streak("cafeteria", TEST_DATE) == 1, "cafeteria streak is 1")
	g.queue_free()
	await get_tree().process_frame


func _test_practice_and_menu() -> void:
	print("== cafeteria smoke: practice + difficulty menu ==")
	GameSession.game_id = "cafeteria"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 12345
	GameSession.difficulty = 1
	var g: Node = await _spawn()
	var dp1 := Gen.difficulty_params(1)
	check(g.difficulty == 1, "practice difficulty 1")
	check(int(g.level["max_machines"]) == int(dp1["max_machines"]), "practice d1 level from generator")
	check((g.level["cafe_upgrade_costs"] as Array).size() == 2, "practice d1 has two cafe upgrades")
	g.earned = int(g.level["goal_coins"])
	g._interact()
	check(g.finished, "practice finishes on the goal")
	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(g, "win_overlay.gd"), "practice win overlay shown")
	check(SaveManager.practice_best_time_ms("cafeteria") > 0, "practice best recorded")
	g.queue_free()
	await get_tree().process_frame

	SaveManager.set_difficulty_override(0)
	GameSession.game_id = "cafeteria"
	GameSession.mode = "daily"
	GameSession.date_string = "2001-01-02"
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g2: Node = await _spawn({}, true)
	var menu = _find_menu(g2)
	check(menu != null, "cafeteria scene has hamburger menu")
	if menu != null:
		check(menu.game_id == "cafeteria" and menu.mode == "daily", "menu wired for cafeteria daily")
		menu.open_drawer()
		check(menu.is_open(), "menu drawer opens")
		check(menu._options_box.get_child_count() == 7, "menu lists Default + levels 1..6")
		menu.select_level(2)
		check(SaveManager.get_difficulty_override() == 2, "menu saves difficulty override")
		check(not menu.is_open(), "menu closes after selection")
		check(GameSession.difficulty == Registry.resolve_difficulty("cafeteria", "daily", 2), "callback resolves cafeteria difficulty")
		check(GameSession.difficulty == 2, "cafeteria daily override level 2")
	var g3: Node = await _spawn()
	check(g3.difficulty == 2, "restarted game uses new difficulty")
	check(int(g3.level["max_machines"]) == int(Gen.difficulty_params(2)["max_machines"]), "restarted game has level 2 cafe")
	g2.queue_free()
	g3.queue_free()
	await get_tree().process_frame
