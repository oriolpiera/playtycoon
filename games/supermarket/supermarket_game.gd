extends Node2D
## Supermarket Tycoon controller (movement prototype): the virtual joystick
## walks the market manager around a supermarket. Pick up product boxes at the
## WAREHOUSE and carry them to shelving units; boxes become shelf stock up to
## each shelf's capacity. Shoppers walk in, take one item from a stocked shelf
## and join the checkout queue; standing at CHECKOUT (or hiring the cashier)
## serves the queue for item_value coins. Pads buy shelves, expand the market,
## buy warehouse box batches and hire the stocker/cashier helpers. The level
## economy (goal, prices, market upgrade) comes from SupermarketGenerator.

const Gen := preload("res://games/supermarket/supermarket_generator.gd")
const Daily := preload("res://core/daily_seed.gd")
const WorldView := preload("res://games/supermarket/supermarket_world_view.gd")
const HudView := preload("res://games/supermarket/supermarket_hud_view.gd")
const JoystickView := preload("res://scripts/world/joystick_view.gd")
const WorkerView := preload("res://games/supermarket/supermarket_worker_view.gd")
const CustomerView := preload("res://games/supermarket/supermarket_customer_view.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const StuckOverlay := preload("res://scripts/ui/stuck_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")
const Backdrop := preload("res://scripts/ui/arcade_backdrop.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")

const GAME_ID := "supermarket"
const PLAYER_SPEED := 430.0
const JOYSTICK_RADIUS := 110.0
const JOYSTICK_DEADZONE := 0.18
const PLAY_MIN := Vector2(112.0, 440.0)
const PLAY_MAX := Vector2(968.0, 1530.0)
const START_POS := Vector2(500.0, 960.0)
const PAD_RADIUS := 52.0
const CARRY_BASE := 4
const CARRY_PER_UPGRADE := 1
const WAREHOUSE_POINT := Vector2(640.0, 540.0)
const WAREHOUSE_RADIUS := 78.0
const SHELF_RADIUS := 92.0
const CHECKOUT_CENTER := Vector2(825.0, 1300.0)
const CHECKOUT_RADIUS := 116.0
const CUSTOMER_SPAWN_POINT := Vector2(1030.0, 1450.0)
const CUSTOMER_SPEED := 380.0
const STOCKER_SPEED := 360.0
const STOCKER_CARRY_CAP := 3
const FIRST_CUSTOMER_TICKS := 4
const PLAYER_SERVE_TICKS := 4
const CASHIER_SERVE_TICKS := 10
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
var market_level := 0
var shelves := 2
var shelf_stock: Array = []
var warehouse_boxes := 0
var carry_boxes := 0
var boxes_bought := 0
var items_shelved := 0
var items_shopped := 0
var items_sold := 0
var shelves_built := 0
var pad_shelf := PadZone.new()
var pad_expand := PadZone.new()
var pad_boxes := PadZone.new()
var pad_stocker := PadZone.new()
var pad_cashier := PadZone.new()
var queue_flow := QueueFlow.new()

# Hired helpers and customer flow.
var workers: Dictionary = {}
var cashier_hired := false
var shoppers: Array = []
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
var boxes_label: Label
var market_label: Label
var warehouse_label: Label
var checkout_label: Label
var shelf_pad_label: Label
var expand_pad_label: Label
var boxes_pad_label: Label
var stocker_pad_label: Label
var cashier_pad_label: Label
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
	market_level = 0
	shelves = mini(int(level["starting_shelves"]), WorldView.SHELF_POSITIONS.size())
	shelf_stock = []
	for _i in shelves:
		shelf_stock.append(0)
	warehouse_boxes = int(level["starting_boxes"])
	carry_boxes = 0
	boxes_bought = 0
	items_shelved = 0
	items_shopped = 0
	items_sold = 0
	shelves_built = 0
	pad_shelf.reset()
	pad_expand.reset()
	pad_boxes.reset()
	pad_stocker.reset()
	pad_cashier.reset()
	workers = {
		"stocker": {
			"hired": false, "pos": pad_stocker_pos() + Vector2(0.0, 36.0), "target": Vector2.ZERO,
			"has_target": false, "state": "idle", "carry": 0, "shelf": -1,
			"view": null, "phase": 0.0,
		},
	}
	cashier_hired = false
	shoppers = []
	queue = []
	leavers = []
	queue_flow.reset(maxi(FIRST_CUSTOMER_TICKS, int(level["shop_ticks"])))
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


# --- layout / economy helpers ----------------------------------------------

func max_shelves_cap() -> int:
	var cap := int(level["max_shelves"]) + market_level * int(level["market_upgrade_shelves"])
	return mini(cap, WorldView.SHELF_POSITIONS.size())


func market_upgrade_count() -> int:
	return (level["market_upgrade_costs"] as Array).size()


func shelf_capacity() -> int:
	return int(level["shelf_capacity"]) + market_level * int(level["market_upgrade_capacity"])


func queue_cap() -> int:
	var cap := int(level["queue_capacity"]) + market_level * int(level["market_upgrade_queue"])
	return mini(cap, WorldView.QUEUE_SLOTS.size())


func carry_cap() -> int:
	return CARRY_BASE + market_level * int(level["market_upgrade_carry"])


## Aggregate shopper cadence: each shelf effectively runs its own shop timer
## (shop_ticks), so more shelves produce shoppers proportionally faster.
func shopper_interval_ticks() -> int:
	var sh := maxi(1, shelves)
	return maxi(1, int(round(float(int(level["shop_ticks"])) / float(sh))))


func next_shelf_cost() -> int:
	if shelves >= max_shelves_cap():
		return -1
	var costs: Array = level["shelf_costs"]
	if shelves < 0 or shelves >= costs.size():
		return -1
	return int(costs[shelves])


func next_expand_cost() -> int:
	var costs: Array = level["market_upgrade_costs"]
	if market_level >= costs.size():
		return -1
	return int(costs[market_level])


func stocker_cost() -> int:
	return int(level["stocker_cost"])


func cashier_cost() -> int:
	return int(level["cashier_cost"])


func pad_shelf_pos() -> Vector2:
	return Vector2(600.0, 1240.0)


## Expansion pad sits on the next storefront bay footprint.
func pad_expand_pos() -> Vector2:
	return Vector2(410.0 + float(market_level) * 88.0, 624.0)


func pad_boxes_pos() -> Vector2:
	return Vector2(860.0, 610.0)


func pad_stocker_pos() -> Vector2:
	return Vector2(150.0, 1220.0)


func pad_cashier_pos() -> Vector2:
	return Vector2(420.0, 1240.0)


func _shelf_info() -> Array:
	var info: Array = []
	var cap := shelf_capacity()
	for s in shelf_stock:
		info.append({"stock": int(s), "capacity": cap})
	return info


func _sync_shelves_view() -> void:
	if world_view != null:
		world_view.set_shelves(_shelf_info())


func _total_shelf_stock() -> int:
	var total := 0
	for s in shelf_stock:
		total += int(s)
	return total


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
	world_view.configure(market_level, _shelf_info(), max_shelves_cap(), market_upgrade_count())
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
	# Include the manager's full drawing bounds (including walk bob/rotation)
	# at every edge of the playfield.
	world_camera.limit_left = WorldView.PLAY_RECT.position.x - 12.0
	world_camera.limit_right = WorldView.PLAY_RECT.end.x + 12.0
	world_camera.limit_top = WorldView.PLAY_RECT.position.y - 48.0
	world_camera.limit_bottom = WorldView.PLAY_RECT.end.y + 32.0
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

	ui_layer.add_child(Style.make_title("SUPERMARKET TYCOON"))
	ui_layer.add_child(Style.make_mode("DAILY" if mode == "daily" else "PRACTICE"))
	time_label = Style.make_time("00:00")
	ui_layer.add_child(time_label)
	progress_label = Style.make_progress("")
	ui_layer.add_child(progress_label)
	hint_label = Style.make_hint("Drag to walk - carry boxes from WAREHOUSE to the shelves")
	ui_layer.add_child(hint_label)

	coins_label = _stat_label(Vector2(64.0 + 86.0, 288.0), 226.0)
	ui_layer.add_child(coins_label)
	boxes_label = _stat_label(Vector2(380.0 + 86.0, 288.0), 202.0)
	ui_layer.add_child(boxes_label)
	market_label = _stat_label(Vector2(692.0 + 86.0, 288.0), 230.0)
	ui_layer.add_child(market_label)

	warehouse_label = _station_label("BOXES 0", Rect2(520.0, 610.0, 240.0, 28.0), Color("#ffe6a8"))
	checkout_label = _station_label("QUEUE 0  SOLD 0", Rect2(660.0, 1272.0, 300.0, 30.0), Color("#ffe6a8"))
	shelf_pad_label = _pad_label()
	expand_pad_label = _pad_label()
	boxes_pad_label = _pad_label()
	stocker_pad_label = _pad_label()
	cashier_pad_label = _pad_label()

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


func _nearest_shelf_in_range(from: Vector2, radius: float) -> int:
	var best := -1
	var best_dist := INF
	for i in shelves:
		var d := from.distance_to(world_view.shelf_center(i))
		if d <= radius and d < best_dist:
			best_dist = d
			best = i
	return best


func _interact() -> void:
	if finished:
		return
	# 1. Pick warehouse boxes while standing at the warehouse (tops up carry).
	if player_pos.distance_to(WAREHOUSE_POINT) <= WAREHOUSE_RADIUS:
		if carry_boxes < carry_cap() and warehouse_boxes > 0:
			var take := mini(carry_cap() - carry_boxes, warehouse_boxes)
			carry_boxes += take
			warehouse_boxes -= take
			AudioManager.play("place", 1.12, -5.0)
			_float_text("+%d BOXES" % take, WAREHOUSE_POINT + Vector2(0.0, -82.0), Color("#bfe8ff"))
	# 2. Walk next to a shelf to drop carried boxes into its stock.
	if carry_boxes > 0:
		var si := _nearest_shelf_in_range(player_pos, SHELF_RADIUS)
		if si >= 0 and int(shelf_stock[si]) < shelf_capacity():
			var space := shelf_capacity() - int(shelf_stock[si])
			var drop := mini(carry_boxes, space)
			shelf_stock[si] = int(shelf_stock[si]) + drop
			carry_boxes -= drop
			items_shelved += drop
			AudioManager.play("place", 1.18, -6.0)
			_float_text("+%d STOCK" % drop, world_view.shelf_center(si) + Vector2(0.0, -82.0), Color("#9ff0b0"))
			_sync_shelves_view()
	# 3. Purchase pads: edge-triggered purchases while standing on a pad.
	# Hidden pads (maxed/capped/already hired) must not react to foot traffic.
	if pad_shelf.entered(player_pos, pad_shelf_pos(), PAD_RADIUS) and next_shelf_cost() >= 0:
		_try_build_shelf()
	if pad_expand.entered(player_pos, pad_expand_pos(), PAD_RADIUS) and next_expand_cost() >= 0:
		_try_expand_market()
	if pad_boxes.entered(player_pos, pad_boxes_pos(), PAD_RADIUS):
		_try_buy_boxes()
	if pad_stocker.entered(player_pos, pad_stocker_pos(), PAD_RADIUS) \
			and not bool((workers["stocker"] as Dictionary)["hired"]):
		_try_hire_stocker()
	if pad_cashier.entered(player_pos, pad_cashier_pos(), PAD_RADIUS) and not cashier_hired:
		_try_hire_cashier()

	_sync_labels()
	if not finished:
		if earned >= int(level["goal_coins"]):
			_win()
		elif _is_stuck():
			_show_stuck()


func _try_build_shelf() -> void:
	var cost := next_shelf_cost()
	if cost < 0:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("EXPAND FIRST", pad_shelf_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_shelf_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	shelves += 1
	shelf_stock.append(0)
	shelves_built += 1
	world_view.set_market(market_level, _shelf_info(), max_shelves_cap(), market_upgrade_count())
	var new_center: Vector2 = world_view.shelf_center(shelves - 1)
	Juice.dust(fx_layer, new_center, Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("+1 SHELF", new_center + Vector2(0.0, -78.0), Color("#9ff0b0"))


func _try_expand_market() -> void:
	var cost := next_expand_cost()
	if cost < 0:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("MARKET MAX", pad_expand_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_expand_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	market_level += 1
	world_view.set_market(market_level, _shelf_info(), max_shelves_cap(), market_upgrade_count())
	Juice.dust(fx_layer, Vector2(360.0, 600.0), Color("#ffd76a"))
	AudioManager.play("unlock", 0.9, -4.0)
	_float_text("MARKET LV %d" % market_level, pad_expand_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _try_buy_boxes() -> void:
	var cost := int(level["box_batch_cost"])
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_boxes_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	warehouse_boxes += int(level["box_batch_size"])
	boxes_bought += 1
	AudioManager.play("box_full", 1.05, -6.0)
	_float_text("+%d BOXES" % int(level["box_batch_size"]), pad_boxes_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _try_hire_stocker() -> void:
	var w: Dictionary = workers["stocker"]
	if bool(w["hired"]):
		return
	var cost := stocker_cost()
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, pad_stocker_pos() + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	w["hired"] = true
	w["has_target"] = false
	w["state"] = "idle"
	w["carry"] = 0
	w["shelf"] = -1
	w["pos"] = pad_stocker_pos() + Vector2(0.0, 36.0)
	var wv = WorkerView.new()
	wv.setup(96.0, 1)
	wv.position = w["pos"]
	npc_layer.add_child(wv)
	w["view"] = wv
	wv.appear()
	Juice.dust(fx_layer, w["pos"], Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("STOCKER HIRED", pad_stocker_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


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
	Juice.dust(fx_layer, CHECKOUT_CENTER + Vector2(0.0, -40.0), Color("#fff1b8"))
	AudioManager.play("unlock", 1.0, -4.0)
	_float_text("CASHIER HIRED", pad_cashier_pos() + Vector2(0.0, -84.0), Color("#9ff0b0"))


# --- world tick (shoppers + checkout queue) --------------------------------

func _world_tick() -> void:
	if finished:
		return
	# Stocker automatically buys a warehouse box batch when running low.
	if bool((workers["stocker"] as Dictionary)["hired"]) \
			and warehouse_boxes <= int(level["boxes_restock_at"]) \
			and money >= int(level["box_batch_cost"]):
		_auto_buy_boxes()
	# Shoppers arrive on the aggregate shelf cadence while stocked shelves have items.
	if queue_flow.tick_spawn(shopper_interval_ticks()):
		if _can_spawn_shopper():
			_spawn_shopper()
	# The player at checkout or the cashier batch-serves the arrived queue.
	queue_flow.tick_serve()
	var player_at_checkout := player_pos.distance_to(CHECKOUT_CENTER) <= CHECKOUT_RADIUS
	var can_serve := cashier_hired or player_at_checkout
	if queue_flow.serve_ready() and can_serve and not queue.is_empty() \
			and bool((queue[0] as Dictionary)["arrived"]):
		if _serve_ready_queue() > 0:
			queue_flow.start_serve(PLAYER_SERVE_TICKS if player_at_checkout else CASHIER_SERVE_TICKS)
	_sync_labels()
	if not finished:
		if earned >= int(level["goal_coins"]):
			_win()
		elif _is_stuck():
			_show_stuck()


func _is_stuck() -> bool:
	if finished or earned >= int(level["goal_coins"]):
		return false
	if not queue.is_empty() or not shoppers.is_empty():
		return false
	if _total_shelf_stock() > 0 or carry_boxes > 0:
		return false
	if bool((workers.get("stocker", {}) as Dictionary).get("hired", false)) \
			and int((workers.get("stocker", {}) as Dictionary).get("carry", 0)) > 0:
		return false
	if shelves > 0:
		return warehouse_boxes == 0 and money < int(level["box_batch_cost"])
	var costs: Array = level["shelf_costs"]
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
		"message": "Out of boxes and coins - the shop is empty.",
		"hint": "Restart the round from the menu or press TRY AGAIN.",
	})
	ui_layer.add_child(overlay)


func _auto_buy_boxes() -> void:
	var cost := int(level["box_batch_cost"])
	if money < cost:
		return
	money -= cost
	warehouse_boxes += int(level["box_batch_size"])
	boxes_bought += 1
	AudioManager.play("place", 1.06, -12.0)


func _can_spawn_shopper() -> bool:
	# Keep a second pipeline of in-flight shoppers beyond the visible queue slots
	# so aisle travel does not throttle shelf throughput.
	if queue.size() + shoppers.size() >= queue_cap() * 2 + 4:
		return false
	return _total_shelf_stock() > shoppers.size()


func _pick_shelf_for_shopper(from: Vector2) -> int:
	var best := -1
	var best_dist := INF
	for i in shelf_stock.size():
		if int(shelf_stock[i]) <= 0:
			continue
		var d := from.distance_to(world_view.shelf_center(i))
		if d < best_dist:
			best_dist = d
			best = i
	return best


func _spawn_shopper() -> void:
	var view = CustomerView.new()
	view.setup(customer_counter * 7 + 3)
	var pos := CUSTOMER_SPAWN_POINT
	view.position = pos
	view.scale = Vector2(0.95, 0.95)
	view.modulate.a = 0.0
	npc_layer.add_child(view)
	var tw = view.create_tween()
	tw.tween_property(view, "modulate:a", 1.0, 0.2)
	var target_shelf := _pick_shelf_for_shopper(pos)
	if target_shelf < 0:
		view.queue_free()
		return
	shoppers.append({
		"view": view, "pos": pos, "target_shelf": target_shelf,
		"bob": float(customer_counter) * 1.7,
	})
	customer_counter += 1


func _update_customers(delta: float) -> void:
	if finished:
		return
	_update_shoppers(delta)
	_update_queue(delta)
	_update_leavers(delta)
	if not finished:
		_sync_labels()


func _update_shoppers(delta: float) -> void:
	var step := CUSTOMER_SPEED * delta
	for i in range(shoppers.size() - 1, -1, -1):
		var s: Dictionary = shoppers[i]
		var shelf_idx := int(s["target_shelf"])
		if shelf_idx < 0 or shelf_idx >= shelf_stock.size() or int(shelf_stock[shelf_idx]) <= 0:
			var retarget := _pick_shelf_for_shopper(s["pos"])
			if retarget < 0:
				var lost_view = s["view"]
				var lost_pos: Vector2 = s["pos"]
				shoppers.remove_at(i)
				_send_leaver(lost_view, lost_pos)
				continue
			s["target_shelf"] = retarget
			shelf_idx = retarget
		var target: Vector2 = world_view.shelf_front_point(shelf_idx)
		var pos: Vector2 = s["pos"]
		var view = s["view"]
		if pos.distance_to(target) > 0.5:
			var prev_pos := pos
			pos = pos.move_toward(target, step)
			s["pos"] = pos
			if view != null and is_instance_valid(view):
				var step_vec := pos - prev_pos
				if step_vec.y < -0.05:
					view.set_facing("back")
				elif step_vec.y > 0.05:
					view.set_facing("front")
				var phase := float(s["bob"]) + Time.get_ticks_msec() * 0.013
				view.position = pos + Vector2(-sin(phase) * 1.5, -absf(sin(phase)) * 4.5)
				view.rotation = sin(phase) * 0.075
				view.scale = Vector2(0.95 + sin(phase) * 0.035, 0.95 - sin(phase) * 0.03)
		if pos.distance_to(target) <= 4.0:
			_shopper_take_item(i)


func _shopper_take_item(index: int) -> void:
	if index < 0 or index >= shoppers.size():
		return
	var s: Dictionary = shoppers[index]
	# Reset the walk pose on arrival even when the checkout queue is full and
	# the shopper has to wait at the shelf.
	var arrival_view = s["view"]
	if arrival_view != null and is_instance_valid(arrival_view):
		arrival_view.position = s["pos"]
		arrival_view.rotation = 0.0
		arrival_view.scale = Vector2(0.95, 0.95)
	if queue.size() >= queue_cap():
		return
	var pos: Vector2 = s["pos"]
	var shelf_idx := int(s["target_shelf"])
	if shelf_idx < 0 or shelf_idx >= shelf_stock.size() or int(shelf_stock[shelf_idx]) <= 0:
		var retarget := _pick_shelf_for_shopper(pos)
		if retarget < 0:
			var lost_view = s["view"]
			shoppers.remove_at(index)
			_send_leaver(lost_view, pos)
			return
		shelf_idx = retarget
		s["target_shelf"] = shelf_idx
	shelf_stock[shelf_idx] = int(shelf_stock[shelf_idx]) - 1
	items_shopped += 1
	var view = s["view"]
	shoppers.remove_at(index)
	if view != null and is_instance_valid(view):
		view.position = pos
		view.rotation = 0.0
		view.scale = Vector2(0.95, 0.95)
		view.set_has_item(true)
	_sync_shelves_view()
	queue.append({
		"view": view, "pos": pos, "arrived": false,
		"bob": float(customer_counter) * 0.9,
	})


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
				if step_vec.y < -0.05:
					view.set_facing("back")
				elif step_vec.y > 0.05:
					view.set_facing("front")
				var phase := float(c["bob"]) + Time.get_ticks_msec() * 0.013
				view.position = pos + Vector2(-sin(phase) * 1.5, -absf(sin(phase)) * 4.5)
				view.rotation = sin(phase) * 0.075
				view.scale = Vector2(0.95 + sin(phase) * 0.035, 0.95 - sin(phase) * 0.03)
			if pos.distance_to(target) <= 1.0:
				c["pos"] = target
				c["arrived"] = true
				if view != null and is_instance_valid(view):
					view.position = target
					view.rotation = 0.0
					view.scale = Vector2(0.95, 0.95)
					view.set_waiting(true)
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


func _send_leaver(view: Variant, pos: Vector2) -> void:
	if view == null or not is_instance_valid(view):
		return
	var lane := customer_served_count
	customer_served_count += 1
	leavers.append({
		"view": view, "pos": pos, "lane": lane,
		"exit": Vector2(1100.0, 1450.0 + float(lane % 4) * 22.0),
	})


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


## Batch checkout all arrived shoppers in the queue, mirroring the pure rules
## checkout action (each shopper pays item_value).
func _serve_ready_queue() -> int:
	var served := 0
	var i := queue.size() - 1
	while i >= 0:
		var c: Dictionary = queue[i]
		if bool(c["arrived"]):
			queue.remove_at(i)
			var view = c["view"]
			if view != null and is_instance_valid(view):
				view.set_waiting(false)
				var tw = view.create_tween()
				tw.tween_property(view, "scale", Vector2(1.08, 1.08), 0.10).set_ease(Tween.EASE_OUT)
				tw.tween_property(view, "scale", Vector2(0.95, 0.95), 0.14).set_ease(Tween.EASE_IN)
			_send_leaver(view, c["pos"])
			served += 1
		i -= 1
	if served <= 0:
		return 0
	var total := served * int(level["item_value"])
	money += total
	earned += total
	items_sold += served
	AudioManager.play("box_full", 1.08, -8.0)
	_float_text("+%d" % total, CHECKOUT_CENTER + Vector2(0.0, -84.0), Color("#ffe15a"))
	_punch_label(coins_label)
	return served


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


func _has_shelf_space() -> bool:
	var cap := shelf_capacity()
	for i in shelves:
		if int(shelf_stock[i]) < cap:
			return true
	return false


func _shelf_with_space_nearest(from: Vector2) -> int:
	var best := -1
	var best_dist := INF
	var cap := shelf_capacity()
	for i in shelves:
		if int(shelf_stock[i]) >= cap:
			continue
		var d := from.distance_to(world_view.shelf_center(i))
		if d < best_dist:
			best_dist = d
			best = i
	return best


func _update_workers(delta: float) -> void:
	if finished:
		return
	_update_stocker(delta)


func _update_stocker(delta: float) -> void:
	var w: Dictionary = workers["stocker"]
	if not bool(w["hired"]):
		return
	if bool(w["has_target"]):
		_move_worker(w, delta, STOCKER_SPEED, _stocker_arrive.bind(w))
		return
	if int(w["carry"]) > 0:
		var si := _shelf_with_space_nearest(w["pos"])
		if si >= 0:
			w["state"] = "to_shelf"
			w["shelf"] = si
			w["target"] = world_view.shelf_front_point(si)
			w["has_target"] = true
	else:
		if warehouse_boxes > 0 and _has_shelf_space():
			w["state"] = "to_warehouse"
			w["target"] = WAREHOUSE_POINT
			w["has_target"] = true
		else:
			w["state"] = "idle"
	if bool(w["has_target"]):
		_move_worker(w, delta, STOCKER_SPEED, _stocker_arrive.bind(w))


func _stocker_arrive(w: Dictionary) -> void:
	var state := str(w["state"])
	if state == "to_warehouse":
		if warehouse_boxes > 0:
			var take := mini(STOCKER_CARRY_CAP, warehouse_boxes)
			warehouse_boxes -= take
			w["carry"] = int(w["carry"]) + take
			AudioManager.play("place", 1.1, -8.0)
		w["state"] = "idle"
	elif state == "to_shelf":
		var si := int(w["shelf"])
		if si >= 0 and si < shelf_stock.size() and int(w["carry"]) > 0 \
				and int(shelf_stock[si]) < shelf_capacity():
			var space := shelf_capacity() - int(shelf_stock[si])
			var drop := mini(int(w["carry"]), space)
			shelf_stock[si] = int(shelf_stock[si]) + drop
			w["carry"] = int(w["carry"]) - drop
			items_shelved += drop
			_sync_shelves_view()
			_float_text("+%d STOCK" % drop, world_view.shelf_center(si) + Vector2(0.0, -82.0), Color("#9ff0b0"))
			AudioManager.play("place", 1.12, -8.0)
		w["state"] = "idle"
		w["shelf"] = -1


# --- labels / feedback -----------------------------------------------------

func _sync_labels() -> void:
	coins_label.text = "%d" % money
	boxes_label.text = "%d/%d" % [carry_boxes, carry_cap()]
	market_label.text = "LV %d/%d" % [market_level, market_upgrade_count()]
	progress_label.text = "Earned %d / %d" % [earned, int(level["goal_coins"])]
	warehouse_label.text = "BOXES %d" % warehouse_boxes
	checkout_label.text = "QUEUE %d  SOLD %d" % [queue.size(), items_sold]
	_sync_pads()
	carry_label.visible = carry_boxes > 0
	if carry_boxes > 0:
		carry_label.text = "B%d" % carry_boxes
	_update_hint()


func _sync_pads() -> void:
	var pads: Array = []
	var scost := next_shelf_cost()
	_sync_pad(shelf_pad_label, pad_shelf_pos(), scost >= 0, "SHELF", maxi(0, scost), money >= scost and scost >= 0, pads)
	var ecost := next_expand_cost()
	_sync_pad(expand_pad_label, pad_expand_pos(), ecost >= 0, "EXPAND", maxi(0, ecost), money >= ecost and ecost >= 0, pads)
	var bcost := int(level["box_batch_cost"])
	_sync_pad(boxes_pad_label, pad_boxes_pos(), true, "BOXES", bcost, money >= bcost, pads)
	var stcost := stocker_cost()
	var st_hired := bool((workers["stocker"] as Dictionary)["hired"])
	_sync_pad(stocker_pad_label, pad_stocker_pos(), not st_hired, "STOCKER", stcost, money >= stcost, pads)
	var cacost := cashier_cost()
	_sync_pad(cashier_pad_label, pad_cashier_pos(), not cashier_hired, "CASHIER", cacost, money >= cacost, pads)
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
		hint_label.text = "Out of boxes and coins - open the menu to restart or press TRY AGAIN"
		return
	var text := "Drag to walk - pick up boxes at WAREHOUSE and stock the shelves"
	if carry_boxes > 0:
		text = "Carry boxes to a shelf - walk next to it to fill its stock"
	elif _total_shelf_stock() == 0:
		if warehouse_boxes == 0 and money >= int(level["box_batch_cost"]):
			text = "Buy more boxes at the BOXES pad, then stock the shelves"
		else:
			text = "Drag to walk - pick up boxes at WAREHOUSE and stock the shelves"
	elif not queue.is_empty() or not shoppers.is_empty():
		if not queue.is_empty():
			text = "Serve the checkout queue - stand at CHECKOUT or hire a CASHIER"
		else:
			text = "Shoppers are on their way - keep the shelves stocked"
	elif items_sold > 0:
		text = "Keep shelves stocked, add shelves with EXPAND and hire helpers at the pads"
	if market_level >= market_upgrade_count() and market_upgrade_count() > 0:
		text = "Market fully expanded - reach the coin goal as fast as you can"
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

	var lines: Array = ["%d coins earned  -  %d items sold  -  Market LV %d" % [earned, items_sold, market_level]]
	if mode == "daily":
		var rec := SaveManager.record_daily_win(GAME_ID, date_string, {
			"time_ms": elapsed_ms,
			"goal_coins": int(level["goal_coins"]),
			"market_level": market_level,
			"shelves": shelves,
			"items_sold": items_sold,
			"items_shopped": items_shopped,
			"items_shelved": items_shelved,
			"boxes_bought": boxes_bought,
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
		"title": "SUPERMARKET COMPLETE!",
		"time_ms": elapsed_ms,
		"lines": lines,
	}
	var overlay: Control = WinOverlay.new()
	overlay.setup(info)
	ui_layer.add_child(overlay)
