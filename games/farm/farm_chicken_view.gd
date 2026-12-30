class_name FarmChickenView
extends Node2D
## Vector-drawn glossy chicken: idle breathing bob, lay hop, hungry badge.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/farm/farm_art.gd")

const BODY := Color("#fff8ec")
const BODY_SHADE := Color("#e6dabd")
const WING := Color("#ece1c8")
const COMB := Color("#ff4d5e")
const BEAK := Color("#ffb02e")
const LEG := Color("#e58f1f")

var size := 94.0
var hungry := false
var base_position := Vector2.ZERO
var _bob: Tween


func setup(p_size: float) -> void:
	size = p_size
	queue_redraw()


## Move the chicken to a yard anchor (used as the home of hop tweens).
func place(pos: Vector2) -> void:
	base_position = pos
	position = pos


func start_idle() -> void:
	if _bob != null and _bob.is_valid():
		_bob.kill()
	scale = Vector2.ONE
	_bob = create_tween().set_loops()
	var d := 0.65 + randf() * 0.35
	_bob.tween_property(self, "scale", Vector2(1.035, 0.975), d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_bob.tween_property(self, "scale", Vector2(0.975, 1.035), d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func set_hungry(value: bool) -> void:
	if hungry == value:
		return
	hungry = value
	modulate = Color(0.78, 0.80, 0.92) if hungry else Color.WHITE
	queue_redraw()


## Pop-in when the chicken is bought.
func appear() -> void:
	scale = Vector2.ZERO
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.12, 1.12), 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(self, "scale", Vector2.ONE, 0.10).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(start_idle)


## Short jump when this chicken lays an egg.
func hop() -> void:
	if _bob != null and _bob.is_valid():
		_bob.kill()
	var tw := create_tween()
	tw.tween_property(self, "position", base_position + Vector2(0.0, -20.0), 0.09) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(self, "scale", Vector2(1.08, 0.92), 0.09)
	tw.tween_property(self, "position", base_position, 0.17) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BOUNCE)
	tw.parallel().tween_property(self, "scale", Vector2(0.96, 1.05), 0.17)
	tw.tween_property(self, "scale", Vector2.ONE, 0.08)
	tw.tween_callback(start_idle)


func _outlined_ellipse(center: Vector2, radii: Vector2, fill: Color, line: float) -> void:
	Style.fill_ellipse(self, center, radii + Vector2(line, line), Style.OUTLINE_DEEP)
	Style.fill_ellipse(self, center, radii, fill)


