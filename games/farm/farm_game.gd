extends Node2D
## Farm Tycoon controller (movement prototype): the virtual joystick walks the
## farmer around the farm. Harvest ripe wheat at the field, drop it at the feed
## bin to make chicken feed, pick eggs from the nests, sell them at the market
## stall, and buy chickens / upgrade the coop by walking into the signposts.
## The level economy (goal, prices, coop upgrade) still comes from FarmGenerator.

const Gen := preload("res://games/farm/farm_generator.gd")
const Daily := preload("res://core/daily_seed.gd")
const WorldView := preload("res://games/farm/farm_world_view.gd")
const JoystickView := preload("res://games/farm/farm_joystick_view.gd")
const ChickenView := preload("res://games/farm/farm_chicken_view.gd")
const EggView := preload("res://games/farm/farm_egg_view.gd")
const WorkerView := preload("res://games/farm/farm_worker_view.gd")
const Juice := preload("res://scripts/fx/juice.gd")
const WinOverlay := preload("res://scripts/ui/win_overlay.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")
const Registry := preload("res://core/game_registry.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")
const Backdrop := preload("res://scripts/ui/arcade_backdrop.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")

const GAME_ID := "farm"
const PLAYER_SPEED := 430.0
const CARRY_CAP := 4
const HARVEST_RADIUS := 48.0
const PICK_RADIUS := 56.0
const TROUGH_RADIUS := 96.0
const STALL_RADIUS := 108.0
const SIGN_RADIUS := 62.0
const JOYSTICK_RADIUS := 110.0
const JOYSTICK_DEADZONE := 0.18
const PLAY_MIN := Vector2(112.0, 440.0)
const PLAY_MAX := Vector2(968.0, 1530.0)
const PLOT_COUNT := 9
const WHEAT_REGROW_TICKS := 20
const START_POS := Vector2(540.0, 700.0)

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
var feed := 0
var carry_wheat := 0
var carry_eggs := 0
var chickens := 1
var chickens_bought := 0
var lay_timers: Array = []
var eggs: Array = []
var coop_level := 0
var plot_timers: Array = []
var wheat_harvested := 0
var eggs_sold := 0
var feed_deposits := 0
var in_chicken_zone := false
var in_coop_zone := false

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
var world_view: Node2D
var egg_layer: Node2D
var chicken_layer: Node2D
var player_root: Node2D
var player_view: Node2D
var joystick_view: Node2D
var fx_layer: Node2D
var ui_layer: CanvasLayer
var time_label: Label
var progress_label: Label
var hint_label: Label
var coins_label: Label
var feed_label: Label
var coop_label: Label
var carry_label: Label
var field_label: Label
var trough_label: Label
var chicken_sign_label: Label
var coop_sign_label: Label
var stall_label: Label
var chicken_views: Array = []
var egg_views: Dictionary = {}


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
	feed = int(level["starting_feed"])
	carry_wheat = 0
	carry_eggs = 0
	chickens = int(level["starting_chickens"])
	chickens_bought = 0
	lay_timers = []
	for _i in chickens:
		lay_timers.append(int(level["lay_ticks"]))
	eggs = []
	coop_level = 0
	plot_timers = []
	for _i in PLOT_COUNT:
		plot_timers.append(0)
	wheat_harvested = 0
	eggs_sold = 0
	feed_deposits = 0
	in_chicken_zone = false
	in_coop_zone = false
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

func nest_count() -> int:
	return int(level["coop_capacity"]) + coop_level * int(level["coop_upgrade_slots"])


func max_chickens_cap() -> int:
	return int(level["max_chickens"]) + coop_level * int(level["coop_upgrade_chickens"])


func coop_upgrade_count() -> int:
	return (level["coop_upgrade_costs"] as Array).size()


func next_chicken_cost() -> int:
	if chickens >= max_chickens_cap():
		return -1
	var costs: Array = level["chicken_costs"]
	if chickens < 0 or chickens >= costs.size():
		return -1
	return int(costs[chickens])


func next_coop_cost() -> int:
	var costs: Array = level["coop_upgrade_costs"]
	if coop_level >= costs.size():
		return -1
	return int(costs[coop_level])


func carry_total() -> int:
	return carry_wheat + carry_eggs


# --- scene / views ---------------------------------------------------------

