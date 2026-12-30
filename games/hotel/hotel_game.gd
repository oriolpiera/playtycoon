extends Node2D
## Hotel Tycoon controller (movement prototype): the virtual joystick walks the
## hotel manager around a lobby whose map grows as the hotel is expanded.
## Guests queue at RECEPTION; the player (or receptionist) rents them a clean
## room. Occupied rooms check out after STAY_TICKS and leave a dirty room.
## Dirty rooms are cleaned by standing near them (CLEAN_TICKS), which leaves
## them "needs_tp": the bathroom has no toilet paper. Pick toilet paper rolls
## at the cart (TP carrying capacity) and place one in the bathroom to make the
## room rentable again. The cleaner and attendant helpers automate both steps;
## BUILD/EXPAND pads add rooms and grow the playable map dynamically.
## The level economy (goal, prices, hotel upgrade) comes from HotelGenerator.

const Gen := preload("res://games/hotel/hotel_generator.gd")
const Daily := preload("res://core/daily_seed.gd")
const WorldView := preload("res://games/hotel/hotel_world_view.gd")
const HudView := preload("res://games/hotel/hotel_hud_view.gd")
const JoystickView := preload("res://scripts/world/joystick_view.gd")
const WorkerView := preload("res://games/hotel/hotel_worker_view.gd")
const CustomerView := preload("res://games/hotel/hotel_customer_view.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")
const Backdrop := preload("res://scripts/ui/arcade_backdrop.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")

const GAME_ID := "hotel"
const PLAYER_SPEED := 430.0
const JOYSTICK_RADIUS := 110.0
const JOYSTICK_DEADZONE := 0.18
const PLAY_MIN := Vector2(112.0, 440.0)
const PLAY_MAX_X := 968.0
const PLAY_MAX_BASE_Y := 1110.0
const MAP_STEP_Y := 210.0
const START_POS := Vector2(500.0, 790.0)
const PAD_RADIUS := 52.0
const RECEPTION_CENTER := Vector2(800.0, 620.0)
const RECEPTION_RADIUS := 110.0
const TP_STOCK_POINT := Vector2(470.0, 440.0)
const TP_STOCK_RADIUS := 62.0
const TP_CARRY_CAP := 2
const TP_CARRY_PER_UPGRADE := 1
const TP_PLACE_RADIUS := 56.0
const ROOMS_BASE := 2
const ROOMS_PER_UPGRADE := 2
const CLEAN_TICKS := 10
const CLEAN_RADIUS := 62.0
const CLEANER_SPEED := 340.0
const ATTENDANT_SPEED := 340.0
const ATTENDANT_TP_CAP := 2
const STAY_TICKS := 24
const CUSTOMER_SPEED := 300.0
const MAX_QUEUE := 4
const FIRST_CUSTOMER_TICKS := 4
const CUSTOMER_INTERVAL_TICKS := 8
const RECEPTIONIST_SERVE_TICKS := 10
const PLAYER_SERVE_TICKS := 4
const GUEST_SPAWN_POINT := Vector2(1040.0, 690.0)
const CAMERA_ZOOM := 1.5
const QUEUE_SLOTS := [
	Vector2(800.0, 690.0), Vector2(710.0, 705.0), Vector2(620.0, 720.0), Vector2(530.0, 735.0),
]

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
var hotel_level := 0
var rooms := ROOMS_BASE
var room_states: Array = []
var carry_tp := 0
var rooms_rented := 0
var rooms_cleaned := 0
var toilet_papers_placed := 0
var guests_checked_out := 0
var pad_build := PadZone.new()
var pad_expand := PadZone.new()
var pad_cleaner := PadZone.new()
var pad_attendant := PadZone.new()
var pad_reception := PadZone.new()
var tp_zone := PadZone.new()
var queue_flow := QueueFlow.new()

