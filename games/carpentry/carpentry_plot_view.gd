class_name CarpentryPlotView
extends Node2D
## Vector-drawn timber plot: a stump with a regrowing sapling; when ripe the
## plot glows and a cut log waits to be harvested.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/carpentry/carpentry_art.gd")

var size := 90.0
var ripe := true
var progress := 1.0


func setup(p_size: float) -> void:
	size = p_size
	queue_redraw()


func set_state(p_ready: bool, p_progress: float) -> void:
	var changed := ripe != p_ready or absf(progress - p_progress) > 0.01
	ripe = p_ready
	progress = clampf(p_progress, 0.0, 1.0)
	if changed:
		queue_redraw()


func _draw() -> void:
	var s := size
	var line := maxf(3.0, s * 0.045)
	var outline := Style.OUTLINE_DEEP
	# Soft earth patch.
	Style.fill_ellipse(self, Vector2(0.0, s * 0.34), Vector2(s * 0.48, s * 0.16), Color(0.24, 0.14, 0.06, 0.22))
	Style.fill_ellipse(self, Vector2(0.0, s * 0.31), Vector2(s * 0.44, s * 0.13), Color("#7a5a3a") if ripe else Color("#6f5238"))
	# Grass tufts around the patch.
	for gx in [-0.38, 0.36]:
		draw_line(Vector2(s * gx, s * 0.30), Vector2(s * (gx - 0.05), s * 0.18), Color("#5fa34c"), maxf(2.2, s * 0.03), true)
		draw_line(Vector2(s * gx, s * 0.30), Vector2(s * (gx + 0.06), s * 0.20), Color("#78c261"), maxf(2.2, s * 0.03), true)
	if ripe:
		# Warm ready glow.
		Style.fill_ellipse(self, Vector2(0.0, s * 0.02), Vector2(s * 0.46, s * 0.40), Color(1.0, 0.86, 0.42, 0.24))
	var art := Art.texture("carpentry_timber_ripe") if ripe else Art.texture("carpentry_timber_grow")
	if art != null:
		if ripe:
			Art.draw_bottom_centered(self, art, Vector2(0.0, s * 0.42), s * 0.96)
		else:
			var grow_f := clampf(progress, 0.25, 1.0)
			Art.draw_bottom_centered(self, art, Vector2(0.0, s * 0.34), s * 0.92 * grow_f)
			_draw_progress_bar(s)
		return
	# Stump body.
	var body := Rect2(-s * 0.30, -s * 0.06, s * 0.60, s * 0.36)
	Style.gradient_round_rect(self, body.grow(line * 0.5), s * 0.10, outline, outline, 6)
	Style.gradient_round_rect(self, body, s * 0.10, Color("#b97c48"), Color("#7f4e26"), 6)
	# Stump top and growth rings.
	var top_c := Vector2(0.0, -s * 0.06)
	Style.fill_ellipse(self, top_c, Vector2(s * 0.32, s * 0.13), outline)
	Style.gradient_circle(self, top_c, s * 0.28, Color("#e7b77f"), Color("#c08650"))
	Style.fill_ellipse(self, top_c, Vector2(s * 0.18, s * 0.07), Color(0.55, 0.34, 0.16, 0.5))
	Style.fill_ellipse(self, top_c, Vector2(s * 0.09, s * 0.035), Color(0.78, 0.54, 0.28, 0.65))
	# Bark strokes.
	draw_line(Vector2(-s * 0.16, s * 0.08), Vector2(-s * 0.15, s * 0.25), Color(0.30, 0.17, 0.07, 0.45), 2.4, true)
	draw_line(Vector2(s * 0.12, s * 0.06), Vector2(s * 0.13, s * 0.24), Color(0.30, 0.17, 0.07, 0.45), 2.4, true)
	# Sapling sprout grows with regrowth progress.
	var grow := clampf(progress, 0.15, 1.0)
	var stem_top := Vector2(s * 0.02, -s * 0.06 - s * 0.42 * grow)
	draw_line(Vector2(0.0, -s * 0.08), stem_top, Color("#3e7f3a"), maxf(2.4, s * 0.035 * grow + 1.0), true)
	var leaf_len := s * 0.22 * grow
	for side in [-1.0, 1.0]:
		var tip := stem_top + Vector2(side * leaf_len, -s * 0.04 * grow)
		Style.fill_ellipse(self, tip, Vector2(s * 0.13 * grow, s * 0.065 * grow), Color("#5fb04d"))
		Style.fill_ellipse(self, tip + Vector2(-side * s * 0.02, -s * 0.015 * grow), Vector2(s * 0.075 * grow, s * 0.032 * grow), Color("#8bd86e"))
	if ripe:
		# Cut log resting beside the stump.
		var log_rect := Rect2(-s * 0.42, s * 0.02, s * 0.34, s * 0.17)
		Style.gradient_round_rect(self, log_rect.grow(line * 0.45), s * 0.08, outline, outline, 4)
		Style.gradient_round_rect(self, log_rect, s * 0.08, Color("#d59a5c"), Color("#9c642f"), 4)
		var end_c := Vector2(log_rect.position.x + s * 0.05, log_rect.position.y + s * 0.085)
		draw_circle(end_c, s * 0.085 + line * 0.4, outline)
		Style.gradient_circle(self, end_c, s * 0.085, Color("#f0c88e"), Color("#cf9556"))
		draw_arc(end_c, s * 0.045, 0.0, TAU, 12, Color(0.55, 0.34, 0.16, 0.6), 2.0, true)
	else:
		_draw_progress_bar(s)


func _draw_progress_bar(s: float) -> void:
	# Regrow progress bar under the plot.
	var bar := Rect2(-s * 0.36, s * 0.43, s * 0.72, 9.0)
	Style.gradient_round_rect(self, bar.grow(2.0), 4.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, bar, 4.0, Color("#3d3a30"), Color("#27241c"), 4)
	var fill := Rect2(bar.position.x + 2.0, bar.position.y + 2.0, (bar.size.x - 4.0) * progress, bar.size.y - 4.0)
	if fill.size.x > 1.0:
		Style.gradient_round_rect(self, fill, 3.0, Color("#9fe07a"), Color("#4f9a4a"), 4)
