extends Node2D
## Pizza Tycoon controller (movement prototype): the virtual joystick walks the
## pizzaiolo around the kitchen. Harvest ripe tomatoes in the garden, drop them
## at the prep table to make sauce, ovens bake pizzas using sauce, pick cooked
## pizzas from the pass, serve them at the counter, and buy ovens / kitchen
## upgrades / helpers by walking onto the in-world purchase pads.
## The level economy (goal, prices, kitchen upgrade) still comes from PizzeriaGenerator.

const Gen := preload("res://games/pizzeria/pizzeria_generator.gd")
const Daily := preload("res://core/daily_seed.gd")
const WorldView := preload("res://games/pizzeria/pizzeria_world_view.gd")
const HudView := preload("res://games/pizzeria/pizzeria_hud_view.gd")
const JoystickView := preload("res://scripts/world/joystick_view.gd")
const OvenView := preload("res://games/pizzeria/pizzeria_oven_view.gd")
const PizzaView := preload("res://games/pizzeria/pizzeria_pizza_view.gd")
const WorkerView := preload("res://games/pizzeria/pizzeria_worker_view.gd")
const CustomerView := preload("res://games/pizzeria/pizzeria_customer_view.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")
const Backdrop := preload("res://scripts/ui/arcade_backdrop.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")

