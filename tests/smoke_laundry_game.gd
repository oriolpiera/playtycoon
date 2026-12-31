extends Node
## Headless end-to-end smoke test of Laundry Tycoon (movement prototype).
## Run: godot --headless --path . tests/smoke_laundry_game.tscn

const Gen := preload("res://games/laundry/laundry_generator.gd")
const WorldView := preload("res://games/laundry/laundry_world_view.gd")
const Art := preload("res://games/laundry/laundry_art.gd")
const WorkerView := preload("res://games/laundry/laundry_worker_view.gd")
const CustomerView := preload("res://games/laundry/laundry_customer_view.gd")
const Registry := preload("res://core/game_registry.gd")
const TEST_SAVE := "user://test_tycoon_progress.json"
const TEST_DATE := "2001-01-01"
const LAUNDRY_SCENE := "res://games/laundry/laundry_game.tscn"
const EXPECTED_SPRITES := [
	"laundry_worker", "laundry_worker_front",
	"laundry_worker_picker", "laundry_worker_runner", "laundry_worker_folder",
	"laundry_worker_front_picker", "laundry_worker_front_runner", "laundry_worker_front_folder",
	"laundry_customer_a", "laundry_customer_b", "laundry_customer_c",
	"laundry_customer_a_back", "laundry_customer_b_back", "laundry_customer_c_back",
	"laundry_cashier", "laundry_facade", "laundry_facade_bay",
	"laundry_basket", "laundry_soap_shelf", "laundry_washer", "laundry_dryer",
	"laundry_fold_table", "laundry_counter", "laundry_pad",
	"laundry_plant", "laundry_mop_bucket",
	"laundry_bundle_dirty", "laundry_bundle_wet", "laundry_bundle_dry", "laundry_bundle_folded",
]

var _failures := 0


