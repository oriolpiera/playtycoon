extends Node
## Headless end-to-end smoke test of Hotel Tycoon (movement prototype).
## Run: godot --headless --path . tests/smoke_hotel_game.tscn

const Gen := preload("res://games/hotel/hotel_generator.gd")
const WorldView := preload("res://games/hotel/hotel_world_view.gd")
const Art := preload("res://games/hotel/hotel_art.gd")
const WorkerView := preload("res://games/hotel/hotel_worker_view.gd")
const CustomerView := preload("res://games/hotel/hotel_customer_view.gd")
const Registry := preload("res://core/game_registry.gd")
const TEST_SAVE := "user://test_tycoon_progress.json"
const TEST_DATE := "2001-01-01"
const HOTEL_SCENE := "res://games/hotel/hotel_game.tscn"
const HOTEL_ART_ASSETS := [
	"hotel_facade", "hotel_wing", "reception_desk", "tp_cart",
	"manager_front", "manager", "manager_front_cleaner", "manager_cleaner",
	"manager_front_attendant", "manager_attendant", "manager_front_blue", "manager_blue",
	"guest_a", "guest_a_back", "guest_b", "guest_b_back", "guest_c", "guest_c_back",
]

var _failures := 0


func _ready() -> void:
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	await _test_daily_and_joystick()
	await _test_sprite_kit()
	await _test_camera_follow()
	await _test_rooms_cleaning_and_tp()
	await _test_pads_and_dynamic_map()
	await _test_hire_helpers()
	await _test_facing_and_walk()
	await _test_customer_advance_walk_reset()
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
	for root in [game.ui_layer, game.world_ui]:
		if root == null:
			continue
		for c in root.get_children():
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
	check(g.player_view.facing == "front", "player starts facing the camera")
	check(g.world_view.map_rect() == Rect2(64.0, 388.0, 952.0, 760.0), "base map rect")
	check(g.play_max_y() == 1110.0, "base playable max y")
	check(g.world_camera != null and g.world_camera.zoom.x > 1.0, "playfield camera is zoomed in to reveal the world while walking")
	check(g.world_viewport != null and g.world_viewport.size == Vector2i(952, 1180), "playfield renders through a viewport camera")
	check(g.viewport_rect != null and g.viewport_rect.position == Vector2(64.0, 388.0), "viewport display stays fixed in the frame")
	check(g.hud_view != null and g.hud_view.get_parent() == g.ui_layer, "HUD pills live on the fixed UI layer")
	check(g.screen_fx_layer != null and g.screen_fx_layer.get_parent() == g, "screen-space effects layer is fixed")
	check(g.fx_layer.get_parent() == g.world_viewport, "world effects move with the camera")
	check(g.reception_label.get_parent() == g.world_ui, "world labels live inside the camera view")
	check(g.coins_label.get_parent() == g.ui_layer, "HUD labels stay fixed on the UI layer")
	check(g.world_view.max_hotel_levels == g.hotel_upgrade_count(), "future facade wings are tracked for reserved outlines")
	check(g.world_view.reserved_wing_levels() == [1, 2], "two reserved wing footprints at base level")
	check(g.world_view.reserved_room_indices().is_empty(), "base rooms occupy all base slots")
	Art.clear_cache()
	check(Art.use_art, "hotel art loader defaults to use_art on")
	check(Art.TARGET_HEIGHT.has("manager_front") and Art.TARGET_HEIGHT.has("guest_a_back"), "hotel sprite targets are documented")
	check(Art.texture("__missing_hotel_sprite__") == null, "missing hotel sprite falls back to vector")
	Art.use_art = false
	check(Art.texture("__missing_hotel_sprite__") == null, "use_art off keeps the vector fallback")
	Art.use_art = true
	Art.clear_cache()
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
	check(g.player_view.facing == "front", "horizontal movement keeps the current facing")
	g._joystick_drag(Vector2(540.0 + 10.0, 1300.0))
	var pos_before: Vector2 = g.player_pos
	g._move_player(0.5)
	check(g.player_pos == pos_before and not g.moving, "deadzone stops movement")
	g._joystick_drag(Vector2(540.0 - 400.0, 1300.0 - 400.0))
	check(g.joystick_knob.length() <= 110.01 and g.joystick_knob.length() > 109.9, "diagonal knob clamped to radius")
	g._move_player(3.0)
	check(g.player_pos == Vector2(112.0, 440.0), "player clamped to playfield bounds")
	check(g.player_view.facing == "back", "walking up shows the back")
	g._joystick_drag(Vector2(540.0, 1300.0 + 110.0))
	g._move_player(0.1)
	check(g.player_view.facing == "front", "walking down faces the camera")
	g._joystick_release()
	check(not g.joystick_active and g.joystick_knob == Vector2.ZERO and not g.moving, "release resets joystick")
	g.queue_free()
	await get_tree().process_frame


