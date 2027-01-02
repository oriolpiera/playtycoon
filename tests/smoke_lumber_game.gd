extends Node
## Headless end-to-end smoke test of Lumber Tycoon.
## Run: godot --headless --path . tests/smoke_lumber_game.tscn

const Gen := preload("res://games/lumber/lumber_generator.gd")
const WorldView := preload("res://games/lumber/lumber_world_view.gd")
const GuideView := preload("res://games/lumber/lumber_guide_view.gd")
const Registry := preload("res://core/game_registry.gd")
const TEST_SAVE := "user://test_lumber_progress.json"
const TEST_DATE := "2001-01-01"
const LUMBER_SCENE := "res://games/lumber/lumber_game.tscn"

var _failures := 0


func _ready() -> void:
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	await _test_daily_load_and_guide()
	await _test_joystick_and_camera()
	await _test_full_guided_chain()
	await _test_guide_waits_for_affordable_saw()
	await _test_pads_and_capacities()
	await _test_helpers()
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
		"starting_pond_logs": 2, "plank_value": 10, "pond_capacity": 4,
		"river_ticks": 2, "log_capacity": 4, "plank_capacity": 3,
		"dock_capacity": 2, "queue_capacity": 2, "carry_capacity": 2,
		"plank_carry": 1, "saw_ticks": 2, "max_saws": 2, "saw_base_cost": 25,
		"saw_cost_growth": 1.25, "saw_costs": [25, 32, 40, 49],
		"gatherer_cost": 30, "gatherer_ticks": 1, "sawyer_ticks": 1,
		"forklift_ticks": 1, "dispatcher_cost": 40, "dispatcher_ticks": 2,
		"yard_upgrade_costs": [20, 30], "yard_upgrade_saws": 1,
		"yard_upgrade_planks": 1, "yard_upgrade_dock": 1,
		"yard_upgrade_carry": 1,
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
	check(g.pond == int(g.level["starting_pond_logs"]), "pond starts stocked")
	check(g.log_pile == int(g.level["starting_logs"]), "intake starts stocked")
	check(g.plank_stack == 0 and g.dock_stock == 0, "empty stack and dock")
	check(g.carry_logs == 0 and g.carry_planks == 0, "empty carry")
	check(g.yard_level == 0, "base yard level")
	check(g.player_pos == Vector2(540.0, 1060.0), "player starts between the stations")
	check(g.world_camera != null and g.world_camera.zoom.x > 1.0, "playfield camera is zoomed")
	check(g.world_viewport != null and g.world_viewport.size == Vector2i(952, 1180), "playfield renders through a viewport")
	check(g.world_camera.position_smoothing_enabled, "camera follow is smoothed")
	check(g.world_view.max_yard_levels == g.yard_upgrade_count(), "future yard bays tracked")
	check(g.world_view.reserved_yard_bay_count() == 2, "both yard bays reserved at start")
	check(g.world_view.unlocked_yard_bays() == 2, "yard bay slots unlocked")
	check(g.hud_view != null and g.hud_view.get_parent() == g.ui_layer, "HUD pills live on the fixed UI layer")
	check(g.coins_label.get_parent() == g.ui_layer and g.carry_hud_label.get_parent() == g.ui_layer, "HUD labels stay fixed")
	check(g.sawmill_label.get_parent() == g.world_ui and g.saw_pad_label.get_parent() == g.world_ui, "world labels move with the camera")
	check(g.world_ui.get_parent() == g.world_viewport, "world labels render inside the playfield viewport")
	check(g.guide_marker.get_parent() == g.world_viewport, "guide marker renders in the world viewport")
	check(g.guide_view != null and g.guide_view.get_parent() == g.guide_root, "guide card is in the fixed UI layer")
	check(g.guide_step_label.text == "STEP 1/7", "guide starts at step 1 of 7")
	check(g.guide_title_label.text.contains("POND"), "first objective is the river pond")
	check(g.guide_active and g.guide_marker.active, "guide marker active at start")
	check(g.guide_target == WorldView.POND_CENTER, "first guide target is the pond")
	check(g.guide_index == 0, "guide index starts at 0")
	check(g.guide_marker.target == WorldView.POND_CENTER, "marker points at the pond")
	check(g.coins_label.text == "30", "coins HUD label")
	check(g.carry_hud_label.text == "L0 P0", "carry HUD label")
	check(g.yard_label.text == "LV 0/2", "yard HUD label")
	check(g.pond_label.text == "POND 6/10", "pond label")
	check(g.sawmill_label.text == "INTAKE 6/10  SAWS 1", "sawmill label")
	check(g.stack_label.text == "STACK 0/6", "stack label")
	check(g.dock_label.text.contains("DOCK 0/4"), "dock label")
	check(g.world_view.pads.size() == 6, "six purchase pads visible at start")
	check(g.saw_pad_label.visible and g.saw_pad_label.text == "SAW\n%d" % g.next_saw_cost(), "saw pad label")
	check(g.yard_pad_label.visible and g.yard_pad_label.text == "YARD\n%d" % g.next_yard_cost(), "yard pad label")
	check(g.gatherer_pad_label.visible and g.gatherer_pad_label.text == "GATHERER\n%d" % g.gatherer_cost(), "gatherer pad label")
	check(g.sawyer_pad_label.visible and g.sawyer_pad_label.text == "SAWYER\n%d" % g.sawyer_cost(), "sawyer pad label")
	check(g.forklift_pad_label.visible and g.forklift_pad_label.text == "FORKLIFT\n%d" % g.forklift_cost(), "forklift pad label")
	check(g.dispatcher_pad_label.visible and g.dispatcher_pad_label.text == "DISPATCHER\n%d" % g.dispatcher_cost(), "dispatcher pad label")
	check(not bool(g.workers["gatherer"]["hired"]) and not g.dispatcher_hired, "no helpers hired")
	check(g.player_view.has_method("set_facing"), "worker view supports facing")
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

	# Guided camera framing: far objective tilts focus and zooms out slightly.
	g.manual_sim = false
	g.world_camera.position_smoothing_enabled = false
	g._move_to(Vector2(900.0, 1500.0))
	for _i in 40:
		g._update_camera(0.05)
	check(g.guide_target == WorldView.POND_CENTER, "guide target still the pond")
	check(g.world_camera.position.distance_to(g.player_pos) > 120.0, "guided camera frames player together with the next objective")
	check(g.world_camera.zoom.x < 1.49 and g.world_camera.zoom.x >= 1.15, "guided camera zooms out to fit the target")
	# Close to target returns to the normal follow zoom.
	g._move_to(WorldView.POND_CENTER + Vector2(0.0, 90.0))
	for _i in 40:
		g._update_camera(0.05)
	check(absf(g.world_camera.zoom.x - 1.5) < 0.03, "camera returns to close follow zoom near the objective")
	# After the guided steps complete the camera follows the player at 1.5x.
	g.guide_index = 7
	for _i in 40:
		g._update_camera(0.05)
	check(absf(g.world_camera.zoom.x - 1.5) < 0.03, "free-play camera stays at follow zoom")
	g.queue_free()
	await get_tree().process_frame


