extends Node2D
## Gas Station Tycoon controller (movement prototype): the virtual joystick
## walks the station manager around a forecourt with a queue road, a
## convenience kiosk, a tanker fuel truck and up to four fuel pumps.
## Cars drive in from the right and queue on the top road. Standing at an empty
## pump loads the front car (one fuel unit consumed from the tanker storage);
## staying at the pump fills the car's tank tick by tick. A filled car waits
## with a PAY bubble; collect at the pump or at the kiosk to get paid and free
## the pump. Refuel the tanker storage by stepping onto the TANKER truck.
## Purchase pads build pumps, upgrade the canopy (more pumps, queue and tank
## capacity) and hire the ATTENDANT (works pumps), CASHIER (pays with bonus)
## and SUPPLIER (keeps the tanker fuelled). Economy comes from
## GasstationGenerator.

const Gen := preload("res://games/gasstation/gasstation_generator.gd")
const Daily := preload("res://core/daily_seed.gd")
const WorldView := preload("res://games/gasstation/gasstation_world_view.gd")
const HudView := preload("res://games/gasstation/gasstation_hud_view.gd")
const JoystickView := preload("res://scripts/world/joystick_view.gd")
const WorkerView := preload("res://games/gasstation/gasstation_worker_view.gd")
const CarView := preload("res://games/gasstation/gasstation_car_view.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")
const Backdrop := preload("res://scripts/ui/arcade_backdrop.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")

const GAME_ID := "gasstation"
const PLAYER_SPEED := 430.0
const JOYSTICK_RADIUS := 110.0
const JOYSTICK_DEADZONE := 0.18
const PLAY_MIN := Vector2(112.0, 440.0)
const PLAY_MAX := Vector2(968.0, 1510.0)
const START_POS := Vector2(530.0, 1040.0)
const PAD_RADIUS := 52.0
const PUMP_RADIUS := 118.0
const KIOSK_RADIUS := 108.0
const TANKER_RADIUS := 86.0
const CAR_SPAWN_POINT := Vector2(1070.0, 538.0)
const CAR_QUEUE_SPEED := 560.0
const CAR_PUMP_SPEED := 540.0
const CAR_EXIT_SPEED := 640.0
const ATTENDANT_SPEED := 390.0
const PAD_PUMP_POS := Vector2(150.0, 1450.0)
const PAD_CANOPY_POS := Vector2(345.0, 1450.0)
const PAD_ATTENDANT_POS := Vector2(540.0, 1450.0)
const PAD_CASHIER_POS := Vector2(735.0, 1450.0)
const PAD_SUPPLIER_POS := Vector2(930.0, 1450.0)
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
var fuel := 0
var canopy_level := 0
var pumps := 1
var pump_state: Array = []
var pump_progress: Array = []
var pump_work_tick: Array = []
var pump_views: Array = []
var pump_view_pos: Array = []
var queue: Array = []
var leavers: Array = []
var sim_tick := 0
var cars_loaded := 0
var cars_filled := 0
var cars_paid := 0
var fill_works := 0
var pumps_bought := 0
var canopy_upgrades_bought := 0
var fuel_batches_bought := 0
var car_counter := 0
var pad_pump := PadZone.new()
var pad_canopy := PadZone.new()
var pad_attendant := PadZone.new()
var pad_cashier := PadZone.new()
var pad_supplier := PadZone.new()
var fuel_zone := PadZone.new()
var queue_flow := QueueFlow.new()