func _test_sprite_kit() -> void:
	print("== hotel smoke: sprite kit assets and view keys ==")
	Art.use_art = true
	Art.clear_cache()
	check(Art.TARGET_HEIGHT.size() == HOTEL_ART_ASSETS.size(), "every hotel sprite has a target height")
	for asset_name in HOTEL_ART_ASSETS:
		check(Art.TARGET_HEIGHT.has(asset_name), "target height documented for " + asset_name)
		check(ResourceLoader.exists("res://games/hotel/assets/%s.png" % asset_name), "tileable PNG exists: " + asset_name)
		var tex: Texture2D = Art.texture(asset_name)
		check(tex != null, "hotel sprite loads: " + asset_name)
		if tex != null:
			check(tex.get_width() > 0 and tex.get_height() > 0, "hotel sprite has pixels: " + asset_name)
	# Worker view selects the matching manager variant/back key.
	var worker := WorkerView.new()
	add_child(worker)
	for variant in 4:
		worker.setup(114.0 if variant == 0 else 96.0, variant)
		for facing in ["front", "back"]:
			worker.set_facing(facing)
			var key: String = worker._art_key()
			check(HOTEL_ART_ASSETS.has(key), "worker key in kit: " + key)
			check(Art.texture(key) != null, "worker view has sprite: " + key)
	worker.setup(114.0, 0)
	worker.set_facing("front")
	var sprite_bounds: Rect2 = worker.visual_bounds()
	check(sprite_bounds.size.x > 0.0 and absf(sprite_bounds.size.y - 114.0 * 1.14) < 0.01, "worker visual bounds use sprite height")
	# Customer view selects guest_a/b/c front and back keys.
	var guest := CustomerView.new()
	add_child(guest)
	for seed_value in 3:
		guest.setup(seed_value)
		for facing in ["front", "back"]:
			guest.set_facing(facing)
			var key2: String = guest.art_key if facing == "front" else guest.art_key + "_back"
			check(HOTEL_ART_ASSETS.has(key2), "guest key in kit: " + key2)
			check(Art.texture(key2) != null, "customer view has sprite: " + key2)
	worker.queue_free()
	guest.queue_free()
	# Vector fallback stays available when art is disabled or a key is missing.
	Art.use_art = false
	for asset_name in HOTEL_ART_ASSETS:
		check(Art.texture(asset_name) == null, "use_art off falls back to vector: " + asset_name)
	Art.use_art = true
	Art.clear_cache()
	for asset_name in HOTEL_ART_ASSETS:
		check(Art.texture(asset_name) != null, "use_art on restores sprite: " + asset_name)
	check(Art.texture("hotel__missing__") == null, "unknown hotel sprite falls back to vector")
	Art.clear_cache()
	await get_tree().process_frame


