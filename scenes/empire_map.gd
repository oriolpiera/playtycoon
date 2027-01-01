extends Node2D
## Idle empire map: walk around town, build businesses with shared coins,
## collect stored income and enter a business when it needs repair.

const Registry := preload("res://core/game_registry.gd")
const Empire := preload("res://core/empire_state.gd")
const JoystickView := preload("res://scripts/world/joystick_view.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")

const SCREEN := Vector2(1080.0, 1920.0)
const PLAY_MIN := Vector2(120.0, 340.0)
const PLAY_MAX := Vector2(960.0, 1700.0)
const PLAYER_SPEED := 540.0
const JOYSTICK_RADIUS := 110.0
const JOYSTICK_DEADZONE := 0.18
const PROXIMITY_RADIUS := 175.0
const START_POS := Vector2(540.0, 1680.0)
const BUILDING_SIZE := Vector2(240.0, 147.0)
const PLATFORM_SIZE := Vector2(296.0, 224.0)
const BADGE_OFFSET := 118.0
const MAP_LAYOUT := {
	"farm": Vector2(200.0, 520.0),
	"pizzeria": Vector2(540.0, 520.0),
	"cafeteria": Vector2(880.0, 520.0),
	"hotel": Vector2(200.0, 840.0),
	"carwash": Vector2(540.0, 840.0),
	"bakery": Vector2(880.0, 840.0),
	"supermarket": Vector2(200.0, 1160.0),
	"carpentry": Vector2(540.0, 1160.0),
	"laundry": Vector2(880.0, 1160.0),
	"gasstation": Vector2(540.0, 1480.0),
}

var empire: Empire
var player_pos := START_POS
var move_dir := Vector2.ZERO
var joystick_active := false
var joystick_base := Vector2.ZERO
var joystick_knob := Vector2.ZERO
var active_touch := -1
var active_mouse := false
var badge_phase := 0.0
var _sim_accum := 0.0
var _save_accum := 0.0
var _near_id := ""
var _action_sig := ""
var _textures: Dictionary = {}

# UI nodes (also test hooks).
var ui_layer: CanvasLayer
var joystick_view: Node2D
var coins_label: Label
var info_label: Label
var toast_label: Label
var action_bar: HBoxContainer
var primary_btn: Button
var secondary_btn: Button
var home_btn: Button


func _ready() -> void:
	empire = Empire.new(SaveManager)
	var now := Time.get_unix_time_from_system()
	var previous_ts := float(empire.data.get("last_sim_at", now))
	empire.simulate(now)
	_build_ui()
	_load_textures()
	_refresh_hud()
	_refresh_actions(true)
	var away := now - previous_ts
	if away >= 10.0:
		_show_toast("Welcome back - your businesses kept working")
	empire.save()
	queue_redraw()


func _exit_tree() -> void:
	if empire != null:
		empire.simulate()
		empire.save()


