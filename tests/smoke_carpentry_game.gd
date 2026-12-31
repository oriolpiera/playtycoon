extends Node
## Headless end-to-end smoke test of Carpentry Tycoon (movement prototype).
## Run: godot --headless --path . tests/smoke_carpentry_game.tscn

const Gen := preload("res://games/carpentry/carpentry_generator.gd")
const WorldView := preload("res://games/carpentry/carpentry_world_view.gd")
const Art := preload("res://games/carpentry/carpentry_art.gd")
const Registry := preload("res://core/game_registry.gd")
const TEST_SAVE := "user://test_tycoon_progress.json"
const TEST_DATE := "2001-01-01"
const CARPENTRY_SCENE := "res://games/carpentry/carpentry_game.tscn"
const EXPECTED_ASSETS := [
	"carpentry_timber_ripe", "carpentry_timber_grow",
	"carpentry_workshop", "carpentry_workshop_bay", "carpentry_sawmill",
	"carpentry_workbench", "carpentry_carpenter", "carpentry_carpenter_front",
	"carpentry_carpenter_logger", "carpentry_carpenter_sawyer", "carpentry_carpenter_runner",
	"carpentry_carpenter_front_logger", "carpentry_carpenter_front_sawyer",
	"carpentry_carpenter_front_runner", "carpentry_cashier",
	"carpentry_customer_a", "carpentry_customer_b", "carpentry_customer_c",
	"carpentry_customer_a_back", "carpentry_customer_b_back", "carpentry_customer_c_back",
	"carpentry_pad",
]

var _failures := 0


