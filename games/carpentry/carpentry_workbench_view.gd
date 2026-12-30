class_name CarpentryWorkbenchView
extends Node2D
## Vector-drawn workbench: idle table, crafting with a progress bar, or a
## finished chair waiting to be collected.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/carpentry/carpentry_art.gd")

var size := 84.0
var state := "idle"
var progress := 0.0
var base_position := Vector2.ZERO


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


func appear() -> void:
	scale = Vector2(0.2, 0.2)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.12, 1.12), 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(self, "scale", Vector2.ONE, 0.10)


func hop() -> void:
	base_position = position
	var tw := create_tween()
	tw.tween_property(self, "position", base_position + Vector2(0.0, -12.0), 0.09) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(self, "scale", Vector2(1.07, 0.93), 0.09)
	tw.tween_property(self, "position", base_position, 0.15) \
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_BOUNCE)
	tw.parallel().tween_property(self, "scale", Vector2(0.97, 1.04), 0.15)
	tw.tween_property(self, "scale", Vector2.ONE, 0.07)


func _draw() -> void:
	var s := size
	var line := maxf(3.0, s * 0.048)
	var outline := Style.OUTLINE_DEEP
	# Shadow.
	Style.fill_ellipse(self, Vector2(0.0, s * 0.38), Vector2(s * 0.42, s * 0.12), Color(0.20, 0.10, 0.04, 0.26))
	var art := Art.texture("carpentry_workbench")
	if art != null:
		Art.draw_bottom_centered(self, art, Vector2(0.0, s * 0.40), s * 1.12)
		if state == "crafting":
			_draw_progress_bar(s)
		elif state == "ready":
			Style.fill_ellipse(self, Vector2(0.0, -s * 0.20), Vector2(s * 0.34, s * 0.26), Color(1.0, 0.86, 0.42, 0.30))
			_draw_chair(Vector2(0.0, -s * 0.16), 0.72)
			_draw_check_badge(s)
		return
	# Legs.
	for lx in [-0.32, 0.22]:
		var leg := Rect2(s * lx, s * 0.06, s * 0.10, s * 0.32)
		Style.gradient_round_rect(self, leg.grow(line * 0.5), s * 0.04, outline, outline, 4)
		Style.gradient_round_rect(self, leg, s * 0.04, Color("#a5713f"), Color("#70461f"), 4)
	# Lower stretcher.
	var stretcher := Rect2(-s * 0.28, s * 0.26, s * 0.56, s * 0.055)
	Style.gradient_round_rect(self, stretcher.grow(line * 0.35), s * 0.03, outline, outline, 4)
	Style.gradient_round_rect(self, stretcher, s * 0.03, Color("#b98755"), Color("#84552a"), 4)
	# Tabletop.
	var top := Rect2(-s * 0.44, -s * 0.14, s * 0.88, s * 0.19)
	Style.gradient_round_rect(self, top.grow(line * 0.5), s * 0.08, outline, outline, 6)
	Style.gradient_round_rect(self, top, s * 0.08, Color("#e8bb84"), Color("#b17b45"), 6)
	draw_line(Vector2(-s * 0.34, -s * 0.02), Vector2(s * 0.34, -s * 0.02), Color(0.42, 0.25, 0.10, 0.28), 2.4, true)
	# Front apron.
	var apron := Rect2(-s * 0.38, s * 0.05, s * 0.76, s * 0.08)
	Style.gradient_round_rect(self, apron.grow(line * 0.35), s * 0.03, outline, outline, 4)
	Style.gradient_round_rect(self, apron, s * 0.03, Color("#c8955d"), Color("#8f5c2f"), 4)
	# Small wrench hanging on the apron.
	draw_line(Vector2(-s * 0.26, s * 0.07), Vector2(-s * 0.20, s * 0.14), Color("#d8e1ec"), maxf(2.2, s * 0.03), true)
	draw_circle(Vector2(-s * 0.27, s * 0.065), s * 0.045, Color("#d8e1ec"))
	# Vise on the right edge of the tabletop.
	var vise := Rect2(s * 0.32, -s * 0.06, s * 0.12, s * 0.10)
	Style.gradient_round_rect(self, vise.grow(line * 0.35), s * 0.03, outline, outline, 4)
	Style.gradient_round_rect(self, vise, s * 0.03, Color("#9fb0c2"), Color("#5c6b7c"), 4)
	if state == "crafting":
		# Wood piece being shaped on the tabletop.
		var board := Rect2(-s * 0.24, -s * 0.16, s * 0.44, s * 0.10)
		Style.gradient_round_rect(self, board.grow(2.0), s * 0.03, outline, outline, 4)
		Style.gradient_round_rect(self, board, s * 0.03, Color("#f0cd98"), Color("#c38f54"), 4)
		draw_line(Vector2(-s * 0.14, -s * 0.11), Vector2(s * 0.14, -s * 0.11), Color(0.48, 0.30, 0.14, 0.4), 2.0, true)
		# Sawdust specks.
		for p in [Vector2(-0.30, -0.10), Vector2(0.22, -0.12), Vector2(0.12, -0.20)]:
			draw_circle(Vector2(s * p.x, s * p.y), maxf(1.6, s * 0.022), Color(1.0, 0.92, 0.72, 0.75))
		_draw_progress_bar(s)
	elif state == "ready":
		# Warm glow around the finished chair.
		Style.fill_ellipse(self, Vector2(0.0, -s * 0.20), Vector2(s * 0.34, s * 0.26), Color(1.0, 0.86, 0.42, 0.30))
		_draw_chair(Vector2(0.0, -s * 0.16), 0.72)
		_draw_check_badge(s)