func _test_camera_follow() -> void:
	print("== hotel smoke: camera follows player at hotel edges ==")
	_practice_session(55555)
	var g: Node = await _spawn(_tiny_level())
	g.manual_sim = false
	g.world_camera.position_smoothing_enabled = false
	var start_center: Vector2 = g.world_camera.get_screen_center_position()
	var bounds := Vector2(g.world_viewport.size)
	var zoom: float = g.world_camera.zoom.x
	g._move_to(Vector2(g.PLAY_MIN.x, g.PLAY_MIN.y))
	g._process(0.016)
	await get_tree().process_frame
	var center_tl: Vector2 = g.world_camera.get_screen_center_position()
	check(center_tl != start_center, "camera follows the player when walking")
	_check_manager_in_view(g, center_tl, bounds, zoom, "top-left")
	g._move_to(Vector2(g.PLAY_MAX_X, g.play_max_y()))
	g._process(0.016)
	await get_tree().process_frame
	var center_br: Vector2 = g.world_camera.get_screen_center_position()
	check(center_br.x > center_tl.x and center_br.y > center_tl.y, "camera pans across the hotel")
	_check_manager_in_view(g, center_br, bounds, zoom, "bottom-right")
	g.queue_free()
	await get_tree().process_frame


func _check_manager_in_view(g: Node, center: Vector2, bounds: Vector2, zoom: float, edge: String) -> void:
	var local: Rect2 = g.player_view.visual_bounds()
	var top_left: Vector2 = (g.player_pos + local.position - center) * zoom + bounds * 0.5
	var bottom_right: Vector2 = top_left + local.size * zoom
	var left := top_left.x
	var right := bottom_right.x
	var top := top_left.y
	var bottom := bottom_right.y
	check(left >= -0.01 and right <= bounds.x + 0.01 and top >= -0.01 and bottom <= bounds.y + 0.01,
		"manager fully visible at %s edge (l=%.1f r=%.1f t=%.1f b=%.1f)" % [edge, left, right, top, bottom])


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
	check(g.world_view.reserved_wing_levels() == [1, 2], "two reserved wing footprints at base level")
	check(g.world_view.reserved_room_indices().is_empty(), "no reserved room footprint at base level")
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
	check(g.world_view.reserved_wing_levels() == [2], "one reserved wing footprint remains after first expansion")
	check(g.world_view.reserved_room_indices() == [2, 3], "new room slots appear as reserved footprints")
	check(g.world_camera.limit_bottom == g.world_view.map_rect().end.y + 24.0, "camera limit grows with the map")
	g._interact()
	check(g.hotel_level == 1 and g.money == 180, "no repeat expansion while lingering")
	# Build rooms up to the expansion cap.
	g._move_to(g.pad_build_pos())
	g._interact()
	var cost2 := int((g.level["room_costs"] as Array)[2])
	check(g.rooms == 3 and g.room_states.size() == 3, "third room built at the BUILD pad")
	check(g.money == 180 - cost2, "room cost paid")
	check(str((g.room_states[2] as Dictionary)["state"]) == "free", "new room starts free")
	check(g.world_view.reserved_room_indices() == [3], "built room footprint disappears")
	g._move_to(Vector2(500.0, 790.0))
	g._interact()
	g._move_to(g.pad_build_pos())
	g._interact()
	check(g.rooms == 4 and g.room_states.size() == 4, "fourth room built")
	check(not g.build_pad_label.visible, "build pad hides at the current expansion cap")
	check(g.world_view.reserved_room_indices().is_empty(), "room footprints disappear once built")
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
	check(g.world_view.reserved_wing_levels().is_empty(), "all wing footprints are built at max level")
	check(g.world_view.reserved_room_indices() == [4, 5], "full map room slots reserved as footprints")
	check(g.world_camera.limit_bottom == g.world_view.map_rect().end.y + 24.0, "camera limit reaches the full map")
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


