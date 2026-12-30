extends Node2D
## Bakery Tycoon controller (movement prototype): the virtual joystick walks
## the baker around a two-stage bread kitchen. Dough from the flour sacks is
## portioned into proofing trays at the PREP table. Trays proof on a timer;
## proofed dough is moved into free ovens, bakes on a timer, and baked loaves
## are carried to the display baskets/counter where queued customers pay.
## Buy ovens, proofing trays, bakery upgrades and helpers (BAKER automates
## prep + proof-to-oven + dough restock, PACKER moves baked loaves to the
## display, CASHIER serves the queue) at in-world purchase pads.
## The level economy (goal, prices, upgrades) comes from BakeryGenerator.

const Gen := preload("res://games/bakery/bakery_generator.gd")
const Daily := preload("res://core/daily_seed.gd")
const WorldView := preload("res://games/bakery/bakery_world_view.gd")
const HudView := preload("res://games/bakery/bakery_hud_view.gd")
const JoystickView := preload("res://scripts/world/joystick_view.gd")
const DoughView := preload("res://games/bakery/bakery_dough_view.gd")
const OvenView := preload("res://games/bakery/bakery_oven_view.gd")
const BreadView := preload("res://games/bakery/bakery_bread_view.gd")
const WorkerView := preload("res://games/bakery/bakery_worker_view.gd")
const CustomerView := preload("res://games/bakery/bakery_customer_view.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")
const Backdrop := preload("res://scripts/ui/arcade_backdrop.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")

const GAME_ID := "bakery"
const PLAYER_SPEED := 430.0
const JOYSTICK_RADIUS := 110.0
const JOYSTICK_DEADZONE := 0.18
const PLAY_MIN := Vector2(112.0, 440.0)
const PLAY_MAX := Vector2(968.0, 1530.0)
const START_POS := Vector2(300.0, 940.0)
const PAD_RADIUS := 52.0
const PREP_RADIUS := 96.0
const DOUGH_STOCK_RADIUS := 64.0
const PROOF_PICK_RADIUS := 50.0
const OVEN_RADIUS := 58.0
const COUNTER_RADIUS := 108.0
const CUSTOMER_SPEED := 230.0
const MAX_QUEUE := 4
const FIRST_CUSTOMER_TICKS := 4
const CUSTOMER_INTERVAL_TICKS := 8
const PLAYER_SERVE_TICKS := 4
const CUSTOMER_SPAWN_POINT := Vector2(1010.0, 1450.0)
const CAMERA_ZOOM := 1.5
const QUEUE_SLOTS := [
	Vector2(840.0, 1425.0), Vector2(748.0, 1448.0), Vector2(656.0, 1471.0), Vector2(564.0, 1494.0),
]
const BAKER_SPEED := 360.0
const PACKER_SPEED := 380.0
const BAKER_STATION_OFFSET := Vector2(0.0, 36.0)
const PACKER_STATION_OFFSET := Vector2(0.0, 36.0)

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
var dough := 0
var carry_dough := 0
var carry_bread := 0
var proof_slots := 3
var proof_timers: Array = []
var proofed: Array = []
var ovens := 1
var oven_timers: Array = []
var baked: Array = []
var display_stock := 0
var bakery_level := 0
var trays_prepped := 0
var trays_moved := 0
var loaves_baked := 0
var loaves_collected := 0
var bread_sold := 0
var ovens_bought := 0
var proof_bought := 0
var dough_batches_bought := 0
var pad_oven := PadZone.new()
var pad_proof := PadZone.new()
var pad_upgrade := PadZone.new()
var pad_baker := PadZone.new()
var pad_packer := PadZone.new()
var pad_cashier := PadZone.new()
var queue_flow := QueueFlow.new()

# Hired helpers, display breads and customer queue.
var workers: Dictionary = {}
var baker_timer := 0
var packer_timer := 0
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
var dough_layer: Node2D
var oven_layer: Node2D
var bread_layer: Node2D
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
var dough_label: Label
var bakery_label: Label
var prep_label: Label
var proof_label: Label
var ovens_label: Label
var counter_label: Label
var carry_label: Label
var oven_pad_label: Label
var proof_pad_label: Label
var upgrade_pad_label: Label
var baker_pad_label: Label
var packer_pad_label: Label
var cashier_pad_label: Label
var proof_views: Array = []
var oven_views: Array = []
var bread_views: Array = []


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
	dough = int(level["starting_dough"])
	carry_dough = 0
	carry_bread = 0
	proof_slots = int(level["starting_proof"])
	proof_timers = []
	for _i in proof_slots:
		proof_timers.append(0)
	proofed = []
	ovens = int(level["starting_ovens"])
	oven_timers = []
	for _i in ovens:
		oven_timers.append(0)
	baked = []
	display_stock = 0
	bakery_level = 0
	trays_prepped = 0
	trays_moved = 0
	loaves_baked = 0
	loaves_collected = 0
	bread_sold = 0
	ovens_bought = 0
	proof_bought = 0
	dough_batches_bought = 0
	pad_oven.reset()
	pad_proof.reset()
	pad_upgrade.reset()
	pad_baker.reset()
	pad_packer.reset()
	pad_cashier.reset()
	workers = {
		"baker": _new_worker_state(),
		"packer": _new_worker_state(),
	}
	baker_timer = 0
	packer_timer = 0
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