const GAME_ID := "pizzeria"
const PLAYER_SPEED := 430.0
const CARRY_CAP := 4
const HARVEST_RADIUS := 48.0
const PICK_RADIUS := 56.0
const PREP_RADIUS := 96.0
const COUNTER_RADIUS := 108.0
const PAD_RADIUS := 52.0
const JOYSTICK_RADIUS := 110.0
const JOYSTICK_DEADZONE := 0.18
const PLAY_MIN := Vector2(112.0, 440.0)
const PLAY_MAX := Vector2(968.0, 1530.0)
const PLOT_COUNT := 9
const TOMATO_REGROW_TICKS := 20
const START_POS := Vector2(430.0, 740.0)
const WORKER_CARRY_CAP := 4
const RUNNER_CARRY_CAP := 3
const GARDENER_SPEED := 320.0
const RUNNER_SPEED := 340.0
const CUSTOMER_SPEED := 230.0
const MAX_QUEUE := 4
const FIRST_CUSTOMER_TICKS := 4
const CUSTOMER_INTERVAL_TICKS := 8
const CASHIER_SERVE_TICKS := 10
const PLAYER_SERVE_TICKS := 4
const GARDENER_DROP_POINT := Vector2(640.0, 604.0)
const RUNNER_DROP_POINT := Vector2(946.0, 1412.0)
const CUSTOMER_SPAWN_POINT := Vector2(1010.0, 1450.0)
const CAMERA_ZOOM := 1.5
const QUEUE_SLOTS := [
	Vector2(840.0, 1425.0), Vector2(748.0, 1448.0), Vector2(656.0, 1471.0), Vector2(564.0, 1494.0),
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
var sauce := 0
var carry_tomatoes := 0
var carry_pizzas := 0
var ovens := 1
var ovens_bought := 0
var bake_timers: Array = []
var ready_pizzas: Array = []
var kitchen_level := 0
var plot_timers: Array = []
var tomatoes_harvested := 0
var pizzas_sold := 0
var sauce_deposits := 0
var pad_oven := PadZone.new()
var pad_kitchen := PadZone.new()
var pad_gardener := PadZone.new()
var pad_runner := PadZone.new()
var pad_cashier := PadZone.new()
var queue_flow := QueueFlow.new()

# Hired helpers and counter customer queue.
var workers: Dictionary = {}
var cashier_hired := false
var counter_stock := 0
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
var pizza_layer: Node2D
var oven_layer: Node2D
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
var sauce_label: Label
var kitchen_label: Label
var carry_label: Label
var field_label: Label
var trough_label: Label
var oven_pad_label: Label
var kitchen_pad_label: Label
var gardener_pad_label: Label
var runner_pad_label: Label
var cashier_pad_label: Label
var counter_label: Label
var oven_views: Array = []
var pizza_views: Dictionary = {}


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
	sauce = int(level["starting_sauce"])
	carry_tomatoes = 0
	carry_pizzas = 0
	ovens = int(level["starting_ovens"])
	ovens_bought = 0
	bake_timers = []
	for _i in ovens:
		bake_timers.append(int(level["bake_ticks"]))
	ready_pizzas = []
	kitchen_level = 0
	plot_timers = []
	for _i in PLOT_COUNT:
		plot_timers.append(0)
	tomatoes_harvested = 0
	pizzas_sold = 0
	sauce_deposits = 0
	pad_oven.reset()
	pad_kitchen.reset()
	pad_gardener.reset()
	pad_runner.reset()
	pad_cashier.reset()
	workers = {
		"gardener": {"hired": false, "pos": Vector2(930.0, 762.0), "target": Vector2.ZERO, "has_target": false, "state": "idle", "carry": 0, "plot": -1, "view": null, "phase": 0.0},
		"runner": {"hired": false, "pos": Vector2(930.0, 886.0), "target": Vector2.ZERO, "has_target": false, "state": "idle", "carry": 0, "slot": -1, "view": null, "phase": 0.0},
	}
	cashier_hired = false
	counter_stock = 0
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


# --- layout helpers --------------------------------------------------------

func pass_slot_count() -> int:
	return int(level["oven_capacity"]) + kitchen_level * int(level["kitchen_upgrade_slots"])


func max_ovens_cap() -> int:
	return int(level["max_ovens"]) + kitchen_level * int(level["kitchen_upgrade_ovens"])


func kitchen_upgrade_count() -> int:
	return (level["kitchen_upgrade_costs"] as Array).size()


func next_oven_cost() -> int:
	if ovens >= max_ovens_cap():
		return -1
	var costs: Array = level["oven_costs"]
	if ovens < 0 or ovens >= costs.size():
		return -1
	return int(costs[ovens])


func next_kitchen_cost() -> int:
	var costs: Array = level["kitchen_upgrade_costs"]
	if kitchen_level >= costs.size():
		return -1
	return int(costs[kitchen_level])


func carry_total() -> int:
	return carry_tomatoes + carry_pizzas


## Carry bag capacity: base 4 plus the kitchen upgrade carry bonus.
func carry_cap() -> int:
	return CARRY_CAP + kitchen_level * int(level["kitchen_upgrade_tray"])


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
	world_view.configure(kitchen_level, pass_slot_count(), plot_timers, sauce, TOMATO_REGROW_TICKS, kitchen_upgrade_count())
	world_viewport.add_child(world_view)

	pizza_layer = Node2D.new()
	pizza_layer.z_index = 4
	world_viewport.add_child(pizza_layer)

	oven_layer = Node2D.new()
	oven_layer.z_index = 6
	world_viewport.add_child(oven_layer)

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
	# Include the pizzaiolo's full drawing bounds at every edge of the playfield.
	world_camera.limit_left = WorldView.PLAY_RECT.position.x
	world_camera.limit_right = WorldView.PLAY_RECT.end.x
	world_camera.limit_top = WorldView.PLAY_RECT.position.y - 64.0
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

	ui_layer.add_child(Style.make_title("PIZZA TYCOON"))
	ui_layer.add_child(Style.make_mode("DAILY" if mode == "daily" else "PRACTICE"))
	time_label = Style.make_time("00:00")
	ui_layer.add_child(time_label)
	progress_label = Style.make_progress("")
	ui_layer.add_child(progress_label)
	hint_label = Style.make_hint("Drag to walk - harvest ripe tomatoes and drop them at the PREP TABLE")
	ui_layer.add_child(hint_label)

	coins_label = _stat_label(Vector2(64.0 + 86.0, 288.0), 226.0)
	ui_layer.add_child(coins_label)
	sauce_label = _stat_label(Vector2(380.0 + 86.0, 288.0), 202.0)
	ui_layer.add_child(sauce_label)
	kitchen_label = _stat_label(Vector2(692.0 + 86.0, 288.0), 230.0)
	ui_layer.add_child(kitchen_label)

	field_label = _station_label("TOMATO GARDEN", Rect2(154.0, 1004.0, 280.0, 30.0), Color("#ffe6a8"))
	trough_label = _station_label("PREP TABLE", Rect2(WorldView.PREP_CENTER.x - 150.0, 592.0, 300.0, 32.0), Color("#ffe6a8"))
	oven_pad_label = _pad_label()
	kitchen_pad_label = _pad_label()
	gardener_pad_label = _pad_label()
	runner_pad_label = _pad_label()
	cashier_pad_label = _pad_label()
	counter_label = _station_label("PASS 0  QUEUE 0", Rect2(WorldView.COUNTER_CENTER.x - 140.0, 1090.0, 280.0, 32.0), Color("#ffe6a8"))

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


func pad_oven_pos() -> Vector2:
	return Vector2(150.0, 742.0)


## Purchase pad for the next kitchen tier sits on the next kitchen bay footprint.
func pad_kitchen_pos() -> Vector2:
	return Vector2(410.0 + float(kitchen_level) * 88.0, 624.0)


func pad_gardener_pos() -> Vector2:
	return Vector2(606.0, 1090.0)


func pad_runner_pos() -> Vector2:
	return Vector2(900.0, 960.0)


func pad_cashier_pos() -> Vector2:
	return Vector2(628.0, 1330.0)


func _build_views() -> void:
	oven_views.clear()
	pizza_views.clear()
	_ensure_oven_views()
	for cv in oven_views:
		if cv != null and is_instance_valid(cv):
			cv.appear()


func _ensure_oven_views() -> void:
	while oven_views.size() < ovens:
		var cv = PizzeriaOvenView.new()
		cv.setup(90.0)
		oven_layer.add_child(cv)
		oven_views.append(cv)
	_relayout_ovens()


func _relayout_ovens() -> void:
	var total := maxi(1, ovens)
	for i in oven_views.size():
		var cv = oven_views[i]
		if cv != null and is_instance_valid(cv):
			cv.place(world_view.oven_anchor(i, total))


func _spawn_pizza_view(slot: int) -> void:
	var ev = PizzeriaPizzaView.new()
	ev.setup(46.0)
	ev.position = world_view.pass_center(slot)
	pizza_layer.add_child(ev)
	ev.scale = Vector2(0.2, 0.2)
	var tw = ev.create_tween()
	tw.tween_property(ev, "scale", Vector2(1.16, 1.16), 0.10).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(ev, "scale", Vector2.ONE, 0.08)
	pizza_views[slot] = ev


func _relayout_pizzas() -> void:
	for slot_v in pizza_views.keys():
		var ev = pizza_views[slot_v]
		if ev != null and is_instance_valid(ev):
			ev.position = world_view.pass_center(int(slot_v))


func _collect_pizza_view(ev: Node2D) -> void:
	var target := player_pos + Vector2(0.0, -34.0)
	var tw: Tween = ev.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ev, "position", target, 0.12).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(ev, "scale", Vector2(0.3, 0.3), 0.12)
	tw.tween_property(ev, "modulate:a", 0.0, 0.12)
	tw.chain().tween_callback(ev.queue_free)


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
	# 1. Harvest ripe tomato plots under the pizzaiolo.
	for i in PLOT_COUNT:
		if int(plot_timers[i]) == 0 and carry_total() < carry_cap() \
				and player_pos.distance_to(world_view.plot_center(i)) <= HARVEST_RADIUS:
			plot_timers[i] = TOMATO_REGROW_TICKS
			carry_tomatoes += 1
			tomatoes_harvested += 1
			world_view.set_plots(plot_timers)
			AudioManager.play("pop", 1.25, -8.0)
			Juice.dust(fx_layer, world_view.plot_center(i) + Vector2(0.0, -10.0), Color("#ffe08a"))
	# 2. Pick cooked pizzas from the pass under the pizzaiolo.
	var picked: Array = []
	for slot_v in ready_pizzas:
		if carry_total() >= carry_cap():
			break
		var slot := int(slot_v)
		if player_pos.distance_to(world_view.pass_center(slot)) <= PICK_RADIUS:
			picked.append(slot)
	for slot_v in picked:
		var slot := int(slot_v)
		ready_pizzas.erase(slot)
		carry_pizzas += 1
		var ev = pizza_views.get(slot)
		pizza_views.erase(slot)
		if ev != null and is_instance_valid(ev):
			_collect_pizza_view(ev)
		AudioManager.play("pop", 1.25, -6.0)
	# 3. Drop carried tomatoes at the prep table to make sauce.
	if carry_tomatoes > 0 and player_pos.distance_to(WorldView.PREP_CENTER) <= PREP_RADIUS:
		var dropped := carry_tomatoes
		carry_tomatoes = 0
		sauce += dropped
		sauce_deposits += dropped
		world_view.set_sauce(sauce)
		AudioManager.play("place", 1.05, -4.0)
		_float_text("+%d SAUCE" % dropped, WorldView.PREP_CENTER + Vector2(0.0, -72.0), Color("#ffd25a"))
	# 4. Drop carried pizzas into the counter stock (customers buy from it).
	if carry_pizzas > 0 and player_pos.distance_to(WorldView.COUNTER_CENTER) <= COUNTER_RADIUS:
		var dropped_pizzas := carry_pizzas
		carry_pizzas = 0
		counter_stock += dropped_pizzas
		AudioManager.play("place", 1.05, -4.0)
		Juice.dust(fx_layer, WorldView.COUNTER_CENTER + Vector2(0.0, -20.0), Color("#ffe08a"))
		_float_text("+%d COUNTER" % dropped_pizzas, WorldView.COUNTER_CENTER + Vector2(0.0, -112.0), Color("#bfe8ff"))
	# 5. Purchase pads: edge-triggered purchases while standing on a pad.
	if pad_oven.entered(player_pos, pad_oven_pos(), PAD_RADIUS):
		_try_buy_oven()
	if pad_kitchen.entered(player_pos, pad_kitchen_pos(), PAD_RADIUS):
		_try_upgrade_kitchen()
	if pad_gardener.entered(player_pos, pad_gardener_pos(), PAD_RADIUS):
		_try_hire_gardener()
	if pad_runner.entered(player_pos, pad_runner_pos(), PAD_RADIUS):
		_try_hire_runner()
	if pad_cashier.entered(player_pos, pad_cashier_pos(), PAD_RADIUS):
		_try_hire_cashier()

	_sync_labels()
	if not finished and earned >= int(level["goal_coins"]):
		_win()