# Hired helpers and reception queue.
var workers: Dictionary = {}
var receptionist_hired := false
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
var viewport_rect: TextureRect
var world_ui: Node2D
var hud_view: Node2D
var screen_fx_layer: Node2D
var world_view: Node2D
var npc_layer: Node2D
var player_root: Node2D
var player_view: Node2D
var joystick_view: Node2D
var fx_layer: Node2D
var ui_layer: CanvasLayer
var time_label: Label
var progress_label: Label
var hint_label: Label
var coins_label: Label
var tp_label: Label
var hotel_label: Label
var reception_label: Label
var cart_label: Label
var build_pad_label: Label
var expand_pad_label: Label
var cleaner_pad_label: Label
var attendant_pad_label: Label
var reception_pad_label: Label
var carry_label: Label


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
	hotel_level = 0
	rooms = mini(ROOMS_BASE, WorldView.ROOM_POSITIONS.size())
	room_states = []
	for _i in rooms:
		room_states.append(_new_room_state())
	carry_tp = 0
	rooms_rented = 0
	rooms_cleaned = 0
	toilet_papers_placed = 0
	guests_checked_out = 0
	pad_build.reset()
	pad_expand.reset()
	pad_cleaner.reset()
	pad_attendant.reset()
	pad_reception.reset()
	tp_zone.reset()
	workers = {
		"cleaner": {"hired": false, "pos": Vector2(150.0, 760.0), "target": Vector2.ZERO, "has_target": false, "state": "idle", "room": -1, "view": null, "phase": 0.0},
		"attendant": {"hired": false, "pos": Vector2(300.0, 760.0), "target": Vector2.ZERO, "has_target": false, "state": "idle", "carry": 0, "room": -1, "view": null, "phase": 0.0},
	}
	receptionist_hired = false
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


func _new_room_state() -> Dictionary:
	return {
		"state": "free", "clean_progress": 0, "stay_timer": 0,
		"guest_view": null, "guest_pos": Vector2.ZERO, "guest_arrived": false,
	}


# --- layout / economy helpers ----------------------------------------------

func max_rooms_cap() -> int:
	return mini(ROOMS_BASE + hotel_level * ROOMS_PER_UPGRADE, WorldView.ROOM_POSITIONS.size())


func hotel_upgrade_count() -> int:
	return (level["hotel_upgrade_costs"] as Array).size()


func play_max_y() -> float:
	return PLAY_MAX_BASE_Y + float(hotel_level) * MAP_STEP_Y


func tp_carry_cap() -> int:
	return TP_CARRY_CAP + hotel_level * TP_CARRY_PER_UPGRADE


func next_room_cost() -> int:
	if rooms >= max_rooms_cap():
		return -1
	var costs: Array = level["room_costs"]
	if rooms < 0 or rooms >= costs.size():
		return -1
	return int(costs[rooms])


func next_expand_cost() -> int:
	var costs: Array = level["hotel_upgrade_costs"]
	if hotel_level >= costs.size():
		return -1
	return int(costs[hotel_level])


func pad_build_pos() -> Vector2:
	return Vector2(650.0, 450.0)


## Expansion pad sits on the next facade wing footprint.
func pad_expand_pos() -> Vector2:
	return Vector2(410.0 + float(hotel_level) * 84.0, 600.0)


func pad_cleaner_pos() -> Vector2:
	return Vector2(150.0, 700.0)


func pad_attendant_pos() -> Vector2:
	return Vector2(300.0, 700.0)


func pad_reception_pos() -> Vector2:
	return Vector2(940.0, 700.0)


func _room_info() -> Array:
	var info: Array = []
	for t in room_states:
		var td: Dictionary = t
		info.append({
			"state": str(td["state"]),
			"progress": float(td["clean_progress"]) / float(CLEAN_TICKS),
		})
	return info