func _new_proof_timers(count: int) -> Array:
	var out: Array = []
	for _i in count:
		out.append(0)
	return out


# --- layout / economy helpers ----------------------------------------------

func bakery_upgrade_count() -> int:
	return (level["bakery_upgrade_costs"] as Array).size()


func display_capacity() -> int:
	return int(level["display_capacity"]) + bakery_level * int(level["bakery_upgrade_slots"])


func carry_total() -> int:
	return carry_dough + carry_bread


func carry_cap() -> int:
	return int(level["carry_capacity"]) + bakery_level * int(level["bakery_upgrade_carry"])


func max_ovens_cap() -> int:
	return int(level["max_ovens"]) + bakery_level * int(level["bakery_upgrade_ovens"])


func max_proof_cap() -> int:
	return int(level["max_proof"]) + bakery_level * int(level["bakery_upgrade_proof"])


func next_oven_cost() -> int:
	if ovens >= max_ovens_cap():
		return -1
	var costs: Array = level["oven_costs"]
	if ovens < 0 or ovens >= costs.size():
		return -1
	return int(costs[ovens])


func next_proof_cost() -> int:
	if proof_slots >= max_proof_cap():
		return -1
	var costs: Array = level["proof_costs"]
	if proof_slots < 0 or proof_slots >= costs.size():
		return -1
	return int(costs[proof_slots])


func next_bakery_cost() -> int:
	var costs: Array = level["bakery_upgrade_costs"]
	if bakery_level >= costs.size():
		return -1
	return int(costs[bakery_level])


func baker_cost() -> int:
	return int(level["baker_cost"])


func packer_cost() -> int:
	return TycoonMath.round5(float(int(level["baker_cost"])) * 1.4)


func cashier_cost() -> int:
	return int(level["cashier_cost"])


func pad_oven_pos() -> Vector2:
	return Vector2(750.0, 468.0)


## Proofing pad sits directly under the proofing rack and follows its full
## reserved footprint (bought trays plus future slots) down as it expands.
func pad_proof_pos() -> Vector2:
	var slots := maxi(proof_slots, max_proof_cap())
	var rows := maxi(1, int(ceil(float(slots) / float(WorldView.PROOF_COLS))))
	var rack_bottom := WorldView.PROOF_ORIGIN.y - 48.0 + float(rows) * WorldView.PROOF_STEP.y + 22.0
	var rack_center_x := WorldView.PROOF_ORIGIN.x + float(WorldView.PROOF_COLS - 1) * WorldView.PROOF_STEP.x * 0.5
	return Vector2(rack_center_x, rack_bottom + 70.0)


func pad_upgrade_pos() -> Vector2:
	return Vector2(410.0 + float(bakery_level) * 84.0, 628.0)


## Baker pad sits beside the prep table / proofing area.
func pad_baker_pos() -> Vector2:
	return Vector2(150.0, 930.0)


## Packer pad sits above the ovens, next to the OVEN pad.
func pad_packer_pos() -> Vector2:
	return Vector2(942.0, 452.0)


## Cashier pad sits at the left of the service counter.
func pad_cashier_pos() -> Vector2:
	return Vector2(628.0, 1345.0)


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


func _first_free_proof_slot() -> int:
	for i in proof_slots:
		if int(proof_timers[i]) == 0 and not proofed.has(i):
			return i
	return -1


