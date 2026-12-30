extends Node
## Headless end-to-end smoke test of Gas Station Tycoon (movement prototype).
## Run: godot --headless --path . tests/smoke_gasstation_game.tscn

const Gen := preload("res://games/gasstation/gasstation_generator.gd")
const WorldView := preload("res://games/gasstation/gasstation_world_view.gd")
const Registry := preload("res://core/game_registry.gd")
const TEST_SAVE := "user://test_tycoon_progress.json"
const TEST_DATE := "2001-01-01"
const GASSTATION_SCENE := "res://games/gasstation/gasstation_game.tscn"

var _failures := 0


func _ready() -> void:
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	await _test_daily_and_joystick()
	await _test_car_arrival_pumping_and_payment()
	await _test_fuel_and_pads()
	await _test_helpers()
	await _test_win_and_daily_save()
	await _test_practice_and_menu()

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	Engine.time_scale = 1.0

	print("smoke_gasstation_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func _tiny_level(over: Dictionary = {}) -> Dictionary:
	var lvl := {
		"version": 1, "game": "gasstation", "seed": 1, "difficulty": 1, "tick_ms": 100,
		"starting_money": 30, "starting_pumps": 1, "starting_fuel": 10,
		"fuel_value": 10, "cashier_bonus": 5, "fuel_batch_size": 10, "fuel_batch_cost": 8,
		"fuel_restock_at": 2, "queue_capacity": 4, "first_arrival_ticks": 1,
		"attendant_ticks": 2, "cashier_ticks": 2, "tank_capacity": 20,
		"canopy_upgrade_pumps": 1, "canopy_upgrade_queue": 1, "canopy_upgrade_tank": 5,
		"pump_cost_growth": 1.25, "service_ticks": 2, "arrival_ticks": 2,
		"pump_base_cost": 25, "max_pumps": 2, "pump_costs": [25, 32, 40, 49],
		"attendant_cost": 30, "supplier_cost": 25, "cashier_cost": 40,
		"canopy_upgrade_costs": [20, 30], "goal_coins": 10000,
		"par_ticks": 300, "solution": [],
	}
	for k in over:
		lvl[k] = over[k]
	return lvl


func _spawn(override_level: Dictionary = {}, skip_reload: bool = false) -> Node:
	var scene: PackedScene = load(GASSTATION_SCENE)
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
	GameSession.game_id = "gasstation"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = seed_value
	GameSession.difficulty = 1


func _test_daily_and_joystick() -> void:
	print("== gasstation smoke: daily load and joystick ==")
	GameSession.game_id = "gasstation"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g: Node = await _spawn()
	check(g.difficulty == 4, "daily uses daily difficulty 4")
	check(g.mode == "daily", "daily mode")
	check(g.money == 30 and g.pumps == 1 and g.canopy_level == 0, "initial resources")
	check(g.fuel == 10 and g.fuel_capacity() == 20, "initial fuel storage")
	check(g.pump_state == [-1] and g.pump_progress == [0] and g.pump_work_tick == [-1], "one empty pump")
	check(g.queue.is_empty() and g.leavers.is_empty(), "no cars at start")
	check(g.player_pos == Vector2(530.0, 1040.0), "player starts on the forecourt")
	check(g.world_view.pump_center(0) == WorldView.PUMP_POSITIONS[0], "pump center helper")
	check(g.world_view.pump_car_point(0) == WorldView.PUMP_POSITIONS[0] + WorldView.PUMP_CAR_OFFSET, "pump car point helper")
	check(g.world_view.queue_slot(0) == Vector2(240.0, 538.0), "queue slot helper")
	check(g.max_pumps_cap() == int(g.level["max_pumps"]), "pump cap from level")
	check(g.queue_capacity() == 4, "base queue capacity")
	check(g.service_ticks_effective() == int(g.level["service_ticks"]), "base service ticks")
	check(g.next_pump_cost() == int((g.level["pump_costs"] as Array)[1]), "next pump cost from table")
	check(g.next_canopy_cost() == int((g.level["canopy_upgrade_costs"] as Array)[0]), "next canopy cost from table")
	check(g.pump_pad_label.visible and g.pump_pad_label.text == "PUMP\n%d" % g.next_pump_cost(), "pump pad label")
	check(g.canopy_pad_label.visible and g.canopy_pad_label.text == "CANOPY\n%d" % g.next_canopy_cost(), "canopy pad label")
	check(g.attendant_pad_label.visible and g.attendant_pad_label.text == "ATTENDANT\n%d" % g.attendant_cost(), "attendant pad label")
	check(g.cashier_pad_label.visible and g.cashier_pad_label.text == "CASHIER\n%d" % g.cashier_cost(), "cashier pad label")
	check(g.supplier_pad_label.visible and g.supplier_pad_label.text == "SUPPLIER\n%d" % g.supplier_cost(), "supplier pad label")
	check(g.world_view.pads.size() == 5, "five purchase pads drawn in the world")
	check(g.coins_label.text == "30" and g.fuel_label.text == "10/20", "HUD resource labels")
	check(g.site_label.text == "P 1/2  LV 0/2", "site HUD label")
	check(g.queue_label.text == "QUEUE 0/4", "queue label")
	check(g.progress_label.text == "Earned 0 / %d" % int(g.level["goal_coins"]), "progress label")
	check(g.kiosk_label.text == "KIOSK - PAY" and g.tanker_label.text == "REFUEL 8", "kiosk and tanker labels")
	check(not g.attendant_hired and not g.cashier_hired and not g.supplier_hired, "no helpers hired")
	check(g.hint_label.text.contains("empty pump") or g.hint_label.text.contains("fill"), "initial hint explains the pump loop")

	# Joystick: HUD strip rejected, drag clamps to radius, movement at 430 px/s.
	check(not g._joystick_press(Vector2(540.0, 100.0)), "joystick press in the top HUD ignored")
	check(g._joystick_press(Vector2(540.0, 1300.0)), "joystick press accepted in play area")
	g._joystick_drag(Vector2(540.0 + 400.0, 1300.0))
	check(g.joystick_knob == Vector2(110.0, 0.0), "knob offset clamped to radius")
	var x0: float = g.player_pos.x
	g._move_player(0.5)
	check(absf(g.player_pos.x - (x0 + 215.0)) < 0.01 and absf(g.player_pos.y - 1040.0) < 0.01, "walks right at 430 px/s")
	check(g.moving, "moving flag set")
	g._joystick_drag(Vector2(540.0 + 10.0, 1300.0))
	var pos_before: Vector2 = g.player_pos
	g._move_player(0.5)
	check(g.player_pos == pos_before and not g.moving, "deadzone stops movement")
	g._joystick_drag(Vector2(540.0 - 400.0, 1300.0 - 400.0))
	check(g.joystick_knob.length() <= 110.01 and g.joystick_knob.length() > 109.9, "diagonal knob clamped to radius")
	g._move_player(3.0)
	check(g.player_pos == g.PLAY_MIN, "player clamped to playfield bounds")
	g._joystick_release()
	check(not g.joystick_active and g.joystick_knob == Vector2.ZERO and not g.moving, "release resets joystick")
	g.queue_free()
	await get_tree().process_frame


func _test_car_arrival_pumping_and_payment() -> void:
	print("== gasstation smoke: car arrival, pumping, payment, queue ==")
	_practice_session(22222)
	var g: Node = await _spawn(_tiny_level({
		"service_ticks": 2, "arrival_ticks": 6, "first_arrival_ticks": 1,
	}))
	# First tick spawns a car at the right edge of the queue road.
	g._move_to(Vector2(530.0, 1040.0))
	g._world_tick()
	check(g.queue.size() == 1, "first car spawned into the queue")
	check(not bool((g.queue[0] as Dictionary)["arrived"]), "car starts at the right entrance")
	check(g.queue_label.text == "QUEUE 1/4", "queue label updates on arrival")
	g._update_cars(10.0)
	check(bool((g.queue[0] as Dictionary)["arrived"]), "car reached its queue slot")
	check((g.queue[0] as Dictionary)["pos"] == g.world_view.queue_slot(0), "front car at queue slot 0")

	# Standing away from the pumps neither loads nor fills.
	g._world_tick()
	check(g.pump_state[0] == -1 and g.fuel == 10 and g.queue.size() == 1, "away from pumps does nothing")

	# Standing at the empty pump loads the queued car (and consumes one fuel).
	g._move_to(g.world_view.pump_center(0))
	g._world_tick()
	check(int(g.pump_state[0]) == 0 and int(g.pump_progress[0]) == 0, "car loaded into pump 0")
	check(g.queue.is_empty() and g.fuel == 9 and g.cars_loaded == 1, "loading consumes the queued car and one fuel")
	check(g.pump_views[0] != null, "car view attached to the pump")
	check(g.fuel_label.text == "9/20" and g.queue_label.text == "QUEUE 0/4", "fuel and queue labels update")
	check(g.hint_label.text.contains("fill"), "hint explains filling")
	check(g.pump_views[0].fuel_progress == 0.0, "car starts with an empty tank")
	check(g.pump_view_pos[0] == g.world_view.queue_slot(0), "loaded car starts driving from the queue slot")

	# The tank does not progress while the car is still driving to the pump.
	g._world_tick()
	check(int(g.pump_progress[0]) == 0 and g.fill_works == 0, "no fill work before the car parks")
	g._update_cars(0.1)
	check(g.pump_view_pos[0] != g.world_view.pump_car_point(0), "small movement step leaves the car en route")
	check((g.pump_view_pos[0] as Vector2).distance_to(g.world_view.queue_slot(0)) > 0.5, "car moved toward the pump")
	g._world_tick()
	check(int(g.pump_progress[0]) == 0 and g.fill_works == 0, "still no fill progress midway to the pump")
	var drive_steps := 0
	while drive_steps < 20 and (g.pump_view_pos[0] as Vector2).distance_to(g.world_view.pump_car_point(0)) > 1.0:
		g._update_cars(0.1)
		drive_steps += 1
	check(g.pump_view_pos[0] == g.world_view.pump_car_point(0), "car parks at the pump after small driving steps")
	check(drive_steps >= 2, "car took multiple small steps to park")

	# Walking away pauses progress; only the player near the parked car fills it.
	g._move_to(Vector2(530.0, 1040.0))
	g._world_tick()
	check(int(g.pump_progress[0]) == 0 and int(g.pump_state[0]) == 0, "no pumping while away")
	g._move_to(g.world_view.pump_center(0))
	g._world_tick()
	check(int(g.pump_progress[0]) == 1 and int(g.pump_state[0]) == 0, "first pump work tick fills progress")
	check(g.fill_works == 1 and g.queue.size() == 1, "queue received another arriving car while en route")
	check(not bool((g.queue[0] as Dictionary)["arrived"]), "new queue car still driving in")
	g._update_cars(10.0)
	g._world_tick()
	check(int(g.pump_state[0]) == 1 and int(g.pump_progress[0]) == 0, "tank full after service_ticks")
	check(g.cars_filled == 1 and g.earned == 0 and g.cars_paid == 0, "no payment before collecting")
	check(bool(g.pump_views[0].full), "full car shows its PAY bubble")
	check(g.hint_label.text.contains("pay"), "hint tells the player to collect payment")
	check(g.pump_view_pos[0] == g.world_view.pump_car_point(0), "pump car parked at the pump island")
	check(bool((g.queue[0] as Dictionary)["arrived"]), "second queue car reached its slot")

	# Collecting at the pump pays fuel_value and frees the pump.
	g._world_tick()
	check(g.earned == 10 and g.money == 40 and g.cars_paid == 1, "pump payment pays fuel_value")
	check(g.pump_state[0] == -1 and g.pump_views[0] == null, "paid pump is freed")
	check(g.leavers.size() == 1, "paid car drives off")
	check(g.progress_label.text == "Earned 10 / 10000", "progress label updates on payment")
	g._update_cars(10.0)
	check(g.leavers.is_empty(), "paid car drove off and was freed")

	# The queue fills to capacity while the player stays away.
	g._move_to(Vector2(530.0, 1040.0))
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
	check(g.queue.size() == 4 and g.earned == earned_before, "queue stays capped and no car pays itself")

	# Serve another car, then collect at the kiosk counter.
	g._move_to(g.world_view.pump_center(0))
	g._world_tick()
	check(int(g.pump_state[0]) == 0, "second car loaded from the full queue")
	g._update_cars(10.0)
	g._world_tick()
	g._world_tick()
	check(int(g.pump_state[0]) == 1, "second car tank full and waiting")
	var earned_before_kiosk: int = g.earned
	g._move_to(WorldView.KIOSK_POINT)
	g._world_tick()
	check(g.earned == earned_before_kiosk + 10 and g.cars_paid == 2, "kiosk collects payment from full pumps")
	check(int(g.pump_state[0]) == -1 and g.pump_views[0] == null, "kiosk payment frees the pump")
	g.queue_free()
	await get_tree().process_frame


func _test_fuel_and_pads() -> void:
	print("== gasstation smoke: fuel storage and purchase pads ==")
	_practice_session(33333)
	var g: Node = await _spawn(_tiny_level({
		"starting_money": 500, "max_pumps": 2, "pump_costs": [25, 32, 40, 49],
		"canopy_upgrade_costs": [20, 30], "goal_coins": 100000,
	}))
	check(g.money == 500 and g.fuel == 10 and g.fuel_capacity() == 20, "starts with 500 coins and 10/20 fuel")

	# Tanker truck refuels the storage (edge triggered, clamped to capacity).
	g._move_to(WorldView.TANKER_POINT)
	g._interact()
	check(g.fuel == 20 and g.money == 492 and g.fuel_batches_bought == 1, "tanker fills the tank")
	check(g.fuel_label.text == "20/20", "fuel HUD updates after refuel")
	g._interact()
	check(g.fuel == 20 and g.money == 492, "lingering on the tanker does not buy again")
	g._move_to(Vector2(530.0, 1040.0))
	g._interact()
	g.fuel = 15
	g._move_to(WorldView.TANKER_POINT)
	g._interact()
	check(g.fuel == 20 and g.money == 484 and g.fuel_batches_bought == 2, "tanker refuel clamps to tank capacity")
	g._move_to(Vector2(530.0, 1040.0))
	g._interact()

	# PUMP pad: buy the second pump.
	g._move_to(g.pad_pump_pos())
	g._interact()
	check(g.pumps == 2 and g.money == 452 and g.pumps_bought == 1, "second pump bought at the PUMP pad")
	check(g.pump_state.size() == 2 and int(g.pump_state[1]) == -1, "new pump started empty")
	check(not g.pump_pad_label.visible, "pump pad hides at the canopy cap")
	check(g.world_view.pads.size() == 4, "four purchase pads remain at the pump cap")
	g._interact()
	check(g.pumps == 2 and g.money == 452, "lingering on the PUMP pad does not re-buy")
	g._move_to(Vector2(530.0, 1040.0))
	g._interact()
	g._move_to(g.pad_pump_pos())
	g._interact()
	check(g.pumps == 2 and g.money == 452 and not _has_ui_label(g, "MAX PUMPS"), "hidden pump pad stays silent at cap")

	# CANOPY pad: expands pumps, queue and tank; reveals the next pump slot.
	g._move_to(Vector2(530.0, 1040.0))
	g._interact()
	g._move_to(g.pad_canopy_pos())
	g._interact()
	check(g.canopy_level == 1 and g.canopy_upgrades_bought == 1 and g.money == 432, "first canopy upgrade bought")
	check(g.max_pumps_cap() == 3 and g.queue_capacity() == 5 and g.fuel_capacity() == 25, "canopy raises pump, queue and tank caps")
	check(g.fuel_label.text == "20/25" and g.site_label.text == "P 2/3  LV 1/2", "HUD reflects canopy expansion")
	check(g.pump_pad_label.visible and g.pump_pad_label.text == "PUMP\n40", "pump pad returns with the next pump price")
	check(g.world_view.pads.size() == 5, "five purchase pads after expansion")
	check(g.world_view.max_pumps == 3 and g.world_view.queue_capacity == 5, "world view updated with expansion")

	# Buy the third pump, then the second canopy tier and fourth pump.
	g._move_to(Vector2(530.0, 1040.0))
	g._interact()
	g._move_to(g.pad_pump_pos())
	g._interact()
	check(g.pumps == 3 and g.money == 392 and g.pumps_bought == 2, "third pump bought")
	check(not g.pump_pad_label.visible, "pump pad hides at expanded cap")
	g._move_to(Vector2(530.0, 1040.0))
	g._interact()
	g._move_to(g.pad_canopy_pos())
	g._interact()
	check(g.canopy_level == 2 and g.money == 362, "second canopy upgrade bought")
	check(g.max_pumps_cap() == 4 and g.queue_capacity() == 6 and g.fuel_capacity() == 30, "canopy level 2 caps")
	check(not g.canopy_pad_label.visible, "canopy pad hides when maxed")
	check(g.pump_pad_label.visible and g.pump_pad_label.text == "PUMP\n49", "fourth pump price shown")
	g._move_to(Vector2(530.0, 1040.0))
	g._interact()
	g._move_to(g.pad_pump_pos())
	g._interact()
	check(g.pumps == 4 and g.money == 313 and g.pumps_bought == 3, "fourth pump bought")
	check(not g.pump_pad_label.visible, "pump pad hides at the final cap")
	var money_at_max: int = g.money
	g._move_to(Vector2(530.0, 1040.0))
	g._interact()
	g._move_to(g.pad_canopy_pos())
	g._interact()
	check(g.money == money_at_max and not _has_ui_label(g, "CANOPY MAX"), "hidden canopy pad stays silent at max")

	# Refuel clamps to the expanded tank and rejects when broke.
	g._move_to(Vector2(530.0, 1040.0))
	g._interact()
	g.fuel = 28
	g._move_to(WorldView.TANKER_POINT)
	g._interact()
	check(g.fuel == 30 and g.money == money_at_max - 8, "tanker refuel clamps to expanded tank capacity")
	g._move_to(Vector2(530.0, 1040.0))
	g._interact()
	g.fuel = 5
	g.money = 7
	g._move_to(WorldView.TANKER_POINT)
	g._interact()
	check(g.fuel == 5 and g.money == 7, "tanker refuel rejected when short on coins")
	check(_has_ui_label(g, "NEED 8"), "short refuel shows the cost hint")
	# Stranded state (no fuel, no coins for a batch, no active car) points to reset.
	g.fuel = 0
	g._move_to(Vector2(530.0, 1040.0))
	g._interact()
	check(g.hint_label.text.contains("reset") and g.hint_label.text.contains("menu"), "stranded hint tells the player to reset via the menu")
	check(not g.hint_label.text.contains("TANKER"), "stranded hint does not send the player to an unaffordable tanker")
	g.queue_free()
	await get_tree().process_frame


func _test_helpers() -> void:
	print("== gasstation smoke: attendant, cashier, supplier ==")
	_practice_session(44444)
	var g: Node = await _spawn(_tiny_level({
		"starting_money": 800, "service_ticks": 1, "arrival_ticks": 1,
		"first_arrival_ticks": 1, "max_pumps": 2, "pump_costs": [25, 32, 40, 49],
		"goal_coins": 100000,
	}))
	check(g.attendant_cost() == 30 and g.supplier_cost() == 25 and g.cashier_cost() == 40, "helper prices")

	# Cashier: kiosk lamp, view, pad hidden.
	g._move_to(g.pad_cashier_pos())
	g._interact()
	check(g.cashier_hired and g.money == 760 and g.cashier_timer == 2, "cashier hired")
	check(g.cashier_view != null and bool(g.world_view.cashier_hired), "cashier view spawned at the kiosk")
	check(not g.cashier_pad_label.visible, "cashier pad disappears once hired")
	g._move_to(Vector2(530.0, 1040.0))
	g._interact()
	# Attendant: view, pad hidden.
	g._move_to(g.pad_attendant_pos())
	g._interact()
	check(g.attendant_hired and g.money == 730 and g.attendant_timer == 2, "attendant hired")
	check(g.workers["attendant"]["view"] != null, "attendant view spawned")
	check(not g.attendant_pad_label.visible, "attendant pad disappears once hired")
	g._move_to(Vector2(530.0, 1040.0))
	g._interact()
	# Supplier: tanker lamp, view, pad hidden.
	g._move_to(g.pad_supplier_pos())
	g._interact()
	check(g.supplier_hired and g.money == 705, "supplier hired")
	check(g.supplier_view != null and bool(g.world_view.supplier_hired), "supplier view spawned at the tanker")
	check(not g.supplier_pad_label.visible, "supplier pad disappears once hired")
	g._move_to(Vector2(530.0, 1040.0))
	g._interact()

	# Buy a second pump so the attendant can work in parallel.
	g._move_to(g.pad_pump_pos())
	g._interact()
	check(g.pumps == 2 and g.money == 705 - 32, "second pump bought for helper test")
	g._move_to(Vector2(530.0, 1040.0))
	g._interact()

	# Leave the player away and let the helpers run the station.
	for _i in 200:
		g._world_tick()
		g._update_cars(10.0)
		if g.cars_paid >= 4:
			break
	check(g.cars_loaded >= 2, "attendant auto-loaded queued cars into pumps")
	check(g.cars_filled >= 1, "attendant filled car tanks while the player was away")
	check(g.cars_paid >= 4, "cashier collected payments while the player was away")
	check(g.fill_works >= 4, "fill work accumulated")
	check(g.earned == g.cars_paid * (int(g.level["fuel_value"]) + int(g.level["cashier_bonus"])), "cashier bonus applied to every car")
	check(g.money == 673 - g.fuel_batches_bought * 8 + g.earned, "money tracks helper purchases, fuel and payments")

	# Supplier restocks automatically at the low-fuel threshold.
	var batches_before: int = g.fuel_batches_bought
	var fuel_before: int = g.fuel
	g.fuel = 1
	g.money = 100
	g._world_tick()
	check(g.fuel_batches_bought == batches_before + 1, "supplier bought a fuel batch at the low threshold")
	check(g.fuel > 1 or g.fuel > fuel_before, "supplier restocked fuel before attendant loading")
	check(g.queue_label.text.begins_with("QUEUE "), "queue label stays in sync")
	g.queue_free()
	await get_tree().process_frame


func _test_win_and_daily_save() -> void:
	print("== gasstation smoke: win and daily save ==")
	GameSession.game_id = "gasstation"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g: Node = await _spawn(_tiny_level({
		"service_ticks": 1, "first_arrival_ticks": 1, "arrival_ticks": 100,
		"goal_coins": 10, "fuel_value": 10,
	}))
	g._move_to(Vector2(530.0, 1040.0))
	g._world_tick()
	g._update_cars(10.0)
	check(g.queue.size() == 1 and bool((g.queue[0] as Dictionary)["arrived"]), "car ready in queue")
	g._move_to(g.world_view.pump_center(0))
	g._world_tick()
	check(int(g.pump_state[0]) == 0 and int(g.pump_progress[0]) == 0, "car loaded on winning setup tick")
	g._update_cars(10.0)
	g._world_tick()
	check(int(g.pump_state[0]) == 1 and g.cars_filled == 1, "tank filled on the next tick")
	g._world_tick()
	check(g.finished, "win when payment reaches the coin goal")
	check(g.cars_paid == 1 and g.earned == 10, "one car paid and earned 10")
	check(not g._joystick_press(Vector2(540.0, 1300.0)), "joystick disabled after winning")
	var q_before: int = g.queue.size()
	g._world_tick()
	check(g.queue.size() == q_before and g.finished, "world frozen after winning")
	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(g, "win_overlay.gd"), "win overlay shown")
	var saved := SaveManager.get_daily_result("gasstation", TEST_DATE)
	check(not saved.is_empty(), "gasstation daily result saved")
	check(int(saved.get("goal_coins", 0)) == 10, "goal saved")
	check(int(saved.get("cars_filled", -1)) == 1, "cars_filled stat saved")
	check(int(saved.get("cars_paid", -1)) == 1, "cars_paid stat saved")
	check(int(saved.get("pumps", -1)) == 1, "pumps stat saved")
	check(int(saved.get("canopy_level", -1)) == 0, "canopy_level stat saved")
	check(int(saved.get("fill_works", -1)) == 1, "fill_works stat saved")
	check(int(saved.get("fuel_batches_bought", -1)) == 0, "fuel_batches_bought stat saved")
	check(int(saved.get("time_ms", 0)) > 0, "time saved")
	check(SaveManager.current_streak("gasstation", TEST_DATE) == 1, "gasstation streak is 1")
	g.queue_free()
	await get_tree().process_frame