func _sync_rooms_view() -> void:
	if world_view != null:
		world_view.set_rooms(_room_info())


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
	world_view.configure(hotel_level, _room_info(), hotel_upgrade_count())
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
	world_viewport.add_child(world_camera)
	_sync_camera_limits()
	world_camera.position_smoothing_enabled = true
	world_camera.position_smoothing_speed = 7.0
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

	ui_layer.add_child(Style.make_title("HOTEL TYCOON"))
	ui_layer.add_child(Style.make_mode("DAILY" if mode == "daily" else "PRACTICE"))
	time_label = Style.make_time("00:00")
	ui_layer.add_child(time_label)
	progress_label = Style.make_progress("")
	ui_layer.add_child(progress_label)
	hint_label = Style.make_hint("Drag to walk - rent a clean room to guests at RECEPTION")
	ui_layer.add_child(hint_label)

	coins_label = _stat_label(Vector2(64.0 + 86.0, 288.0), 226.0)
	ui_layer.add_child(coins_label)
	tp_label = _stat_label(Vector2(380.0 + 86.0, 288.0), 202.0)
	ui_layer.add_child(tp_label)
	hotel_label = _stat_label(Vector2(692.0 + 86.0, 288.0), 230.0)
	ui_layer.add_child(hotel_label)

	reception_label = _station_label("FREE 2  QUEUE 0", Rect2(665.0, 630.0, 270.0, 30.0), Color("#ffe6a8"))
	cart_label = _station_label("TOILET PAPER", Rect2(350.0, 496.0, 240.0, 28.0), Color("#ffe6a8"))
	build_pad_label = _pad_label()
	expand_pad_label = _pad_label()
	cleaner_pad_label = _pad_label()
	attendant_pad_label = _pad_label()
	reception_pad_label = _pad_label()

	carry_label = _station_label("", Rect2(player_pos.x - 90.0, player_pos.y - 118.0, 180.0, 32.0), Color("#bfe8ff"))
	carry_label.add_theme_font_size_override("font_size", 26)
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


func _sync_camera_limits() -> void:
	if world_camera == null or world_view == null:
		return
	world_camera.limit_left = WorldView.MAP_LEFT
	world_camera.limit_right = WorldView.MAP_LEFT + WorldView.MAP_WIDTH
	# Includes the full manager sprite/hat at the playfield edges.
	world_camera.limit_top = WorldView.MAP_TOP - 44.0
	world_camera.limit_bottom = world_view.map_rect().end.y + 24.0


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
	_move_player(delta)
	world_camera.position = player_pos
	_update_workers(delta)
	_update_customers(delta)
	_interact()
	_animate_player(delta)
	carry_label.position = player_root.position + Vector2(-90.0, -118.0)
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
	player_pos.y = clampf(player_pos.y, PLAY_MIN.y, play_max_y())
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
	# 1. Pick toilet paper rolls at the cart (one refill per entry).
	if tp_zone.entered(player_pos, TP_STOCK_POINT, TP_STOCK_RADIUS):
		if carry_tp < tp_carry_cap():
			var gained := tp_carry_cap() - carry_tp
			carry_tp = tp_carry_cap()
			AudioManager.play("place", 1.12, -5.0)
			_float_text("+%d TOILET PAPER" % gained, TP_STOCK_POINT + Vector2(0.0, -64.0), Color("#bfe8ff"))
	# 2. Place toilet paper in a bathroom missing it.
	if carry_tp > 0:
		for i in room_states.size():
			var rs: Dictionary = room_states[i]
			if str(rs["state"]) != "needs_tp":
				continue
			if player_pos.distance_to(world_view.bathroom_point(i)) <= TP_PLACE_RADIUS:
				carry_tp -= 1
				_finish_room_tp(i)
				break
	# 3. Purchase pads: edge-triggered purchases while standing on a pad.
	# Hidden pads (maxed/capped/already hired) must not react to foot traffic.
	if pad_build.entered(player_pos, pad_build_pos(), PAD_RADIUS) and next_room_cost() >= 0:
		_try_build_room()
	if pad_expand.entered(player_pos, pad_expand_pos(), PAD_RADIUS) and next_expand_cost() >= 0:
		_try_expand_hotel()
	if pad_cleaner.entered(player_pos, pad_cleaner_pos(), PAD_RADIUS) \
			and not bool((workers["cleaner"] as Dictionary)["hired"]):
		_try_hire_cleaner()
	if pad_attendant.entered(player_pos, pad_attendant_pos(), PAD_RADIUS) \
			and not bool((workers["attendant"] as Dictionary)["hired"]):
		_try_hire_attendant()
	if pad_reception.entered(player_pos, pad_reception_pos(), PAD_RADIUS) and not receptionist_hired:
		_try_hire_receptionist()

	_sync_labels()
	if not finished and earned >= int(level["goal_coins"]):
		_win()


