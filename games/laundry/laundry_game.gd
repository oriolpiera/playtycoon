extends Node2D
## Laundry Tycoon controller (movement prototype): the virtual joystick walks
## the laundry worker around a laundromat with a multi-stage chain:
##   dirty drop-off baskets (renewable) -> washer (wash timer, consumes soap)
##   -> wet laundry moved into a dryer (dry timer) -> dry laundry folded at the
##   folding table -> folded laundry dropped at the counter -> served to the
##   customer queue for coins.
## Players buy washers (MACHINE), expand the shop (EXPAND: dryer slots, washer
## cap, folded-stack capacity, carry capacity and bay art) and hire helpers:
## PICKER (dirty bags -> washers + soap restock), RUNNER (wet laundry ->
## dryers), FOLDER (dry laundry -> folding table -> counter) and CASHIER
## (serves the customer queue). The level economy (goal, prices, timers,
## upgrades) comes from LaundryGenerator.

const Gen := preload("res://games/laundry/laundry_generator.gd")
const Daily := preload("res://core/daily_seed.gd")
const WorldView := preload("res://games/laundry/laundry_world_view.gd")
const HudView := preload("res://games/laundry/laundry_hud_view.gd")
const JoystickView := preload("res://scripts/world/joystick_view.gd")
const WorkerView := preload("res://games/laundry/laundry_worker_view.gd")
const CustomerView := preload("res://games/laundry/laundry_customer_view.gd")
const BundleView := preload("res://games/laundry/laundry_bundle_view.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")
const Backdrop := preload("res://scripts/ui/arcade_backdrop.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")

const GAME_ID := "laundry"
const PLAYER_SPEED := 430.0
const JOYSTICK_RADIUS := 110.0
const JOYSTICK_DEADZONE := 0.18
const PLAY_MIN := Vector2(112.0, 440.0)
const PLAY_MAX_X := 968.0
const PLAY_MAX_Y := 1530.0
const START_POS := Vector2(500.0, 930.0)
const PAD_RADIUS := 52.0
const BAG_PICK_RADIUS := 56.0
const SOAP_STOCK_RADIUS := 64.0
const WASHER_RADIUS := 54.0
const DRYER_RADIUS := 58.0
const FOLD_RADIUS := 112.0
const COUNTER_RADIUS := 108.0
const BASKET_COUNT := 3
const DIRTY_REFILL_TICKS := 12
const CUSTOMER_SPEED := 230.0
const MAX_QUEUE := 4
const FIRST_CUSTOMER_TICKS := 4
const CUSTOMER_INTERVAL_TICKS := 8
const PLAYER_SERVE_TICKS := 4
const CUSTOMER_SPAWN_POINT := Vector2(1000.0, 1448.0)
const CAMERA_ZOOM := 1.5
const CARRY_LABEL_SIZE := Vector2(200.0, 32.0)
const CARRY_LABEL_MARGIN := 12.0
const QUEUE_SLOTS := [
	Vector2(830.0, 1435.0), Vector2(740.0, 1458.0), Vector2(650.0, 1481.0), Vector2(560.0, 1504.0),
]
const PICKER_SPEED := 360.0
const RUNNER_SPEED := 380.0
const FOLDER_SPEED := 360.0
const STATION_OFFSET := Vector2(0.0, 36.0)

var level: Dictionary = {}
var mode := "daily"
var date_string := ""
var difficulty := 4
var seed_value := 0

# Prototype simulation state.
var player_pos := START_POS
var move_dir := Vector2.ZERO
var joystick_active := false
var joystick_base := Vector2.ZERO
var joystick_knob := Vector2.ZERO
var active_touch := -1
var active_mouse := false

var money := 0
var earned := 0
var soap := 0
var laundry_level := 0
var washers := 1
var wash_timers: Array = []
var washed: Array = []
var dryers := 2
var dry_timers: Array = []
var dried: Array = []
var folded_stock := 0
var carry_dirty := 0
var carry_wet := 0
var carry_dry := 0
var carry_folded := 0
var baskets: Array = []
var items_loaded := 0
var items_washed := 0
var items_dried := 0
var items_folded := 0
var items_sold := 0
var washers_bought := 0
var soap_batches_bought := 0
var pad_machine := PadZone.new()
var pad_expand := PadZone.new()
var pad_picker := PadZone.new()
var pad_runner := PadZone.new()
var pad_folder := PadZone.new()
var pad_cashier := PadZone.new()
var basket_zones: Array = []
var queue_flow := QueueFlow.new()

# Hired helpers and customer queue.
var workers: Dictionary = {}
var picker_timer := 0
var runner_timer := 0
var folder_timer := 0
var cashier_hired := false
var queue: Array = []
var leavers: Array = []
var customer_counter := 0
var customer_served_count := 0

var start_ms := 0
var elapsed_ms := 0
var tick_accum_ms := 0.0
var finished := false
var moving := false
var walk_phase := 0.0

# Test hooks.
var level_override: Dictionary = {}
var test_skip_reload := false
var manual_sim := false

# Views.
var world_viewport: SubViewport
var world_camera: Camera2D
var world_ui: Node2D
var viewport_rect: TextureRect
var hud_view: Node2D
var world_view: Node2D
var folded_layer: Node2D
var npc_layer: Node2D
var player_root: Node2D
var player_view: Node2D
var joystick_view: Node2D
var fx_layer: Node2D
var screen_fx_layer: Node2D
var ui_layer: CanvasLayer
var time_label: Label
var progress_label: Label
var hint_label: Label
var coins_label: Label
var soap_label: Label
var level_label: Label
var dropoff_label: Label
var soap_stock_label: Label
var fold_label: Label
var counter_label: Label
var carry_label: Label
var machine_pad_label: Label
var expand_pad_label: Label
var picker_pad_label: Label
var runner_pad_label: Label
var folder_pad_label: Label
var cashier_pad_label: Label
var folded_views: Array = []


func _ready() -> void:
	_consume_session()
	_prepare_level()
	_build_scene()
	_sync_machine_views()
	_sync_basket_views()
	_sync_folded_views()
	_sync_labels()
	start_ms = Time.get_ticks_msec()
	var menu = Menu.new()
	menu.setup(GAME_ID, mode, _on_difficulty_changed)
	add_child(menu)


func _on_difficulty_changed(level_idx: int) -> void:
	GameSession.difficulty = Registry.resolve_difficulty(GAME_ID, mode, level_idx)
	if test_skip_reload:
		return
	get_tree().reload_current_scene()


func _consume_session() -> void:
	mode = GameSession.mode
	if mode == "daily":
		date_string = GameSession.date_string if GameSession.date_string != "" else Daily.today_string()
		seed_value = Daily.for_date(GAME_ID, date_string)
		difficulty = GameSession.difficulty if GameSession.difficulty > 0 else int(Gen.load_config()["daily_difficulty"])
	else:
		date_string = ""
		difficulty = maxi(1, GameSession.difficulty)
		seed_value = GameSession.seed_value if GameSession.seed_value != 0 else int(randi() & 0x7fffffff)