func _ready() -> void:
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	await _test_daily_and_joystick()
	await _test_camera_follow()
	await _test_three_stage_chain()
	await _test_customer_advance_walk_reset()
	await _test_pads_and_capacities()
	await _test_helpers()
	await _test_stuck_overlay()
	await _test_win_and_daily_save()
	await _test_practice_and_menu()

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	Engine.time_scale = 1.0

	print("smoke_carpentry_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func _tiny_level(over: Dictionary = {}) -> Dictionary:
	var lvl := {
		"version": 1, "game": "carpentry", "seed": 1, "difficulty": 1, "tick_ms": 100,
		"starting_money": 30, "starting_workbenches": 1, "starting_logs": 2,
		"furniture_value": 10, "timber_plots": 2, "regrow_ticks": 2,
		"log_capacity": 6, "plank_capacity": 3, "counter_capacity": 2,
		"queue_capacity": 2, "carry_capacity": 2, "furniture_carry": 1,
		"craft_ticks": 2, "max_workbenches": 2, "workbench_base_cost": 25,
		"workbench_cost_growth": 1.25, "workbench_costs": [25, 32, 40, 49],
		"logger_cost": 30, "logger_ticks": 2, "sawyer_ticks": 2,
		"runner_ticks": 2, "cashier_cost": 40, "cashier_ticks": 5,
		"workshop_upgrade_costs": [20, 30], "workshop_upgrade_workbenches": 1,
		"workshop_upgrade_planks": 1, "workshop_upgrade_counter": 1,
		"workshop_upgrade_carry": 1,
		"goal_coins": 10000, "par_ticks": 100, "solution": [],
	}
	for k in over:
		lvl[k] = over[k]
	return lvl


func _spawn(override_level: Dictionary = {}, skip_reload: bool = false) -> Node:
	var scene: PackedScene = load(CARPENTRY_SCENE)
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
	GameSession.game_id = "carpentry"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = seed_value
	GameSession.difficulty = 1


func _test_daily_and_joystick() -> void:
	print("== carpentry smoke: daily load and joystick ==")
	GameSession.game_id = "carpentry"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g: Node = await _spawn()
	check(g.difficulty == 4, "daily uses daily difficulty 4")
	check(g.mode == "daily", "daily mode")
	check(g.money == 30 and g.earned == 0, "initial coins and earned")
	check(g.workbenches == int(g.level["starting_workbenches"]), "starting workbenches")
	check(g.craft_timers.size() == g.workbenches and g.crafted.is_empty(), "workbench state initialised")
	check(g.plots == int(g.level["timber_plots"]) and g.plot_timers.size() == g.plots, "timber plots initialised ripe")
	check(g.plot_timers == [0, 0, 0, 0, 0, 0], "all six plots ripe at start")
	check(g.log_pile == 6 and g.plank_rack == 0, "sawmill starts with six logs and no planks")
	check(g.carry_logs == 0 and g.carry_planks == 0 and g.carry_furniture == 0, "empty per-stage carry")
	check(g.counter_stock == 0 and g.workshop_level == 0, "empty counter and base workshop")
	check(g.player_pos == Vector2(420.0, 930.0), "player starts in the workshop")
	check(g.world_camera != null and g.world_camera.zoom.x > 1.0, "playfield camera is zoomed in to reveal the world while walking")
	check(g.world_viewport != null and g.world_viewport.size == Vector2i(952, 1180), "playfield renders through a viewport camera")
	check(g.world_camera.position_smoothing_enabled, "camera follow is smoothed")
	check(g.world_camera.limit_left == WorldView.PLAY_RECT.position.x and g.world_camera.limit_right == WorldView.PLAY_RECT.end.x, "camera limits stay inside playfield width")
	check(g.world_camera.limit_top <= WorldView.PLAY_RECT.position.y - 30.0 and g.world_camera.limit_bottom >= WorldView.PLAY_RECT.end.y + 24.0, "camera limits include full sprite bounds at vertical edges")
	check(g.world_view.max_workshop_levels == g.workshop_upgrade_count(), "future workshop bays are tracked for reserved outlines")
	check(g.world_view.reserved_workshop_bay_count() == 2, "both workshop bays reserved at start")
	check(g.world_view.reserved_workbench_slot_count() == maxi(0, g.world_view.unlocked_workbench_slots() - g.world_view.workbench_slots), "unbuilt workbench slots counted as reserved")
	check(g.hud_view != null and g.hud_view.get_parent() == g.ui_layer, "HUD pills live on the fixed UI layer")
	check(g.coins_label.get_parent() == g.ui_layer and g.carry_hud_label.get_parent() == g.ui_layer, "HUD stat labels stay fixed on the UI layer")
	check(g.sawmill_label.get_parent() == g.world_ui and g.workbench_pad_label.get_parent() == g.world_ui, "world labels move with the camera")
	check(g.world_ui.get_parent() == g.world_viewport, "world labels are rendered inside the playfield viewport")
	check(g.player_view.has_method("set_facing"), "worker view supports directional facing")
	Art.use_art = false
	check(Art.texture("carpentry_carpenter") == null, "use_art flag disables sprite lookup")
	Art.use_art = true
	Art.clear_cache()
	check(Art.texture("__missing_carpentry_asset__") == null, "missing sprite falls back to vector art")
	for asset_name in EXPECTED_ASSETS:
		var asset_path := "res://games/carpentry/assets/%s.png" % asset_name
		check(ResourceLoader.exists(asset_path), "%s sprite exists" % asset_name)
		var tex := Art.texture(asset_name)
		check(tex != null and tex.get_width() > 0 and tex.get_height() > 0, "%s sprite loads" % asset_name)
		check(Art.TARGET_HEIGHT.has(asset_name), "%s has a target height" % asset_name)
	for variant in range(4):
		var suffix: String = ["", "_logger", "_sawyer", "_runner"][variant]
		g.player_view.variant = variant
		g.player_view.facing = "back"
		check(g.player_view._art_key() == "carpentry_carpenter" + suffix, "variant %d back art key" % variant)
		g.player_view.facing = "front"
		check(g.player_view._art_key() == "carpentry_carpenter_front" + suffix, "variant %d front art key" % variant)
	g.player_view.variant = 0
	g.player_view.set_facing("front")
	check(g.world_view.plot_center(0) == WorldView.PLOT_POSITIONS[0], "plot center helper")
	check(g.world_view.workbench_center(0) == WorldView.WORKBENCH_POSITIONS[0], "workbench center helper")
	check(g.world_view.workbench_center(1) != g.world_view.workbench_center(0), "workbench slots laid out separately")
	check(g.carry_cap() == int(g.level["carry_capacity"]), "base carry cap")
	check(g.furniture_carry_cap() == int(g.level["furniture_carry"]), "base furniture carry cap")
	check(g.plank_capacity() == int(g.level["plank_capacity"]), "base plank rack capacity")
	check(g.counter_capacity() == int(g.level["counter_capacity"]), "base counter capacity")
	check(g.log_capacity() == int(g.level["log_capacity"]), "base log pile capacity")
	check(g.queue_cap() == int(g.level["queue_capacity"]), "base queue cap")
	check(g.max_workbenches_cap() == int(g.level["max_workbenches"]), "base workbench cap mirrors level")
	check(g.world_view.unlocked_workbench_slots() == g.max_workbenches_cap(), "workbench slots mirror cap")
	check(g.pad_workbench_pos() != g.pad_workshop_pos() and g.pad_logger_pos() != g.pad_sawyer_pos(), "pads sit at different spots")
	check(g.pad_runner_pos() != g.pad_cashier_pos(), "helper pads sit at different spots")
	check(g.workbench_pad_label.visible and g.workbench_pad_label.text == "WORKBENCH\n%d" % g.next_workbench_cost(), "workbench pad label")
	check(g.workshop_pad_label.visible and g.workshop_pad_label.text == "WORKSHOP\n%d" % g.next_workshop_cost(), "workshop pad label")
	check(g.logger_pad_label.visible and g.logger_pad_label.text == "LOGGER\n%d" % g.logger_cost(), "logger pad label")
	check(g.sawyer_pad_label.visible and g.sawyer_pad_label.text == "SAWYER\n%d" % g.sawyer_cost(), "sawyer pad label")
	check(g.runner_pad_label.visible and g.runner_pad_label.text == "RUNNER\n%d" % g.runner_cost(), "runner pad label")
	check(g.cashier_pad_label.visible and g.cashier_pad_label.text == "CASHIER\n%d" % g.cashier_cost(), "cashier pad label")
	check(g.world_view.pads.size() == 6, "six purchase pads visible at start")
	check(g.coins_label.text == "30", "coins HUD label")
	check(g.carry_hud_label.text == "L0 P0 F0", "per-stage carry HUD label")
	check(g.workshop_label.text == "LV 0/2", "workshop level HUD label")
	check(g.sawmill_label.text == "PILE 6  RACK 0", "sawmill label")
	check(g.counter_label.text == "STOCK 0  QUEUE 0", "counter label")
	check(not bool(g.workers["logger"]["hired"]) and not bool(g.workers["sawyer"]["hired"]) \
		and not bool(g.workers["runner"]["hired"]) and not g.cashier_hired, "no helpers hired")
	check(g.hint_label.text.contains("LOGS") or g.hint_label.text.contains("logs"), "initial hint explains logs")

	# Joystick: HUD strip rejected, drag clamps to radius, movement at 430 px/s.
	check(not g._joystick_press(Vector2(540.0, 100.0)), "joystick press in the top HUD ignored")
	check(g._joystick_press(Vector2(540.0, 1300.0)), "joystick press accepted in play area")
	g._joystick_drag(Vector2(540.0 + 400.0, 1300.0))
	check(g.joystick_knob == Vector2(110.0, 0.0), "knob offset clamped to radius")
	var x0: float = g.player_pos.x
	g._move_player(0.5)
	check(absf(g.player_pos.x - (x0 + 215.0)) < 0.01 and absf(g.player_pos.y - 930.0) < 0.01, "walks right at 430 px/s")
	check(g.moving, "moving flag set")
	g._joystick_drag(Vector2(540.0 + 10.0, 1300.0))
	var pos_before: Vector2 = g.player_pos
	g._move_player(0.5)
	check(g.player_pos == pos_before and not g.moving, "deadzone stops movement")
	g._joystick_drag(Vector2(540.0 - 400.0, 1300.0 - 400.0))
	check(g.joystick_knob.length() <= 110.01 and g.joystick_knob.length() > 109.9, "diagonal knob clamped to radius")
	g._move_player(3.0)
	check(g.player_pos == Vector2(112.0, 440.0), "player clamped to playfield bounds")
	# Facing: moving down shows the front, moving up shows the back, horizontal keeps facing.
	g._joystick_drag(Vector2(540.0, 1300.0 + 110.0))
	g._move_player(0.1)
	check(g.player_view.facing == "front", "walking down faces the camera")
	g._joystick_drag(Vector2(540.0 + 110.0, 1300.0))
	g._move_player(0.1)
	check(g.player_view.facing == "front", "walking right keeps front facing")
	g._joystick_drag(Vector2(540.0, 1300.0 - 110.0))
	g._move_player(0.1)
	check(g.player_view.facing == "back", "walking up shows the back")
	g._joystick_drag(Vector2(540.0, 1300.0 - 110.0))
	g._animate_player(0.1)
	check(absf(g.player_view.scale.x - 1.0) > 0.0001 or absf(g.player_view.scale.y - 1.0) > 0.0001, "walking squashes the sprite procedurally")
	g._joystick_drag(Vector2(540.0 - 110.0, 1300.0))
	g._move_player(0.1)
	check(g.player_view.facing == "back", "walking left keeps back facing")
	g._joystick_release()
	check(not g.joystick_active and g.joystick_knob == Vector2.ZERO and not g.moving, "release resets joystick")
	g.queue_free()
	await get_tree().process_frame


func _test_camera_follow() -> void:
	print("== carpentry smoke: camera follows player at workshop edges ==")
	_practice_session(55556)
	var g: Node = await _spawn(_tiny_level())
	g.manual_sim = false
	g.world_camera.position_smoothing_enabled = false
	var start_center: Vector2 = g.world_camera.get_screen_center_position()
	var bounds := Vector2(g.world_viewport.size)
	var zoom: float = g.world_camera.zoom.x
	g._move_to(Vector2(112.0, 440.0))
	g._process(0.016)
	await get_tree().process_frame
	g._process(0.016)
	var center_tl: Vector2 = g.world_camera.get_screen_center_position()
	check(center_tl != start_center, "camera follows the player when walking")
	_check_carpenter_in_view(g, center_tl, bounds, zoom, "top-left")
	g.carry_logs = 1
	g._sync_labels()
	g._process(0.016)
	_check_carry_label_in_view(g, center_tl, zoom, "top-left")
	g._move_to(Vector2(968.0, 1530.0))
	g._process(0.016)
	await get_tree().process_frame
	g._process(0.016)
	var center_br: Vector2 = g.world_camera.get_screen_center_position()
	check(center_br.x > center_tl.x and center_br.y > center_tl.y, "camera pans across the workshop")
	_check_carpenter_in_view(g, center_br, bounds, zoom, "bottom-right")
	_check_carry_label_in_view(g, center_br, zoom, "bottom-right")
	g._move_to(Vector2(968.0, 440.0))
	g._process(0.016)
	await get_tree().process_frame
	g._process(0.016)
	var center_tr: Vector2 = g.world_camera.get_screen_center_position()
	_check_carry_label_in_view(g, center_tr, zoom, "top-right")
	g.queue_free()
	await get_tree().process_frame


func _check_carry_label_in_view(g: Node, center: Vector2, zoom: float, edge: String) -> void:
	var half_view := Vector2(g.world_viewport.size) * 0.5 / zoom
	var view := Rect2(center - half_view, half_view * 2.0)
	var label_rect := Rect2(g.carry_label.position, g.carry_label.size)
	check(g.carry_label.visible and view.encloses(label_rect),
		"carry badge stays inside camera view at %s edge (label=%s view=%s)" % [edge, str(label_rect), str(view)])


func _check_carpenter_in_view(g: Node, center: Vector2, bounds: Vector2, zoom: float, edge: String) -> void:
	var sprite_h := 114.0 * 1.14
	var sprite_w := sprite_h * 0.72
	var feet_world: Vector2 = g.player_pos + Vector2(0.0, 114.0 * 0.46)
	var feet_screen: Vector2 = (feet_world - center) * zoom + bounds * 0.5
	var left := feet_screen.x - sprite_w * 0.5 * zoom
	var right := feet_screen.x + sprite_w * 0.5 * zoom
	var top := feet_screen.y - sprite_h * zoom
	var bottom := feet_screen.y
	check(left >= -0.01 and right <= bounds.x + 0.01 and top >= -0.01 and bottom <= bounds.y + 0.01,
		"carpenter fully visible at %s edge (l=%.1f r=%.1f t=%.1f b=%.1f)" % [edge, left, right, top, bottom])


func _test_three_stage_chain() -> void:
	print("== carpentry smoke: logs -> planks -> furniture -> counter queue ==")
	_practice_session(22222)
	var g: Node = await _spawn(_tiny_level())
	g.queue_flow.spawn_timer = 9999
	g._interact()
	check(g.carry_logs == 0 and g.logs_harvested == 0, "nothing harvested at start position")

	# Timber plots: harvest ripe plots, regrow timer blocks re-harvest, carry cap 2.
	g._move_to(g.world_view.plot_center(0))
	g._interact()
	check(g.carry_logs == 1 and g.logs_harvested == 1, "harvest first ripe plot into log carry")
	check(g.plot_timers[0] == int(g.level["regrow_ticks"]), "harvested plot starts regrow timer")
	check(g.carry_hud_label.text == "L1 P0 F0" and g.carry_label.visible and g.carry_label.text == "L1", "carry HUD shows logs")
	check(g.plot_views[0] != null and not bool(g.plot_views[0].ripe), "plot view shows regrowing state")
	g._interact()
	check(g.carry_logs == 1 and g.logs_harvested == 1, "regrowing plot cannot be harvested again")
	g._move_to(g.world_view.plot_center(1))
	g._interact()
	check(g.carry_logs == 2 and g.logs_harvested == 2, "second plot fills base carry cap 2")
	g._move_to(Vector2(420.0, 930.0))
	g._interact()
	g._world_tick()
	g._world_tick()
	check(g.plot_timers[0] == 0 and g.plot_timers[1] == 0, "plots regrow after regrow_ticks")
	g._move_to(g.world_view.plot_center(0))
	g._interact()
	check(g.carry_logs == 2 and g.plot_timers[0] == 0, "full log carry does not harvest")

	# Sawmill: unload logs into the pile, saw one log per tick, pick planks to carry.
	g._move_to(WorldView.SAWMILL_CENTER)
	g._interact()
	check(g.carry_logs == 0 and g.log_pile == 4, "sawmill unloads carried logs into the log pile")
	check(g.carry_planks == 0 and g.plank_rack == 0, "no planks ready before sawing")
	g._world_tick()
	check(g.log_pile == 3 and g.plank_rack == 1 and g.planks_sawn == 1, "standing at sawmill saws one log per tick")
	g._interact()
	check(g.carry_planks == 1 and g.plank_rack == 0, "walking at sawmill picks planks into carry")
	g._world_tick()
	g._interact()
	check(g.carry_planks == 2 and g.plank_rack == 0, "plank carry fills to cap 2")
	check(g.carry_hud_label.text == "L0 P2 F0", "carry HUD shows planks")
	g._world_tick()
	check(g.log_pile == 1 and g.plank_rack == 1 and g.planks_sawn == 3, "sawing continues while standing there")
	g._interact()
	check(g.carry_planks == 2 and g.plank_rack == 1, "full plank carry leaves planks on the rack")
	check(g.sawmill_label.text == "PILE 1  RACK 1", "sawmill label tracks pile and rack")

	# Workbench: load one plank, timed crafting, pick finished furniture.
	g._move_to(g.world_view.workbench_center(0))
	g._interact()
	check(g.craft_timers[0] == int(g.level["craft_ticks"]) and g.carry_planks == 1, "workbench consumes one plank to start crafting")
	check(g.workbench_views[0].state == "crafting", "workbench view shows crafting")
	g._interact()
	check(g.carry_planks == 1 and g.craft_timers[0] == int(g.level["craft_ticks"]), "busy workbench does not start a second craft")
	g._world_tick()
	check(g.craft_timers[0] == 1 and g.crafted.is_empty(), "workbench still crafting before craft_ticks")
	g._world_tick()
	check(g.craft_timers[0] == 0 and g.crafted == [0] and g.furniture_crafted == 1, "workbench finishes furniture after craft_ticks")
	check(g.workbench_views[0].state == "ready", "workbench view shows ready furniture")
	g._interact()
	check(g.crafted.is_empty() and g.carry_furniture == 1, "finished furniture picked into furniture carry")
	check(g.carry_hud_label.text == "L0 P1 F1" and g.carry_label.text == "P1 F1", "per-stage carry shows planks and furniture")
	g._interact()
	check(g.carry_planks == 0 and g.craft_timers[0] == int(g.level["craft_ticks"]), "remaining plank starts the next craft at the same bench")

	# Counter: drop furniture, customers queue and pay furniture_value.
	g._move_to(WorldView.COUNTER_CENTER)
	g._interact()
	check(g.counter_stock == 1 and g.carry_furniture == 0 and g.furniture_delivered == 1, "delivery counter accepts furniture")
	check(g.counter_label.text == "STOCK 1  QUEUE 0", "counter label tracks stock")
	g._move_to(Vector2(420.0, 930.0))
	g._interact()
	g.queue_flow.spawn_timer = 0
	for _i in 60:
		g._world_tick()
		g._update_customers(10.0)
		if not g.queue.is_empty() and bool(g.queue[0]["arrived"]):
			break
	check(g.queue.size() == 1 and bool(g.queue[0]["arrived"]), "customer arrives at the counter queue")
	check(g.queue[0]["pos"] == WorldView.QUEUE_SLOTS[0], "customer takes the front queue slot")
	check(g.queue[0]["view"].waiting, "waiting customer shows furniture bubble")
	check(g.counter_label.text == "STOCK 1  QUEUE 1", "queue label updates")
	g.queue_flow.spawn_timer = 9999
	for _i in 6:
		g._world_tick()
	check(g.earned == 0 and g.queue.size() == 1, "no sale without player or cashier")
	g._move_to(WorldView.COUNTER_CENTER)
	g._world_tick()
	check(g.earned == 10 and g.money == 40 and g.furniture_sold == 1, "standing at counter serves the queue for furniture_value")
	check(g.counter_stock == 0 and g.queue.is_empty(), "served customer leaves the queue and stock decrements")
	check(g.progress_label.text == "Earned 10 / 10000", "progress label updates")
	check(g.customer_served_count == 1 and g.queue_flow.serve_cooldown == g.PLAYER_SERVE_TICKS, "player serve cooldown starts")
	check(g.queue.is_empty() and not g.leavers.is_empty(), "served customer walks away")

	# Player serve cooldown and one-customer-per-serve cadence.
	g._spawn_customer()
	g._update_customers(10.0)
	g.counter_stock = 1
	g._world_tick()
	check(g.furniture_sold == 1 and g.counter_stock == 1 and g.queue.size() == 1, "serve cooldown blocks immediate second sale")
	for _i in g.PLAYER_SERVE_TICKS - 1:
		g._world_tick()
	check(g.furniture_sold == 2 and g.counter_stock == 0 and g.queue.is_empty(), "next customer served after cooldown")

	# Queue capacity limits waiting customers.
	g._move_to(Vector2(420.0, 930.0))
	g.counter_stock = 2
	g.queue_flow.spawn_timer = 0
	g.queue.clear()
	for _i in 200:
		g._world_tick()
		g._update_customers(10.0)
		if g.queue.size() >= g.queue_cap():
			break
	check(g.queue.size() == g.queue_cap(), "queue fills to queue_cap")
	for _i in 20:
		g._world_tick()
		g._update_customers(10.0)
	check(g.queue.size() == g.queue_cap(), "queue never exceeds queue_cap")
	g.queue_free()
	await get_tree().process_frame


func _test_customer_advance_walk_reset() -> void:
	print("== carpentry smoke: customer walk pose resets after advancing ==")
	_practice_session(22224)
	var g: Node = await _spawn(_tiny_level())
	g.queue_flow.spawn_timer = 9999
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
	check(bool(second["arrived"]) and (second["pos"] as Vector2) == WorldView.QUEUE_SLOTS[0], "second customer reaches slot 0")
	check(absf(second_view.rotation) < 0.001, "advancing customer rotation resets on arrival")
	check(second_view.scale.is_equal_approx(Vector2(0.95, 0.95)), "advancing customer scale resets on arrival")
	check(second_view.facing == "back", "customer walking up shows the back")
	g.queue_free()
	await get_tree().process_frame


func _test_pads_and_capacities() -> void:
	print("== carpentry smoke: WORKBENCH / WORKSHOP pads and per-stage capacities ==")
	_practice_session(33333)
	var g: Node = await _spawn(_tiny_level({"starting_money": 200}))
	check(g.money == 200, "starts with 200 coins")
	check(g.max_workbenches_cap() == 2 and g.world_view.unlocked_workbench_slots() == 2, "tiny base cap 2 workbenches")
	check(g.carry_cap() == 2 and g.furniture_carry_cap() == 1, "base carry caps 2 / 1")
	check(g.plank_capacity() == 3 and g.counter_capacity() == 2, "base plank/counter capacities 3 / 2")
	check(g.world_view.max_workshop_levels == 2 and g.world_view.reserved_workshop_bay_count() == 2, "two reserved workshop bays at start")
	check(g.world_view.reserved_workbench_slot_count() == 1, "unbuilt second workbench drawn as reserved slot")
	check(g.workbench_pad_label.visible and g.workbench_pad_label.text == "WORKBENCH\n32", "workbench pad shows next cost")
	check(g.workshop_pad_label.visible and g.workshop_pad_label.text == "WORKSHOP\n20", "workshop pad shows first upgrade cost")

	# Build the second workbench at the WORKBENCH pad.
	g._move_to(g.pad_workbench_pos())
	g._interact()
	check(g.workbenches == 2 and g.craft_timers.size() == 2 and g.workbenches_bought == 1, "second workbench built")
	check(g.money == 168, "workbench cost 32 paid")
	check(g.workbench_views.size() == 2 and g.world_view.workbench_slots == 2, "second workbench view added")
	check(g.world_view.reserved_workbench_slot_count() == 0, "reserved workbench footprint disappears once built")
	check(not g.workbench_pad_label.visible, "workbench pad hides at base cap")
	var money_at_cap: int = g.money
	g._move_to(Vector2(420.0, 930.0))
	g._interact()
	g._move_to(g.pad_workbench_pos())
	g._interact()
	check(g.money == money_at_cap and not _has_ui_label(g, "MAX WORKBENCH"), "hidden workbench pad stays silent at cap")

	# First WORKSHOP upgrade: new bay, more stations/rack/counter/carry.
	g._move_to(Vector2(420.0, 930.0))
	g._interact()
	var pad_before: Vector2 = g.pad_workshop_pos()
	g._move_to(pad_before)
	g._interact()
	check(g.workshop_level == 1 and g.money == 148, "first workshop upgrade bought")
	check(g.max_workbenches_cap() == 3 and g.world_view.unlocked_workbench_slots() == 3, "upgrade raises workbench cap")
	check(g.plank_capacity() == 4 and g.counter_capacity() == 3, "upgrade raises plank rack and counter")
	check(g.carry_cap() == 3 and g.furniture_carry_cap() == 2, "upgrade raises carry caps")
	check(g.world_view.workshop_level == 1, "world view draws workshop bay")
	check(g.world_view.reserved_workshop_bay_count() == 1, "reserved workshop bay disappears when first tier is built")
	check(g.world_view.unlocked_workbench_slots() == 3 and g.world_view.reserved_workbench_slot_count() == 1, "new workbench slot reserved after upgrade")
	check(g.pad_workshop_pos() != pad_before, "workshop pad moves to the next bay footprint")
	check(g.workbench_pad_label.visible and g.workbench_pad_label.text == "WORKBENCH\n40", "workbench pad returns after upgrade")
	g._interact()
	check(g.workshop_level == 1 and g.money == 148, "no repeat workshop upgrade while lingering")

	# Second WORKSHOP upgrade to max.
	g._move_to(Vector2(420.0, 930.0))
	g._interact()
	g._move_to(g.pad_workshop_pos())
	g._interact()
	check(g.workshop_level == 2 and g.money == 118, "second workshop upgrade bought")
	check(g.max_workbenches_cap() == 4 and g.plank_capacity() == 5 and g.counter_capacity() == 4, "second upgrade raises caps again")
	check(g.carry_cap() == 4 and g.furniture_carry_cap() == 3, "second upgrade raises carry caps to 4 / 3")
	check(g.world_view.reserved_workshop_bay_count() == 0, "no reserved workshop bays remain at max level")
	check(not g.workshop_pad_label.visible, "workshop pad hides when maxed")
	check(g.workbench_pad_label.visible and g.workbench_pad_label.text == "WORKBENCH\n40", "workbench pad shows third workbench cost")
	var money_at_max: int = g.money
	g._move_to(Vector2(420.0, 930.0))
	g._interact()
	g._move_to(g.pad_workshop_pos())
	g._interact()
	check(g.money == money_at_max and not _has_ui_label(g, "WORKSHOP MAX"), "hidden workshop pad stays silent at max level")

	# Buy the third and fourth workbenches now unlocked by the upgrades.
	g._move_to(Vector2(420.0, 930.0))
	g._interact()
	g._move_to(g.pad_workbench_pos())
	g._interact()
	check(g.workbenches == 3 and g.money == money_at_max - 40, "third workbench built")
	check(g.workbench_pad_label.visible and g.workbench_pad_label.text == "WORKBENCH\n49", "workbench pad shows fourth workbench cost")
	g._move_to(Vector2(420.0, 930.0))
	g._interact()
	g._move_to(g.pad_workbench_pos())
	g._interact()
	check(g.workbenches == 4 and g.craft_timers.size() == 4, "fourth workbench built at max workshop")
	check(g.money == money_at_max - 40 - 49, "third and fourth workbench costs paid")
	check(not g.workbench_pad_label.visible, "workbench pad hides at total cap")

	# Upgraded log carry (4): harvest cycles until full.
	g._move_to(Vector2(420.0, 930.0))
	g._interact()
	g.plot_timers = [0, 0]
	g.carry_logs = 0
	g._move_to(g.world_view.plot_center(0))
	g._interact()
	g._move_to(g.world_view.plot_center(1))
	g._interact()
	check(g.carry_logs == 2, "two logs harvested into upgraded carry")
	g._move_to(Vector2(420.0, 930.0))
	g._interact()
	g._world_tick()
	g._world_tick()
	g._move_to(g.world_view.plot_center(0))
	g._interact()
	g._move_to(g.world_view.plot_center(1))
	g._interact()
	check(g.carry_logs == 4 and g.carry_hud_label.text == "L4 P0 F0", "upgraded log carry fills to 4")
	g.plot_timers = [0, 0]
	g._move_to(g.world_view.plot_center(0))
	g._interact()
	check(g.carry_logs == 4 and g.plot_timers[0] == 0, "full upgraded carry blocks harvest")

	# Upgraded plank rack capacity 5 and carry cap 4.
	g.carry_logs = 0
	g.log_pile = 6
	g.plank_rack = 0
	g._move_to(WorldView.SAWMILL_CENTER)
	g._interact()
	check(g.carry_logs == 0 and g.log_pile == 6, "empty carry unloads nothing")
	for _i in 6:
		g._world_tick()
	check(g.log_pile == 1 and g.plank_rack == 5 and g.planks_sawn == 5, "upgraded plank rack fills to 5")
	g._world_tick()
	check(g.plank_rack == 5 and g.log_pile == 1, "plank rack stalls at upgraded capacity")
	g._interact()
	check(g.carry_planks == 4 and g.plank_rack == 1, "upgraded plank carry fills to 4 and frees rack")

	# Upgraded counter capacity 4 and furniture carry 3 with overflow in hand.
	g._move_to(Vector2(420.0, 930.0))
	g._interact()
	g.carry_furniture = 3
	g.counter_stock = 0
	g._move_to(WorldView.COUNTER_CENTER)
	g._interact()
	check(g.counter_stock == 3 and g.carry_furniture == 0, "upgraded furniture carry drops 3 at counter")
	g.carry_furniture = 3
	g.counter_stock = 3
	g._interact()
	check(g.counter_stock == 4 and g.carry_furniture == 2, "counter caps at 4 with overflow kept in hand")
	g.queue_free()
	await get_tree().process_frame


func _test_helpers() -> void:
	print("== carpentry smoke: LOGGER, SAWYER, RUNNER and CASHIER helpers ==")
	# LOGGER harvests plots and carries logs to the sawmill pile.
	_practice_session(44441)
	var g: Node = await _spawn(_tiny_level({
		"starting_money": 500, "starting_logs": 0, "goal_coins": 100000,
		"timber_plots": 2, "regrow_ticks": 2, "log_capacity": 6,
	}))
	check(g.logger_cost() == 30 and g.sawyer_cost() == 35 and g.runner_cost() == 40 and g.cashier_cost() == 40, "helper prices")
	g._move_to(g.pad_logger_pos())
	g._interact()
	check(bool(g.workers["logger"]["hired"]) and g.money == 470, "logger hired")
	check(g.workers["logger"]["view"] != null, "logger view spawned")
	check(not g.logger_pad_label.visible, "logger pad hides once hired")
	check(not g.logger_pad_label.visible and g.world_view.pads.size() == 5, "five pads remain after hiring logger")
	g._interact()
	check(g.money == 470, "no repeat logger hire while in zone")
	g._move_to(Vector2(420.0, 930.0))
	g._interact()
	var logger_spawn: Vector2 = g.workers["logger"]["pos"]
	g._update_workers(0.1)
	check(g.workers["logger"]["view"].facing == "back", "logger walking up shows the back")
	check(absf(g.workers["logger"]["view"].scale.x - 1.0) > 0.0001 or absf(g.workers["logger"]["view"].scale.y - 1.0) > 0.0001, "logger walk animation squashes procedurally")
	for _i in 200:
		g._update_workers(0.1)
		if g.log_pile > 0:
			break
	check(g.logs_harvested >= 1, "logger harvests ripe plots")
	check(g.log_pile >= 1, "logger carries logs to the sawmill pile")
	check(g.workers["logger"]["pos"] != logger_spawn, "logger walks between plots and sawmill")
	g.queue_free()
	await get_tree().process_frame

	# SAWYER converts logs into planks on its interval without the player.
	_practice_session(44442)
	var g2: Node = await _spawn(_tiny_level({
		"starting_money": 500, "starting_logs": 6, "goal_coins": 100000,
		"log_capacity": 6, "plank_capacity": 3, "sawyer_ticks": 2,
	}))
	g2._move_to(g2.pad_sawyer_pos())
	g2._interact()
	check(bool(g2.workers["sawyer"]["hired"]) and g2.money == 465, "sawyer hired at derived price 35")
	check(g2.workers["sawyer"]["view"] != null and g2.workers["sawyer"]["pos"] == WorldView.SAWMILL_WORKER_POS, "sawyer stands at the sawmill")
	check(not g2.sawyer_pad_label.visible, "sawyer pad hides once hired")
	g2._move_to(Vector2(420.0, 930.0))
	g2._interact()
	check(g2.log_pile == 6 and g2.plank_rack == 0, "sawyer idle before first interval")
	g2._world_tick()
	check(g2.log_pile == 6 and g2.plank_rack == 0 and g2.sawyer_timer == 1, "sawyer waits for its interval")
	g2._world_tick()
	check(g2.log_pile == 5 and g2.plank_rack == 1 and g2.planks_sawn == 1, "sawyer converts a log into a plank")
	check(g2.sawyer_timer == 2, "sawyer timer resets after sawing")
	for _i in 2:
		g2._world_tick()
	check(g2.log_pile == 4 and g2.plank_rack == 2, "sawyer keeps converting on its interval")
	g2.plank_rack = g2.plank_capacity()
	g2.sawyer_timer = 0
	g2._world_tick()
	check(g2.plank_rack == g2.plank_capacity() and g2.log_pile == 4 and g2.sawyer_timer == 0, "sawyer waits when plank rack is full")
	g2.plank_rack = 0
	g2._world_tick()
	check(g2.log_pile == 3 and g2.plank_rack == 1, "sawyer resumes when rack space opens")
	g2.queue_free()
	await get_tree().process_frame

	# RUNNER carries finished furniture from workbenches to the counter.
	_practice_session(44443)
	var g3: Node = await _spawn(_tiny_level({
		"starting_money": 500, "starting_logs": 0, "goal_coins": 100000,
		"counter_capacity": 2, "furniture_carry": 1,
	}))
	g3.crafted = [0]
	g3.craft_timers[0] = 0
	g3.counter_stock = 0
	g3._move_to(g3.pad_runner_pos())
	g3._interact()
	check(bool(g3.workers["runner"]["hired"]) and g3.money == 460, "runner hired at derived price 40")
	check(g3.workers["runner"]["view"] != null, "runner view spawned")
	check(not g3.runner_pad_label.visible, "runner pad hides once hired")
	g3._move_to(Vector2(420.0, 930.0))
	g3._interact()
	for _i in 200:
		g3._update_workers(0.1)
		if g3.counter_stock > 0:
			break
	check(g3.counter_stock == 1 and g3.furniture_delivered == 1, "runner delivers finished furniture to the counter")
	check(g3.crafted.is_empty() and int(g3.workers["runner"]["carry"]) == 0, "runner empties bench and hands off furniture")
	# Runner picks up furniture while the counter is full, then waits with it.
	g3.crafted = [0]
	g3.craft_timers[0] = 0
	g3.counter_stock = g3.counter_capacity()
	for _i in 200:
		g3._update_workers(0.1)
		if int(g3.workers["runner"]["carry"]) > 0:
			break
	check(int(g3.workers["runner"]["carry"]) == 1, "runner picks up furniture even when counter is full")
	var delivered_before: int = g3.furniture_delivered
	for _i in 60:
		g3._update_workers(0.1)
	check(g3.furniture_delivered == delivered_before and g3.counter_stock == g3.counter_capacity(), "runner waits while counter is full")
	g3.counter_stock = 0
	for _i in 200:
		g3._update_workers(0.1)
		if g3.counter_stock > 0:
			break
	check(g3.counter_stock == 1 and g3.furniture_delivered == delivered_before + 1, "runner delivers once counter space opens")
	g3.queue_free()
	await get_tree().process_frame

	# CASHIER serves the queue automatically from counter stock.
	_practice_session(44444)
	var g4: Node = await _spawn(_tiny_level({
		"starting_money": 500, "starting_logs": 0, "goal_coins": 100000,
		"counter_capacity": 2, "queue_capacity": 2, "cashier_ticks": 5,
	}))
	g4.queue_flow.spawn_timer = 9999
	g4._move_to(g4.pad_cashier_pos())
	g4._interact()
	check(g4.cashier_hired and g4.money == 460, "cashier hired")
	check(bool(g4.world_view.cashier_hired), "cashier drawn behind the counter")
	check(not g4.cashier_pad_label.visible, "cashier pad hides once hired")
	g4._move_to(Vector2(420.0, 930.0))
	g4._interact()
	g4.counter_stock = 2
	g4._spawn_customer()
	g4._update_customers(10.0)
	g4._world_tick()
	check(g4.earned == 10 and g4.counter_stock == 1 and g4.queue.is_empty(), "cashier serves arrived customer from counter stock")
	check(g4.queue_flow.serve_cooldown == 5, "cashier serve interval starts")
	g4._spawn_customer()
	g4._update_customers(10.0)
	g4._world_tick()
	check(g4.earned == 10 and g4.counter_stock == 1 and g4.queue.size() == 1, "cashier waits for its cooldown")
	for _i in 4:
		g4._world_tick()
	check(g4.earned == 20 and g4.counter_stock == 0 and g4.queue.is_empty(), "cashier serves next customer after cashier_ticks")
	check(g4.player_pos.distance_to(WorldView.COUNTER_CENTER) > g4.COUNTER_RADIUS, "player stayed away from the counter")
	g4.queue_free()
	await get_tree().process_frame


func _test_stuck_overlay() -> void:
	print("== carpentry smoke: stuck overlay ==")
	_practice_session(55555)
	var g: Node = await _spawn(_tiny_level({
		"starting_money": 0, "starting_workbenches": 0, "starting_logs": 0,
		"timber_plots": 0, "goal_coins": 100,
	}))
	g._interact()
	check(g._is_stuck(), "no workbenches and no coins is stuck")
	check(g.hint_label.text.contains("restart") or g.hint_label.text.contains("TRY AGAIN"), "stuck hint explains how to restart")
	check(_has_overlay(g, "stuck_overlay.gd"), "stuck overlay shown")
	g.queue_free()
	await get_tree().process_frame


func _test_win_and_daily_save() -> void:
	print("== carpentry smoke: win and daily save ==")
	GameSession.game_id = "carpentry"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g: Node = await _spawn(_tiny_level({
		"goal_coins": 10, "starting_money": 30, "starting_logs": 2,
		"craft_ticks": 2, "regrow_ticks": 2, "carry_capacity": 2,
		"furniture_carry": 1, "counter_capacity": 2, "queue_capacity": 2,
	}))
	g.queue_flow.spawn_timer = 9999
	# Harvest two logs, saw them at the sawmill and pick the planks.
	g._move_to(g.world_view.plot_center(0))
	g._interact()
	g._move_to(g.world_view.plot_center(1))
	g._interact()
	check(g.carry_logs == 2 and g.logs_harvested == 2, "harvested two logs")
	g._move_to(WorldView.SAWMILL_CENTER)
	g._interact()
	check(g.log_pile == 4 and g.carry_logs == 0, "unloaded logs at the sawmill")
	g._world_tick()
	g._world_tick()
	check(g.plank_rack == 2 and g.planks_sawn == 2, "sawed two planks")
	g._interact()
	check(g.carry_planks == 2, "picked two planks")
	# Craft one piece of furniture on the starting workbench.
	g._move_to(g.world_view.workbench_center(0))
	g._interact()
	check(g.craft_timers[0] == 2 and g.carry_planks == 1, "loaded workbench")
	g._world_tick()
	g._world_tick()
	check(g.crafted == [0] and g.furniture_crafted == 1, "crafted furniture")
	g._interact()
	check(g.carry_furniture == 1, "picked furniture")
	g._move_to(WorldView.COUNTER_CENTER)
	g._interact()
	check(g.counter_stock == 1 and g.furniture_delivered == 1, "delivered furniture to counter")
	# Bring one customer with the real queue flow (first after 4 ticks).
	g.queue_flow.spawn_timer = 4
	g._move_to(Vector2(420.0, 930.0))
	g._interact()
	for _i in 40:
		g._world_tick()
		g._update_customers(10.0)
		if not g.queue.is_empty() and bool(g.queue[0]["arrived"]):
			break
	check(g.queue.size() == 1 and bool(g.queue[0]["arrived"]), "customer reached the counter")
	g._move_to(WorldView.COUNTER_CENTER)
	g._world_tick()
	check(g.finished, "win when served furniture revenue reaches the goal")
	check(g.earned == 10 and g.furniture_sold == 1, "one furniture sold on the winning tick")
	check(g.screen_fx_layer != null and g.screen_fx_layer.get_parent() == g, "screen-space confetti layer sits outside the playfield viewport")
	check(g.screen_fx_layer.get_child_count() > 0, "win confetti spawns on the fixed screen-space layer")
	check(not g._joystick_press(Vector2(540.0, 1300.0)), "joystick disabled after winning")
	var stock_before: int = g.counter_stock
	g._world_tick()
	check(g.counter_stock == stock_before and g.earned == 10, "world frozen after winning")
	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(g, "win_overlay.gd"), "win overlay shown")
	var saved := SaveManager.get_daily_result("carpentry", TEST_DATE)
	check(not saved.is_empty(), "carpentry daily result saved")
	check(int(saved.get("goal_coins", 0)) == 10, "goal saved")
	check(int(saved.get("workshop_level", -1)) == 0, "workshop_level stat saved")
	check(int(saved.get("workbenches", -1)) == 1, "workbenches stat saved")
	check(int(saved.get("logs_harvested", -1)) == 2, "logs_harvested stat saved")
	check(int(saved.get("planks_sawn", -1)) == 2, "planks_sawn stat saved")
	check(int(saved.get("furniture_crafted", -1)) == 1, "furniture_crafted stat saved")
	check(int(saved.get("furniture_delivered", -1)) == 1, "furniture_delivered stat saved")
	check(int(saved.get("furniture_sold", -1)) == 1, "furniture_sold stat saved")
	check(int(saved.get("workbenches_bought", -1)) == 0, "workbenches_bought stat saved")
	check(int(saved.get("time_ms", 0)) > 0, "time saved")
	check(SaveManager.current_streak("carpentry", TEST_DATE) == 1, "carpentry streak is 1")
	g.queue_free()
	await get_tree().process_frame