func _draw() -> void:
	var s := size
	# Shadow on the grass.
	Style.fill_ellipse(self, Vector2(0.0, s * 0.44), Vector2(s * 0.30, s * 0.085), Color(0.02, 0.02, 0.10, 0.26))
	var art := Art.texture("chicken")
	if art != null:
		Art.draw_bottom_centered(self, art, Vector2(0.0, s * 0.44), s * 1.11)
		if hungry:
			_draw_hungry_badge(Vector2(s * 0.20, -s * 0.80), s)
		return

	# Legs and feet.
	var leg_w := maxf(3.0, s * 0.045)
	draw_line(Vector2(-s * 0.07, s * 0.26), Vector2(-s * 0.07, s * 0.42), LEG, leg_w, true)
	draw_line(Vector2(s * 0.07, s * 0.26), Vector2(s * 0.07, s * 0.42), LEG, leg_w, true)
	draw_line(Vector2(-s * 0.13, s * 0.42), Vector2(-s * 0.01, s * 0.42), LEG, leg_w, true)
	draw_line(Vector2(s * 0.01, s * 0.42), Vector2(s * 0.13, s * 0.42), LEG, leg_w, true)

	# Tail feathers (behind the body).
	for i in 3:
		var tip := Vector2(-s * 0.48, -s * 0.02 - float(i) * s * 0.13)
		var base_a := Vector2(-s * 0.20, s * 0.02 - float(i) * s * 0.05)
		var base_b := Vector2(-s * 0.20, s * 0.17 - float(i) * s * 0.05)
		draw_colored_polygon(PackedVector2Array([base_a + Vector2(0, -4), tip + Vector2(-4, 0), base_b + Vector2(0, 4)]), Style.OUTLINE_DEEP)
		draw_colored_polygon(PackedVector2Array([base_a, tip, base_b]), BODY_SHADE if i == 1 else BODY)

	# Body.
	_outlined_ellipse(Vector2(0.0, s * 0.08), Vector2(s * 0.30, s * 0.26), BODY, maxf(4.0, s * 0.055))
	# Soft belly shade.
	Style.fill_ellipse(self, Vector2(0.03 * s, s * 0.22), Vector2(s * 0.20, s * 0.10), Color(0.86, 0.80, 0.66, 0.55))

	# Wing.
	_outlined_ellipse(Vector2(-s * 0.05, s * 0.10), Vector2(s * 0.17, s * 0.115), WING, maxf(3.0, s * 0.04))
	Style.fill_ellipse(self, Vector2(-s * 0.08, s * 0.07), Vector2(s * 0.09, s * 0.05), Color(1, 1, 1, 0.45))

	# Head.
	var head_c := Vector2(s * 0.20, -s * 0.18)
	draw_circle(head_c, s * 0.17 + maxf(4.0, s * 0.055), Style.OUTLINE_DEEP)
	Style.gradient_circle(self, head_c, s * 0.17, Color("#fffdf5"), Color("#efe5cf"))

	# Comb.
	for c in [Vector2(s * 0.11, -s * 0.365), Vector2(s * 0.19, -s * 0.40), Vector2(s * 0.27, -s * 0.365)]:
		draw_circle(c, s * 0.058 + maxf(2.5, s * 0.03), Style.OUTLINE_DEEP)
	for c in [Vector2(s * 0.11, -s * 0.365), Vector2(s * 0.19, -s * 0.40), Vector2(s * 0.27, -s * 0.365)]:
		draw_circle(c, s * 0.058, COMB)
		draw_circle(c + Vector2(-s * 0.018, -s * 0.02), s * 0.02, Color(1, 1, 1, 0.35))

	# Beak.
	var beak := PackedVector2Array([
		Vector2(s * 0.33, -s * 0.24), Vector2(s * 0.52, -s * 0.17), Vector2(s * 0.33, -s * 0.10),
	])
	var beak_out := PackedVector2Array()
	for p in beak:
		beak_out.append(Vector2(s * 0.20, -s * 0.18) + (p - Vector2(s * 0.20, -s * 0.18)) * 1.16)
	draw_colored_polygon(beak_out, Style.OUTLINE_DEEP)
	draw_colored_polygon(beak, BEAK)
	draw_line(Vector2(s * 0.36, -s * 0.17), Vector2(s * 0.47, -s * 0.17), Color(0.75, 0.42, 0.05, 0.55), maxf(2.0, s * 0.022), true)

	# Wattle.
	Style.fill_ellipse(self, Vector2(s * 0.33, -s * 0.055), Vector2(s * 0.042, s * 0.068), Style.OUTLINE_DEEP)
	Style.fill_ellipse(self, Vector2(s * 0.33, -s * 0.055), Vector2(s * 0.032, s * 0.055), COMB)

	# Eye.
	draw_circle(Vector2(s * 0.245, -s * 0.225), maxf(2.6, s * 0.032), Style.OUTLINE_DEEP)
	draw_circle(Vector2(s * 0.237, -s * 0.236), maxf(1.2, s * 0.011), Color(1, 1, 1, 0.9))

	if hungry:
		_draw_hungry_badge(Vector2(s * 0.18, -s * 0.70), s)


## Red hungry badge with an exclamation mark.
func _draw_hungry_badge(bc: Vector2, s: float) -> void:
	draw_circle(bc, s * 0.135, Style.OUTLINE_DEEP)
	draw_circle(bc, s * 0.108, Color("#ff4d5e"))
	Style.gradient_round_rect(self, Rect2(bc.x - s * 0.022, bc.y - s * 0.072, s * 0.044, s * 0.095), s * 0.022, Color.WHITE, Color("#ffe6e6"), 4)
	draw_circle(Vector2(bc.x, bc.y + s * 0.056), s * 0.026, Color.WHITE)