func _prepare_level() -> void:
	if not level_override.is_empty():
		level = level_override
	else:
		level = Gen.generate(seed_value, difficulty)
	money = int(level["starting_money"])
	earned = 0
	soap = int(level["starting_soap"])
	laundry_level = 0
	washers = int(level["starting_washers"])
	wash_timers = []
	for _i in washers:
		wash_timers.append(0)
	washed = []
	dryers = int(level["starting_dryers"])
	dry_timers = []
	for _i in dryers:
		dry_timers.append(0)
	dried = []
	folded_stock = 0
	carry_dirty = 0
	carry_wet = 0
	carry_dry = 0
	carry_folded = 0
	baskets = []
	basket_zones = []
	for _i in BASKET_COUNT:
		baskets.append({"ready": true, "timer": 0})
		basket_zones.append(PadZone.new())
	items_loaded = 0
	items_washed = 0
	items_dried = 0
	items_folded = 0
	items_sold = 0
	washers_bought = 0
	soap_batches_bought = 0
	pad_machine.reset()
	pad_expand.reset()
	pad_picker.reset()
	pad_runner.reset()
	pad_folder.reset()
	pad_cashier.reset()
	workers = {
		"picker": _new_worker_state(),
		"runner": _new_worker_state(),
		"folder": _new_worker_state(),
	}
	picker_timer = 0
	runner_timer = 0
	folder_timer = 0
	cashier_hired = false
	queue = []
	leavers = []
	queue_flow.reset(FIRST_CUSTOMER_TICKS)
	customer_counter = 0
	customer_served_count = 0
	player_pos = START_POS
	move_dir = Vector2.ZERO
	joystick_active = false
	joystick_knob = Vector2.ZERO
	active_touch = -1
	active_mouse = false
	finished = false
	moving = false
	walk_phase = 0.0
	tick_accum_ms = 0.0
	elapsed_ms = 0


func _new_worker_state() -> Dictionary:
	return {
		"hired": false, "view": null, "pos": Vector2.ZERO, "target": Vector2.ZERO,
		"has_target": false, "state": "idle", "carry": 0, "carry_kind": "",
		"slot": -1, "phase": 0.0,
	}


func _set_worker_carry(w: Dictionary, kind: String) -> void:
	w["carry_kind"] = kind
	var view = w.get("view")
	if view != null and is_instance_valid(view) and view.has_method("set_carry"):
		view.set_carry(kind)


# --- layout / economy helpers ----------------------------------------------

func laundry_upgrade_count() -> int:
	return (level["laundry_upgrade_costs"] as Array).size()


func display_capacity() -> int:
	return int(level["display_capacity"]) + laundry_level * int(level["laundry_upgrade_slots"])


func carry_total() -> int:
	return carry_dirty + carry_wet + carry_dry + carry_folded


func carry_cap() -> int:
	return int(level["carry_capacity"]) + laundry_level * int(level["laundry_upgrade_carry"])


func max_washers_cap() -> int:
	return int(level["max_washers"]) + laundry_level * int(level["laundry_upgrade_washers"])


func next_washer_cost() -> int:
	if washers >= max_washers_cap():
		return -1
	var costs: Array = level["washer_costs"]
	if washers < 0 or washers >= costs.size():
		return -1
	return int(costs[washers])


func next_expand_cost() -> int:
	var costs: Array = level["laundry_upgrade_costs"]
	if laundry_level >= costs.size():
		return -1
	return int(costs[laundry_level])


func picker_cost() -> int:
	return int(level["picker_cost"])


func runner_cost() -> int:
	return TycoonMath.round5(float(int(level["picker_cost"])) * 1.4)


func folder_cost() -> int:
	return TycoonMath.round5(float(int(level["picker_cost"])) * 1.2)


func cashier_cost() -> int:
	return int(level["cashier_cost"])


func pad_machine_pos() -> Vector2:
	return Vector2(150.0, 690.0)


## Expansion pad sits on the next facade bay footprint.
func pad_expand_pos() -> Vector2:
	return Vector2(410.0 + float(laundry_level) * 84.0, 632.0)


func pad_picker_pos() -> Vector2:
	return Vector2(150.0, 1420.0)


func pad_runner_pos() -> Vector2:
	return Vector2(940.0, 1130.0)


func pad_folder_pos() -> Vector2:
	return Vector2(520.0, 1190.0)


func pad_cashier_pos() -> Vector2:
	return Vector2(946.0, 1258.0)


func _first_free_washer() -> int:
	for i in washers:
		if int(wash_timers[i]) == 0 and not washed.has(i):
			return i
	return -1


func _first_free_dryer() -> int:
	for i in dryers:
		if int(dry_timers[i]) == 0 and not dried.has(i):
			return i
	return -1


func _first_ready_basket() -> int:
	for i in baskets.size():
		if bool((baskets[i] as Dictionary)["ready"]):
			return i
	return -1


func _washer_info() -> Array:
	var arr: Array = []
	var wash_ticks := maxi(1, int(level["wash_ticks"]))
	for i in washers:
		if washed.has(i):
			arr.append({"state": "wet", "progress": 1.0})
		elif int(wash_timers[i]) > 0:
			arr.append({"state": "washing", "progress": clampf(1.0 - float(int(wash_timers[i])) / float(wash_ticks), 0.0, 1.0)})
		else:
			arr.append({"state": "empty", "progress": 0.0})
	return arr


func _dryer_info() -> Array:
	var arr: Array = []
	var dry_ticks := maxi(1, int(level["dry_ticks"]))
	for i in dryers:
		if dried.has(i):
			arr.append({"state": "dried", "progress": 1.0})
		elif int(dry_timers[i]) > 0:
			arr.append({"state": "drying", "progress": clampf(1.0 - float(int(dry_timers[i])) / float(dry_ticks), 0.0, 1.0)})
		else:
			arr.append({"state": "empty", "progress": 0.0})
	return arr


func _basket_info() -> Array:
	var arr: Array = []
	for b in baskets:
		var ready := bool((b as Dictionary)["ready"])
		var progress := 1.0 if ready else clampf(1.0 - float(int((b as Dictionary)["timer"])) / float(DIRTY_REFILL_TICKS), 0.0, 1.0)
		arr.append({"ready": ready, "progress": progress})
	return arr


func _sync_machine_views() -> void:
	if world_view == null:
		return
	world_view.set_washer_states(_washer_info())
	world_view.set_dryer_states(_dryer_info())
	world_view.set_fold_ready(not dried.is_empty() or carry_dry > 0)


func _sync_basket_views() -> void:
	if world_view != null:
		world_view.set_baskets(_basket_info())


func _sync_folded_views() -> void:
	if folded_layer == null or world_view == null:
		return
	var shown := mini(folded_stock, 10)
	while folded_views.size() > shown:
		var bv = folded_views.pop_back()
		if bv != null and is_instance_valid(bv):
			bv.queue_free()
	while folded_views.size() < shown:
		var idx := folded_views.size()
		var bv2 = BundleView.new()
		bv2.setup("folded", 30.0)
		bv2.position = world_view.folded_slot_center(idx)
		folded_layer.add_child(bv2)
		bv2.appear()
		folded_views.append(bv2)


# --- scene / views ---------------------------------------------------------

