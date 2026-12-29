extends Button
## Round glossy blue menu button drawn with a hamburger icon.

const Style := preload("res://scripts/ui/arcade_style.gd")

var bar_color := Color("#ffffff")


func setup_icon() -> void:
	text = ""
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(92, 92)
	size = Vector2(92, 92)
	for state in ["normal", "hover", "pressed", "disabled"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var center := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 3.0
	# Ground shadow.
	Style.fill_ellipse(self, center + Vector2(0.0, r * 0.55), Vector2(r * 0.94, r * 0.42), Color(0.02, 0.02, 0.10, 0.32))
	# Dark rim + glossy blue face.
	Style.gradient_circle(self, center, r + 2.0, Style.OUTLINE, Style.OUTLINE_DEEP, 40)
	Style.gradient_circle(self, center, r - 1.0, Color("#69b8ff"), Color("#2b7de6"), 40)
	draw_arc(center, r - 5.0, 0.0, TAU, 40, Color("#a8d6ff", 0.75), 3.0, true)
	# Top gloss.
	Style.fill_ellipse(self, center + Vector2(0.0, -r * 0.44), Vector2(r * 0.62, r * 0.26), Color(1, 1, 1, 0.24))
	# Hamburger bars.
	var bar_w := size.x * 0.40
	var thick := maxf(5.0, size.y * 0.070)
	var x0 := center.x - bar_w * 0.5
	for i in 3:
		var y := center.y + (float(i) - 1.0) * size.y * 0.145
		draw_line(Vector2(x0, y + 2.0), Vector2(x0 + bar_w, y + 2.0), Color(0.05, 0.15, 0.40, 0.45), thick, true)
		draw_line(Vector2(x0, y), Vector2(x0 + bar_w, y), bar_color, thick, true)