func _first_free_oven() -> int:
	for i in ovens:
		if int(oven_timers[i]) == 0 and not baked.has(i):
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
	world_view.configure(bakery_level, proof_slots, ovens, bakery_upgrade_count(), max_proof_cap(), max_ovens_cap())
	world_viewport.add_child(world_view)

	dough_layer = Node2D.new()
	dough_layer.z_index = 3
	world_viewport.add_child(dough_layer)

	bread_layer = Node2D.new()
	bread_layer.z_index = 4
	world_viewport.add_child(bread_layer)

	oven_layer = Node2D.new()
	oven_layer.z_index = 5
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
	# Include the player's full drawing bounds at every edge of the playfield.
	world_camera.limit_left = WorldView.PLAY_RECT.position.x
	world_camera.limit_right = WorldView.PLAY_RECT.end.x
	world_camera.limit_top = WorldView.PLAY_RECT.position.y - 40.0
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

	ui_layer.add_child(Style.make_title("BAKERY TYCOON"))
	ui_layer.add_child(Style.make_mode("DAILY" if mode == "daily" else "PRACTICE"))
	time_label = Style.make_time("00:00")
	ui_layer.add_child(time_label)
	progress_label = Style.make_progress("")
	ui_layer.add_child(progress_label)
	hint_label = Style.make_hint("Drag to walk - prep dough at PREP, proof it, then move trays to the OVEN")
	ui_layer.add_child(hint_label)

	coins_label = _stat_label(Vector2(64.0 + 86.0, 288.0), 226.0)
	ui_layer.add_child(coins_label)
	dough_label = _stat_label(Vector2(380.0 + 86.0, 288.0), 202.0)
	ui_layer.add_child(dough_label)
	bakery_label = _stat_label(Vector2(692.0 + 86.0, 288.0), 230.0)
	ui_layer.add_child(bakery_label)

	prep_label = _station_label("PREP", Rect2(150.0, 684.0, 140.0, 28.0), Color("#ffe6a8"))
	proof_label = _station_label("PROOF 0/3", Rect2(388.0, 684.0, 260.0, 28.0), Color("#ffe6a8"))
	ovens_label = _station_label("OVENS 1", Rect2(700.0, 604.0, 100.0, 24.0), Color("#ffe6a8"))
	counter_label = _station_label("BASKETS 0  QUEUE 0", Rect2(WorldView.COUNTER_CENTER.x - 140.0, 1094.0, 280.0, 32.0), Color("#ffe6a8"))

	oven_pad_label = _pad_label()
	proof_pad_label = _pad_label()
	upgrade_pad_label = _pad_label()
	baker_pad_label = _pad_label()
	packer_pad_label = _pad_label()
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


func _station_label(text: String, rect: Rect2, color: Color) -> Label:
	var l := Ui.label(text, 23, color)
	l.position = rect.position
	l.size = rect.size
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Style.HUD_OUTLINE)
	world_ui.add_child(l)
	return l


func _stat_label(pos: Vector2, width: float) -> Label:
	var l := Ui.label("", 40, Color("#ffffff"))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.position = pos
	l.size = Vector2(width, 84.0)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Style.HUD_OUTLINE)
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


func _build_views() -> void:
	for ch in dough_layer.get_children():
		ch.queue_free()
	for ch in oven_layer.get_children():
		ch.queue_free()
	proof_views.clear()
	oven_views.clear()
	for i in proof_slots:
		_add_proof_view(i)
	for i in ovens:
		_add_oven_view(i, false)
	_sync_proof_views()
	_sync_oven_views()
	_sync_bread_views()


func _add_proof_view(i: int) -> void:
	var dv = DoughView.new()
	dv.setup(72.0)
	dv.position = world_view.proof_center(i)
	dv.set_state("empty", 0.0)
	dough_layer.add_child(dv)
	proof_views.append(dv)


func _add_oven_view(i: int, pop_in: bool) -> void:
	var ov = OvenView.new()
	ov.setup(80.0)
	ov.place(world_view.oven_center(i))
	oven_layer.add_child(ov)
	oven_views.append(ov)
	if pop_in:
		ov.appear()
	else:
		ov.start_idle()


func _sync_proof_views() -> void:
	var proof_ticks := maxi(1, int(level["proof_ticks"]))
	while proof_views.size() < proof_slots:
		_add_proof_view(proof_views.size())
	for i in proof_views.size():
		var view = proof_views[i]
		if view == null or not is_instance_valid(view):
			continue
		if i >= proof_slots:
			view.visible = false
			continue
		view.visible = true
		if proofed.has(i):
			view.set_state("proofed", 1.0)
		elif int(proof_timers[i]) > 0:
			var prog := clampf(1.0 - float(int(proof_timers[i])) / float(proof_ticks), 0.0, 1.0)
			view.set_state("proofing", prog)
		else:
			view.set_state("empty", 0.0)


func _sync_oven_views() -> void:
	var bake_ticks := maxi(1, int(level["bake_ticks"]))
	for i in oven_views.size():
		var view = oven_views[i]
		if view == null or not is_instance_valid(view):
			continue
		if i >= ovens:
			view.visible = false
			continue
		view.visible = true
		if baked.has(i):
			view.set_state("baked", 1.0)
		elif int(oven_timers[i]) > 0:
			var prog := clampf(1.0 - float(int(oven_timers[i])) / float(bake_ticks), 0.0, 1.0)
			view.set_state("baking", prog)
		else:
			view.set_state("free", 0.0)


