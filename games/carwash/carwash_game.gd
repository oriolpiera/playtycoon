extends Node2D
## Car Wash Tycoon controller (movement prototype): the virtual joystick walks
## the car wash crew around a lot with a queue road and up to three wash bays.
## Cars drive in from the right, queue at the top road, and load into an empty
## bay when the player stands at its entry (or automatically with the pre-rinse
## helper). Each car advances through four stages (pre-rinse, soap, rinse,
## polish) by working the glowing station for the current stage: standing there
## while the 100 ms tick runs fills the stage progress. The last stage pays the
## car (+ polish bonus when the polish helper is hired). Purchase pads build
## bays and hire one helper per wash stage: the pre-rinse helper also auto-loads
## queued cars, and the polish helper also adds the payment bonus.
## The level economy (goal, prices, helper costs) comes from CarwashGenerator.

const Gen := preload("res://games/carwash/carwash_generator.gd")
const Daily := preload("res://core/daily_seed.gd")
const WorldView := preload("res://games/carwash/carwash_world_view.gd")
const HudView := preload("res://games/carwash/carwash_hud_view.gd")
const JoystickView := preload("res://scripts/world/joystick_view.gd")
const WorkerView := preload("res://games/carwash/carwash_worker_view.gd")
const CarView := preload("res://games/carwash/carwash_car_view.gd")
const CustomerView := preload("res://games/carwash/carwash_customer_view.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")
const Backdrop := preload("res://scripts/ui/arcade_backdrop.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")

const GAME_ID := "carwash"
const PLAYER_SPEED := 430.0
const JOYSTICK_RADIUS := 110.0
const JOYSTICK_DEADZONE := 0.18
const PLAY_MIN := Vector2(112.0, 440.0)
const PLAY_MAX := Vector2(968.0, 1510.0)
const START_POS := Vector2(520.0, 900.0)
const PAD_RADIUS := 52.0
const STAGE_COUNT := 4
const HELPER_COUNT := 4
const HELPER_KEYS := ["pre_rinse", "soap", "rinse", "polish"]
const HELPER_NAMES := ["PRE-RINSE", "SOAP", "RINSE", "POLISH"]
const HELPER_VARIANTS := [2, 1, 4, 3]
const PAD_HELPER_POS := [
	Vector2(240.0, 1450.0), Vector2(440.0, 1450.0),
	Vector2(640.0, 1450.0), Vector2(840.0, 1450.0),
]
const STAGE_RADIUS := 82.0
const LOAD_RADIUS := 118.0
const CAR_SPAWN_POINT := Vector2(1060.0, 555.0)
const CAR_QUEUE_SPEED := 560.0
const CAR_TUNNEL_SPEED := 520.0
const CAR_EXIT_SPEED := 620.0
const HELPER_SPEED := 390.0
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
var bays := 1
var bay_stage: Array = []
var bay_progress: Array = []
var bay_views: Array = []
var bay_customers: Array = []
var bay_view_pos: Array = []
var queue: Array = []
var leavers: Array = []
var cars_washed := 0
var stage_works := 0
var cars_loaded := 0
var bays_bought := 0
var car_counter := 0
var pad_bay := PadZone.new()
var pad_helpers: Array = [PadZone.new(), PadZone.new(), PadZone.new(), PadZone.new()]
var queue_flow := QueueFlow.new()

# Hired station helpers: pre-rinse, soap, rinse, polish.
var workers: Dictionary = {}
var helper_hired: Array = [false, false, false, false]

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
var cars_label: Label
var facility_label: Label
var queue_label: Label
var bay_pad_label: Label
var helper_pad_labels: Array = []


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
	bays = mini(int(level["starting_bays"]), WorldView.BAY_Y.size())
	bay_stage = []
	bay_progress = []
	bay_views = []
	bay_customers = []
	bay_view_pos = []
	for _i in bays:
		bay_stage.append(-1)
		bay_progress.append(0)
		bay_views.append(null)
		bay_customers.append(null)
		bay_view_pos.append(Vector2.ZERO)
	queue = []
	leavers = []
	cars_washed = 0
	stage_works = 0
	cars_loaded = 0
	bays_bought = 0
	car_counter = 0
	pad_bay.reset()
	for h in HELPER_COUNT:
		(pad_helpers[h] as PadZone).reset()
	queue_flow.reset(int(level["first_arrival_ticks"]))
	helper_hired = [false, false, false, false]
	workers = {}
	for h in HELPER_COUNT:
		var key: String = HELPER_KEYS[h]
		workers[key] = {
			"hired": false,
			"pos": pad_helper_pos(h) + Vector2(0.0, -32.0),
			"target": Vector2.ZERO, "has_target": false,
			"view": null, "phase": 0.0,
		}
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


