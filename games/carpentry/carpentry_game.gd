extends Node2D
## Carpentry Tycoon controller (movement prototype): the virtual joystick walks
## the carpenter through a three-stage woodworking chain. Harvest logs from
## regrowing timber plots, drop them at the sawmill to saw planks, load planks
## into workbenches that craft furniture on a timer, pick finished furniture and
## deliver it to the counter where a customer queue buys it. Buy workbenches,
## upgrade the workshop and hire the logger/sawyer/runner/cashier helpers at
## in-world purchase pads. Level economy (goal, prices, upgrades) comes from
## CarpentryGenerator.

const Gen := preload("res://games/carpentry/carpentry_generator.gd")
const Rules := preload("res://games/carpentry/carpentry_rules.gd")
const Daily := preload("res://core/daily_seed.gd")
const WorldView := preload("res://games/carpentry/carpentry_world_view.gd")
const HudView := preload("res://games/carpentry/carpentry_hud_view.gd")
const JoystickView := preload("res://scripts/world/joystick_view.gd")
const PlotView := preload("res://games/carpentry/carpentry_plot_view.gd")
const WorkbenchView := preload("res://games/carpentry/carpentry_workbench_view.gd")
const WorkerView := preload("res://games/carpentry/carpentry_worker_view.gd")
const CustomerView := preload("res://games/carpentry/carpentry_customer_view.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const StuckOverlay := preload("res://scripts/ui/stuck_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")
const Backdrop := preload("res://scripts/ui/arcade_backdrop.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")

const GAME_ID := "carpentry"
const PLAYER_SPEED := 430.0
const JOYSTICK_RADIUS := 110.0
const JOYSTICK_DEADZONE := 0.18
const PLAY_MIN := Vector2(112.0, 440.0)
const PLAY_MAX := Vector2(968.0, 1530.0)
const START_POS := Vector2(420.0, 930.0)
const PAD_RADIUS := 52.0
const PLOT_RADIUS := 54.0
const SAWMILL_RADIUS := 108.0
const WORKBENCH_RADIUS := 58.0
const COUNTER_RADIUS := 112.0
const CUSTOMER_SPEED := 230.0
const FIRST_CUSTOMER_TICKS := 4
const CUSTOMER_INTERVAL_TICKS := 8
const PLAYER_SERVE_TICKS := 4
const CUSTOMER_SPAWN_POINT := Vector2(1010.0, 1450.0)
const LOGGER_SPEED := 340.0
const RUNNER_SPEED := 380.0
const LOGGER_CARRY_CAP := 4
const RUNNER_CARRY_CAP := 2
const CAMERA_ZOOM := 1.5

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
var plots := 6
var plot_timers: Array = []
var log_pile := 0
var plank_rack := 0
var carry_logs := 0
var carry_planks := 0
var carry_furniture := 0
var workbenches := 1
var craft_timers: Array = []
var crafted: Array = []
var counter_stock := 0
var workshop_level := 0
var logs_harvested := 0
var planks_sawn := 0
var furniture_crafted := 0
var furniture_delivered := 0
var furniture_sold := 0
var workbenches_bought := 0
var sawyer_timer := 0
var pad_workbench := PadZone.new()
var pad_workshop := PadZone.new()
var pad_logger := PadZone.new()
var pad_sawyer := PadZone.new()
var pad_runner := PadZone.new()
var pad_cashier := PadZone.new()
var queue_flow := QueueFlow.new()

# Hired helpers and customer queue.
var workers: Dictionary = {}
var cashier_hired := false
var queue: Array = []
var leavers: Array = []
var customer_counter := 0
var customer_served_count := 0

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
var plot_layer: Node2D
var bench_layer: Node2D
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
var carry_hud_label: Label
var workshop_label: Label
var sawmill_label: Label
var counter_label: Label
var carry_label: Label
var workbench_pad_label: Label
var workshop_pad_label: Label
var logger_pad_label: Label
var sawyer_pad_label: Label
var runner_pad_label: Label
var cashier_pad_label: Label
var plot_views: Array = []
var workbench_views: Array = []


func _ready() -> void:
	_consume_session()
	_prepare_level()
	_build_scene()
	_build_views()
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
	plots = mini(int(level["timber_plots"]), WorldView.PLOT_POSITIONS.size())
	plot_timers = []
	for _i in plots:
		plot_timers.append(0)
	log_pile = int(level["starting_logs"])
	plank_rack = 0
	carry_logs = 0
	carry_planks = 0
	carry_furniture = 0
	workbenches = mini(int(level["starting_workbenches"]), WorldView.WORKBENCH_POSITIONS.size())
	craft_timers = []
	for _i in workbenches:
		craft_timers.append(0)
	crafted = []
	counter_stock = 0
	workshop_level = 0
	logs_harvested = 0
	planks_sawn = 0
	furniture_crafted = 0
	furniture_delivered = 0
	furniture_sold = 0
	workbenches_bought = 0
	sawyer_timer = 0
	pad_workbench.reset()
	pad_workshop.reset()
	pad_logger.reset()
	pad_sawyer.reset()
	pad_runner.reset()
	pad_cashier.reset()
	workers = {
		"logger": _new_worker_state(),
		"sawyer": _new_worker_state(),
		"runner": _new_worker_state(),
	}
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
	stuck_shown = false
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


# --- layout / economy helpers ----------------------------------------------

func workshop_upgrade_count() -> int:
	return (level["workshop_upgrade_costs"] as Array).size()


func max_workbenches_cap() -> int:
	var cap := int(level["max_workbenches"]) + workshop_level * int(level["workshop_upgrade_workbenches"])
	return mini(cap, WorldView.WORKBENCH_POSITIONS.size())


func log_capacity() -> int:
	return int(level["log_capacity"])


func plank_capacity() -> int:
	return int(level["plank_capacity"]) + workshop_level * int(level["workshop_upgrade_planks"])


func counter_capacity() -> int:
	return int(level["counter_capacity"]) + workshop_level * int(level["workshop_upgrade_counter"])


func carry_cap() -> int:
	return int(level["carry_capacity"]) + workshop_level * int(level["workshop_upgrade_carry"])


func furniture_carry_cap() -> int:
	return int(level["furniture_carry"]) + workshop_level * int(level["workshop_upgrade_carry"])


func queue_cap() -> int:
	return mini(int(level["queue_capacity"]), WorldView.QUEUE_SLOTS.size())


func next_workbench_cost() -> int:
	if workbenches >= max_workbenches_cap():
		return -1
	var costs: Array = level["workbench_costs"]
	if workbenches < 0 or workbenches >= costs.size():
		return -1
	return int(costs[workbenches])


func next_workshop_cost() -> int:
	var costs: Array = level["workshop_upgrade_costs"]
	if workshop_level < 0 or workshop_level >= costs.size():
		return -1
	return int(costs[workshop_level])


func logger_cost() -> int:
	return Rules.logger_cost(level)


func sawyer_cost() -> int:
	return Rules.sawyer_cost(level)


func runner_cost() -> int:
	return Rules.runner_cost(level)


func cashier_cost() -> int:
	return Rules.cashier_cost(level)


func pad_workbench_pos() -> Vector2:
	return Vector2(625.0, 700.0)


## Workshop expansion pad moves onto the next facade bay footprint.
func pad_workshop_pos() -> Vector2:
	return Vector2(410.0 + float(workshop_level) * 88.0, 624.0)


func pad_logger_pos() -> Vector2:
	return Vector2(230.0, 1380.0)


func pad_sawyer_pos() -> Vector2:
	return Vector2(942.0, 748.0)


func pad_runner_pos() -> Vector2:
	return Vector2(585.0, 1260.0)


func pad_cashier_pos() -> Vector2:
	return Vector2(590.0, 1390.0)


func _first_ripe_plot() -> int:
	for i in plots:
		if int(plot_timers[i]) == 0:
			return i
	return -1


func _first_ready_workbench() -> int:
	for i in workbenches:
		if crafted.has(i):
			return i
	return -1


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
	world_view.configure(
		workshop_level, workbenches, max_workbenches_cap(),
		log_pile, log_capacity(), plank_rack, plank_capacity(),
		counter_stock, counter_capacity(), workshop_upgrade_count())
	world_viewport.add_child(world_view)

	plot_layer = Node2D.new()
	plot_layer.z_index = 3
	world_viewport.add_child(plot_layer)

	bench_layer = Node2D.new()
	bench_layer.z_index = 5
	world_viewport.add_child(bench_layer)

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
	# Include the carpenter's full drawing bounds at every edge of the playfield.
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

	ui_layer.add_child(Style.make_title("CARPENTRY TYCOON"))
	ui_layer.add_child(Style.make_mode("DAILY" if mode == "daily" else "PRACTICE"))
	time_label = Style.make_time("00:00")
	ui_layer.add_child(time_label)
	progress_label = Style.make_progress("")
	ui_layer.add_child(progress_label)
	hint_label = Style.make_hint("Drag to walk - harvest LOGS, saw PLANKS, craft furniture and deliver it")
	ui_layer.add_child(hint_label)

	coins_label = _stat_label(Vector2(64.0 + 86.0, 288.0), 226.0)
	ui_layer.add_child(coins_label)
	carry_hud_label = _stat_label(Vector2(380.0 + 86.0, 288.0), 202.0, 34)
	ui_layer.add_child(carry_hud_label)
	workshop_label = _stat_label(Vector2(692.0 + 86.0, 288.0), 230.0)
	ui_layer.add_child(workshop_label)

	sawmill_label = _station_label("PILE 0  RACK 0", Rect2(718.0, 682.0, 240.0, 28.0), Color("#ffe6a8"))
	counter_label = _station_label("STOCK 0  QUEUE 0", Rect2(640.0, 1300.0, 320.0, 28.0), Color("#ffe6a8"))

	workbench_pad_label = _pad_label()
	workshop_pad_label = _pad_label()
	logger_pad_label = _pad_label()
	sawyer_pad_label = _pad_label()
	runner_pad_label = _pad_label()
	cashier_pad_label = _pad_label()

	carry_label = _station_label("", Rect2(player_pos.x - 90.0, player_pos.y - 118.0, 180.0, 32.0), Color("#ffe15a"))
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


func _build_views() -> void:
	for ch in plot_layer.get_children():
		ch.queue_free()
	for ch in bench_layer.get_children():
		ch.queue_free()
	plot_views.clear()
	workbench_views.clear()
	for i in plots:
		_add_plot_view(i)
	for i in workbenches:
		_add_workbench_view(i, false)
	_sync_plots_view()
	_sync_workbench_views()


func _add_plot_view(i: int) -> void:
	var pv = PlotView.new()
	pv.setup(92.0)
	pv.position = world_view.plot_center(i)
	pv.set_state(true, 1.0)
	plot_layer.add_child(pv)
	plot_views.append(pv)


func _add_workbench_view(i: int, pop_in: bool) -> void:
	var wv = WorkbenchView.new()
	wv.setup(84.0)
	wv.place(world_view.workbench_center(i))
	wv.set_state("idle", 0.0)
	bench_layer.add_child(wv)
	workbench_views.append(wv)
	if pop_in:
		wv.appear()


func _sync_plots_view() -> void:
	while plot_views.size() < plots:
		_add_plot_view(plot_views.size())
	var regrow := maxi(1, int(level["regrow_ticks"]))
	for i in plot_views.size():
		var view = plot_views[i]
		if view == null or not is_instance_valid(view):
			continue
		if i >= plots:
			view.visible = false
			continue
		view.visible = true
		var timer := int(plot_timers[i])
		if timer == 0:
			view.set_state(true, 1.0)
		else:
			var prog := clampf(1.0 - float(timer) / float(regrow), 0.0, 1.0)
			view.set_state(false, prog)


func _sync_workbench_views() -> void:
	while workbench_views.size() > workbenches:
		var removed = workbench_views.pop_back()
		if removed != null and is_instance_valid(removed):
			removed.queue_free()
	while workbench_views.size() < workbenches:
		_add_workbench_view(workbench_views.size(), false)
	var craft_total := maxi(1, int(level["craft_ticks"]))
	for i in workbench_views.size():
		var view = workbench_views[i]
		if view == null or not is_instance_valid(view):
			continue
		if i >= workbenches:
			view.visible = false
			continue
		view.visible = true
		if crafted.has(i):
			view.set_state("ready", 1.0)
		elif int(craft_timers[i]) > 0:
			var prog := clampf(1.0 - float(int(craft_timers[i])) / float(craft_total), 0.0, 1.0)
			view.set_state("crafting", prog)
		else:
			view.set_state("idle", 0.0)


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
	carry_label.position = _clamped_carry_label_pos()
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


## Keep the carry badge attached to the player but inside the visible camera rect.
func _clamped_carry_label_pos() -> Vector2:
	var target := player_root.position + Vector2(-90.0, -118.0)
	if world_camera == null or world_viewport == null or carry_label == null:
		return target
	var zoom := maxf(0.001, world_camera.zoom.x)
	var half_view := Vector2(world_viewport.size) * 0.5 / zoom
	var center := world_camera.get_screen_center_position()
	var view := Rect2(center - half_view, half_view * 2.0)
	var margin := 6.0
	var size := carry_label.size
	target.x = clampf(target.x, view.position.x + margin, maxf(view.position.x + margin, view.end.x - size.x - margin))
	target.y = clampf(target.y, view.position.y + margin, maxf(view.position.y + margin, view.end.y - size.y - margin))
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


# --- interactions ----------------------------------------------------------

func _move_to(pos: Vector2) -> void:
	player_pos = pos
	if player_root != null:
		player_root.position = pos


func _interact() -> void:
	if finished:
		return
	# 1. Harvest ripe timber plots into the log carry.
	if carry_logs < carry_cap():
		for i in plots:
			if int(plot_timers[i]) != 0:
				continue
			if player_pos.distance_to(world_view.plot_center(i)) <= PLOT_RADIUS:
				plot_timers[i] = int(level["regrow_ticks"])
				carry_logs += 1
				logs_harvested += 1
				_sync_plots_view()
				AudioManager.play("pop", 1.12, -6.0)
				_float_text("+1 LOG", world_view.plot_center(i) + Vector2(0.0, -64.0), Color("#ffd9a0"))
				break
	# 2. Sawmill: drop carried logs into the pile and pick planks from the rack.
	if player_pos.distance_to(WorldView.SAWMILL_CENTER) <= SAWMILL_RADIUS:
		if carry_logs > 0:
			var log_space := log_capacity() - log_pile
			if log_space > 0:
				var dropped := mini(carry_logs, log_space)
				carry_logs -= dropped
				log_pile += dropped
				AudioManager.play("place", 1.10, -8.0)
				_float_text("+%d PILE" % dropped, WorldView.SAWMILL_DROP_POINT + Vector2(0.0, -70.0), Color("#ffd9a0"))
		if carry_planks < carry_cap() and plank_rack > 0:
			var picked := mini(plank_rack, carry_cap() - carry_planks)
			plank_rack -= picked
			carry_planks += picked
			AudioManager.play("pop", 1.22, -8.0)
			_float_text("+%d PLANKS" % picked, WorldView.SAWMILL_CENTER + Vector2(68.0, -74.0), Color("#ffe08a"))
	# 3. Workbenches: pick finished furniture or load a plank to start crafting.
	for i in workbenches:
		if player_pos.distance_to(world_view.workbench_center(i)) > WORKBENCH_RADIUS:
			continue
		if crafted.has(i):
			if carry_furniture < furniture_carry_cap():
				crafted.erase(i)
				craft_timers[i] = 0
				carry_furniture += 1
				_sync_workbench_views()
				AudioManager.play("pop", 1.25, -6.0)
				_float_text("+1 FURNITURE", world_view.workbench_center(i) + Vector2(0.0, -66.0), Color("#ffe08a"))
				break
		elif carry_planks > 0 and int(craft_timers[i]) == 0:
			carry_planks -= 1
			craft_timers[i] = int(level["craft_ticks"])
			_sync_workbench_views()
			AudioManager.play("place", 1.02, -8.0)
			Juice.dust(fx_layer, world_view.workbench_center(i) + Vector2(0.0, -16.0), Color("#fff1c4"))
			_float_text("CRAFTING", world_view.workbench_center(i) + Vector2(0.0, -66.0), Color("#ffd25a"))
			break
	# 4. Delivery counter: drop carried furniture into counter stock.
	if carry_furniture > 0 and player_pos.distance_to(WorldView.COUNTER_CENTER) <= COUNTER_RADIUS:
		var counter_space := counter_capacity() - counter_stock
		if counter_space > 0:
			var moved := mini(carry_furniture, counter_space)
			carry_furniture -= moved
			counter_stock += moved
			furniture_delivered += moved
			AudioManager.play("place", 1.05, -8.0)
			Juice.dust(fx_layer, WorldView.COUNTER_CENTER + Vector2(0.0, -40.0), Color("#ffe08a"))
			_float_text("+%d FURNITURE" % moved, WorldView.COUNTER_CENTER + Vector2(0.0, -112.0), Color("#bfe8ff"))
	# 5. Purchase pads: edge-triggered while standing on a pad.
	if pad_workbench.entered(player_pos, pad_workbench_pos(), PAD_RADIUS) and next_workbench_cost() >= 0:
		_try_buy_workbench()
	if pad_workshop.entered(player_pos, pad_workshop_pos(), PAD_RADIUS) and next_workshop_cost() >= 0:
		_try_upgrade_workshop()
	if pad_logger.entered(player_pos, pad_logger_pos(), PAD_RADIUS) \
			and not bool((workers["logger"] as Dictionary)["hired"]):
		_try_hire_logger()
	if pad_sawyer.entered(player_pos, pad_sawyer_pos(), PAD_RADIUS) \
			and not bool((workers["sawyer"] as Dictionary)["hired"]):
		_try_hire_sawyer()
	if pad_runner.entered(player_pos, pad_runner_pos(), PAD_RADIUS) \
			and not bool((workers["runner"] as Dictionary)["hired"]):
		_try_hire_runner()
	if pad_cashier.entered(player_pos, pad_cashier_pos(), PAD_RADIUS) and not cashier_hired:
		_try_hire_cashier()

	_sync_labels()
	if not finished:
		if earned >= int(level["goal_coins"]):
			_win()
		elif _is_stuck():
			_show_stuck()


func _try_buy_workbench() -> void:
	var cost := next_workbench_cost()
	if cost < 0:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("MAX WORKBENCH", pad_workbench_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_workbench_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	workbenches += 1
	craft_timers.append(0)
	workbenches_bought += 1
	world_view.set_workbenches(workbenches, max_workbenches_cap())
	_add_workbench_view(workbenches - 1, true)
	_sync_workbench_views()
	Juice.dust(fx_layer, pad_workbench_pos(), Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("+1 WORKBENCH", pad_workbench_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _try_upgrade_workshop() -> void:
	var cost := next_workshop_cost()
	if cost < 0:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("WORKSHOP MAX", pad_workshop_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_workshop_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	workshop_level += 1
	world_view.set_workshop(workshop_level, workshop_upgrade_count())
	Juice.dust(fx_layer, Vector2(360.0, 600.0), Color("#ffd76a"))
	AudioManager.play("unlock", 0.9, -4.0)
	_float_text("WORKSHOP LV %d" % workshop_level, pad_workshop_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _try_hire_logger() -> void:
	var w: Dictionary = workers["logger"]
	if bool(w["hired"]):
		return
	var cost := logger_cost()
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_logger_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	w["hired"] = true
	w["state"] = "idle"
	w["has_target"] = false
	w["carry"] = 0
	w["carry_kind"] = ""
	w["slot"] = -1
	w["pos"] = pad_logger_pos() + Vector2(0.0, 36.0)
	var wv = WorkerView.new()
	wv.setup(92.0, 1)
	wv.position = w["pos"]
	npc_layer.add_child(wv)
	w["view"] = wv
	wv.appear()
	Juice.dust(fx_layer, w["pos"], Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("LOGGER HIRED", pad_logger_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _try_hire_sawyer() -> void:
	var w: Dictionary = workers["sawyer"]
	if bool(w["hired"]):
		return
	var cost := sawyer_cost()
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_sawyer_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	w["hired"] = true
	w["state"] = "idle"
	w["has_target"] = false
	w["carry"] = 0
	w["pos"] = WorldView.SAWMILL_WORKER_POS
	var wv = WorkerView.new()
	wv.setup(92.0, 2)
	wv.position = w["pos"]
	npc_layer.add_child(wv)
	w["view"] = wv
	wv.appear()
	sawyer_timer = int(level["sawyer_ticks"])
	Juice.dust(fx_layer, w["pos"], Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("SAWYER HIRED", pad_sawyer_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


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
	w["hired"] = true
	w["state"] = "idle"
	w["has_target"] = false
	w["carry"] = 0
	w["carry_kind"] = ""
	w["slot"] = -1
	w["pos"] = pad_runner_pos() + Vector2(0.0, 36.0)
	var wv = WorkerView.new()
	wv.setup(92.0, 3)
	wv.position = w["pos"]
	npc_layer.add_child(wv)
	w["view"] = wv
	wv.appear()
	Juice.dust(fx_layer, w["pos"], Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("RUNNER HIRED", pad_runner_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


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
	Juice.dust(fx_layer, WorldView.COUNTER_CENTER + Vector2(0.0, -70.0), Color("#fff1b8"))
	AudioManager.play("unlock", 1.0, -4.0)
	_float_text("CASHIER HIRED", pad_cashier_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


# --- world tick (timers + sawmill + sawyer + queue) ------------------------

func _world_tick() -> void:
	if finished:
		return
	# 1. Timber plots regrow.
	var plots_changed := false
	for i in plots:
		if int(plot_timers[i]) > 0:
			plot_timers[i] = int(plot_timers[i]) - 1
			plots_changed = true
	if plots_changed:
		_sync_plots_view()

	# 2. Workbenches finish crafting furniture on their timer.
	for i in workbenches:
		if int(craft_timers[i]) > 0:
			craft_timers[i] = int(craft_timers[i]) - 1
			if int(craft_timers[i]) == 0 and not crafted.has(i):
				crafted.append(i)
				furniture_crafted += 1
				if i < workbench_views.size():
					var wv = workbench_views[i]
					if wv != null and is_instance_valid(wv):
						wv.hop()
				AudioManager.play("pop", 1.18, -10.0)
	crafted.sort()
	_sync_workbench_views()

	# 3. The player standing at the sawmill saws one log per tick onto the rack.
	if player_pos.distance_to(WorldView.SAWMILL_CENTER) <= SAWMILL_RADIUS \
			and log_pile > 0 and plank_rack < plank_capacity():
		log_pile -= 1
		plank_rack += 1
		planks_sawn += 1
		AudioManager.play("pop", 1.05, -14.0)

	# 4. Hired sawyer converts logs into planks on the sawyer interval.
	if bool((workers["sawyer"] as Dictionary)["hired"]):
		if sawyer_timer > 0:
			sawyer_timer -= 1
		if sawyer_timer == 0 and log_pile > 0 and plank_rack < plank_capacity():
			log_pile -= 1
			plank_rack += 1
			planks_sawn += 1
			sawyer_timer = int(level["sawyer_ticks"])
			AudioManager.play("pop", 1.10, -16.0)

	# 5. Customers arrive at the delivery counter until the queue is full.
	if queue_flow.tick_spawn(CUSTOMER_INTERVAL_TICKS):
		if queue.size() < queue_cap():
			_spawn_customer()
	# 6. The cashier (or the player at the counter) serves arrived customers.
	queue_flow.tick_serve()
	var player_at_counter := player_pos.distance_to(WorldView.COUNTER_CENTER) <= COUNTER_RADIUS
	var can_serve := cashier_hired or player_at_counter
	if queue_flow.serve_ready() and can_serve and counter_stock > 0 and not queue.is_empty() \
			and bool((queue[0] as Dictionary)["arrived"]):
		_serve_customer()
		var serve_ticks := PLAYER_SERVE_TICKS if player_at_counter else int(level["cashier_ticks"])
		queue_flow.start_serve(serve_ticks)

	_sync_labels()
	if not finished:
		if earned >= int(level["goal_coins"]):
			_win()
		elif _is_stuck():
			_show_stuck()


func _is_stuck() -> bool:
	if finished or earned >= int(level["goal_coins"]):
		return false
	if workbenches > 0:
		if plots > 0:
			return false
		if log_pile > 0 or plank_rack > 0 or carry_logs > 0 or carry_planks > 0 \
				or carry_furniture > 0 or counter_stock > 0:
			return false
		if not crafted.is_empty():
			return false
		for t in craft_timers:
			if int(t) > 0:
				return false
		return true
	if counter_stock > 0:
		return false
	if not crafted.is_empty():
		return false
	var costs: Array = level["workbench_costs"]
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
		"message": "Out of lumber and coins - the workshop is empty.",
		"hint": "Restart the round from the menu or press TRY AGAIN.",
	})
	ui_layer.add_child(overlay)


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
	_update_queue(delta)
	_update_leavers(delta)


func _update_queue(delta: float) -> void:
	var step := CUSTOMER_SPEED * delta
	for i in queue.size():
		var c: Dictionary = queue[i]
		var slot := mini(i, WorldView.QUEUE_SLOTS.size() - 1)
		var target: Vector2 = WorldView.QUEUE_SLOTS[slot]
		var pos: Vector2 = c["pos"]
		var view = c["view"]
		if pos.distance_to(target) > 1.0:
			c["arrived"] = false
			var prev_pos := pos
			pos = pos.move_toward(target, step)
			c["pos"] = pos
			if view != null and is_instance_valid(view):
				var step_vec := pos - prev_pos
				if view.has_method("set_facing"):
					if step_vec.y < -0.05:
						view.set_facing("back")
					elif step_vec.y > 0.05:
						view.set_facing("front")
			if pos.distance_to(target) <= 1.0:
				c["pos"] = target
				c["arrived"] = true
				if view != null and is_instance_valid(view):
					view.position = target
					view.rotation = 0.0
					view.scale = Vector2(0.95, 0.95)
					view.set_waiting(true)
			elif view != null and is_instance_valid(view):
				var phase := float(c["bob"]) + Time.get_ticks_msec() * 0.013
				view.position = pos + Vector2(-sin(phase) * 1.5, -absf(sin(phase)) * 4.5)
				view.rotation = sin(phase) * 0.075
				view.scale = Vector2(0.95 + sin(phase) * 0.035, 0.95 - sin(phase) * 0.03)
		else:
			c["pos"] = target
			if not bool(c["arrived"]):
				c["arrived"] = true
				if view != null and is_instance_valid(view):
					view.position = target
					view.rotation = 0.0
					view.scale = Vector2(0.95, 0.95)
					view.set_waiting(true)
			elif view != null and is_instance_valid(view):
				var phase2 := float(c["bob"]) + Time.get_ticks_msec() * 0.004
				view.position = target + Vector2(0.0, sin(phase2) * 1.5)


func _update_leavers(delta: float) -> void:
	for i in range(leavers.size() - 1, -1, -1):
		var l: Dictionary = leavers[i]
		var lpos: Vector2 = l["pos"]
		var exit_pt: Vector2 = l.get("exit", Vector2(1100.0, 1450.0))
		var lv = l["view"]
		var prev_lpos := lpos
		var step := CUSTOMER_SPEED * 1.15 * delta
		if lpos.distance_to(exit_pt) <= step:
			lpos = exit_pt
		else:
			lpos = lpos.move_toward(exit_pt, step)
		l["pos"] = lpos
		if lv != null and is_instance_valid(lv):
			var lstep := lpos - prev_lpos
			if lv.has_method("set_facing"):
				if lstep.y < -0.05:
					lv.set_facing("back")
				elif lstep.y > 0.05:
					lv.set_facing("front")
			var phase := Time.get_ticks_msec() * 0.02 + float(int(l["lane"]) % 4)
			lv.position = lpos + Vector2(-sin(phase) * 1.5, -absf(sin(phase)) * 4.0)
			lv.rotation = sin(phase) * 0.075
			lv.modulate.a = clampf((exit_pt.x - lpos.x) / 70.0, 0.0, 1.0)
		if lpos == exit_pt:
			if lv != null and is_instance_valid(lv):
				lv.queue_free()
			leavers.remove_at(i)


func _serve_customer() -> void:
	if queue.is_empty() or counter_stock <= 0:
		return
	var c: Dictionary = queue.pop_front()
	var view = c["view"]
	if view != null and is_instance_valid(view):
		view.set_has_furniture(true)
		view.set_waiting(false)
		var tw = view.create_tween()
		tw.tween_property(view, "scale", Vector2(1.08, 1.08), 0.10).set_ease(Tween.EASE_OUT)
		tw.tween_property(view, "scale", Vector2(0.95, 0.95), 0.14).set_ease(Tween.EASE_IN)
	var lane := customer_served_count
	customer_served_count += 1
	leavers.append({
		"view": view, "pos": c["pos"], "lane": lane,
		"exit": Vector2(1100.0, 1440.0 + float(lane % 4) * 22.0),
	})
	counter_stock -= 1
	var coins := int(level["furniture_value"])
	money += coins
	earned += coins
	furniture_sold += 1
	AudioManager.play("box_full", 1.08, -8.0)
	_float_text("+%d" % coins, WorldView.COUNTER_CENTER + Vector2(0.0, -116.0), Color("#ffe15a"))
	_punch_label(coins_label)


# --- hired helpers ---------------------------------------------------------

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
			if view.has_method("set_facing"):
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


func _set_worker_carry(w: Dictionary, kind: String) -> void:
	w["carry_kind"] = kind
	var view = w.get("view")
	if view != null and is_instance_valid(view) and view.has_method("set_carry"):
		view.set_carry(kind)


func _update_workers(delta: float) -> void:
	if finished:
		return
	_update_logger(delta)
	_update_runner(delta)


func _update_logger(delta: float) -> void:
	var w: Dictionary = workers["logger"]
	if not bool(w["hired"]):
		return
	if bool(w["has_target"]):
		_move_worker(w, delta, LOGGER_SPEED, _logger_arrive.bind(w))
		return
	_plan_logger(w)
	if bool(w["has_target"]):
		_move_worker(w, delta, LOGGER_SPEED, _logger_arrive.bind(w))


func _plan_logger(w: Dictionary) -> void:
	var carry := int(w["carry"])
	var ripe := _first_ripe_plot()
	if carry >= LOGGER_CARRY_CAP or (carry > 0 and ripe < 0):
		if log_pile < log_capacity():
			w["state"] = "to_sawmill"
			w["target"] = WorldView.SAWMILL_DROP_POINT
			w["has_target"] = true
		else:
			w["state"] = "idle"
		return
	if ripe >= 0:
		w["state"] = "to_plot"
		w["slot"] = ripe
		w["target"] = world_view.plot_center(ripe)
		w["has_target"] = true
		return
	if carry > 0 and log_pile < log_capacity():
		w["state"] = "to_sawmill"
		w["target"] = WorldView.SAWMILL_DROP_POINT
		w["has_target"] = true
	else:
		w["state"] = "idle"


func _logger_arrive(w: Dictionary) -> void:
	var state := str(w["state"])
	w["state"] = "idle"
	w["has_target"] = false
	if state == "to_plot":
		var idx := int(w["slot"])
		w["slot"] = -1
		if idx >= 0 and idx < plots and int(plot_timers[idx]) == 0 \
				and int(w["carry"]) < LOGGER_CARRY_CAP:
			plot_timers[idx] = int(level["regrow_ticks"])
			w["carry"] = int(w["carry"]) + 1
			logs_harvested += 1
			_set_worker_carry(w, "logs")
			_sync_plots_view()
			AudioManager.play("pop", 1.18, -12.0)
	elif state == "to_sawmill":
		var space := log_capacity() - log_pile
		if space > 0 and int(w["carry"]) > 0:
			var moved := mini(int(w["carry"]), space)
			w["carry"] = int(w["carry"]) - moved
			log_pile += moved
			_set_worker_carry(w, "logs" if int(w["carry"]) > 0 else "")
			AudioManager.play("place", 1.12, -12.0)
			_float_text("+%d PILE" % moved, WorldView.SAWMILL_DROP_POINT + Vector2(0.0, -64.0), Color("#ffd9a0"))


func _update_runner(delta: float) -> void:
	var w: Dictionary = workers["runner"]
	if not bool(w["hired"]):
		return
	if bool(w["has_target"]):
		_move_worker(w, delta, RUNNER_SPEED, _runner_arrive.bind(w))
		return
	_plan_runner(w)
	if bool(w["has_target"]):
		_move_worker(w, delta, RUNNER_SPEED, _runner_arrive.bind(w))


func _plan_runner(w: Dictionary) -> void:
	var carry := int(w["carry"])
	if carry < RUNNER_CARRY_CAP:
		var ready := _first_ready_workbench()
		if ready >= 0:
			w["state"] = "to_bench"
			w["slot"] = ready
			w["target"] = world_view.workbench_center(ready)
			w["has_target"] = true
			return
	if carry > 0 and counter_stock < counter_capacity():
		w["state"] = "to_counter"
		w["target"] = WorldView.COUNTER_CENTER
		w["has_target"] = true
		return
	w["state"] = "idle"


func _runner_arrive(w: Dictionary) -> void:
	var state := str(w["state"])
	w["state"] = "idle"
	w["has_target"] = false
	if state == "to_bench":
		var idx := int(w["slot"])
		w["slot"] = -1
		if idx >= 0 and idx < workbenches and crafted.has(idx) \
				and int(w["carry"]) < RUNNER_CARRY_CAP:
			crafted.erase(idx)
			craft_timers[idx] = 0
			w["carry"] = int(w["carry"]) + 1
			_set_worker_carry(w, "furniture")
			_sync_workbench_views()
			AudioManager.play("pop", 1.22, -12.0)
	elif state == "to_counter":
		var space := counter_capacity() - counter_stock
		if space > 0 and int(w["carry"]) > 0:
			var moved := mini(int(w["carry"]), space)
			w["carry"] = int(w["carry"]) - moved
			counter_stock += moved
			furniture_delivered += moved
			_set_worker_carry(w, "furniture" if int(w["carry"]) > 0 else "")
			AudioManager.play("place", 1.10, -12.0)
			_float_text("+%d FURNITURE" % moved, WorldView.COUNTER_CENTER + Vector2(0.0, -104.0), Color("#ffe08a"))


# --- labels / feedback -----------------------------------------------------

func _sync_labels() -> void:
	coins_label.text = "%d" % money
	carry_hud_label.text = "L%d P%d F%d" % [carry_logs, carry_planks, carry_furniture]
	workshop_label.text = "LV %d/%d" % [workshop_level, workshop_upgrade_count()]
	progress_label.text = "Earned %d / %d" % [earned, int(level["goal_coins"])]
	sawmill_label.text = "PILE %d  RACK %d" % [log_pile, plank_rack]
	counter_label.text = "STOCK %d  QUEUE %d" % [counter_stock, queue.size()]
	world_view.set_workshop(workshop_level, workshop_upgrade_count())
	world_view.set_workbenches(workbenches, max_workbenches_cap())
	world_view.set_sawmill(log_pile, log_capacity(), plank_rack, plank_capacity())
	world_view.set_counter(counter_stock, counter_capacity())
	_sync_pads()
	_sync_plots_view()
	_sync_workbench_views()
	var total_carry := carry_logs + carry_planks + carry_furniture
	carry_label.visible = total_carry > 0
	if total_carry > 0:
		var parts: Array = []
		if carry_logs > 0:
			parts.append("L%d" % carry_logs)
		if carry_planks > 0:
			parts.append("P%d" % carry_planks)
		if carry_furniture > 0:
			parts.append("F%d" % carry_furniture)
		carry_label.text = " ".join(parts)
	if player_view != null and is_instance_valid(player_view):
		if carry_furniture > 0:
			player_view.set_carry("furniture")
		elif carry_planks > 0:
			player_view.set_carry("planks")
		elif carry_logs > 0:
			player_view.set_carry("logs")
		else:
			player_view.set_carry("")
	_update_hint()


func _sync_pads() -> void:
	var pads: Array = []
	var wbcost := next_workbench_cost()
	_sync_pad(workbench_pad_label, pad_workbench_pos(), wbcost >= 0, "WORKBENCH", maxi(0, wbcost), money >= wbcost and wbcost >= 0, pads)
	var wscost := next_workshop_cost()
	_sync_pad(workshop_pad_label, pad_workshop_pos(), wscost >= 0, "WORKSHOP", maxi(0, wscost), money >= wscost and wscost >= 0, pads)
	var lcost := logger_cost()
	var l_hired := bool((workers["logger"] as Dictionary)["hired"])
	_sync_pad(logger_pad_label, pad_logger_pos(), not l_hired, "LOGGER", lcost, money >= lcost, pads)
	var scost := sawyer_cost()
	var s_hired := bool((workers["sawyer"] as Dictionary)["hired"])
	_sync_pad(sawyer_pad_label, pad_sawyer_pos(), not s_hired, "SAWYER", scost, money >= scost, pads)
	var rcost := runner_cost()
	var r_hired := bool((workers["runner"] as Dictionary)["hired"])
	_sync_pad(runner_pad_label, pad_runner_pos(), not r_hired, "RUNNER", rcost, money >= rcost, pads)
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
	if _is_stuck():
		hint_label.text = "Out of lumber and coins - open the menu to restart or press TRY AGAIN"
		return
	var text := "Drag to walk - harvest LOGS at the plots, saw PLANKS at the SAWMILL, craft at WORKBENCHES and deliver to the COUNTER"
	if carry_logs > 0:
		text = "Carry logs to the SAWMILL to saw them into planks"
	elif carry_planks > 0:
		text = "Load planks at a WORKBENCH to start crafting furniture"
	elif carry_furniture > 0:
		text = "Deliver furniture to the COUNTER for queued customers"
	elif _first_ready_workbench() >= 0:
		text = "Pick finished furniture from the WORKBENCH and take it to the COUNTER"
	elif log_pile > 0 and plank_rack == 0 and planks_sawn == 0:
		text = "Stand at the SAWMILL to saw logs into planks, then load a WORKBENCH"
	elif counter_stock > 0 and furniture_sold == 0:
		text = "Stand at the DELIVERY COUNTER to serve queued customers, or hire a CASHIER"
	elif furniture_sold > 0:
		text = "Keep the chain moving - buy workbenches and helpers at the pads"
	elif logs_harvested > 0 and log_pile == 0 and plank_rack == 0:
		text = "Take harvested logs to the SAWMILL to saw them into planks"
	if workshop_level >= workshop_upgrade_count() and workshop_upgrade_count() > 0:
		text = "Workshop fully upgraded - reach the coin goal as fast as you can"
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

	var lines: Array = ["%d coins earned  -  %d furniture sold  -  Workshop LV %d" % [earned, furniture_sold, workshop_level]]
	if mode == "daily":
		var rec := SaveManager.record_daily_win(GAME_ID, date_string, {
			"time_ms": elapsed_ms,
			"goal_coins": int(level["goal_coins"]),
			"workshop_level": workshop_level,
			"workbenches": workbenches,
			"logs_harvested": logs_harvested,
			"planks_sawn": planks_sawn,
			"furniture_crafted": furniture_crafted,
			"furniture_delivered": furniture_delivered,
			"furniture_sold": furniture_sold,
			"workbenches_bought": workbenches_bought,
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
		"title": "CARPENTRY COMPLETE!",
		"time_ms": elapsed_ms,
		"lines": lines,
	}
	var overlay: Control = WinOverlay.new()
	overlay.setup(info)
	ui_layer.add_child(overlay)