func _sync_bread_views() -> void:
	var shown := clampf(float(display_stock), 0.0, float(display_capacity()))
	while bread_views.size() > int(shown):
		var bv = bread_views.pop_back()
		if bv != null and is_instance_valid(bv):
			bv.queue_free()
	while bread_views.size() < int(shown):
		var idx := bread_views.size()
		var bv2 = BreadView.new()
		bv2.setup(32.0)
		bv2.position = world_view.basket_center(mini(idx, 9))
		bread_layer.add_child(bv2)
		bv2.appear()
		bread_views.append(bv2)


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
	_update_carry_label()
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


func _update_workers(delta: float) -> void:
	if finished:
		return
	_update_baker(delta)
	_update_packer(delta)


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


func _update_baker(delta: float) -> void:
	var w: Dictionary = workers["baker"]
	if not bool(w["hired"]):
		return
	if str(w["state"]) != "idle" and bool(w["has_target"]):
		_move_worker(w, delta, BAKER_SPEED, _baker_arrive.bind(w))
		return
	if baker_timer > 0:
		return
	_plan_baker(w)
	if bool(w["has_target"]):
		_move_worker(w, delta, BAKER_SPEED, _baker_arrive.bind(w))


func _plan_baker(w: Dictionary) -> void:
	if int(w["carry"]) > 0:
		var free_oven := _first_free_oven()
		if free_oven >= 0:
			w["state"] = "to_oven"
			w["slot"] = free_oven
			w["target"] = world_view.oven_center(free_oven)
			w["has_target"] = true
		return
	if not proofed.is_empty():
		var free_oven2 := _first_free_oven()
		if free_oven2 >= 0:
			var slot := int(proofed[0])
			w["state"] = "to_proof"
			w["slot"] = slot
			w["target"] = world_view.proof_center(slot)
			w["has_target"] = true
			return
	if dough <= int(level["dough_restock_at"]) and money >= int(level["dough_bag_cost"]):
		w["state"] = "to_dough"
		w["slot"] = -1
		w["target"] = WorldView.DOUGH_STOCK_POINT
		w["has_target"] = true
		return
	if dough > 0 and _first_free_proof_slot() >= 0:
		w["state"] = "to_prep"
		w["slot"] = -1
		w["target"] = WorldView.PREP_CENTER
		w["has_target"] = true


func _baker_arrive(w: Dictionary) -> void:
	var state := str(w["state"])
	w["state"] = "idle"
	w["has_target"] = false
	if baker_timer > 0:
		return
	if state == "to_prep":
		if dough > 0:
			var slot := _first_free_proof_slot()
			if slot >= 0:
				_prep_tray(slot)
				_sync_proof_views()
				baker_timer = int(level["baker_ticks"])
				AudioManager.play("place", 1.02, -12.0)
	elif state == "to_proof":
		var proof_slot := int(w["slot"])
		var free_oven := _first_free_oven()
		if proof_slot >= 0 and proof_slot < proof_slots and proofed.has(proof_slot) and free_oven >= 0:
			proofed.erase(proof_slot)
			proof_timers[proof_slot] = 0
			w["carry"] = 1
			_set_worker_carry(w, "dough")
			w["slot"] = -1
			_sync_proof_views()
			baker_timer = int(level["baker_ticks"])
			AudioManager.play("pop", 1.22, -10.0)
	elif state == "to_oven":
		var oven_idx := int(w["slot"])
		w["slot"] = -1
		if int(w["carry"]) > 0 and oven_idx >= 0 and oven_idx < ovens \
				and int(oven_timers[oven_idx]) == 0 and not baked.has(oven_idx):
			w["carry"] = 0
			_set_worker_carry(w, "")
			oven_timers[oven_idx] = int(level["bake_ticks"])
			trays_moved += 1
			_sync_oven_views()
			baker_timer = int(level["baker_ticks"])
			AudioManager.play("place", 1.02, -12.0)
	elif state == "to_dough":
		if dough <= int(level["dough_restock_at"]) and money >= int(level["dough_bag_cost"]):
			_restock_dough()
			baker_timer = int(level["baker_ticks"])


func _update_packer(delta: float) -> void:
	var w: Dictionary = workers["packer"]
	if not bool(w["hired"]):
		return
	if str(w["state"]) != "idle" and bool(w["has_target"]):
		_move_worker(w, delta, PACKER_SPEED, _packer_arrive.bind(w))
		return
	if packer_timer > 0:
		return
	_plan_packer(w)
	if bool(w["has_target"]):
		_move_worker(w, delta, PACKER_SPEED, _packer_arrive.bind(w))


func _plan_packer(w: Dictionary) -> void:
	if int(w["carry"]) > 0:
		if display_stock < display_capacity():
			w["state"] = "to_counter"
			w["slot"] = -1
			w["target"] = WorldView.COUNTER_CENTER
			w["has_target"] = true
		return
	if not baked.is_empty():
		var oven_idx := int(baked[0])
		w["state"] = "to_oven"
		w["slot"] = oven_idx
		w["target"] = world_view.oven_center(oven_idx)
		w["has_target"] = true