# --- layout / economy helpers ----------------------------------------------

func max_bays_cap() -> int:
	return mini(int(level["max_bays"]), WorldView.BAY_Y.size())


func queue_capacity() -> int:
	return int(level["queue_capacity"])


func stage_ticks_effective() -> int:
	return maxi(1, int(level["stage_ticks"]))


func next_bay_cost() -> int:
	if bays >= max_bays_cap():
		return -1
	var costs: Array = level["bay_costs"]
	if bays < 0 or bays >= costs.size():
		return -1
	return int(costs[bays])


func helper_cost(index: int) -> int:
	if index < 0 or index >= HELPER_COUNT:
		return -1
	var costs: Array = level["helper_costs"]
	if index >= costs.size():
		return -1
	return int(costs[index])


func hired_helper_count() -> int:
	var count := 0
	for h in HELPER_COUNT:
		if bool(helper_hired[h]):
			count += 1
	return count


## Bay expansion pad sits on the next unbuilt lane footprint, like the
## workshop expansion pad in Carpentry Tycoon.
func pad_bay_pos() -> Vector2:
	var next_slot := mini(bays, max_bays_cap() - 1)
	return world_view.bay_center(next_slot)


func pad_helper_pos(index: int) -> Vector2:
	return PAD_HELPER_POS[clampi(index, 0, HELPER_COUNT - 1)]


func _bay_info() -> Array:
	var info: Array = []
	var need := stage_ticks_effective()
	for i in bays:
		var st := int(bay_stage[i])
		info.append({
			"stage": st,
			"progress": float(int(bay_progress[i])) / float(need) if st >= 0 else 0.0,
		})
	return info


func _sync_bays_view() -> void:
	if world_view != null:
		world_view.set_bays(_bay_info())


# --- scene / views ---------------------------------------------------------

func _build_scene() -> void:
	var backdrop = Backdrop.new()
	backdrop.frame_rect = Rect2(28.0, 248.0, 1024.0, 1580.0)
	backdrop.frame_radius = 58.0
	backdrop.progress_pill_rect = Rect2(240.0, 190.0, 600.0, 46.0)
	backdrop.z_index = -100
	add_child(backdrop)

	# The playfield is a zoomed camera view inside a SubViewport so the lot
	# scrolls with the player while the frame, HUD and joystick stay fixed.
	world_viewport = SubViewport.new()
	world_viewport.size = Vector2i(int(WorldView.PLAY_RECT.size.x), int(WorldView.PLAY_RECT.size.y))
	world_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	world_viewport.disable_3d = true
	add_child(world_viewport)

	world_view = WorldView.new()
	world_view.configure(max_bays_cap(), bays, queue_capacity(), _bay_info())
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

	fx_layer = Node2D.new()
	fx_layer.z_index = 30
	world_viewport.add_child(fx_layer)

	world_ui = Node2D.new()
	world_ui.z_index = 35
	world_viewport.add_child(world_ui)

	world_camera = Camera2D.new()
	world_camera.zoom = Vector2(CAMERA_ZOOM, CAMERA_ZOOM)
	world_camera.position = player_pos
	# Include the worker's full drawing bounds at every edge of the playfield.
	world_camera.limit_left = WorldView.PLAY_RECT.position.x
	world_camera.limit_right = WorldView.PLAY_RECT.end.x
	world_camera.limit_top = WorldView.PLAY_RECT.position.y - 32.0
	world_camera.limit_bottom = WorldView.PLAY_RECT.end.y + 50.0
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

	ui_layer.add_child(Style.make_title("CAR WASH TYCOON"))
	ui_layer.add_child(Style.make_mode("DAILY" if mode == "daily" else "PRACTICE"))
	time_label = Style.make_time("00:00")
	ui_layer.add_child(time_label)
	progress_label = Style.make_progress("")
	ui_layer.add_child(progress_label)
	hint_label = Style.make_hint("Walk to an empty bay to load a car, then work each glowing station in order")
	ui_layer.add_child(hint_label)

	coins_label = _stat_label(Vector2(64.0 + 86.0, 288.0), 226.0, 38)
	ui_layer.add_child(coins_label)
	cars_label = _stat_label(Vector2(380.0 + 86.0, 288.0), 202.0, 32)
	ui_layer.add_child(cars_label)
	facility_label = _stat_label(Vector2(692.0 + 86.0, 288.0), 230.0, 30)
	ui_layer.add_child(facility_label)

	queue_label = _station_label("QUEUE 0/4", Rect2(430.0, 452.0, 220.0, 34.0), Color("#ffe6a8"))
	bay_pad_label = _pad_label()
	helper_pad_labels = []
	for _h in HELPER_COUNT:
		helper_pad_labels.append(_pad_label())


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
uniform vec2 rect_size = vec2(952.0, 1142.0);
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


