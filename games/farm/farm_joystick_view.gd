class_name FarmJoystickView
extends Node2D
## Floating virtual joystick: rests faintly at the bottom-left, appears under
## the finger/mouse while dragging and draws a glossy knob at the drag offset.

const Style := preload("res://scripts/ui/arcade_style.gd")

const REST_BASE := Vector2(190.0, 1708.0)
const RADIUS := 110.0
const KNOB_RADIUS := 52.0


func set_state(active: bool, base: Vector2, knob_offset: Vector2) -> void:
	position = Vector2.ZERO
	if active:
		_draw_at(base, knob_offset, 1.0)
	else:
		_draw_at(REST_BASE, Vector2.ZERO, 0.5)


func _draw_at(base: Vector2, knob_offset: Vector2, alpha: float) -> void:
	# We store the state and redraw everything from _draw().
	set_meta("base", base)
	set_meta("knob", knob_offset)
	set_meta("alpha", alpha)
	queue_redraw()


func _draw() -> void:
	if not has_meta("base"):
		return
	var base: Vector2 = get_meta("base")
	var knob: Vector2 = get_meta("knob")
	var alpha: float = get_meta("alpha")
	# Base plate.
	draw_circle(base, RADIUS + 9.0, Color(0.02, 0.02, 0.10, 0.35 * alpha))
	draw_circle(base, RADIUS, Color(1, 1, 1, 0.10 * alpha))
	draw_arc(base, RADIUS, 0.0, TAU, 48, Color(1, 1, 1, 0.45 * alpha), 5.0, true)
	# Direction arrows.
	for i in 4:
		var ang := float(i) * PI * 0.5
		var dir := Vector2(cos(ang), sin(ang))
		var tip := base + dir * (RADIUS - 22.0)
		var left := base + dir.rotated(0.16) * (RADIUS - 44.0)
		var right := base + dir.rotated(-0.16) * (RADIUS - 44.0)
		draw_colored_polygon(PackedVector2Array([tip, left, right]), Color(1, 1, 1, 0.38 * alpha))
	# Glossy knob.
	var kc := base + knob
	draw_circle(kc + Vector2(0.0, 6.0), KNOB_RADIUS + 5.0, Color(0.02, 0.02, 0.10, 0.40 * alpha))
	Style.gradient_circle(self, kc, KNOB_RADIUS, Color("#ffd45e"), Color("#e29a1c"))
	draw_arc(kc, KNOB_RADIUS, 0.0, TAU, 40, Color("#fff3c4"), 4.0, true)
	Style.fill_ellipse(self, kc + Vector2(-14.0, -18.0), Vector2(20.0, 12.0), Color(1, 1, 1, 0.35))