# Hired helpers.
var workers: Dictionary = {}
var attendant_hired := false
var attendant_timer := 0
var cashier_hired := false
var cashier_timer := 0
var supplier_hired := false
var cashier_view: Node2D = null
var supplier_view: Node2D = null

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
var fuel_label: Label
var site_label: Label
var queue_label: Label
var kiosk_label: Label
var tanker_label: Label
var pump_pad_label: Label
var canopy_pad_label: Label
var attendant_pad_label: Label
var cashier_pad_label: Label
var supplier_pad_label: Label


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
	fuel = int(level["starting_fuel"])
	canopy_level = 0
	pumps = mini(int(level["starting_pumps"]), WorldView.PUMP_POSITIONS.size())
	pump_state = []
	pump_progress = []
	pump_work_tick = []
	pump_views = []
	pump_view_pos = []
	for _i in pumps:
		pump_state.append(-1)
		pump_progress.append(0)
		pump_work_tick.append(-1)
		pump_views.append(null)
		pump_view_pos.append(Vector2.ZERO)
	queue = []
	leavers = []
	sim_tick = 0
	cars_loaded = 0
	cars_filled = 0
	cars_paid = 0
	fill_works = 0
	pumps_bought = 0
	canopy_upgrades_bought = 0
	fuel_batches_bought = 0
	car_counter = 0
	pad_pump.reset()
	pad_canopy.reset()
	pad_attendant.reset()
	pad_cashier.reset()
	pad_supplier.reset()
	fuel_zone.reset()
	queue_flow.reset(int(level["first_arrival_ticks"]))
	workers = {
		"attendant": {
			"hired": false, "pos": PAD_ATTENDANT_POS + Vector2(0.0, -32.0),
			"target": Vector2.ZERO, "has_target": false, "view": null, "phase": 0.0, "pump": -1,
		},
	}
	attendant_hired = false
	attendant_timer = 0
	cashier_hired = false
	cashier_timer = 0
	supplier_hired = false
	cashier_view = null
	supplier_view = null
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

func max_pumps_cap() -> int:
	return mini(int(level["max_pumps"]) + canopy_level * int(level["canopy_upgrade_pumps"]), WorldView.PUMP_POSITIONS.size())


## Total pump bays unlocked by every canopy tier (used for reserved outlines).
func total_pumps_cap() -> int:
	return mini(int(level["max_pumps"]) + canopy_upgrade_count() * int(level["canopy_upgrade_pumps"]), WorldView.PUMP_POSITIONS.size())


func canopy_upgrade_count() -> int:
	return (level["canopy_upgrade_costs"] as Array).size()


func queue_capacity() -> int:
	return mini(int(level["queue_capacity"]) + canopy_level * int(level["canopy_upgrade_queue"]), WorldView.QUEUE_SLOTS.size())


func fuel_capacity() -> int:
	return int(level["tank_capacity"]) + canopy_level * int(level["canopy_upgrade_tank"])


func service_ticks_effective() -> int:
	return maxi(1, int(level["service_ticks"]))


func next_pump_cost() -> int:
	if pumps >= max_pumps_cap():
		return -1
	var costs: Array = level["pump_costs"]
	if pumps < 0 or pumps >= costs.size():
		return -1
	return int(costs[pumps])


func next_canopy_cost() -> int:
	var costs: Array = level["canopy_upgrade_costs"]
	if canopy_level >= costs.size():
		return -1
	return int(costs[canopy_level])


func attendant_cost() -> int:
	return int(level["attendant_cost"])


func cashier_cost() -> int:
	return int(level["cashier_cost"])


func supplier_cost() -> int:
	return int(level["supplier_cost"])


func fuel_batch_cost() -> int:
	return int(level["fuel_batch_cost"])


func pad_pump_pos() -> Vector2:
	return PAD_PUMP_POS


func pad_canopy_pos() -> Vector2:
	return PAD_CANOPY_POS


func pad_attendant_pos() -> Vector2:
	return PAD_ATTENDANT_POS


func pad_cashier_pos() -> Vector2:
	return PAD_CASHIER_POS


func pad_supplier_pos() -> Vector2:
	return PAD_SUPPLIER_POS


func _pump_info() -> Array:
	var info: Array = []
	var need := float(service_ticks_effective())
	for i in pumps:
		var st := int(pump_state[i])
		info.append({
			"state": st,
			"progress": float(int(pump_progress[i])) / need if st == 0 else (1.0 if st == 1 else 0.0),
		})
	return info


func _sync_pumps_view() -> void:
	if world_view != null:
		world_view.set_pumps(_pump_info())


func _sync_facility_view() -> void:
	if world_view != null:
		world_view.set_facility(max_pumps_cap(), pumps, canopy_level, queue_capacity(), _pump_info(), total_pumps_cap())