func _packer_arrive(w: Dictionary) -> void:
	var state := str(w["state"])
	w["state"] = "idle"
	w["has_target"] = false
	if packer_timer > 0:
		return
	if state == "to_oven":
		var oven_idx := int(w["slot"])
		if oven_idx >= 0 and oven_idx < ovens and baked.has(oven_idx):
			baked.erase(oven_idx)
			oven_timers[oven_idx] = 0
			w["carry"] = int(w["carry"]) + 1
			_set_worker_carry(w, "bread")
			w["slot"] = -1
			loaves_collected += 1
			packer_timer = int(level["packer_ticks"])
			_sync_oven_views()
			AudioManager.play("pop", 1.22, -10.0)
	elif state == "to_counter":
		var space := display_capacity() - display_stock
		if int(w["carry"]) > 0 and space > 0:
			var moved := mini(int(w["carry"]), space)
			w["carry"] = int(w["carry"]) - moved
			_set_worker_carry(w, "bread" if int(w["carry"]) > 0 else "")
			display_stock += moved
			packer_timer = int(level["packer_ticks"])
			_sync_bread_views()
			AudioManager.play("place", 1.1, -10.0)
			Juice.dust(fx_layer, WorldView.COUNTER_CENTER + Vector2(0.0, -20.0), Color("#ffe08a"))
			_float_text("+%d BASKETS" % moved, WorldView.COUNTER_CENTER + Vector2(0.0, -112.0), Color("#bfe8ff"))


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
	_update_carry_label()


## Keep the player carry badge above the baker but fully inside the camera's
## visible world rect (clamped to the camera limits) at every playfield edge.
func _update_carry_label() -> void:
	if carry_label == null or world_viewport == null or world_camera == null or player_root == null:
		return
	var target := player_root.position + Vector2(-90.0, -118.0)
	var zoom := maxf(0.01, world_camera.zoom.x)
	var half_view := Vector2(world_viewport.size) / (2.0 * zoom)
	var center := Vector2(
		clampf(player_root.position.x, world_camera.limit_left + half_view.x, world_camera.limit_right - half_view.x),
		clampf(player_root.position.y, world_camera.limit_top + half_view.y, world_camera.limit_bottom - half_view.y))
	var vis_left := center.x - half_view.x
	var vis_right := center.x + half_view.x
	var vis_top := center.y - half_view.y
	var vis_bottom := center.y + half_view.y
	var label_size := carry_label.size
	var margin := 6.0
	target.x = clampf(target.x, vis_left + margin, maxf(vis_left + margin, vis_right - label_size.x - margin))
	target.y = clampf(target.y, vis_top + margin, maxf(vis_top + margin, vis_bottom - label_size.y - margin))
	carry_label.position = target