func _build_scene() -> void:
	var backdrop = Backdrop.new()
	backdrop.frame_rect = Rect2(28.0, 248.0, 1024.0, 1580.0)
	backdrop.frame_radius = 58.0
	backdrop.progress_pill_rect = Rect2(240.0, 190.0, 600.0, 46.0)
	backdrop.z_index = -100
	add_child(backdrop)

	world_view = WorldView.new()
	world_view.configure(coop_level, nest_count(), plot_timers, feed, WHEAT_REGROW_TICKS)
	add_child(world_view)

	egg_layer = Node2D.new()
	egg_layer.z_index = 4
	add_child(egg_layer)

	chicken_layer = Node2D.new()
	chicken_layer.z_index = 6
	add_child(chicken_layer)

	player_root = Node2D.new()
	player_root.z_index = 8
	player_root.position = player_pos
	add_child(player_root)
	player_view = WorkerView.new()
	player_view.setup("farmer", 104.0)
	player_root.add_child(player_view)

	fx_layer = Node2D.new()
	fx_layer.z_index = 30
	add_child(fx_layer)

	joystick_view = JoystickView.new()
	joystick_view.z_index = 40
	add_child(joystick_view)
	joystick_view.set_state(false, Vector2.ZERO, Vector2.ZERO)

	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	ui_layer.add_child(Style.make_title("FARM TYCOON"))
	ui_layer.add_child(Style.make_mode("DAILY" if mode == "daily" else "PRACTICE"))
	time_label = Style.make_time("00:00")
	ui_layer.add_child(time_label)
	progress_label = Style.make_progress("")
	ui_layer.add_child(progress_label)
	hint_label = Style.make_hint("Drag to walk - harvest ripe wheat and drop it at the FEED BIN")
	ui_layer.add_child(hint_label)

	coins_label = _stat_label(Vector2(64.0 + 86.0, 288.0), 226.0)
	ui_layer.add_child(coins_label)
	feed_label = _stat_label(Vector2(380.0 + 86.0, 288.0), 202.0)
	ui_layer.add_child(feed_label)
	coop_label = _stat_label(Vector2(692.0 + 86.0, 288.0), 230.0)
	ui_layer.add_child(coop_label)

	field_label = _station_label("WHEAT FIELD", Rect2(154.0, 964.0, 280.0, 32.0), Color("#ffe6a8"))
	trough_label = _station_label("FEED BIN", Rect2(WorldView.TROUGH_CENTER.x - 150.0, 592.0, 300.0, 32.0), Color("#ffe6a8"))
	chicken_sign_label = _station_label("BUY CHICKEN", Rect2(760.0, 392.0, 260.0, 36.0), Color("#ffe15a"))
	coop_sign_label = _station_label("UPGRADE COOP", Rect2(760.0, 522.0, 260.0, 36.0), Color("#ffe15a"))
	stall_label = _station_label("SELL EGGS", Rect2(WorldView.STALL_CENTER.x - 140.0, 1106.0, 280.0, 32.0), Color("#ffe6a8"))

	carry_label = _station_label("", Rect2(player_pos.x - 90.0, player_pos.y - 118.0, 180.0, 32.0), Color("#ffe15a"))
	carry_label.add_theme_font_size_override("font_size", 28)
	carry_label.visible = false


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
	var l := Ui.label(text, 25, color)
	l.position = rect.position
	l.size = rect.size
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Style.HUD_OUTLINE)
	ui_layer.add_child(l)
	return l


func _build_views() -> void:
	chicken_views.clear()
	egg_views.clear()
	_ensure_chicken_views()
	for cv in chicken_views:
		if cv != null and is_instance_valid(cv):
			cv.appear()


func _ensure_chicken_views() -> void:
	while chicken_views.size() < chickens:
		var cv = ChickenView.new()
		cv.setup(80.0)
		chicken_layer.add_child(cv)
		chicken_views.append(cv)
	_relayout_chickens()


func _relayout_chickens() -> void:
	var total := maxi(1, chickens)
	for i in chicken_views.size():
		var cv = chicken_views[i]
		if cv != null and is_instance_valid(cv):
			cv.place(world_view.chicken_anchor(i, total))


func _spawn_egg_view(slot: int) -> void:
	var ev = EggView.new()
	ev.setup(42.0)
	ev.position = world_view.nest_center(slot)
	egg_layer.add_child(ev)
	ev.scale = Vector2(0.2, 0.2)
	var tw = ev.create_tween()
	tw.tween_property(ev, "scale", Vector2(1.16, 1.16), 0.10).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(ev, "scale", Vector2.ONE, 0.08)
	egg_views[slot] = ev


func _relayout_eggs() -> void:
	for slot_v in egg_views.keys():
		var ev = egg_views[slot_v]
		if ev != null and is_instance_valid(ev):
			ev.position = world_view.nest_center(int(slot_v))


func _collect_egg_view(ev: Node2D) -> void:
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
	_move_player(delta)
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
	player_pos += move_dir * PLAYER_SPEED * delta
	player_pos.x = clampf(player_pos.x, PLAY_MIN.x, PLAY_MAX.x)
	player_pos.y = clampf(player_pos.y, PLAY_MIN.y, PLAY_MAX.y)
	player_root.position = player_pos