func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.layer = 10
	add_child(ui_layer)

	var title := Ui.label("TYCOON EMPIRE", 44, Color("#ffffff"))
	title.position = Vector2(0.0, 26.0)
	title.size = Vector2(SCREEN.x, 66.0)
	title.add_theme_constant_override("outline_size", 10)
	title.add_theme_color_override("font_outline_color", Color("#16408c"))
	ui_layer.add_child(title)

	coins_label = Ui.label("0", 60, Ui.ACCENT)
	coins_label.position = Vector2(0.0, 98.0)
	coins_label.size = Vector2(SCREEN.x, 72.0)
	coins_label.add_theme_constant_override("outline_size", 10)
	coins_label.add_theme_color_override("font_outline_color", Style.HUD_OUTLINE)
	ui_layer.add_child(coins_label)

	info_label = Ui.label("", 26, Style.TEXT_MUTED)
	info_label.position = Vector2(0.0, 174.0)
	info_label.size = Vector2(SCREEN.x, 36.0)
	info_label.add_theme_constant_override("outline_size", 6)
	info_label.add_theme_color_override("font_outline_color", Style.HUD_OUTLINE)
	ui_layer.add_child(info_label)

	toast_label = Ui.label("", 30, Color("#ffe15a"))
	toast_label.position = Vector2(0.0, 220.0)
	toast_label.size = Vector2(SCREEN.x, 42.0)
	toast_label.add_theme_constant_override("outline_size", 8)
	toast_label.add_theme_color_override("font_outline_color", Style.HUD_OUTLINE)
	toast_label.modulate.a = 0.0
	ui_layer.add_child(toast_label)

	home_btn = _small_button("HOME", 150.0)
	home_btn.position = Vector2(28.0, 34.0)
	home_btn.pressed.connect(_on_home)
	ui_layer.add_child(home_btn)

	action_bar = HBoxContainer.new()
	action_bar.position = Vector2(0.0, 1726.0)
	action_bar.size = Vector2(SCREEN.x, 96.0)
	action_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	action_bar.add_theme_constant_override("separation", 24)
	action_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(action_bar)

	primary_btn = _action_button("")
	primary_btn.pressed.connect(_on_primary_pressed)
	action_bar.add_child(primary_btn)

	secondary_btn = _action_button("")
	secondary_btn.pressed.connect(_on_secondary_pressed)
	action_bar.add_child(secondary_btn)

	joystick_view = JoystickView.new()
	joystick_view.z_index = 40
	add_child(joystick_view)
	joystick_view.set_state(false, Vector2.ZERO, Vector2.ZERO)


func _small_button(text: String, width: float) -> Button:
	var b := Ui.button(text, Ui.SECONDARY, Color("#ffffff"), 26)
	b.custom_minimum_size = Vector2(width, 68.0)
	b.size = Vector2(width, 68.0)
	return b


func _action_button(text: String) -> Button:
	var b := Ui.button(text, Ui.ACCENT, Color("#14204d"), 30)
	b.custom_minimum_size = Vector2(310.0, 94.0)
	b.size = Vector2(310.0, 94.0)
	return b


func _load_textures() -> void:
	for def in empire.businesses():
		var id := str(def["id"])
		var path := Registry.image_path(id)
		if path != "":
			var tex := load(path) as Texture2D
			if tex != null:
				_textures[id] = tex


func _refresh_hud() -> void:
	coins_label.text = "COINS  %d" % empire.coins()
	info_label.text = "%d / %d BUSINESSES" % [empire.unlocked_count(), empire.businesses().size()]


func _refresh_actions(force: bool = false) -> void:
	_near_id = _find_nearest_building()
	var sig := _near_id
	if _near_id != "":
		sig += "|%s|%s|%d|%d" % [
			str(empire.is_unlocked(_near_id)),
			str(empire.has_incident(_near_id)),
			empire.stored(_near_id),
			empire.coins(),
		]
	if not force and sig == _action_sig:
		return
	_action_sig = sig
	if _near_id == "":
		primary_btn.visible = false
		secondary_btn.visible = false
		return
	var id := _near_id
	if not empire.is_unlocked(id):
		var cost := empire.unlock_cost(id)
		primary_btn.visible = true
		primary_btn.text = "BUILD %d" % cost
		primary_btn.disabled = empire.coins() < cost
		secondary_btn.visible = false
		return
	primary_btn.visible = true
	primary_btn.disabled = false
	primary_btn.text = "REPAIR" if empire.has_incident(id) else "ENTER"
	var amount := empire.stored(id)
	secondary_btn.visible = amount > 0
	secondary_btn.disabled = amount <= 0
	secondary_btn.text = "COLLECT %d" % amount


func _find_nearest_building() -> String:
	var best := ""
	var best_dist := PROXIMITY_RADIUS
	for def in empire.businesses():
		var id := str(def["id"])
		if not MAP_LAYOUT.has(id):
			continue
		var center: Vector2 = MAP_LAYOUT[id]
		var d := player_pos.distance_to(center)
		if d <= best_dist:
			best_dist = d
			best = id
	return best


