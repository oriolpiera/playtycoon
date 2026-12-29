extends Control
## Shared win screen overlay.
## setup({"game_id", "mode", "title", "time_ms", "lines": [String, ...]})

const Ui := preload("res://scripts/ui/ui_style.gd")
const Registry := preload("res://core/game_registry.gd")

var _info: Dictionary = {}


func setup(info: Dictionary) -> void:
	_info = info


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.12, 0.80)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel := PanelContainer.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color("#202a5e")
	psb.border_color = Color("#9fb7ea")
	psb.set_border_width_all(4)
	psb.set_corner_radius_all(44)
	psb.shadow_color = Color(0.02, 0.02, 0.12, 0.45)
	psb.shadow_size = 18
	psb.shadow_offset = Vector2(0, 10)
	psb.content_margin_left = 56.0
	psb.content_margin_right = 56.0
	psb.content_margin_top = 48.0
	psb.content_margin_bottom = 48.0
	panel.add_theme_stylebox_override("panel", psb)
	panel.custom_minimum_size = Vector2(840, 0)
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 20)
	panel.add_child(v)

	var title_lbl := Ui.label(str(_info.get("title", "BOARD CLEAR!")), 78, Color("#ffd45e"))
	title_lbl.add_theme_constant_override("outline_size", 12)
	title_lbl.add_theme_color_override("font_outline_color", Color("#14204d"))
	v.add_child(title_lbl)

	var time_lbl := Ui.label(Ui.format_time(int(_info.get("time_ms", 0))), 120, Color("#ffffff"))
	time_lbl.add_theme_constant_override("outline_size", 14)
	time_lbl.add_theme_color_override("font_outline_color", Color("#14204d"))
	v.add_child(time_lbl)

	var lines: Array = _info.get("lines", [])
	for i in lines.size():
		var is_first := i == 0
		v.add_child(Ui.label(str(lines[i]), 38 if is_first else 44, Ui.MUTED if is_first else Ui.TEXT))

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 28)
	v.add_child(spacer)

	var home_btn := Ui.button("BACK TO HOME", Ui.ACCENT, Color("#14204d"), 42)
	home_btn.pressed.connect(_on_home)
	v.add_child(home_btn)

	if str(_info.get("mode", "daily")) == "daily":
		var practice_btn := Ui.button("PRACTICE", Ui.SECONDARY, Ui.TEXT, 40)
		practice_btn.pressed.connect(_on_practice)
		v.add_child(practice_btn)


func _on_home() -> void:
	get_tree().change_scene_to_file("res://scenes/home.tscn")


func _on_practice() -> void:
	var game_id := str(_info.get("game_id", GameSession.game_id))
	GameSession.game_id = game_id
	GameSession.mode = "practice"
	GameSession.date_string = ""
	GameSession.difficulty = Registry.resolve_difficulty(game_id, "practice", SaveManager.get_difficulty_override())
	GameSession.seed_value = int(randi() & 0x7fffffff)
	get_tree().change_scene_to_file(Registry.scene_path(game_id))