func _animate_player(delta: float) -> void:
	if moving:
		walk_phase += delta * 13.0
		player_view.position = Vector2(0.0, -absf(sin(walk_phase)) * 5.0)
		player_view.rotation = sin(walk_phase) * 0.055
	else:
		var k := minf(1.0, delta * 12.0)
		player_view.position = player_view.position.lerp(Vector2.ZERO, k)
		player_view.rotation = lerpf(player_view.rotation, 0.0, k)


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
	# 1. Harvest ripe wheat plots under the farmer.
	for i in PLOT_COUNT:
		if int(plot_timers[i]) == 0 and carry_total() < CARRY_CAP \
				and player_pos.distance_to(world_view.plot_center(i)) <= HARVEST_RADIUS:
			plot_timers[i] = WHEAT_REGROW_TICKS
			carry_wheat += 1
			wheat_harvested += 1
			world_view.set_plots(plot_timers)
			AudioManager.play("pop", 1.25, -8.0)
			Juice.dust(fx_layer, world_view.plot_center(i) + Vector2(0.0, -10.0), Color("#ffe08a"))
	# 2. Pick eggs from nests under the farmer.
	var picked: Array = []
	for slot_v in eggs:
		if carry_total() >= CARRY_CAP:
			break
		var slot := int(slot_v)
		if player_pos.distance_to(world_view.nest_center(slot)) <= PICK_RADIUS:
			picked.append(slot)
	for slot_v in picked:
		var slot := int(slot_v)
		eggs.erase(slot)
		carry_eggs += 1
		var ev = egg_views.get(slot)
		egg_views.erase(slot)
		if ev != null and is_instance_valid(ev):
			_collect_egg_view(ev)
		AudioManager.play("pop", 1.25, -6.0)
	# 3. Drop carried wheat at the feed bin.
	if carry_wheat > 0 and player_pos.distance_to(WorldView.TROUGH_CENTER) <= TROUGH_RADIUS:
		var dropped := carry_wheat
		carry_wheat = 0
		feed += dropped
		feed_deposits += dropped
		world_view.set_feed(feed)
		AudioManager.play("place", 1.05, -4.0)
		_float_text("+%d FEED" % dropped, WorldView.TROUGH_CENTER + Vector2(0.0, -72.0), Color("#ffe15a"))
	# 4. Sell carried eggs at the market stall.
	if carry_eggs > 0 and player_pos.distance_to(WorldView.STALL_CENTER) <= STALL_RADIUS:
		var sold := carry_eggs
		var coins := sold * int(level["egg_value"])
		carry_eggs = 0
		money += coins
		earned += coins
		eggs_sold += sold
		AudioManager.play("box_full", 1.1, -4.0)
		Juice.dust(fx_layer, WorldView.STALL_CENTER + Vector2(0.0, -20.0), Color("#ffe08a"))
		_float_text("+%d" % coins, WorldView.STALL_CENTER + Vector2(0.0, -112.0), Color("#ffe15a"))
		_punch_label(coins_label)
	# 5. Signposts: edge-triggered purchases.
	var in_chicken := player_pos.distance_to(WorldView.CHICKEN_SIGN_CENTER) <= SIGN_RADIUS
	if in_chicken and not in_chicken_zone:
		_try_buy_chicken()
	in_chicken_zone = in_chicken
	var in_coop := player_pos.distance_to(WorldView.COOP_SIGN_CENTER) <= SIGN_RADIUS
	if in_coop and not in_coop_zone:
		_try_upgrade_coop()
	in_coop_zone = in_coop

	_sync_labels()
	if not finished and earned >= int(level["goal_coins"]):
		_win()


