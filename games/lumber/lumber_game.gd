extends Node2D
## Lumber Tycoon controller: the virtual joystick walks the mill hand through
## a river-fed sawmill chain. Gather floating logs from the pond, carry them
## to the sawmill intake, start circular saws that cut planks into the yard
## stack, haul planks from the stack to the truck dock and serve the truck
## queue. Buy saws, expand the yard and hire the gatherer/sawyer/forklift/
## dispatcher helpers at in-world purchase pads.
##
## The UX is guided: one objective at a time appears in the step card, a gold
## marker highlights the next station, and the camera frames the player
## together with the current target. Level economy comes from LumberGenerator.

const Gen := preload("res://games/lumber/lumber_generator.gd")
const Rules := preload("res://games/lumber/lumber_rules.gd")
const Daily := preload("res://core/daily_seed.gd")
const WorldView := preload("res://games/lumber/lumber_world_view.gd")
const HudView := preload("res://games/lumber/lumber_hud_view.gd")
const GuideView := preload("res://games/lumber/lumber_guide_view.gd")
const GuideMarker := preload("res://games/lumber/lumber_guide_marker.gd")
const JoystickView := preload("res://scripts/world/joystick_view.gd")
const WorkerView := preload("res://games/lumber/lumber_worker_view.gd")
const TruckView := preload("res://games/lumber/lumber_truck_view.gd")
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
const START_POS := Vector2(540.0, 1060.0)
const PAD_RADIUS := 52.0
const POND_RADIUS := 112.0
const SAWMILL_RADIUS := 112.0
const STACK_RADIUS := 104.0
const DOCK_RADIUS := 116.0
const TRUCK_SPEED := 240.0
const FIRST_TRUCK_TICKS := 4
const TRUCK_INTERVAL_TICKS := 8
const PLAYER_SERVE_TICKS := 4
const TRUCK_SPAWN_POINT := Vector2(1060.0, 1404.0)
const GATHERER_SPEED := 340.0
const FORKLIFT_SPEED := 380.0
const GATHERER_CARRY_CAP := 4
const FORKLIFT_CARRY_CAP := 2
const PICKUP_COOLDOWN_TICKS := 2
const CAMERA_ZOOM := 1.5
const CAMERA_ZOOM_MIN := 1.15
const GUIDE_STEPS := 7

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
var river_timer := 0
var log_pile := 0
var plank_stack := 0
var dock_stock := 0
var carry_logs := 0
var carry_planks := 0
var saws := 1
var saw_timers: Array = []
var yard_level := 0
var logs_gathered := 0
var logs_deposited := 0
var planks_cut := 0
var planks_picked := 0
var planks_hauled := 0
var planks_loaded := 0
var planks_sold := 0
var saws_bought := 0
var sawyer_timer := 0
var pickup_cd := 0
var pad_saw := PadZone.new()
var pad_yard := PadZone.new()
var pad_gatherer := PadZone.new()
var pad_sawyer := PadZone.new()
var pad_forklift := PadZone.new()
var pad_dispatcher := PadZone.new()
var queue_flow := QueueFlow.new()

# Hired helpers and truck queue.
var workers: Dictionary = {}
var dispatcher_hired := false
var dispatcher_view: Node2D = null
var trucks: Array = []
var leavers: Array = []
var truck_counter := 0
var truck_served_count := 0