func _build_scene() -> void:
	var backdrop = Backdrop.new()
	backdrop.frame_rect = Rect2(28.0, 248.0, 1024.0, 1580.0)
	backdrop.frame_radius = 58.0
	backdrop.progress_pill_rect = Rect2(240.0, 190.0, 600.0, 46.0)
	backdrop.z_index = -100
	add_child(backdrop)

	# The playfield is a zoomed camera view inside a SubViewport so the world
	# scrolls with the player while the frame, HUD and joystick stay fixed.
	world_viewport = SubViewport.new()
	world_viewport.size = Vector2i(int(WorldView.PLAY_RECT.size.x), int(WorldView.PLAY_RECT.size.y))
	world_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world_viewport.disable_3d = true
	add_child(world_viewport)

	world_view = WorldView.new()
	world_view.configure(laundry_level, washers, dryers, laundry_upgrade_count())
	world_viewport.add_child(world_view)

	folded_layer = Node2D.new()
	folded_layer.z_index = 4
	world_viewport.add_child(folded_layer)

	npc_layer = Node2D.new()
	npc_layer.z_index = 7
	world_viewport.add_child(npc_layer)

	player_root = Node2D.new()
	player_root.z_index = 8
	player_root.position = player_pos
	world_viewport.add_child(player_root)
	player_view = WorkerView.new()
	player_view.setup(114.0, 0)
	player_root.add_child(player_view)

	fx_layer = Node2D.new()
	fx_layer.z_index = 30
	world_viewport.add_child(fx_layer)

	world_ui = Node2D.new()
	world_ui.z_index = 35
	world_viewport.add_child(world_ui)

	world_camera = Camera2D.new()
	world_camera.zoom = Vector2(CAMERA_ZOOM, CAMERA_ZOOM)
	world_camera.position = player_pos
	# Include the worker's full drawing bounds at every playfield edge.
	world_camera.limit_left = WorldView.PLAY_RECT.position.x
	world_camera.limit_right = WorldView.PLAY_RECT.end.x
	# Leave room above the playfield for the carry label at the top edge.
	world_camera.limit_top = WorldView.PLAY_RECT.position.y - 76.0
	world_camera.limit_bottom = WorldView.PLAY_RECT.end.y + 24.0
	world_camera.position_smoothing_enabled = true
	world_camera.position_smoothing_speed = 7.0
	world_viewport.add_child(world_camera)
	world_camera.make_current()

	viewport_rect = _make_viewport_display()
	add_child(viewport_rect)

	screen_fx_layer = Node2D.new()
	screen_fx_layer.z_index = 31
	add_child(screen_fx_layer)

	joystick_view = JoystickView.new()
	joystick_view.z_index = 40
	add_child(joystick_view)
	joystick_view.set_state(false, Vector2.ZERO, Vector2.ZERO)

	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)
	hud_view = HudView.new()
	ui_layer.add_child(hud_view)

	ui_layer.add_child(Style.make_title("LAUNDRY TYCOON"))
	ui_layer.add_child(Style.make_mode("DAILY" if mode == "daily" else "PRACTICE"))
	time_label = Style.make_time("00:00")
	ui_layer.add_child(time_label)
	progress_label = Style.make_progress("")
	ui_layer.add_child(progress_label)
	hint_label = Style.make_hint("Drag to walk - DROP-OFF > WASHER > DRYER > FOLD > COUNTER")
	ui_layer.add_child(hint_label)

	coins_label = _stat_label(Vector2(64.0 + 86.0, 288.0), 226.0)
	ui_layer.add_child(coins_label)
	soap_label = _stat_label(Vector2(380.0 + 86.0, 288.0), 202.0)
	ui_layer.add_child(soap_label)
	level_label = _stat_label(Vector2(692.0 + 86.0, 288.0), 230.0)
	ui_layer.add_child(level_label)

	dropoff_label = _station_label("DROP-OFF BASKETS", Rect2(390.0, 398.0, 420.0, 28.0), Color("#ffe6a8"))
	soap_stock_label = _station_label("SOAP", Rect2(800.0, 558.0, 200.0, 28.0), Color("#bfe8ff"))
	fold_label = _station_label("FOLD TABLE", Rect2(350.0, 1296.0, 240.0, 28.0), Color("#ffe6a8"))
	counter_label = _station_label("FOLDED 0  QUEUE 0", Rect2(600.0, 1082.0, 300.0, 30.0), Color("#ffe6a8"))

	machine_pad_label = _pad_label()
	expand_pad_label = _pad_label()
	picker_pad_label = _pad_label()
	runner_pad_label = _pad_label()
	folder_pad_label = _pad_label()
	cashier_pad_label = _pad_label()

	carry_label = _station_label("", Rect2(player_pos.x - CARRY_LABEL_SIZE.x * 0.5, player_pos.y - 118.0, CARRY_LABEL_SIZE.x, CARRY_LABEL_SIZE.y), Color("#bfe8ff"))
	carry_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	carry_label.add_theme_font_size_override("font_size", 24)
	carry_label.visible = false


func _make_viewport_display() -> TextureRect:
	var view_rect := TextureRect.new()
	view_rect.texture = world_viewport.get_texture()
	view_rect.position = WorldView.PLAY_RECT.position
	view_rect.size = WorldView.PLAY_RECT.size
	view_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view_rect.stretch_mode = TextureRect.STRETCH_SCALE
	view_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	view_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform vec2 rect_size = vec2(952.0, 1180.0);