func _try_buy_chicken() -> void:
	var cost := next_chicken_cost()
	if cost < 0:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("COOP FULL", WorldView.CHICKEN_SIGN_CENTER + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, WorldView.CHICKEN_SIGN_CENTER + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	chickens += 1
	chickens_bought += 1
	lay_timers.append(int(level["lay_ticks"]))
	_ensure_chicken_views()
	var cv = chicken_views[chicken_views.size() - 1]
	if cv != null and is_instance_valid(cv):
		cv.appear()
	Juice.dust(fx_layer, WorldView.CHICKEN_SIGN_CENTER, Color("#fff1b8"))
	AudioManager.play("unlock", 1.05, -4.0)
	_float_text("+1 CHICKEN", WorldView.CHICKEN_SIGN_CENTER + Vector2(0.0, -84.0), Color("#9ff0b0"))


func _try_upgrade_coop() -> void:
	var cost := next_coop_cost()
	if cost < 0:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("COOP MAX", WorldView.COOP_SIGN_CENTER + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	if money < cost:
		AudioManager.play("invalid", 1.0, -6.0)
		_float_text("NEED %d" % cost, WorldView.COOP_SIGN_CENTER + Vector2(0.0, -84.0), Color("#ffb3bd"))
		return
	money -= cost
	coop_level += 1
	world_view.set_coop(coop_level, nest_count(), WHEAT_REGROW_TICKS)
	_relayout_eggs()
	Juice.dust(fx_layer, Vector2(240.0, 560.0), Color("#ffd76a"))
	AudioManager.play("unlock", 0.9, -4.0)
	_float_text("COOP LV %d" % coop_level, WorldView.COOP_SIGN_CENTER + Vector2(0.0, -84.0), Color("#9ff0b0"))


# --- world tick (chickens + wheat regrowth) --------------------------------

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

	var nests := nest_count()
	var lay_ticks := int(level["lay_ticks"])
	var feed_changed := false
	for i in chickens:
		if int(lay_timers[i]) > 0:
			lay_timers[i] = int(lay_timers[i]) - 1
		if int(lay_timers[i]) == 0 and feed > 0 and eggs.size() < nests:
			var slot := _lowest_free_nest(nests)
			if slot >= 0:
				feed -= 1
				feed_changed = true
				eggs.append(slot)
				eggs.sort()
				lay_timers[i] = lay_ticks
				_spawn_egg_view(slot)
				if i < chicken_views.size():
					var cv = chicken_views[i]
					if cv != null and is_instance_valid(cv):
						cv.hop()
				AudioManager.play("pop", 1.18, -10.0)
	if feed_changed:
		world_view.set_feed(feed)
	_sync_labels()


func _lowest_free_nest(nests: int) -> int:
	for slot in nests:
		if not eggs.has(slot):
			return slot
	return -1


# --- labels / feedback -----------------------------------------------------

func _sync_labels() -> void:
	coins_label.text = "%d" % money
	feed_label.text = "%d" % feed
	coop_label.text = "LV %d/%d" % [coop_level, coop_upgrade_count()]
	progress_label.text = "Earned %d / %d" % [earned, int(level["goal_coins"])]
	var ccost := next_chicken_cost()
	if ccost < 0:
		chicken_sign_label.text = "COOP FULL"
	else:
		chicken_sign_label.text = "BUY CHICKEN %d" % ccost
	var ucost := next_coop_cost()
	if ucost < 0:
		coop_sign_label.text = "COOP MAX"
	else:
		coop_sign_label.text = "UPGRADE COOP %d" % ucost
	stall_label.text = "SELL EGGS x%d" % carry_eggs if carry_eggs > 0 else "SELL EGGS"
	carry_label.visible = carry_total() > 0
	if carry_total() > 0:
		var parts: Array = []
		if carry_wheat > 0:
			parts.append("W%d" % carry_wheat)
		if carry_eggs > 0:
			parts.append("E%d" % carry_eggs)
		carry_label.text = " ".join(parts)
	var hungry := feed <= 0 and chickens > 0
	for cv in chicken_views:
		if cv != null and is_instance_valid(cv):
			cv.set_hungry(hungry)
	_update_hint()


func _update_hint() -> void:
	var text := "Drag to walk - harvest ripe wheat and drop it at the FEED BIN"
	if carry_wheat > 0 and feed_deposits == 0:
		text = "Walk to the FEED BIN to turn wheat into chicken feed"
	if feed_deposits > 0:
		text = "Chickens eat feed and lay eggs in the nests - walk over an egg to pick it up"
	if carry_eggs > 0 and eggs_sold == 0:
		text = "Walk to the market stall to sell your eggs"
	if eggs_sold > 0:
		text = "Walk into the signposts to buy chickens and upgrade the coop"
	if coop_level >= coop_upgrade_count() and coop_upgrade_count() > 0:
		text = "Farm fully upgraded - reach the coin goal as fast as you can"
	hint_label.text = text


func _float_text(text: String, pos: Vector2, color: Color) -> void:
	var l := Ui.label(text, 40, color)
	l.position = pos - Vector2(170.0, 22.0)
	l.size = Vector2(340.0, 46.0)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Style.HUD_OUTLINE)
	ui_layer.add_child(l)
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
	Juice.confetti(fx_layer)

	var lines: Array = ["%d coins earned  -  %d chickens  -  Coop LV %d" % [earned, chickens, coop_level]]
	if mode == "daily":
		var rec := SaveManager.record_daily_win(GAME_ID, date_string, {
			"time_ms": elapsed_ms,
			"goal_coins": int(level["goal_coins"]),
			"coop_level": coop_level,
			"chickens": chickens,
			"wheat": wheat_harvested,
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
		"title": "FARM COMPLETE!",
		"time_ms": elapsed_ms,
		"lines": lines,
	}
	var overlay: Control = WinOverlay.new()
	overlay.setup(info)
	ui_layer.add_child(overlay)