func _draw_progress_bar(s: float) -> void:
	# Craft progress bar under the bench.
	var bar := Rect2(-s * 0.38, s * 0.42, s * 0.76, 9.0)
	Style.gradient_round_rect(self, bar.grow(2.0), 4.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, bar, 4.0, Color("#3d3a30"), Color("#27241c"), 4)
	var fill := Rect2(bar.position.x + 2.0, bar.position.y + 2.0, (bar.size.x - 4.0) * progress, bar.size.y - 4.0)
	if fill.size.x > 1.0:
		Style.gradient_round_rect(self, fill, 3.0, Color("#ffb057"), Color("#e86a24"), 4)


func _draw_check_badge(s: float) -> void:
	# Check badge.
	var outline := Style.OUTLINE_DEEP
	var badge := Vector2(s * 0.34, -s * 0.34)
	draw_circle(badge, s * 0.14, outline)
	draw_circle(badge, s * 0.11, Color("#4fbf68"))
	draw_polyline(PackedVector2Array([
		badge + Vector2(-s * 0.05, 0.0), badge + Vector2(-s * 0.012, s * 0.045), badge + Vector2(s * 0.06, -s * 0.05),
	]), Color("#ffffff"), maxf(2.2, s * 0.03), true)


func _draw_chair(center: Vector2, scale_f: float) -> void:
	var s := size * scale_f
	var outline := Style.OUTLINE_DEEP
	var line := maxf(2.4, s * 0.045)
	# Backrest.
	var back := Rect2(center.x - s * 0.26, center.y - s * 0.30, s * 0.16, s * 0.42)
	Style.gradient_round_rect(self, back.grow(line * 0.4), s * 0.05, outline, outline, 4)
	Style.gradient_round_rect(self, back, s * 0.05, Color("#e0a468"), Color("#a76d36"), 4)
	# Seat.
	var seat := Rect2(center.x - s * 0.28, center.y - s * 0.02, s * 0.56, s * 0.13)
	Style.gradient_round_rect(self, seat.grow(line * 0.4), s * 0.05, outline, outline, 4)
	Style.gradient_round_rect(self, seat, s * 0.05, Color("#eab47c"), Color("#b4763d"), 4)
	# Legs.
	for lx in [-0.24, 0.16]:
		var leg := Rect2(center.x + s * lx, center.y + s * 0.08, s * 0.08, s * 0.22)
		Style.gradient_round_rect(self, leg.grow(line * 0.35), s * 0.03, outline, outline, 4)
		Style.gradient_round_rect(self, leg, s * 0.03, Color("#c98f59"), Color("#8a562b"), 4)
	# Seat highlight.
	draw_line(Vector2(center.x - s * 0.20, center.y + s * 0.02), Vector2(center.x + s * 0.20, center.y + s * 0.02), Color(1, 1, 1, 0.28), 2.4, true)