func _test_full_guided_chain() -> void:
	print("== lumber smoke: guided chain log -> saw -> stack -> dock -> truck ==")
	_practice_session(77777)
	var g: Node = await _spawn(_tiny_level({"starting_money": 40, "goal_coins": 10000}))
	g.manual_sim = true
	# Step 1: gather at pond.
	g._move_to(WorldView.POND_CENTER)
	g._interact()
	check(g.pond == 1 and g.carry_logs == 1 and g.logs_gathered == 1, "pond pickup adds a carried log")
	check(g.guide_index == 1, "guide advances to step 2 after first gather")
	check(g.guide_title_label.text.contains("SAWMILL"), "guide card shows the sawmill step")
	check(g.guide_marker.target == WorldView.SAWMILL_CENTER, "marker moves to the sawmill")
	# Pickup cooldown blocks an instant second grab until a tick passes.
	g._interact()
	check(g.carry_logs == 1, "pickup cooldown stops instant double pick")
	g._world_tick()
	check(g.pickup_cd == 1, "pickup cooldown ticks down")
	# Step 2: deliver to sawmill.
	g._move_to(WorldView.SAWMILL_CENTER)
	g._interact()
	check(g.carry_logs == 0 and g.log_pile == 3 and g.logs_deposited >= 1, "logs dropped into sawmill intake")
	check(g.guide_index == 2, "guide advances to step 3 after deposit")
	check(g.guide_title_label.text.contains("SAW"), "guide card asks to cut a plank")
	# Start a saw, then wait for it to finish and deposit a plank.
	g._world_tick()
	check(g.saw_timers[0] == 2 and g.log_pile == 2, "standing at the sawmill starts a saw")
	g._world_tick()
	check(g.saw_timers[0] == 1, "saw timer counts down")
	g._world_tick()
	check(g.plank_stack >= 1 and g.planks_cut >= 1, "saw deposits a plank in the yard stack")
	# Step 3: pick plank from the stack.
	g.pickup_cd = 0
	g._move_to(WorldView.STACK_CENTER)
	g._interact()
	check(g.carry_planks == 1 and g.plank_stack == 0 and g.planks_picked == 1, "picked a plank from the yard stack")
	check(g.guide_index == 4, "guide advances to dock loading step")
	check(g.guide_marker.target == WorldView.DOCK_CENTER, "marker moves to the truck dock")
	# Step 4: load planks at the dock.
	g._move_to(WorldView.DOCK_CENTER)
	g._interact()
	check(g.dock_stock == 1 and g.carry_planks == 0 and g.planks_loaded == 1, "planks dropped at the truck dock")
	check(g.guide_index == 5, "guide advances to serve step")
	# Spawn and drive a truck into the queue slot, then serve it.
	for _i in 6:
		g._world_tick()
	check(not g.trucks.is_empty(), "truck spawned by queue flow")
	g._update_trucks(8.0)
	check(bool((g.trucks[0] as Dictionary)["arrived"]), "truck reaches its queue slot")
	var money_before: int = g.money
	g._move_to(WorldView.DOCK_CENTER)
	g._world_tick()
	check(g.dock_stock == 0 and g.planks_sold == 1 and g.earned == 10, "truck served, plank sold for 10 coins")
	check(g.money == money_before + 10, "coins paid for sold plank")
	check(g.guide_index == 6, "guide advances to saw purchase step")
	check(g.leavers.size() == 1, "served truck drives away")
	# Step 5 (step 7 of card): buy a second saw at the saw pad with the coins
	# earned from the sale (starting 40 + 10 = 50, second saw costs 32).
	check(g.money == 50, "sale left exactly the earned coins")
	g._move_to(g.pad_saw_pos())
	g._interact()
	check(g.saws == 2 and g.saws_bought == 1, "saw purchased at the pad")
	check(g.money == 18, "saw purchase charged the sale coins")
	check(g.saw_timers.size() == 2, "new saw has a timer slot")
	check(g.guide_index == 7, "guide completes the 7 tutorial steps")
	check(g.guide_step_label.text == "GOAL", "guide card switches to the coin goal")
	check(g.guide_title_label.text.contains("coins"), "goal card shows coin target")
	check(g.guide_progress_label.text.begins_with("Earned"), "goal card shows earned progress")
	check(g.guide_root.position == Vector2.ZERO or g.guide_root.modulate.a < 1.0, "guide card animates on completion")
	g.queue_free()
	await get_tree().process_frame


