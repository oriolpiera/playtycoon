extends Node
## Headless end-to-end smoke test of Bakery Tycoon (movement prototype).
## Run: godot --headless --path . tests/smoke_bakery_game.tscn

const Gen := preload("res://games/bakery/bakery_generator.gd")
const WorldView := preload("res://games/bakery/bakery_world_view.gd")
const Art := preload("res://games/bakery/bakery_art.gd")
const Registry := preload("res://core/game_registry.gd")
const TEST_SAVE := "user://test_tycoon_progress.json"
const TEST_DATE := "2001-01-01"
const BAKERY_SCENE := "res://games/bakery/bakery_game.tscn"

var _failures := 0


func _ready() -> void:
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	await _test_daily_and_joystick()
	await _test_camera_follow()
	await _test_dough_proof_bake_chain()
	await _test_full_dough_bag_swap()
	await _test_display_and_selling()
	await _test_customer_advance_walk_reset()
	await _test_pads()
	await _test_hire_helpers()
	await _test_helper_retarget_and_carry()
	await _test_win_and_daily_save()
	await _test_practice_and_menu()

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	Engine.time_scale = 1.0

	print("smoke_bakery_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func _tiny_level(over: Dictionary = {}) -> Dictionary:
	var lvl := {
		"version": 1, "game": "bakery", "seed": 1, "difficulty": 1, "tick_ms": 100,
		"starting_money": 30, "starting_ovens": 1, "starting_proof": 3, "starting_dough": 10,
		"bread_value": 10, "dough_bag_size": 10, "dough_bag_cost": 8, "dough_restock_at": 2,
		"carry_capacity": 2, "proof_ticks": 3, "bake_ticks": 2, "display_capacity": 2,
		"oven_base_cost": 25, "proof_base_cost": 20, "cost_growth": 1.25,
		"max_ovens": 3, "max_proof": 4,
		"oven_costs": [25, 32, 40, 49, 62],
		"proof_costs": [20, 25, 32, 40, 49, 62],
		"baker_cost": 30, "baker_ticks": 2, "packer_ticks": 2,
		"cashier_cost": 40, "cashier_ticks": 5,
		"bakery_upgrade_costs": [20, 30], "bakery_upgrade_ovens": 1,
		"bakery_upgrade_proof": 1, "bakery_upgrade_slots": 1,
		"bakery_upgrade_carry": 1,
		"goal_coins": 10000, "par_ticks": 100, "solution": [],
	}
	for k in over:
		lvl[k] = over[k]
	return lvl


func _spawn(override_level: Dictionary = {}, skip_reload: bool = false) -> Node:
	var scene: PackedScene = load(BAKERY_SCENE)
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
	GameSession.game_id = "bakery"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = seed_value
	GameSession.difficulty = 1


func _test_daily_and_joystick() -> void:
	print("== bakery smoke: daily load and joystick ==")
	GameSession.game_id = "bakery"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g: Node = await _spawn()
	check(g.difficulty == 4, "daily uses daily difficulty 4")
	check(g.mode == "daily", "daily mode")
	check(g.money == 30 and g.dough == int(g.level["starting_dough"]), "initial resources")
	check(g.ovens == int(g.level["starting_ovens"]) and g.oven_timers.size() == g.ovens, "initial ovens")
	check(g.proof_slots == int(g.level["starting_proof"]) and g.proof_timers.size() == g.proof_slots, "initial proof trays")
	check(g.proofed.is_empty() and g.baked.is_empty(), "empty proofed and baked at start")
	check(g.display_stock == 0 and g.carry_dough == 0 and g.carry_bread == 0, "empty display and carry")
	check(g.bakery_level == 0 and g.bakery_label.text == "LV 0/2", "base bakery level")
	check(g.player_pos == Vector2(300.0, 940.0), "player starts in the bakery")
	check(g.world_view.proof_center(0) == WorldView.PROOF_ORIGIN, "proof center helper")
	check(g.world_view.oven_center(0) == WorldView.OVEN_ORIGIN, "oven center helper")
	check(g.world_view.proof_center(1).x > g.world_view.proof_center(0).x, "proof trays laid out horizontally")
	check(g.world_view.oven_center(1).x > g.world_view.oven_center(0).x, "ovens laid out side by side")
	check(g.carry_cap() == int(g.level["carry_capacity"]), "base carry cap")
	check(g.display_capacity() == int(g.level["display_capacity"]), "base display capacity")
	check(g.proof_views.size() == g.proof_slots and g.oven_views.size() == g.ovens, "proof and oven views built")
	check(g.world_camera != null and g.world_camera.zoom.x > 1.0, "playfield camera is zoomed in to reveal the world while walking")
	check(g.world_viewport != null and g.world_viewport.size == Vector2i(952, 1180), "playfield renders through a viewport camera")
	check(g.world_ui != null and g.world_ui.get_parent() == g.world_viewport, "world labels live inside the camera viewport")
	check(g.hud_view != null and g.hud_view.get_parent() == g.ui_layer, "HUD pills live on the fixed UI layer")
	check(g.screen_fx_layer != null and g.screen_fx_layer.get_parent() == g, "screen-space FX layer stays outside the camera")
	check(g.world_view.max_bakery_levels == g.bakery_upgrade_count(), "future bakery bay slots are tracked for reserved outlines")
	check(g.world_view.max_ovens == g.max_ovens_cap() and g.world_view.max_proof_slots == g.max_proof_cap(), "future oven and proof slots are tracked")
	check(Art.use_art, "sprite loader use_art defaults on")
	Art.use_art = false
	Art.clear_cache()
	check(Art.texture("bakery_baker_front") == null, "use_art false forces the vector fallback")
	Art.use_art = true
	Art.clear_cache()
	check(Art.texture("__missing_bakery_sprite__") == null, "missing sprite returns null for vector fallback")
	var expected_sprites := [
		"bakery_building", "bakery_bay", "bakery_flour_sacks", "bakery_prep_table",
		"bakery_proof_rack", "bakery_oven", "bakery_dough_tray", "bakery_bread",
		"bakery_counter", "bakery_cashier", "bakery_baker", "bakery_baker_front",
		"bakery_helper", "bakery_helper_front", "bakery_packer", "bakery_packer_front",
		"bakery_customer_a", "bakery_customer_b", "bakery_customer_c",
		"bakery_customer_a_back", "bakery_customer_b_back", "bakery_customer_c_back",
		"bakery_pad",
	]
	for key in expected_sprites:
		check(ResourceLoader.exists("res://games/bakery/assets/%s.png" % key), "sprite asset exists: %s" % key)
		check(Art.texture(key) != null, "sprite texture loads: %s" % key)
	g.player_view.set_facing("front")
	check(g.player_view._art_key() == "bakery_baker_front", "player front view selects the front sprite")
	check(Art.texture(g.player_view._art_key()) != null, "player front sprite loads")
	g.player_view.set_facing("back")
	check(g.player_view._art_key() == "bakery_baker", "player back view selects the back sprite")
	check(Art.texture(g.player_view._art_key()) != null, "player back sprite loads")
	check(g.next_oven_cost() == int((g.level["oven_costs"] as Array)[g.ovens]), "next oven cost from table")
	check(g.next_proof_cost() == int((g.level["proof_costs"] as Array)[g.proof_slots]), "next proof cost from table")
	check(g.oven_pad_label.visible and g.oven_pad_label.text == "OVEN\n%d" % g.next_oven_cost(), "oven pad label")
	check(g.proof_pad_label.visible and g.proof_pad_label.text == "PROOF\n%d" % g.next_proof_cost(), "proof pad label")
	check(g.upgrade_pad_label.visible and g.upgrade_pad_label.text == "UPGRADE\n%d" % int((g.level["bakery_upgrade_costs"] as Array)[0]), "upgrade pad label")
	check(g.baker_pad_label.visible and g.baker_pad_label.text == "BAKER\n%d" % g.baker_cost(), "baker pad label")
	check(g.packer_pad_label.visible and g.packer_pad_label.text == "PACKER\n%d" % g.packer_cost(), "packer pad label")
	check(g.cashier_pad_label.visible and g.cashier_pad_label.text == "CASHIER\n%d" % g.cashier_cost(), "cashier pad label")
	check(g.world_view.pads.size() == 6, "six purchase pads drawn in the world")
	check(g.pad_oven_pos() != g.pad_proof_pos() and g.pad_baker_pos() != g.pad_packer_pos(), "pads sit at different spots")
	var proof_rows := maxi(1, int(ceil(float(maxi(g.proof_slots, g.max_proof_cap())) / float(WorldView.PROOF_COLS))))
	var proof_rack_bottom := WorldView.PROOF_ORIGIN.y - 48.0 + float(proof_rows) * WorldView.PROOF_STEP.y + 22.0
	check(g.pad_proof_pos().y > WorldView.PROOF_ORIGIN.y and g.pad_proof_pos().y < WorldView.PROOF_ORIGIN.y + 260.0, "PROOF pad sits just under the proofing rack")
	check(g.pad_proof_pos().y - 37.0 > proof_rack_bottom, "PROOF pad sits below the full reserved proof rack")
	check(g.coins_label.text == "30" and g.dough_label.text == str(g.dough), "HUD labels")
	check(g.proof_label.text == "PROOF 0/%d" % g.proof_slots, "proof HUD label")
	check(g.counter_label.text == "BASKETS 0  QUEUE 0", "counter label")
	check(not bool(g.workers["baker"]["hired"]) and not bool(g.workers["packer"]["hired"]) and not g.cashier_hired, "no helpers hired")
	check(g.hint_label.text.contains("PREP") or g.hint_label.text.contains("dough"), "initial hint explains prep/dough")

	# Joystick: HUD strip rejected, drag clamps to radius, movement at 430 px/s.
	check(not g._joystick_press(Vector2(540.0, 100.0)), "joystick press in the top HUD ignored")
	check(g._joystick_press(Vector2(540.0, 1300.0)), "joystick press accepted in play area")
	g._joystick_drag(Vector2(540.0 + 400.0, 1300.0))
	check(g.joystick_knob == Vector2(110.0, 0.0), "knob offset clamped to radius")
	var x0: float = g.player_pos.x
	g._move_player(0.5)
	check(absf(g.player_pos.x - (x0 + 215.0)) < 0.01 and absf(g.player_pos.y - 940.0) < 0.01, "walks right at 430 px/s")
	check(g.moving, "moving flag set")
	g._joystick_drag(Vector2(540.0 + 10.0, 1300.0))
	var pos_before: Vector2 = g.player_pos
	g._move_player(0.5)
	check(g.player_pos == pos_before and not g.moving, "deadzone stops movement")
	g._joystick_drag(Vector2(540.0 - 400.0, 1300.0 - 400.0))
	check(g.joystick_knob.length() <= 110.01 and g.joystick_knob.length() > 109.9, "diagonal knob clamped to radius")
	g._move_player(3.0)
	check(g.player_pos == Vector2(112.0, 440.0), "player clamped to playfield bounds")
	# Facing: walking down shows the front view, walking up shows the back;
	# horizontal movement keeps the current facing.
	g._joystick_drag(Vector2(540.0, 1300.0 + 110.0))
	g._move_player(0.1)
	check(g.player_view.facing == "front", "walking down faces the camera")
	g._joystick_drag(Vector2(540.0 + 110.0, 1300.0))
	g._move_player(0.05)
	check(g.player_view.facing == "front", "horizontal movement keeps the current facing")
	g._joystick_drag(Vector2(540.0, 1300.0 - 110.0))
	g._move_player(0.1)
	check(g.player_view.facing == "back", "walking up shows the back")
	g._joystick_release()
	check(not g.joystick_active and g.joystick_knob == Vector2.ZERO and not g.moving, "release resets joystick")
	g.queue_free()
	await get_tree().process_frame


func _test_camera_follow() -> void:
	print("== bakery smoke: camera follows player at bakery edges ==")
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
	_check_carry_badge_in_view(g, center_tl, bounds, zoom, "top-left")
	g._move_to(Vector2(968.0, 1530.0))
	g._process(0.016)
	await get_tree().process_frame
	var center_br: Vector2 = g.world_camera.get_screen_center_position()
	check(center_br.x > center_tl.x and center_br.y > center_tl.y, "camera pans across the bakery")
	_check_player_in_view(g, center_br, bounds, zoom, "bottom-right")
	_check_carry_badge_in_view(g, center_br, bounds, zoom, "bottom-right")
	g.queue_free()
	await get_tree().process_frame


func _check_carry_badge_in_view(g: Node, center: Vector2, bounds: Vector2, zoom: float, edge: String) -> void:
	var pos: Vector2 = g.carry_label.position
	var size: Vector2 = g.carry_label.size
	var left := (pos.x - center.x) * zoom + bounds.x * 0.5
	var top := (pos.y - center.y) * zoom + bounds.y * 0.5
	var right := (pos.x + size.x - center.x) * zoom + bounds.x * 0.5
	var bottom := (pos.y + size.y - center.y) * zoom + bounds.y * 0.5
	check(left >= -0.01 and right <= bounds.x + 0.01 and top >= -0.01 and bottom <= bounds.y + 0.01,
		"carry badge fully visible at %s edge (l=%.1f r=%.1f t=%.1f b=%.1f)" % [edge, left, right, top, bottom])


func _check_player_in_view(g: Node, center: Vector2, bounds: Vector2, zoom: float, edge: String) -> void:
	# Conservative bounds covering both the vector baker (tall toque, brim) and
	# the target sprite box at the player's 114 px setup size.
	var half_w := 45.0
	var top_extent := 88.0
	var bottom_extent := 61.0
	var left_world: Vector2 = g.player_pos + Vector2(-half_w, 0.0)
	var right_world: Vector2 = g.player_pos + Vector2(half_w, 0.0)
	var top_world: Vector2 = g.player_pos + Vector2(0.0, -top_extent)
	var bottom_world: Vector2 = g.player_pos + Vector2(0.0, bottom_extent)
	var left := (left_world.x - center.x) * zoom + bounds.x * 0.5
	var right := (right_world.x - center.x) * zoom + bounds.x * 0.5
	var top := (top_world.y - center.y) * zoom + bounds.y * 0.5
	var bottom := (bottom_world.y - center.y) * zoom + bounds.y * 0.5
	check(left >= -0.01 and right <= bounds.x + 0.01 and top >= -0.01 and bottom <= bounds.y + 0.01,
		"player fully visible at %s edge (l=%.1f r=%.1f t=%.1f b=%.1f)" % [edge, left, right, top, bottom])


func _test_dough_proof_bake_chain() -> void:
	print("== bakery smoke: dough -> proof -> oven -> baskets ==")
	_practice_session(22222)
	var g: Node = await _spawn(_tiny_level({"goal_coins": 10000, "proof_ticks": 3, "bake_ticks": 2}))
	# Prep table fills all free proof trays from dough.
	g._move_to(WorldView.PREP_CENTER)
	g._interact()
	check(g.trays_prepped == 3 and g.dough == 7, "prep table filled three proof trays")
	check(g.proof_timers == [3, 3, 3], "proof timers started")
	check(g.proofed.is_empty() and g.proof_label.text == "PROOF 0/3", "nothing proofed yet")
	check(g.hint_label.text.contains("proofed") or g.hint_label.text.contains("PROOF"), "hint moves on to proofing")
	# Proofing ticks down deterministically.
	g._move_to(Vector2(500.0, 1000.0))
	g._world_tick()
	g._world_tick()
	check(g.proof_timers == [1, 1, 1] and g.proofed.is_empty(), "still proofing before proof_ticks")
	g._world_tick()
	check(g.proofed == [0, 1, 2] and g.proof_timers == [0, 0, 0], "trays proofed after proof_ticks")
	check(g.proof_label.text == "PROOF 3/3", "proof label updates")
	# Move a proofed tray into the oven.
	g._move_to(g.world_view.proof_center(0))
	g._interact()
	check(g.proofed == [1, 2] and g.carry_dough == 1, "proofed tray picked up")
	check(g.carry_label.visible and g.carry_label.text == "D1", "carry badge shows proofed dough")
	check(g.hint_label.text.contains("OVEN"), "hint explains moving proofed dough to the oven")
	g._move_to(g.world_view.oven_center(0))
	g._interact()
	check(g.carry_dough == 0 and g.trays_moved == 1, "proofed dough loaded into oven")
	check(g.oven_timers[0] == 2, "oven bake timer started")
	g._move_to(Vector2(500.0, 1000.0))
	g._world_tick()
	check(g.baked.is_empty() and g.oven_timers[0] == 1, "oven still baking before bake_ticks")
	g._world_tick()
	check(g.baked == [0] and g.loaves_baked == 1, "loaf baked after bake_ticks")
	check(g.oven_timers[0] == 0, "oven timer zero once baked")
	# Pick baked loaf and drop it in the display baskets.
	g._move_to(g.world_view.oven_center(0))
	g._interact()
	check(g.baked.is_empty() and g.carry_bread == 1 and g.loaves_collected == 1, "baked loaf picked up")
	check(g.carry_label.visible and g.carry_label.text == "L1", "carry badge shows loaf")
	g._move_to(WorldView.COUNTER_CENTER)
	g._interact()
	check(g.carry_bread == 0 and g.display_stock == 1, "loaf dropped in counter baskets")
	check(g.bread_views.size() == 1, "display bread view spawned")
	check(g.money == 30 and g.earned == 0, "dropping does not pay until a customer buys")
	check(g.counter_label.text == "BASKETS 1  QUEUE %d" % g.queue.size(), "counter label updates")

	# Dough sacks refill when stock is low and coins are available.
	g.dough = 2
	g.money = 20
	g._move_to(WorldView.DOUGH_STOCK_POINT)
	g._interact()
	check(g.dough == 12 and g.money == 12 and g.dough_batches_bought == 1, "flour sacks refill a dough bag")
	g._interact()
	check(g.dough == 12 and g.money == 12, "no extra bag above the restock threshold")
	g.queue_free()
	await get_tree().process_frame


func _test_full_dough_bag_swap() -> void:
	print("== bakery smoke: full dough bag swaps at a finished oven ==")
	_practice_session(22224)
	var g: Node = await _spawn(_tiny_level({
		"goal_coins": 10000, "proof_ticks": 2, "bake_ticks": 10,
		"starting_proof": 3, "carry_capacity": 4,
	}))
	# Prep three proofed trays, pick all three, load one into the starting oven.
	g._move_to(WorldView.PREP_CENTER)
	g._interact()
	check(g.proof_timers == [2, 2, 2], "three trays proofing")
	g._move_to(Vector2(500.0, 1000.0))
	g._world_tick()
	g._world_tick()
	check(g.proofed == [0, 1, 2], "three trays proofed")
	for slot in 3:
		g._move_to(g.world_view.proof_center(slot))
		g._interact()
	check(g.carry_dough == 3, "three proofed portions in the bag")
	g._move_to(g.world_view.oven_center(0))
	g._interact()
	check(g.carry_dough == 2 and g.oven_timers[0] == 10, "one proofed portion loaded into the oven")
	# Prep two more proofed portions while the oven bakes -> full bag of dough.
	g._move_to(WorldView.PREP_CENTER)
	g._interact()
	g._move_to(Vector2(500.0, 1000.0))
	g._world_tick()
	g._world_tick()
	check(g.proofed == [0, 1, 2], "second proofing batch ready")
	g._move_to(g.world_view.proof_center(0))
	g._interact()
	g._move_to(g.world_view.proof_center(1))
	g._interact()
	check(g.carry_dough == 4 and g.carry_total() == g.carry_cap(), "bag is full of four proofed portions")
	# Let the oven finish; the bag has no spare space for the baked loaf.
	for _i in 8:
		g._world_tick()
	check(g.baked == [0], "oven finished with a loaf while the bag is full")
	check(g.oven_timers[0] == 0, "baked oven timer is zero")
	# Walking to the baked oven swaps a proofed portion for the loaf.
	g._move_to(g.world_view.oven_center(0))
	g._interact()
	check(g.carry_dough == 3 and g.carry_bread == 1, "swap put the loaf in the bag and kept total at cap")
	check(g.carry_total() == 4, "bag size stays at the carry cap after the swap")
	check(g.baked.is_empty() and g.oven_timers[0] == 10, "oven immediately starts the next bake")
	check(g.loaves_collected == 1 and g.trays_moved == 2, "swap counts collected loaf and moved tray")
	# The loaf can be dropped at the counter while still carrying proofed dough.
	g._move_to(WorldView.COUNTER_CENTER)
	g._interact()
	check(g.display_stock == 1 and g.carry_bread == 0 and g.carry_dough == 3, "counter accepts the loaf from a mixed bag")
	g.queue_free()
	await get_tree().process_frame


func _test_display_and_selling() -> void:
	print("== bakery smoke: display and customer queue ==")
	_practice_session(22223)
	var g: Node = await _spawn(_tiny_level({"display_capacity": 2, "goal_coins": 10000}))
	g._move_to(Vector2(400.0, 1200.0))
	g.display_stock = 2
	g._sync_bread_views()
	# Queue fills to cap without a cashier and nobody serves while away.
	var earned_before: int = g.earned
	for _i in 60:
		g._world_tick()
		g._update_customers(10.0)
	check(g.queue.size() == 4, "queue fills to MAX_QUEUE")
	check(g.earned == earned_before and g.display_stock == 2, "no sales without cashier or player at counter")
	check(bool((g.queue[0] as Dictionary)["arrived"]), "front customer arrived")
	check((g.queue[0] as Dictionary)["pos"] == Vector2(840.0, 1425.0), "front customer at queue slot 0")
	check((g.queue[3] as Dictionary)["pos"] == Vector2(564.0, 1494.0), "fourth customer at queue slot 3")
	# Display capacity blocks dropping extra loaves.
	g.carry_bread = 1
	g._move_to(WorldView.COUNTER_CENTER)
	g._interact()
	check(g.display_stock == 2 and g.carry_bread == 1, "full display blocks dropping extra loaves")
	# Player standing at the counter serves the waiting queue.
	for _i in 60:
		g._world_tick()
		g._update_customers(10.0)
		if g.display_stock == 0:
			break
	check(g.display_stock == 0, "player served both displayed loaves")
	check(g.bread_sold == 2 and g.earned == earned_before + 20, "sales paid bread_value each")
	check(g.customer_served_count >= 2, "served customers counted")
	check(g.money == 30 + 20, "coins added")
	g._interact()
	check(g.display_stock == 1 and g.carry_bread == 0, "leftover carried loaf enters the freed display slot")
	check(g.bread_views.size() == 1, "display bread views match stock")
	g.queue_free()
	await get_tree().process_frame


func _test_customer_advance_walk_reset() -> void:
	print("== bakery smoke: customer walk pose resets after advancing ==")
	_practice_session(22224)
	var g: Node = await _spawn(_tiny_level())
	g._move_to(Vector2(400.0, 1200.0))
	g.display_stock = 4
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
	g.queue_free()
	await get_tree().process_frame


func _test_pads() -> void:
	print("== bakery smoke: purchase pads and upgrades ==")
	_practice_session(33333)
	var g: Node = await _spawn(_tiny_level({"starting_money": 500, "goal_coins": 10000}))
	check(g.money == 500 and g.ovens == 1 and g.proof_slots == 3, "initial tiny state")
	check(g.world_view.max_bakery_levels == 2 and g.world_view.reserved_bay_count() == 2, "two unbuilt bakery bay footprints")
	check(g.world_view.max_ovens == g.max_ovens_cap() and g.world_view.reserved_oven_count() == g.max_ovens_cap() - g.ovens, "unbuilt oven footprints")
	check(g.world_view.max_proof_slots == g.max_proof_cap() and g.world_view.reserved_proof_count() == g.max_proof_cap() - g.proof_slots, "unbuilt proof tray footprints")
	var proof_pad_base: Vector2 = g.pad_proof_pos()
	# OVEN pad.
	g._move_to(g.pad_oven_pos())
	g._interact()
	check(g.ovens == 2 and g.money == 468 and g.ovens_bought == 1, "second oven bought at the pad")
	check(g.oven_views.size() == 2, "oven view added")
	check(g.world_view.reserved_oven_count() == g.max_ovens_cap() - g.ovens, "bought oven footprint disappears")
	check(g.oven_pad_label.visible and g.oven_pad_label.text == "OVEN\n40", "oven pad shows next price")
	g._interact()
	check(g.ovens == 2 and g.money == 468, "no repeat purchase while lingering in the zone")
	g._move_to(Vector2(500.0, 1200.0))
	g._interact()
	g._move_to(g.pad_oven_pos())
	g._interact()
	check(g.ovens == 3 and g.money == 428 and g.ovens_bought == 2, "third oven bought")
	g._move_to(Vector2(500.0, 1200.0))
	g._interact()
	g._move_to(g.pad_oven_pos())
	g._interact()
	check(g.ovens == 3 and g.money == 428 and g.ovens_bought == 2, "base oven cap blocks purchase")
	check(not g.oven_pad_label.visible, "oven pad hides at current cap")
	check(g.world_view.reserved_oven_count() == 0, "all base oven footprints built")
	# PROOF pad.
	g._move_to(Vector2(500.0, 1200.0))
	g._interact()
	g._move_to(g.pad_proof_pos())
	g._interact()
	check(g.proof_slots == 4 and g.money == 388 and g.proof_bought == 1, "fourth proof tray bought at the pad")
	check(g.proof_views.size() == 4 and g.proof_timers.size() == 4, "proof tray view and timer added")
	check(not g.proof_pad_label.visible, "proof pad hides at base cap")
	check(g.world_view.reserved_proof_count() == g.max_proof_cap() - g.proof_slots, "bought proof tray footprint disappears")
	g._interact()
	check(g.proof_slots == 4 and g.money == 388, "no repeat proof purchase while lingering")
	# UPGRADE pad.
	var upgrade_before: Vector2 = g.pad_upgrade_pos()
	g._move_to(Vector2(500.0, 1200.0))
	g._interact()
	g._move_to(upgrade_before)
	g._interact()
	check(g.bakery_level == 1 and g.money == 368, "first bakery upgrade bought")
	check(g.max_ovens_cap() == 4 and g.max_proof_cap() == 5, "upgrade raises oven and proof caps")
	check(g.display_capacity() == 3 and g.carry_cap() == 3, "upgrade raises display and carry")
	check(g.world_view.reserved_bay_count() == 1, "first bakery bay footprint disappears after upgrade")
	check(g.world_view.max_ovens == g.max_ovens_cap() and g.world_view.max_proof_slots == g.max_proof_cap(), "upgrade reveals expanded future slots")
	check(g.world_view.reserved_oven_count() == g.max_ovens_cap() - g.ovens and g.world_view.reserved_proof_count() == g.max_proof_cap() - g.proof_slots, "reserved oven/proof slots follow raised caps")
	check(g.pad_proof_pos().y > proof_pad_base.y, "PROOF pad follows the expanded reserved rack after upgrade")
	check(g.pad_upgrade_pos() != upgrade_before, "upgrade pad moves to next bay footprint")
	check(g.oven_pad_label.visible and g.proof_pad_label.visible, "oven/proof pads return after expansion")
	check(g.world_view.pads.size() == 6, "six pads after upgrade")
	g._interact()
	check(g.bakery_level == 1 and g.money == 368, "no repeat upgrade while lingering")
	g._move_to(Vector2(500.0, 1200.0))
	g._interact()
	g._move_to(g.pad_upgrade_pos())
	g._interact()
	check(g.bakery_level == 2 and g.money == 338, "second bakery upgrade bought")
	check(g.display_capacity() == 4 and g.carry_cap() == 4, "second upgrade caps")
	check(g.world_view.reserved_bay_count() == 0, "second bakery bay footprint disappears after max upgrade")
	check(not g.upgrade_pad_label.visible, "upgrade pad hides when maxed")
	check(g.world_view.pads.size() == 5, "five pads after maxing expansion")
	# Buy one more oven and proof slot at the raised caps.
	g._move_to(Vector2(500.0, 1200.0))
	g._interact()
	g._move_to(g.pad_oven_pos())
	g._interact()
	check(g.ovens == 4 and g.money == 338 - 49 and g.oven_views.size() == 4, "fourth oven bought after upgrade")
	check(g.world_view.reserved_oven_count() == g.max_ovens_cap() - g.ovens, "reserved oven footprints track raised caps")
	g._move_to(Vector2(500.0, 1200.0))
	g._interact()
	var proof_pad_before: Vector2 = g.pad_proof_pos()
	g._move_to(proof_pad_before)
	g._interact()
	check(g.proof_slots == 5 and g.money == 338 - 49 - 49 and g.proof_views.size() == 5, "fifth proof tray bought after upgrade")
	check(g.world_view.reserved_proof_count() == g.max_proof_cap() - g.proof_slots, "reserved proof footprints track raised caps")
	check(g.pad_proof_pos() == proof_pad_before, "PROOF pad stays below the full rack when a tray is added")
	g.queue_free()
	await get_tree().process_frame

	# Unaffordable purchase leaves state untouched.
	_practice_session(33334)
	var g2: Node = await _spawn(_tiny_level({"starting_money": 0, "goal_coins": 10000}))
	g2._move_to(g2.pad_oven_pos())
	g2._interact()
	check(g2.ovens == 1 and g2.money == 0, "unaffordable oven rejected")
	g2._move_to(Vector2(500.0, 1200.0))
	g2._interact()
	g2._move_to(g2.pad_baker_pos())
	g2._interact()
	check(not bool(g2.workers["baker"]["hired"]) and g2.money == 0, "unaffordable baker rejected")
	g2.queue_free()
	await get_tree().process_frame


func _test_hire_helpers() -> void:
	print("== bakery smoke: baker, packer, cashier ==")
	_practice_session(44444)
	var g: Node = await _spawn(_tiny_level({"starting_money": 500, "goal_coins": 10000, "proof_ticks": 3, "bake_ticks": 2}))
	check(g.baker_cost() == 30 and g.packer_cost() == 40 and g.cashier_cost() == 40, "helper prices")
	check(g.pad_baker_pos().distance_to(WorldView.PREP_CENTER) < 300.0, "BAKER pad sits by the prep area")
	check(g.pad_packer_pos().distance_to(g.world_view.oven_center(0)) < 300.0, "PACKER pad sits by the ovens")
	# --- Baker preps trays, walks between stations, moves proofed dough to ovens.
	g._move_to(g.pad_baker_pos())
	g._interact()
	check(bool(g.workers["baker"]["hired"]) and g.money == 470, "baker hired")
	check(g.workers["baker"]["view"] != null, "baker view spawned")
	check(not g.baker_pad_label.visible, "baker pad disappears once hired")
	g._move_to(Vector2(500.0, 1200.0))
	g._interact()
	var baker_start: Vector2 = g.workers["baker"]["pos"]
	g.baker_timer = 0
	for _i in 5:
		g._update_workers(0.1)
		g._world_tick()
	check(g.workers["baker"]["pos"].distance_to(baker_start) > 20.0, "baker walks toward its task")
	check(g.workers["baker"]["view"].position.distance_to(g.workers["baker"]["pos"]) < 8.0, "baker view follows the walker")
	g.money = 470
	for _i in 250:
		g._update_workers(0.1)
		g._world_tick()
	check(g.trays_prepped > 0, "baker prepped trays automatically")
	check(g.loaves_baked > 0, "baker moved proofed trays and baked loaves")
	# Lingering / re-entering the hired pad cannot double charge.
	var money_before: int = g.money
	g._move_to(g.pad_baker_pos())
	g._interact()
	check(g.money == money_before and bool(g.workers["baker"]["hired"]), "already-hired baker is not charged again")
	# --- Packer walks to ovens and delivers baked loaves to the display baskets.
	var money_before_packer: int = g.money
	g._move_to(Vector2(500.0, 1200.0))
	g._interact()
	g._move_to(g.pad_packer_pos())
	g._interact()
	check(bool(g.workers["packer"]["hired"]) and g.workers["packer"]["view"] != null, "packer hired with view")
	check(g.money == money_before_packer - g.packer_cost(), "packer cost paid")
	check(not g.packer_pad_label.visible, "packer pad disappears once hired")
	g._move_to(Vector2(500.0, 1200.0))
	g._interact()
	var packer_start: Vector2 = g.workers["packer"]["pos"]
	g.packer_timer = 0
	for _i in 2:
		g._update_workers(0.1)
		g._world_tick()
	check(g.workers["packer"]["pos"].distance_to(packer_start) > 5.0, "packer walks toward a baked oven")
	check(g.workers["packer"]["view"].position.distance_to(g.workers["packer"]["pos"]) < 8.0, "packer view follows the walker")
	for _i in 400:
		g._update_workers(0.1)
		g._world_tick()
	check(g.display_stock > 0, "packer moved baked loaves to display")
	check(g.bread_views.size() == g.display_stock, "display views follow packer deliveries")
	check(g.loaves_collected > 0, "packer counted collected loaves")
	# --- Cashier serves the queue while the player is away.
	var money_before_cashier: int = g.money
	g._move_to(Vector2(500.0, 1200.0))
	g._interact()
	g._move_to(g.pad_cashier_pos())
	g._interact()
	check(g.cashier_hired and g.money == money_before_cashier - g.cashier_cost(), "cashier hired")
	check(g.world_view.cashier_hired, "cashier drawn behind the counter")
	check(not g.cashier_pad_label.visible, "cashier pad disappears once hired")
	g._move_to(Vector2(500.0, 1200.0))
	var earned_before: int = g.earned
	for _i in 400:
		g._update_workers(0.1)
		g._world_tick()
		g._update_customers(0.1)
		if g.earned > earned_before and g.bread_sold >= 2:
			break
	check(g.earned > earned_before, "cashier sold bread without the player")
	check(g.bread_sold > 0, "cashier counted sold loaves")
	check(g.earned == g.bread_sold * int(g.level["bread_value"]), "each served customer paid bread_value")
	g.queue_free()
	await get_tree().process_frame

	# Baker restocks dough by walking to the flour sacks when low.
	_practice_session(44445)
	var gr: Node = await _spawn(_tiny_level({"starting_money": 100, "starting_dough": 2, "goal_coins": 10000}))
	gr._move_to(gr.pad_baker_pos())
	gr._interact()
	check(bool(gr.workers["baker"]["hired"]) and gr.money == 70, "restock test baker hired")
	gr._move_to(Vector2(500.0, 1200.0))
	gr._interact()
	for _i in 80:
		gr._update_workers(0.1)
		gr._world_tick()
	check(gr.dough_batches_bought >= 1, "baker restocks dough when low")
	check(gr.money == 70 - int(gr.level["dough_bag_cost"]), "baker pays for the dough bag")
	check(gr.dough > 2, "baker refilled the dough stock")
	gr.queue_free()
	await get_tree().process_frame


func _test_helper_retarget_and_carry() -> void:
	print("== bakery smoke: helper walking, retarget and carry visuals ==")
	_practice_session(44446)
	var g: Node = await _spawn(_tiny_level({
		"starting_money": 500, "starting_ovens": 2, "starting_proof": 3,
		"proof_ticks": 2, "bake_ticks": 20, "goal_coins": 10000,
	}))
	g._move_to(WorldView.PREP_CENTER)
	g._interact()
	g._move_to(Vector2(500.0, 1000.0))
	g._world_tick()
	g._world_tick()
	check(g.proofed == [0, 1, 2], "setup proofed three trays")
	g._move_to(g.world_view.proof_center(2))
	g._interact()
	check(g.carry_dough == 1 and g.proofed == [0, 1], "player picked one proofed tray")
	g._move_to(g.pad_baker_pos())
	g._interact()
	check(bool(g.workers["baker"]["hired"]), "retarget test baker hired")
	g._move_to(Vector2(500.0, 1200.0))
	g._interact()
	for _i in 400:
		g._update_workers(0.1)
		g._world_tick()
		if str(g.workers["baker"]["state"]) == "to_oven" and int(g.workers["baker"]["slot"]) == 0:
			break
	check(str(g.workers["baker"]["state"]) == "to_oven" and int(g.workers["baker"]["slot"]) == 0, "baker picked proofed dough and chose oven 0")
	check(int(g.workers["baker"]["carry"]) == 1 and g.workers["baker"]["view"].carry_kind == "dough", "baker view shows the carried dough tray")
	var oven0_pos: Vector2 = g.world_view.oven_center(0)
	var oven1_pos: Vector2 = g.world_view.oven_center(1)
	check(g.workers["baker"]["pos"].distance_to(oven0_pos) > 100.0, "baker is still walking to oven 0")
	# Player fills the baker's chosen oven during its trip.
	g._move_to(oven0_pos)
	g._interact()
	check(g.carry_dough == 0 and int(g.oven_timers[0]) == 20, "player loaded oven 0 during the baker walk")
	for _i in 200:
		g._update_workers(0.1)
		g._world_tick()
		if g.workers["baker"]["pos"].distance_to(oven0_pos) <= 0.1:
			break
	check(g.workers["baker"]["pos"].distance_to(oven0_pos) <= 0.1, "baker reached its chosen oven")
	check(int(g.workers["baker"]["carry"]) == 1 and g.workers["baker"]["view"].carry_kind == "dough", "baker keeps carrying when chosen oven became busy")
	check(int(g.oven_timers[1]) == 0, "baker does not remotely load an unvisited oven")
	for _i in 300:
		g._update_workers(0.1)
		g._world_tick()
		if int(g.oven_timers[1]) > 0:
			break
	check(int(g.oven_timers[1]) > 0, "baker retargets and loads the other free oven")
	check(g.workers["baker"]["pos"].distance_to(oven1_pos) <= 0.2, "baker loaded oven 1 while standing at it")
	check(int(g.workers["baker"]["carry"]) == 0 and g.workers["baker"]["view"].carry_kind == "", "baker clears carry after loading oven")
	# Packer shows the loaf while carrying it and clears it at the counter.
	for _i in 200:
		g._update_workers(0.1)
		g._world_tick()
		if not g.baked.is_empty():
			break
	check(not g.baked.is_empty(), "oven baked a loaf for the packer")
	g._move_to(g.pad_packer_pos())
	g._interact()
	check(bool(g.workers["packer"]["hired"]), "carry test packer hired")
	g._move_to(Vector2(500.0, 1200.0))
	g._interact()
	var saw_loaf := false
	var saw_empty_after := false
	for _i in 400:
		g._update_workers(0.1)
		g._world_tick()
		if int(g.workers["packer"]["carry"]) > 0 and not saw_loaf:
			saw_loaf = true
			check(g.workers["packer"]["view"].carry_kind == "bread", "packer view shows the carried loaf")
		if saw_loaf and g.display_stock > 0 and int(g.workers["packer"]["carry"]) == 0:
			saw_empty_after = true
			break
	check(saw_loaf, "packer picked up a baked loaf")
	check(saw_empty_after, "packer delivered the loaf to display")
	check(g.workers["packer"]["view"].carry_kind == "", "packer clears carry after delivery")
	g.queue_free()
	await get_tree().process_frame


func _test_win_and_daily_save() -> void:
	print("== bakery smoke: win and daily save ==")
	GameSession.game_id = "bakery"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g: Node = await _spawn(_tiny_level({
		"goal_coins": 10, "bread_value": 10, "proof_ticks": 1, "bake_ticks": 1,
		"display_capacity": 1,
	}))
	g._move_to(WorldView.PREP_CENTER)
	g._interact()
	check(g.proof_timers == [1, 1, 1], "prep starts proofing on the winning run")
	g._move_to(Vector2(500.0, 1200.0))
	g._world_tick()
	check(g.proofed == [0, 1, 2], "proofed on the first tick")
	g._move_to(g.world_view.proof_center(0))
	g._interact()
	g._move_to(g.world_view.oven_center(0))
	g._interact()
	g._move_to(Vector2(500.0, 1200.0))
	g._world_tick()
	check(g.baked == [0], "baked on the first tick")
	g._move_to(g.world_view.oven_center(0))
	g._interact()
	g._move_to(WorldView.COUNTER_CENTER)
	g._interact()
	check(g.display_stock == 1, "loaf displayed at the counter")
	for _i in 40:
		g._world_tick()
		g._update_customers(10.0)
		if g.finished:
			break
	check(g.finished, "win when a customer buys and earned reaches goal")
	check(g.bread_sold == 1 and g.earned == 10, "one sale reached the goal")
	check(g.screen_fx_layer.get_child_count() > 0, "win confetti plays on the fixed screen-space layer")
	check(not g._joystick_press(Vector2(540.0, 1300.0)), "joystick disabled after winning")
	var q_before: int = g.queue.size()
	g._world_tick()
	check(g.queue.size() == q_before, "world frozen after winning")
	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(g, "win_overlay.gd"), "win overlay shown")
	var saved := SaveManager.get_daily_result("bakery", TEST_DATE)
	check(not saved.is_empty(), "bakery daily result saved")
	check(int(saved.get("goal_coins", 0)) == 10, "goal saved")
	check(int(saved.get("trays_prepped", -1)) == 3, "trays_prepped stat saved")
	check(int(saved.get("loaves_baked", -1)) == 1, "loaves_baked stat saved")
	check(int(saved.get("loaves_collected", -1)) == 1, "loaves_collected stat saved")
	check(int(saved.get("bread_sold", -1)) == 1, "bread_sold stat saved")
	check(int(saved.get("proof_slots", -1)) == 3, "proof_slots saved")
	check(int(saved.get("ovens", -1)) == 1, "ovens saved")
	check(int(saved.get("time_ms", 0)) > 0, "time saved")
	check(SaveManager.current_streak("bakery", TEST_DATE) == 1, "bakery streak is 1")
	g.queue_free()
	await get_tree().process_frame