func _sync_fuel_view() -> void:
	if world_view != null:
		world_view.set_fuel(fuel, fuel_capacity())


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
	world_view.configure(max_pumps_cap(), pumps, canopy_level, queue_capacity(), _pump_info(), total_pumps_cap())
	world_view.set_fuel(fuel, fuel_capacity())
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
	# Include the full player sprite at every edge of the playfield.
	world_camera.limit_left = WorldView.PLAY_RECT.position.x
	world_camera.limit_right = WorldView.PLAY_RECT.end.x
	world_camera.limit_top = WorldView.PLAY_RECT.position.y - 40.0
	world_camera.limit_bottom = WorldView.PLAY_RECT.end.y + 48.0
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

	ui_layer.add_child(Style.make_title("GAS STATION TYCOON"))
	ui_layer.add_child(Style.make_mode("DAILY" if mode == "daily" else "PRACTICE"))
	time_label = Style.make_time("00:00")
	ui_layer.add_child(time_label)
	progress_label = Style.make_progress("")
	ui_layer.add_child(progress_label)
	hint_label = Style.make_hint("Walk to an empty pump to load a car, then hold at the pump to fill its tank")
	ui_layer.add_child(hint_label)

	coins_label = _stat_label(Vector2(64.0 + 86.0, 288.0), 226.0, 38)
	ui_layer.add_child(coins_label)
	fuel_label = _stat_label(Vector2(380.0 + 86.0, 288.0), 202.0, 32)
	ui_layer.add_child(fuel_label)
	site_label = _stat_label(Vector2(692.0 + 86.0, 288.0), 230.0, 26)
	ui_layer.add_child(site_label)

	queue_label = _station_label("QUEUE 0/4", Rect2(430.0, 452.0, 220.0, 34.0), Color("#ffe6a8"))
	kiosk_label = _station_label("KIOSK - PAY", Rect2(84.0, 752.0, 184.0, 28.0), Color("#ffe6a8"))
	tanker_label = _station_label("REFUEL 8", Rect2(806.0, 750.0, 184.0, 28.0), Color("#bfe8ff"))
	kiosk_label.add_theme_font_size_override("font_size", 20)
	tanker_label.add_theme_font_size_override("font_size", 20)
	pump_pad_label = _pad_label()
	canopy_pad_label = _pad_label()
	attendant_pad_label = _pad_label()
	cashier_pad_label = _pad_label()
	supplier_pad_label = _pad_label()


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
	if pad_pump.entered(player_pos, pad_pump_pos(), PAD_RADIUS) and next_pump_cost() >= 0:
		_try_buy_pump()
	if pad_canopy.entered(player_pos, pad_canopy_pos(), PAD_RADIUS) and next_canopy_cost() >= 0:
		_try_upgrade_canopy()
	if pad_attendant.entered(player_pos, pad_attendant_pos(), PAD_RADIUS) and not attendant_hired:
		_try_hire_attendant()
	if pad_cashier.entered(player_pos, pad_cashier_pos(), PAD_RADIUS) and not cashier_hired:
		_try_hire_cashier()
	if pad_supplier.entered(player_pos, pad_supplier_pos(), PAD_RADIUS) and not supplier_hired:
		_try_hire_supplier()
	# Tanker truck refuel: edge-triggered on stepping onto the truck zone.
	if fuel_zone.entered(player_pos, WorldView.TANKER_POINT, TANKER_RADIUS):
		_try_refuel()
	_sync_labels()
	if not finished and earned >= int(level["goal_coins"]):
		_win()


func _try_refuel() -> void:
	if fuel >= fuel_capacity():
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("TANK FULL", WorldView.TANKER_POINT + Vector2(0.0, -74.0), Color("#ffb3bd"))
		return
	var cost := fuel_batch_cost()
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, WorldView.TANKER_POINT + Vector2(0.0, -74.0), Color("#ffb3bd"))
		return
	_apply_fuel_batch(false)


func _apply_fuel_batch(auto: bool) -> void:
	var cost := fuel_batch_cost()
	money -= cost
	var before := fuel
	fuel = mini(fuel_capacity(), fuel + int(level["fuel_batch_size"]))
	fuel_batches_bought += 1
	_sync_fuel_view()
	if not auto:
		AudioManager.play("place", 1.05, -6.0)
		_float_text("+%d FUEL" % (fuel - before), WorldView.TANKER_POINT + Vector2(0.0, -74.0), Color("#9ff0b0"))
	else:
		AudioManager.play("place", 1.0, -10.0)