func _complete_sale_cycle(g: Node) -> void:
	# One full gather -> saw -> stack -> dock -> truck sale cycle.
	g.pickup_cd = 0
	g._move_to(WorldView.POND_CENTER)
	g._interact()
	g._move_to(WorldView.SAWMILL_CENTER)
	g._interact()
	var before_planks: int = g.plank_stack
	g._world_tick()
	# Step away so the saw runs once and does not auto-restart.
	g._move_to(Vector2(540.0, 1100.0))
	var guard := 0
	while g.plank_stack <= before_planks and guard < 30:
		g._world_tick()
		guard += 1
	g.pickup_cd = 0
	g._move_to(WorldView.STACK_CENTER)
	g._interact()
	g._move_to(WorldView.DOCK_CENTER)
	g._interact()
	var sold_before: int = g.planks_sold
	guard = 0
	while g.planks_sold == sold_before and guard < 40:
		g._world_tick()
		g._update_trucks(8.0)
		guard += 1


func _test_guide_waits_for_affordable_saw() -> void:
	print("== lumber smoke: guide waits until the second saw is affordable ==")
	_practice_session(24680)
	# Difficulty-6 style jitter: starting 30 coins, second saw costs 43.
	# After one sale the player has 40 coins and cannot buy it yet.
	var lvl := _tiny_level({
		"starting_money": 30, "starting_logs": 2, "starting_pond_logs": 2,
		"max_saws": 2, "saw_base_cost": 34, "saw_costs": [34, 43, 54, 68],
		"goal_coins": 10000,
	})
	var g: Node = await _spawn(lvl)
	check(g.next_saw_cost() == 43, "second saw costs 43 coins")
	_complete_sale_cycle(g)
	check(g.money == 40 and g.earned == 10, "first sale leaves 40 coins, short of 43")
	check(g.guide_index == 6, "guide stays on the saw step while unaffordable")
	check(g.guide_step_label.text == "STEP 7/7", "guide still shows the final tutorial step")
	check(g.guide_title_label.text.contains("more coins"), "card asks for the missing coins instead of the pad")
	check(g.guide_progress_label.text.begins_with("Coins 40 / 43"), "card shows coin progress toward the saw")
	check(g.guide_target != g.pad_saw_pos(), "camera and marker do not target the unaffordable pad")
	check(g.guide_marker.target == g.guide_target, "world marker follows the production/sale target")
	check(g.guide_view.progress_fraction < 1.0, "progress bar reflects partial savings")
	# Follow the guide for one more sale cycle without adding any money.
	_complete_sale_cycle(g)
	check(g.money == 50 and g.earned == 20, "second sale makes the saw affordable")
	check(g.guide_index == 6, "guide still needs the actual purchase")
	check(g.guide_title_label.text == "Buy a second SAW at the SAW pad", "card switches to the SAW pad once affordable")
	check(g.guide_progress_label.text.contains("50 coins") and g.guide_progress_label.text.contains("43"), "card shows affordable coin balance")
	check(g.guide_target == g.pad_saw_pos(), "camera and marker now target the SAW pad")
	check(g.guide_marker.target == g.pad_saw_pos(), "world marker points at the SAW pad")
	g._move_to(g.pad_saw_pos())
	g._interact()
	check(g.saws == 2 and g.money == 7, "second saw bought from earned coins only")
	check(g.guide_index == 7, "guide completes after the affordable purchase")
	g.queue_free()
	await get_tree().process_frame


