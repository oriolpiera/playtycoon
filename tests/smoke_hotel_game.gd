extends Node
## Headless end-to-end smoke test of Hotel Tycoon (movement prototype).
## Run: godot --headless --path . tests/smoke_hotel_game.tscn

const Gen := preload("res://games/hotel/hotel_generator.gd")
const WorldView := preload("res://games/hotel/hotel_world_view.gd")
const Registry := preload("res://core/game_registry.gd")
const TEST_SAVE := "user://test_tycoon_progress.json"
const TEST_DATE := "2001-01-01"
const HOTEL_SCENE := "res://games/hotel/hotel_game.tscn"

var _failures := 0


func _ready() -> void:
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	await _test_daily_and_joystick()
	await _test_rooms_cleaning_and_tp()
	await _test_pads_and_dynamic_map()
	await _test_hire_helpers()
	await _test_win_and_daily_save()
	await _test_practice_and_menu()

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	Engine.time_scale = 1.0

	print("smoke_hotel_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func _tiny_level(over: Dictionary = {}) -> Dictionary:
	var lvl := {
		"version": 1, "game": "hotel", "seed": 1, "difficulty": 1, "tick_ms": 100,
		"starting_money": 30, "starting_rooms": 2, "starting_supplies": 10,
		"room_rate": 10, "supplies_bag_size": 10, "supplies_bag_cost": 8, "supplies_restock_at": 2,
		"key_capacity": 2, "clean_ticks": 3, "ready_capacity": 1,
		"room_base_cost": 25, "room_cost_growth": 1.25, "max_rooms": 3,
		"room_costs": [25, 32, 40, 49, 62],
		"housekeeper_cost": 30, "housekeeper_ticks": 2,
		"receptionist_cost": 40, "receptionist_ticks": 5,
		"hotel_upgrade_costs": [20, 30], "hotel_upgrade_rooms": 1,
		"hotel_upgrade_slots": 1, "hotel_upgrade_keys": 1,
		"goal_coins": 10000, "par_ticks": 100, "solution": [],
	}
	for k in over:
		lvl[k] = over[k]
	return lvl


func _spawn(override_level: Dictionary = {}, skip_reload: bool = false) -> Node:
	var scene: PackedScene = load(HOTEL_SCENE)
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
	GameSession.game_id = "hotel"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = seed_value
	GameSession.difficulty = 1


func _test_daily_and_joystick() -> void:
	print("== hotel smoke: daily load and joystick ==")
	GameSession.game_id = "hotel"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g: Node = await _spawn()
	check(g.difficulty == 4, "daily uses daily difficulty 4")
	check(g.mode == "daily", "daily mode")
	check(g.money == 30 and g.hotel_level == 0, "initial resources")
	check(g.rooms == 2 and g.room_states.size() == 2, "two base rooms")
	for i in 2:
		check(str((g.room_states[i] as Dictionary)["state"]) == "free", "room %d starts free" % i)
	check(g.carry_tp == 0 and g.tp_carry_cap() == 2, "no toilet paper carried, cap 2")
	check(g.player_pos == Vector2(500.0, 790.0), "player starts in the lobby")
	check(g.world_view.map_rect() == Rect2(64.0, 388.0, 952.0, 760.0), "base map rect")
	check(g.play_max_y() == 1110.0, "base playable max y")
	check(g.world_view.room_center(0) == WorldView.ROOM_POSITIONS[0], "room center helper")
	check(g.world_view.bathroom_point(0) == WorldView.ROOM_POSITIONS[0] + Vector2(118.0, 40.0), "bathroom point helper")
	check(g.max_rooms_cap() == 2, "base room cap is 2")
	check(not g.build_pad_label.visible, "build pad hidden at base room cap")
	check(g.expand_pad_label.visible and g.expand_pad_label.text == "EXPAND\n%d" % g.next_expand_cost(), "expand pad label")
	check(g.cleaner_pad_label.text == "CLEANER\n%d" % g.cleaner_cost(), "cleaner pad label")
	check(g.attendant_pad_label.text == "ATTENDANT\n%d" % g.attendant_cost(), "attendant pad label")
	check(g.reception_pad_label.text == "RECEPTION\n%d" % g.receptionist_cost(), "reception pad label")
	check(g.coins_label.text == "30" and g.tp_label.text == "0/2" and g.hotel_label.text == "LV 0/2", "HUD labels")
	check(g.reception_label.text == "FREE 2  QUEUE 0", "reception label")
	check(not g.receptionist_hired and not g.workers["cleaner"]["hired"] and not g.workers["attendant"]["hired"], "no helpers hired")
	check(g.hint_label.text.contains("RECEPTION") or g.hint_label.text.contains("clean room"), "initial hint mentions reception")

	# Joystick: HUD strip rejected, drag clamps to radius, movement at 430 px/s.
	check(not g._joystick_press(Vector2(540.0, 100.0)), "joystick press in the top HUD ignored")
	check(g._joystick_press(Vector2(540.0, 1300.0)), "joystick press accepted in play area")
	g._joystick_drag(Vector2(540.0 + 400.0, 1300.0))
	check(g.joystick_knob == Vector2(110.0, 0.0), "knob offset clamped to radius")
	var x0: float = g.player_pos.x
	g._move_player(0.5)
	check(absf(g.player_pos.x - (x0 + 215.0)) < 0.01 and absf(g.player_pos.y - 790.0) < 0.01, "walks right at 430 px/s")
	check(g.moving, "moving flag set")
	g._joystick_drag(Vector2(540.0 + 10.0, 1300.0))
	var pos_before: Vector2 = g.player_pos
	g._move_player(0.5)
	check(g.player_pos == pos_before and not g.moving, "deadzone stops movement")
	g._joystick_drag(Vector2(540.0 - 400.0, 1300.0 - 400.0))
	check(g.joystick_knob.length() <= 110.01 and g.joystick_knob.length() > 109.9, "diagonal knob clamped to radius")
	g._move_player(3.0)
	check(g.player_pos == Vector2(112.0, 440.0), "player clamped to playfield bounds")
	g._joystick_release()
	check(not g.joystick_active and g.joystick_knob == Vector2.ZERO and not g.moving, "release resets joystick")
	g.queue_free()
	await get_tree().process_frame


func _test_rooms_cleaning_and_tp() -> void:
	print("== hotel smoke: rooms, cleaning, toilet paper ==")
	_practice_session(22222)
	var g: Node = await _spawn(_tiny_level())
	g._move_to(g.RECEPTION_CENTER)
	# First guest arrives at reception.
	for _i in 5:
		g._world_tick()
		g._update_customers(10.0)
		g._update_customers(10.0)
		if not g.queue.is_empty() and bool((g.queue[0] as Dictionary)["arrived"]):
			break
	check(g.queue.size() == 1, "guest arrived at reception")
	check(bool((g.queue[0] as Dictionary)["arrived"]), "front guest is ready at reception")
	g._world_tick()
	check(g.rooms_rented == 1, "guest rented the first clean room")
	check(str((g.room_states[0] as Dictionary)["state"]) == "occupied", "room 0 occupied")
	check(int((g.room_states[0] as Dictionary)["stay_timer"]) == g.STAY_TICKS, "stay timer starts")
	check(g.money == 40 and g.earned == 10, "renting pays room_rate")
	check(g.reception_label.text == "FREE 1  QUEUE 0", "reception label updates")
	# Guest walks to the room and settles.
	for _i in 4:
		g._update_customers(10.0)
	check(bool((g.room_states[0] as Dictionary)["guest_arrived"]), "guest reached the room")
	check(g.room_states[0]["guest_view"] != null, "guest view attached to the room")
	# Check-out leaves the room dirty after STAY_TICKS.
	g._move_to(Vector2(520.0, 780.0))
	for _i in g.STAY_TICKS:
		g._world_tick()
		g._update_customers(10.0)
	check(str((g.room_states[0] as Dictionary)["state"]) == "dirty", "room dirty after check-out")
	check(g.guests_checked_out == 1, "guest checked out")
	check(g.hint_label.text.contains("dirty room needs cleaning"), "hint explains the first cleaning step")
	check(int((g.room_states[0] as Dictionary)["clean_progress"]) == 0, "dirty room starts with no progress")

	# A dirty room cannot be rented: make the other room unavailable too so a
	# second guest has to wait at reception.
	g.room_states[1]["state"] = "occupied"
	g.room_states[1]["stay_timer"] = 999
	g.room_states[1]["guest_arrived"] = false
	for _i in 30:
		g._world_tick()
		g._update_customers(10.0)
		g._update_customers(10.0)
		if not g.queue.is_empty() and bool((g.queue[0] as Dictionary)["arrived"]):
			break
	g._move_to(g.RECEPTION_CENTER)
	var rented_before: int = g.rooms_rented
	for _i in 10:
		g._world_tick()
	check(g.rooms_rented == rented_before and g.queue.size() > 0, "dirty room blocks new rentals")

	# Cleaning only progresses while standing near the dirty room.
	g._move_to(Vector2(520.0, 780.0))
	for _i in 4:
		g._world_tick()
	check(int((g.room_states[0] as Dictionary)["clean_progress"]) == 0, "no cleaning while away")
	g._move_to(g.world_view.room_center(0))
	for _i in g.CLEAN_TICKS - 1:
		g._world_tick()
	check(str((g.room_states[0] as Dictionary)["state"]) == "dirty", "still dirty before CLEAN_TICKS")
	check(int((g.room_states[0] as Dictionary)["clean_progress"]) == g.CLEAN_TICKS - 1, "cleaning progress accumulates near the room")
	g._world_tick()
	check(str((g.room_states[0] as Dictionary)["state"]) == "needs_tp", "cleaned room needs toilet paper")
	check(g.hint_label.text.contains("TOILET PAPER cart"), "hint explains where to get toilet paper")
	check(g.rooms_cleaned == 1, "rooms_cleaned stat")
	check(int((g.room_states[0] as Dictionary)["clean_progress"]) == 0, "clean progress resets after cleaning")

	# Needs-TP room still blocks rental until toilet paper is placed.
	g._move_to(g.RECEPTION_CENTER)
	for _i in 4:
		g._world_tick()
	check(g.rooms_rented == rented_before, "room without toilet paper is not rentable")

	# Pick up toilet paper at the cart.
	g._move_to(g.TP_STOCK_POINT)
	g._interact()
	check(g.carry_tp == 2 and g.tp_label.text == "2/2", "cart fills toilet paper carry to cap")
	check(g.hint_label.text.contains("bathroom"), "hint explains placing toilet paper")
	g._interact()
	check(g.carry_tp == 2, "lingering at the cart does not add more")
	# Place a roll at the bathroom.
	g._move_to(g.world_view.bathroom_point(0))
	g._interact()
	check(g.carry_tp == 1 and g.toilet_papers_placed == 1, "placing toilet paper consumes one roll")
	check(str((g.room_states[0] as Dictionary)["state"]) == "free", "room free after toilet paper")
	check(g.tp_label.text == "1/2", "TP HUD updates after placing")

	# The waiting guest can now rent the room again.
	g._move_to(g.RECEPTION_CENTER)
	for _i in 10:
		g._world_tick()
		if g.rooms_rented > rented_before:
			break
	check(g.rooms_rented == rented_before + 1, "fixed room rented to the waiting guest")
	check(str((g.room_states[0] as Dictionary)["state"]) == "occupied", "room occupied again")
	g.queue_free()
	await get_tree().process_frame


func _test_pads_and_dynamic_map() -> void:
	print("== hotel smoke: pads and dynamic map expansion ==")
	_practice_session(33333)
	var g: Node = await _spawn(_tiny_level({"starting_money": 200}))
	check(g.money == 200, "starts with 200 coins")
	check(g.expand_pad_label.visible and g.expand_pad_label.text == "EXPAND\n20", "expand pad label")
	check(g.cleaner_pad_label.visible and g.cleaner_pad_label.text == "CLEANER\n30", "cleaner pad label")
	check(g.attendant_pad_label.visible and g.attendant_pad_label.text == "ATTENDANT\n40", "attendant pad label")
	check(g.reception_pad_label.visible and g.reception_pad_label.text == "RECEPTION\n40", "reception pad label")
	check(g.world_view.pads.size() == 4, "four purchase pads visible")
	# Hidden BUILD pad at base cap does not react.
	g._move_to(g.pad_build_pos())
	g._interact()
	check(g.rooms == 2 and g.money == 200 and not _has_ui_label(g, "EXPAND FIRST"), "hidden BUILD pad stays silent at base")
	g._move_to(Vector2(500.0, 790.0))
	g._interact()
	# First expansion.
	var expand_pad_before: Vector2 = g.pad_expand_pos()
	g._move_to(expand_pad_before)
	g._interact()
	check(g.hotel_level == 1 and g.money == 180, "first hotel expansion bought")
	check(g.max_rooms_cap() == 4 and g.tp_carry_cap() == 3, "expansion raises room cap and TP carry")
	check(g.world_view.map_rect().size.y == 970.0, "map height grows dynamically")
	check(g.play_max_y() == 1320.0, "playable max y grows")
	check(g.pad_expand_pos() != expand_pad_before, "expand pad moves to the next wing footprint")
	check(g.build_pad_label.visible and g.build_pad_label.text == "BUILD\n%d" % int((g.level["room_costs"] as Array)[2]), "build pad appears after expansion")
	check(g.world_view.pads.size() == 5, "five purchase pads after expansion")
	g._interact()
	check(g.hotel_level == 1 and g.money == 180, "no repeat expansion while lingering")
	# Build rooms up to the expansion cap.
	g._move_to(g.pad_build_pos())
	g._interact()
	var cost2 := int((g.level["room_costs"] as Array)[2])
	check(g.rooms == 3 and g.room_states.size() == 3, "third room built at the BUILD pad")
	check(g.money == 180 - cost2, "room cost paid")
	check(str((g.room_states[2] as Dictionary)["state"]) == "free", "new room starts free")
	g._move_to(Vector2(500.0, 790.0))
	g._interact()
	g._move_to(g.pad_build_pos())
	g._interact()
	check(g.rooms == 4 and g.room_states.size() == 4, "fourth room built")
	check(not g.build_pad_label.visible, "build pad hides at the current expansion cap")
	# Hidden BUILD pad at the cap does not react.
	var money_at_cap: int = g.money
	g._move_to(Vector2(500.0, 790.0))
	g._interact()
	g._move_to(g.pad_build_pos())
	g._interact()
	check(g.money == money_at_cap and not _has_ui_label(g, "EXPAND FIRST"), "hidden BUILD pad stays silent at cap")
	# Second expansion.
	g._move_to(Vector2(500.0, 790.0))
	g._interact()
	g._move_to(g.pad_expand_pos())
	g._interact()
	check(g.hotel_level == 2 and g.world_view.map_rect().size.y == 1180.0, "second expansion grows the map to full size")
	check(g.play_max_y() == 1530.0, "max playable y reaches the full playfield")
	check(not g.expand_pad_label.visible, "expand pad hides when maxed")
	check(g.build_pad_label.visible, "build pad returns at the higher cap")
	# Hidden EXPAND pad at max level does not react.
	var money_at_max: int = g.money
	g._move_to(Vector2(500.0, 790.0))
	g._interact()
	g._move_to(g.pad_expand_pos())
	g._interact()
	check(g.money == money_at_max and not _has_ui_label(g, "HOTEL MAX"), "hidden EXPAND pad stays silent at max level")
	# TP pickup fills the upgraded carrying capacity.
	g._move_to(g.TP_STOCK_POINT)
	g._interact()
	check(g.carry_tp == 4 and g.tp_label.text == "4/4", "upgraded TP carry cap fills at the cart")
	g.queue_free()
	await get_tree().process_frame


func _test_hire_helpers() -> void:
	print("== hotel smoke: cleaner, attendant, receptionist ==")
	_practice_session(44444)
	var g: Node = await _spawn(_tiny_level({"starting_money": 500, "goal_coins": 100000}))
	check(g.cleaner_cost() == 30 and g.attendant_cost() == 40 and g.receptionist_cost() == 40, "helper prices")
	# --- Receptionist rents a room while the player is away.
	g._move_to(g.pad_reception_pos())
	g._interact()
	check(g.receptionist_hired and g.money == 460, "receptionist hired")
	check(bool(g.world_view.receptionist_hired), "receptionist drawn behind the desk")
	check(not g.reception_pad_label.visible, "reception pad disappears once hired")
	g._move_to(Vector2(500.0, 790.0))
	for _i in 60:
		g._world_tick()
		g._update_customers(10.0)
		if g.rooms_rented > 0:
			break
	check(g.rooms_rented > 0, "receptionist rents a clean room without the player")
	check(str((g.room_states[0] as Dictionary)["state"]) == "occupied", "room occupied by receptionist")
	# --- Cleaner cleans a dirty room.
	g.room_states[0]["state"] = "dirty"
	g.room_states[0]["clean_progress"] = 0
	g.room_states[0]["guest_view"] = null
	g.room_states[0]["stay_timer"] = 0
	var money_before_cleaner: int = g.money
	g._move_to(g.pad_cleaner_pos())
	g._interact()
	check(bool(g.workers["cleaner"]["hired"]) and g.money == money_before_cleaner - g.cleaner_cost(), "cleaner hired")
	check(g.workers["cleaner"]["view"] != null, "cleaner view spawned")
	check(not g.cleaner_pad_label.visible, "cleaner pad disappears once hired")
	var cleaned_before: int = g.rooms_cleaned
	g._move_to(Vector2(500.0, 790.0))
	for _i in 80:
		g._update_workers(5.0)
		g._world_tick()
		if str((g.room_states[0] as Dictionary)["state"]) == "needs_tp":
			break
	check(g.rooms_cleaned > cleaned_before, "cleaner cleaned the dirty room")
	check(str((g.room_states[0] as Dictionary)["state"]) == "needs_tp", "cleaner leaves room needing toilet paper")
	# --- Attendant brings toilet paper to the bathroom.
	var money_before_attendant: int = g.money
	g._move_to(g.pad_attendant_pos())
	g._interact()
	check(bool(g.workers["attendant"]["hired"]) and g.money == money_before_attendant - g.attendant_cost(), "attendant hired")
	check(g.workers["attendant"]["view"] != null, "attendant view spawned")
	check(not g.attendant_pad_label.visible, "attendant pad disappears once hired")
	var tp_before: int = g.toilet_papers_placed
	g._move_to(Vector2(500.0, 790.0))
	for _i in 80:
		g._update_workers(5.0)
		g._world_tick()
		if g.toilet_papers_placed > tp_before:
			break
	check(g.toilet_papers_placed > tp_before, "attendant placed toilet paper")
	g.queue_free()
	await get_tree().process_frame


func _test_win_and_daily_save() -> void:
	print("== hotel smoke: win and daily save ==")
	GameSession.game_id = "hotel"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g: Node = await _spawn(_tiny_level({"goal_coins": 10, "room_rate": 10}))
	g._move_to(g.RECEPTION_CENTER)
	for _i in 20:
		g._world_tick()
		g._update_customers(10.0)
		g._update_customers(10.0)
		if g.finished:
			break
	check(g.finished, "win when a guest rents a room and earned reaches the goal")
	check(g.rooms_rented == 1, "one room rented on the winning tick")
	check(not g._joystick_press(Vector2(540.0, 1300.0)), "joystick disabled after winning")
	var q_before: int = g.queue.size()
	g._world_tick()
	check(g.queue.size() == q_before, "world frozen after winning")
	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(g, "win_overlay.gd"), "win overlay shown")
	var saved := SaveManager.get_daily_result("hotel", TEST_DATE)
	check(not saved.is_empty(), "hotel daily result saved")
	check(int(saved.get("goal_coins", 0)) == 10, "goal saved")
	check(int(saved.get("rooms_rented", -1)) == 1, "rooms_rented stat saved")
	check(int(saved.get("rooms_cleaned", -1)) == 0, "rooms_cleaned stat saved")
	check(int(saved.get("toilet_papers_placed", -1)) == 0, "toilet_papers_placed stat saved")
	check(int(saved.get("time_ms", 0)) > 0, "time saved")
	check(SaveManager.current_streak("hotel", TEST_DATE) == 1, "hotel streak is 1")
	g.queue_free()
	await get_tree().process_frame