func _try_buy_pump() -> void:
	var cost := next_pump_cost()
	if cost < 0:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("MAX PUMPS", pad_pump_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_pump_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	pumps += 1
	pumps_bought += 1
	pump_state.append(-1)
	pump_progress.append(0)
	pump_work_tick.append(-1)
	pump_views.append(null)
	pump_view_pos.append(Vector2.ZERO)
	_sync_facility_view()
	_sync_pumps_view()
	_sync_fuel_view()
	var lane_center: Vector2 = world_view.pump_center(pumps - 1)
	Juice.dust(fx_layer, lane_center, Color("#bfeaff"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("+1 PUMP", lane_center + Vector2(0.0, -70.0), Color("#9ff0b0"))


func _try_upgrade_canopy() -> void:
	var cost := next_canopy_cost()
	if cost < 0:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("CANOPY MAX", pad_canopy_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_canopy_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	canopy_level += 1
	canopy_upgrades_bought += 1
	_sync_facility_view()
	_sync_pumps_view()
	_sync_fuel_view()
	Juice.dust(fx_layer, Vector2(540.0, 820.0), Color("#ffd76a"))
	AudioManager.play("unlock", 0.95, -4.0)
	_float_text("CANOPY LV %d" % canopy_level, pad_canopy_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


# --- world tick (ready cars + automation) ----------------------------------

func _world_tick() -> void:
	if finished:
		return
	# 1. Player works one pump interaction: pay / load / fill.
	_player_pump_action()
	# 2. Supplier: auto-buys fuel when the tank is low.
	_supplier_tick()
	# 3. Car arrivals into the queue road.
	if queue_flow.tick_spawn(int(level["arrival_ticks"])):
		if queue.size() < queue_capacity():
			_spawn_car()
	# 4. Attendant: auto-loads queued cars and works pumps on its interval.
	_attendant_tick()
	# 5. Cashier: collects payment from a full pump on its interval.
	_cashier_tick()
	sim_tick += 1
	_sync_pumps_view()
	_sync_fuel_view()
	_sync_labels()
	if not finished and earned >= int(level["goal_coins"]):
		_win()


func _player_pump_action() -> void:
	# Kiosk counter: pay every filled car waiting at the pumps.
	if player_pos.distance_to(WorldView.KIOSK_POINT) <= KIOSK_RADIUS:
		var paid_any := false
		for i in pumps:
			if int(pump_state[i]) == 1:
				_pay_pump(i)
				paid_any = true
		if paid_any:
			return
	for i in pumps:
		if player_pos.distance_to(world_view.pump_center(i)) > PUMP_RADIUS:
			continue
		match int(pump_state[i]):
			1:
				_pay_pump(i)
			-1:
				if not queue.is_empty() and bool((queue[0] as Dictionary)["arrived"]) and fuel > 0:
					_load_pump_from_queue(i)
			0:
				if int(pump_work_tick[i]) != sim_tick:
					_fill_pump(i)
		return


func _supplier_tick() -> void:
	if not supplier_hired:
		return
	if fuel <= int(level["fuel_restock_at"]) and money >= fuel_batch_cost() and fuel < fuel_capacity():
		_apply_fuel_batch(true)


func _attendant_tick() -> void:
	if not attendant_hired:
		return
	# Auto-load every empty pump while the front queued car is ready and fuel lasts.
	for i in pumps:
		if int(pump_state[i]) >= 0:
			continue
		if queue.is_empty() or not bool((queue[0] as Dictionary)["arrived"]) or fuel <= 0:
			break
		_load_pump_from_queue(i)
	# Work a filling pump every attendant_ticks ticks.
	if attendant_timer > 0:
		attendant_timer -= 1
	if attendant_timer == 0:
		for i in pumps:
			if int(pump_state[i]) == 0 and int(pump_work_tick[i]) != sim_tick:
				if _fill_pump(i):
					attendant_timer = int(level["attendant_ticks"])
					break


func _cashier_tick() -> void:
	if not cashier_hired:
		return
	if cashier_timer > 0:
		cashier_timer -= 1
	if cashier_timer == 0:
		for i in pumps:
			if int(pump_state[i]) == 1:
				_pay_pump(i)
				cashier_timer = int(level["cashier_ticks"])
				break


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


func _load_pump_from_queue(pump: int) -> void:
	if queue.is_empty() or pump < 0 or pump >= pumps:
		return
	if int(pump_state[pump]) >= 0 or fuel <= 0:
		return
	var car: Dictionary = queue.pop_front()
	var view = car["view"]
	var pos: Vector2 = car["pos"]
	fuel -= 1
	pump_state[pump] = 0
	pump_progress[pump] = 0
	pump_work_tick[pump] = -1
	pump_views[pump] = view
	pump_view_pos[pump] = pos
	cars_loaded += 1
	if view != null and is_instance_valid(view):
		view.set_full(false)
		view.set_fuel(0.0, false)
	AudioManager.play("place", 1.12, -8.0)
	_sync_pumps_view()
	_sync_fuel_view()


func _car_parked(pump: int) -> bool:
	if pump < 0 or pump >= pumps:
		return false
	var view = pump_views[pump]
	if view == null or not is_instance_valid(view):
		return false
	return (pump_view_pos[pump] as Vector2).distance_to(world_view.pump_car_point(pump)) <= 1.0


func _fill_pump(pump: int) -> bool:
	if pump < 0 or pump >= pumps:
		return false
	if int(pump_state[pump]) != 0 or int(pump_work_tick[pump]) == sim_tick:
		return false
	if not _car_parked(pump):
		return false
	pump_work_tick[pump] = sim_tick
	fill_works += 1
	pump_progress[pump] = int(pump_progress[pump]) + 1
	var view = pump_views[pump]
	var need := service_ticks_effective()
	if int(pump_progress[pump]) >= need:
		pump_progress[pump] = 0
		pump_state[pump] = 1
		cars_filled += 1
		if view != null and is_instance_valid(view):
			view.set_full(true)
		AudioManager.play("pop", 1.08, -8.0)
	else:
		if view != null and is_instance_valid(view):
			view.set_fuel(float(int(pump_progress[pump])) / float(need), true)
	_sync_pumps_view()
	return true


func _pay_pump(pump: int) -> bool:
	if pump < 0 or pump >= pumps:
		return false
	if int(pump_state[pump]) != 1:
		return false
	var amount := int(level["fuel_value"])
	if cashier_hired:
		amount += int(level["cashier_bonus"])
	money += amount
	earned += amount
	cars_paid += 1
	var view = pump_views[pump]
	var pos: Vector2 = pump_view_pos[pump]
	var car_point: Vector2 = world_view.pump_car_point(pump)
	if pos.distance_to(car_point) < 1.0:
		pos = car_point
	if view != null and is_instance_valid(view):
		view.set_full(false)
		view.set_fuel(0.0, false)
		leavers.append({
			"view": view, "pos": pos,
			"exit": Vector2(1090.0, car_point.y), "lane": pump,
		})
	pump_state[pump] = -1
	pump_progress[pump] = 0
	pump_work_tick[pump] = -1
	pump_views[pump] = null
	pump_view_pos[pump] = Vector2.ZERO
	Juice.dust(fx_layer, car_point, Color("#bfeaff"))
	AudioManager.play("box_full", 1.08, -8.0)
	_float_text("+%d" % amount, car_point + Vector2(0.0, -74.0), Color("#ffe15a"))
	_punch_label(coins_label)
	_sync_pumps_view()
	return true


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
	# Pump cars drive to their pump island and show fuel progress.
	for i in pumps:
		if int(pump_state[i]) < 0:
			continue
		var view = pump_views[i]
		if view != null and is_instance_valid(view):
			var target2: Vector2 = world_view.pump_car_point(i)
			var vp: Vector2 = pump_view_pos[i]
			if vp.distance_to(target2) > 0.01:
				vp = vp.move_toward(target2, CAR_PUMP_SPEED * delta)
				if vp.distance_to(target2) <= 0.01:
					vp = target2
				pump_view_pos[i] = vp
			view.position = vp
			if int(pump_state[i]) == 0:
				var need := float(service_ticks_effective())
				view.set_fuel(float(int(pump_progress[i])) / need, true)
	# Paid cars drive out to the right and fade away.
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
	var start_pos: Vector2 = w["pos"]
	var pos: Vector2 = w["pos"]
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
		if not moved:
			view.position = pos
			view.rotation = 0.0
			view.scale = Vector2.ONE
		else:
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


func _update_workers(delta: float) -> void:
	if finished:
		return
	if attendant_hired:
		var w: Dictionary = workers["attendant"]
		var target_pump := -1
		var current := int(w["pump"])
		if current >= 0 and current < pumps and int(pump_state[current]) == 0:
			target_pump = current
		else:
			for i in pumps:
				if int(pump_state[i]) == 0:
					target_pump = i
					break
		if target_pump < 0:
			for i in pumps:
				if int(pump_state[i]) < 0 and not queue.is_empty():
					target_pump = i
					break
		if target_pump >= 0:
			w["pump"] = target_pump
			var target: Vector2 = world_view.pump_center(target_pump) + Vector2(-74.0, 30.0)
			if (w["pos"] as Vector2).distance_to(target) > 1.0:
				w["target"] = target
				w["has_target"] = true
		if bool(w["has_target"]):
			_move_worker(w, delta, ATTENDANT_SPEED)


func _try_hire_attendant() -> void:
	if attendant_hired:
		return
	var cost := attendant_cost()
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_attendant_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	attendant_hired = true
	attendant_timer = int(level["attendant_ticks"])
	var w: Dictionary = workers["attendant"]
	w["hired"] = true
	w["pump"] = -1
	w["has_target"] = false
	w["pos"] = pad_attendant_pos() + Vector2(0.0, -36.0)
	var wv = WorkerView.new()
	wv.setup(96.0, 1)
	wv.position = w["pos"]
	npc_layer.add_child(wv)
	w["view"] = wv
	wv.appear()
	Juice.dust(fx_layer, w["pos"], Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("ATTENDANT HIRED", pad_attendant_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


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
	cashier_timer = int(level["cashier_ticks"])
	world_view.set_cashier(true)
	var wv = WorkerView.new()
	wv.setup(76.0, 2)
	wv.position = WorldView.KIOSK_POINT + Vector2(0.0, -54.0)
	npc_layer.add_child(wv)
	cashier_view = wv
	wv.appear()
	Juice.dust(fx_layer, WorldView.KIOSK_POINT, Color("#fff1b8"))
	AudioManager.play("unlock", 1.0, -4.0)
	_float_text("CASHIER HIRED", pad_cashier_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _try_hire_supplier() -> void:
	if supplier_hired:
		return
	var cost := supplier_cost()
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_supplier_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	supplier_hired = true
	world_view.set_supplier(true)
	var wv = WorkerView.new()
	wv.setup(80.0, 3)
	wv.position = WorldView.TANKER_POINT + Vector2(0.0, -36.0)
	npc_layer.add_child(wv)
	supplier_view = wv
	wv.appear()
	Juice.dust(fx_layer, WorldView.TANKER_POINT, Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("SUPPLIER HIRED", pad_supplier_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


# --- labels / feedback -----------------------------------------------------

func _sync_labels() -> void:
	coins_label.text = "%d" % money
	fuel_label.text = "%d/%d" % [fuel, fuel_capacity()]
	site_label.text = "P %d/%d  LV %d/%d" % [pumps, max_pumps_cap(), canopy_level, canopy_upgrade_count()]
	progress_label.text = "Earned %d / %d" % [earned, int(level["goal_coins"])]
	queue_label.text = "QUEUE %d/%d" % [queue.size(), queue_capacity()]
	kiosk_label.text = "KIOSK - PAY"
	tanker_label.text = "REFUEL %d" % fuel_batch_cost()
	tanker_label.modulate = Color(1, 1, 1, 1) if money >= fuel_batch_cost() and fuel < fuel_capacity() else Color(0.80, 0.85, 0.96, 1.0)
	_sync_pads()
	_update_hint()


func _sync_pads() -> void:
	var pads: Array = []
	var pcost := next_pump_cost()
	_sync_pad(pump_pad_label, pad_pump_pos(), pcost >= 0, "PUMP", maxi(0, pcost), pcost >= 0 and money >= pcost, pads)
	var ccost := next_canopy_cost()
	_sync_pad(canopy_pad_label, pad_canopy_pos(), ccost >= 0, "CANOPY", maxi(0, ccost), ccost >= 0 and money >= ccost, pads)
	var acost := attendant_cost()
	_sync_pad(attendant_pad_label, pad_attendant_pos(), not attendant_hired, "ATTENDANT", acost, money >= acost, pads)
	var cacost := cashier_cost()
	_sync_pad(cashier_pad_label, pad_cashier_pos(), not cashier_hired, "CASHIER", cacost, money >= cacost, pads)
	var scost := supplier_cost()
	_sync_pad(supplier_pad_label, pad_supplier_pos(), not supplier_hired, "SUPPLIER", scost, money >= scost, pads)
	world_view.set_pads(pads)


func _sync_pad(label: Label, center: Vector2, visible: bool, title: String, cost: int, affordable: bool, pads: Array) -> void:
	label.visible = visible
	if not visible:
		return
	label.position = center - Vector2(70.0, 37.0)
	label.text = "%s\n%d" % [title, cost]
	label.modulate = Color(1, 1, 1, 1) if affordable else Color(0.80, 0.85, 0.96, 1.0)
	pads.append({"id": title, "center": center, "affordable": affordable})


func _is_stranded() -> bool:
	if fuel > 0 or money >= fuel_batch_cost():
		return false
	for st in pump_state:
		if int(st) >= 0:
			return false
	return true


func _update_hint() -> void:
	var text := "Walk to an empty pump to load a car, then hold at the pump to fill its tank"
	var any_full := false
	var any_filling := false
	for st in pump_state:
		if int(st) == 1:
			any_full = true
		elif int(st) == 0:
			any_filling = true
	var stranded := _is_stranded()
	if stranded:
		text = "Out of fuel and coins - reset the run from the menu to try again"
	elif any_full:
		text = "A filled car is ready to pay - collect at the pump or at the KIOSK"
	elif fuel <= 0 and not any_filling:
		text = "No fuel left - step onto the TANKER truck to refuel (or hire a SUPPLIER)"
	elif any_filling:
		text = "Hold near the glowing pump to fill the car's tank - hire an ATTENDANT to work pumps"
	elif not queue.is_empty():
		text = "Stand at an empty pump to load the queued car - hire an ATTENDANT to work pumps"
	elif cars_paid > 0:
		text = "Cars arrive from the right - buy pumps, expand the CANOPY and hire helpers"
	if not stranded and pumps >= max_pumps_cap() and canopy_level >= canopy_upgrade_count() and canopy_upgrade_count() > 0:
		text = "Gas station fully upgraded - reach the coin goal as fast as you can"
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

	var lines: Array = ["%d coins earned  -  %d cars paid  -  %d pumps" % [earned, cars_paid, pumps]]
	if mode == "daily":
		var rec := SaveManager.record_daily_win(GAME_ID, date_string, {
			"time_ms": elapsed_ms,
			"goal_coins": int(level["goal_coins"]),
			"pumps": pumps,
			"canopy_level": canopy_level,
			"fuel": fuel,
			"cars_loaded": cars_loaded,
			"cars_filled": cars_filled,
			"cars_paid": cars_paid,
			"fill_works": fill_works,
			"pumps_bought": pumps_bought,
			"canopy_upgrades_bought": canopy_upgrades_bought,
			"fuel_batches_bought": fuel_batches_bought,
			"attendant_hired": attendant_hired,
			"cashier_hired": cashier_hired,
			"supplier_hired": supplier_hired,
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
		"title": "GAS STATION COMPLETE!",
		"time_ms": elapsed_ms,
		"lines": lines,
	}
	var overlay: Control = WinOverlay.new()
	overlay.setup(info)
	ui_layer.add_child(overlay)