# Guided progression.
var guide_index := 0
var guide_active := true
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
var dock_label: Label
var carry_label: Label
var saw_pad_label: Label
var yard_pad_label: Label
var gatherer_pad_label: Label
var sawyer_pad_label: Label
var forklift_pad_label: Label
var dispatcher_pad_label: Label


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
	pond = mini(int(level["starting_pond_logs"]), int(level["pond_capacity"]))
	river_timer = int(level["river_ticks"])
	log_pile = int(level["starting_logs"])
	plank_stack = 0
	dock_stock = 0
	carry_logs = 0
	carry_planks = 0
	saws = int(level["starting_saws"])
	saw_timers = []
	for _i in saws:
		saw_timers.append(0)
	yard_level = 0
	logs_gathered = 0
	logs_deposited = 0
	planks_cut = 0
	planks_picked = 0
	planks_hauled = 0
	planks_loaded = 0
	planks_sold = 0
	saws_bought = 0
	sawyer_timer = 0
	pickup_cd = 0
	pad_saw.reset()
	pad_yard.reset()
	pad_gatherer.reset()
	pad_sawyer.reset()
	pad_forklift.reset()
	pad_dispatcher.reset()
	workers = {
		"gatherer": _new_worker_state(),
		"sawyer": _new_worker_state(),
		"forklift": _new_worker_state(),
	}
	dispatcher_hired = false
	dispatcher_view = null
	trucks = []
	leavers = []
	queue_flow.reset(FIRST_TRUCK_TICKS)
	truck_counter = 0
	truck_served_count = 0
	guide_index = 0
	guide_active = true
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


func _new_worker_state() -> Dictionary:
	return {
		"hired": false, "view": null, "pos": Vector2.ZERO, "target": Vector2.ZERO,
		"has_target": false, "state": "idle", "carry": 0, "carry_kind": "",
		"slot": -1, "phase": 0.0,
	}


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


func dock_capacity() -> int:
	return int(level["dock_capacity"]) + yard_level * int(level["yard_upgrade_dock"])


func carry_cap() -> int:
	return int(level["carry_capacity"]) + yard_level * int(level["yard_upgrade_carry"])


func plank_carry_cap() -> int:
	return int(level["plank_carry"]) + yard_level * int(level["yard_upgrade_carry"])


func queue_cap() -> int:
	return mini(int(level["queue_capacity"]), WorldView.QUEUE_SLOTS.size())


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


func gatherer_cost() -> int:
	return Rules.gatherer_cost(level)


func sawyer_cost() -> int:
	return Rules.sawyer_cost(level)


func forklift_cost() -> int:
	return Rules.forklift_cost(level)


func dispatcher_cost() -> int:
	return Rules.dispatcher_cost(level)


func pad_saw_pos() -> Vector2:
	return Vector2(420.0, 1010.0)


## The yard expansion pad moves down the yard bay row as tiers are bought.
func pad_yard_pos() -> Vector2:
	return Vector2(170.0 + float(yard_level) * 92.0, 1080.0)


func pad_gatherer_pos() -> Vector2:
	return Vector2(170.0, 1270.0)


func pad_sawyer_pos() -> Vector2:
	return Vector2(910.0, 752.0)


func pad_forklift_pos() -> Vector2:
	return Vector2(520.0, 1170.0)


func pad_dispatcher_pos() -> Vector2:
	return Vector2(430.0, 1380.0)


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

	# The playfield renders through a zoomed SubViewport camera so the world
	# scrolls with the player while the frame, HUD and joystick stay fixed.
	world_viewport = SubViewport.new()
	world_viewport.size = Vector2i(int(WorldView.PLAY_RECT.size.x), int(WorldView.PLAY_RECT.size.y))
	world_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world_viewport.disable_3d = true
	add_child(world_viewport)

	world_view = WorldView.new()
	world_view.configure(
		yard_level, saws, max_saws_cap(),
		pond, pond_capacity(), log_pile, log_capacity(),
		plank_stack, plank_capacity(), dock_stock, dock_capacity(),
		saw_timers, int(level["saw_ticks"]), yard_upgrade_count())
	world_viewport.add_child(world_view)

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

	# Guided objective card, fixed on the UI layer (one objective at a time).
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

	pond_label = _station_label("POND 0/10", Rect2(124.0, 728.0, 272.0, 28.0), Color("#d6f1ff"))
	sawmill_label = _station_label("INTAKE 0/10  SAWS 1", Rect2(418.0, 604.0, 300.0, 28.0), Color("#ffe6a8"))
	stack_label = _station_label("STACK 0/6", Rect2(702.0, 766.0, 244.0, 28.0), Color("#ffe6a8"))
	dock_label = _station_label("DOCK 0/4  TRUCKS 0", Rect2(608.0, 1182.0, 300.0, 28.0), Color("#ffe6a8"))

	saw_pad_label = _pad_label()
	yard_pad_label = _pad_label()
	gatherer_pad_label = _pad_label()
	sawyer_pad_label = _pad_label()
	forklift_pad_label = _pad_label()
	dispatcher_pad_label = _pad_label()

	carry_label = _station_label("", Rect2(player_pos.x - 90.0, player_pos.y - 130.0, 180.0, 32.0), Color("#ffe15a"))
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
	_update_workers(delta)
	_update_trucks(delta)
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