func _test_pads_and_capacities() -> void:
	print("== lumber smoke: pads, caps and yard upgrade ==")
	_practice_session(88888)
	var lvl := _tiny_level({"starting_money": 200})
	var g: Node = await _spawn(lvl)
	check(g.max_saws_cap() == 2, "base saw cap")
	check(g.plank_capacity() == 3 and g.dock_capacity() == 2, "base stack and dock capacities")
	check(g.carry_cap() == 2 and g.plank_carry_cap() == 1, "base carry capacities")
	check(g.next_saw_cost() == 32, "next saw cost at index 1")
	# Buy saw -> cap reached.
	g._move_to(g.pad_saw_pos())
	g._interact()
	check(g.saws == 2 and g.money == 168, "saw bought and charged")
	check(g.next_saw_cost() == -1, "saw pad hidden at cap")
	# Yard upgrade expands caps and unlocks more saws.
	g._move_to(g.pad_yard_pos())
	g._interact()
	check(g.yard_level == 1, "yard upgraded")
	check(g.max_saws_cap() == 3, "yard upgrade adds a saw slot")
	check(g.plank_capacity() == 4 and g.dock_capacity() == 3, "yard upgrade expands stack and dock")
	check(g.carry_cap() == 3 and g.plank_carry_cap() == 2, "yard upgrade expands carries")
	check(g.world_view.reserved_yard_bay_count() == 1, "one reserved yard bay remains")
	# Buy a third saw via the pad.
	g._move_to(g.pad_saw_pos() + Vector2(10.0, 0.0))
	g.pad_saw.reset()
	g._interact()
	check(g.saws == 3, "third saw bought after yard upgrade")
	# Unaffordable purchase is rejected cleanly.
	g.money = 0
	g._move_to(g.pad_yard_pos() + Vector2(8.0, 0.0))
	g.pad_yard.reset()
	g._interact()
	check(g.yard_level == 1 and g.money == 0, "unaffordable yard upgrade rejected")
	# Pad entered is edge-triggered: staying on the pad does not re-buy.
	g.money = 1000
	g._interact()
	check(g.yard_level == 1, "pad purchase is edge triggered")
	g.queue_free()
	await get_tree().process_frame