func _test_practice_and_menu() -> void:
	print("== carpentry smoke: practice + difficulty menu ==")
	GameSession.game_id = "carpentry"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 12345
	GameSession.difficulty = 1
	var g: Node = await _spawn()
	var dp1 := Gen.difficulty_params(1)
	check(g.difficulty == 1, "practice difficulty 1")
	check(int(g.level["max_workbenches"]) == int(dp1["max_workbenches"]), "practice d1 level from generator")
	check((g.level["workshop_upgrade_costs"] as Array).size() == 2, "practice d1 has two workshop upgrades")
	g.earned = int(g.level["goal_coins"])
	g._interact()
	check(g.finished, "practice finishes on the goal")
	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(g, "win_overlay.gd"), "practice win overlay shown")
	check(SaveManager.practice_best_time_ms("carpentry") > 0, "practice best recorded")
	g.queue_free()
	await get_tree().process_frame

	SaveManager.set_difficulty_override(0)
	GameSession.game_id = "carpentry"
	GameSession.mode = "daily"
	GameSession.date_string = "2001-01-02"
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g2: Node = await _spawn({}, true)
	var menu = _find_menu(g2)
	check(menu != null, "carpentry scene has hamburger menu")
	if menu != null:
		check(menu.game_id == "carpentry" and menu.mode == "daily", "menu wired for carpentry daily")
		menu.open_drawer()
		check(menu.is_open(), "menu drawer opens")
		check(menu._options_box.get_child_count() == 7, "menu lists Default + levels 1..6")
		menu.select_level(2)
		check(SaveManager.get_difficulty_override() == 2, "menu saves difficulty override")
		check(not menu.is_open(), "menu closes after selection")
		check(GameSession.difficulty == Registry.resolve_difficulty("carpentry", "daily", 2), "callback resolves carpentry difficulty")
		check(GameSession.difficulty == 2, "carpentry daily override level 2")
	var g3: Node = await _spawn()
	check(g3.difficulty == 2, "restarted game uses new difficulty")
	check(int(g3.level["max_workbenches"]) == int(Gen.difficulty_params(2)["max_workbenches"]), "restarted game has level 2 workshop")
	g2.queue_free()
	g3.queue_free()
	await get_tree().process_frame