func _interact() -> void:
	if finished:
		return
	# 1. Buy a dough bag at the flour sacks when dough is low.
	if player_pos.distance_to(WorldView.DOUGH_STOCK_POINT) <= DOUGH_STOCK_RADIUS \
			and dough <= int(level["dough_restock_at"]) and money >= int(level["dough_bag_cost"]):
		_restock_dough()
	# 2. Prep dough trays at the prep table (fills every free proof tray).
	if dough > 0 and player_pos.distance_to(WorldView.PREP_CENTER) <= PREP_RADIUS:
		var prepped := 0
		while dough > 0:
			var slot := _first_free_proof_slot()
			if slot < 0:
				break
			_prep_tray(slot)
			prepped += 1
		if prepped > 0:
			_sync_proof_views()
			AudioManager.play("place", 1.05, -4.0)
			Juice.dust(fx_layer, WorldView.PREP_CENTER + Vector2(0.0, -34.0), Color("#fff1c4"))
			_float_text("+%d TRAYS" % prepped, WorldView.PREP_CENTER + Vector2(0.0, -76.0), Color("#ffd25a"))
	# 3. Pick proofed dough trays from the proofing rack.
	if carry_total() < carry_cap():
		for i in proof_slots:
			if not proofed.has(i):
				continue
			if player_pos.distance_to(world_view.proof_center(i)) <= PROOF_PICK_RADIUS:
				proofed.erase(i)
				proof_timers[i] = 0
				carry_dough += 1
				_sync_proof_views()
				AudioManager.play("pop", 1.25, -6.0)
				break
	# 4. Ovens: pick baked bread or load proofed dough.
	for i in ovens:
		if player_pos.distance_to(world_view.oven_center(i)) > OVEN_RADIUS:
			continue
		if baked.has(i):
			if carry_dough > 0:
				# Swap: take the baked loaf and load proofed dough into the freed
				# oven without needing spare carry room (prevents a full dough bag
				# from blocking a single-oven bakery).
				baked.erase(i)
				carry_bread += 1
				loaves_collected += 1
				carry_dough -= 1
				oven_timers[i] = int(level["bake_ticks"])
				trays_moved += 1
				_sync_oven_views()
				AudioManager.play("place", 1.05, -4.0)
				Juice.dust(fx_layer, world_view.oven_center(i) + Vector2(0.0, -10.0), Color("#ffe08a"))
				_float_text("LOAF + BAKING", world_view.oven_center(i) + Vector2(0.0, -66.0), Color("#ffd25a"))
				break
			elif carry_total() < carry_cap():
				baked.erase(i)
				oven_timers[i] = 0
				carry_bread += 1
				loaves_collected += 1
				_sync_oven_views()
				AudioManager.play("pop", 1.25, -6.0)
				break
		elif carry_dough > 0 and int(oven_timers[i]) == 0:
			carry_dough -= 1
			oven_timers[i] = int(level["bake_ticks"])
			trays_moved += 1
			_sync_oven_views()
			AudioManager.play("place", 1.05, -4.0)
			_float_text("BAKING", world_view.oven_center(i) + Vector2(0.0, -66.0), Color("#ffd25a"))
			break
	# 5. Drop baked loaves into the counter display baskets.
	if carry_bread > 0 and player_pos.distance_to(WorldView.COUNTER_CENTER) <= COUNTER_RADIUS:
		var space := display_capacity() - display_stock
		if space > 0:
			var moved := mini(carry_bread, space)
			carry_bread -= moved
			display_stock += moved
			_sync_bread_views()
			AudioManager.play("place", 1.05, -4.0)
			Juice.dust(fx_layer, WorldView.COUNTER_CENTER + Vector2(0.0, -20.0), Color("#ffe08a"))
			_float_text("+%d BASKETS" % moved, WorldView.COUNTER_CENTER + Vector2(0.0, -112.0), Color("#bfe8ff"))
	# 6. Purchase pads: edge-triggered purchases while standing on a pad.
	if pad_oven.entered(player_pos, pad_oven_pos(), PAD_RADIUS) and next_oven_cost() >= 0:
		_try_buy_oven()
	if pad_proof.entered(player_pos, pad_proof_pos(), PAD_RADIUS) and next_proof_cost() >= 0:
		_try_buy_proof()
	if pad_upgrade.entered(player_pos, pad_upgrade_pos(), PAD_RADIUS) and next_bakery_cost() >= 0:
		_try_upgrade_bakery()
	if pad_baker.entered(player_pos, pad_baker_pos(), PAD_RADIUS) and not bool((workers["baker"] as Dictionary)["hired"]):
		_try_hire_baker()
	if pad_packer.entered(player_pos, pad_packer_pos(), PAD_RADIUS) and not bool((workers["packer"] as Dictionary)["hired"]):
		_try_hire_packer()
	if pad_cashier.entered(player_pos, pad_cashier_pos(), PAD_RADIUS) and not cashier_hired:
		_try_hire_cashier()

	_sync_labels()
	if not finished and earned >= int(level["goal_coins"]):
		_win()


func _prep_tray(slot: int) -> void:
	dough -= 1
	proof_timers[slot] = int(level["proof_ticks"])
	trays_prepped += 1


func _restock_dough() -> void:
	var cost := int(level["dough_bag_cost"])
	if money < cost:
		return
	money -= cost
	dough += int(level["dough_bag_size"])
	dough_batches_bought += 1
	AudioManager.play("place", 1.05, -5.0)
	Juice.dust(fx_layer, WorldView.DOUGH_STOCK_POINT + Vector2(0.0, 16.0), Color("#fff1c4"))
	_float_text("+%d DOUGH" % int(level["dough_bag_size"]), WorldView.DOUGH_STOCK_POINT + Vector2(0.0, -60.0), Color("#fff1c4"))