uniform float radius = 40.0;
void fragment() {
	vec2 p = UV * rect_size;
	vec2 q = abs(p - rect_size * 0.5) - (rect_size * 0.5 - vec2(radius));
	float dist = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
	float mask = 1.0 - smoothstep(-1.0, 0.0, dist);
	vec4 c = texture(TEXTURE, UV);
	COLOR = vec4(c.rgb, c.a * mask);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("rect_size", WorldView.PLAY_RECT.size)
	mat.set_shader_parameter("radius", 40.0)
	view_rect.material = mat
	return view_rect


func _stat_label(pos: Vector2, width: float) -> Label:
	var l := Ui.label("", 40, Color("#ffffff"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = pos
	l.size = Vector2(width, 84.0)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Style.HUD_OUTLINE)
	return l


func _station_label(text: String, rect: Rect2, color: Color) -> Label:
	var l := Ui.label(text, 23, color)
	l.position = rect.position
	l.size = rect.size
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Style.HUD_OUTLINE)
	world_ui.add_child(l)
	return l


func _pad_label() -> Label:
	var l := Ui.label("", 23, Color("#ffffff"))
	l.size = Vector2(140.0, 74.0)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size", 7)
	l.add_theme_color_override("font_outline_color", Style.HUD_OUTLINE)
	world_ui.add_child(l)
	return l


# --- main loop -------------------------------------------------------------

func _process(delta: float) -> void:
	if finished:
		return
	elapsed_ms = Time.get_ticks_msec() - start_ms
	time_label.text = Ui.format_time(elapsed_ms)
	if manual_sim:
		return
	world_camera.position = player_pos
	_move_player(delta)
	_update_workers(delta)
	_update_customers(delta)
	_interact()
	_animate_player(delta)
	_position_carry_label()
	tick_accum_ms += delta * 1000.0
	var tick_ms := float(int(level["tick_ms"]))
	var guard := 0
	while tick_accum_ms >= tick_ms and not finished and guard < 8:
		tick_accum_ms -= tick_ms
		_world_tick()
		guard += 1


func _move_player(delta: float) -> void:
	var offset_len := joystick_knob.length()
	if not joystick_active or offset_len < JOYSTICK_RADIUS * JOYSTICK_DEADZONE:
		moving = false
		move_dir = Vector2.ZERO
		return
	move_dir = joystick_knob / JOYSTICK_RADIUS
	moving = true
	if move_dir.y < -0.15:
		player_view.set_facing("back")
	elif move_dir.y > 0.15:
		player_view.set_facing("front")
	player_pos += move_dir * PLAYER_SPEED * delta
	player_pos.x = clampf(player_pos.x, PLAY_MIN.x, PLAY_MAX_X)
	player_pos.y = clampf(player_pos.y, PLAY_MIN.y, PLAY_MAX_Y)
	player_root.position = player_pos


func _animate_player(delta: float) -> void:
	if moving:
		walk_phase += delta * 13.0
		player_view.position = Vector2(-sin(walk_phase) * 2.0, -absf(sin(walk_phase)) * 6.0)
		player_view.rotation = sin(walk_phase) * 0.085
		player_view.scale = Vector2(1.0 + sin(walk_phase) * 0.04, 1.0 - sin(walk_phase) * 0.035)
	else:
		var k := minf(1.0, delta * 12.0)
		player_view.position = player_view.position.lerp(Vector2.ZERO, k)
		player_view.rotation = lerpf(player_view.rotation, 0.0, k)
		player_view.scale = player_view.scale.lerp(Vector2.ONE, k)


## Keep the world-space carry badge above the worker but clamped inside the
## currently visible camera area so it never clips at playfield edges.
func _position_carry_label() -> void:
	if carry_label == null or world_camera == null or world_viewport == null:
		return
	var center := world_camera.get_screen_center_position()
	var zoom := maxf(0.001, world_camera.zoom.x)
	var half := Vector2(world_viewport.size) / (2.0 * zoom)
	var view := Rect2(center - half, half * 2.0)
	var desired := player_pos + Vector2(-CARRY_LABEL_SIZE.x * 0.5, -118.0)
	var margin := Vector2(CARRY_LABEL_MARGIN, CARRY_LABEL_MARGIN)
	var min_pos := view.position + margin
	var max_pos := view.end - CARRY_LABEL_SIZE - margin
	var label_pos := Vector2(
		clampf(desired.x, min_pos.x, maxf(min_pos.x, max_pos.x)),
		clampf(desired.y, min_pos.y, maxf(min_pos.y, max_pos.y))
	)
	carry_label.position = label_pos


# --- joystick input --------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if finished:
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and not joystick_active:
			if _joystick_press(st.position):
				active_touch = st.index
		elif not st.pressed and joystick_active and st.index == active_touch:
			_joystick_release()
			active_touch = -1
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if joystick_active and sd.index == active_touch:
			_joystick_drag(sd.position)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and not joystick_active:
				if _joystick_press(mb.position):
					active_mouse = true
			elif not mb.pressed and active_mouse:
				_joystick_release()
				active_mouse = false
	elif event is InputEventMouseMotion:
		if joystick_active and active_mouse:
			_joystick_drag((event as InputEventMouseMotion).position)


func _joystick_press(pos: Vector2) -> bool:
	if finished or joystick_active:
		return false
	if pos.y < 384.0:
		return false
	joystick_active = true
	joystick_base = pos
	joystick_knob = Vector2.ZERO
	joystick_view.set_state(true, joystick_base, joystick_knob)
	return true


func _joystick_drag(pos: Vector2) -> void:
	if not joystick_active:
		return
	var offset := pos - joystick_base
	if offset.length() > JOYSTICK_RADIUS:
		offset = offset.normalized() * JOYSTICK_RADIUS
	joystick_knob = offset
	joystick_view.set_state(true, joystick_base, joystick_knob)


func _joystick_release() -> void:
	joystick_active = false
	joystick_knob = Vector2.ZERO
	move_dir = Vector2.ZERO
	moving = false
	joystick_view.set_state(false, Vector2.ZERO, Vector2.ZERO)


# --- interactions ----------------------------------------------------------

func _move_to(pos: Vector2) -> void:
	player_pos = pos
	if player_root != null:
		player_root.position = pos


func _interact() -> void:
	if finished:
		return
	# 1. Renewable drop-off baskets: pick up dirty laundry bags into carry.
	# When the carry bag is full of dirty bags and there is no soap left, a
	# basket also accepts one returned bag so the player can never be blocked
	# out of collecting finished laundry.
	var basket_entered: Array = []
	for i in baskets.size():
		var zone: PadZone = basket_zones[i]
		basket_entered.append(zone.entered(player_pos, world_view.basket_center(i), BAG_PICK_RADIUS))
	for i in baskets.size():
		if not bool(basket_entered[i]):
			continue
		if carry_total() >= carry_cap() and carry_dirty > 0 and soap <= 0:
			carry_dirty -= 1
			(baskets[i] as Dictionary)["ready"] = true
			(baskets[i] as Dictionary)["timer"] = 0
			_sync_basket_views()
			AudioManager.play("place", 1.0, -6.0)
			_float_text("BAG RETURNED", world_view.basket_center(i) + Vector2(0.0, -58.0), Color("#e0c7ff"))
			break
		if carry_total() < carry_cap() and bool((baskets[i] as Dictionary)["ready"]):
			(baskets[i] as Dictionary)["ready"] = false
			(baskets[i] as Dictionary)["timer"] = DIRTY_REFILL_TICKS
			carry_dirty += 1
			AudioManager.play("pop", 1.15, -6.0)
			_float_text("DIRTY +1", world_view.basket_center(i) + Vector2(0.0, -58.0), Color("#e0c7ff"))
			_sync_basket_views()
			break
	# 2. Soap shelf: restock a soap bag when stock is low.
	if player_pos.distance_to(WorldView.SOAP_STOCK_POINT) <= SOAP_STOCK_RADIUS \
			and soap <= int(level["soap_restock_at"]) and money >= int(level["soap_bag_cost"]):
		_restock_soap()
	# 3. Washers: load dirty bags or pick up wet laundry (with swap support).
	for i in washers:
		var wc: Vector2 = world_view.washer_center(i)
		if player_pos.distance_to(wc) > WASHER_RADIUS:
			continue
		if washed.has(i):
			if carry_total() < carry_cap():
				washed.erase(i)
				wash_timers[i] = 0
				carry_wet += 1
				if carry_dirty > 0 and soap > 0:
					carry_dirty -= 1
					soap -= 1
					wash_timers[i] = int(level["wash_ticks"])
					items_loaded += 1
					_float_text("SWAP + WASH", wc + Vector2(0.0, -64.0), Color("#9fe0ff"))
				else:
					_float_text("WET +1", wc + Vector2(0.0, -64.0), Color("#9fe0ff"))
				AudioManager.play("pop", 1.2, -6.0)
				_sync_machine_views()
				break
			elif carry_dirty > 0 and soap > 0:
				# Full bag swap: drop a dirty bag in the washer and take the wet load.
				washed.erase(i)
				carry_wet += 1
				carry_dirty -= 1
				soap -= 1
				wash_timers[i] = int(level["wash_ticks"])
				items_loaded += 1
				AudioManager.play("place", 1.05, -6.0)
				_float_text("SWAP + WASH", wc + Vector2(0.0, -64.0), Color("#9fe0ff"))
				_sync_machine_views()
				break
		elif int(wash_timers[i]) == 0 and carry_dirty > 0 and soap > 0:
			carry_dirty -= 1
			soap -= 1
			wash_timers[i] = int(level["wash_ticks"])
			items_loaded += 1
			AudioManager.play("place", 1.05, -4.0)
			Juice.dust(fx_layer, wc + Vector2(0.0, -8.0), Color("#bfe8ff"))
			_float_text("WASHING", wc + Vector2(0.0, -64.0), Color("#9fe0ff"))
			_sync_machine_views()
			break
	# 4. Dryers: pick up dry laundry or load wet laundry (with swap support).
	for i in dryers:
		var dc: Vector2 = world_view.dryer_center(i)
		if player_pos.distance_to(dc) > DRYER_RADIUS:
			continue
		if dried.has(i):
			if carry_total() < carry_cap():
				dried.erase(i)
				dry_timers[i] = 0
				carry_dry += 1
				if carry_wet > 0:
					carry_wet -= 1
					dry_timers[i] = int(level["dry_ticks"])
					_float_text("DRY + DRYING", dc + Vector2(0.0, -68.0), Color("#ffe08a"))
				else:
					_float_text("DRY +1", dc + Vector2(0.0, -68.0), Color("#ffe08a"))
				AudioManager.play("pop", 1.2, -6.0)
				_sync_machine_views()
				break
			elif carry_wet > 0:
				dried.erase(i)
				carry_dry += 1
				carry_wet -= 1
				dry_timers[i] = int(level["dry_ticks"])
				AudioManager.play("place", 1.05, -6.0)
				_float_text("SWAP + DRY", dc + Vector2(0.0, -68.0), Color("#ffe08a"))
				_sync_machine_views()
				break
		elif int(dry_timers[i]) == 0 and carry_wet > 0:
			carry_wet -= 1
			dry_timers[i] = int(level["dry_ticks"])
			AudioManager.play("place", 1.05, -4.0)
			Juice.dust(fx_layer, dc + Vector2(0.0, -8.0), Color("#ffe0a8"))
			_float_text("DRYING", dc + Vector2(0.0, -68.0), Color("#ffe08a"))
			_sync_machine_views()
			break
	# 5. Folding table: fold every carried dry item into folded laundry.
	if carry_dry > 0 and player_pos.distance_to(WorldView.FOLD_TABLE_CENTER) <= FOLD_RADIUS:
		var folded_now := carry_dry
		carry_dry = 0
		carry_folded += folded_now
		items_folded += folded_now
		AudioManager.play("place", 1.08, -4.0)
		Juice.dust(fx_layer, WorldView.FOLD_TABLE_CENTER + Vector2(0.0, -20.0), Color("#fff1c4"))
		_float_text("+%d FOLDED" % folded_now, WorldView.FOLD_TABLE_CENTER + Vector2(0.0, -76.0), Color("#ffe08a"))
		_sync_machine_views()
	# 6. Service counter: drop folded laundry into the display case.
	if carry_folded > 0 and player_pos.distance_to(WorldView.COUNTER_CENTER) <= COUNTER_RADIUS:
		var space := display_capacity() - folded_stock
		if space > 0:
			var moved := mini(carry_folded, space)
			carry_folded -= moved
			folded_stock += moved
			_sync_folded_views()
			AudioManager.play("place", 1.05, -4.0)
			Juice.dust(fx_layer, WorldView.COUNTER_CENTER + Vector2(0.0, -120.0), Color("#ffe08a"))
			_float_text("+%d COUNTER" % moved, WorldView.COUNTER_CENTER + Vector2(0.0, -180.0), Color("#bfe8ff"))
	# 7. Purchase pads: edge-triggered purchases while standing on a pad.
	if pad_machine.entered(player_pos, pad_machine_pos(), PAD_RADIUS) and next_washer_cost() >= 0:
		_try_buy_washer()
	if pad_expand.entered(player_pos, pad_expand_pos(), PAD_RADIUS) and next_expand_cost() >= 0:
		_try_expand_laundry()
	if pad_picker.entered(player_pos, pad_picker_pos(), PAD_RADIUS) \
			and not bool((workers["picker"] as Dictionary)["hired"]):
		_try_hire_picker()
	if pad_runner.entered(player_pos, pad_runner_pos(), PAD_RADIUS) \
			and not bool((workers["runner"] as Dictionary)["hired"]):
		_try_hire_runner()
	if pad_folder.entered(player_pos, pad_folder_pos(), PAD_RADIUS) \
			and not bool((workers["folder"] as Dictionary)["hired"]):
		_try_hire_folder()
	if pad_cashier.entered(player_pos, pad_cashier_pos(), PAD_RADIUS) and not cashier_hired:
		_try_hire_cashier()

	_sync_labels()
	if not finished and earned >= int(level["goal_coins"]):
		_win()


func _restock_soap() -> void:
	var cost := int(level["soap_bag_cost"])
	if money < cost:
		return
	money -= cost
	soap += int(level["soap_bag_size"])
	soap_batches_bought += 1
	AudioManager.play("place", 1.05, -5.0)
	Juice.dust(fx_layer, WorldView.SOAP_STOCK_POINT + Vector2(0.0, 16.0), Color("#bfe8ff"))
	_float_text("+%d SOAP" % int(level["soap_bag_size"]), WorldView.SOAP_STOCK_POINT + Vector2(0.0, -66.0), Color("#bfe8ff"))


func _try_buy_washer() -> void:
	var cost := next_washer_cost()
	if cost < 0:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("MAX WASHERS", pad_machine_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_machine_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	washers += 1
	wash_timers.append(0)
	washers_bought += 1
	world_view.set_laundry(laundry_level, washers, dryers, laundry_upgrade_count())
	_sync_machine_views()
	Juice.dust(fx_layer, pad_machine_pos(), Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("+1 WASHER", pad_machine_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _try_expand_laundry() -> void:
	var cost := next_expand_cost()
	if cost < 0:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("LAUNDRY MAX", pad_expand_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_expand_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	laundry_level += 1
	var added_dryers := int(level["laundry_upgrade_dryers"])
	for _i in added_dryers:
		dryers += 1
		dry_timers.append(0)
	world_view.set_laundry(laundry_level, washers, dryers, laundry_upgrade_count())
	_sync_machine_views()
	Juice.dust(fx_layer, Vector2(420.0, 600.0), Color("#ffd76a"))
	AudioManager.play("unlock", 0.9, -4.0)
	_float_text("LAUNDRY LV %d" % laundry_level, pad_expand_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _spawn_helper_worker(key: String, variant: int, pad_pos: Vector2, timer_field: String) -> void:
	var w: Dictionary = workers[key]
	w["hired"] = true
	w["state"] = "idle"
	w["has_target"] = false
	w["carry"] = 0
	w["carry_kind"] = ""
	w["slot"] = -1
	w["pos"] = pad_pos + STATION_OFFSET
	var wv = WorkerView.new()
	wv.setup(92.0, variant)
	wv.position = w["pos"]
	npc_layer.add_child(wv)
	w["view"] = wv
	wv.appear()
	match timer_field:
		"picker_timer":
			picker_timer = int(level["picker_ticks"])
		"runner_timer":
			runner_timer = int(level["runner_ticks"])
		"folder_timer":
			folder_timer = int(level["folder_ticks"])
	Juice.dust(fx_layer, w["pos"], Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)


func _try_hire_picker() -> void:
	var w: Dictionary = workers["picker"]
	if bool(w["hired"]):
		return
	var cost := picker_cost()
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_picker_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	_spawn_helper_worker("picker", 1, pad_picker_pos(), "picker_timer")
	_float_text("PICKER HIRED", pad_picker_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _try_hire_runner() -> void:
	var w: Dictionary = workers["runner"]
	if bool(w["hired"]):
		return
	var cost := runner_cost()
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_runner_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	_spawn_helper_worker("runner", 2, pad_runner_pos(), "runner_timer")
	_float_text("RUNNER HIRED", pad_runner_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _try_hire_folder() -> void:
	var w: Dictionary = workers["folder"]
	if bool(w["hired"]):
		return
	var cost := folder_cost()
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_folder_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	_spawn_helper_worker("folder", 3, pad_folder_pos(), "folder_timer")
	_float_text("FOLDER HIRED", pad_folder_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _try_hire_cashier() -> void:
	if cashier_hired:
		return
	var cost := cashier_cost()
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_cashier_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	cashier_hired = true
	world_view.set_cashier(true)
	Juice.dust(fx_layer, Vector2(750.0, 1240.0), Color("#fff1b8"))
	AudioManager.play("unlock", 1.0, -4.0)
	_float_text("CASHIER HIRED", pad_cashier_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


# --- world tick (baskets + washers + dryers + queue) -----------------------

func _world_tick() -> void:
	if finished:
		return
	# Drop-off baskets refill dirty laundry over time.
	var basket_changed := false
	for b in baskets:
		if not bool((b as Dictionary)["ready"]):
			(b as Dictionary)["timer"] = int((b as Dictionary)["timer"]) - 1
			if int((b as Dictionary)["timer"]) <= 0:
				(b as Dictionary)["timer"] = 0
				(b as Dictionary)["ready"] = true
			basket_changed = true
	if basket_changed:
		_sync_basket_views()

	# Washing machines finish their wash timer and hold wet laundry.
	var wash_changed := false
	for i in washers:
		if int(wash_timers[i]) > 0:
			wash_timers[i] = int(wash_timers[i]) - 1
			wash_changed = true
			if int(wash_timers[i]) == 0 and not washed.has(i):
				washed.append(i)
				items_washed += 1
				AudioManager.play("pop", 1.12, -12.0)
				Juice.dust(fx_layer, world_view.washer_center(i) + Vector2(0.0, -8.0), Color("#bfe8ff"))
	washed.sort()
	if wash_changed:
		_sync_machine_views()

	# Dryers finish their dry timer and hold dry laundry.
	var dry_changed := false
	for i in dryers:
		if int(dry_timers[i]) > 0:
			dry_timers[i] = int(dry_timers[i]) - 1
			dry_changed = true
			if int(dry_timers[i]) == 0 and not dried.has(i):
				dried.append(i)
				items_dried += 1
				AudioManager.play("pop", 1.18, -10.0)
				Juice.dust(fx_layer, world_view.dryer_center(i) + Vector2(0.0, -8.0), Color("#ffe08a"))
	dried.sort()
	if dry_changed:
		_sync_machine_views()

	# Helper action timers.
	if bool((workers["picker"] as Dictionary)["hired"]) and picker_timer > 0:
		picker_timer -= 1
	if bool((workers["runner"] as Dictionary)["hired"]) and runner_timer > 0:
		runner_timer -= 1
	if bool((workers["folder"] as Dictionary)["hired"]) and folder_timer > 0:
		folder_timer -= 1

	# Customers arrive at the counter until the queue is full.
	if queue_flow.tick_spawn(CUSTOMER_INTERVAL_TICKS):
		if queue.size() < MAX_QUEUE:
			_spawn_customer()
	# Serving: the cashier (or the player at the counter) sells folded laundry.
	queue_flow.tick_serve()
	var player_at_counter := player_pos.distance_to(WorldView.COUNTER_CENTER) <= COUNTER_RADIUS
	var can_serve := cashier_hired or player_at_counter
	if queue_flow.serve_ready() and can_serve and folded_stock > 0 and not queue.is_empty() \
			and bool((queue[0] as Dictionary)["arrived"]):
		_serve_customer()
		var serve_ticks := PLAYER_SERVE_TICKS if player_at_counter else int(level["cashier_ticks"])
		queue_flow.start_serve(serve_ticks)

	_sync_labels()
	if not finished and earned >= int(level["goal_coins"]):
		_win()


# --- customer queue --------------------------------------------------------

func _spawn_customer() -> void:
	var view = CustomerView.new()
	view.setup(customer_counter * 7 + 3)
	var pos := CUSTOMER_SPAWN_POINT
	view.position = pos
	view.scale = Vector2(0.95, 0.95)
	view.modulate.a = 0.0
	npc_layer.add_child(view)
	var tw = view.create_tween()
	tw.tween_property(view, "modulate:a", 1.0, 0.2)
	queue.append({"view": view, "pos": pos, "arrived": false, "bob": float(customer_counter) * 1.7})
	customer_counter += 1


func _update_customers(delta: float) -> void:
	if finished:
		return
	for i in queue.size():
		var c: Dictionary = queue[i]
		var slot := mini(i, QUEUE_SLOTS.size() - 1)
		var target: Vector2 = QUEUE_SLOTS[slot]
		var pos: Vector2 = c["pos"]
		var view = c["view"]
		if pos.distance_to(target) > 0.5:
			if bool(c["arrived"]):
				c["arrived"] = false
				if view != null and is_instance_valid(view):
					view.set_waiting(false)
			var prev_pos := pos
			pos = pos.move_toward(target, CUSTOMER_SPEED * delta)
			c["pos"] = pos
			if pos.distance_to(target) <= 0.5:
				c["pos"] = target
				c["arrived"] = true
				if view != null and is_instance_valid(view):
					view.position = target
					view.rotation = 0.0
					view.scale = Vector2(0.95, 0.95)
					view.set_waiting(true)
			elif view != null and is_instance_valid(view):
				var step_vec := pos - prev_pos
				if step_vec.y < -0.05:
					view.set_facing("back")
				elif step_vec.y > 0.05:
					view.set_facing("front")
				var phase := float(c["bob"]) + Time.get_ticks_msec() * 0.013
				view.position = pos + Vector2(-sin(phase) * 1.5, -absf(sin(phase)) * 4.5)
				view.rotation = sin(phase) * 0.075
				view.scale = Vector2(0.95 + sin(phase) * 0.035, 0.95 - sin(phase) * 0.03)
		else:
			if not bool(c["arrived"]):
				c["pos"] = target
				c["arrived"] = true
				if view != null and is_instance_valid(view):
					view.position = target
					view.rotation = 0.0
					view.scale = Vector2(0.95, 0.95)
					view.set_waiting(true)
			elif view != null and is_instance_valid(view):
				var phase2 := float(c["bob"]) + Time.get_ticks_msec() * 0.004
				view.position = target + Vector2(0.0, sin(phase2) * 1.5)
	# Served customers walk off with their folded laundry, fading at the edge.
	for i in range(leavers.size() - 1, -1, -1):
		var l: Dictionary = leavers[i]
		var lpos: Vector2 = l["pos"]
		var exit_pt: Vector2 = l.get("exit", Vector2(1110.0, 1436.0 + float(int(l["lane"]) % 4) * 22.0))
		var lv = l["view"]
		var prev_lpos := lpos
		if lpos.distance_to(exit_pt) <= CUSTOMER_SPEED * 1.15 * delta:
			lpos = exit_pt
		else:
			lpos = lpos.move_toward(exit_pt, CUSTOMER_SPEED * 1.15 * delta)
		l["pos"] = lpos
		if lv != null and is_instance_valid(lv):
			var lstep := lpos - prev_lpos
			if lstep.y < -0.05:
				lv.set_facing("back")
			elif lstep.y > 0.05:
				lv.set_facing("front")
			var phase3 := Time.get_ticks_msec() * 0.02 + float(int(l["lane"]) % 4)
			lv.position = lpos + Vector2(-sin(phase3) * 1.5, -absf(sin(phase3)) * 4.0)
			lv.rotation = sin(phase3) * 0.075
			lv.modulate.a = clampf((exit_pt.x - lpos.x) / 70.0, 0.0, 1.0)
		if lpos == exit_pt:
			if lv != null and is_instance_valid(lv):
				lv.queue_free()
			leavers.remove_at(i)


func _serve_customer() -> void:
	if queue.is_empty() or folded_stock <= 0:
		return
	var c: Dictionary = queue.pop_front()
	var view = c["view"]
	if view != null and is_instance_valid(view):
		view.set_waiting(false)
		view.set_has_laundry(true)
		var tw = view.create_tween()
		tw.tween_property(view, "scale", Vector2(1.08, 1.08), 0.10).set_ease(Tween.EASE_OUT)
		tw.tween_property(view, "scale", Vector2(0.95, 0.95), 0.14).set_ease(Tween.EASE_IN)
	leavers.append({"view": view, "pos": c["pos"], "lane": customer_served_count})
	customer_served_count += 1
	# Everyone behind the served customer advances one queue slot and must
	# arrive at the new slot before they can pay.
	for rest in queue:
		var rc: Dictionary = rest
		rc["arrived"] = false
		var rv = rc["view"]
		if rv != null and is_instance_valid(rv):
			rv.set_waiting(false)
	folded_stock -= 1
	_sync_folded_views()
	var coins := int(level["laundry_value"])
	money += coins
	earned += coins
	items_sold += 1
	AudioManager.play("box_full", 1.08, -8.0)
	_float_text("+%d" % coins, WorldView.COUNTER_CENTER + Vector2(40.0, -180.0), Color("#ffe15a"))
	_punch_label(coins_label)


# --- helper movement / automation -----------------------------------------

func _update_workers(delta: float) -> void:
	if finished:
		return
	_update_picker(delta)
	_update_runner(delta)
	_update_folder(delta)


func _move_worker(w: Dictionary, delta: float, speed: float, arrive: Callable) -> void:
	if not bool(w["has_target"]):
		return
	var view = w["view"]
	var start_pos: Vector2 = w["pos"]
	var pos: Vector2 = w["pos"]
	var target: Vector2 = w["target"]
	var step := speed * delta
	var moved := false
	var arrived := false
	if pos.distance_to(target) <= step:
		pos = target
		arrived = true
	else:
		pos = pos.move_toward(target, step)
		moved = true
	w["pos"] = pos
	if arrived:
		w["has_target"] = false
		if view != null and is_instance_valid(view):
			view.position = pos
			view.rotation = 0.0
			view.scale = Vector2.ONE
		arrive.call()
	else:
		if moved:
			w["phase"] = float(w["phase"]) + delta * 13.0
		if view != null and is_instance_valid(view):
			var step_vec := pos - start_pos
			if step_vec.y < -0.05:
				view.set_facing("back")
			elif step_vec.y > 0.05:
				view.set_facing("front")
			var phase := float(w["phase"])
			var bob := -absf(sin(phase)) * 5.0 if moved else 0.0
			var sway := -sin(phase) * 2.0 if moved else 0.0
			view.position = pos + Vector2(sway, bob)
			view.rotation = sin(phase) * 0.08 if moved else 0.0
			view.scale = Vector2(1.0 + sin(phase) * 0.04, 1.0 - sin(phase) * 0.035) if moved else Vector2.ONE


func _update_picker(delta: float) -> void:
	var w: Dictionary = workers["picker"]
	if not bool(w["hired"]):
		return
	if str(w["state"]) != "idle" and bool(w["has_target"]):
		_move_worker(w, delta, PICKER_SPEED, _picker_arrive.bind(w))
		return
	if picker_timer > 0:
		return
	_plan_picker(w)
	if bool(w["has_target"]):
		_move_worker(w, delta, PICKER_SPEED, _picker_arrive.bind(w))


func _plan_picker(w: Dictionary) -> void:
	if soap <= int(level["soap_restock_at"]) and money >= int(level["soap_bag_cost"]):
		w["state"] = "to_soap"
		w["slot"] = -1
		w["target"] = WorldView.SOAP_STOCK_POINT
		w["has_target"] = true
		return
	var free_w := _first_free_washer()
	if int(w["carry"]) > 0:
		if free_w >= 0 and soap > 0:
			w["state"] = "to_washer"
			w["slot"] = free_w
			w["target"] = world_view.washer_center(free_w)
			w["has_target"] = true
		return
	if soap > 0 and free_w >= 0:
		var bi := _first_ready_basket()
		if bi >= 0:
			w["state"] = "to_basket"
			w["slot"] = bi
			w["target"] = world_view.basket_center(bi)
			w["has_target"] = true


func _picker_arrive(w: Dictionary) -> void:
	var state := str(w["state"])
	w["state"] = "idle"
	w["has_target"] = false
	if state == "to_soap":
		if soap <= int(level["soap_restock_at"]) and money >= int(level["soap_bag_cost"]):
			_restock_soap()
			picker_timer = int(level["picker_ticks"])
	elif state == "to_basket":
		var bi := int(w["slot"])
		w["slot"] = -1
		if bi >= 0 and bi < baskets.size() and bool((baskets[bi] as Dictionary)["ready"]) and int(w["carry"]) == 0:
			(baskets[bi] as Dictionary)["ready"] = false
			(baskets[bi] as Dictionary)["timer"] = DIRTY_REFILL_TICKS
			w["carry"] = 1
			_set_worker_carry(w, "dirty")
			_sync_basket_views()
			picker_timer = int(level["picker_ticks"])
			AudioManager.play("pop", 1.15, -10.0)
	elif state == "to_washer":
		var wi := int(w["slot"])
		w["slot"] = -1
		if int(w["carry"]) > 0 and wi >= 0 and wi < washers and int(wash_timers[wi]) == 0 \
				and not washed.has(wi) and soap > 0:
			soap -= 1
			wash_timers[wi] = int(level["wash_ticks"])
			w["carry"] = 0
			_set_worker_carry(w, "")
			items_loaded += 1
			picker_timer = int(level["picker_ticks"])
			_sync_machine_views()
			AudioManager.play("place", 1.05, -10.0)
			Juice.dust(fx_layer, world_view.washer_center(wi) + Vector2(0.0, -8.0), Color("#bfe8ff"))


func _update_runner(delta: float) -> void:
	var w: Dictionary = workers["runner"]
	if not bool(w["hired"]):
		return
	if str(w["state"]) != "idle" and bool(w["has_target"]):
		_move_worker(w, delta, RUNNER_SPEED, _runner_arrive.bind(w))
		return
	if runner_timer > 0:
		return
	_plan_runner(w)
	if bool(w["has_target"]):
		_move_worker(w, delta, RUNNER_SPEED, _runner_arrive.bind(w))


func _plan_runner(w: Dictionary) -> void:
	if int(w["carry"]) > 0:
		var free_d := _first_free_dryer()
		if free_d >= 0:
			w["state"] = "to_dryer"
			w["slot"] = free_d
			w["target"] = world_view.dryer_center(free_d)
			w["has_target"] = true
		return
	if not washed.is_empty():
		var wi := int(washed[0])
		w["state"] = "to_washer"
		w["slot"] = wi
		w["target"] = world_view.washer_center(wi)
		w["has_target"] = true


func _runner_arrive(w: Dictionary) -> void:
	var state := str(w["state"])
	w["state"] = "idle"
	w["has_target"] = false
	if state == "to_washer":
		var wi := int(w["slot"])
		w["slot"] = -1
		if wi >= 0 and wi < washers and washed.has(wi) and int(w["carry"]) == 0:
			washed.erase(wi)
			wash_timers[wi] = 0
			w["carry"] = 1
			_set_worker_carry(w, "wet")
			runner_timer = int(level["runner_ticks"])
			_sync_machine_views()
			AudioManager.play("pop", 1.2, -10.0)
	elif state == "to_dryer":
		var di := int(w["slot"])
		w["slot"] = -1
		if int(w["carry"]) > 0 and di >= 0 and di < dryers and int(dry_timers[di]) == 0 \
				and not dried.has(di):
			dry_timers[di] = int(level["dry_ticks"])
			w["carry"] = 0
			_set_worker_carry(w, "")
			runner_timer = int(level["runner_ticks"])
			_sync_machine_views()
			AudioManager.play("place", 1.05, -10.0)
			Juice.dust(fx_layer, world_view.dryer_center(di) + Vector2(0.0, -8.0), Color("#ffe0a8"))


func _update_folder(delta: float) -> void:
	var w: Dictionary = workers["folder"]
	if not bool(w["hired"]):
		return
	if str(w["state"]) != "idle" and bool(w["has_target"]):
		_move_worker(w, delta, FOLDER_SPEED, _folder_arrive.bind(w))
		return
	if folder_timer > 0:
		return
	_plan_folder(w)
	if bool(w["has_target"]):
		_move_worker(w, delta, FOLDER_SPEED, _folder_arrive.bind(w))


func _plan_folder(w: Dictionary) -> void:
	if int(w["carry"]) > 0:
		if str(w["carry_kind"]) == "folded":
			if folded_stock < display_capacity():
				w["state"] = "to_counter"
				w["slot"] = -1
				w["target"] = WorldView.COUNTER_CENTER
				w["has_target"] = true
		else:
			w["state"] = "to_fold"
			w["slot"] = -1
			w["target"] = WorldView.FOLD_TABLE_CENTER
			w["has_target"] = true
		return
	if not dried.is_empty():
		var di := int(dried[0])
		w["state"] = "to_dryer"
		w["slot"] = di
		w["target"] = world_view.dryer_center(di)
		w["has_target"] = true


func _folder_arrive(w: Dictionary) -> void:
	var state := str(w["state"])
	w["state"] = "idle"
	w["has_target"] = false
	if state == "to_dryer":
		var di := int(w["slot"])
		w["slot"] = -1
		if di >= 0 and di < dryers and dried.has(di) and int(w["carry"]) == 0:
			dried.erase(di)
			dry_timers[di] = 0
			w["carry"] = 1
			_set_worker_carry(w, "dry")
			folder_timer = int(level["folder_ticks"])
			_sync_machine_views()
			AudioManager.play("pop", 1.2, -10.0)
	elif state == "to_fold":
		if int(w["carry"]) > 0 and str(w["carry_kind"]) == "dry":
			_set_worker_carry(w, "folded")
			items_folded += 1
			folder_timer = int(level["folder_ticks"])
			AudioManager.play("place", 1.08, -10.0)
			Juice.dust(fx_layer, WorldView.FOLD_TABLE_CENTER + Vector2(0.0, -20.0), Color("#fff1c4"))
			_float_text("FOLDED", WorldView.FOLD_TABLE_CENTER + Vector2(0.0, -76.0), Color("#ffe08a"))
	elif state == "to_counter":
		if int(w["carry"]) > 0 and str(w["carry_kind"]) == "folded" and folded_stock < display_capacity():
			folded_stock += 1
			w["carry"] = 0
			_set_worker_carry(w, "")
			folder_timer = int(level["folder_ticks"])
			_sync_folded_views()
			AudioManager.play("place", 1.05, -10.0)
			Juice.dust(fx_layer, WorldView.COUNTER_CENTER + Vector2(0.0, -120.0), Color("#ffe08a"))
			_float_text("+1 COUNTER", WorldView.COUNTER_CENTER + Vector2(0.0, -180.0), Color("#bfe8ff"))


# --- labels / feedback -----------------------------------------------------

func _sync_labels() -> void:
	coins_label.text = "%d" % money
	soap_label.text = "%d" % soap
	level_label.text = "LV %d/%d" % [laundry_level, laundry_upgrade_count()]
	progress_label.text = "Earned %d / %d" % [earned, int(level["goal_coins"])]
	soap_stock_label.text = "SOAP %d" % soap
	counter_label.text = "FOLDED %d  QUEUE %d" % [folded_stock, queue.size()]
	_sync_pads()
	carry_label.visible = carry_total() > 0
	if carry_total() > 0:
		var parts: Array = []
		if carry_dirty > 0:
			parts.append("B%d" % carry_dirty)
		if carry_wet > 0:
			parts.append("W%d" % carry_wet)
		if carry_dry > 0:
			parts.append("D%d" % carry_dry)
		if carry_folded > 0:
			parts.append("F%d" % carry_folded)
		carry_label.text = " ".join(parts)
	_update_hint()


func _sync_pads() -> void:
	var pads: Array = []
	var wcost := next_washer_cost()
	_sync_pad(machine_pad_label, pad_machine_pos(), wcost >= 0, "MACHINE", maxi(0, wcost), money >= wcost and wcost >= 0, pads)
	var ecost := next_expand_cost()
	_sync_pad(expand_pad_label, pad_expand_pos(), ecost >= 0, "EXPAND", maxi(0, ecost), money >= ecost and ecost >= 0, pads)
	var pcost := picker_cost()
	var p_hired := bool((workers["picker"] as Dictionary)["hired"])
	_sync_pad(picker_pad_label, pad_picker_pos(), not p_hired, "PICKER", pcost, money >= pcost, pads)
	var rcost := runner_cost()
	var r_hired := bool((workers["runner"] as Dictionary)["hired"])
	_sync_pad(runner_pad_label, pad_runner_pos(), not r_hired, "RUNNER", rcost, money >= rcost, pads)
	var fcost := folder_cost()
	var f_hired := bool((workers["folder"] as Dictionary)["hired"])
	_sync_pad(folder_pad_label, pad_folder_pos(), not f_hired, "FOLDER", fcost, money >= fcost, pads)
	var ccost := cashier_cost()
	_sync_pad(cashier_pad_label, pad_cashier_pos(), not cashier_hired, "CASHIER", ccost, money >= ccost, pads)
	world_view.set_pads(pads)


func _sync_pad(label: Label, center: Vector2, visible: bool, title: String, cost: int, affordable: bool, pads: Array) -> void:
	label.visible = visible
	if not visible:
		return
	label.position = center - Vector2(70.0, 37.0)
	label.text = "%s\n%d" % [title, cost]
	label.modulate = Color(1, 1, 1, 1) if affordable else Color(0.80, 0.85, 0.96, 1.0)
	pads.append({"id": title, "center": center, "affordable": affordable})


func _update_hint() -> void:
	var text := "Drag to walk - DROP-OFF > WASHER > DRYER > FOLD > COUNTER"
	if carry_total() >= carry_cap() and carry_dirty > 0 and soap <= 0:
		text = "Carry full - stand on a DROP-OFF basket to return a dirty bag"
	elif soap <= int(level["soap_restock_at"]) and money >= int(level["soap_bag_cost"]) \
			and not bool((workers["picker"] as Dictionary)["hired"]):
		text = "Soap is low - buy a bag at the SOAP shelf"
	elif carry_dirty > 0:
		text = "Carry dirty bags to a free WASHER (uses 1 soap)"
	elif carry_wet > 0:
		text = "Move wet laundry from your bag into a free DRYER"
	elif carry_dry > 0:
		text = "Fold dry laundry at the FOLD table"
	elif carry_folded > 0:
		text = "Drop folded laundry at the COUNTER"
	elif not dried.is_empty():
		text = "Pick dry laundry from a DRYER and fold it at FOLD"
	elif not washed.is_empty():
		text = "Move wet laundry from WASHER to a free DRYER"
	elif folded_stock > 0 and items_sold == 0:
		text = "Stand at the COUNTER to serve, or hire a CASHIER"
	elif items_sold > 0:
		text = "Keep the chain moving - hire helpers at the pads"
	else:
		var busy := false
		for t in wash_timers:
			if int(t) > 0:
				busy = true
				break
		for t in dry_timers:
			if int(t) > 0:
				busy = true
				break
		if busy:
			text = "Wash/dry running - watch progress, then FOLD"
		elif soap <= 0:
			text = "No soap left - buy a bag at the SOAP shelf"
	if laundry_level >= laundry_upgrade_count() and laundry_upgrade_count() > 0:
		text = "Laundry fully expanded - reach the goal fast"
	hint_label.text = text


func _float_text(text: String, pos: Vector2, color: Color) -> void:
	var l := Ui.label(text, 40, color)
	l.position = pos - Vector2(170.0, 22.0)
	l.size = Vector2(340.0, 46.0)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Style.HUD_OUTLINE)
	world_ui.add_child(l)
	var tw: Tween = l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position", l.position + Vector2(0.0, -72.0), 0.65).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(l, "modulate:a", 0.0, 0.65).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.chain().tween_callback(l.queue_free)


func _punch_label(label: Label) -> void:
	if label == null:
		return
	var base := Color.WHITE
	label.modulate = Color("#ffe15a")
	var tw: Tween = label.create_tween()
	tw.tween_property(label, "modulate", base, 0.28)


# --- win -------------------------------------------------------------------

func _win() -> void:
	if finished:
		return
	finished = true
	_joystick_release()
	elapsed_ms = maxi(1, Time.get_ticks_msec() - start_ms)
	time_label.text = Ui.format_time(elapsed_ms)
	AudioManager.play("win")
	Juice.confetti(screen_fx_layer)

	var lines: Array = ["%d coins earned  -  %d folded sold  -  Laundry LV %d" % [earned, items_sold, laundry_level]]
	if mode == "daily":
		var rec := SaveManager.record_daily_win(GAME_ID, date_string, {
			"time_ms": elapsed_ms,
			"goal_coins": int(level["goal_coins"]),
			"laundry_level": laundry_level,
			"washers": washers,
			"dryers": dryers,
			"items_loaded": items_loaded,
			"items_washed": items_washed,
			"items_dried": items_dried,
			"items_folded": items_folded,
			"items_sold": items_sold,
			"washers_bought": washers_bought,
			"soap_batches_bought": soap_batches_bought,
		})
		var streak_text := "Streak: %d" % int(rec["streak"])
		if bool(rec["new_best"]):
			streak_text += "  -  NEW BEST!"
		lines.append(streak_text)
	else:
		var new_best := SaveManager.record_practice(GAME_ID, elapsed_ms)
		var best_text := "Best: %s" % Ui.format_time(SaveManager.practice_best_time_ms(GAME_ID))
		if new_best:
			best_text += "  -  NEW BEST!"
		lines.append(best_text)

	await get_tree().create_timer(0.35).timeout
	var info := {
		"game_id": GAME_ID,
		"mode": mode,
		"title": "LAUNDRY COMPLETE!",
		"time_ms": elapsed_ms,
		"lines": lines,
	}
	var overlay: Control = WinOverlay.new()
	overlay.setup(info)
	ui_layer.add_child(overlay)