func _test_practice_and_menu() -> void:
	print("== gasstation smoke: practice + difficulty menu ==")
	GameSession.game_id = "gasstation"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 12345
	GameSession.difficulty = 1
	var g: Node = await _spawn()
	var dp1 := Gen.difficulty_params(1)
	check(g.difficulty == 1, "practice difficulty 1")
	check(int(g.level["max_pumps"]) == int(dp1["max_pumps"]), "practice d1 level from generator")
	check((g.level["canopy_upgrade_costs"] as Array).size() == 2, "practice d1 has two canopy upgrades")
	g.earned = int(g.level["goal_coins"])
	g._interact()
	check(g.finished, "practice finishes on the goal")
	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(g, "win_overlay.gd"), "practice win overlay shown")
	check(SaveManager.practice_best_time_ms("gasstation") > 0, "practice best recorded")
	g.queue_free()
	await get_tree().process_frame

	SaveManager.set_difficulty_override(0)
	GameSession.game_id = "gasstation"
	GameSession.mode = "daily"
	GameSession.date_string = "2001-01-02"
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g2: Node = await _spawn({}, true)
	var menu = _find_menu(g2)
	check(menu != null, "gasstation scene has hamburger menu")
	if menu != null:
		check(menu.game_id == "gasstation" and menu.mode == "daily", "menu wired for gasstation daily")
		menu.open_drawer()
		check(menu.is_open(), "menu drawer opens")
		check(menu._options_box.get_child_count() == 7, "menu lists Default + levels 1..6")
		menu.select_level(2)
		check(SaveManager.get_difficulty_override() == 2, "menu saves difficulty override")
		check(not menu.is_open(), "menu closes after selection")
		check(GameSession.difficulty == Registry.resolve_difficulty("gasstation", "daily", 2), "callback resolves gasstation difficulty")
		check(GameSession.difficulty == 2, "gasstation daily override level 2")
	var g3: Node = await _spawn()
	check(g3.difficulty == 2, "restarted game uses new difficulty")
	check(int(g3.level["max_pumps"]) == int(Gen.difficulty_params(2)["max_pumps"]), "restarted game has level 2 station")
	g2.queue_free()
	g3.queue_free()
	await get_tree().process_frame