func _test_facing_and_walk() -> void:
	print("== hotel smoke: helpers and guests face their walk direction ==")
	_practice_session(44445)
	var g: Node = await _spawn(_tiny_level({"starting_money": 500, "goal_coins": 100000}))
	# --- Cleaner helper walk facing + procedural pose.
	g._move_to(g.pad_cleaner_pos())
	g._interact()
	check(bool(g.workers["cleaner"]["hired"]), "cleaner hired for walk test")
	var w: Dictionary = g.workers["cleaner"]
	var wv = w["view"]
	g._move_to(Vector2(500.0, 790.0))
	g._interact()
	w["state"] = "to_room"
	w["has_target"] = true
	w["target"] = (w["pos"] as Vector2) + Vector2(0.0, -90.0)
	g._update_workers(0.1)
	check(wv.facing == "back", "helper walking up shows the back")
	check(absf(wv.rotation) > 0.001 and not wv.scale.is_equal_approx(Vector2.ONE), "helper has a procedural walk pose")
	w["has_target"] = true
	w["target"] = (w["pos"] as Vector2) + Vector2(0.0, 120.0)
	g._update_workers(0.1)
	check(wv.facing == "front", "helper walking down faces the camera")
	w["has_target"] = true
	w["target"] = (w["pos"] as Vector2) + Vector2(40.0, 0.0)
	g._update_workers(0.1)
	check(wv.facing == "front", "horizontal helper movement keeps the current facing")
	# --- Queue guest walk facing.
	g._spawn_guest()
	var c: Dictionary = g.queue[0]
	var cv = c["view"]
	var slot0: Vector2 = g.QUEUE_SLOTS[0]
	c["pos"] = slot0 + Vector2(0.0, 80.0)
	c["arrived"] = false
	g._update_customers(0.1)
	check(cv.facing == "back", "guest walking up shows the back")
	check(absf(cv.rotation) > 0.001, "walking guest has a procedural stride pose")
	c["pos"] = slot0 + Vector2(0.0, -80.0)
	c["arrived"] = false
	g._update_customers(0.1)
	check(cv.facing == "front", "guest walking down faces the camera")
	for _i in 3:
		g._update_customers(1.0)
	check(bool(c["arrived"]) and absf(cv.rotation) < 0.001, "guest stride resets on arrival")
	check(cv.scale.is_equal_approx(Vector2(0.95, 0.95)), "guest scale resets on arrival")
	# --- Guest walking into a room also faces down (front).
	g._serve_guest(0)
	g._update_room_guests(0.1)
	var room_view = g.room_states[0]["guest_view"]
	check(room_view.facing == "front", "room guest walking down faces the camera")
	g.queue_free()
	await get_tree().process_frame


func _test_customer_advance_walk_reset() -> void:
	print("== hotel smoke: guest walk pose resets after advancing ==")
	_practice_session(22224)
	var g: Node = await _spawn(_tiny_level())
	g._move_to(Vector2(500.0, 790.0))
	for _i in 4:
		g._spawn_guest()
	for _i in 40:
		g._update_customers(0.1)
	check(bool((g.queue[0] as Dictionary)["arrived"]), "front guest reaches slot 0")
	var second: Dictionary = g.queue[1]
	var second_view = second["view"]
	g._serve_guest(0)
	var saw_moving := false
	for _i in 20:
		g._update_customers(0.1)
		if not bool(second["arrived"]):
			saw_moving = true
		if bool(second["arrived"]):
			break
	check(saw_moving, "second guest walks to the front slot")
	check(bool(second["arrived"]) and (second["pos"] as Vector2) == Vector2(800.0, 690.0), "second guest reaches slot 0")
	check(absf(second_view.rotation) < 0.001, "advancing guest rotation resets on arrival")
	check(second_view.scale.is_equal_approx(Vector2(0.95, 0.95)), "advancing guest scale resets on arrival")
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
	check(g.screen_fx_layer.get_parent() == g and g.screen_fx_layer.get_child_count() > 0, "win confetti spawns on the screen-space layer")
	check(g.fx_layer.get_parent() == g.world_viewport, "world effects stay inside the camera viewport")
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
