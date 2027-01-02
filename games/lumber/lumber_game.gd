extends Node2D
## Lumber Tycoon controller: the virtual joystick walks the mill hand through a
## river-fed furniture chain. Catch floating logs from the flowing river, carry
## them to the sawmill intake, start circular saws that cut planks into the yard stack,
## carry planks to the chair and table benches, then serve chairs to people at
## the shop counter and tables to the trucks at the dock. Buy saws, expand the
## yard and buy machine automations (conveyor, feeder, craftbot, server,
## loader) at in-world purchase pads placed next to the action they upgrade.
##
## The UX is guided: one objective at a time appears in the step card, a gold
## marker highlights the next station and the camera frames the player together
## with the current target. Automated stages hide the dashed route line.

const Gen := preload("res://games/lumber/lumber_generator.gd")
const Rules := preload("res://games/lumber/lumber_rules.gd")
const Daily := preload("res://core/daily_seed.gd")
const Iso := preload("res://games/lumber/lumber_iso.gd")
const WorldView := preload("res://games/lumber/lumber_world_view.gd")
const HudView := preload("res://games/lumber/lumber_hud_view.gd")
const GuideView := preload("res://games/lumber/lumber_guide_view.gd")
const GuideMarker := preload("res://games/lumber/lumber_guide_marker.gd")
const JoystickView := preload("res://scripts/world/joystick_view.gd")
const WorkerView := preload("res://games/lumber/lumber_worker_view.gd")
const TruckView := preload("res://games/lumber/lumber_truck_view.gd")
const CustomerView := preload("res://games/lumber/lumber_customer_view.gd")
const RiverFlow := preload("res://games/lumber/lumber_river_flow.gd")
const MachineView := preload("res://games/lumber/lumber_machine_view.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const StuckOverlay := preload("res://scripts/ui/stuck_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")
const Backdrop := preload("res://scripts/ui/arcade_backdrop.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")

const GAME_ID := "lumber"
const PLAYER_SPEED := 430.0
const JOYSTICK_RADIUS := 110.0
const JOYSTICK_DEADZONE := 0.18
const PLAY_MIN := Vector2(112.0, 440.0)
const PLAY_MAX := Vector2(968.0, 1530.0)
const START_POS := Vector2(540.0, 1110.0)
const PAD_RADIUS := 52.0
const POND_RADIUS := 112.0
const SAWMILL_RADIUS := 112.0
const STACK_RADIUS := 104.0
const BENCH_RADIUS := 62.0
const SHOP_COUNTER_RADIUS := 110.0
const DOCK_RADIUS := 112.0
const CUSTOMER_SPEED := 235.0
const CUSTOMER_SPAWN_POINT := Vector2(112.0, 1490.0)
const FIRST_CUSTOMER_TICKS := 3
const CUSTOMER_INTERVAL_TICKS := 6
const TRUCK_SPEED := 235.0
const TRUCK_SPAWN_POINT := Vector2(1092.0, 1260.0)
const FIRST_TRUCK_TICKS := 6
const TRUCK_INTERVAL_TICKS := 10
const PLAYER_SERVE_TICKS := 4
const CONVEYOR_CARRY_CAP := 4
const CONVEYOR_TRAVEL_TICKS := 8
const PICKUP_COOLDOWN_TICKS := 2
const CATCH_RADIUS := 84.0
const CAMERA_ZOOM := 1.5
const CAMERA_ZOOM_MIN := 1.15
const GUIDE_STEPS := 9

var level: Dictionary = {}
var mode := "daily"
var date_string := ""
var difficulty := 4
var seed_value := 0

# Simulation state.
var player_pos := START_POS
var move_dir := Vector2.ZERO
var joystick_active := false
var joystick_base := Vector2.ZERO
var joystick_knob := Vector2.ZERO
var active_touch := -1
var active_mouse := false

var money := 0
var earned := 0
var pond := 0
var river_logs: Array = []
var river_timer := 0
var dam_bought := false
var log_pile := 0
var plank_stack := 0
var chairs := 0
var tables := 0
var carry_logs := 0
var carry_planks := 0
var saws := 1
var saw_timers: Array = []
var chair_timer := 0
var table_timer := 0
var yard_level := 0
var logs_gathered := 0
var logs_deposited := 0
var planks_cut := 0
var planks_picked := 0
var chairs_made := 0
var tables_made := 0
var chairs_sold := 0
var tables_sold := 0
var saws_bought := 0
var machines_bought := 0
var pickup_cd := 0

# Machine automations.
var conveyor_bought := false
var conveyor_cd := 0
var conveyor_items: Array = []
var feeder_bought := false
var feeder_cd := 0
var craftbot_bought := false
var craftbot_cd := 0
var craftbot_prefer_table := false
var loader_bought := false
var server_bought := false

var pad_conveyor := PadZone.new()
var pad_dam := PadZone.new()
var pad_saw := PadZone.new()
var pad_feeder := PadZone.new()
var pad_yard := PadZone.new()
var pad_craftbot := PadZone.new()
var pad_server := PadZone.new()
var pad_loader := PadZone.new()
var truck_flow := QueueFlow.new()
var customer_flow := QueueFlow.new()

# Truck and customer queues.
var trucks: Array = []
var leavers: Array = []
var truck_counter := 0
var truck_served_count := 0
var customers: Array = []
var customer_leavers: Array = []
var customer_counter := 0
var customer_served_count := 0

# Guided progression.
var guide_index := 0
var guide_active := true
var guide_route_visible := true
var guide_target := Vector2.ZERO

var start_ms := 0
var elapsed_ms := 0
var tick_accum_ms := 0.0
var finished := false
var stuck_shown := false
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
var river_flow: Node2D
var machine_view: Node2D
var npc_layer: Node2D
var player_root: Node2D
var player_view: Node2D
var joystick_view: Node2D
var fx_layer: Node2D
var screen_fx_layer: Node2D
var guide_marker: Node2D
var ui_layer: CanvasLayer
var guide_root: Node2D
var guide_view: Node2D
var guide_step_label: Label
var guide_title_label: Label
var guide_progress_label: Label
var time_label: Label
var progress_label: Label
var hint_label: Label
var coins_label: Label
var carry_hud_label: Label
var yard_label: Label
var pond_label: Label
var sawmill_label: Label
var stack_label: Label
var conveyor_label: Label
var shop_label: Label
var dock_label: Label
var carry_label: Label
var conveyor_pad_label: Label
var dam_pad_label: Label
var saw_pad_label: Label
var feeder_pad_label: Label
var yard_pad_label: Label
var craftbot_pad_label: Label
var server_pad_label: Label
var loader_pad_label: Label


func _ready() -> void:
	_consume_session()
	_prepare_level()
	_build_scene()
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
	pond = 0
	river_logs = []
	river_timer = 0
	dam_bought = false
	log_pile = int(level["starting_logs"])
	plank_stack = 0
	chairs = 0
	tables = 0
	carry_logs = 0
	carry_planks = 0
	saws = int(level["starting_saws"])
	saw_timers = []
	for _i in saws:
		saw_timers.append(0)
	chair_timer = 0
	table_timer = 0
	yard_level = 0
	logs_gathered = 0
	logs_deposited = 0
	planks_cut = 0
	planks_picked = 0
	chairs_made = 0
	tables_made = 0
	chairs_sold = 0
	tables_sold = 0
	saws_bought = 0
	machines_bought = 0
	pickup_cd = 0
	conveyor_bought = false
	conveyor_cd = 0
	conveyor_items = []
	feeder_bought = false
	feeder_cd = 0
	craftbot_bought = false
	craftbot_cd = 0
	craftbot_prefer_table = false
	loader_bought = false
	server_bought = false
	pad_conveyor.reset()
	pad_dam.reset()
	pad_saw.reset()
	pad_feeder.reset()
	pad_yard.reset()
	pad_craftbot.reset()
	pad_server.reset()
	pad_loader.reset()
	trucks = []
	leavers = []
	truck_flow.reset(FIRST_TRUCK_TICKS)
	truck_counter = 0
	truck_served_count = 0
	customers = []
	customer_leavers = []
	customer_flow.reset(FIRST_CUSTOMER_TICKS)
	customer_counter = 0
	customer_served_count = 0
	guide_index = 0
	guide_active = true
	guide_route_visible = true
	guide_target = WorldView.POND_CENTER
	player_pos = START_POS
	move_dir = Vector2.ZERO
	joystick_active = false
	joystick_knob = Vector2.ZERO
	active_touch = -1
	active_mouse = false
	finished = false
	stuck_shown = false
	moving = false
	walk_phase = 0.0
	tick_accum_ms = 0.0
	elapsed_ms = 0


# --- layout / economy helpers ----------------------------------------------

func yard_upgrade_count() -> int:
	return (level["yard_upgrade_costs"] as Array).size()


func max_saws_cap() -> int:
	return int(level["max_saws"]) + yard_level * int(level["yard_upgrade_saws"])


func log_capacity() -> int:
	return int(level["log_capacity"])


func pond_capacity() -> int:
	return int(level["pond_capacity"])


func plank_capacity() -> int:
	return int(level["plank_capacity"]) + yard_level * int(level["yard_upgrade_planks"])


func chair_capacity() -> int:
	return int(level["chair_capacity"]) + yard_level * int(level["yard_upgrade_chairs"])


func table_capacity() -> int:
	return int(level["table_capacity"]) + yard_level * int(level["yard_upgrade_tables"])


func carry_cap() -> int:
	return int(level["carry_capacity"]) + yard_level * int(level["yard_upgrade_carry"])


func plank_carry_cap() -> int:
	return int(level["plank_carry"]) + yard_level * int(level["yard_upgrade_plank_carry"])


func queue_cap() -> int:
	return mini(int(level["queue_capacity"]), WorldView.SHOP_QUEUE_SLOTS.size())


func next_saw_cost() -> int:
	if saws >= max_saws_cap():
		return -1
	var costs: Array = level["saw_costs"]
	if saws < 0 or saws >= costs.size():
		return -1
	return int(costs[saws])


func next_yard_cost() -> int:
	var costs: Array = level["yard_upgrade_costs"]
	if yard_level < 0 or yard_level >= costs.size():
		return -1
	return int(costs[yard_level])


func conveyor_cost() -> int:
	return Rules.conveyor_cost(level)


func feeder_cost() -> int:
	return Rules.feeder_cost(level)


func craftbot_cost() -> int:
	return Rules.craftbot_cost(level)


func loader_cost() -> int:
	return Rules.loader_cost(level)


func server_cost() -> int:
	return Rules.server_cost(level)


func dam_cost() -> int:
	return Rules.dam_cost(level)


func pad_conveyor_pos() -> Vector2:
	return Iso.iso(-6.5, 0.5)


func pad_dam_pos() -> Vector2:
	return Iso.iso(-9.0, -6.0)


func pad_saw_pos() -> Vector2:
	return Iso.iso(-5.0, -1.0)


func pad_feeder_pos() -> Vector2:
	return Iso.iso(-1.5, -5.5)


func pad_yard_pos() -> Vector2:
	return Iso.iso(6.5, -1.5)


func pad_craftbot_pos() -> Vector2:
	return Iso.iso(3.5, 5.5)


func pad_server_pos() -> Vector2:
	return Iso.iso(6.5, 8.5)


func pad_loader_pos() -> Vector2:
	return Iso.iso(11.0, 3.0)


func _first_free_saw() -> int:
	for i in saws:
		if int(saw_timers[i]) == 0:
			return i
	return -1


func _max_saw_progress() -> float:
	var best := 0.0
	var total := maxf(1.0, float(int(level["saw_ticks"])))
	for t in saw_timers:
		if int(t) > 0:
			best = maxf(best, clampf(1.0 - float(int(t)) / total, 0.0, 1.0))
		elif int(t) < 0:
			best = 1.0
	return best


# --- scene / views ---------------------------------------------------------

func _build_scene() -> void:
	var backdrop = Backdrop.new()
	backdrop.frame_rect = Rect2(28.0, 248.0, 1024.0, 1580.0)
	backdrop.frame_radius = 58.0
	backdrop.progress_pill_rect = Rect2(240.0, 190.0, 600.0, 46.0)
	backdrop.z_index = -100
	add_child(backdrop)

	world_viewport = SubViewport.new()
	world_viewport.size = Vector2i(int(WorldView.PLAY_RECT.size.x), int(WorldView.PLAY_RECT.size.y))
	world_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world_viewport.disable_3d = true
	add_child(world_viewport)

	world_view = WorldView.new()
	world_view.configure(
		yard_level, saws, max_saws_cap(),
		pond, pond_capacity(), log_pile, log_capacity(),
		plank_stack, plank_capacity(), chairs, chair_capacity(), tables, table_capacity(),
		chair_timer, table_timer, saw_timers, int(level["saw_ticks"]),
		int(level["chair_ticks"]), int(level["table_ticks"]), yard_upgrade_count())
	world_viewport.add_child(world_view)

	river_flow = RiverFlow.new()
	river_flow.z_index = 2
	world_viewport.add_child(river_flow)

	machine_view = MachineView.new()
	machine_view.z_index = 4
	world_viewport.add_child(machine_view)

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

	guide_marker = GuideMarker.new()
	guide_marker.z_index = 20
	world_viewport.add_child(guide_marker)

	fx_layer = Node2D.new()
	fx_layer.z_index = 30
	world_viewport.add_child(fx_layer)

	world_ui = Node2D.new()
	world_ui.z_index = 35
	world_viewport.add_child(world_ui)

	world_camera = Camera2D.new()
	world_camera.zoom = Vector2(CAMERA_ZOOM, CAMERA_ZOOM)
	world_camera.position = player_pos
	world_camera.limit_left = WorldView.PLAY_RECT.position.x
	world_camera.limit_right = WorldView.PLAY_RECT.end.x
	world_camera.limit_top = WorldView.PLAY_RECT.position.y - 30.0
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

	ui_layer.add_child(Style.make_title("LUMBER TYCOON"))
	ui_layer.add_child(Style.make_mode("DAILY" if mode == "daily" else "PRACTICE"))
	time_label = Style.make_time("00:00")
	ui_layer.add_child(time_label)
	progress_label = Style.make_progress("")
	ui_layer.add_child(progress_label)
	hint_label = Style.make_hint("Drag to walk - follow the gold marker and the step card")
	ui_layer.add_child(hint_label)

	coins_label = _stat_label(Vector2(64.0 + 86.0, 288.0), 226.0)
	ui_layer.add_child(coins_label)
	carry_hud_label = _stat_label(Vector2(380.0 + 86.0, 288.0), 202.0, 34)
	ui_layer.add_child(carry_hud_label)
	yard_label = _stat_label(Vector2(692.0 + 86.0, 288.0), 230.0)
	ui_layer.add_child(yard_label)

	guide_root = Node2D.new()
	guide_root.z_index = 5
	ui_layer.add_child(guide_root)
	guide_view = GuideView.new()
	guide_root.add_child(guide_view)
	var gr: Rect2 = GuideView.GUIDE_RECT
	guide_step_label = _guide_label(Vector2(gr.position.x + 122.0, gr.position.y + 12.0), Vector2(548.0, 26.0), 21, Color("#ffe27a"))
	guide_root.add_child(guide_step_label)
	guide_title_label = _guide_label(Vector2(gr.position.x + 122.0, gr.position.y + 35.0), Vector2(574.0, 36.0), 26, Color("#ffffff"))
	guide_root.add_child(guide_title_label)
	guide_progress_label = _guide_label(Vector2(gr.position.x + 122.0, gr.position.y + 66.0), Vector2(574.0, 28.0), 22, Color("#cfe3ff"))
	guide_root.add_child(guide_progress_label)

	pond_label = _station_label("RIVER LOGS 0", Rect2(480.0, 580.0, 200.0, 26.0), Color("#d6f1ff"))
	sawmill_label = _station_label("INTAKE 0/10  SAWS 1", Rect2(390.0, 900.0, 300.0, 24.0), Color("#ffe6a8"))
	stack_label = _station_label("STACK 0/6", Rect2(706.0, 690.0, 244.0, 26.0), Color("#ffe6a8"))
	conveyor_label = _station_label("CONVEYOR 0/4", Rect2(125.0, 760.0, 230.0, 26.0), Color("#d6f1ff"))
	conveyor_label.visible = false
	shop_label = _station_label("SHOP 0/4  PEOPLE 0", Rect2(110.0, 1372.0, 235.0, 26.0), Color("#ffe6a8"))
	dock_label = _station_label("DOCK 0/4  TRUCKS 0", Rect2(600.0, 1198.0, 310.0, 26.0), Color("#ffe6a8"))

	conveyor_pad_label = _pad_label()
	dam_pad_label = _pad_label()
	saw_pad_label = _pad_label()
	feeder_pad_label = _pad_label()
	yard_pad_label = _pad_label()
	craftbot_pad_label = _pad_label()
	server_pad_label = _pad_label()
	loader_pad_label = _pad_label()

	carry_label = _station_label("", Rect2(player_pos.x - 90.0, player_pos.y - 130.0, 220.0, 32.0), Color("#ffe15a"))
	carry_label.add_theme_font_size_override("font_size", 28)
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


func _stat_label(pos: Vector2, width: float, font_size: int = 40) -> Label:
	var l := Ui.label("", font_size, Color("#ffffff"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = pos
	l.size = Vector2(width, 84.0)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Style.HUD_OUTLINE)
	return l


func _guide_label(pos: Vector2, label_size: Vector2, font_size: int, color: Color) -> Label:
	var l := Ui.label("", font_size, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = pos
	l.size = label_size
	l.add_theme_constant_override("outline_size", 5)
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
	var l := Ui.label("", 21, Color("#ffffff"))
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
	_move_player(delta)
	_update_queues(delta)
	_interact()
	_update_camera(delta)
	_animate_player(delta)
	_sync_guide_marker()
	carry_label.position = _clamped_carry_label_pos()
	tick_accum_ms += delta * 1000.0
	var tick_ms := float(int(level["tick_ms"]))
	var guard := 0
	while tick_accum_ms >= tick_ms and not finished and guard < 8:
		tick_accum_ms -= tick_ms
		_world_tick()
		guard += 1
	if river_flow != null:
		var frac := clampf(tick_accum_ms / maxf(1.0, tick_ms), 0.0, 1.0)
		river_flow.set_flow(_river_log_progresses(frac), dam_bought, pond, pond_capacity())


func _update_camera(delta: float) -> void:
	if world_camera == null:
		return
	var focus := player_pos
	var desired_zoom := CAMERA_ZOOM
	if guide_route_visible and guide_target != Vector2.ZERO:
		var dist := player_pos.distance_to(guide_target)
		if dist > 220.0:
			focus = player_pos.lerp(guide_target, 0.36)
			desired_zoom = clampf(CAMERA_ZOOM * 320.0 / maxf(dist, 320.0), CAMERA_ZOOM_MIN, CAMERA_ZOOM)
	world_camera.position = focus
	var z := world_camera.zoom.x
	z = lerpf(z, desired_zoom, clampf(delta * 4.0, 0.0, 1.0))
	world_camera.zoom = Vector2(z, z)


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
	player_pos.x = clampf(player_pos.x, PLAY_MIN.x, PLAY_MAX.x)
	player_pos.y = clampf(player_pos.y, PLAY_MIN.y, PLAY_MAX.y)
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


func _clamped_carry_label_pos() -> Vector2:
	var target := player_root.position + Vector2(-110.0, -130.0)
	if world_camera == null or world_viewport == null or carry_label == null:
		return target
	var zoom := maxf(0.001, world_camera.zoom.x)
	var half_view := Vector2(world_viewport.size) * 0.5 / zoom
	var center := world_camera.get_screen_center_position()
	var view := Rect2(center - half_view, half_view * 2.0)
	var margin := 6.0
	var label_size := carry_label.size
	target.x = clampf(target.x, view.position.x + margin, maxf(view.position.x + margin, view.end.x - label_size.x - margin))
	target.y = clampf(target.y, view.position.y + margin, maxf(view.position.y + margin, view.end.y - label_size.y - margin))
	return target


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


# --- interactions -----------------------------------------------------------

func _move_to(pos: Vector2) -> void:
	player_pos = pos
	if player_root != null:
		player_root.position = pos


func _interact() -> void:
	if finished:
		return
	# 1. Catch a floating river log (or pick one from the dam pond).
	_try_catch_river_log()
	# 2. Sawmill: drop carried logs into the intake.
	if player_pos.distance_to(WorldView.SAWMILL_CENTER) <= SAWMILL_RADIUS and carry_logs > 0:
		var log_space := log_capacity() - log_pile
		if log_space > 0:
			var dropped := mini(carry_logs, log_space)
			carry_logs -= dropped
			log_pile += dropped
			logs_deposited += dropped
			AudioManager.play("place", 1.10, -8.0)
			_float_text("+%d INTAKE" % dropped, WorldView.SAWMILL_DROP_POINT + Vector2(0.0, -74.0), Color("#ffd9a0"))
	# 3. Yard stack: pick planks into the plank carry.
	if player_pos.distance_to(WorldView.STACK_CENTER) <= STACK_RADIUS \
			and plank_stack > 0 and carry_planks < plank_carry_cap() and pickup_cd == 0:
		plank_stack -= 1
		carry_planks += 1
		planks_picked += 1
		pickup_cd = PICKUP_COOLDOWN_TICKS
		AudioManager.play("pop", 1.22, -8.0)
		_float_text("+1 PLANK", WorldView.STACK_CENTER + Vector2(0.0, 40.0), Color("#ffe08a"))
	# 4. Chair bench: load one carried plank to start a chair.
	if player_pos.distance_to(WorldView.CHAIR_BENCH_POS) <= BENCH_RADIUS \
			and carry_planks >= 1 and chair_timer == 0:
		carry_planks -= 1
		chair_timer = int(level["chair_ticks"])
		AudioManager.play("place", 1.04, -8.0)
		Juice.dust(fx_layer, WorldView.CHAIR_BENCH_POS + Vector2(0.0, -20.0), Color("#fff1c4"))
		_float_text("CRAFTING CHAIR", WorldView.CHAIR_BENCH_POS + Vector2(0.0, -74.0), Color("#ffe08a"))
	# 5. Table bench: load two carried planks to start a table.
	if player_pos.distance_to(WorldView.TABLE_BENCH_POS) <= BENCH_RADIUS \
			and carry_planks >= 2 and table_timer == 0:
		carry_planks -= 2
		table_timer = int(level["table_ticks"])
		AudioManager.play("place", 1.0, -8.0)
		Juice.dust(fx_layer, WorldView.TABLE_BENCH_POS + Vector2(0.0, -20.0), Color("#fff1c4"))
		_float_text("CRAFTING TABLE", WorldView.TABLE_BENCH_POS + Vector2(0.0, -74.0), Color("#ffe08a"))
	# 6. Purchase pads: edge-triggered while standing on a pad.
	if pad_conveyor.entered(player_pos, pad_conveyor_pos(), PAD_RADIUS) and not conveyor_bought:
		_try_buy_machine("conveyor")
	if pad_dam.entered(player_pos, pad_dam_pos(), PAD_RADIUS) and not dam_bought:
		_try_buy_machine("dam")
	if pad_saw.entered(player_pos, pad_saw_pos(), PAD_RADIUS) and next_saw_cost() >= 0:
		_try_buy_saw()
	if pad_feeder.entered(player_pos, pad_feeder_pos(), PAD_RADIUS) and not feeder_bought:
		_try_buy_machine("feeder")
	if pad_yard.entered(player_pos, pad_yard_pos(), PAD_RADIUS) and next_yard_cost() >= 0:
		_try_upgrade_yard()
	if pad_craftbot.entered(player_pos, pad_craftbot_pos(), PAD_RADIUS) and not craftbot_bought:
		_try_buy_machine("craftbot")
	if pad_server.entered(player_pos, pad_server_pos(), PAD_RADIUS) and not server_bought:
		_try_buy_machine("server")
	if pad_loader.entered(player_pos, pad_loader_pos(), PAD_RADIUS) and not loader_bought:
		_try_buy_machine("loader")

	_sync_labels()
	_check_end()


func _river_log_progresses(tick_frac: float = 0.0) -> Array:
	var out: Array = []
	if dam_bought:
		return out
	var window := maxf(1.0, float(int(level["river_window_ticks"])))
	for t in river_logs:
		var remaining := maxf(0.0, float(int(t)) - tick_frac)
		out.append(clampf(1.0 - remaining / window, 0.0, 1.0))
	return out


func _try_catch_river_log() -> void:
	if finished or carry_logs >= carry_cap() or pickup_cd != 0:
		return
	if dam_bought:
		if pond > 0 and player_pos.distance_to(WorldView.POND_CENTER) <= POND_RADIUS:
			pond -= 1
			carry_logs += 1
			logs_gathered += 1
			pickup_cd = PICKUP_COOLDOWN_TICKS
			AudioManager.play("pop", 1.12, -6.0)
			_float_text("+1 LOG", WorldView.POND_CENTER + Vector2(0.0, -90.0), Color("#d6f1ff"))
		return
	if river_logs.is_empty():
		return
	var window := maxf(1.0, float(int(level["river_window_ticks"])))
	var best_idx := -1
	var best_dist := CATCH_RADIUS
	var best_pos := Vector2.ZERO
	for i in river_logs.size():
		var prog := 1.0 - clampf(float(int(river_logs[i])) / window, 0.0, 1.0)
		var log_pos := WorldView.river_log_point(prog)
		var dist := player_pos.distance_to(log_pos)
		if dist <= best_dist:
			best_dist = dist
			best_idx = i
			best_pos = log_pos
	if best_idx >= 0:
		river_logs.remove_at(best_idx)
		carry_logs += 1
		logs_gathered += 1
		pickup_cd = PICKUP_COOLDOWN_TICKS
		AudioManager.play("pop", 1.12, -6.0)
		Juice.dust(fx_layer, best_pos, Color("#d6f1ff"))
		_float_text("+1 LOG", best_pos + Vector2(0.0, -70.0), Color("#d6f1ff"))


func _check_end() -> void:
	if finished:
		return
	if earned >= int(level["goal_coins"]):
		_win()
	elif _is_stuck():
		_show_stuck()


func _try_buy_saw() -> void:
	var cost := next_saw_cost()
	if cost < 0:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("MAX SAWS", pad_saw_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_saw_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	saws += 1
	saw_timers.append(0)
	saws_bought += 1
	world_view.set_saws(saws, max_saws_cap(), saw_timers)
	Juice.dust(fx_layer, pad_saw_pos(), Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("+1 SAW", pad_saw_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _try_upgrade_yard() -> void:
	var cost := next_yard_cost()
	if cost < 0:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("YARD MAX", pad_yard_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_yard_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	yard_level += 1
	world_view.set_yard(yard_level, yard_upgrade_count())
	Juice.dust(fx_layer, pad_yard_pos(), Color("#fff1b8"))
	AudioManager.play("unlock", 0.9, -4.0)
	_float_text("YARD LV %d" % yard_level, pad_yard_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _machine_info(kind: String) -> Dictionary:
	match kind:
		"conveyor":
			return {"title": "CONVEYOR", "cost": conveyor_cost(), "pos": pad_conveyor_pos()}
		"feeder":
			return {"title": "FEEDER", "cost": feeder_cost(), "pos": pad_feeder_pos()}
		"craftbot":
			return {"title": "CRAFTBOT", "cost": craftbot_cost(), "pos": pad_craftbot_pos()}
		"server":
			return {"title": "SERVER", "cost": server_cost(), "pos": pad_server_pos()}
		"loader":
			return {"title": "LOADER", "cost": loader_cost(), "pos": pad_loader_pos()}
		"dam":
			return {"title": "DAM", "cost": dam_cost(), "pos": pad_dam_pos()}
	return {"title": "", "cost": 0, "pos": Vector2.ZERO}


func _machine_bought(kind: String) -> bool:
	match kind:
		"conveyor":
			return conveyor_bought
		"feeder":
			return feeder_bought
		"craftbot":
			return craftbot_bought
		"server":
			return server_bought
		"loader":
			return loader_bought
		"dam":
			return dam_bought
	return false


func _try_buy_machine(kind: String) -> void:
	var info := _machine_info(kind)
	var cost := int(info["cost"])
	var pos: Vector2 = info["pos"]
	if _machine_bought(kind):
		return
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pos + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	machines_bought += 1
	match kind:
		"conveyor":
			conveyor_bought = true
			conveyor_cd = int(level["conveyor_ticks"])
		"feeder":
			feeder_bought = true
			feeder_cd = int(level["feeder_ticks"])
		"craftbot":
			craftbot_bought = true
			craftbot_cd = int(level["craftbot_ticks"])
		"loader":
			loader_bought = true
		"server":
			server_bought = true
		"dam":
			dam_bought = true
			for _i in river_logs.size():
				if pond < pond_capacity():
					pond += 1
			river_logs = []
			river_timer = int(level["river_ticks"])
	AudioManager.play("unlock", 1.05, -4.0)
	Juice.dust(fx_layer, pos, Color("#fff1b8"))
	_float_text(str(info["title"]) + " ONLINE", pos + Vector2(0.0, -84.0), Color("#9ff0b0"))


# --- world tick ------------------------------------------------------------

func _world_tick() -> void:
	if finished:
		return
	if pickup_cd > 0:
		pickup_cd -= 1

	# 1. River stream: logs float down and stay catchable for a window; the
	#    dam upgrade retains them in the pond instead.
	if not dam_bought:
		for i in range(river_logs.size() - 1, -1, -1):
			river_logs[i] = int(river_logs[i]) - 1
			if int(river_logs[i]) <= 0:
				river_logs.remove_at(i)
	if river_timer > 0:
		river_timer -= 1
	if river_timer <= 0:
		if dam_bought:
			if pond < pond_capacity():
				pond += 1
		else:
			river_logs.append(int(level["river_window_ticks"]))
		river_timer = int(level["river_ticks"])
	_try_catch_river_log()

	# 2. Saws finish cutting on their timer; ready saws deposit into the stack.
	for i in saws:
		if int(saw_timers[i]) > 0:
			saw_timers[i] = int(saw_timers[i]) - 1
			if int(saw_timers[i]) == 0:
				saw_timers[i] = -1
	for i in saws:
		if int(saw_timers[i]) < 0 and plank_stack < plank_capacity():
			saw_timers[i] = 0
			plank_stack += 1
			planks_cut += 1
			AudioManager.play("pop", 1.18, -12.0)

	# 3. Chair and table benches finish on their timers and fill the shops.
	if chair_timer > 0:
		chair_timer -= 1
		if chair_timer == 0:
			chair_timer = -1
	if chair_timer < 0 and chairs < chair_capacity():
		chair_timer = 0
		chairs += 1
		chairs_made += 1
		AudioManager.play("pop", 1.24, -10.0)
	if table_timer > 0:
		table_timer -= 1
		if table_timer == 0:
			table_timer = -1
	if table_timer < 0 and tables < table_capacity():
		table_timer = 0
		tables += 1
		tables_made += 1
		AudioManager.play("pop", 1.12, -10.0)

	# 4. Conveyor belt: scoops river logs (or dam pond logs) up to its carry
	#    cap and rides them along the belt to the sawmill intake.
	if conveyor_bought:
		if conveyor_cd > 0:
			conveyor_cd -= 1
		if conveyor_cd == 0 and conveyor_items.size() < CONVEYOR_CARRY_CAP:
			var scooped := false
			if dam_bought:
				if pond > 0:
					pond -= 1
					scooped = true
			elif not river_logs.is_empty():
				river_logs.remove_at(0)
				scooped = true
			if scooped:
				logs_gathered += 1
				conveyor_items.append(0.0)
				conveyor_cd = int(level["conveyor_ticks"])
		var ci := 0
		while ci < conveyor_items.size():
			conveyor_items[ci] = minf(1.0, float(conveyor_items[ci]) + 1.0 / float(CONVEYOR_TRAVEL_TICKS))
			if float(conveyor_items[ci]) >= 1.0 and log_pile < log_capacity():
				conveyor_items.remove_at(ci)
				log_pile += 1
				logs_deposited += 1
				AudioManager.play("place", 1.12, -16.0)
			else:
				ci += 1

	# 5. The player standing at the sawmill starts one free saw per tick.
	if player_pos.distance_to(WorldView.SAWMILL_CENTER) <= SAWMILL_RADIUS and log_pile > 0:
		var idx := _first_free_saw()
		if idx >= 0:
			log_pile -= 1
			saw_timers[idx] = int(level["saw_ticks"])
			AudioManager.play("place", 1.02, -10.0)
			Juice.dust(fx_layer, WorldView.SAWMILL_CENTER + Vector2(0.0, -20.0), Color("#fff1c4"))
			_float_text("SAWING", WorldView.SAWMILL_CENTER + Vector2(0.0, -108.0), Color("#ffd25a"))

	# 6. Feeder machine starts a free saw from the intake on its interval.
	if feeder_bought:
		if feeder_cd > 0:
			feeder_cd -= 1
		if feeder_cd == 0 and log_pile > 0 and _first_free_saw() >= 0:
			var sidx := _first_free_saw()
			log_pile -= 1
			saw_timers[sidx] = int(level["saw_ticks"])
			feeder_cd = int(level["feeder_ticks"])
			AudioManager.play("place", 1.08, -14.0)

	# 7. Craftbot machine loads the chair and table benches from the stack.
	if craftbot_bought:
		if craftbot_cd > 0:
			craftbot_cd -= 1
		if craftbot_cd == 0:
			var crafted := false
			var can_table := table_timer == 0 and plank_stack >= 2 and tables < table_capacity()
			var can_chair := chair_timer == 0 and plank_stack >= 1 and chairs < chair_capacity()
			if craftbot_prefer_table:
				if can_table:
					plank_stack -= 2
					table_timer = int(level["table_ticks"])
					craftbot_prefer_table = false
					crafted = true
				elif can_chair and (table_timer != 0 or tables >= table_capacity()):
					plank_stack -= 1
					chair_timer = int(level["chair_ticks"])
					craftbot_prefer_table = false
					crafted = true
			else:
				if can_chair:
					plank_stack -= 1
					chair_timer = int(level["chair_ticks"])
					craftbot_prefer_table = true
					crafted = true
				elif can_table:
					plank_stack -= 2
					table_timer = int(level["table_ticks"])
					craftbot_prefer_table = false
					crafted = true
			if crafted:
				craftbot_cd = int(level["craftbot_ticks"])
				AudioManager.play("place", 1.16, -14.0)

	# 8. Spawn and serve the two distribution channels.
	if truck_flow.tick_spawn(TRUCK_INTERVAL_TICKS):
		if trucks.size() < queue_cap():
			_spawn_truck()
	if customer_flow.tick_spawn(CUSTOMER_INTERVAL_TICKS):
		if customers.size() < queue_cap():
			_spawn_customer()
	truck_flow.tick_serve()
	customer_flow.tick_serve()

	var player_at_dock := player_pos.distance_to(WorldView.DOCK_CENTER) <= DOCK_RADIUS
	if truck_flow.serve_ready() and (loader_bought or player_at_dock) and tables > 0 \
			and not trucks.is_empty() and bool((trucks[0] as Dictionary)["arrived"]):
		_serve_truck()
		var truck_ticks := PLAYER_SERVE_TICKS if player_at_dock else int(level["loader_ticks"])
		truck_flow.start_serve(truck_ticks)

	var player_at_counter := player_pos.distance_to(WorldView.SHOP_COUNTER_CENTER) <= SHOP_COUNTER_RADIUS
	if customer_flow.serve_ready() and (server_bought or player_at_counter) and chairs > 0 \
			and not customers.is_empty() and bool((customers[0] as Dictionary)["arrived"]):
		_serve_customer()
		var customer_ticks := PLAYER_SERVE_TICKS if player_at_counter else int(level["server_ticks"])
		customer_flow.start_serve(customer_ticks)

	_sync_labels()
	_check_end()


func _is_stuck() -> bool:
	if finished or earned >= int(level["goal_coins"]):
		return false
	if saws > 0:
		return false
	if plank_stack > 0 or chairs > 0 or tables > 0 or carry_planks > 0:
		return false
	if chair_timer != 0 or table_timer != 0:
		return false
	var costs: Array = level["saw_costs"]
	if costs.is_empty():
		return true
	return money < int(costs[0])


func _show_stuck() -> void:
	if stuck_shown or finished:
		return
	stuck_shown = true
	_joystick_release()
	_sync_labels()
	var overlay: Control = StuckOverlay.new()
	overlay.setup({
		"game_id": GAME_ID,
		"message": "No saws and not enough coins to buy one.",
		"hint": "Restart the round from the menu or press TRY AGAIN.",
	})
	ui_layer.add_child(overlay)


# --- truck queue -----------------------------------------------------------

func _spawn_truck() -> void:
	var view = TruckView.new()
	view.setup(truck_counter * 7 + 3)
	var pos := TRUCK_SPAWN_POINT
	view.position = pos
	view.scale = Vector2(0.95, 0.95)
	view.modulate.a = 0.0
	npc_layer.add_child(view)
	var tw = view.create_tween()
	tw.tween_property(view, "modulate:a", 1.0, 0.2)
	trucks.append({"view": view, "pos": pos, "arrived": false, "bob": float(truck_counter) * 1.7})
	truck_counter += 1


func _update_queues(delta: float) -> void:
	if finished:
		return
	_update_trucks(delta)
	_update_customers(delta)


func _update_trucks(delta: float) -> void:
	var step := TRUCK_SPEED * delta
	for i in trucks.size():
		var c: Dictionary = trucks[i]
		var slot := mini(i, WorldView.TRUCK_QUEUE_SLOTS.size() - 1)
		var target: Vector2 = WorldView.TRUCK_QUEUE_SLOTS[slot]
		var pos: Vector2 = c["pos"]
		var view = c["view"]
		if pos.distance_to(target) > 1.0:
			c["arrived"] = false
			pos = pos.move_toward(target, step)
			c["pos"] = pos
			if view != null and is_instance_valid(view):
				view.position = pos + Vector2(0.0, sin(Time.get_ticks_msec() * 0.013 + float(c["bob"])) * 2.0)
			if pos.distance_to(target) <= 1.0:
				c["pos"] = target
				c["arrived"] = true
				if view != null and is_instance_valid(view):
					view.position = target
					view.set_waiting(true)
		else:
			c["pos"] = target
			if not bool(c["arrived"]):
				c["arrived"] = true
				if view != null and is_instance_valid(view):
					view.position = target
					view.set_waiting(true)
			elif view != null and is_instance_valid(view):
				var phase2 := float(c["bob"]) + Time.get_ticks_msec() * 0.004
				view.position = target + Vector2(0.0, sin(phase2) * 1.5)
	for i in range(leavers.size() - 1, -1, -1):
		var l: Dictionary = leavers[i]
		var lpos: Vector2 = l["pos"]
		var exit_pt: Vector2 = l.get("exit", Vector2(1140.0, 1210.0))
		var lv = l["view"]
		var lstep := TRUCK_SPEED * 1.15 * delta
		if lpos.distance_to(exit_pt) <= lstep:
			lpos = exit_pt
		else:
			lpos = lpos.move_toward(exit_pt, lstep)
		l["pos"] = lpos
		if lv != null and is_instance_valid(lv):
			lv.position = lpos + Vector2(0.0, sin(Time.get_ticks_msec() * 0.02 + float(int(l["lane"]) % 4)) * 2.0)
			lv.modulate.a = clampf((exit_pt.x - lpos.x) / 70.0, 0.0, 1.0)
		if lpos == exit_pt:
			if lv != null and is_instance_valid(lv):
				lv.queue_free()
			leavers.remove_at(i)


func _serve_truck() -> void:
	if trucks.is_empty() or tables <= 0:
		return
	var c: Dictionary = trucks.pop_front()
	var view = c["view"]
	if view != null and is_instance_valid(view):
		view.set_has_planks(true)
		view.set_waiting(false)
		var tw = view.create_tween()
		tw.tween_property(view, "scale", Vector2(1.06, 1.06), 0.10).set_ease(Tween.EASE_OUT)
		tw.tween_property(view, "scale", Vector2(0.95, 0.95), 0.14).set_ease(Tween.EASE_IN)
	var lane := truck_served_count
	truck_served_count += 1
	leavers.append({
		"view": view, "pos": c["pos"], "lane": lane,
		"exit": Vector2(1140.0, 1210.0 + float(lane % 4) * 22.0),
	})
	tables -= 1
	var coins := int(level["table_value"])
	money += coins
	earned += coins
	tables_sold += 1
	AudioManager.play("box_full", 1.06, -8.0)
	_float_text("+%d" % coins, WorldView.DOCK_CENTER + Vector2(0.0, -116.0), Color("#ffe15a"))
	_punch_label(coins_label)


# --- people shop queue -----------------------------------------------------

func _spawn_customer() -> void:
	var view = CustomerView.new()
	view.setup(customer_counter * 5 + 2)
	var pos := CUSTOMER_SPAWN_POINT
	view.position = pos
	view.scale = Vector2(0.92, 0.92)
	view.modulate.a = 0.0
	npc_layer.add_child(view)
	var tw = view.create_tween()
	tw.tween_property(view, "modulate:a", 1.0, 0.2)
	customers.append({"view": view, "pos": pos, "arrived": false, "bob": float(customer_counter) * 1.7})
	customer_counter += 1


func _update_customers(delta: float) -> void:
	var step := CUSTOMER_SPEED * delta
	for i in customers.size():
		var c: Dictionary = customers[i]
		var slot := mini(i, WorldView.SHOP_QUEUE_SLOTS.size() - 1)
		var target: Vector2 = WorldView.SHOP_QUEUE_SLOTS[slot]
		var pos: Vector2 = c["pos"]
		var view = c["view"]
		if pos.distance_to(target) > 1.0:
			c["arrived"] = false
			var prev := pos
			pos = pos.move_toward(target, step)
			c["pos"] = pos
			if view != null and is_instance_valid(view):
				var step_vec := pos - prev
				if view.has_method("set_facing"):
					if step_vec.y < -0.05:
						view.set_facing("back")
					elif step_vec.y > 0.05:
						view.set_facing("front")
				if pos.distance_to(target) <= 1.0:
					view.position = target
					view.rotation = 0.0
					view.scale = Vector2(0.92, 0.92)
					view.set_waiting(true)
				else:
					var phase := float(c["bob"]) + Time.get_ticks_msec() * 0.013
					view.position = pos + Vector2(-sin(phase) * 1.5, -absf(sin(phase)) * 4.5)
					view.rotation = sin(phase) * 0.075
					view.scale = Vector2(0.92 + sin(phase) * 0.035, 0.92 - sin(phase) * 0.03)
			if pos.distance_to(target) <= 1.0:
				c["pos"] = target
				c["arrived"] = true
		else:
			c["pos"] = target
			if not bool(c["arrived"]):
				c["arrived"] = true
				if view != null and is_instance_valid(view):
					view.position = target
					view.rotation = 0.0
					view.scale = Vector2(0.92, 0.92)
					view.set_waiting(true)
			elif view != null and is_instance_valid(view):
				var phase2 := float(c["bob"]) + Time.get_ticks_msec() * 0.004
				view.position = target + Vector2(0.0, sin(phase2) * 1.5)
	for i in range(customer_leavers.size() - 1, -1, -1):
		var l: Dictionary = customer_leavers[i]
		var lpos: Vector2 = l["pos"]
		var exit_pt: Vector2 = l.get("exit", Vector2(60.0, 1450.0))
		var lv = l["view"]
		var lstep := CUSTOMER_SPEED * 1.15 * delta
		if lpos.distance_to(exit_pt) <= lstep:
			lpos = exit_pt
		else:
			lpos = lpos.move_toward(exit_pt, lstep)
		l["pos"] = lpos
		if lv != null and is_instance_valid(lv):
			lv.position = lpos + Vector2(0.0, sin(Time.get_ticks_msec() * 0.02 + float(int(l["lane"]) % 4)) * 2.0)
			lv.modulate.a = clampf(lpos.x / 80.0, 0.0, 1.0)
		if lpos == exit_pt:
			if lv != null and is_instance_valid(lv):
				lv.queue_free()
			customer_leavers.remove_at(i)


func _serve_customer() -> void:
	if customers.is_empty() or chairs <= 0:
		return
	var c: Dictionary = customers.pop_front()
	var view = c["view"]
	if view != null and is_instance_valid(view):
		view.set_has_chair(true)
		view.set_waiting(false)
		var tw = view.create_tween()
		tw.tween_property(view, "scale", Vector2(1.02, 1.02), 0.10).set_ease(Tween.EASE_OUT)
		tw.tween_property(view, "scale", Vector2(0.92, 0.92), 0.14).set_ease(Tween.EASE_IN)
	var lane := customer_served_count
	customer_served_count += 1
	customer_leavers.append({
		"view": view, "pos": c["pos"], "lane": lane,
		"exit": Vector2(58.0, 1430.0 + float(lane % 4) * 22.0),
	})
	chairs -= 1
	var coins := int(level["chair_value"])
	money += coins
	earned += coins
	chairs_sold += 1
	AudioManager.play("box_full", 1.14, -8.0)
	_float_text("+%d" % coins, WorldView.SHOP_COUNTER_CENTER + Vector2(0.0, -100.0), Color("#ffe15a"))
	_punch_label(coins_label)


# --- guided objectives / camera focus ---------------------------------------

func _guide_condition(idx: int) -> bool:
	match idx:
		0:
			return logs_gathered >= 1
		1:
			return logs_deposited >= 1
		2:
			return planks_cut >= 1
		3:
			return planks_picked >= 1 or craftbot_bought
		4:
			return chairs_made >= 1
		5:
			return chairs_sold >= 1
		6:
			return tables_made >= 1
		7:
			return tables_sold >= 1
		8:
			return conveyor_bought
	return false


func _guide_automated(idx: int) -> bool:
	match idx:
		0, 1:
			return conveyor_bought
		2:
			return feeder_bought
		3, 4, 6:
			return craftbot_bought
		5:
			return server_bought
		7:
			return loader_bought
	return false


func _recommended_target() -> Vector2:
	if carry_logs > 0 and log_pile < log_capacity():
		return WorldView.SAWMILL_CENTER
	if carry_planks > 0:
		var can_table := carry_planks >= 2 and table_timer == 0 and tables < table_capacity()
		var can_chair := carry_planks >= 1 and chair_timer == 0 and chairs < chair_capacity()
		if can_table:
			return WorldView.TABLE_BENCH_POS
		if can_chair:
			return WorldView.CHAIR_BENCH_POS
		# Both benches are blocked/full: serve stocked manual channels before
		# pointing at the stack (which does nothing when the plank carry is full).
		if chairs > 0 and not server_bought:
			return WorldView.SHOP_COUNTER_CENTER
		if tables > 0 and not loader_bought:
			return WorldView.DOCK_CENTER
		if carry_planks < plank_carry_cap() and plank_stack > 0:
			return WorldView.STACK_CENTER
		if chairs > 0:
			return WorldView.SHOP_COUNTER_CENTER
		if tables > 0:
			return WorldView.DOCK_CENTER
		if table_timer != 0:
			return WorldView.TABLE_BENCH_POS
		if chair_timer != 0:
			return WorldView.CHAIR_BENCH_POS
		return WorldView.STACK_CENTER
	if chairs > 0 and not server_bought:
		return WorldView.SHOP_COUNTER_CENTER
	if tables > 0 and not loader_bought:
		return WorldView.DOCK_CENTER
	if plank_stack > 0 and not craftbot_bought:
		return WorldView.STACK_CENTER
	if log_pile > 0 and not feeder_bought:
		return WorldView.SAWMILL_CENTER
	if not conveyor_bought and carry_logs == 0 and log_pile < log_capacity():
		if dam_bought:
			if pond > 0:
				return WorldView.POND_CENTER
		else:
			return WorldView.RIVER_CENTER
	if not craftbot_bought and plank_stack >= 1 and chair_timer == 0:
		return WorldView.CHAIR_BENCH_POS
	if not craftbot_bought and plank_stack >= 2 and table_timer == 0:
		return WorldView.TABLE_BENCH_POS
	return WorldView.SAWMILL_CENTER


func _target_automated(target: Vector2) -> bool:
	if target == WorldView.POND_CENTER or target == WorldView.RIVER_CENTER:
		return conveyor_bought
	if target == WorldView.SAWMILL_CENTER:
		return feeder_bought
	if target == WorldView.STACK_CENTER or target == WorldView.CHAIR_BENCH_POS or target == WorldView.TABLE_BENCH_POS:
		return craftbot_bought
	if target == WorldView.SHOP_COUNTER_CENTER:
		return server_bought
	if target == WorldView.DOCK_CENTER:
		return loader_bought
	return false


func _craft_fraction(done: bool, timer: int, ticks: int, carry: int, needed: int) -> float:
	if done:
		return 1.0
	var f := 0.0
	if carry >= needed:
		f += 0.35
	if timer > 0:
		f = maxf(f, 0.35 + 0.65 * clampf(1.0 - float(timer) / float(maxi(1, ticks)), 0.0, 1.0))
	elif timer < 0:
		f = 1.0
	return clampf(f, 0.0, 1.0)


func _craft_guide_step(idx: int, is_table: bool) -> Dictionary:
	var goal := int(level["goal_coins"])
	var step_label := "STEP %d/%d" % [idx + 1, GUIDE_STEPS]
	var auto := craftbot_bought
	if idx == 4:
		var done := chairs_made >= 1
		var title := "Craft a CHAIR at the CHAIR BENCH"
		var progress := "Chairs made %d/1" % (1 if done else 0)
		var target := WorldView.CHAIR_BENCH_POS
		if not done and chair_timer == 0:
			if carry_planks < 1:
				if plank_stack + carry_planks >= 1:
					target = WorldView.STACK_CENTER
					progress = "Pick a plank from the YARD STACK (carried %d/1)" % carry_planks
				else:
					target = WorldView.SAWMILL_CENTER
					progress = "Cut a plank at the SAWMILL first (carried %d/1)" % carry_planks
			else:
				progress = "At the CHAIR BENCH  -  carried planks %d/1" % carry_planks
		elif not done and chair_timer > 0:
			progress = "Crafting CHAIR %d%%" % int(round(100.0 * clampf(1.0 - float(chair_timer) / float(maxi(1, int(level["chair_ticks"]))), 0.0, 1.0)))
		return {
			"step": step_label,
			"title": title,
			"progress": progress,
			"fraction": _craft_fraction(done, chair_timer, int(level["chair_ticks"]), carry_planks, 1),
			"target": target,
			"automated": auto,
		}
	if idx == 6:
		var done6 := tables_made >= 1
		var title6 := "Craft a TABLE at the TABLE BENCH"
		var progress6 := "Tables made %d/1" % (1 if done6 else 0)
		var target6 := WorldView.TABLE_BENCH_POS
		if not done6 and table_timer == 0:
			if carry_planks < 2:
				if plank_stack + carry_planks >= 2:
					target6 = WorldView.STACK_CENTER
					progress6 = "Pick planks from the YARD STACK (carried %d/2)" % carry_planks
				else:
					target6 = WorldView.SAWMILL_CENTER
					progress6 = "Cut planks at the SAWMILL first (carried %d/2)" % carry_planks
			else:
				progress6 = "At the TABLE BENCH  -  carried planks %d/2" % carry_planks
		elif not done6 and table_timer > 0:
			progress6 = "Crafting TABLE %d%%" % int(round(100.0 * clampf(1.0 - float(table_timer) / float(maxi(1, int(level["table_ticks"]))), 0.0, 1.0)))
		return {
			"step": step_label,
			"title": title6,
			"progress": progress6,
			"fraction": _craft_fraction(done6, table_timer, int(level["table_ticks"]), carry_planks, 2),
			"target": target6,
			"automated": auto,
		}
	return {
		"step": step_label,
		"title": "Craft furniture",
		"progress": "",
		"fraction": 0.0,
		"target": _recommended_target(),
		"automated": auto,
		"goal": goal,
		"is_table": is_table,
	}


func _guide_info() -> Dictionary:
	var goal := int(level["goal_coins"])
	match guide_index:
		0:
			var done := logs_gathered >= 1
			var target0 := WorldView.RIVER_CENTER
			if dam_bought:
				target0 = WorldView.POND_CENTER
			elif not river_logs.is_empty():
				var window := maxf(1.0, float(int(level["river_window_ticks"])))
				var prog := 1.0 - clampf(float(int(river_logs[0])) / window, 0.0, 1.0)
				target0 = WorldView.river_log_point(prog)
			return {
				"step": "STEP 1/%d" % GUIDE_STEPS,
				"title": "Catch logs from the flowing RIVER",
				"progress": "Logs caught %d/1" % (1 if done else 0),
				"fraction": 1.0 if done else 0.0,
				"target": target0,
				"automated": _guide_automated(0),
			}
		1:
			var done1 := logs_deposited >= 1
			return {
				"step": "STEP 2/%d" % GUIDE_STEPS,
				"title": "Carry the logs to the SAWMILL",
				"progress": "Logs delivered %d/1" % (1 if done1 else 0),
				"fraction": 1.0 if done1 else 0.0,
				"target": WorldView.SAWMILL_CENTER,
				"automated": _guide_automated(1),
			}
		2:
			var done2 := planks_cut >= 1
			var saw_prog := 1.0 if done2 else _max_saw_progress()
			var saw_text := "Plank cut 1/1" if done2 else ("Cutting %d%%" % int(round(saw_prog * 100.0)) if saw_prog > 0.0 else "Start a saw with an intake log")
			return {
				"step": "STEP 3/%d" % GUIDE_STEPS,
				"title": "Cut a PLANK at the SAWMILL",
				"progress": saw_text,
				"fraction": 1.0 if done2 else saw_prog,
				"target": WorldView.SAWMILL_CENTER,
				"automated": _guide_automated(2),
			}
		3:
			var done3 := planks_picked >= 1 or craftbot_bought
			return {
				"step": "STEP 4/%d" % GUIDE_STEPS,
				"title": "Pick planks from the YARD STACK",
				"progress": "Planks picked %d/1" % (1 if done3 else 0),
				"fraction": 1.0 if done3 else 0.0,
				"target": WorldView.STACK_CENTER,
				"automated": _guide_automated(3),
			}
		4:
			return _craft_guide_step(4, false)
		5:
			var done5 := chairs_sold >= 1
			return {
				"step": "STEP 6/%d" % GUIDE_STEPS,
				"title": "Serve a chair at the SHOP COUNTER",
				"progress": "Chairs ready %d  -  sold %d/1" % [chairs, 1 if done5 else 0],
				"fraction": 1.0 if done5 else (0.5 if chairs > 0 else 0.0),
				"target": WorldView.SHOP_COUNTER_CENTER,
				"automated": _guide_automated(5),
			}
		6:
			return _craft_guide_step(6, true)
		7:
			var done7 := tables_sold >= 1
			return {
				"step": "STEP 8/%d" % GUIDE_STEPS,
				"title": "Serve a table at the TRUCK DOCK",
				"progress": "Tables ready %d  -  sold %d/1" % [tables, 1 if done7 else 0],
				"fraction": 1.0 if done7 else (0.5 if tables > 0 else 0.0),
				"target": WorldView.DOCK_CENTER,
				"automated": _guide_automated(7),
			}
		8:
			var done8 := conveyor_bought
			var cost8 := maxi(0, conveyor_cost())
			if done8:
				return {
					"step": "STEP 9/%d" % GUIDE_STEPS,
					"title": "CONVEYOR online!",
					"progress": "Keep the mill running",
					"fraction": 1.0,
					"target": pad_conveyor_pos(),
					"automated": false,
				}
			if money >= cost8:
				return {
					"step": "STEP 9/%d" % GUIDE_STEPS,
					"title": "Buy a CONVEYOR at the river bank pad",
					"progress": "You have %d coins - buy it for %d" % [money, cost8],
					"fraction": 1.0,
					"target": pad_conveyor_pos(),
					"automated": false,
				}
			# Not affordable yet: keep guiding the production and sales loop
			# until the conveyor is within reach, then point at its pad.
			var target8 := _recommended_target()
			var missing8 := maxi(1, cost8 - money)
			var frac8 := clampf(float(money) / float(maxi(1, cost8)), 0.0, 1.0) if cost8 > 0 else 0.0
			return {
				"step": "STEP 9/%d" % GUIDE_STEPS,
				"title": "Sell furniture - %d more coins for a CONVEYOR" % missing8,
				"progress": "Coins %d / %d  -  follow the marker" % [money, cost8],
				"fraction": frac8,
				"target": target8,
				"automated": _target_automated(target8),
			}
	var target := _recommended_target()
	return {
		"step": "GOAL",
		"title": "Reach %d coins - keep the mill running" % goal,
		"progress": "Earned %d / %d" % [earned, goal],
		"fraction": clampf(float(earned) / float(maxi(1, goal)), 0.0, 1.0),
		"target": target,
		"automated": _target_automated(target),
	}


func _update_guide_progress() -> void:
	var advanced := false
	while guide_index < GUIDE_STEPS and _guide_condition(guide_index):
		guide_index += 1
		advanced = true
	if advanced:
		_on_guide_advanced()
	_sync_guide_ui()


func _on_guide_advanced() -> void:
	AudioManager.play("unlock", 1.08, -4.0)
	if guide_view != null:
		guide_view.flash()
	if guide_root != null:
		guide_root.position = Vector2(0.0, 18.0)
		guide_root.modulate.a = 0.35
		var tw := create_tween()
		tw.set_parallel(true)
		tw.tween_property(guide_root, "position", Vector2.ZERO, 0.26).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
		tw.tween_property(guide_root, "modulate:a", 1.0, 0.20)


func _sync_guide_ui() -> void:
	if guide_view == null:
		return
	var info := _guide_info()
	var automated := bool(info.get("automated", false))
	guide_active = true
	guide_route_visible = not automated
	guide_target = info["target"] as Vector2
	guide_step_label.text = str(info["step"]) + ("  ·  AUTO" if automated else "")
	guide_title_label.text = str(info["title"])
	guide_progress_label.text = str(info["progress"])
	guide_view.set_step(guide_index, GUIDE_STEPS, float(info["fraction"]))
	guide_marker.set_guide(guide_route_visible, guide_target, player_pos)


func _sync_guide_marker() -> void:
	if guide_marker == null:
		return
	var info := _guide_info()
	var automated := bool(info.get("automated", false))
	guide_route_visible = not automated
	guide_target = info["target"] as Vector2
	guide_marker.set_guide(guide_route_visible, guide_target, player_pos)


# --- labels / feedback -----------------------------------------------------

func _sync_labels() -> void:
	coins_label.text = "%d" % money
	var logs_full := carry_logs > 0 and carry_logs >= carry_cap()
	var planks_full := carry_planks > 0 and carry_planks >= plank_carry_cap()
	var carry_full := logs_full or planks_full
	carry_hud_label.text = "L%d P%d" % [carry_logs, carry_planks]
	carry_hud_label.add_theme_color_override("font_color", Color("#ff9f43") if carry_full else Color("#ffffff"))
	yard_label.text = "LV %d/%d" % [yard_level, yard_upgrade_count()]
	progress_label.text = "Earned %d / %d" % [earned, int(level["goal_coins"])]
	if dam_bought:
		pond_label.text = "POND %d/%d" % [pond, pond_capacity()]
	else:
		pond_label.text = "RIVER LOGS %d" % river_logs.size()
	sawmill_label.text = "INTAKE %d/%d  SAWS %d" % [log_pile, log_capacity(), saws]
	stack_label.text = "STACK %d/%d" % [plank_stack, plank_capacity()]
	conveyor_label.visible = conveyor_bought
	if conveyor_bought:
		var cfull := conveyor_items.size() >= CONVEYOR_CARRY_CAP
		conveyor_label.text = "CONVEYOR %d/%d%s" % [conveyor_items.size(), CONVEYOR_CARRY_CAP, " MAX" if cfull else ""]
		conveyor_label.add_theme_color_override("font_color", Color("#ff9f43") if cfull else Color("#d6f1ff"))
	shop_label.text = "SHOP %d/%d  PEOPLE %d" % [chairs, chair_capacity(), customers.size()]
	dock_label.text = "DOCK %d/%d  TRUCKS %d" % [tables, table_capacity(), trucks.size()]
	world_view.set_yard(yard_level, yard_upgrade_count())
	world_view.set_saws(saws, max_saws_cap(), saw_timers)
	world_view.set_pond(pond, pond_capacity())
	world_view.set_dam(dam_bought)
	world_view.set_sawmill(log_pile, log_capacity())
	world_view.set_stack(plank_stack, plank_capacity())
	world_view.set_shop(chairs, chair_capacity(), chair_timer)
	world_view.set_dock(tables, table_capacity(), table_timer)
	river_flow.set_flow(_river_log_progresses(), dam_bought, pond, pond_capacity())
	machine_view.configure(
		conveyor_bought, conveyor_items,
		feeder_bought, feeder_cd, int(level["feeder_ticks"]),
		craftbot_bought, craftbot_cd, int(level["craftbot_ticks"]),
		loader_bought, truck_flow.serve_cooldown, int(level["loader_ticks"]),
		server_bought, customer_flow.serve_cooldown, int(level["server_ticks"]))
	_sync_pads()
	var total_carry := carry_logs + carry_planks
	carry_label.visible = total_carry > 0
	if total_carry > 0:
		var parts: Array = []
		if carry_logs > 0:
			parts.append("L%d%s" % [carry_logs, " MAX" if logs_full else ""])
		if carry_planks > 0:
			parts.append("P%d%s" % [carry_planks, " MAX" if planks_full else ""])
		carry_label.text = " ".join(parts)
		carry_label.add_theme_color_override("font_color", Color("#ff9f43") if carry_full else Color("#ffe15a"))
	if player_view != null and is_instance_valid(player_view):
		if carry_logs > 0:
			player_view.set_carry("logs", carry_logs)
		elif carry_planks > 0:
			player_view.set_carry("planks", carry_planks)
		else:
			player_view.set_carry("", 0)
	_update_guide_progress()
	_update_hint()


func _sync_pads() -> void:
	var pads: Array = []
	_sync_pad(conveyor_pad_label, pad_conveyor_pos(), not conveyor_bought, "CONVEYOR", conveyor_cost(), money >= conveyor_cost(), pads)
	_sync_pad(dam_pad_label, pad_dam_pos(), not dam_bought, "DAM", dam_cost(), money >= dam_cost(), pads)
	var saw_cost := next_saw_cost()
	_sync_pad(saw_pad_label, pad_saw_pos(), saw_cost >= 0, "SAW", maxi(0, saw_cost), money >= saw_cost and saw_cost >= 0, pads)
	_sync_pad(feeder_pad_label, pad_feeder_pos(), not feeder_bought, "FEEDER", feeder_cost(), money >= feeder_cost(), pads)
	var yard_cost := next_yard_cost()
	_sync_pad(yard_pad_label, pad_yard_pos(), yard_cost >= 0, "YARD", maxi(0, yard_cost), money >= yard_cost and yard_cost >= 0, pads)
	_sync_pad(craftbot_pad_label, pad_craftbot_pos(), not craftbot_bought, "CRAFTBOT", craftbot_cost(), money >= craftbot_cost(), pads)
	_sync_pad(server_pad_label, pad_server_pos(), not server_bought, "SERVER", server_cost(), money >= server_cost(), pads)
	_sync_pad(loader_pad_label, pad_loader_pos(), not loader_bought, "LOADER", loader_cost(), money >= loader_cost(), pads)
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
	if _is_stuck():
		hint_label.text = "No saws and not enough coins - open the menu to restart or press TRY AGAIN"
		return
	if guide_index >= GUIDE_STEPS:
		hint_label.text = "Buy machines, expand the yard and reach the coin goal - chairs go to people, tables to trucks!"
	else:
		hint_label.text = "Drag to walk - follow the gold marker; objectives appear one at a time"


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

	var lines: Array = ["%d coins earned  -  %d chairs & %d tables sold  -  Yard LV %d" % [earned, chairs_sold, tables_sold, yard_level]]
	if mode == "daily":
		var rec := SaveManager.record_daily_win(GAME_ID, date_string, {
			"time_ms": elapsed_ms,
			"goal_coins": int(level["goal_coins"]),
			"yard_level": yard_level,
			"saws": saws,
			"logs_gathered": logs_gathered,
			"planks_cut": planks_cut,
			"chairs_made": chairs_made,
			"tables_made": tables_made,
			"chairs_sold": chairs_sold,
			"tables_sold": tables_sold,
			"saws_bought": saws_bought,
			"machines_bought": machines_bought,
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
		"title": "LUMBER COMPLETE!",
		"time_ms": elapsed_ms,
		"lines": lines,
	}
	var overlay: Control = WinOverlay.new()
	overlay.setup(info)
	ui_layer.add_child(overlay)
