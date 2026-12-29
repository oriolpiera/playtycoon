class_name UiStyle
extends RefCounted
## Shared UI colors and flat-ish glossy button/label helpers.

const BG := Color("#191c46")
const PANEL := Color("#1d285b")
const TEXT := Color("#f2f5ff")
const MUTED := Color("#a9b8e2")
const ACCENT := Color("#ffc531")
const SECONDARY := Color("#2b356b")
const OUTLINE := Color("#12173c")
const BORDER := Color("#5a6dae")


static func button(text: String, bg: Color, text_color: Color = Color("#0e131b"), font_size: int = 40) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(560, 112)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	for key in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(key, text_color)
	var rim := bg.lightened(0.35)
	for state in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		if state == "hover":
			sb.bg_color = bg.lightened(0.10)
		elif state == "pressed":
			sb.bg_color = bg.darkened(0.12)
		sb.border_color = rim
		sb.set_border_width_all(3)
		sb.set_corner_radius_all(32)
		sb.shadow_color = Color(0.02, 0.02, 0.12, 0.32)
		sb.shadow_size = 8
		sb.shadow_offset = Vector2(0, 5)
		sb.content_margin_left = 28
		sb.content_margin_right = 28
		sb.content_margin_top = 14
		sb.content_margin_bottom = 16
		b.add_theme_stylebox_override(state, sb)
	var focus := StyleBoxEmpty.new()
	b.add_theme_stylebox_override("focus", focus)
	return b


static func label(text: String, size: int, color: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


static func format_time(ms: int) -> String:
	var total_s := int(ms / 1000.0)
	var m := total_s / 60
	var s := total_s % 60
	return "%02d:%02d" % [m, s]
