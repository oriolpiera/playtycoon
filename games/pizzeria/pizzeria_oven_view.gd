class_name PizzeriaOvenView
extends Node2D
## Vector-drawn brick pizza oven: idle breathing bob, bake hop, low-sauce badge.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/pizzeria/pizzeria_art.gd")

var size := 94.0
var low_sauce := false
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
	var d := 0.65 + randf() * 0.35
	_bob.tween_property(self, "scale", Vector2(1.03, 0.975), d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_bob.tween_property(self, "scale", Vector2(0.975, 1.03), d).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func set_low_sauce(value: bool) -> void:
	if low_sauce == value:
		return
	low_sauce = value
	modulate = Color(0.78, 0.80, 0.92) if low_sauce else Color.WHITE
	queue_redraw()


## Pop-in when the oven is bought.
func appear() -> void:
	scale = Vector2.ZERO
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.12, 1.12), 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(self, "scale", Vector2.ONE, 0.10).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(start_idle)


## Short jump when this oven finishes baking a pizza.
func hop() -> void:
	if _bob != null and _bob.is_valid():
		_bob.kill()
	var tw := create_tween()
	tw.tween_property(self, "position", base_position + Vector2(0.0, -18.0), 0.09) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(self, "scale", Vector2(1.08, 0.92), 0.09)
	tw.tween_property(self, "position", base_position, 0.17) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BOUNCE)
	tw.parallel().tween_property(self, "scale", Vector2(0.96, 1.05), 0.17)
	tw.tween_property(self, "scale", Vector2.ONE, 0.08)
	tw.tween_callback(start_idle)


func _draw() -> void:
	var s := size
	var line := maxf(3.5, s * 0.05)
	# Ground shadow.
	Style.fill_ellipse(self, Vector2(0.0, s * 0.42), Vector2(s * 0.34, s * 0.09), Color(0.02, 0.02, 0.10, 0.26))
	var art := Art.texture("pizzeria_oven")
	if art != null:
		Art.draw_bottom_centered(self, art, Vector2(0.0, s * 0.42), s * 1.16)
		if low_sauce:
			_draw_low_sauce_badge(s)
		return
	# Brick base.
	var base := Rect2(-s * 0.30, s * 0.02, s * 0.60, s * 0.36)
	Style.gradient_round_rect(self, base.grow(line * 0.5), s * 0.07, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 6)
	Style.gradient_round_rect(self, base, s * 0.07, Color("#c86a4a"), Color("#8e3f2a"), 6)
	for i in 2:
		var ly := base.position.y + float(i + 1) * base.size.y / 3.0
		draw_line(Vector2(base.position.x + 4.0, ly), Vector2(base.position.x + base.size.x - 4.0, ly), Color(0.35, 0.13, 0.08, 0.45), 2.5, true)
	# Dome.
	var dome_c := Vector2(0.0, s * 0.02)
	draw_circle(dome_c, s * 0.34 + line, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, dome_c, s * 0.34, Color("#e98a5e"), Color("#b2502f"))
	# Mouth arch.
	var mouth := Rect2(-s * 0.17, s * 0.02, s * 0.34, s * 0.24)
	Style.gradient_round_rect(self, mouth.grow(line * 0.5), s * 0.14, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 8)
	Style.gradient_round_rect(self, mouth, s * 0.14, Color("#3a1c12"), Color("#1d0c07"), 8)
	# Fire glow inside the mouth.
	Style.fill_ellipse(self, Vector2(0.0, s * 0.20), Vector2(s * 0.12, s * 0.07), Color("#ff8a2e"))
	Style.fill_ellipse(self, Vector2(0.0, s * 0.21), Vector2(s * 0.07, s * 0.045), Color("#ffd45e"))
	# Chimney.
	var chimney := Rect2(s * 0.16, -s * 0.40, s * 0.14, s * 0.22)
	Style.gradient_round_rect(self, chimney.grow(line * 0.4), s * 0.03, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, chimney, s * 0.03, Color("#b85b3f"), Color("#8a3e27"), 4)
	# Highlight.
	Style.fill_ellipse(self, Vector2(-s * 0.12, -s * 0.16), Vector2(s * 0.10, s * 0.06), Color(1, 1, 1, 0.22))
	if low_sauce:
		_draw_low_sauce_badge(s)


## Red low-sauce badge with an exclamation mark.
func _draw_low_sauce_badge(s: float) -> void:
	var bc := Vector2(s * 0.20, -s * 0.52)
	draw_circle(bc, s * 0.135, Style.OUTLINE_DEEP)
	draw_circle(bc, s * 0.108, Color("#ff4d5e"))
	Style.gradient_round_rect(self, Rect2(bc.x - s * 0.022, bc.y - s * 0.072, s * 0.044, s * 0.095), s * 0.022, Color.WHITE, Color("#ffe6e6"), 4)
	draw_circle(Vector2(bc.x, bc.y + s * 0.056), s * 0.026, Color.WHITE)