func building_center(id: String) -> Vector2:
	return MAP_LAYOUT.get(id, Vector2.ZERO)


func nearest_building_id() -> String:
	return _find_nearest_building()


## Badge shown above a building: "attention" (repair), "coin" (full) or "".
func badge_kind(id: String) -> String:
	if empire.has_incident(id):
		return "attention"
	if empire.is_full(id):
		return "coin"
	return ""


func _badge_kind_for(id: String) -> String:
	return badge_kind(id)


func _show_toast(text: String) -> void:
	toast_label.text = text
	toast_label.modulate.a = 1.0
	var tw := toast_label.create_tween()
	tw.tween_interval(1.6)
	tw.tween_property(toast_label, "modulate:a", 0.0, 0.5)


func _on_home() -> void:
	empire.simulate()
	empire.save()
	get_tree().change_scene_to_file("res://scenes/home.tscn")


func _on_primary_pressed() -> void:
	if _near_id == "":
		return
	if not empire.is_unlocked(_near_id):
		_try_build(_near_id)
		return
	_enter_business(_near_id)


func _on_secondary_pressed() -> void:
	if _near_id == "" or not empire.is_unlocked(_near_id):
		return
	_collect_business(_near_id)


func _try_build(id: String) -> bool:
	if empire.unlock(id):
		AudioManager.play("unlock", 1.05, -4.0)
		_show_toast("%s BUILT" % Registry.title(id))
		_refresh_hud()
		_refresh_actions(true)
		return true
	AudioManager.play("invalid", 1.0, -6.0)
	_show_toast("NEED %d COINS" % empire.unlock_cost(id))
	return false


func _collect_business(id: String) -> int:
	var amount := empire.collect(id)
	if amount > 0:
		AudioManager.play("box_full", 1.08, -8.0)
		_show_toast("+%d COINS" % amount)
		_refresh_hud()
		_refresh_actions(true)
	return amount


func _enter_business(id: String) -> void:
	empire.simulate()
	empire.save()
	GameSession.game_id = id
	GameSession.date_string = ""
	if empire.has_incident(id):
		GameSession.mode = "empire"
		GameSession.difficulty = 1
		GameSession.seed_value = 1
	else:
		GameSession.mode = "practice"
		GameSession.difficulty = Registry.resolve_difficulty(id, "practice", SaveManager.get_difficulty_override())
		GameSession.seed_value = int(randi() & 0x7fffffff)
	AudioManager.play("pop", 1.0, -6.0)
	get_tree().change_scene_to_file(Registry.scene_path(id))


func _process(delta: float) -> void:
	badge_phase += delta * 5.5
	_move_player(delta)
	_sim_accum += delta
	if _sim_accum >= 1.0:
		_sim_accum = 0.0
		empire.simulate()
		_refresh_hud()
	_save_accum += delta
	if _save_accum >= 2.0:
		_save_accum = 0.0
		empire.save()
	_refresh_actions()
	queue_redraw()


# --- input -----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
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
	if joystick_active:
		return false
	if pos.y < 270.0:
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
	joystick_view.set_state(false, Vector2.ZERO, Vector2.ZERO)


func _move_player(delta: float) -> void:
	if not joystick_active or joystick_knob.length() < JOYSTICK_RADIUS * JOYSTICK_DEADZONE:
		move_dir = Vector2.ZERO
		return
	move_dir = joystick_knob / JOYSTICK_RADIUS
	player_pos += move_dir * PLAYER_SPEED * delta
	player_pos.x = clampf(player_pos.x, PLAY_MIN.x, PLAY_MAX.x)
	player_pos.y = clampf(player_pos.y, PLAY_MIN.y, PLAY_MAX.y)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if empire != null:
			_on_home()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if empire != null:
			empire.simulate()
			empire.save()


# --- drawing ---------------------------------------------------------------

func _draw() -> void:
	Style.textured_field(self, SCREEN)
	_draw_hud_backdrop()
	_draw_ground()
	for def in empire.businesses():
		var id := str(def["id"])
		_draw_business(id, MAP_LAYOUT.get(id, Vector2.ZERO))
	_draw_player()


