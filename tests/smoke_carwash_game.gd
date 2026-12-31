extends Node
## Headless end-to-end smoke test of Car Wash Tycoon (movement prototype).
## Run: godot --headless --path . tests/smoke_carwash_game.tscn

const Gen := preload("res://games/carwash/carwash_generator.gd")
const WorldView := preload("res://games/carwash/carwash_world_view.gd")
const Art := preload("res://games/carwash/carwash_art.gd")
const Registry := preload("res://core/game_registry.gd")
const TEST_SAVE := "user://test_tycoon_progress.json"
const TEST_DATE := "2001-01-01"
const CARWASH_SCENE := "res://games/carwash/carwash_game.tscn"
const ASSET_STEMS := [
	"carwash_car",
	"carwash_player", "carwash_player_back",
	"carwash_detailer", "carwash_detailer_back",
	"carwash_attendant", "carwash_attendant_back",
	"carwash_cashier", "carwash_cashier_back",
	"carwash_customer_a", "carwash_customer_a_back",
	"carwash_customer_b", "carwash_customer_b_back",
	"carwash_customer_c", "carwash_customer_c_back",
	"carwash_booth", "carwash_pad",
]

var _failures := 0


func _ready() -> void:
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	_test_art_kit()
	await _test_daily_and_joystick()
	await _test_camera_follow()
	await _test_car_arrival_and_wash_workflow()
	await _test_pads_and_equipment()
	await _test_helpers()
	await _test_win_and_daily_save()
	await _test_practice_and_menu()

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	Engine.time_scale = 1.0

	print("smoke_carwash_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func _tiny_level(over: Dictionary = {}) -> Dictionary:
	var lvl := {
		"version": 1, "game": "carwash", "seed": 1, "difficulty": 1, "tick_ms": 100,
		"starting_money": 30, "starting_bays": 1, "queue_capacity": 4,
		"car_value": 10, "cashier_bonus": 5, "detailer_ticks": 2,
		"first_arrival_ticks": 1, "equipment_upgrade_ticks": 1,
		"equipment_upgrade_queue": 1, "bay_cost_growth": 1.25,
		"stage_ticks": 2, "arrival_ticks": 2, "bay_base_cost": 25,
		"max_bays": 2, "bay_costs": [25, 32],
		"detailer_cost": 30, "attendant_cost": 35, "cashier_cost": 40,
		"equipment_upgrade_costs": [20, 30],
		"goal_coins": 10000, "par_ticks": 300, "solution": [],
	}
	for k in over:
		lvl[k] = over[k]
	return lvl


func _spawn(override_level: Dictionary = {}, skip_reload: bool = false) -> Node:
	var scene: PackedScene = load(CARWASH_SCENE)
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
	return _subtree_has_label(game.ui_layer, needle) or _subtree_has_label(game.world_ui, needle)


func _subtree_has_label(root: Node, needle: String) -> bool:
	if root == null:
		return false
	for c in root.get_children():
		if c is Label and (c as Label).text.contains(needle):
			return true
		if _subtree_has_label(c, needle):
			return true
	return false


func _practice_session(seed_value: int) -> void:
	GameSession.game_id = "carwash"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = seed_value
	GameSession.difficulty = 1


func _test_art_kit() -> void:
	print("== carwash smoke: sprite kit and vector fallback ==")
	Art.use_art = true
	Art.clear_cache()
	for stem in ASSET_STEMS:
		check(ResourceLoader.exists("res://games/carwash/assets/%s.png" % stem), "sprite asset exists: %s" % stem)
		check(Art.texture(stem) != null, "sprite texture loads: %s" % stem)
	check(Art.texture("__missing_carwash_sprite__") == null, "missing sprite returns null for vector fallback")
	check(Art.TARGET_HEIGHT.has("carwash_player") and Art.TARGET_HEIGHT.has("carwash_booth") and Art.TARGET_HEIGHT.has("carwash_pad"), "sprite display targets are documented")
	Art.use_art = false
	for stem in ASSET_STEMS:
		check(Art.texture(stem) == null, "use_art=false forces vector fallback: %s" % stem)
	Art.use_art = true
	Art.clear_cache()


func _test_daily_and_joystick() -> void:
	print("== carwash smoke: daily load and joystick ==")
	GameSession.game_id = "carwash"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g: Node = await _spawn()
	check(g.difficulty == 4, "daily uses daily difficulty 4")
	check(g.mode == "daily", "daily mode")
	check(g.money == 30 and g.bays == 1 and g.equipment_level == 0, "initial resources")
	check(g.bay_stage == [-1] and g.bay_progress == [0], "one empty wash bay")
	check(g.queue.is_empty() and g.leavers.is_empty(), "no cars at start")
	check(g.player_pos == Vector2(520.0, 900.0), "player starts in the lot")
	check(g.world_camera != null and g.world_camera.zoom.x > 1.0, "playfield camera is zoomed in to reveal the lot while walking")
	check(g.world_viewport != null and g.world_viewport.size == Vector2i(952, 1142), "playfield renders through a viewport camera")
	check(g.hud_view != null and g.hud_view.get_parent() == g.ui_layer, "HUD pills live on the fixed UI layer")
	check(g.queue_label.get_parent() == g.world_ui, "world queue label moves with the camera")
	check(g.bay_pad_label.get_parent() == g.world_ui, "world pad labels move with the camera")
	check(g.screen_fx_layer != null and g.screen_fx_layer.get_parent() == g, "screen-space FX layer exists on the root")
	check(g.world_view.max_bays == g.max_bays_cap(), "reserved bay slots track the level bay cap")
	check(g.world_view.reserved_slots() == [1, 2], "two reserved bay footprints at start on daily level")
	check(g.world_view.unbuilt_slot_count() == 2, "reserved bay count helper")
	check(g.player_view.facing == "front", "player starts facing the camera")
	Art.use_art = false
	check(Art.texture("carwash_player") == null, "art loader honours use_art=false fallback")
	Art.use_art = true
	Art.clear_cache()
	check(g.world_view.bay_center(0) == Vector2(540.0, 760.0), "bay center helper")
	check(g.world_view.station_point(0, 0) == Vector2(250.0, 760.0), "stage 0 station helper")
	check(g.world_view.station_point(0, 3) == Vector2(850.0, 760.0), "polish station helper")
	check(g.world_view.queue_slot(0) == Vector2(300.0, 555.0), "queue slot helper")
	check(g.max_bays_cap() == int(g.level["max_bays"]), "bay cap from level")
	check(g.stage_ticks_effective() == int(g.level["stage_ticks"]), "base stage ticks")
	check(g.queue_capacity() == 4, "base queue capacity")
	check(g.next_bay_cost() == int((g.level["bay_costs"] as Array)[1]), "next bay cost from table")
	check(g.next_equip_cost() == int((g.level["equipment_upgrade_costs"] as Array)[0]), "next equipment cost from table")
	check(g.bay_pad_label.visible and g.bay_pad_label.text == "BAY\n%d" % g.next_bay_cost(), "bay pad label")
	check(g.equip_pad_label.visible and g.equip_pad_label.text == "EQUIP\n%d" % g.next_equip_cost(), "equip pad label")
	check(g.detailer_pad_label.visible and g.detailer_pad_label.text == "DETAILER\n%d" % g.detailer_cost(), "detailer pad label")
	check(g.attendant_pad_label.visible and g.attendant_pad_label.text == "ATTENDANT\n%d" % g.attendant_cost(), "attendant pad label")
	check(g.cashier_pad_label.visible and g.cashier_pad_label.text == "CASHIER\n%d" % g.cashier_cost(), "cashier pad label")
	check(g.world_view.pads.size() == 5, "five purchase pads drawn in the world")
	check(g.coins_label.text == "30" and g.cars_label.text == "CARS 0", "HUD labels")
	check(g.facility_label.text == "BAYS 1  EQ 0", "facility HUD label")
	check(g.queue_label.text == "QUEUE 0/4", "queue label")
	check(g.progress_label.text == "Earned 0 / %d" % int(g.level["goal_coins"]), "progress label")
	check(not g.detailer_hired and not g.attendant_hired and not g.cashier_hired, "no helpers hired")
	check(g.hint_label.text.contains("empty bay") or g.hint_label.text.contains("glowing"), "initial hint explains the bay/work loop")

	# Joystick: HUD strip rejected, drag clamps to radius, movement at 430 px/s.
	check(not g._joystick_press(Vector2(540.0, 100.0)), "joystick press in the top HUD ignored")
	check(g._joystick_press(Vector2(540.0, 1300.0)), "joystick press accepted in play area")
	g._joystick_drag(Vector2(540.0 + 400.0, 1300.0))
	check(g.joystick_knob == Vector2(110.0, 0.0), "knob offset clamped to radius")
	var x0: float = g.player_pos.x
	g._move_player(0.5)
	check(absf(g.player_pos.x - (x0 + 215.0)) < 0.01 and absf(g.player_pos.y - 900.0) < 0.01, "walks right at 430 px/s")
	check(g.moving, "moving flag set")
	g._joystick_drag(Vector2(540.0 + 10.0, 1300.0))
	var pos_before: Vector2 = g.player_pos
	g._move_player(0.5)
	check(g.player_pos == pos_before and not g.moving, "deadzone stops movement")
	g._joystick_drag(Vector2(540.0 - 400.0, 1300.0 - 400.0))
	check(g.joystick_knob.length() <= 110.01 and g.joystick_knob.length() > 109.9, "diagonal knob clamped to radius")
	g._move_player(3.0)
	check(g.player_pos == g.PLAY_MIN, "player clamped to playfield bounds")
	# Facing: moving down shows the front, moving up shows the back,
	# horizontal movement keeps the current facing.
	g._joystick_drag(Vector2(540.0, 1300.0 + 110.0))
	g._move_player(0.1)
	check(g.player_view.facing == "front", "walking down faces the camera")
	g._joystick_drag(Vector2(540.0, 1300.0 - 110.0))
	g._move_player(0.1)
	check(g.player_view.facing == "back", "walking up shows the back")
	g._joystick_drag(Vector2(540.0 + 110.0, 1300.0))
	g._move_player(0.1)
	check(g.player_view.facing == "back", "walking sideways keeps the back facing")
	g._joystick_drag(Vector2(540.0, 1300.0 + 110.0))
	g._move_player(0.1)
	g._joystick_drag(Vector2(540.0 - 110.0, 1300.0))
	g._move_player(0.1)
	check(g.player_view.facing == "front", "walking sideways keeps the front facing")
	g._joystick_release()
	check(not g.joystick_active and g.joystick_knob == Vector2.ZERO and not g.moving, "release resets joystick")
	g.queue_free()
	await get_tree().process_frame


func _test_camera_follow() -> void:
	print("== carwash smoke: camera follows player at playfield edges ==")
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
	_check_worker_in_view(g, center_tl, bounds, zoom, "top-left")
	g._move_to(Vector2(968.0, 1510.0))
	g._process(0.016)
	await get_tree().process_frame
	var center_br: Vector2 = g.world_camera.get_screen_center_position()
	check(center_br.x > center_tl.x and center_br.y > center_tl.y, "camera pans across the car wash lot")
	_check_worker_in_view(g, center_br, bounds, zoom, "bottom-right")
	check(g.viewport_rect != null and g.viewport_rect.position == WorldView.PLAY_RECT.position, "viewport display stays pinned to the playfield rect")

	# Walk to both corners with real smoothed camera following and the walk
	# animation running, checking the animated worker bounds every frame.
	g.world_camera.position_smoothing_enabled = true
	g._move_to(Vector2(520.0, 900.0))
	g.world_camera.position = g.player_pos
	g.world_camera.reset_smoothing()
	await get_tree().process_frame
	var previous_time_scale := Engine.time_scale
	Engine.time_scale = 4.0
	g._joystick_press(Vector2(540.0, 1300.0))
	g._joystick_drag(Vector2(540.0 - 110.0, 1300.0 - 110.0))
	var tl_walk := await _walk_until(g, g.PLAY_MIN, 4000)
	check(tl_walk["reached"], "smoothed walk reaches the top-left playfield edge")
	check(tl_walk["visible"], "worker animated bounds stay visible while walking up-left with camera smoothing (%s)" % str(tl_walk["worst"]))
	g._joystick_drag(Vector2(540.0 + 110.0, 1300.0 + 110.0))
	var br_walk := await _walk_until(g, g.PLAY_MAX, 4000)
	check(br_walk["reached"], "smoothed walk reaches the bottom-right playfield edge")
	check(br_walk["visible"], "worker animated bounds stay visible while walking down-right with camera smoothing (%s)" % str(br_walk["worst"]))
	g._joystick_release()
	Engine.time_scale = previous_time_scale
	g.queue_free()
	await get_tree().process_frame


func _walk_until(g: Node, target: Vector2, timeout_ms: int) -> Dictionary:
	var deadline := Time.get_ticks_msec() + timeout_ms
	var visible := true
	var worst := ""
	var reached := false
	while Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
		var center: Vector2 = g.world_camera.get_screen_center_position()
		var bounds := Vector2(g.world_viewport.size)
		var zoom: float = g.world_camera.zoom.x
		var rect := _animated_worker_screen_bounds(g, center, bounds, zoom)
		if rect.position.x < -0.01 or rect.position.y < -0.01 \
				or rect.end.x > bounds.x + 0.01 or rect.end.y > bounds.y + 0.01:
			visible = false
			worst = "rect=(%.1f,%.1f,%.1f,%.1f) bounds=(%.0f,%.0f)" % [rect.position.x, rect.position.y, rect.end.x, rect.end.y, bounds.x, bounds.y]
			break
		if g.player_pos == target:
			reached = true
			break
	return {"reached": reached, "visible": visible, "worst": worst}


func _animated_worker_screen_bounds(g: Node, center: Vector2, bounds: Vector2, zoom: float) -> Rect2:
	# Conservative bounds of the worker drawing, built from the currently
	# selected sprite texture (or the vector fallback) and transformed by the
	# live walk animation (bob, sway, rotation and squash).
	var view = g.player_view
	var s: float = view.size
	var local_corners: Array = []
	var art: Texture2D = null
	if view.facing == "back":
		art = Art.texture("carwash_player_back")
	if art == null:
		art = Art.texture("carwash_player")
	if art != null:
		var art_h := s * 1.14
		var art_w := art_h * float(art.get_width()) / float(art.get_height())
		var anchor_y := s * 0.46
		local_corners = [
			Vector2(-art_w * 0.5, anchor_y - art_h), Vector2(art_w * 0.5, anchor_y - art_h),
			Vector2(art_w * 0.5, anchor_y), Vector2(-art_w * 0.5, anchor_y),
		]
	else:
		local_corners = [
			Vector2(-s * 0.30, -s * 0.56), Vector2(s * 0.30, -s * 0.56),
			Vector2(s * 0.30, s * 0.56), Vector2(-s * 0.30, s * 0.56),
		]
	var xf: Transform2D = view.transform
	var min_p := Vector2(INF, INF)
	var max_p := Vector2(-INF, -INF)
	for corner in local_corners:
		var world: Vector2 = g.player_root.position + xf * (corner as Vector2)
		var screen: Vector2 = (world - center) * zoom + bounds * 0.5
		min_p.x = minf(min_p.x, screen.x)
		min_p.y = minf(min_p.y, screen.y)
		max_p.x = maxf(max_p.x, screen.x)
		max_p.y = maxf(max_p.y, screen.y)
	return Rect2(min_p, max_p - min_p)


func _check_worker_in_view(g: Node, center: Vector2, bounds: Vector2, zoom: float, edge: String) -> void:
	var sprite_h := 114.0 * 1.14
	var sprite_w := sprite_h * (259.0 / 454.0)
	var feet_world: Vector2 = g.player_pos + Vector2(0.0, 114.0 * 0.46)
	var feet_screen: Vector2 = (feet_world - center) * zoom + bounds * 0.5
	var left := feet_screen.x - sprite_w * 0.5 * zoom
	var right := feet_screen.x + sprite_w * 0.5 * zoom
	var top := feet_screen.y - sprite_h * zoom
	var bottom := feet_screen.y
	check(left >= -0.01 and right <= bounds.x + 0.01 and top >= -0.01 and bottom <= bounds.y + 0.01,
		"worker fully visible at %s edge (l=%.1f r=%.1f t=%.1f b=%.1f)" % [edge, left, right, top, bottom])


func _test_car_arrival_and_wash_workflow() -> void:
	print("== carwash smoke: car arrival, multi-stage wash workflow ==")
	_practice_session(22222)
	var g: Node = await _spawn(_tiny_level({"stage_ticks": 2, "arrival_ticks": 2, "first_arrival_ticks": 1}))
	# First tick spawns a car at the right edge of the queue road.
	g._move_to(Vector2(520.0, 960.0))
	g._world_tick()
	check(g.queue.size() == 1, "first car spawned into the queue")
	check(not bool((g.queue[0] as Dictionary)["arrived"]), "car starts at the right entrance")
	g._update_cars(10.0)
	check(bool((g.queue[0] as Dictionary)["arrived"]), "car reached its queue slot")
	check((g.queue[0] as Dictionary)["pos"] == g.world_view.queue_slot(0), "front car at queue slot 0")
	check(g.queue_label.text == "QUEUE 1/4", "queue label updates on arrival")

	# Standing at a non-entry station neither loads nor works the car.
	g._move_to(g.world_view.station_point(0, 1))
	g._world_tick()
	check(int(g.bay_stage[0]) == -1 and g.queue.size() >= 1, "wrong stage station does not load a bay")

	# Standing at the bay entry loads the queued car (and does not work it same tick).
	g._move_to(g.world_view.station_point(0, 0))
	g._world_tick()
	check(int(g.bay_stage[0]) == 0 and int(g.bay_progress[0]) == 0, "car loaded into bay 0 at stage 0")
	check(g.queue.size() == 0 or not bool((g.queue[0] as Dictionary)["arrived"]), "queued car left the queue")
	check(g.cars_loaded == 1 and g.bay_views[0] != null and g.bay_customers[0] != null, "car and customer views attached")
	check(g.bay_customers[0].facing == "front", "customer waits facing the camera")
	g.bay_customers[0].set_facing("back")
	check(g.bay_customers[0].facing == "back", "customer facing API wired")
	g.bay_customers[0].set_facing("front")
	check(g.hint_label.text.contains("PRE-RINSE"), "hint names the current stage")

	# Working the wrong station does nothing; working the matching station fills progress.
	g._move_to(g.world_view.station_point(0, 1))
	g._world_tick()
	check(int(g.bay_progress[0]) == 0 and int(g.bay_stage[0]) == 0, "only the matching stage station makes progress")
	g._move_to(g.world_view.station_point(0, 0))
	g._world_tick()
	check(int(g.bay_progress[0]) == 1 and int(g.bay_stage[0]) == 0, "first work tick fills pre-rinse progress")
	g._world_tick()
	check(int(g.bay_stage[0]) == 1 and int(g.bay_progress[0]) == 0, "second work tick advances to soap")
	check(g.stage_works == 2, "stage_works counts ticks")

	# Car needs each stage in order and pays only after polish.
	g._move_to(g.world_view.station_point(0, 1))
	g._world_tick()
	g._world_tick()
	check(int(g.bay_stage[0]) == 2, "soap done, rinse next")
	g._move_to(g.world_view.station_point(0, 2))
	g._world_tick()
	g._world_tick()
	check(int(g.bay_stage[0]) == 3, "rinse done, polish next")
	check(g.earned == 0 and g.cars_washed == 0, "no payment before the final stage")
	g._move_to(g.world_view.station_point(0, 3))
	g._world_tick()
	check(int(g.bay_progress[0]) == 1 and g.earned == 0, "polish partially filled")
	g._world_tick()
	check(g.earned == 10 and g.money == 40 and g.cars_washed == 1, "final stage pays car_value")
	check(int(g.bay_stage[0]) == -1 and g.bay_views[0] == null, "completed car leaves the bay")
	check(g.leavers.size() == 1 and g.stage_works == 8, "leaver spawned and works counted")
	check(g.progress_label.text == "Earned 10 / 10000", "progress label updates on payment")

	# The finished car drives out; the queue can fill to capacity while away.
	g._move_to(Vector2(520.0, 960.0))
	g._update_cars(10.0)
	check(g.leavers.is_empty(), "finished car drove off and was freed")
	var guard := 0
	while guard < 80 and g.queue.size() < g.queue_capacity():
		g._world_tick()
		g._update_cars(10.0)
		guard += 1
	check(g.queue.size() == 4, "queue fills to queue_capacity while player is away")
	check(g.queue_label.text == "QUEUE 4/4", "queue label shows full queue")
	var earned_before: int = g.earned
	for _i in 20:
		g._world_tick()
		g._update_cars(10.0)
	check(g.queue.size() == 4 and g.earned == earned_before, "queue stays capped and no car washes itself")
	g.queue_free()
	await get_tree().process_frame


func _test_pads_and_equipment() -> void:
	print("== carwash smoke: bay/equipment pads ==")
	_practice_session(33333)
	var g: Node = await _spawn(_tiny_level({
		"starting_money": 500, "max_bays": 3, "bay_costs": [25, 32, 40],
		"equipment_upgrade_costs": [20, 30],
	}))
	check(g.money == 500 and g.bays == 1, "starts with 500 coins and one bay")
	check(g.world_view.reserved_slots() == [1, 2], "two reserved bay footprints before buying")
	check(g.bay_pad_label.text == "BAY\n32", "bay pad shows second bay price")
	check(g.equip_pad_label.text == "EQUIP\n20", "equip pad shows first equipment price")

	# Buy the second bay; edge-triggered so lingering does not re-buy.
	g._move_to(g.pad_bay_pos())
	g._interact()
	check(g.bays == 2 and g.money == 468 and g.bays_bought == 1, "second bay bought at the pad")
	check(g.bay_stage.size() == 2 and int(g.bay_stage[1]) == -1, "new bay started empty")
	check(g.world_view.reserved_slots() == [2] and g.world_view.unbuilt_slot_count() == 1, "second bay slot disappears when built")
	check(g.bay_pad_label.text == "BAY\n40", "bay pad shows the next bay price")
	g._interact()
	check(g.bays == 2 and g.money == 468, "no repeat bay purchase while lingering")
	g._move_to(Vector2(520.0, 960.0))
	g._interact()
	g._move_to(g.pad_bay_pos())
	g._interact()
	check(g.bays == 3 and g.money == 428 and g.bays_bought == 2, "third bay bought")
	check(g.world_view.reserved_slots().is_empty() and g.world_view.unbuilt_slot_count() == 0, "all reserved bay footprints built")
	check(not g.bay_pad_label.visible, "bay pad hides at the bay cap")
	var money_at_cap: int = g.money
	g._move_to(Vector2(520.0, 960.0))
	g._interact()
	g._move_to(g.pad_bay_pos())
	g._interact()
	check(g.money == money_at_cap and not _has_ui_label(g, "MAX BAYS"), "hidden bay pad stays silent at cap")
	check(g.world_view.pads.size() == 4, "four purchase pads remain after bay cap")

	# Equipment upgrades: faster stages and bigger queue.
	check(g.stage_ticks_effective() == 2 and g.queue_capacity() == 4, "base equipment values")
	g._move_to(g.pad_equip_pos())
	g._interact()
	check(g.equipment_level == 1 and g.money == 428 - 20, "first equipment upgrade bought")
	check(g.stage_ticks_effective() == 1 and g.queue_capacity() == 5, "equipment level 1 speeds stages and grows queue")
	check(g.equip_pad_label.text == "EQUIP\n30", "equip pad shows second price")
	g._interact()
	check(g.equipment_level == 1 and g.money == 408, "no repeat equip purchase while lingering")
	g._move_to(Vector2(520.0, 960.0))
	g._interact()
	g._move_to(g.pad_equip_pos())
	g._interact()
	check(g.equipment_level == 2 and g.money == 378 and g.queue_capacity() == 6, "second equipment upgrade bought")
	check(g.stage_ticks_effective() == 1, "stage ticks stay at floor 1")
	check(not g.equip_pad_label.visible, "equip pad hides when maxed")
	check(g.facility_label.text == "BAYS 3  EQ 2", "facility HUD updated")
	check(g.world_view.pads.size() == 3, "three pads remain after equipment maxed")

	# Upgraded equipment washes a car with one work tick per stage.
	g._move_to(Vector2(520.0, 960.0))
	# Spawn and load a car into bay 0.
	g._world_tick()
	g._update_cars(10.0)
	g._move_to(g.world_view.station_point(0, 0))
	g._world_tick()
	check(int(g.bay_stage[0]) == 0, "car loaded for upgraded wash")
	for s in 4:
		g._move_to(g.world_view.station_point(0, s))
		g._world_tick()
	check(g.cars_washed == 1 and g.earned == 10, "one work tick per stage with max equipment")
	g.queue_free()
	await get_tree().process_frame


func _test_helpers() -> void:
	print("== carwash smoke: detailer, attendant, cashier ==")
	_practice_session(44444)
	var g: Node = await _spawn(_tiny_level({
		"starting_money": 800, "stage_ticks": 1, "arrival_ticks": 1,
		"first_arrival_ticks": 1, "max_bays": 2, "bay_costs": [25, 32],
		"goal_coins": 100000,
	}))
	check(g.detailer_cost() == 30 and g.attendant_cost() == 35 and g.cashier_cost() == 40, "helper prices")

	# Cashier: costs coins, hides pad, draws booth lamp, adds payment bonus.
	g._move_to(g.pad_cashier_pos())
	g._interact()
	check(g.cashier_hired and g.money == 760, "cashier hired")
	check(bool(g.world_view.cashier_hired), "cashier drawn at the booth")
	check(not g.cashier_pad_label.visible, "cashier pad disappears once hired")

	# Detailer: spawns view, hides pad.
	g._move_to(Vector2(520.0, 960.0))
	g._interact()
	g._move_to(g.pad_detailer_pos())
	g._interact()
	check(g.detailer_hired and bool(g.workers["detailer"]["hired"]) and g.money == 730, "detailer hired")
	check(g.workers["detailer"]["view"] != null, "detailer view spawned")
	check(not g.detailer_pad_label.visible, "detailer pad disappears once hired")
	# Helpers face their walk direction and reset the walk pose on arrival.
	var dw: Dictionary = g.workers["detailer"]
	var dview = dw["view"]
	dw["pos"] = Vector2(520.0, 960.0)
	dw["target"] = Vector2(520.0, 1260.0)
	dw["has_target"] = true
	g._move_worker(dw, 0.1, 390.0)
	check(dview.facing == "front", "helper walking down faces the camera")
	check(absf(dview.scale.x - 1.0) > 0.001 or absf(dview.rotation) > 0.001, "helper has procedural walk animation")
	dw["target"] = dw["pos"] + Vector2(0.0, -60.0)
	g._move_worker(dw, 0.05, 390.0)
	check(dview.facing == "back", "helper walking up shows the back")
	check(absf(dview.rotation) > 0.001, "helper still animates while walking up")
	g._move_worker(dw, 0.2, 390.0)
	check(absf(dview.rotation) < 0.001 and dview.scale.is_equal_approx(Vector2.ONE), "helper walk pose resets on arrival")

	# Attendant: spawns view, hides pad.
	g._move_to(Vector2(520.0, 960.0))
	g._interact()
	g._move_to(g.pad_attendant_pos())
	g._interact()
	check(g.attendant_hired and bool(g.workers["attendant"]["hired"]) and g.money == 695, "attendant hired")
	check(g.workers["attendant"]["view"] != null, "attendant view spawned")
	check(not g.attendant_pad_label.visible, "attendant pad disappears once hired")

	# Buy second bay so detailer and player can work in parallel; leave the
	# player away from every station and let the helpers run.
	g._move_to(Vector2(520.0, 960.0))
	g._interact()
	g._move_to(g.pad_bay_pos())
	g._interact()
	check(g.bays == 2 and g.money == 695 - 32, "second bay bought for helper test")
	g._move_to(Vector2(520.0, 960.0))
	g._interact()
	for _i in 160:
		g._world_tick()
		g._update_cars(10.0)
		if g.cars_washed >= 2:
			break
	check(g.cars_loaded >= 2, "attendant auto-loaded queued cars into bays")
	check(g.cars_washed >= 1, "detailer washed cars while player was away")
	check(g.stage_works >= 4, "detailer accumulated stage work")
	check(g.earned == g.cars_washed * (int(g.level["car_value"]) + int(g.level["cashier_bonus"])), "cashier bonus applied to every car")
	check(g.cars_label.text == "CARS %d" % g.cars_washed, "cars HUD updates")
	check(g.queue_capacity() == 4, "queue capacity unchanged in helper test")
	g.queue_free()
	await get_tree().process_frame


func _test_win_and_daily_save() -> void:
	print("== carwash smoke: win and daily save ==")
	GameSession.game_id = "carwash"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g: Node = await _spawn(_tiny_level({
		"stage_ticks": 1, "arrival_ticks": 1, "first_arrival_ticks": 1,
		"goal_coins": 10, "car_value": 10,
	}))
	g._move_to(Vector2(520.0, 960.0))
	g._world_tick()
	g._update_cars(10.0)
	check(g.queue.size() == 1 and bool((g.queue[0] as Dictionary)["arrived"]), "car ready in queue")
	g._move_to(g.world_view.station_point(0, 0))
	g._world_tick()
	check(int(g.bay_stage[0]) == 0 and int(g.bay_progress[0]) == 0, "car loaded on winning setup tick")
	for s in 4:
		g._move_to(g.world_view.station_point(0, s))
		g._world_tick()
		if g.finished:
			break
	check(g.finished, "win when the first completed car reaches the goal")
	check(g.cars_washed == 1 and g.earned == 10, "one car washed and paid")
	check(g.screen_fx_layer.get_child_count() > 0, "win confetti spawns on the fixed screen-space FX layer")
	check(not g._joystick_press(Vector2(540.0, 1300.0)), "joystick disabled after winning")
	var q_before: int = g.queue.size()
	g._world_tick()
	check(g.queue.size() == q_before, "world frozen after winning")
	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(g, "win_overlay.gd"), "win overlay shown")
	var saved := SaveManager.get_daily_result("carwash", TEST_DATE)
	check(not saved.is_empty(), "carwash daily result saved")
	check(int(saved.get("goal_coins", 0)) == 10, "goal saved")
	check(int(saved.get("cars_washed", -1)) == 1, "cars_washed stat saved")
	check(int(saved.get("bays", -1)) == 1, "bays stat saved")
	check(int(saved.get("equipment_level", -1)) == 0, "equipment_level stat saved")
	check(int(saved.get("stage_works", -1)) == 4, "stage_works stat saved")
	check(int(saved.get("time_ms", 0)) > 0, "time saved")
	check(SaveManager.current_streak("carwash", TEST_DATE) == 1, "carwash streak is 1")
	g.queue_free()
	await get_tree().process_frame