func _try_buy_oven() -> void:
	var cost := next_oven_cost()
	if cost < 0:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("MAX OVENS", pad_oven_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_oven_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	ovens += 1
	oven_timers.append(0)
	ovens_bought += 1
	world_view.set_ovens(ovens, max_ovens_cap())
	_add_oven_view(ovens - 1, true)
	_sync_oven_views()
	Juice.dust(fx_layer, pad_oven_pos(), Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("+1 OVEN", pad_oven_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _try_buy_proof() -> void:
	var cost := next_proof_cost()
	if cost < 0:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("MAX PROOF", pad_proof_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_proof_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	proof_slots += 1
	proof_timers.append(0)
	proof_bought += 1
	world_view.set_proof_slots(proof_slots, max_proof_cap())
	_sync_proof_views()
	Juice.dust(fx_layer, pad_proof_pos(), Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("+1 PROOF TRAY", pad_proof_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _try_upgrade_bakery() -> void:
	var cost := next_bakery_cost()
	if cost < 0:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("BAKERY MAX", pad_upgrade_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_upgrade_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	bakery_level += 1
	world_view.set_bakery(bakery_level, proof_slots, ovens, bakery_upgrade_count(), max_proof_cap(), max_ovens_cap())
	Juice.dust(fx_layer, Vector2(360.0, 600.0), Color("#ffd76a"))
	AudioManager.play("unlock", 0.9, -4.0)
	_float_text("BAKERY LV %d" % bakery_level, pad_upgrade_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _try_hire_baker() -> void:
	var w: Dictionary = workers["baker"]
	if bool(w["hired"]):
		return
	var cost := baker_cost()
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_baker_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	w["hired"] = true
	baker_timer = int(level["baker_ticks"])
	w["state"] = "idle"
	w["has_target"] = false
	w["carry"] = 0
	w["carry_kind"] = ""
	w["slot"] = -1
	w["pos"] = pad_baker_pos() + BAKER_STATION_OFFSET
	var wv = WorkerView.new()
	wv.setup(92.0, 1)
	wv.position = w["pos"]
	npc_layer.add_child(wv)
	w["view"] = wv
	wv.appear()
	Juice.dust(fx_layer, w["pos"], Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("BAKER HIRED", pad_baker_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _try_hire_packer() -> void:
	var w: Dictionary = workers["packer"]
	if bool(w["hired"]):
		return
	var cost := packer_cost()
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_packer_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	w["hired"] = true
	packer_timer = int(level["packer_ticks"])
	w["state"] = "idle"
	w["has_target"] = false
	w["carry"] = 0
	w["carry_kind"] = ""
	w["slot"] = -1
	w["pos"] = pad_packer_pos() + PACKER_STATION_OFFSET
	var wv = WorkerView.new()
	wv.setup(92.0, 2)
	wv.position = w["pos"]
	npc_layer.add_child(wv)
	w["view"] = wv
	wv.appear()
	Juice.dust(fx_layer, w["pos"], Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("PACKER HIRED", pad_packer_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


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


# --- world tick (proofing + ovens + helpers + queue) -----------------------

func _world_tick() -> void:
	if finished:
		return
	var proof_changed := false
	for i in proof_slots:
		if int(proof_timers[i]) > 0:
			proof_timers[i] = int(proof_timers[i]) - 1
			proof_changed = true
			if int(proof_timers[i]) == 0 and not proofed.has(i):
				proofed.append(i)
				AudioManager.play("pop", 1.12, -12.0)
	proofed.sort()
	if proof_changed:
		_sync_proof_views()

	var oven_changed := false
	for i in ovens:
		if int(oven_timers[i]) > 0:
			oven_timers[i] = int(oven_timers[i]) - 1
			oven_changed = true
			if int(oven_timers[i]) == 0 and not baked.has(i):
				baked.append(i)
				loaves_baked += 1
				if i < oven_views.size():
					var ov = oven_views[i]
					if ov != null and is_instance_valid(ov):
						ov.hop()
				AudioManager.play("pop", 1.18, -10.0)
	baked.sort()
	if oven_changed:
		_sync_oven_views()

	if bool((workers["baker"] as Dictionary)["hired"]) and baker_timer > 0:
		baker_timer -= 1
	if bool((workers["packer"] as Dictionary)["hired"]) and packer_timer > 0:
		packer_timer -= 1

	# Customers arrive at the counter until the queue is full.
	if queue_flow.tick_spawn(CUSTOMER_INTERVAL_TICKS):
		if queue.size() < MAX_QUEUE:
			_spawn_customer()
	# Serving: the cashier (or the player at the counter) sells display stock.
	queue_flow.tick_serve()
	var player_at_counter := player_pos.distance_to(WorldView.COUNTER_CENTER) <= COUNTER_RADIUS
	var can_serve := cashier_hired or player_at_counter
	if queue_flow.serve_ready() and can_serve and display_stock > 0 and not queue.is_empty() \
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
	# Served customers walk off with their bread, fading at the edge.
	for i in range(leavers.size() - 1, -1, -1):
		var l: Dictionary = leavers[i]
		var lpos: Vector2 = l["pos"]
		var exit_pt: Vector2 = l.get("exit", Vector2(1100.0, 1436.0 + float(int(l["lane"]) % 4) * 22.0))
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
		view.set_has_bread(true)
		view.set_waiting(false)
		var tw = view.create_tween()
		tw.tween_property(view, "scale", Vector2(1.08, 1.08), 0.10).set_ease(Tween.EASE_OUT)
		tw.tween_property(view, "scale", Vector2(0.95, 0.95), 0.14).set_ease(Tween.EASE_IN)
	leavers.append({"view": view, "pos": c["pos"], "lane": customer_served_count})
	customer_served_count += 1
	display_stock -= 1
	_sync_bread_views()
	var coins := int(level["bread_value"])
	money += coins
	earned += coins
	bread_sold += 1
	AudioManager.play("box_full", 1.08, -8.0)
	_float_text("+%d" % coins, WorldView.COUNTER_CENTER + Vector2(40.0, -100.0), Color("#ffe15a"))
	_punch_label(coins_label)


# --- labels / feedback -----------------------------------------------------

func _sync_labels() -> void:
	coins_label.text = "%d" % money
	dough_label.text = "%d" % dough
	bakery_label.text = "LV %d/%d" % [bakery_level, bakery_upgrade_count()]
	progress_label.text = "Earned %d / %d" % [earned, int(level["goal_coins"])]
	proof_label.text = "PROOF %d/%d" % [proofed.size(), proof_slots]
	ovens_label.text = "OVENS %d" % ovens
	counter_label.text = "BASKETS %d  QUEUE %d" % [display_stock, queue.size()]
	_sync_pads()
	carry_label.visible = carry_total() > 0
	if carry_total() > 0:
		var parts: Array = []
		if carry_dough > 0:
			parts.append("D%d" % carry_dough)
		if carry_bread > 0:
			parts.append("L%d" % carry_bread)
		carry_label.text = " ".join(parts)
	_update_hint()


func _sync_pads() -> void:
	var pads: Array = []
	var ocost := next_oven_cost()
	_sync_pad(oven_pad_label, pad_oven_pos(), ocost >= 0, "OVEN", maxi(0, ocost), money >= ocost and ocost >= 0, pads)
	var pcost := next_proof_cost()
	_sync_pad(proof_pad_label, pad_proof_pos(), pcost >= 0, "PROOF", maxi(0, pcost), money >= pcost and pcost >= 0, pads)
	var ucost := next_bakery_cost()
	_sync_pad(upgrade_pad_label, pad_upgrade_pos(), ucost >= 0, "UPGRADE", maxi(0, ucost), money >= ucost and ucost >= 0, pads)
	var bcost := baker_cost()
	var b_hired := bool((workers["baker"] as Dictionary)["hired"])
	_sync_pad(baker_pad_label, pad_baker_pos(), not b_hired, "BAKER", bcost, money >= bcost, pads)
	var kcost := packer_cost()
	var p_hired := bool((workers["packer"] as Dictionary)["hired"])
	_sync_pad(packer_pad_label, pad_packer_pos(), not p_hired, "PACKER", kcost, money >= kcost, pads)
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
	var text := "Drag to walk - prep dough at PREP, proof it, then move trays to the OVEN"
	if dough <= int(level["dough_restock_at"]) and money >= int(level["dough_bag_cost"]):
		text = "Grab a fresh dough bag from the FLOUR SACKS when the dough runs low"
	elif carry_dough > 0:
		text = "Carry proofed dough to a free OVEN to start baking"
	elif not proofed.is_empty():
		text = "Pick up proofed dough from the PROOF rack and load a free OVEN"
	elif not baked.is_empty():
		text = "Pick baked loaves from the OVEN and drop them at the COUNTER baskets"
	elif carry_bread > 0:
		text = "Drop baked loaves at the COUNTER baskets"
	elif display_stock > 0 and bread_sold == 0:
		text = "Stand at the COUNTER to serve queued customers, or hire a CASHIER"
	elif bread_sold > 0:
		text = "Keep proofing and baking - buy ovens, trays and helpers at the pads"
	else:
		var proofing := false
		for t in proof_timers:
			if int(t) > 0:
				proofing = true
				break
		if proofing:
			text = "Trays are proofing at PROOF - wait for them to puff up, then move them to an OVEN"
	if bakery_level >= bakery_upgrade_count() and bakery_upgrade_count() > 0:
		text = "Bakery fully upgraded - reach the coin goal as fast as you can"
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

	var lines: Array = ["%d coins earned  -  %d loaves sold  -  Bakery LV %d" % [earned, bread_sold, bakery_level]]
	if mode == "daily":
		var rec := SaveManager.record_daily_win(GAME_ID, date_string, {
			"time_ms": elapsed_ms,
			"goal_coins": int(level["goal_coins"]),
			"bakery_level": bakery_level,
			"ovens": ovens,
			"proof_slots": proof_slots,
			"trays_prepped": trays_prepped,
			"loaves_baked": loaves_baked,
			"loaves_collected": loaves_collected,
			"bread_sold": bread_sold,
			"dough_batches_bought": dough_batches_bought,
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
		"title": "BAKERY COMPLETE!",
		"time_ms": elapsed_ms,
		"lines": lines,
	}
	var overlay: Control = WinOverlay.new()
	overlay.setup(info)
	ui_layer.add_child(overlay)
