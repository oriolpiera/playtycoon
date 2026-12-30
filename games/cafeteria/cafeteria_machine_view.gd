class_name CafeteriaMachineView
extends Node2D
## Vector-drawn espresso machine: idle hum, brew hop, low-grounds badge.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/cafeteria/cafeteria_art.gd")

var size := 90.0
var low_grounds := false
var base_position := Vector2.ZERO
var _bob: Tween


func setup(p_size: float) -> void:
	size = p_size
	queue_redraw()


func place(pos: Vector2) -> void:
	base_position = pos
	position = pos


func start_idle() -> void:
	if _bob != null and _bob.is_valid():
		_bob.kill()
	scale = Vector2.ONE
	_bob = create_tween().set_loops()
	var d := 0.7 + randf() * 0.3
	_bob.tween_property(self, "scale", Vector2(1.025, 0.98), d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_bob.tween_property(self, "scale", Vector2(0.98, 1.025), d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func set_low_grounds(value: bool) -> void:
	if low_grounds == value:
		return
	low_grounds = value
	modulate = Color(0.78, 0.80, 0.92) if low_grounds else Color.WHITE
	queue_redraw()


## Pop-in when the machine is bought.
func appear() -> void:
	scale = Vector2.ZERO
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.12, 1.12), 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(self, "scale", Vector2.ONE, 0.10).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(start_idle)


## Short hop when this machine finishes brewing a cup.
func hop() -> void:
	if _bob != null and _bob.is_valid():
		_bob.kill()
	var tw := create_tween()
	tw.tween_property(self, "position", base_position + Vector2(0.0, -16.0), 0.09) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(self, "scale", Vector2(1.07, 0.93), 0.09)
	tw.tween_property(self, "position", base_position, 0.16) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BOUNCE)
	tw.parallel().tween_property(self, "scale", Vector2(0.97, 1.04), 0.16)
	tw.tween_property(self, "scale", Vector2.ONE, 0.08)
	tw.tween_callback(start_idle)


func _draw() -> void:
	var s := size
	var line := maxf(3.5, s * 0.05)
	# Ground shadow.
	Style.fill_ellipse(self, Vector2(0.0, s * 0.42), Vector2(s * 0.36, s * 0.09), Color(0.02, 0.02, 0.10, 0.26))
	var art := Art.texture("espresso_machine")
	if art != null:
		Art.draw_bottom_centered(self, art, Vector2(0.0, s * 0.42), s * 1.02)
		if low_grounds:
			_draw_low_grounds_badge(s)
		return
	# Drip tray.
	var tray := Rect2(-s * 0.34, s * 0.24, s * 0.68, s * 0.16)
	Style.gradient_round_rect(self, tray.grow(line * 0.5), s * 0.05, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, tray, s * 0.05, Color("#8e98a8"), Color("#565f6e"), 4)
	# Main steel body.
	var body := Rect2(-s * 0.32, -s * 0.24, s * 0.64, s * 0.50)
	Style.gradient_round_rect(self, body.grow(line * 0.5), s * 0.08, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 6)
	Style.gradient_round_rect(self, body, s * 0.08, Color("#e8eef6"), Color("#9eabbe"), 6)
	# Top cup rail.
	var rail := Rect2(-s * 0.36, -s * 0.32, s * 0.72, s * 0.12)
	Style.gradient_round_rect(self, rail.grow(line * 0.5), s * 0.04, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, rail, s * 0.04, Color("#cfd8e6"), Color("#8994a6"), 4)
	# Warm cup on top.
	Style.gradient_round_rect(self, Rect2(-s * 0.10, -s * 0.42, s * 0.20, s * 0.12), s * 0.05, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, Rect2(-s * 0.08, -s * 0.40, s * 0.16, s * 0.10), s * 0.04, Color("#fffdf6"), Color("#e0d5c0"), 4)
	# Front panel with gauge and buttons.
	var panel := Rect2(-s * 0.24, -s * 0.10, s * 0.48, s * 0.20)
	Style.gradient_round_rect(self, panel, s * 0.04, Color("#3f4a5c"), Color("#252d3b"), 4)
	draw_circle(Vector2(-s * 0.12, 0.0), s * 0.075, Color("#f6ecd6"))
	draw_arc(Vector2(-s * 0.12, 0.0), s * 0.055, -PI * 0.8, PI * 0.2, 12, Color("#d9432e"), maxf(1.8, s * 0.02), true)
	draw_line(Vector2(-s * 0.12, 0.0), Vector2(-s * 0.08, -s * 0.04), Style.OUTLINE_DEEP, maxf(1.8, s * 0.02), true)
	for i in 2:
		draw_circle(Vector2(s * 0.04 + float(i) * s * 0.11, 0.0), s * 0.04, Color("#ffd45e") if i == 0 else Color("#7fd064"))
	# Group head + portafilter.
	var head := Rect2(-s * 0.18, s * 0.10, s * 0.16, s * 0.16)
	Style.gradient_round_rect(self, head.grow(line * 0.4), s * 0.04, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, head, s * 0.04, Color("#bfc8d6"), Color("#7c8798"), 4)
	draw_line(Vector2(-s * 0.10, s * 0.26), Vector2(s * 0.04, s * 0.32), Style.OUTLINE_DEEP, maxf(3.5, s * 0.06), true)
	draw_line(Vector2(-s * 0.10, s * 0.26), Vector2(s * 0.04, s * 0.32), Color("#3f4a5c"), maxf(2.0, s * 0.035), true)
	# Steam wand.
	draw_line(Vector2(s * 0.24, 0.0), Vector2(s * 0.32, s * 0.16), Style.OUTLINE_DEEP, maxf(3.0, s * 0.045), true)
	draw_line(Vector2(s * 0.24, 0.0), Vector2(s * 0.32, s * 0.16), Color("#bfc8d6"), maxf(1.6, s * 0.025), true)
	# Highlight.
	Style.fill_ellipse(self, Vector2(-s * 0.16, -s * 0.18), Vector2(s * 0.08, s * 0.035), Color(1, 1, 1, 0.4))
	if low_grounds:
		_draw_low_grounds_badge(s)


func _draw_low_grounds_badge(s: float) -> void:
	var bc := Vector2(s * 0.22, -s * 0.52)
	draw_circle(bc, s * 0.135, Style.OUTLINE_DEEP)
	draw_circle(bc, s * 0.108, Color("#ff4d5e"))
	Style.gradient_round_rect(self, Rect2(bc.x - s * 0.022, bc.y - s * 0.072, s * 0.044, s * 0.095), s * 0.022, Color.WHITE, Color("#ffe6e6"), 4)
	draw_circle(Vector2(bc.x, bc.y + s * 0.056), s * 0.026, Color.WHITE)