func _ready() -> void:
	SaveManager.save_path = TEST_SAVE
	SaveManager.data = SaveManager._default_data()
	SaveManager.save_data()

	await _test_daily_and_joystick()
	await _test_camera_follow()
	await _test_art_and_worker_facing()
	await _test_full_chain()
	await _test_recovery_and_queue_arrival()
	await _test_pads_and_expand()
	await _test_helpers()
	await _test_win_and_daily_save()
	await _test_practice_and_menu()

	if FileAccess.file_exists(TEST_SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_SAVE))
	Engine.time_scale = 1.0

	print("smoke_laundry_game: %s" % ("OK" if _failures == 0 else "%d FAILURES" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)


func _tiny_level(over: Dictionary = {}) -> Dictionary:
	var lvl := {
		"version": 1, "game": "laundry", "seed": 1, "difficulty": 1, "tick_ms": 100,
		"starting_money": 30, "starting_washers": 1, "starting_dryers": 2,
		"starting_soap": 10, "laundry_value": 10, "soap_bag_size": 10,
		"soap_bag_cost": 8, "soap_restock_at": 2, "carry_capacity": 4,
		"wash_ticks": 3, "dry_ticks": 2, "display_capacity": 2,
		"washer_base_cost": 25, "cost_growth": 1.25, "max_washers": 2,
		"washer_costs": [25, 32, 40, 49],
		"picker_cost": 30, "picker_ticks": 2, "runner_ticks": 2,
		"folder_ticks": 2, "cashier_cost": 40, "cashier_ticks": 5,
		"laundry_upgrade_costs": [20, 30],
		"laundry_upgrade_washers": 1, "laundry_upgrade_dryers": 1,
		"laundry_upgrade_slots": 1, "laundry_upgrade_carry": 1,
		"goal_coins": 10000, "par_ticks": 100, "solution": [],
	}
	for k in over:
		lvl[k] = over[k]
	return lvl


func _spawn(override_level: Dictionary = {}, skip_reload: bool = false) -> Node:
	var scene: PackedScene = load(LAUNDRY_SCENE)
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
	GameSession.game_id = "laundry"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = seed_value
	GameSession.difficulty = 1


func _wait_for_customer(game: Node, max_ticks: int = 80) -> void:
	for _i in max_ticks:
		game._world_tick()
		game._update_customers(10.0)
		game._update_customers(10.0)
		if not game.queue.is_empty() and bool((game.queue[0] as Dictionary)["arrived"]):
			return


func _test_daily_and_joystick() -> void:
	print("== laundry smoke: daily load and joystick ==")
	GameSession.game_id = "laundry"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g: Node = await _spawn()
	check(g.difficulty == 4, "daily uses daily difficulty 4")
	check(g.mode == "daily", "daily mode")
	check(g.money == 30 and g.laundry_level == 0, "initial resources")
	check(g.washers == int(g.level["starting_washers"]) and g.wash_timers.size() == g.washers, "starting washers")
	check(g.dryers == int(g.level["starting_dryers"]) and g.dry_timers.size() == g.dryers, "starting dryers")
	check(g.soap == int(g.level["starting_soap"]), "starting soap")
	check(g.washers == 1 and g.dryers == 2 and g.soap == 10, "base laundry counts")
	check(g.folded_stock == 0 and g.carry_total() == 0, "nothing folded or carried")
	check(g.baskets.size() == 3, "three drop-off baskets")
	for b in g.baskets:
		check(bool((b as Dictionary)["ready"]), "basket starts ready")
	check(g.carry_cap() == 4, "base carry cap 4")
	check(g.display_capacity() == int(g.level["display_capacity"]), "folded capacity from level")
	check(g.max_washers_cap() == int(g.level["max_washers"]), "washer cap from level")
	check(g.player_pos == Vector2(500.0, 930.0), "player starts in the center aisle")
	check(g.world_view.laundry_level == 0, "world view level 0")
	check(g.world_camera != null and g.world_camera.zoom.x > 1.0, "playfield camera is zoomed in to reveal the world while walking")
	check(g.world_viewport != null and g.world_viewport.size == Vector2i(952, 1180), "playfield renders through a viewport camera")
	check(g.world_view.get_parent() == g.world_viewport, "world view lives inside the playfield viewport")
	check(g.hud_view != null and g.hud_view.get_parent() == g.ui_layer, "HUD stat pills are fixed on the UI layer")
	check(g.world_ui != null and g.world_ui.get_parent() == g.world_viewport, "world labels move with the playfield camera")
	check(g.counter_label.get_parent() == g.world_ui and g.machine_pad_label.get_parent() == g.world_ui, "station and pad labels live in world UI")
	check(g.world_view.max_laundry_levels == g.laundry_upgrade_count(), "future facade bays are tracked for reserved outlines")
	check(g.world_view.reserved_bay_slots() == g.laundry_upgrade_count(), "unbuilt facade bays show reserved footprints")
	check(g.screen_fx_layer != null and g.screen_fx_layer.get_parent() == g, "screen-space FX layer exists for confetti")
	check(g.world_view.washer_center(0) == WorldView.WASHER_ORIGIN, "washer center helper")
	check(g.world_view.dryer_center(0) == WorldView.DRYER_ORIGIN, "dryer center helper")
	check(g.world_view.basket_center(0) == WorldView.BASKET_POSITIONS[0], "basket center helper")
	check(g.machine_pad_label.visible and g.machine_pad_label.text == "MACHINE\n%d" % g.next_washer_cost(), "machine pad label")
	check(g.expand_pad_label.visible and g.expand_pad_label.text == "EXPAND\n%d" % g.next_expand_cost(), "expand pad label")
	check(g.picker_pad_label.text == "PICKER\n%d" % g.picker_cost(), "picker pad label")
	check(g.runner_pad_label.text == "RUNNER\n%d" % g.runner_cost(), "runner pad label")
	check(g.folder_pad_label.text == "FOLDER\n%d" % g.folder_cost(), "folder pad label")
	check(g.cashier_pad_label.text == "CASHIER\n%d" % g.cashier_cost(), "cashier pad label")
	check(g.world_view.pads.size() == 6, "six purchase pads visible")
	check(g.coins_label.text == "30" and g.soap_label.text == "10" and g.level_label.text == "LV 0/2", "HUD labels")
	check(g.counter_label.text == "FOLDED 0  QUEUE 0", "counter label")
	check(not bool(g.workers["picker"]["hired"]) and not bool(g.workers["runner"]["hired"]) \
		and not bool(g.workers["folder"]["hired"]) and not g.cashier_hired, "no helpers hired")
	check(g.hint_label.text.contains("DROP-OFF") or g.hint_label.text.contains("WASHER"), "initial hint explains the chain")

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
	# Facing: walking down shows the front, walking up shows the back, horizontal keeps facing.
	g._joystick_drag(Vector2(540.0, 1300.0 + 110.0))
	g._move_player(0.05)
	check(g.player_view.facing == "front", "walking down faces the camera")
	g._joystick_drag(Vector2(540.0, 1300.0 - 110.0))
	g._move_player(0.05)
	check(g.player_view.facing == "back", "walking up shows the back")
	g._joystick_drag(Vector2(540.0 + 110.0, 1300.0))
	g._move_player(0.05)
	check(g.player_view.facing == "back", "horizontal movement keeps the current facing")
	g._animate_player(0.05)
	check(absf(g.player_view.rotation) > 0.0001, "proc walk animation poses the player")
	g._joystick_release()
	check(not g.joystick_active and g.joystick_knob == Vector2.ZERO and not g.moving, "release resets joystick")
	g.queue_free()
	await get_tree().process_frame


func _test_camera_follow() -> void:
	print("== laundry smoke: camera follows player at edges ==")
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
	_check_carry_label_in_view(g, center_tl, bounds, zoom, "top-left")
	g._move_to(Vector2(968.0, 1530.0))
	g._process(0.016)
	await get_tree().process_frame
	var center_br: Vector2 = g.world_camera.get_screen_center_position()
	check(center_br.x > center_tl.x and center_br.y > center_tl.y, "camera pans across the laundromat")
	_check_worker_in_view(g, center_br, bounds, zoom, "bottom-right")
	_check_carry_label_in_view(g, center_br, bounds, zoom, "bottom-right")
	check(g.hud_view.position == Vector2.ZERO, "HUD pills stay fixed while the camera pans")
	g.queue_free()
	await get_tree().process_frame


func _check_carry_label_in_view(g: Node, center: Vector2, bounds: Vector2, zoom: float, edge: String) -> void:
	g._position_carry_label()
	var view_rect := Rect2(center - bounds / (2.0 * zoom), bounds / zoom)
	var label_rect := Rect2(g.carry_label.position, g.carry_label.size)
	check(view_rect.grow(0.01).encloses(label_rect),
		"carry badge stays inside view at %s edge (label=%s view=%s)" % [edge, str(label_rect), str(view_rect)])


func _check_worker_in_view(g: Node, center: Vector2, bounds: Vector2, zoom: float, edge: String) -> void:
	# Conservative full-sprite bounds (same projection as the future 3/4 art kit).
	var sprite_h := 114.0 * 1.14
	var sprite_w := sprite_h * (295.0 / 452.0)
	var feet_world: Vector2 = g.player_pos + Vector2(0.0, 114.0 * 0.46)
	var feet_screen: Vector2 = (feet_world - center) * zoom + bounds * 0.5
	var left := feet_screen.x - sprite_w * 0.5 * zoom
	var right := feet_screen.x + sprite_w * 0.5 * zoom
	var top := feet_screen.y - sprite_h * zoom
	var bottom := feet_screen.y
	check(left >= -0.01 and right <= bounds.x + 0.01 and top >= -0.01 and bottom <= bounds.y + 0.01,
		"worker fully visible at %s edge (l=%.1f r=%.1f t=%.1f b=%.1f)" % [edge, left, right, top, bottom])


func _test_art_and_worker_facing() -> void:
	print("== laundry smoke: sprite fallback and character facing ==")
	_practice_session(55556)
	Art.use_art = true
	Art.clear_cache()
	check(Art.texture("definitely_missing_laundry_sprite") == null, "missing laundry sprite falls back to vector")
	Art.use_art = false
	check(Art.texture("laundry_washer") == null, "use_art=false forces the vector fallback")
	var fallback_worker = WorkerView.new()
	fallback_worker.setup(114.0, 1)
	fallback_worker.set_facing("back")
	check(fallback_worker._art_texture() == null, "worker view uses vector fallback when use_art=false")
	var fallback_customer = CustomerView.new()
	fallback_customer.setup(3)
	fallback_customer.set_facing("back")
	check(fallback_customer._art_texture() == null, "customer view uses vector fallback when use_art=false")
	fallback_worker.free()
	fallback_customer.free()
	Art.use_art = true
	Art.clear_cache()
	check(Art.TARGET_HEIGHT.has("laundry_worker") and Art.DIR == "res://games/laundry/assets/", "sprite loader targets the laundry asset folder")
	# Asset-aware checks: the committed laundry kit exists, imports cleanly and
	# has transparent alpha corners (with a usable resolution).
	for stem in EXPECTED_SPRITES:
		check(Art.TARGET_HEIGHT.has(stem), "target height documented for %s" % stem)
		var tex: Texture2D = Art.texture(stem)
		check(tex != null, "sprite asset loads: %s" % stem)
		if tex != null:
			check(tex.get_width() >= 32 and tex.get_height() >= 32, "sprite resolution usable: %s" % stem)
		var img := Image.load_from_file(ProjectSettings.globalize_path("res://games/laundry/assets/%s.png" % stem))
		check(img != null and not img.is_empty(), "sprite PNG exists: %s" % stem)
		if img != null and not img.is_empty():
			var corners := [img.get_pixel(0, 0).a, img.get_pixel(img.get_width() - 1, 0).a, img.get_pixel(0, img.get_height() - 1).a, img.get_pixel(img.get_width() - 1, img.get_height() - 1).a]
			check(corners.max() < 0.06, "sprite corners transparent: %s (%s)" % [stem, str(corners)])
	var picker_view = WorkerView.new()
	picker_view.setup(114.0, 1)
	picker_view.set_facing("back")
	var picker_tex: Texture2D = picker_view._art_texture()
	check(picker_tex != null and picker_tex.resource_path.ends_with("laundry_worker_picker.png"), "picker back view uses the derived recolour")
	picker_view.set_facing("front")
	var picker_front_tex: Texture2D = picker_view._art_texture()
	check(picker_front_tex != null and picker_front_tex.resource_path.ends_with("laundry_worker_front_picker.png"), "picker front view uses the derived recolour")
	picker_view.free()
	var customer_probe = CustomerView.new()
	customer_probe.setup(0)
	customer_probe.art_key = "laundry_customer_c"
	customer_probe.set_facing("back")
	var customer_back_tex: Texture2D = customer_probe._art_texture()
	check(customer_back_tex != null and customer_back_tex.resource_path.ends_with("laundry_customer_c_back.png"), "customer back view uses its back sprite")
	customer_probe.free()
	var g: Node = await _spawn(_tiny_level({"starting_money": 500, "goal_coins": 100000}))
	# Hire the picker and exercise worker facing / walk pose through _move_worker.
	g._move_to(g.pad_picker_pos())
	g._interact()
	var w: Dictionary = g.workers["picker"]
	var view = w["view"]
	check(view != null and view.facing == "front", "helper starts facing the camera")
	w["has_target"] = true
	w["target"] = (w["pos"] as Vector2) + Vector2(0.0, -100.0)
	g._move_worker(w, 0.05, 100.0, Callable())
	check(view.facing == "back", "helper walking up shows the back")
	w["has_target"] = true
	w["target"] = (w["pos"] as Vector2) + Vector2(0.0, 100.0)
	g._move_worker(w, 0.05, 100.0, Callable())
	check(view.facing == "front", "helper walking down shows the front")
	w["has_target"] = true
	w["target"] = (w["pos"] as Vector2) + Vector2(100.0, 0.0)
	g._move_worker(w, 0.05, 100.0, Callable())
	check(view.facing == "front", "helper horizontal movement keeps the current facing")
	check(absf(view.rotation) > 0.0001 and not view.scale.is_equal_approx(Vector2.ONE), "helper walk animation poses the sprite")
	# Customer facing follows the vertical walk direction.
	g._spawn_customer()
	var c: Dictionary = g.queue[0]
	var cv = c["view"]
	check(cv.facing == "front", "customer starts facing the camera")
	c["pos"] = Vector2(830.0, 1600.0)
	c["arrived"] = false
	g._update_customers(0.1)
	check(cv.facing == "back", "customer walking up faces away")
	c["pos"] = Vector2(830.0, 1400.0)
	c["arrived"] = false
	g._update_customers(0.1)
	check(cv.facing == "front", "customer walking down faces the camera")
	check(absf(cv.rotation) > 0.0001, "customer walk animation poses the sprite")
	Art.use_art = true
	Art.clear_cache()
	g.queue_free()
	await get_tree().process_frame


func _test_full_chain() -> void:
	print("== laundry smoke: dirty -> wash -> dry -> fold -> sell chain ==")
	_practice_session(22222)
	var g: Node = await _spawn(_tiny_level())
	# Nothing nearby at the start.
	g._interact()
	check(g.carry_total() == 0 and g.soap == 10, "nothing happens away from stations")

	# 1. Pick a dirty bag from a renewable drop-off basket.
	g._move_to(g.world_view.basket_center(0))
	g._interact()
	check(g.carry_dirty == 1 and g.carry_total() == 1, "picked a dirty bag")
	check(not bool((g.baskets[0] as Dictionary)["ready"]), "basket empties after pickup")
	check(int((g.baskets[0] as Dictionary)["timer"]) == g.DIRTY_REFILL_TICKS, "basket starts refill timer")
	check(not bool(g.world_view.baskets_info[0]["ready"]), "world view basket synced")
	check(g.carry_label.visible and g.carry_label.text.contains("B1"), "carry badge shows dirty bag")
	check(g.hint_label.text.contains("WASHER"), "hint points to washer")
	g._interact()
	check(g.carry_dirty == 1, "lingering at empty basket does not add bags")

	# Basket refills over DIRTY_REFILL_TICKS.
	g._move_to(Vector2(500.0, 930.0))
	for _i in g.DIRTY_REFILL_TICKS - 1:
		g._world_tick()
	check(not bool((g.baskets[0] as Dictionary)["ready"]), "basket still refilling before timer")
	g._world_tick()
	check(bool((g.baskets[0] as Dictionary)["ready"]), "basket refills after timer")

	# 2. Load the washer: consumes soap, starts the wash timer.
	g._move_to(g.world_view.washer_center(0))
	g._interact()
	check(g.soap == 9 and g.carry_dirty == 0, "loading washer consumes dirty bag and soap")
	check(int(g.wash_timers[0]) == int(g.level["wash_ticks"]), "wash timer starts")
	check(g.items_loaded == 1, "items_loaded stat")
	check(str(g.world_view.washer_states[0]["state"]) == "washing", "washer shows washing state")
	check(g.hint_label.text.contains("Washing") or g.hint_label.text.contains("progress"), "hint explains timed machines")
	g._interact()
	check(g.soap == 9 and g.items_loaded == 1, "lingering at washer does not double load")

	# 3. Wait for wash timer, pick up wet laundry.
	for _i in int(g.level["wash_ticks"]) - 1:
		g._world_tick()
	check(g.washed.is_empty() and int(g.wash_timers[0]) == 1, "wash still running")
	g._world_tick()
	check(g.washed == [0] and int(g.wash_timers[0]) == 0, "wet laundry waits on washer")
	check(g.items_washed == 1, "items_washed stat")
	check(str(g.world_view.washer_states[0]["state"]) == "wet", "washer shows wet ready state")
	check(g.hint_label.text.contains("WASHER") and g.hint_label.text.contains("DRYER"), "hint points wet laundry to dryer")
	g._interact()
	check(g.washed.is_empty() and g.carry_wet == 1 and g.carry_dirty == 0, "picked wet laundry into carry")
	check(g.carry_label.text.contains("W1"), "carry badge shows wet laundry")
	check(g.hint_label.text.contains("DRYER"), "hint points to dryer")

	# 4. Load a dryer and wait for the dry timer.
	g._move_to(g.world_view.dryer_center(0))
	g._interact()
	check(g.carry_wet == 0 and int(g.dry_timers[0]) == int(g.level["dry_ticks"]), "dryer timer starts")
	check(str(g.world_view.dryer_states[0]["state"]) == "drying", "dryer shows drying state")
	for _i in int(g.level["dry_ticks"]) - 1:
		g._world_tick()
	check(g.dried.is_empty() and int(g.dry_timers[0]) == 1, "dry still running")
	g._world_tick()
	check(g.dried == [0] and int(g.dry_timers[0]) == 0, "dry laundry waits on dryer")
	check(g.items_dried == 1, "items_dried stat")
	check(str(g.world_view.dryer_states[0]["state"]) == "dried", "dryer shows dried ready state")
	check(g.hint_label.text.contains("DRYER") and g.hint_label.text.contains("FOLD"), "hint points dry laundry to fold table")
	g._interact()
	check(g.dried.is_empty() and g.carry_dry == 1, "picked dry laundry into carry")
	check(g.carry_label.text.contains("D1"), "carry badge shows dry laundry")
	check(g.hint_label.text.contains("FOLD"), "hint points to folding table")

	# 5. Fold at the folding table.
	g._move_to(WorldView.FOLD_TABLE_CENTER)
	g._interact()
	check(g.carry_dry == 0 and g.carry_folded == 1, "folded dry laundry")
	check(g.items_folded == 1, "items_folded stat")
	check(g.carry_label.text.contains("F1"), "carry badge shows folded laundry")
	check(g.hint_label.text.contains("COUNTER"), "hint points to counter")

	# 6. Drop folded laundry at the counter.
	g._move_to(WorldView.COUNTER_CENTER)
	g._interact()
	check(g.carry_folded == 0 and g.folded_stock == 1, "folded laundry stored at counter")
	check(g.counter_label.text.begins_with("FOLDED 1  QUEUE "), "counter label updates")
	check(g.hint_label.text.contains("COUNTER") and g.hint_label.text.contains("CASHIER"), "hint explains serving")

	# 7. Queue customers and serve manually at the counter.
	g._move_to(Vector2(500.0, 930.0))
	_wait_for_customer(g)
	check(g.queue.size() >= 1 and bool((g.queue[0] as Dictionary)["arrived"]), "customer arrived at queue")
	check(bool(g.queue[0]["view"].waiting), "waiting customer shows folded laundry bubble")
	var earned_before: int = g.earned
	for _i in 10:
		g._world_tick()
	check(g.earned == earned_before and g.folded_stock == 1, "no sale while player is away")
	g._move_to(WorldView.COUNTER_CENTER)
	g._world_tick()
	check(g.earned == 10 and g.money == 40 and g.items_sold == 1, "serving pays laundry_value")
	check(g.folded_stock == 0 and g.queue.size() <= g.MAX_QUEUE, "folded stock consumed")
	check(g.progress_label.text == "Earned 10 / 10000", "progress label updates")
	check(g.customer_served_count >= 1 and not g.leavers.is_empty(), "served customer walks away")

	# Washers need soap; soap shelf restocks a bag when low.
	g.soap = 0
	g.carry_dirty = 1
	g.wash_timers[0] = 0
	g.washed = []
	g._move_to(g.world_view.washer_center(0))
	g._interact()
	check(int(g.wash_timers[0]) == 0 and g.carry_dirty == 1 and g.items_loaded == 1, "washer refuses without soap")
	g.money = 8
	g._move_to(WorldView.SOAP_STOCK_POINT)
	g._interact()
	check(g.soap == 10 and g.money == 0 and g.soap_batches_bought == 1, "soap shelf restocks a bag")
	g.queue_free()
	await get_tree().process_frame


func _test_recovery_and_queue_arrival() -> void:
	print("== laundry smoke: full-carry recovery and queue arrival ==")
	_practice_session(22223)
	var g: Node = await _spawn(_tiny_level({"starting_soap": 0, "goal_coins": 10000}))
	var cap: int = g.carry_cap()
	# Deadlock setup: full carry of dirty bags, no soap and no coins, with wet
	# laundry already waiting on the washer.
	g.carry_dirty = cap
	g.carry_wet = 0
	g.carry_dry = 0
	g.carry_folded = 0
	g.soap = 0
	g.money = 0
	g.washed = [0]
	g.wash_timers[0] = 0
	g._sync_machine_views()
	g._sync_labels()
	check(g.hint_label.text.contains("DROP-OFF") and g.hint_label.text.contains("return"), "hint explains returning a dirty bag")
	check(not g.washed.is_empty(), "wet laundry waits on washer")
	g._move_to(g.world_view.washer_center(0))
	g._interact()
	check(g.carry_wet == 0 and g.carry_dirty == cap, "full bag cannot pick wet laundry before freeing space")
	# Returning one dirty bag at a drop-off basket frees a slot.
	g._move_to(g.world_view.basket_center(0))
	g._interact()
	check(g.carry_dirty == cap - 1 and g.carry_total() == cap - 1, "drop-off basket accepts one returned dirty bag")
	check(g.carry_label.text.contains("B%d" % (cap - 1)), "carry badge updates after return")
	# Collect the waiting wet load and carry on through the rest of the chain.
	g._move_to(g.world_view.washer_center(0))
	g._interact()
	check(g.carry_wet == 1 and g.washed.is_empty() and g.carry_total() == cap, "wet laundry collected after freeing a slot")
	g._move_to(g.world_view.dryer_center(0))
	g._interact()
	check(g.carry_wet == 0 and int(g.dry_timers[0]) == int(g.level["dry_ticks"]), "wet laundry loaded into dryer")
	for _i in int(g.level["dry_ticks"]):
		g._world_tick()
	g._interact()
	check(g.carry_dry == 1 and g.carry_total() == cap, "dry laundry collected while still carrying dirty bags")
	g._move_to(WorldView.FOLD_TABLE_CENTER)
	g._interact()
	check(g.carry_dry == 0 and g.carry_folded == 1, "dry laundry folded while carrying dirty bags")
	g._move_to(WorldView.COUNTER_CENTER)
	g._interact()
	check(g.folded_stock == 1 and g.carry_folded == 0, "folded laundry dropped at counter")

	# Queue arrival: customers advancing to a new slot must reach it first.
	g._move_to(Vector2(500.0, 930.0))
	_wait_for_customer(g)
	g.folded_stock = 2
	g._sync_folded_views()
	g._spawn_customer()
	for _i in 10:
		g._update_customers(10.0)
		if g.queue.size() >= 2 and bool((g.queue[1] as Dictionary)["arrived"]):
			break
	check(g.queue.size() >= 2 and bool((g.queue[1] as Dictionary)["arrived"]), "second customer arrived in slot 1")
	g._move_to(WorldView.COUNTER_CENTER)
	g._world_tick()
	check(g.customer_served_count == 1 and g.folded_stock == 1, "front customer served")
	check(g.queue.size() >= 1 and not bool((g.queue[0] as Dictionary)["arrived"]), "next customer is not arrived after advancing")
	var earned_mid: int = g.earned
	for _i in g.PLAYER_SERVE_TICKS + 1:
		g._world_tick()
	check(g.earned == earned_mid and g.customer_served_count == 1, "walking customer does not pay before reaching the counter")
	g._update_customers(10.0)
	check(bool((g.queue[0] as Dictionary)["arrived"]), "advancing customer arrives at the new slot")
	g._world_tick()
	check(g.customer_served_count == 2 and g.earned == earned_mid + 10, "second customer pays after arriving")
	g.queue_free()
	await get_tree().process_frame


func _test_pads_and_expand() -> void:
	print("== laundry smoke: MACHINE / EXPAND pads and capacities ==")
	_practice_session(33333)
	var g: Node = await _spawn(_tiny_level({"starting_money": 500}))
	check(g.money == 500, "starts with 500 coins")
	check(g.max_washers_cap() == 2 and g.display_capacity() == 2 and g.carry_cap() == 4, "base caps")
	check(g.machine_pad_label.visible and g.machine_pad_label.text == "MACHINE\n32", "machine pad label")
	check(g.expand_pad_label.visible and g.expand_pad_label.text == "EXPAND\n20", "expand pad label")
	check(g.world_view.pads.size() == 6, "six purchase pads at start")
	# Buy second washer at base cap.
	g._move_to(g.pad_machine_pos())
	g._interact()
	check(g.washers == 2 and g.wash_timers.size() == 2, "second washer bought at MACHINE pad")
	check(g.money == 468 and g.washers_bought == 1, "second washer cost 32")
	check(not g.machine_pad_label.visible, "machine pad hides at base cap")
	# Hidden MACHINE pad at cap does not react.
	g._move_to(Vector2(500.0, 930.0))
	g._interact()
	g._move_to(g.pad_machine_pos())
	g._interact()
	check(g.money == 468 and g.washers == 2 and not _has_ui_label(g, "MAX WASHERS"), "hidden machine pad stays silent")
	# First expansion.
	g._move_to(Vector2(500.0, 930.0))
	g._interact()
	var expand_pad_before: Vector2 = g.pad_expand_pos()
	g._move_to(expand_pad_before)
	g._interact()
	check(g.laundry_level == 1 and g.money == 448, "first laundry expansion bought")
	check(g.dryers == 3 and g.dry_timers.size() == 3, "expansion adds a dryer")
	check(g.max_washers_cap() == 3 and g.display_capacity() == 3 and g.carry_cap() == 5, "expansion raises caps and carry")
	check(g.world_view.laundry_level == 1 and g.world_view.dryers == 3, "world view shows expansion and extra dryer")
	check(g.world_view.reserved_bay_slots() == 1, "built facade bay disappears from the reserved footprints")
	check(g.pad_expand_pos() != expand_pad_before, "expand pad moves to the next bay footprint")
	check(g.machine_pad_label.visible and g.machine_pad_label.text == "MACHINE\n40", "machine pad returns at higher cap")
	g._interact()
	check(g.laundry_level == 1 and g.money == 448, "no repeat expansion while lingering")
	# Buy third washer.
	g._move_to(Vector2(500.0, 930.0))
	g._interact()
	g._move_to(g.pad_machine_pos())
	g._interact()
	check(g.washers == 3 and g.wash_timers.size() == 3, "third washer bought")
	check(g.money == 408 and g.washers_bought == 2, "third washer cost 40")
	check(not g.machine_pad_label.visible, "machine pad hides at expanded cap")
	# Second expansion.
	g._move_to(Vector2(500.0, 930.0))
	g._interact()
	g._move_to(g.pad_expand_pos())
	g._interact()
	check(g.laundry_level == 2 and g.money == 378, "second laundry expansion bought")
	check(g.dryers == 4 and g.dry_timers.size() == 4, "second expansion adds another dryer")
	check(g.max_washers_cap() == 4 and g.display_capacity() == 4 and g.carry_cap() == 6, "second expansion caps")
	check(g.world_view.laundry_level == 2, "world view bay art level 2")
	check(g.world_view.reserved_bay_slots() == 0, "no reserved facade bays left when fully expanded")
	check(not g.expand_pad_label.visible, "expand pad hides when maxed")
	check(g.machine_pad_label.visible and g.machine_pad_label.text == "MACHINE\n49", "machine pad returns at max cap")
	# Hidden EXPAND pad at max level does not react.
	var money_at_max: int = g.money
	g._move_to(Vector2(500.0, 930.0))
	g._interact()
	g._move_to(g.pad_expand_pos())
	g._interact()
	check(g.money == money_at_max and not _has_ui_label(g, "LAUNDRY MAX"), "hidden expand pad stays silent")
	# Buy fourth washer.
	g._move_to(Vector2(500.0, 930.0))
	g._interact()
	g._move_to(g.pad_machine_pos())
	g._interact()
	check(g.washers == 4 and g.money == 329, "fourth washer bought at total cap")
	check(not g.machine_pad_label.visible, "machine pad hides at total cap")
	# Upgraded carry fills to 6 bags from refilling baskets.
	g._move_to(g.world_view.basket_center(0))
	g._interact()
	g._move_to(g.world_view.basket_center(1))
	g._interact()
	g._move_to(g.world_view.basket_center(2))
	g._interact()
	check(g.carry_dirty == 3 and g.carry_cap() == 6, "picked three dirty bags")
	g._move_to(Vector2(500.0, 930.0))
	for _i in g.DIRTY_REFILL_TICKS:
		g._world_tick()
	g._move_to(g.world_view.basket_center(0))
	g._interact()
	check(g.carry_dirty == 4, "picked fourth dirty bag after refill")
	g._move_to(g.world_view.basket_center(1))
	g._interact()
	check(g.carry_dirty == 5, "picked fifth dirty bag after refill")
	g._move_to(g.world_view.basket_center(2))
	g._interact()
	check(g.carry_dirty == 6 and g.carry_label.text.contains("B6"), "upgraded carry holds six dirty bags")
	g._move_to(Vector2(500.0, 930.0))
	for _i in g.DIRTY_REFILL_TICKS:
		g._world_tick()
	g._move_to(g.world_view.basket_center(0))
	g._interact()
	check(g.carry_dirty == 6, "full carry cannot take more bags")
	g.queue_free()
	await get_tree().process_frame


func _test_helpers() -> void:
	print("== laundry smoke: PICKER, RUNNER, FOLDER, CASHIER ==")
	_practice_session(44444)
	var g: Node = await _spawn(_tiny_level({
		"starting_money": 500, "goal_coins": 100000, "starting_soap": 4,
		"wash_ticks": 2, "dry_ticks": 2, "display_capacity": 4,
		"picker_ticks": 1, "runner_ticks": 1, "folder_ticks": 1, "cashier_ticks": 2,
	}))
	check(g.picker_cost() == 30 and g.runner_cost() == 40 and g.folder_cost() == 35 and g.cashier_cost() == 40, "helper prices")
	# Hire all four helpers at their pads.
	g._move_to(g.pad_picker_pos())
	g._interact()
	check(bool(g.workers["picker"]["hired"]) and g.money == 470, "picker hired")
	check(g.workers["picker"]["view"] != null and not g.picker_pad_label.visible, "picker view spawned and pad hidden")
	g._move_to(Vector2(500.0, 930.0))
	g._interact()
	g._move_to(g.pad_runner_pos())
	g._interact()
	check(bool(g.workers["runner"]["hired"]) and g.money == 430, "runner hired")
	check(g.workers["runner"]["view"] != null and not g.runner_pad_label.visible, "runner view spawned and pad hidden")
	g._move_to(Vector2(500.0, 930.0))
	g._interact()
	g._move_to(g.pad_folder_pos())
	g._interact()
	check(bool(g.workers["folder"]["hired"]) and g.money == 395, "folder hired")
	check(g.workers["folder"]["view"] != null and not g.folder_pad_label.visible, "folder view spawned and pad hidden")
	g._move_to(Vector2(500.0, 930.0))
	g._interact()
	g._move_to(g.pad_cashier_pos())
	g._interact()
	check(g.cashier_hired and g.money == 355, "cashier hired")
	check(bool(g.world_view.cashier_hired) and not g.cashier_pad_label.visible, "cashier drawn behind counter and pad hidden")
	g._interact()
	check(g.money == 355, "no repeat cashier hire while lingering")
	# Park the player far from every station and let the helpers run the chain.
	g._move_to(Vector2(500.0, 930.0))
	for _i in 500:
		if g.earned > 0:
			break
		g._update_workers(5.0)
		g._update_customers(10.0)
		g._update_customers(10.0)
		g._world_tick()
	check(g.player_pos == Vector2(500.0, 930.0), "player stayed away from every station")
	check(g.items_loaded > 0, "picker loaded washers (%d)" % g.items_loaded)
	check(g.items_washed > 0, "washers washed laundry (%d)" % g.items_washed)
	check(g.items_dried > 0, "runner + dryers dried laundry (%d)" % g.items_dried)
	check(g.items_folded > 0, "folder folded laundry (%d)" % g.items_folded)
	check(g.items_sold > 0 and g.earned > 0, "cashier sold folded laundry (%d sold)" % g.items_sold)
	check(g.soap_batches_bought >= 1, "picker restocked soap automatically")
	check(g.money > 355, "earnings increased money")
	g.queue_free()
	await get_tree().process_frame


func _test_win_and_daily_save() -> void:
	print("== laundry smoke: win and daily save ==")
	GameSession.game_id = "laundry"
	GameSession.mode = "daily"
	GameSession.date_string = TEST_DATE
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g: Node = await _spawn(_tiny_level({"goal_coins": 10, "laundry_value": 10}))
	# Run one full chain manually to the first sale.
	g._move_to(g.world_view.basket_center(0))
	g._interact()
	g._move_to(g.world_view.washer_center(0))
	g._interact()
	for _i in int(g.level["wash_ticks"]):
		g._world_tick()
	g._interact()
	g._move_to(g.world_view.dryer_center(0))
	g._interact()
	for _i in int(g.level["dry_ticks"]):
		g._world_tick()
	g._interact()
	g._move_to(WorldView.FOLD_TABLE_CENTER)
	g._interact()
	g._move_to(WorldView.COUNTER_CENTER)
	g._interact()
	check(g.folded_stock == 1, "one folded item at counter before serving")
	g._move_to(Vector2(500.0, 930.0))
	_wait_for_customer(g)
	g._move_to(WorldView.COUNTER_CENTER)
	for _i in 10:
		g._world_tick()
		if g.finished:
			break
	check(g.finished, "win when counter revenue reaches the goal")
	check(g.items_sold == 1 and g.earned == 10, "one folded item sold on the winning tick")
	check(g.screen_fx_layer.get_child_count() > 0, "win confetti spawns on the fixed screen-space FX layer")
	check(not g._joystick_press(Vector2(540.0, 1300.0)), "joystick disabled after winning")
	var folded_before: int = g.folded_stock
	var queue_before: int = g.queue.size()
	g._world_tick()
	check(g.folded_stock == folded_before and g.queue.size() == queue_before, "world frozen after winning")
	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(g, "win_overlay.gd"), "win overlay shown")
	var saved := SaveManager.get_daily_result("laundry", TEST_DATE)
	check(not saved.is_empty(), "laundry daily result saved")
	check(int(saved.get("goal_coins", 0)) == 10, "goal saved")
	check(int(saved.get("laundry_level", -1)) == 0, "laundry_level stat saved")
	check(int(saved.get("washers", -1)) == 1, "washers stat saved")
	check(int(saved.get("dryers", -1)) == 2, "dryers stat saved")
	check(int(saved.get("items_loaded", -1)) == 1, "items_loaded stat saved")
	check(int(saved.get("items_washed", -1)) == 1, "items_washed stat saved")
	check(int(saved.get("items_dried", -1)) == 1, "items_dried stat saved")
	check(int(saved.get("items_folded", -1)) == 1, "items_folded stat saved")
	check(int(saved.get("items_sold", -1)) == 1, "items_sold stat saved")
	check(int(saved.get("washers_bought", -1)) == 0, "washers_bought stat saved")
	check(int(saved.get("soap_batches_bought", -1)) == 0, "soap_batches_bought stat saved")
	check(int(saved.get("time_ms", 0)) > 0, "time saved")
	check(SaveManager.current_streak("laundry", TEST_DATE) == 1, "laundry streak is 1")
	g.queue_free()
	await get_tree().process_frame