func _test_practice_and_menu() -> void:
	print("== hotel smoke: practice + difficulty menu ==")
	GameSession.game_id = "hotel"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 12345
	GameSession.difficulty = 1
	var g: Node = await _spawn()
	var dp1 := Gen.difficulty_params(1)
	check(g.difficulty == 1, "practice difficulty 1")
	check(int(g.level["max_rooms"]) == int(dp1["max_rooms"]), "practice d1 level from generator")
	check((g.level["hotel_upgrade_costs"] as Array).size() == 2, "practice d1 has two hotel upgrades")
	g.earned = int(g.level["goal_coins"])
	g._interact()
	check(g.finished, "practice finishes on the goal")
	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(g, "win_overlay.gd"), "practice win overlay shown")
	check(SaveManager.practice_best_time_ms("hotel") > 0, "practice best recorded")
	g.queue_free()
	await get_tree().process_frame

	SaveManager.set_difficulty_override(0)
	GameSession.game_id = "hotel"
	GameSession.mode = "daily"
	GameSession.date_string = "2001-01-02"
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g2: Node = await _spawn({}, true)
	var menu = _find_menu(g2)
	check(menu != null, "hotel scene has hamburger menu")
	if menu != null:
		check(menu.game_id == "hotel" and menu.mode == "daily", "menu wired for hotel daily")
		menu.open_drawer()
		check(menu.is_open(), "menu drawer opens")
		check(menu._options_box.get_child_count() == 7, "menu lists Default + levels 1..6")
		menu.select_level(2)
		check(SaveManager.get_difficulty_override() == 2, "menu saves difficulty override")
		check(not menu.is_open(), "menu closes after selection")
		check(GameSession.difficulty == Registry.resolve_difficulty("hotel", "daily", 2), "callback resolves hotel difficulty")
		check(GameSession.difficulty == 2, "hotel daily override level 2")
	var g3: Node = await _spawn()
	check(g3.difficulty == 2, "restarted game uses new difficulty")
	check(int(g3.level["max_rooms"]) == int(Gen.difficulty_params(2)["max_rooms"]), "restarted game has level 2 hotel")
	g2.queue_free()
	g3.queue_free()
	await get_tree().process_frame