func _stat_label(pos: Vector2, width: float, font_size: int = 38) -> Label:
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
	_update_cars(delta)
	_interact()
	_animate_player(delta)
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
	# Purchase pads: edge-triggered purchases while standing on a pad.
	# Hidden pads (maxed/capped/already hired) must not react to foot traffic.
	if pad_bay.entered(player_pos, pad_bay_pos(), PAD_RADIUS) and next_bay_cost() >= 0:
		_try_buy_bay()
	for h in HELPER_COUNT:
		if (pad_helpers[h] as PadZone).entered(player_pos, pad_helper_pos(h), PAD_RADIUS) \
				and not bool(helper_hired[h]):
			_try_hire_helper(h)
	_sync_labels()
	if not finished and earned >= int(level["goal_coins"]):
		_win()


func _try_buy_bay() -> void:
	var cost := next_bay_cost()
	if cost < 0:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("MAX BAYS", pad_bay_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_bay_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	bays += 1
	bays_bought += 1
	bay_stage.append(-1)
	bay_progress.append(0)
	bay_views.append(null)
	bay_customers.append(null)
	bay_view_pos.append(Vector2.ZERO)
	world_view.set_facility(bays, queue_capacity(), _bay_info())
	var lane_center: Vector2 = world_view.bay_center(bays - 1)
	Juice.dust(fx_layer, lane_center, Color("#bfeaff"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("+1 BAY", lane_center + Vector2(0.0, -70.0), Color("#9ff0b0"))


# --- world tick (cars + automation) ----------------------------------------

func _world_tick() -> void:
	if finished:
		return
	var worked: Array = []
	var loaded_idx := -1
	# 1. Player loads an empty bay while standing at its entry station.
	for i in bays:
		if int(bay_stage[i]) >= 0:
			continue
		if queue.is_empty() or not bool((queue[0] as Dictionary)["arrived"]):
			continue
		if player_pos.distance_to(world_view.station_point(i, 0)) <= LOAD_RADIUS:
			_load_bay_from_queue(i)
			loaded_idx = i
			break
	# 2. Player works the current stage station of an active bay.
	for i in bays:
		var st := int(bay_stage[i])
		if st < 0 or i == loaded_idx:
			continue
		if player_pos.distance_to(world_view.station_point(i, st)) <= STAGE_RADIUS:
			_work_bay(i)
			worked.append(i)
			break
	# 3. Car arrivals into the queue road.
	if queue_flow.tick_spawn(int(level["arrival_ticks"])):
		if queue.size() < queue_capacity():
			_spawn_car()
	# 4. Pre-rinse helper auto-loads queued cars into every empty bay.
	if bool(helper_hired[0]):
		for i in bays:
			if int(bay_stage[i]) >= 0:
				continue
			if queue.is_empty() or not bool((queue[0] as Dictionary)["arrived"]):
				break
			_load_bay_from_queue(i)
			_helper_note_action(0, i)
	# 5. Station helpers: each works one active bay at its own stage per tick.
	for h in HELPER_COUNT:
		if not bool(helper_hired[h]):
			continue
		for i in bays:
			if int(bay_stage[i]) != h or worked.has(i):
				continue
			_work_bay(i)
			worked.append(i)
			_helper_note_action(h, i)
			break
	_sync_bays_view()
	_sync_labels()
	if not finished and earned >= int(level["goal_coins"]):
		_win()


func _spawn_car() -> void:
	var seed_i := car_counter
	car_counter += 1
	var view = CarView.new()
	view.setup(seed_i)
	var pos := CAR_SPAWN_POINT
	view.position = pos
	view.scale = Vector2(0.96, 0.96)
	view.modulate.a = 0.0
	npc_layer.add_child(view)
	var tw = view.create_tween()
	tw.tween_property(view, "modulate:a", 1.0, 0.2)
	queue.append({"view": view, "pos": pos, "arrived": false, "bob": float(seed_i) * 1.3, "seed": seed_i})


func _load_bay_from_queue(bay: int) -> void:
	if queue.is_empty() or bay < 0 or bay >= bays:
		return
	if int(bay_stage[bay]) >= 0:
		return
	var car: Dictionary = queue.pop_front()
	var view = car["view"]
	var pos: Vector2 = car["pos"]
	bay_stage[bay] = 0
	bay_progress[bay] = 0
	bay_views[bay] = view
	bay_view_pos[bay] = pos
	cars_loaded += 1
	if view != null and is_instance_valid(view):
		view.scale = Vector2(-0.96, 0.96)
		view.set_wash(0, 0.0)
	var cv = CustomerView.new()
	cv.setup(int(car["seed"]))
	cv.position = world_view.bay_wait_point(bay)
	cv.scale = Vector2(0.9, 0.9)
	cv.modulate.a = 0.0
	npc_layer.add_child(cv)
	var tw = cv.create_tween()
	tw.tween_property(cv, "modulate:a", 1.0, 0.18)
	bay_customers[bay] = cv
	AudioManager.play("place", 1.12, -8.0)
	_sync_bays_view()


func _work_bay(bay: int) -> void:
	if bay < 0 or bay >= bays:
		return
	var st := int(bay_stage[bay])
	if st < 0:
		return
	stage_works += 1
	bay_progress[bay] = int(bay_progress[bay]) + 1
	if int(bay_progress[bay]) >= stage_ticks_effective():
		bay_progress[bay] = 0
		var next_stage := st + 1
		if next_stage >= STAGE_COUNT:
			_finish_car(bay)
		else:
			bay_stage[bay] = next_stage
			AudioManager.play("pop", 1.05 + float(next_stage) * 0.05, -10.0)
	_sync_bays_view()


func _finish_car(bay: int) -> void:
	var amount := int(level["car_value"])
	if bool(helper_hired[3]):
		amount += int(level["polish_bonus"])
	money += amount
	earned += amount
	cars_washed += 1
	var last_pos: Vector2 = world_view.station_point(bay, STAGE_COUNT - 1)
	var view = bay_views[bay]
	if view != null and is_instance_valid(view):
		view.position = last_pos
		view.set_wash(STAGE_COUNT - 1, 1.0)
		leavers.append({
			"view": view, "pos": last_pos,
			"exit": Vector2(1090.0, float(WorldView.BAY_Y[bay])), "lane": bay,
		})
	var cust = bay_customers[bay]
	if cust != null and is_instance_valid(cust):
		cust.set_happy(true)
		var tw = cust.create_tween()
		tw.tween_property(cust, "modulate:a", 0.0, 0.24)
		tw.tween_callback(cust.queue_free)
	bay_stage[bay] = -1
	bay_progress[bay] = 0
	bay_views[bay] = null
	bay_customers[bay] = null
	bay_view_pos[bay] = Vector2.ZERO
	Juice.dust(fx_layer, last_pos, Color("#bfeaff"))
	AudioManager.play("box_full", 1.08, -8.0)
	_float_text("+%d" % amount, last_pos + Vector2(0.0, -74.0), Color("#ffe15a"))
	_punch_label(coins_label)
	_sync_bays_view()


func _update_cars(delta: float) -> void:
	if finished:
		return
	# Queue cars drive to their slot and idle.
	for i in queue.size():
		var c: Dictionary = queue[i]
		var target: Vector2 = world_view.queue_slot(i)
		var pos: Vector2 = c["pos"]
		var view = c["view"]
		if pos.distance_to(target) > 0.5:
			pos = pos.move_toward(target, CAR_QUEUE_SPEED * delta)
			c["pos"] = pos
		if pos.distance_to(target) > 0.5:
			if view != null and is_instance_valid(view):
				var phase := float(c["bob"]) + Time.get_ticks_msec() * 0.01
				view.position = pos + Vector2(0.0, -absf(sin(phase)) * 2.0)
		else:
			if not bool(c["arrived"]):
				c["pos"] = target
				c["arrived"] = true
				if view != null and is_instance_valid(view):
					view.position = target
			elif view != null and is_instance_valid(view):
				var phase2 := float(c["bob"]) + Time.get_ticks_msec() * 0.003
				view.position = target + Vector2(0.0, sin(phase2) * 1.2)
	# Bay cars drive to their current station; customers wait at the bay side.
	for i in bays:
		if int(bay_stage[i]) < 0:
			continue
		var view = bay_views[i]
		if view != null and is_instance_valid(view):
			var target2: Vector2 = world_view.station_point(i, int(bay_stage[i]))
			var vp: Vector2 = bay_view_pos[i]
			if vp.distance_to(target2) > 1.0:
				vp = vp.move_toward(target2, CAR_TUNNEL_SPEED * delta)
				bay_view_pos[i] = vp
			view.position = vp
			view.scale = Vector2(-0.96, 0.96)
			var need := stage_ticks_effective()
			view.set_wash(int(bay_stage[i]), float(int(bay_progress[i])) / float(need))
		var cust = bay_customers[i]
		if cust != null and is_instance_valid(cust):
			var phase3 := float(i) * 1.4 + Time.get_ticks_msec() * 0.005
			cust.position = world_view.bay_wait_point(i) + Vector2(0.0, sin(phase3) * 2.0)
	# Completed cars drive out to the right and fade away.
	for i in range(leavers.size() - 1, -1, -1):
		var l: Dictionary = leavers[i]
		var lpos: Vector2 = l["pos"]
		var exit_pt: Vector2 = l["exit"]
		var lv = l["view"]
		if lpos.distance_to(exit_pt) <= CAR_EXIT_SPEED * 1.1 * delta:
			lpos = exit_pt
		else:
			lpos = lpos.move_toward(exit_pt, CAR_EXIT_SPEED * 1.1 * delta)
		l["pos"] = lpos
		if lv != null and is_instance_valid(lv):
			lv.position = lpos
			lv.modulate.a = clampf((exit_pt.x - lpos.x) / 70.0, 0.0, 1.0)
		if lpos == exit_pt:
			if lv != null and is_instance_valid(lv):
				lv.queue_free()
			leavers.remove_at(i)


# --- helpers ---------------------------------------------------------------

func _move_worker(w: Dictionary, delta: float, speed: float) -> void:
	var view = w["view"]
	var pos: Vector2 = w["pos"]
	var start_pos := pos
	var target: Vector2 = w["target"]
	var step := speed * delta
	var moved := false
	if pos.distance_to(target) <= step:
		pos = target
		w["has_target"] = false
	else:
		pos = pos.move_toward(target, step)
		moved = true
	w["pos"] = pos
	if moved:
		w["phase"] = float(w["phase"]) + delta * 13.0
	if view != null and is_instance_valid(view):
		if moved:
			var step_vec := pos - start_pos
			if step_vec.y < -0.05:
				view.set_facing("back")
			elif step_vec.y > 0.05:
				view.set_facing("front")
			var phase := float(w["phase"])
			var bob := -absf(sin(phase)) * 5.0
			var sway := -sin(phase) * 2.0
			view.position = pos + Vector2(sway, bob)
			view.rotation = sin(phase) * 0.08
			view.scale = Vector2(1.0 + sin(phase) * 0.04, 1.0 - sin(phase) * 0.035)
		else:
			view.position = pos
			view.rotation = 0.0
			view.scale = Vector2.ONE


func _update_workers(delta: float) -> void:
	if finished:
		return
	for h in HELPER_COUNT:
		if not bool(helper_hired[h]):
			continue
		var w: Dictionary = workers[HELPER_KEYS[h]]
		if bool(w["has_target"]):
			_move_worker(w, delta, HELPER_SPEED)


func _helper_note_action(index: int, bay: int) -> void:
	var w: Dictionary = workers[HELPER_KEYS[index]]
	w["target"] = world_view.station_point(bay, index)
	w["has_target"] = true


func _try_hire_helper(index: int) -> void:
	if index < 0 or index >= HELPER_COUNT or bool(helper_hired[index]):
		return
	var cost := helper_cost(index)
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_helper_pos(index) + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	helper_hired[index] = true
	var w: Dictionary = workers[HELPER_KEYS[index]]
	w["hired"] = true
	w["has_target"] = false
	w["pos"] = pad_helper_pos(index) + Vector2(0.0, -36.0)
	var wv = WorkerView.new()
	wv.setup(96.0, int(HELPER_VARIANTS[index]))
	wv.position = w["pos"]
	npc_layer.add_child(wv)
	w["view"] = wv
	wv.appear()
	if index == 3:
		world_view.set_polish(true)
	Juice.dust(fx_layer, w["pos"], Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("%s HIRED" % HELPER_NAMES[index], pad_helper_pos(index) + Vector2(0.0, -84.0), Color("#9ff0b0"))


# --- labels / feedback -----------------------------------------------------

func _sync_labels() -> void:
	coins_label.text = "%d" % money
	cars_label.text = "CARS %d" % cars_washed
	facility_label.text = "BAYS %d  CREW %d" % [bays, hired_helper_count()]
	progress_label.text = "Earned %d / %d" % [earned, int(level["goal_coins"])]
	queue_label.text = "QUEUE %d/%d" % [queue.size(), queue_capacity()]
	_sync_pads()
	_update_hint()


func _sync_pads() -> void:
	var pads: Array = []
	var bcost := next_bay_cost()
	_sync_pad(bay_pad_label, pad_bay_pos(), bcost >= 0, "BAY", maxi(0, bcost), bcost >= 0 and money >= bcost, pads)
	for h in HELPER_COUNT:
		var cost := helper_cost(h)
		_sync_pad(helper_pad_labels[h], pad_helper_pos(h), not bool(helper_hired[h]),
			HELPER_NAMES[h], cost, money >= cost, pads)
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
	var text := "Walk to an empty bay to load a car, then work each glowing station in order"
	var active_bay := -1
	for i in bays:
		if int(bay_stage[i]) >= 0:
			active_bay = i
			break
	if active_bay < 0 and not queue.is_empty():
		if not bool(helper_hired[0]):
			text = "Stand at an empty bay to load the queued car - hire PRE-RINSE to auto-load"
		else:
			text = "The PRE-RINSE helper is loading queued cars into empty bays"
	elif active_bay >= 0:
		var stage := int(bay_stage[active_bay])
		var stage_name: String = WorldView.STAGE_NAMES[clampi(stage, 0, STAGE_COUNT - 1)]
		text = "Walk to the glowing %s station and hold there to finish the stage" % stage_name
	elif cars_washed > 0:
		text = "Cars arrive from the right - build bays and hire station helpers"
	if bays >= max_bays_cap() and hired_helper_count() >= HELPER_COUNT:
		text = "Car wash fully staffed and expanded - reach the coin goal as fast as you can"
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

	var lines: Array = ["%d coins earned  -  %d cars washed  -  %d bays" % [earned, cars_washed, bays]]
	if mode == "daily":
		var rec := SaveManager.record_daily_win(GAME_ID, date_string, {
			"time_ms": elapsed_ms,
			"goal_coins": int(level["goal_coins"]),
			"bays": bays,
			"cars_washed": cars_washed,
			"stage_works": stage_works,
			"cars_loaded": cars_loaded,
			"helpers_hired": hired_helper_count(),
			"helper_hired": helper_hired.duplicate(),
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
		"title": "CAR WASH COMPLETE!",
		"time_ms": elapsed_ms,
		"lines": lines,
	}
	var overlay: Control = WinOverlay.new()
	overlay.setup(info)
	ui_layer.add_child(overlay)