func _test_practice_and_menu() -> void:
	print("== laundry smoke: practice + difficulty menu ==")
	GameSession.game_id = "laundry"
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.seed_value = 12345
	GameSession.difficulty = 1
	var g: Node = await _spawn()
	var dp1 := Gen.difficulty_params(1)
	check(g.difficulty == 1, "practice difficulty 1")
	check(int(g.level["max_washers"]) == int(dp1["max_washers"]), "practice d1 level from generator")
	check((g.level["laundry_upgrade_costs"] as Array).size() == 2, "practice d1 has two laundry upgrades")
	g.earned = int(g.level["goal_coins"])
	g._interact()
	check(g.finished, "practice finishes on the goal")
	await get_tree().create_timer(0.7).timeout
	check(_has_overlay(g, "win_overlay.gd"), "practice win overlay shown")
	check(SaveManager.practice_best_time_ms("laundry") > 0, "practice best recorded")
	g.queue_free()
	await get_tree().process_frame

	SaveManager.set_difficulty_override(0)
	GameSession.game_id = "laundry"
	GameSession.mode = "daily"
	GameSession.date_string = "2001-01-02"
	GameSession.seed_value = 0
	GameSession.difficulty = 0
	var g2: Node = await _spawn({}, true)
	var menu = _find_menu(g2)
	check(menu != null, "laundry scene has hamburger menu")
	if menu != null:
		check(menu.game_id == "laundry" and menu.mode == "daily", "menu wired for laundry daily")
		menu.open_drawer()
		check(menu.is_open(), "menu drawer opens")
		check(menu._options_box.get_child_count() == 7, "menu lists Default + levels 1..6")
		menu.select_level(2)
		check(SaveManager.get_difficulty_override() == 2, "menu saves difficulty override")
		check(not menu.is_open(), "menu closes after selection")
		check(GameSession.difficulty == Registry.resolve_difficulty("laundry", "daily", 2), "callback resolves laundry difficulty")
		check(GameSession.difficulty == 2, "laundry daily override level 2")
	var g3: Node = await _spawn()
	check(g3.difficulty == 2, "restarted game uses new difficulty")
	check(int(g3.level["max_washers"]) == int(Gen.difficulty_params(2)["max_washers"]), "restarted game has level 2 laundry")
	g2.queue_free()
	g3.queue_free()
	await get_tree().process_frame