func _update_camera(delta: float) -> void:
	if world_camera == null:
		return
	var focus := player_pos
	var desired_zoom := CAMERA_ZOOM
	if guide_active and guide_target != Vector2.ZERO:
		var dist := player_pos.distance_to(guide_target)
		if dist > 220.0:
			# Frame the player together with the next objective.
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


## Keep the carry badge attached to the player but inside the visible camera rect.
func _clamped_carry_label_pos() -> Vector2:
	var target := player_root.position + Vector2(-90.0, -130.0)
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
	# 1. River pond: pick up one floating log while the carry bag has room.
	if player_pos.distance_to(WorldView.POND_CENTER) <= POND_RADIUS \
			and pond > 0 and carry_logs < carry_cap() and pickup_cd == 0:
		pond -= 1
		carry_logs += 1
		logs_gathered += 1
		pickup_cd = PICKUP_COOLDOWN_TICKS
		AudioManager.play("pop", 1.12, -6.0)
		_float_text("+1 LOG", WorldView.POND_CENTER + Vector2(0.0, -90.0), Color("#d6f1ff"))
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
	# 4. Truck dock: drop carried planks into the dock stock.
	if carry_planks > 0 and player_pos.distance_to(WorldView.DOCK_CENTER) <= DOCK_RADIUS:
		var dock_space := dock_capacity() - dock_stock
		if dock_space > 0:
			var moved := mini(carry_planks, dock_space)
			carry_planks -= moved
			dock_stock += moved
			planks_loaded += moved
			planks_hauled += moved
			AudioManager.play("place", 1.05, -8.0)
			Juice.dust(fx_layer, WorldView.DOCK_CENTER + Vector2(0.0, -40.0), Color("#ffe08a"))
			_float_text("+%d PLANKS" % moved, WorldView.DOCK_CENTER + Vector2(0.0, -112.0), Color("#bfe8ff"))
	# 5. Purchase pads: edge-triggered while standing on a pad.
	if pad_saw.entered(player_pos, pad_saw_pos(), PAD_RADIUS) and next_saw_cost() >= 0:
		_try_buy_saw()
	if pad_yard.entered(player_pos, pad_yard_pos(), PAD_RADIUS) and next_yard_cost() >= 0:
		_try_upgrade_yard()
	if pad_gatherer.entered(player_pos, pad_gatherer_pos(), PAD_RADIUS) \
			and not bool((workers["gatherer"] as Dictionary)["hired"]):
		_try_hire_gatherer()
	if pad_sawyer.entered(player_pos, pad_sawyer_pos(), PAD_RADIUS) \
			and not bool((workers["sawyer"] as Dictionary)["hired"]):
		_try_hire_sawyer()
	if pad_forklift.entered(player_pos, pad_forklift_pos(), PAD_RADIUS) \
			and not bool((workers["forklift"] as Dictionary)["hired"]):
		_try_hire_forklift()
	if pad_dispatcher.entered(player_pos, pad_dispatcher_pos(), PAD_RADIUS) and not dispatcher_hired:
		_try_hire_dispatcher()

	_sync_labels()
	_check_end()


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
	Juice.dust(fx_layer, Vector2(360.0, 600.0), Color("#ffd76a"))
	AudioManager.play("unlock", 0.9, -4.0)
	_float_text("YARD LV %d" % yard_level, pad_yard_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _spawn_worker_view(key: String, variant: int, pos: Vector2, p_size: float = 92.0) -> void:
	var w: Dictionary = workers[key]
	w["hired"] = true
	w["state"] = "idle"
	w["has_target"] = false
	w["carry"] = 0
	w["carry_kind"] = ""
	w["slot"] = -1
	w["pos"] = pos
	var wv = WorkerView.new()
	wv.setup(p_size, variant)
	wv.position = pos
	npc_layer.add_child(wv)
	w["view"] = wv
	wv.appear()


func _try_hire_gatherer() -> void:
	var w: Dictionary = workers["gatherer"]
	if bool(w["hired"]):
		return
	var cost := gatherer_cost()
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_gatherer_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	_spawn_worker_view("gatherer", 1, pad_gatherer_pos() + Vector2(0.0, 36.0))
	Juice.dust(fx_layer, pad_gatherer_pos(), Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("GATHERER HIRED", pad_gatherer_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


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
	_spawn_worker_view("sawyer", 2, WorldView.SAWMILL_WORKER_POS)
	sawyer_timer = int(level["sawyer_ticks"])
	Juice.dust(fx_layer, WorldView.SAWMILL_WORKER_POS, Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("SAWYER HIRED", pad_sawyer_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _try_hire_forklift() -> void:
	var w: Dictionary = workers["forklift"]
	if bool(w["hired"]):
		return
	var cost := forklift_cost()
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_forklift_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	_spawn_worker_view("forklift", 3, pad_forklift_pos() + Vector2(0.0, 36.0))
	Juice.dust(fx_layer, pad_forklift_pos(), Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("FORKLIFT HIRED", pad_forklift_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _try_hire_dispatcher() -> void:
	if dispatcher_hired:
		return
	var cost := dispatcher_cost()
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_dispatcher_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	dispatcher_hired = true
	world_view.set_dispatcher(true)
	var wv = WorkerView.new()
	wv.setup(92.0, 4)
	wv.position = WorldView.DOCK_WORKER_POS
	npc_layer.add_child(wv)
	wv.appear()
	dispatcher_view = wv
	Juice.dust(fx_layer, WorldView.DOCK_WORKER_POS, Color("#fff1b8"))
	AudioManager.play("unlock", 1.0, -4.0)
	_float_text("DISPATCHER HIRED", pad_dispatcher_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


# --- world tick ------------------------------------------------------------

func _world_tick() -> void:
	if finished:
		return
	if pickup_cd > 0:
		pickup_cd -= 1

	# 1. River current floats one log into the pond on its interval.
	if river_timer > 0:
		river_timer -= 1
	if river_timer == 0:
		if pond < pond_capacity():
			pond += 1
			river_timer = int(level["river_ticks"])
		else:
			river_timer = 0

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

	# 3. The player standing at the sawmill starts one free saw per tick.
	if player_pos.distance_to(WorldView.SAWMILL_CENTER) <= SAWMILL_RADIUS and log_pile > 0:
		var idx := _first_free_saw()
		if idx >= 0:
			log_pile -= 1
			saw_timers[idx] = int(level["saw_ticks"])
			AudioManager.play("place", 1.02, -10.0)
			Juice.dust(fx_layer, WorldView.SAWMILL_CENTER + Vector2(0.0, -20.0), Color("#fff1c4"))
			_float_text("SAWING", WorldView.SAWMILL_CENTER + Vector2(0.0, -108.0), Color("#ffd25a"))

	# 4. Hired sawyer starts a free saw from the intake on its interval.
	if bool((workers["sawyer"] as Dictionary)["hired"]):
		if sawyer_timer > 0:
			sawyer_timer -= 1
		if sawyer_timer == 0 and log_pile > 0 and _first_free_saw() >= 0:
			var sidx := _first_free_saw()
			log_pile -= 1
			saw_timers[sidx] = int(level["saw_ticks"])
			sawyer_timer = int(level["sawyer_ticks"])
			AudioManager.play("place", 1.08, -14.0)

	# 5. Trucks arrive at the loading dock until the queue is full.
	if queue_flow.tick_spawn(TRUCK_INTERVAL_TICKS):
		if trucks.size() < queue_cap():
			_spawn_truck()
	# 6. The dispatcher (or the player at the dock) serves arrived trucks.
	queue_flow.tick_serve()
	var player_at_dock := player_pos.distance_to(WorldView.DOCK_CENTER) <= DOCK_RADIUS
	var can_serve := dispatcher_hired or player_at_dock
	if queue_flow.serve_ready() and can_serve and dock_stock > 0 and not trucks.is_empty() \
			and bool((trucks[0] as Dictionary)["arrived"]):
		_serve_truck()
		var serve_ticks := PLAYER_SERVE_TICKS if player_at_dock else int(level["dispatcher_ticks"])
		queue_flow.start_serve(serve_ticks)

	_sync_labels()
	_check_end()


func _is_stuck() -> bool:
	if finished or earned >= int(level["goal_coins"]):
		return false
	if saws > 0:
		return false
	if plank_stack > 0 or dock_stock > 0 or carry_planks > 0:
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


func _update_trucks(delta: float) -> void:
	if finished:
		return
	_update_queue(delta)
	_update_leavers(delta)


func _update_queue(delta: float) -> void:
	var step := TRUCK_SPEED * delta
	for i in trucks.size():
		var c: Dictionary = trucks[i]
		var slot := mini(i, WorldView.QUEUE_SLOTS.size() - 1)
		var target: Vector2 = WorldView.QUEUE_SLOTS[slot]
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


func _update_leavers(delta: float) -> void:
	for i in range(leavers.size() - 1, -1, -1):
		var l: Dictionary = leavers[i]
		var lpos: Vector2 = l["pos"]
		var exit_pt: Vector2 = l.get("exit", Vector2(1120.0, 1404.0))
		var lv = l["view"]
		var step := TRUCK_SPEED * 1.15 * delta
		if lpos.distance_to(exit_pt) <= step:
			lpos = exit_pt
		else:
			lpos = lpos.move_toward(exit_pt, step)
		l["pos"] = lpos
		if lv != null and is_instance_valid(lv):
			lv.position = lpos + Vector2(0.0, sin(Time.get_ticks_msec() * 0.02 + float(int(l["lane"]) % 4)) * 2.0)
			lv.modulate.a = clampf((exit_pt.x - lpos.x) / 70.0, 0.0, 1.0)
		if lpos == exit_pt:
			if lv != null and is_instance_valid(lv):
				lv.queue_free()
			leavers.remove_at(i)


func _serve_truck() -> void:
	if trucks.is_empty() or dock_stock <= 0:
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
		"exit": Vector2(1120.0, 1396.0 + float(lane % 4) * 22.0),
	})
	dock_stock -= 1
	var coins := int(level["plank_value"])
	money += coins
	earned += coins
	planks_sold += 1
	AudioManager.play("box_full", 1.08, -8.0)
	_float_text("+%d" % coins, WorldView.DOCK_CENTER + Vector2(0.0, -116.0), Color("#ffe15a"))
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


func _set_worker_carry(w: Dictionary, kind: String, count: int = 1) -> void:
	w["carry_kind"] = kind
	var view = w.get("view")
	if view != null and is_instance_valid(view) and view.has_method("set_carry"):
		view.set_carry(kind, count if kind != "" else 0)


func _update_workers(delta: float) -> void:
	if finished:
		return
	_update_gatherer(delta)
	_update_forklift(delta)


func _update_gatherer(delta: float) -> void:
	var w: Dictionary = workers["gatherer"]
	if not bool(w["hired"]):
		return
	if bool(w["has_target"]):
		_move_worker(w, delta, GATHERER_SPEED, _gatherer_arrive.bind(w))
		return
	_plan_gatherer(w)
	if bool(w["has_target"]):
		_move_worker(w, delta, GATHERER_SPEED, _gatherer_arrive.bind(w))


func _plan_gatherer(w: Dictionary) -> void:
	var carry := int(w["carry"])
	if carry >= GATHERER_CARRY_CAP or (carry > 0 and pond <= 0):
		if log_pile < log_capacity():
			w["state"] = "to_sawmill"
			w["target"] = WorldView.SAWMILL_DROP_POINT
			w["has_target"] = true
		else:
			w["state"] = "idle"
		return
	if pond > 0:
		w["state"] = "to_pond"
		w["target"] = WorldView.POND_CENTER
		w["has_target"] = true
		return
	if carry > 0 and log_pile < log_capacity():
		w["state"] = "to_sawmill"
		w["target"] = WorldView.SAWMILL_DROP_POINT
		w["has_target"] = true
	else:
		w["state"] = "idle"


func _gatherer_arrive(w: Dictionary) -> void:
	var state := str(w["state"])
	w["state"] = "idle"
	w["has_target"] = false
	if state == "to_pond":
		if pond > 0 and int(w["carry"]) < GATHERER_CARRY_CAP:
			pond -= 1
			w["carry"] = int(w["carry"]) + 1
			logs_gathered += 1
			_set_worker_carry(w, "logs", int(w["carry"]))
			AudioManager.play("pop", 1.18, -12.0)
	elif state == "to_sawmill":
		var space := log_capacity() - log_pile
		if space > 0 and int(w["carry"]) > 0:
			var moved := mini(int(w["carry"]), space)
			w["carry"] = int(w["carry"]) - moved
			log_pile += moved
			logs_deposited += moved
			_set_worker_carry(w, "logs" if int(w["carry"]) > 0 else "", int(w["carry"]))
			AudioManager.play("place", 1.12, -12.0)
			_float_text("+%d INTAKE" % moved, WorldView.SAWMILL_DROP_POINT + Vector2(0.0, -64.0), Color("#ffd9a0"))


func _update_forklift(delta: float) -> void:
	var w: Dictionary = workers["forklift"]
	if not bool(w["hired"]):
		return
	if bool(w["has_target"]):
		_move_worker(w, delta, FORKLIFT_SPEED, _forklift_arrive.bind(w))
		return
	_plan_forklift(w)
	if bool(w["has_target"]):
		_move_worker(w, delta, FORKLIFT_SPEED, _forklift_arrive.bind(w))


func _plan_forklift(w: Dictionary) -> void:
	var carry := int(w["carry"])
	if carry < FORKLIFT_CARRY_CAP and plank_stack > 0:
		w["state"] = "to_stack"
		w["target"] = WorldView.STACK_CENTER
		w["has_target"] = true
		return
	if carry > 0 and dock_stock < dock_capacity():
		w["state"] = "to_dock"
		w["target"] = WorldView.DOCK_CENTER
		w["has_target"] = true
		return
	w["state"] = "idle"


func _forklift_arrive(w: Dictionary) -> void:
	var state := str(w["state"])
	w["state"] = "idle"
	w["has_target"] = false
	if state == "to_stack":
		if plank_stack > 0 and int(w["carry"]) < FORKLIFT_CARRY_CAP:
			plank_stack -= 1
			w["carry"] = int(w["carry"]) + 1
			_set_worker_carry(w, "planks", int(w["carry"]))
			AudioManager.play("pop", 1.22, -12.0)
	elif state == "to_dock":
		var space := dock_capacity() - dock_stock
		if space > 0 and int(w["carry"]) > 0:
			var moved := mini(int(w["carry"]), space)
			w["carry"] = int(w["carry"]) - moved
			dock_stock += moved
			planks_hauled += moved
			planks_loaded += moved
			_set_worker_carry(w, "planks" if int(w["carry"]) > 0 else "", int(w["carry"]))
			AudioManager.play("place", 1.10, -12.0)
			_float_text("+%d PLANKS" % moved, WorldView.DOCK_CENTER + Vector2(0.0, -104.0), Color("#ffe08a"))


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
			return planks_picked >= 1
		4:
			return planks_loaded >= 1
		5:
			return planks_sold >= 1
		6:
			return saws > int(level["starting_saws"])
	return false


func _recommended_target() -> Vector2:
	if carry_logs > 0 and log_pile < log_capacity():
		return WorldView.SAWMILL_CENTER
	if carry_planks > 0 and dock_stock < dock_capacity():
		return WorldView.DOCK_CENTER
	if dock_stock > 0:
		return WorldView.DOCK_CENTER
	if plank_stack > 0:
		return WorldView.STACK_CENTER
	if log_pile > 0:
		return WorldView.SAWMILL_CENTER
	if pond > 0 and carry_logs == 0 and log_pile < log_capacity():
		return WorldView.POND_CENTER
	if next_saw_cost() >= 0 and money >= next_saw_cost() and saws < max_saws_cap():
		return pad_saw_pos()
	return WorldView.SAWMILL_CENTER


func _guide_info() -> Dictionary:
	var goal := int(level["goal_coins"])
	match guide_index:
		0:
			var done := logs_gathered >= 1
			return {
				"step": "STEP 1/%d" % GUIDE_STEPS,
				"title": "Gather logs from the river POND",
				"progress": "Logs gathered %d/1" % (1 if done else 0),
				"fraction": 1.0 if done else 0.0,
				"target": WorldView.POND_CENTER,
			}
		1:
			var done1 := logs_deposited >= 1
			return {
				"step": "STEP 2/%d" % GUIDE_STEPS,
				"title": "Carry the logs to the SAWMILL",
				"progress": "Logs delivered %d/1" % (1 if done1 else 0),
				"fraction": 1.0 if done1 else 0.0,
				"target": WorldView.SAWMILL_CENTER,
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
			}
		3:
			var done3 := planks_picked >= 1
			return {
				"step": "STEP 4/%d" % GUIDE_STEPS,
				"title": "Pick planks from the YARD STACK",
				"progress": "Planks picked %d/1" % (1 if done3 else 0),
				"fraction": 1.0 if done3 else 0.0,
				"target": WorldView.STACK_CENTER,
			}
		4:
			var done4 := planks_loaded >= 1
			return {
				"step": "STEP 5/%d" % GUIDE_STEPS,
				"title": "Load the planks at the TRUCK DOCK",
				"progress": "Planks loaded %d/1" % (1 if done4 else 0),
				"fraction": 1.0 if done4 else 0.0,
				"target": WorldView.DOCK_CENTER,
			}
		5:
			var done5 := planks_sold >= 1
			return {
				"step": "STEP 6/%d" % GUIDE_STEPS,
				"title": "Serve a waiting truck at the DOCK",
				"progress": "Planks sold %d/1" % (1 if done5 else 0),
				"fraction": 1.0 if done5 else 0.0,
				"target": WorldView.DOCK_CENTER,
			}
		6:
			var done6 := saws > int(level["starting_saws"])
			if done6:
				return {
					"step": "STEP 7/%d" % GUIDE_STEPS,
					"title": "Second SAW bought!",
					"progress": "Saws %d  -  keep the mill running" % saws,
					"fraction": 1.0,
					"target": pad_saw_pos(),
				}
			var cost := next_saw_cost()
			if cost >= 0 and money >= cost:
				return {
					"step": "STEP 7/%d" % GUIDE_STEPS,
					"title": "Buy a second SAW at the SAW pad",
					"progress": "You have %d coins - buy a SAW for %d" % [money, cost],
					"fraction": 1.0,
					"target": pad_saw_pos(),
				}
			# Not affordable yet: keep the player on the production/sale loop
			# until the next saw is within reach, then point at the SAW pad.
			var target_cost := maxi(0, cost)
			var missing := maxi(1, target_cost - money)
			var coins_frac := clampf(float(money) / float(maxi(1, target_cost)), 0.0, 1.0) if target_cost > 0 else 0.0
			return {
				"step": "STEP 7/%d" % GUIDE_STEPS,
				"title": "Sell planks - %d more coins for a SAW" % missing,
				"progress": "Coins %d / %d  -  follow the marker" % [money, target_cost],
				"fraction": coins_frac,
				"target": _recommended_target(),
			}
	return {
		"step": "GOAL",
		"title": "Reach %d coins - keep the mill running" % goal,
		"progress": "Earned %d / %d" % [earned, goal],
		"fraction": clampf(float(earned) / float(maxi(1, goal)), 0.0, 1.0),
		"target": _recommended_target(),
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
	guide_active = true
	guide_target = info["target"] as Vector2
	guide_step_label.text = str(info["step"])
	guide_title_label.text = str(info["title"])
	guide_progress_label.text = str(info["progress"])
	guide_view.set_step(guide_index, GUIDE_STEPS, float(info["fraction"]))
	guide_marker.set_guide(guide_active, guide_target, player_pos)


func _sync_guide_marker() -> void:
	if guide_marker == null:
		return
	var info := _guide_info()
	guide_target = info["target"] as Vector2
	guide_marker.set_guide(guide_active, guide_target, player_pos)


# --- labels / feedback -----------------------------------------------------

func _sync_labels() -> void:
	coins_label.text = "%d" % money
	carry_hud_label.text = "L%d P%d" % [carry_logs, carry_planks]
	yard_label.text = "LV %d/%d" % [yard_level, yard_upgrade_count()]
	progress_label.text = "Earned %d / %d" % [earned, int(level["goal_coins"])]
	pond_label.text = "POND %d/%d" % [pond, pond_capacity()]
	sawmill_label.text = "INTAKE %d/%d  SAWS %d" % [log_pile, log_capacity(), saws]
	stack_label.text = "STACK %d/%d" % [plank_stack, plank_capacity()]
	dock_label.text = "DOCK %d/%d  TRUCKS %d" % [dock_stock, dock_capacity(), trucks.size()]
	world_view.set_yard(yard_level, yard_upgrade_count())
	world_view.set_saws(saws, max_saws_cap(), saw_timers)
	world_view.set_pond(pond, pond_capacity())
	world_view.set_sawmill(log_pile, log_capacity())
	world_view.set_stack(plank_stack, plank_capacity())
	world_view.set_dock(dock_stock, dock_capacity())
	world_view.set_dispatcher(dispatcher_hired)
	_sync_pads()
	var total_carry := carry_logs + carry_planks
	carry_label.visible = total_carry > 0
	if total_carry > 0:
		var parts: Array = []
		if carry_logs > 0:
			parts.append("L%d" % carry_logs)
		if carry_planks > 0:
			parts.append("P%d" % carry_planks)
		carry_label.text = " ".join(parts)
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
	var saw_cost := next_saw_cost()
	_sync_pad(saw_pad_label, pad_saw_pos(), saw_cost >= 0, "SAW", maxi(0, saw_cost), money >= saw_cost and saw_cost >= 0, pads)
	var yard_cost := next_yard_cost()
	_sync_pad(yard_pad_label, pad_yard_pos(), yard_cost >= 0, "YARD", maxi(0, yard_cost), money >= yard_cost and yard_cost >= 0, pads)
	var gcost := gatherer_cost()
	var g_hired := bool((workers["gatherer"] as Dictionary)["hired"])
	_sync_pad(gatherer_pad_label, pad_gatherer_pos(), not g_hired, "GATHERER", gcost, money >= gcost, pads)
	var scost := sawyer_cost()
	var s_hired := bool((workers["sawyer"] as Dictionary)["hired"])
	_sync_pad(sawyer_pad_label, pad_sawyer_pos(), not s_hired, "SAWYER", scost, money >= scost, pads)
	var fcost := forklift_cost()
	var f_hired := bool((workers["forklift"] as Dictionary)["hired"])
	_sync_pad(forklift_pad_label, pad_forklift_pos(), not f_hired, "FORKLIFT", fcost, money >= fcost, pads)
	var dcost := dispatcher_cost()
	_sync_pad(dispatcher_pad_label, pad_dispatcher_pos(), not dispatcher_hired, "DISPATCHER", dcost, money >= dcost, pads)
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
		hint_label.text = "Buy saws, expand the yard and hire helpers at the pads - reach the coin goal fast!"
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

	var lines: Array = ["%d coins earned  -  %d planks sold  -  Yard LV %d" % [earned, planks_sold, yard_level]]
	if mode == "daily":
		var rec := SaveManager.record_daily_win(GAME_ID, date_string, {
			"time_ms": elapsed_ms,
			"goal_coins": int(level["goal_coins"]),
			"yard_level": yard_level,
			"saws": saws,
			"logs_gathered": logs_gathered,
			"planks_cut": planks_cut,
			"planks_hauled": planks_hauled,
			"planks_sold": planks_sold,
			"saws_bought": saws_bought,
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
