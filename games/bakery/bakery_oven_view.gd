class_name BakeryOvenView
extends Node2D
## Vector-drawn stone bakery oven: free, baking with a progress bar/fire glow,
## or baked with a golden loaf waiting in the mouth.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/bakery/bakery_art.gd")

var size := 82.0
var state := "free"
var progress := 0.0
var base_position := Vector2.ZERO
var _bob: Tween


func setup(p_size: float) -> void:
	size = p_size
	queue_redraw()


func place(pos: Vector2) -> void:
	base_position = pos
	position = pos


func set_state(p_state: String, p_progress: float) -> void:
	var changed := state != p_state or absf(progress - p_progress) > 0.01
	state = p_state
	progress = clampf(p_progress, 0.0, 1.0)
	if changed:
		queue_redraw()


func start_idle() -> void:
	if _bob != null and _bob.is_valid():
		_bob.kill()
	scale = Vector2.ONE
	_bob = create_tween().set_loops()
	_bob.tween_property(self, "scale", Vector2(1.025, 0.98), 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_bob.tween_property(self, "scale", Vector2(0.98, 1.025), 0.75).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Pop-in when the oven is bought.
func appear() -> void:
	scale = Vector2.ZERO
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.12, 1.12), 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(self, "scale", Vector2.ONE, 0.10).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(start_idle)


## Short hop when this oven finishes baking a loaf.
func hop() -> void:
	if _bob != null and _bob.is_valid():
		_bob.kill()
	var tw := create_tween()
	tw.tween_property(self, "position", base_position + Vector2(0.0, -14.0), 0.09) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(self, "scale", Vector2(1.07, 0.94), 0.09)
	tw.tween_property(self, "position", base_position, 0.16) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BOUNCE)
	tw.parallel().tween_property(self, "scale", Vector2(0.97, 1.04), 0.16)
	tw.tween_property(self, "scale", Vector2.ONE, 0.08)
	tw.tween_callback(start_idle)


func _draw() -> void:
	var s := size
	var line := maxf(3.2, s * 0.05)
	# Ground shadow.
	Style.fill_ellipse(self, Vector2(0.0, s * 0.40), Vector2(s * 0.40, s * 0.11), Color(0.14, 0.08, 0.04, 0.26))
	var oven_art := Art.texture("bakery_oven")
	if oven_art != null:
		Art.draw_bottom_centered(self, oven_art, Vector2(0.0, s * 0.40), s * 0.95)
		_draw_state_overlay(s)
		return
	# Stone base.
	var base := Rect2(-s * 0.38, s * 0.02, s * 0.76, s * 0.34)
	Style.gradient_round_rect(self, base.grow(line * 0.5), s * 0.08, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 6)
	Style.gradient_round_rect(self, base, s * 0.08, Color("#c98b5c"), Color("#8a5532"), 6)
	for i in 2:
		var ly := base.position.y + float(i + 1) * base.size.y / 3.0
		draw_line(Vector2(base.position.x + 4.0, ly), Vector2(base.end.x - 4.0, ly), Color(0.35, 0.18, 0.09, 0.40), 2.4, true)
	# Dome.
	var dome_c := Vector2(0.0, s * 0.02)
	draw_circle(dome_c, s * 0.38 + line, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, dome_c, s * 0.38, Color("#f2b27c"), Color("#c97948"))
	# Stone highlights.
	Style.fill_ellipse(self, Vector2(-s * 0.16, -s * 0.19), Vector2(s * 0.13, s * 0.07), Color(1, 1, 1, 0.25))
	# Mouth arch.
	var mouth := Rect2(-s * 0.21, s * 0.02, s * 0.42, s * 0.26)
	Style.gradient_round_rect(self, mouth.grow(line * 0.5), s * 0.16, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 8)
	Style.gradient_round_rect(self, mouth, s * 0.16, Color("#3a1c12"), Color("#1d0c07"), 8)
	# Chimney.
	var chimney := Rect2(s * 0.18, -s * 0.42, s * 0.15, s * 0.22)
	Style.gradient_round_rect(self, chimney.grow(line * 0.4), s * 0.035, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, chimney, s * 0.035, Color("#b9825c"), Color("#875537"), 4)
	_draw_state_overlay(s)


func _draw_state_overlay(s: float) -> void:
	if state == "baking":
		# Warm fire inside the mouth.
		Style.fill_ellipse(self, Vector2(0.0, s * 0.19), Vector2(s * 0.15, s * 0.08), Color("#ff7a22"))
		Style.fill_ellipse(self, Vector2(0.0, s * 0.20), Vector2(s * 0.09, s * 0.05), Color("#ffe27a"))
		# Bake progress bar under the oven.
		var bar := Rect2(-s * 0.36, s * 0.41, s * 0.72, 8.0)
		Style.gradient_round_rect(self, bar.grow(2.0), 4.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, bar, 4.0, Color("#3d3a55"), Color("#25233b"), 4)
		var fill := Rect2(bar.position.x + 2.0, bar.position.y + 2.0, (bar.size.x - 4.0) * progress, bar.size.y - 4.0)
		if fill.size.x > 1.0:
			Style.gradient_round_rect(self, fill, 3.0, Color("#ffb057"), Color("#e86a24"), 4)
	elif state == "baked":
		# Golden loaf waiting in the mouth.
		var loaf_c := Vector2(0.0, s * 0.18)
		Style.fill_ellipse(self, loaf_c, Vector2(s * 0.17, s * 0.11), Style.OUTLINE_DEEP)
		Style.gradient_circle(self, loaf_c, s * 0.14, Color("#ffd985"), Color("#d88e36"))
		draw_line(loaf_c + Vector2(-s * 0.07, -s * 0.02), loaf_c + Vector2(s * 0.07, -s * 0.02), Color("#b46a22"), maxf(1.8, s * 0.025), true)
		# Little steam curl.
		draw_arc(Vector2(0.0, s * -0.05), s * 0.09, PI * 1.1, PI * 1.9, 10, Color(1, 1, 1, 0.55), maxf(2.0, s * 0.03), true)
	else:
		# Idle ember.
		Style.fill_ellipse(self, Vector2(0.0, s * 0.20), Vector2(s * 0.10, s * 0.045), Color(0.55, 0.22, 0.12, 0.8))
		Style.fill_ellipse(self, Vector2(0.0, s * 0.20), Vector2(s * 0.05, s * 0.026), Color("#ffb057"))