func _draw_hud_backdrop() -> void:
	var rect := Rect2(0.0, 0.0, SCREEN.x, 268.0)
	draw_rect(rect, Color(0.06, 0.08, 0.22, 0.90))
	draw_line(Vector2(0.0, 268.0), Vector2(SCREEN.x, 268.0), Color("#5265a4"), 3.0)


func _draw_ground() -> void:
	var rect := Rect2(24.0, 286.0, SCREEN.x - 48.0, 1364.0)
	Style.gradient_round_rect(self, rect, 42.0, Color("#1e3656"), Color("#14243f"))
	Style.outline_round_rect(self, rect, 42.0, Color("#3f5f91"), 4.0)
	# Simple road path ribbons linking the building rows.
	var road := Color(0.35, 0.48, 0.72, 0.18)
	draw_line(Vector2(200.0, 404.0), Vector2(200.0, 1300.0), road, 58.0)
	draw_line(Vector2(540.0, 404.0), Vector2(540.0, 1640.0), road, 58.0)
	draw_line(Vector2(880.0, 404.0), Vector2(880.0, 1300.0), road, 58.0)
	draw_line(Vector2(160.0, 520.0), Vector2(920.0, 520.0), road, 50.0)
	draw_line(Vector2(160.0, 840.0), Vector2(920.0, 840.0), road, 50.0)
	draw_line(Vector2(160.0, 1160.0), Vector2(920.0, 1160.0), road, 50.0)
	draw_line(Vector2(360.0, 1480.0), Vector2(720.0, 1480.0), road, 50.0)


func _draw_business(id: String, center: Vector2) -> void:
	var unlocked := empire.is_unlocked(id)
	var selected := id == _near_id
	var platform := Rect2(center - PLATFORM_SIZE * 0.5, PLATFORM_SIZE)
	if selected:
		var glow := platform.grow(8.0)
		Style.gradient_round_rect(self, glow, 32.0, Color(1.0, 0.86, 0.35, 0.45), Color(1.0, 0.72, 0.16, 0.25))
	var top := Color("#2c4570") if unlocked else Color("#1c2b4d")
	var bottom := Color("#1a2d4d") if unlocked else Color("#111d38")
	if empire.has_incident(id) and unlocked:
		top = Color("#5a3447")
		bottom = Color("#3a2236")
	Style.gradient_round_rect(self, platform, 26.0, top, bottom)
	Style.outline_round_rect(self, platform, 26.0, Color("#ffd45e") if selected else Color("#4a669c"), 4.0 if selected else 3.0)

	var tex: Texture2D = _textures.get(id)
	var art_rect := Rect2(center - BUILDING_SIZE * 0.5 + Vector2(0.0, -10.0), BUILDING_SIZE)
	if tex != null:
		var mod := Color(1, 1, 1, 1) if unlocked else Color(0.28, 0.34, 0.55, 0.55)
		draw_texture_rect(tex, art_rect, false, mod)
	else:
		draw_rect(art_rect.grow(-20.0), Color(0.5, 0.6, 0.85, 0.35))

	var font := ThemeDB.fallback_font
	var title_color := Color("#ffffff") if unlocked else Color("#93a4cd")
	var title := Registry.title(id)
	draw_string(font, Vector2(center.x - 148.0, center.y + 88.0), title, HORIZONTAL_ALIGNMENT_CENTER, 296.0, 21, title_color)
	var status := ""
	var status_color := Style.TEXT_MUTED
	if not unlocked:
		status = "BUILD %d" % empire.unlock_cost(id)
		status_color = Ui.ACCENT if empire.coins() >= empire.unlock_cost(id) else Color("#9aa8cf")
	elif empire.has_incident(id):
		status = "STOPPED - ENTER TO REPAIR"
		status_color = Color("#ffb199")
	elif empire.is_full(id):
		status = "FULL - COLLECT"
		status_color = Color("#ffe15a")
	else:
		status = "+%d/min   %d/%d" % [empire.income_per_min(id), empire.stored(id), empire.capacity(id)]
		status_color = Color("#bfe8ff")
	draw_string(font, Vector2(center.x - 148.0, center.y + 114.0), status, HORIZONTAL_ALIGNMENT_CENTER, 296.0, 18, status_color)

	var badge := badge_kind(id)
	if badge == "attention":
		_draw_attention_badge(center + Vector2(0.0, -BADGE_OFFSET))
	elif badge == "coin":
		_draw_coin_badge(center + Vector2(0.0, -BADGE_OFFSET), badge_phase)