func _test_helpers() -> void:
	print("== lumber smoke: helpers automate the chain ==")
	_practice_session(99999)
	var g: Node = await _spawn(_tiny_level({"starting_money": 500, "pond_capacity": 10, "starting_pond_logs": 6}))
	g.pond = 6
	g.log_pile = 0
	# Hire gatherer, sawyer, forklift and dispatcher.
	g._move_to(g.pad_gatherer_pos())
	g._interact()
	check(bool(g.workers["gatherer"]["hired"]) and g.money == 470, "gatherer hired")
	check(g.workers["gatherer"]["view"] != null, "gatherer has a worker view")
	g._move_to(g.pad_sawyer_pos())
	g._interact()
	check(bool(g.workers["sawyer"]["hired"]), "sawyer hired")
	g._move_to(g.pad_forklift_pos())
	g._interact()
	check(bool(g.workers["forklift"]["hired"]), "forklift hired")
	g._move_to(g.pad_dispatcher_pos())
	g._interact()
	check(g.dispatcher_hired and g.dispatcher_view != null, "dispatcher hired")
	check(not g.gatherer_pad_label.visible, "hired gatherer pad label hides after sync")
	# Move player away so helpers must do all the work.
	g._move_to(Vector2(540.0, 1100.0))
	for _i in 300:
		g._world_tick()
		g._update_workers(0.1)
		g._update_trucks(0.1)
		if g.earned > 0:
			break
	check(g.logs_gathered > 0, "gatherer gathered logs")
	check(g.planks_cut > 0, "sawyer produced planks")
	check(g.planks_hauled > 0, "forklift hauled planks to dock")
	check(g.planks_sold > 0 and g.earned > 0, "dispatcher sold planks to trucks")
	# The guide must not block helper-driven progress.
	check(g.guide_index >= 1, "guide advances as stats grow")
	g.queue_free()
	await get_tree().process_frame


func _test_stuck_overlay() -> void:
	print("== lumber smoke: stuck overlay ==")
	_practice_session(12121)
	var lvl := _tiny_level({"starting_saws": 0, "starting_money": 0, "starting_logs": 0, "starting_pond_logs": 0, "goal_coins": 10000})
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
	var lvl := _tiny_level({"starting_money": 40, "goal_coins": 10, "starting_logs": 0, "starting_pond_logs": 1, "plank_capacity": 2, "dock_capacity": 2})
	var g: Node = await _spawn(lvl)
	check(g.money == 40, "override level used")
	# Complete the first sale: gather -> saw -> stack -> dock -> truck.
	g._move_to(WorldView.POND_CENTER)
	g._interact()
	g._move_to(WorldView.SAWMILL_CENTER)
	g._interact()
	g._world_tick()
	g._world_tick()
	g._world_tick()
	check(g.plank_stack == 1, "plank on stack before win")
	g.pickup_cd = 0
	g._move_to(WorldView.STACK_CENTER)
	g._interact()
	g._move_to(WorldView.DOCK_CENTER)
	g._interact()
	for _i in 6:
		g._world_tick()
	g._update_trucks(8.0)
	g._move_to(WorldView.DOCK_CENTER)
	g._world_tick()
	await get_tree().create_timer(0.5).timeout
	check(g.finished, "win reached when earned reaches goal")
	check(g.earned >= 10, "earned meets goal")
	check(_has_overlay(g, "win_overlay.gd"), "win overlay shown")
	var res: Dictionary = SaveManager.get_daily_result("lumber", TEST_DATE)
	check(not res.is_empty(), "daily result saved for lumber")
	check(int(res.get("goal_coins", -1)) == 10, "saved goal coins")
	check(int(res.get("time_ms", 0)) > 0, "saved time")
	check(res.has("planks_sold") and res.has("saws_bought") and res.has("yard_level") and res.has("logs_gathered") and res.has("planks_cut") and res.has("planks_hauled"), "saved lumber stats")
	check(SaveManager.current_streak("lumber", TEST_DATE) == 1, "streak starts at 1")
	g.queue_free()
	await get_tree().process_frame


func _test_practice_and_menu() -> void:
	print("== lumber smoke: practice mode and menu ==")
	_practice_session(54321)
	var g: Node = await _spawn(_tiny_level({"starting_money": 40, "goal_coins": 10, "starting_logs": 0, "starting_pond_logs": 1}))
	check(g.mode == "practice", "practice mode")
	check(g.difficulty == 1, "practice difficulty from session")
	var menu: Node = _find_menu(g)
	check(menu != null, "hamburger menu attached")
	# Difficulty change with test_skip_reload keeps the scene; practice best saved on win.
	g.test_skip_reload = true
	g._on_difficulty_changed(5)
	check(GameSession.difficulty == 5, "difficulty override resolved through registry")
	# Trigger a practice win and verify the best time is saved.
	g.earned = int(g.level["goal_coins"])
	g._check_end()
	await get_tree().create_timer(0.5).timeout
	check(g.finished, "practice win")
	check(SaveManager.practice_best_time_ms("lumber") > 0, "practice best time saved")
	g.queue_free()
	await get_tree().process_frame