func _try_buy_oven() -> void:
	var cost := next_oven_cost()
	if cost < 0:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("KITCHEN FULL", pad_oven_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_oven_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	ovens += 1
	ovens_bought += 1
	bake_timers.append(int(level["bake_ticks"]))
	_ensure_oven_views()
	var cv = oven_views[oven_views.size() - 1]
	if cv != null and is_instance_valid(cv):
		cv.appear()
	Juice.dust(fx_layer, pad_oven_pos(), Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("+1 OVEN", pad_oven_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _try_upgrade_kitchen() -> void:
	var cost := next_kitchen_cost()
	if cost < 0:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("KITCHEN MAX", pad_kitchen_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_kitchen_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	kitchen_level += 1
	world_view.set_kitchen(kitchen_level, pass_slot_count(), TOMATO_REGROW_TICKS, kitchen_upgrade_count())
	_relayout_pizzas()
	Juice.dust(fx_layer, Vector2(240.0, 560.0), Color("#ffd76a"))
	AudioManager.play("unlock", 0.9, -4.0)
	_float_text("KITCHEN LV %d" % kitchen_level, pad_kitchen_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


# --- world tick (ovens + tomato regrowth) -------------------------------

func _world_tick() -> void:
	if finished:
		return
	var plots_changed := false
	for i in PLOT_COUNT:
		if int(plot_timers[i]) > 0:
			plot_timers[i] = int(plot_timers[i]) - 1
			plots_changed = true
	if plots_changed:
		world_view.set_plots(plot_timers)

	var pass_count := pass_slot_count()
	var bake_ticks := int(level["bake_ticks"])
	var sauce_changed := false
	for i in ovens:
		if int(bake_timers[i]) > 0:
			bake_timers[i] = int(bake_timers[i]) - 1
		if int(bake_timers[i]) == 0 and sauce > 0 and ready_pizzas.size() < pass_count:
			var slot := _lowest_free_pass(pass_count)
			if slot >= 0:
				sauce -= 1
				sauce_changed = true
				ready_pizzas.append(slot)
				ready_pizzas.sort()
				bake_timers[i] = bake_ticks
				_spawn_pizza_view(slot)
				if i < oven_views.size():
					var cv = oven_views[i]
					if cv != null and is_instance_valid(cv):
						cv.hop()
				AudioManager.play("pop", 1.18, -10.0)
	if sauce_changed:
		world_view.set_sauce(sauce)

	# Customers arrive at the counter until the queue is full.
	if queue_flow.tick_spawn(CUSTOMER_INTERVAL_TICKS):
		if queue.size() < MAX_QUEUE:
			_spawn_customer()

	# Serving: the cashier (or the player standing at the counter) serves the
	# front customer from the counter stock.
	queue_flow.tick_serve()
	var player_at_counter := player_pos.distance_to(WorldView.COUNTER_CENTER) <= COUNTER_RADIUS
	var can_serve := cashier_hired or player_at_counter
	if queue_flow.serve_ready() and can_serve and counter_stock > 0 and not queue.is_empty() \
			and bool((queue[0] as Dictionary)["arrived"]):
		_serve_customer()
		queue_flow.start_serve(PLAYER_SERVE_TICKS if player_at_counter else CASHIER_SERVE_TICKS)

	_sync_labels()
	if not finished and earned >= int(level["goal_coins"]):
		_win()


func _lowest_free_pass(pass_total: int) -> int:
	for slot in pass_total:
		if not ready_pizzas.has(slot):
			return slot
	return -1


# --- labels / feedback -----------------------------------------------------

func _sync_labels() -> void:
	coins_label.text = "%d" % money
	sauce_label.text = "%d" % sauce
	kitchen_label.text = "LV %d/%d" % [kitchen_level, kitchen_upgrade_count()]
	progress_label.text = "Earned %d / %d" % [earned, int(level["goal_coins"])]
	counter_label.text = "PASS %d  QUEUE %d" % [counter_stock, queue.size()]
	_sync_pads()
	carry_label.visible = carry_total() > 0
	if carry_total() > 0:
		var parts: Array = []
		if carry_tomatoes > 0:
			parts.append("T%d" % carry_tomatoes)
		if carry_pizzas > 0:
			parts.append("P%d" % carry_pizzas)
		carry_label.text = " ".join(parts)
	var low_sauce := sauce <= 0 and ovens > 0
	for cv in oven_views:
		if cv != null and is_instance_valid(cv):
			cv.set_low_sauce(low_sauce)
	_update_hint()


func _sync_pads() -> void:
	var pads: Array = []
	var ccost := next_oven_cost()
	_sync_pad(oven_pad_label, pad_oven_pos(), ccost >= 0, "OVEN", maxi(0, ccost), money >= ccost and ccost >= 0, pads)
	var ucost := next_kitchen_cost()
	_sync_pad(kitchen_pad_label, pad_kitchen_pos(), ucost >= 0, "KITCHEN", maxi(0, ucost), money >= ucost and ucost >= 0, pads)
	var fcost := gardener_cost()
	var fh_hired := bool((workers["gardener"] as Dictionary)["hired"])
	_sync_pad(gardener_pad_label, pad_gardener_pos(), not fh_hired, "GARDENER", fcost, money >= fcost, pads)
	var ccost2 := runner_cost()
	var col_hired := bool((workers["runner"] as Dictionary)["hired"])
	_sync_pad(runner_pad_label, pad_runner_pos(), not col_hired, "RUNNER", ccost2, money >= ccost2, pads)
	var scost := cashier_cost()
	_sync_pad(cashier_pad_label, pad_cashier_pos(), not cashier_hired, "CASHIER", scost, money >= scost, pads)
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
	var text := "Drag to walk - harvest ripe tomatoes and drop them at the PREP TABLE"
	if carry_tomatoes > 0 and sauce_deposits == 0:
		text = "Walk to the PREP TABLE to turn tomatoes into sauce"
	if sauce_deposits > 0:
		text = "Ovens bake pizzas from sauce - walk over a cooked pizza to pick it up"
	if carry_pizzas > 0 and pizzas_sold == 0:
		text = "Drop your pizzas at the service counter"
	if pizzas_sold > 0:
		text = "Hire a gardener, a runner and a cashier at the signposts"
	if cashier_hired:
		text = "The cashier serves the queue - customers pay at the counter"
	if kitchen_level >= kitchen_upgrade_count() and kitchen_upgrade_count() > 0:
		text = "Kitchen fully upgraded - reach the coin goal as fast as you can"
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


# --- hired helpers ---------------------------------------------------------

func gardener_cost() -> int:
	return int(level["gardener_cost"])


func runner_cost() -> int:
	return int(round(float(int(level["gardener_cost"])) * 1.4 / 5.0)) * 5


func cashier_cost() -> int:
	return int(level["cashier_cost"])


func _try_hire_gardener() -> void:
	var w: Dictionary = workers["gardener"]
	if bool(w["hired"]):
		return
	var cost := gardener_cost()
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_gardener_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	w["hired"] = true
	w["has_target"] = false
	w["state"] = "idle"
	w["carry"] = 0
	w["pos"] = pad_gardener_pos() + Vector2(0.0, 36.0)
	var wv = WorkerView.new()
	wv.setup(96.0, 1)
	wv.position = w["pos"]
	npc_layer.add_child(wv)
	w["view"] = wv
	wv.appear()
	Juice.dust(fx_layer, w["pos"], Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("GARDENER HIRED", pad_gardener_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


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
	w["has_target"] = false
	w["state"] = "idle"
	w["carry"] = 0
	w["pos"] = pad_runner_pos() + Vector2(0.0, 36.0)
	var wv = WorkerView.new()
	wv.setup(96.0, 2)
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
	Juice.dust(fx_layer, WorldView.COUNTER_CENTER + Vector2(0.0, -80.0), Color("#fff1b8"))
	AudioManager.play("unlock", 1.0, -4.0)
	_float_text("CASHIER HIRED", pad_cashier_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _update_workers(delta: float) -> void:
	if finished:
		return
	_update_gardener(delta)
	_update_runner(delta)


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


func _update_gardener(delta: float) -> void:
	var w: Dictionary = workers["gardener"]
	if not bool(w["hired"]):
		return
	if not bool(w["has_target"]):
		_plan_gardener(w)
	_move_worker(w, delta, GARDENER_SPEED, _gardener_arrive.bind(w))


func _plan_gardener(w: Dictionary) -> void:
	var plot := _nearest_ripe_plot(w["pos"])
	if plot >= 0 and int(w["carry"]) < WORKER_CARRY_CAP:
		w["state"] = "to_plot"
		w["plot"] = plot
		w["target"] = world_view.plot_center(plot)
		w["has_target"] = true
	elif int(w["carry"]) > 0 or (w["pos"] as Vector2).distance_to(GARDENER_DROP_POINT) > 4.0:
		w["state"] = "to_bin"
		w["target"] = GARDENER_DROP_POINT
		w["has_target"] = true


func _gardener_arrive(w: Dictionary) -> void:
	var state := str(w["state"])
	if state == "to_plot":
		var plot := int(w["plot"])
		if plot >= 0 and int(plot_timers[plot]) == 0 and int(w["carry"]) < WORKER_CARRY_CAP:
			plot_timers[plot] = TOMATO_REGROW_TICKS
			w["carry"] = int(w["carry"]) + 1
			tomatoes_harvested += 1
			world_view.set_plots(plot_timers)
			AudioManager.play("pop", 1.22, -10.0)
			Juice.dust(fx_layer, world_view.plot_center(plot) + Vector2(0.0, -10.0), Color("#ffe08a"))
			_float_text("+1", world_view.plot_center(plot) + Vector2(0.0, -58.0), Color("#ffe6a8"))
	elif state == "to_bin" and int(w["carry"]) > 0:
		var dropped := int(w["carry"])
		w["carry"] = 0
		sauce += dropped
		sauce_deposits += dropped
		world_view.set_sauce(sauce)
		AudioManager.play("place", 1.06, -6.0)
		_float_text("+%d SAUCE" % dropped, WorldView.PREP_CENTER + Vector2(-40.0, -72.0), Color("#ffe15a"))
	w["state"] = "idle"


func _nearest_ripe_plot(from: Vector2) -> int:
	var best := -1
	var best_dist := INF
	for i in PLOT_COUNT:
		if int(plot_timers[i]) != 0:
			continue
		var d := from.distance_to(world_view.plot_center(i))
		if d < best_dist:
			best_dist = d
			best = i
	return best


func _update_runner(delta: float) -> void:
	var w: Dictionary = workers["runner"]
	if not bool(w["hired"]):
		return
	if not bool(w["has_target"]):
		_plan_runner(w)
	_move_worker(w, delta, RUNNER_SPEED, _runner_arrive.bind(w))


func _plan_runner(w: Dictionary) -> void:
	var slot := _nearest_ready_pizza(w["pos"])
	if slot >= 0 and int(w["carry"]) < RUNNER_CARRY_CAP:
		w["state"] = "to_pass"
		w["slot"] = slot
		w["target"] = world_view.pass_center(slot)
		w["has_target"] = true
	elif int(w["carry"]) > 0 or (w["pos"] as Vector2).distance_to(RUNNER_DROP_POINT) > 4.0:
		w["state"] = "to_counter"
		w["target"] = RUNNER_DROP_POINT
		w["has_target"] = true


func _runner_arrive(w: Dictionary) -> void:
	var state := str(w["state"])
	if state == "to_pass":
		var slot := int(w["slot"])
		if ready_pizzas.has(slot) and int(w["carry"]) < RUNNER_CARRY_CAP:
			ready_pizzas.erase(slot)
			w["carry"] = int(w["carry"]) + 1
			var ev = pizza_views.get(slot)
			pizza_views.erase(slot)
			if ev != null and is_instance_valid(ev):
				var tw = ev.create_tween()
				tw.set_parallel(true)
				tw.tween_property(ev, "scale", Vector2(0.3, 0.3), 0.12)
				tw.tween_property(ev, "modulate:a", 0.0, 0.12)
				tw.chain().tween_callback(ev.queue_free)
			AudioManager.play("pop", 1.25, -7.0)
	elif state == "to_counter" and int(w["carry"]) > 0:
		var dropped := int(w["carry"])
		w["carry"] = 0
		counter_stock += dropped
		AudioManager.play("place", 1.1, -6.0)
		_float_text("+%d COUNTER" % dropped, WorldView.COUNTER_CENTER + Vector2(40.0, -112.0), Color("#bfe8ff"))
	w["state"] = "idle"


func _nearest_ready_pizza(from: Vector2) -> int:
	var best := -1
	var best_dist := INF
	for slot_v in ready_pizzas:
		var slot := int(slot_v)
		var d := from.distance_to(world_view.pass_center(slot))
		if d < best_dist:
			best_dist = d
			best = slot
	return best


# --- service counter queue ----------------------------------------------------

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
	# Queue customers walk toward their slot and idle-bob once waiting.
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
	# Served customers walk off with their pizza box, fading at the edge.
	for i in range(leavers.size() - 1, -1, -1):
		var l: Dictionary = leavers[i]
		var lpos: Vector2 = l["pos"]
		var exit_pt := Vector2(1100.0, 1436.0 + float(int(l["lane"]) % 4) * 22.0)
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
	if queue.is_empty():
		return
	var c: Dictionary = queue.pop_front()
	var view = c["view"]
	if view != null and is_instance_valid(view):
		view.set_has_pizza(true)
		view.set_waiting(false)
		var tw = view.create_tween()
		tw.tween_property(view, "scale", Vector2(1.08, 1.08), 0.10).set_ease(Tween.EASE_OUT)
		tw.tween_property(view, "scale", Vector2(0.95, 0.95), 0.14).set_ease(Tween.EASE_IN)
	leavers.append({"view": view, "pos": c["pos"], "lane": customer_served_count})
	customer_served_count += 1
	counter_stock -= 1
	var coins := int(level["pizza_value"])
	money += coins
	earned += coins
	pizzas_sold += 1
	AudioManager.play("box_full", 1.08, -8.0)
	_float_text("+%d" % coins, WorldView.COUNTER_CENTER + Vector2(40.0, -100.0), Color("#ffe15a"))
	_punch_label(coins_label)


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

	var lines: Array = ["%d coins earned  -  %d ovens  -  Kitchen LV %d" % [earned, ovens, kitchen_level]]
	if mode == "daily":
		var rec := SaveManager.record_daily_win(GAME_ID, date_string, {
			"time_ms": elapsed_ms,
			"goal_coins": int(level["goal_coins"]),
			"kitchen_level": kitchen_level,
			"ovens": ovens,
			"tomatoes": tomatoes_harvested,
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
		"title": "PIZZA COMPLETE!",
		"time_ms": elapsed_ms,
		"lines": lines,
	}
	var overlay: Control = WinOverlay.new()
	overlay.setup(info)
	ui_layer.add_child(overlay)