func _test_practice_and_menu() -> void:
	print("== bakery smoke: practice + difficulty menu ==")
	GameSession.game_id = "bakery"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 12345
	GameSession.difficulty = 1
	var g: Node = await _spawn()
	var dp1 := Gen.difficulty_params(1)
	check(g.difficulty == 1, "practice difficulty 1")
	check(int(g.level["max_ovens"]) == int(dp1["max_ovens"]), "practice d1 level from generator")
	check(int(g.level["max_proof"]) == int(dp1["max_proof"]), "practice d1 proof cap from generator")
	check((g.level["bakery_upgrade_costs"] as Array).size() == 2, "practice d1 has two bakery upgrades")
	g.earned = int(g.level["goal_coins"])
	g._interact()
	check(g.finished, "practice finishes on the goal")
	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(g, "win_overlay.gd"), "practice win overlay shown")
	check(SaveManager.practice_best_time_ms("bakery") > 0, "practice best recorded")
	g.queue_free()
	await get_tree().process_frame

	SaveManager.set_difficulty_override(0)
	GameSession.game_id = "bakery"
	GameSession.mode = "daily"
	GameSession.date_string = "2001-01-02"
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g2: Node = await _spawn({}, true)
	var menu = _find_menu(g2)
	check(menu != null, "bakery scene has hamburger menu")
	if menu != null:
		check(menu.game_id == "bakery" and menu.mode == "daily", "menu wired for bakery daily")
		menu.open_drawer()
		check(menu.is_open(), "menu drawer opens")
		check(menu._options_box.get_child_count() == 7, "menu lists Default + levels 1..6")
		menu.select_level(2)
		check(SaveManager.get_difficulty_override() == 2, "menu saves difficulty override")
		check(not menu.is_open(), "menu closes after selection")
		check(GameSession.difficulty == Registry.resolve_difficulty("bakery", "daily", 2), "callback resolves bakery difficulty")
		check(GameSession.difficulty == 2, "bakery daily override level 2")
	var g3: Node = await _spawn()
	check(g3.difficulty == 2, "restarted game uses new difficulty")
	check(int(g3.level["max_ovens"]) == int(Gen.difficulty_params(2)["max_ovens"]), "restarted game has level 2 bakery")
	g2.queue_free()
	g3.queue_free()
	await get_tree().process_frame