func _test_practice_and_menu() -> void:
	print("== carwash smoke: practice + difficulty menu ==")
	GameSession.game_id = "carwash"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 12345
	GameSession.difficulty = 1
	var g: Node = await _spawn()
	var dp1 := Gen.difficulty_params(1)
	check(g.difficulty == 1, "practice difficulty 1")
	check(int(g.level["max_bays"]) == int(dp1["max_bays"]), "practice d1 level from generator")
	check((g.level["equipment_upgrade_costs"] as Array).size() == 2, "practice d1 has two equipment upgrades")
	g.earned = int(g.level["goal_coins"])
	g._interact()
	check(g.finished, "practice finishes on the goal")
	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(g, "win_overlay.gd"), "practice win overlay shown")
	check(SaveManager.practice_best_time_ms("carwash") > 0, "practice best recorded")
	g.queue_free()
	await get_tree().process_frame

	SaveManager.set_difficulty_override(0)
	GameSession.game_id = "carwash"
	GameSession.mode = "daily"
	GameSession.date_string = "2001-01-02"
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g2: Node = await _spawn({}, true)
	var menu = _find_menu(g2)
	check(menu != null, "carwash scene has hamburger menu")
	if menu != null:
		check(menu.game_id == "carwash" and menu.mode == "daily", "menu wired for carwash daily")
		menu.open_drawer()
		check(menu.is_open(), "menu drawer opens")
		check(menu._options_box.get_child_count() == 7, "menu lists Default + levels 1..6")
		menu.select_level(2)
		check(SaveManager.get_difficulty_override() == 2, "menu saves difficulty override")
		check(not menu.is_open(), "menu closes after selection")
		check(GameSession.difficulty == Registry.resolve_difficulty("carwash", "daily", 2), "callback resolves carwash difficulty")
		check(GameSession.difficulty == 2, "carwash daily override level 2")
	var g3: Node = await _spawn()
	check(g3.difficulty == 2, "restarted game uses new difficulty")
	check(int(g3.level["max_bays"]) == int(Gen.difficulty_params(2)["max_bays"]), "restarted game has level 2 car wash")
	g2.queue_free()
	g3.queue_free()
	await get_tree().process_frame