func _try_build_room() -> void:
	var cost := next_room_cost()
	if cost < 0:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("EXPAND FIRST", pad_build_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_build_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	rooms += 1
	room_states.append(_new_room_state())
	world_view.set_hotel(hotel_level, _room_info(), hotel_upgrade_count())
	var new_center: Vector2 = world_view.room_center(rooms - 1)
	Juice.dust(fx_layer, new_center, Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("+1 ROOM", new_center + Vector2(0.0, -70.0), Color("#9ff0b0"))


func _try_expand_hotel() -> void:
	var cost := next_expand_cost()
	if cost < 0:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("HOTEL MAX", pad_expand_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_expand_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	hotel_level += 1
	world_view.set_hotel(hotel_level, _room_info(), hotel_upgrade_count())
	_sync_camera_limits()
	Juice.dust(fx_layer, Vector2(360.0, 600.0), Color("#ffd76a"))
	AudioManager.play("unlock", 0.9, -4.0)
	_float_text("HOTEL LV %d" % hotel_level, pad_expand_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


# --- world tick (rooms + reception queue) ----------------------------------

func _world_tick() -> void:
	if finished:
		return
	_tick_rooms()
	# Guests arrive at reception until the queue is full.
	if queue_flow.tick_spawn(CUSTOMER_INTERVAL_TICKS):
		if queue.size() < MAX_QUEUE:
			_spawn_guest()
	# Serving: the receptionist (or the player standing at reception) rents a
	# clean free room to the front guest when one is available.
	queue_flow.tick_serve()
	var player_at_reception := player_pos.distance_to(RECEPTION_CENTER) <= RECEPTION_RADIUS
	var can_serve := receptionist_hired or player_at_reception
	var free_room := _first_free_room()
	if queue_flow.serve_ready() and can_serve and free_room >= 0 and not queue.is_empty() \
			and bool((queue[0] as Dictionary)["arrived"]):
		_serve_guest(free_room)
		queue_flow.start_serve(PLAYER_SERVE_TICKS if player_at_reception else RECEPTIONIST_SERVE_TICKS)
	_sync_labels()
	if not finished and earned >= int(level["goal_coins"]):
		_win()


func _first_free_room() -> int:
	for i in room_states.size():
		if str((room_states[i] as Dictionary)["state"]) == "free":
			return i
	return -1


func _tick_rooms() -> void:
	var changed := false
	for i in room_states.size():
		var rs: Dictionary = room_states[i]
		match str(rs["state"]):
			"occupied":
				if bool(rs["guest_arrived"]):
					rs["stay_timer"] = int(rs["stay_timer"]) - 1
					if int(rs["stay_timer"]) <= 0:
						_checkout_room(i)
						changed = true
			"dirty":
				var inc := 0
				if player_pos.distance_to(world_view.room_center(i)) <= CLEAN_RADIUS:
					inc += 1
				var cw: Dictionary = workers["cleaner"]
				if bool(cw["hired"]) and str(cw["state"]) == "cleaning" and int(cw["room"]) == i:
					inc += 1
				if inc > 0:
					rs["clean_progress"] = int(rs["clean_progress"]) + inc
					changed = true
					if int(rs["clean_progress"]) >= CLEAN_TICKS:
						_finish_room_clean(i)
	# A dirty room can also be cleaned while a guest is still walking out; the
	# loop above simply waits for the next tick once the room turns dirty.
	if changed:
		_sync_rooms_view()


func _finish_room_clean(idx: int) -> void:
	var rs: Dictionary = room_states[idx]
	rs["state"] = "needs_tp"
	rs["clean_progress"] = 0
	rooms_cleaned += 1
	var c: Vector2 = world_view.room_center(idx)
	Juice.dust(fx_layer, c, Color("#bfe8ff"))
	AudioManager.play("place", 1.1, -6.0)
	_float_text("NEEDS TOILET PAPER", c + Vector2(0.0, -70.0), Color("#ffd76a"))
	var cw: Dictionary = workers["cleaner"]
	if bool(cw["hired"]) and str(cw["state"]) == "cleaning" and int(cw["room"]) == idx:
		cw["state"] = "idle"
		cw["has_target"] = false
		cw["room"] = -1
	_sync_rooms_view()


func _finish_room_tp(idx: int) -> void:
	var rs: Dictionary = room_states[idx]
	rs["state"] = "free"
	rs["clean_progress"] = 0
	toilet_papers_placed += 1
	var c: Vector2 = world_view.bathroom_point(idx)
	Juice.dust(fx_layer, c, Color("#fff1b8"))
	AudioManager.play("pop", 1.18, -6.0)
	_float_text("TOILET PAPER OK", c + Vector2(0.0, -54.0), Color("#9ff0b0"))
	_sync_rooms_view()


func _checkout_room(idx: int) -> void:
	var rs: Dictionary = room_states[idx]
	var view = rs["guest_view"]
	var gpos: Vector2 = rs["guest_pos"]
	rs["state"] = "dirty"
	rs["clean_progress"] = 0
	rs["stay_timer"] = 0
	rs["guest_view"] = null
	rs["guest_arrived"] = false
	guests_checked_out += 1
	if view != null and is_instance_valid(view):
		var lane := customer_served_count
		customer_served_count += 1
		leavers.append({
			"view": view, "pos": gpos, "lane": lane,
			"exit": Vector2(1100.0, 700.0 + float(lane % 4) * 22.0),
		})
	AudioManager.play("place", 0.9, -12.0)
	_float_text("CHECK-OUT", world_view.room_center(idx) + Vector2(0.0, -70.0), Color("#ffd76a"))


# --- reception guests ------------------------------------------------------

func _spawn_guest() -> void:
	var view = CustomerView.new()
	view.setup(customer_counter * 7 + 3)
	var pos := GUEST_SPAWN_POINT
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
	_update_room_guests(delta)
	# Queue guests walk toward their slot and idle-bob once waiting.
	for i in queue.size():
		var c: Dictionary = queue[i]
		var slot := mini(i, QUEUE_SLOTS.size() - 1)
		var target: Vector2 = QUEUE_SLOTS[slot]
		var pos: Vector2 = c["pos"]
		var view = c["view"]
		if pos.distance_to(target) > 0.5:
			c["arrived"] = false
			var prev_pos := pos
			pos = pos.move_toward(target, CUSTOMER_SPEED * delta)
			c["pos"] = pos
			if view != null and is_instance_valid(view):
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
	# Checked-out guests walk out fading at the lobby exit.
	for i in range(leavers.size() - 1, -1, -1):
		var l: Dictionary = leavers[i]
		var lpos: Vector2 = l["pos"]
		var exit_pt: Vector2 = l.get("exit", Vector2(1100.0, 700.0 + float(int(l["lane"]) % 4) * 22.0))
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


func _update_room_guests(delta: float) -> void:
	for i in room_states.size():
		var rs: Dictionary = room_states[i]
		if str(rs["state"]) != "occupied" or bool(rs["guest_arrived"]):
			continue
		var view = rs["guest_view"]
		var pos: Vector2 = rs["guest_pos"]
		var target: Vector2 = world_view.room_center(i) + Vector2(0.0, -6.0)
		if pos.distance_to(target) > 0.5:
			var prev_pos := pos
			pos = pos.move_toward(target, CUSTOMER_SPEED * delta)
			rs["guest_pos"] = pos
			if view != null and is_instance_valid(view):
				var step_vec := pos - prev_pos
				if step_vec.y < -0.05:
					view.set_facing("back")
				elif step_vec.y > 0.05:
					view.set_facing("front")
				var phase := float(i) * 1.7 + Time.get_ticks_msec() * 0.013
				view.position = pos + Vector2(-sin(phase) * 1.5, -absf(sin(phase)) * 4.5)
				view.rotation = sin(phase) * 0.075
				view.scale = Vector2(0.95 + sin(phase) * 0.035, 0.95 - sin(phase) * 0.03)
		else:
			rs["guest_pos"] = target
			rs["guest_arrived"] = true
			if view != null and is_instance_valid(view):
				view.position = target
				view.rotation = 0.0
				view.scale = Vector2(0.95, 0.95)


func _serve_guest(room_idx: int) -> void:
	if queue.is_empty() or room_idx < 0 or room_idx >= room_states.size():
		return
	var c: Dictionary = queue.pop_front()
	var view = c["view"]
	if view != null and is_instance_valid(view):
		view.set_waiting(false)
		view.set_has_key(true)
		var tw = view.create_tween()
		tw.tween_property(view, "scale", Vector2(1.08, 1.08), 0.10).set_ease(Tween.EASE_OUT)
		tw.tween_property(view, "scale", Vector2(0.95, 0.95), 0.14).set_ease(Tween.EASE_IN)
	var rs: Dictionary = room_states[room_idx]
	rs["state"] = "occupied"
	rs["stay_timer"] = STAY_TICKS
	rs["clean_progress"] = 0
	rs["guest_view"] = view
	rs["guest_pos"] = c["pos"]
	rs["guest_arrived"] = false
	rooms_rented += 1
	var coins := int(level["room_rate"])
	money += coins
	earned += coins
	AudioManager.play("box_full", 1.08, -8.0)
	_float_text("+%d" % coins, RECEPTION_CENTER + Vector2(0.0, -84.0), Color("#ffe15a"))
	_punch_label(coins_label)
	_sync_rooms_view()


# --- hired helpers ---------------------------------------------------------

func cleaner_cost() -> int:
	return int(level["housekeeper_cost"])


func attendant_cost() -> int:
	return TycoonMath.round5(float(int(level["housekeeper_cost"])) * 1.4)


func receptionist_cost() -> int:
	return int(level["receptionist_cost"])


func _try_hire_cleaner() -> void:
	var w: Dictionary = workers["cleaner"]
	if bool(w["hired"]):
		return
	var cost := cleaner_cost()
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_cleaner_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	w["hired"] = true
	w["has_target"] = false
	w["state"] = "idle"
	w["pos"] = pad_cleaner_pos() + Vector2(0.0, 36.0)
	var wv = WorkerView.new()
	wv.setup(96.0, 1)
	wv.position = w["pos"]
	npc_layer.add_child(wv)
	w["view"] = wv
	wv.appear()
	Juice.dust(fx_layer, w["pos"], Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("CLEANER HIRED", pad_cleaner_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _try_hire_attendant() -> void:
	var w: Dictionary = workers["attendant"]
	if bool(w["hired"]):
		return
	var cost := attendant_cost()
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_attendant_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	w["hired"] = true
	w["has_target"] = false
	w["state"] = "idle"
	w["carry"] = 0
	w["pos"] = pad_attendant_pos() + Vector2(0.0, 36.0)
	var wv = WorkerView.new()
	wv.setup(96.0, 2)
	wv.position = w["pos"]
	npc_layer.add_child(wv)
	w["view"] = wv
	wv.appear()
	Juice.dust(fx_layer, w["pos"], Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("ATTENDANT HIRED", pad_attendant_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _try_hire_receptionist() -> void:
	if receptionist_hired:
		return
	var cost := receptionist_cost()
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_reception_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	receptionist_hired = true
	world_view.set_receptionist(true)
	Juice.dust(fx_layer, Vector2(800.0, 500.0), Color("#fff1b8"))
	AudioManager.play("unlock", 1.0, -4.0)
	_float_text("RECEPTIONIST HIRED", pad_reception_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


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


func _update_workers(delta: float) -> void:
	if finished:
		return
	_update_cleaner(delta)
	_update_attendant(delta)


func _nearest_dirty_room(from: Vector2) -> int:
	var best := -1
	var best_dist := INF
	for i in room_states.size():
		if str((room_states[i] as Dictionary)["state"]) != "dirty":
			continue
		var d := from.distance_to(world_view.room_center(i))
		if d < best_dist:
			best_dist = d
			best = i
	return best


func _nearest_needs_tp_room(from: Vector2) -> int:
	var best := -1
	var best_dist := INF
	for i in room_states.size():
		if str((room_states[i] as Dictionary)["state"]) != "needs_tp":
			continue
		var d := from.distance_to(world_view.bathroom_point(i))
		if d < best_dist:
			best_dist = d
			best = i
	return best


func _update_cleaner(delta: float) -> void:
	var w: Dictionary = workers["cleaner"]
	if not bool(w["hired"]):
		return
	if str(w["state"]) == "cleaning":
		var ri := int(w["room"])
		if ri >= 0 and ri < room_states.size() and str((room_states[ri] as Dictionary)["state"]) == "dirty":
			return
		w["state"] = "idle"
		w["has_target"] = false
		w["room"] = -1
	if not bool(w["has_target"]):
		var ti := _nearest_dirty_room(w["pos"])
		if ti >= 0:
			w["state"] = "to_room"
			w["room"] = ti
			w["target"] = world_view.room_center(ti)
			w["has_target"] = true
	if bool(w["has_target"]):
		_move_worker(w, delta, CLEANER_SPEED, _cleaner_arrive.bind(w))


func _cleaner_arrive(w: Dictionary) -> void:
	var ri := int(w["room"])
	if ri >= 0 and ri < room_states.size() and str((room_states[ri] as Dictionary)["state"]) == "dirty":
		w["state"] = "cleaning"
		w["has_target"] = false
		w["pos"] = world_view.room_center(ri)
		if w["view"] != null and is_instance_valid(w["view"]):
			w["view"].position = w["pos"]
	else:
		w["state"] = "idle"
		w["room"] = -1


func _update_attendant(delta: float) -> void:
	var w: Dictionary = workers["attendant"]
	if not bool(w["hired"]):
		return
	if not bool(w["has_target"]):
		_plan_attendant(w)
	if bool(w["has_target"]):
		_move_worker(w, delta, ATTENDANT_SPEED, _attendant_arrive.bind(w))


func _plan_attendant(w: Dictionary) -> void:
	var ti := _nearest_needs_tp_room(w["pos"])
	if ti < 0:
		w["state"] = "idle"
		return
	if int(w["carry"]) > 0:
		w["state"] = "to_bath"
		w["room"] = ti
		w["target"] = world_view.bathroom_point(ti)
		w["has_target"] = true
	else:
		w["state"] = "to_cart"
		w["target"] = TP_STOCK_POINT
		w["has_target"] = true


func _attendant_arrive(w: Dictionary) -> void:
	var state := str(w["state"])
	if state == "to_cart":
		w["carry"] = ATTENDANT_TP_CAP
		w["state"] = "idle"
		AudioManager.play("place", 1.1, -8.0)
	elif state == "to_bath":
		var ri := int(w["room"])
		if ri >= 0 and ri < room_states.size() and str((room_states[ri] as Dictionary)["state"]) == "needs_tp" and int(w["carry"]) > 0:
			w["carry"] = int(w["carry"]) - 1
			_finish_room_tp(ri)
		w["state"] = "idle"
		w["room"] = -1


# --- labels / feedback -----------------------------------------------------

func _sync_labels() -> void:
	coins_label.text = "%d" % money
	tp_label.text = "%d/%d" % [carry_tp, tp_carry_cap()]
	hotel_label.text = "LV %d/%d" % [hotel_level, hotel_upgrade_count()]
	progress_label.text = "Earned %d / %d" % [earned, int(level["goal_coins"])]
	var free_rooms := 0
	for rs in room_states:
		if str((rs as Dictionary)["state"]) == "free":
			free_rooms += 1
	reception_label.text = "FREE %d  QUEUE %d" % [free_rooms, queue.size()]
	_sync_pads()
	carry_label.visible = carry_tp > 0
	if carry_tp > 0:
		carry_label.text = "TP%d" % carry_tp
	_update_hint()


func _sync_pads() -> void:
	var pads: Array = []
	var bcost := next_room_cost()
	_sync_pad(build_pad_label, pad_build_pos(), bcost >= 0, "BUILD", maxi(0, bcost), money >= bcost and bcost >= 0, pads)
	var ecost := next_expand_cost()
	_sync_pad(expand_pad_label, pad_expand_pos(), ecost >= 0, "EXPAND", maxi(0, ecost), money >= ecost and ecost >= 0, pads)
	var ccost := cleaner_cost()
	var cl_hired := bool((workers["cleaner"] as Dictionary)["hired"])
	_sync_pad(cleaner_pad_label, pad_cleaner_pos(), not cl_hired, "CLEANER", ccost, money >= ccost, pads)
	var acost := attendant_cost()
	var at_hired := bool((workers["attendant"] as Dictionary)["hired"])
	_sync_pad(attendant_pad_label, pad_attendant_pos(), not at_hired, "ATTENDANT", acost, money >= acost, pads)
	var rcost := receptionist_cost()
	_sync_pad(reception_pad_label, pad_reception_pos(), not receptionist_hired, "RECEPTION", rcost, money >= rcost, pads)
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
	var text := "Drag to walk - rent a clean room to guests at RECEPTION"
	var dirty_rooms := 0
	var needs_tp_rooms := 0
	for rs in room_states:
		var state := str((rs as Dictionary)["state"])
		if state == "dirty":
			dirty_rooms += 1
		elif state == "needs_tp":
			needs_tp_rooms += 1
	if dirty_rooms > 0:
		text = "A dirty room needs cleaning - walk to the room and stay near it to wipe it clean"
	elif needs_tp_rooms > 0:
		if carry_tp > 0:
			text = "Carry toilet paper to the room bathroom that needs it"
		else:
			text = "Pick up toilet paper rolls at the TOILET PAPER cart, then place one in the room bathroom"
	elif rooms_rented > 0:
		text = "Clean dirty rooms and add toilet paper to rent them again - hire helpers at the pads"
	if hotel_level >= hotel_upgrade_count() and hotel_upgrade_count() > 0:
		text = "Hotel fully expanded - reach the coin goal as fast as you can"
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

	var lines: Array = ["%d coins earned  -  %d rooms  -  Hotel LV %d" % [earned, rooms, hotel_level]]
	if mode == "daily":
		var rec := SaveManager.record_daily_win(GAME_ID, date_string, {
			"time_ms": elapsed_ms,
			"goal_coins": int(level["goal_coins"]),
			"hotel_level": hotel_level,
			"rooms": rooms,
			"rooms_rented": rooms_rented,
			"rooms_cleaned": rooms_cleaned,
			"toilet_papers_placed": toilet_papers_placed,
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
		"title": "HOTEL COMPLETE!",
		"time_ms": elapsed_ms,
		"lines": lines,
	}
	var overlay: Control = WinOverlay.new()
	overlay.setup(info)
	ui_layer.add_child(overlay)
