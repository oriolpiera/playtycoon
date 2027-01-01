extends Control
## Home hub: today's daily game (chosen by DailySchedule) + practice for every game.

const Daily := preload("res://core/daily_seed.gd")
const Registry := preload("res://core/game_registry.gd")
const Schedule := preload("res://core/daily_schedule.gd")
const Ui := preload("res://scripts/ui/ui_style.gd")
const Style := preload("res://scripts/ui/arcade_style.gd")
const Surface := preload("res://scripts/ui/arcade_surface.gd")
const Menu := preload("res://scripts/ui/hamburger_menu.gd")

const OUTLINE := Color("#14204d")

var _menu: CanvasLayer
var difficulty_label: Label
var _scroll: DragScrollContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	_menu = Menu.new()
	_menu.setup("", "", _on_difficulty_changed)
	add_child(_menu)


func _is_screen_blocked() -> bool:
	return _menu != null and (_menu.is_open() or _menu.is_confirm_open())


func _on_difficulty_changed(_level: int) -> void:
	_build()


func _difficulty_text() -> String:
	var override := SaveManager.get_difficulty_override()
	if override <= 0:
		return "Difficulty: Default"
	return "Difficulty: Level %d" % override


func _outlined(l: Label, outline_size: int, color: Color = OUTLINE) -> Label:
	l.add_theme_constant_override("outline_size", outline_size)
	l.add_theme_color_override("font_outline_color", color)
	return l


func _game_button(text: String, game_id: String, bg: Color, text_color: Color, font_size: int, art_size: int = 72, min_height: int = 112) -> Button:
	var path := Registry.image_path(game_id)
	if path != "":
		var tex := load(path) as Texture2D
		if tex != null:
			return Ui.game_button(text, tex, bg, text_color, font_size, art_size, min_height)
	return Ui.button(text, bg, text_color, font_size)


func _build() -> void:
	for child in get_children():
		if child == _menu:
			continue
		child.queue_free()

	var bg := Surface.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Scrollable so the hub keeps working as more games are added.
	_scroll = DragScrollContainer.new()
	_scroll.blocked_check = _is_screen_blocked
	add_child(_scroll)
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.scroll_deadzone = int(DragScrollContainer.DRAG_THRESHOLD)

	var center := CenterContainer.new()
	center.custom_minimum_size = Vector2(1080, 1920)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(center)

	var card := PanelContainer.new()
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(0.10, 0.13, 0.33, 0.78)
	csb.border_color = Color("#5265a4")
	csb.set_border_width_all(3)
	csb.set_corner_radius_all(44)
	csb.shadow_color = Color(0.02, 0.02, 0.12, 0.40)
	csb.shadow_size = 16
	csb.shadow_offset = Vector2(0, 10)
	csb.content_margin_left = 44.0
	csb.content_margin_right = 44.0
	csb.content_margin_top = 42.0
	csb.content_margin_bottom = 42.0
	card.add_theme_stylebox_override("panel", csb)
	card.custom_minimum_size = Vector2(880, 0)
	center.add_child(card)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 18)
	v.custom_minimum_size = Vector2(780, 0)
	card.add_child(v)

	var today := Daily.today_string()
	var today_game := Schedule.game_for_date(today)
	var streak := SaveManager.current_streak(today_game, today)
	var done_today := SaveManager.is_daily_done(today_game, today)

	v.add_child(_outlined(Ui.label("PLAY TYCOON", 46, Color("#ffffff")), 8))
	v.add_child(Ui.label(today, 32, Style.TEXT_MUTED))
	difficulty_label = Ui.label(_difficulty_text(), 30, Ui.ACCENT)
	v.add_child(difficulty_label)

	var gap_empire := Control.new()
	gap_empire.custom_minimum_size = Vector2(0, 18)
	v.add_child(gap_empire)
	var empire_btn := Ui.button("EMPIRE", Color("#6d4bd1"), Color("#ffffff"), 42)
	empire_btn.custom_minimum_size = Vector2(560, 100)
	empire_btn.pressed.connect(_on_empire)
	v.add_child(empire_btn)

	var gap_top := Control.new()
	gap_top.custom_minimum_size = Vector2(0, 26)
	v.add_child(gap_top)

	v.add_child(Ui.label("TODAY'S GAME", 28, Style.TEXT_MUTED))
	var puzzle_title := _outlined(Ui.label(Registry.title(today_game), 92, Color("#ffffff")), 14)
	puzzle_title.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.12, 0.45))
	puzzle_title.add_theme_constant_override("shadow_offset_y", 6)
	puzzle_title.add_theme_constant_override("shadow_offset_x", 0)
	v.add_child(puzzle_title)

	if streak > 0:
		v.add_child(Ui.label("Streak: %d   (best %d)" % [streak, SaveManager.best_streak(today_game)], 42, Style.TEXT_SOFT))
	else:
		v.add_child(Ui.label("Start your streak today", 38, Style.TEXT_MUTED))

	var gap_play := Control.new()
	gap_play.custom_minimum_size = Vector2(0, 14)
	v.add_child(gap_play)

	if done_today:
		var res := SaveManager.get_daily_result(today_game, today)
		v.add_child(Ui.label("Today cleared in %s" % Ui.format_time(int(res.get("time_ms", 0))), 38, Ui.ACCENT))
		var replay := _game_button("REPLAY DAILY", today_game, Ui.ACCENT, OUTLINE, 44, 180, 220)
		replay.pressed.connect(_on_daily.bind(today_game))
		v.add_child(replay)
	else:
		var play := _game_button("PLAY DAILY", today_game, Ui.ACCENT, OUTLINE, 46, 180, 220)
		play.pressed.connect(_on_daily.bind(today_game))
		v.add_child(play)

	var gap_section := Control.new()
	gap_section.custom_minimum_size = Vector2(0, 40)
	v.add_child(gap_section)

	v.add_child(_outlined(Ui.label("PRACTICE", 30, Style.TEXT_SOFT), 6))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 18)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_child(grid)
	for game_id in Registry.ids():
		var path := Registry.image_path(game_id)
		var tex: Texture2D = load(path) as Texture2D if path != "" else null
		var best_ms := SaveManager.practice_best_time_ms(game_id)
		var subtitle := ""
		if best_ms > 0:
			subtitle = "Best: %s" % Ui.format_time(best_ms)
		var tile: Button
		if tex != null:
			tile = Ui.game_tile(Registry.title(game_id), subtitle, tex, Ui.SECONDARY, Color("#ffffff"), 32, 126)
		else:
			tile = Ui.game_tile(Registry.title(game_id), subtitle, null, Ui.SECONDARY, Color("#ffffff"), 34, 0)
		tile.pressed.connect(_on_practice.bind(game_id))
		grid.add_child(tile)


func _on_empire() -> void:
	get_tree().change_scene_to_file("res://scenes/empire_map.tscn")


func _on_daily(game_id: String) -> void:
	GameSession.game_id = game_id
	GameSession.mode = "daily"
	GameSession.date_string = Daily.today_string()
	GameSession.seed_value = Daily.for_date(game_id, GameSession.date_string)
	GameSession.difficulty = Registry.resolve_difficulty(game_id, "daily", SaveManager.get_difficulty_override())
	get_tree().change_scene_to_file(Registry.scene_path(game_id))


func _on_practice(game_id: String) -> void:
	GameSession.game_id = game_id
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.difficulty = Registry.resolve_difficulty(game_id, "practice", SaveManager.get_difficulty_override())
	GameSession.seed_value = int(randi() & 0x7fffffff)
	get_tree().change_scene_to_file(Registry.scene_path(game_id))