func _draw_coin_badge(center: Vector2, phase: float) -> void:
	var radius := 34.0
	var bob := sin(phase * 0.7) * 4.0
	var c := center + Vector2(0.0, bob)
	draw_circle(c + Vector2(0.0, 6.0), radius + 4.0, Color(0.02, 0.02, 0.12, 0.35))
	var spin := absf(cos(phase))
	var rx := maxf(5.0, radius * (0.20 + 0.80 * spin))
	var pts := PackedVector2Array()
	for i in 28:
		var ang := TAU * float(i) / 28.0
		pts.append(c + Vector2(cos(ang) * rx, sin(ang) * radius))
	draw_colored_polygon(pts, Color("#ffc531"))
	var outline := PackedVector2Array(pts)
	outline.append(pts[0])
	draw_polyline(outline, Color("#fff1b3"), 4.0, true)
	if spin > 0.4:
		var inner := PackedVector2Array()
		for i in 24:
			var ang2 := TAU * float(i) / 24.0
			inner.append(c + Vector2(cos(ang2) * rx * 0.62, sin(ang2) * radius * 0.62))
		inner.append(inner[0])
		draw_polyline(inner, Color("#e7a318"), 3.0, true)
		draw_line(c + Vector2(-rx * 0.25, 0.0), c + Vector2(rx * 0.25, 0.0), Color("#fff8d6"), 4.0, true)


func _draw_attention_badge(center: Vector2) -> void:
	var radius := 34.0
	var bob := sin(badge_phase * 0.7) * 4.0
	var c := center + Vector2(0.0, bob)
	draw_circle(c + Vector2(0.0, 6.0), radius + 4.0, Color(0.02, 0.02, 0.12, 0.35))
	Style.gradient_circle(self, c, radius, Color("#ff8a62"), Color("#d9482f"))
	draw_arc(c, radius, 0.0, TAU, 36, Color("#ffd0b8"), 4.0, true)
	var w := Color("#fff4ec")
	# Simple wrench mark.
	draw_line(c + Vector2(-13.0, 13.0), c + Vector2(8.0, -8.0), w, 9.0, true)
	draw_line(c + Vector2(8.0, -8.0), c + Vector2(17.0, -17.0), w, 8.0, true)
	draw_line(c + Vector2(8.0, -8.0), c + Vector2(17.0, 1.0), w, 8.0, true)
	draw_circle(c + Vector2(-16.0, 16.0), 5.0, w)


func _draw_player() -> void:
	var p := player_pos
	Style.fill_ellipse(self, p + Vector2(0.0, 28.0), Vector2(28.0, 11.0), Color(0.02, 0.02, 0.12, 0.38))
	# Body.
	Style.gradient_round_rect(self, Rect2(p.x - 20.0, p.y - 18.0, 40.0, 48.0), 16.0, Color("#4c8dff"), Color("#2b55c4"))
	# Head.
	Style.gradient_circle(self, p + Vector2(0.0, -34.0), 20.0, Color("#ffe0b8"), Color("#e8b07a"))
	# Cap.
	draw_arc(p + Vector2(0.0, -40.0), 22.0, PI, TAU, 20, Color("#ffd45e"), 9.0, true)
	draw_line(p + Vector2(-22.0, -40.0), p + Vector2(22.0, -40.0), Color("#e7a318"), 5.0, true)
