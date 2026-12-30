class_name BakeryDoughView
extends Node2D
## Vector-drawn proofing tray with an empty spot, a rising dough ball while
## proofing (growing with progress) or a puffed, ready-to-bake dough ball.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/bakery/bakery_art.gd")

var tray_size := 72.0
var state := "empty"
var progress := 0.0


func setup(p_size: float) -> void:
	tray_size = p_size
	queue_redraw()


func set_state(p_state: String, p_progress: float) -> void:
	state = p_state
	progress = clampf(p_progress, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var s := tray_size
	var line := maxf(3.0, s * 0.05)
	# Ground shadow.
	Style.fill_ellipse(self, Vector2(0.0, s * 0.38), Vector2(s * 0.46, s * 0.13), Color(0.18, 0.10, 0.04, 0.26))
	var tray_art := Art.texture("bakery_dough_tray")
	if tray_art != null:
		Art.draw_bottom_centered(self, tray_art, Vector2(0.0, s * 0.38), s * 0.72)
	else:
		# Wooden proofing tray / board.
		var tray := Rect2(-s * 0.44, -s * 0.18, s * 0.88, s * 0.56)
		Style.gradient_round_rect(self, tray.grow(line * 0.5), s * 0.12, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 6)
		Style.gradient_round_rect(self, tray, s * 0.12, Color("#e2b47b"), Color("#b47c46"), 6)
		Style.gradient_round_rect(self, Rect2(-s * 0.38, -s * 0.12, s * 0.76, s * 0.44), s * 0.09, Color("#fff1d6"), Color("#e8cfa5"), 6)
		draw_line(Vector2(-s * 0.32, s * 0.24), Vector2(s * 0.32, s * 0.24), Color(0.45, 0.28, 0.14, 0.35), 2.5, true)
	if state == "empty":
		# Flour dust ring showing the empty spot.
		draw_arc(Vector2(0.0, s * 0.03), s * 0.24, 0.0, TAU, 20, Color(0.62, 0.45, 0.28, 0.35), 3.0, true)
		for p in [Vector2(-0.20, 0.08), Vector2(0.16, -0.04), Vector2(0.06, 0.16)]:
			draw_circle(Vector2(s * p.x, s * p.y), s * 0.025, Color(1, 1, 1, 0.55))
		return
	if state == "proofing":
		var rise := lerpf(0.48, 0.78, progress)
		var r := s * 0.26 * rise
		var dc := Vector2(0.0, s * 0.04 - r * 0.35)
		draw_circle(dc, r + line, Style.OUTLINE_DEEP)
		Style.gradient_circle(self, dc, r, Color("#f7dfb4"), Color("#d8ab6c"))
		Style.fill_ellipse(self, dc + Vector2(-r * 0.32, -r * 0.35), Vector2(r * 0.32, r * 0.18), Color(1, 1, 1, 0.45))
		# Little air bubbles as it proofs.
		if progress > 0.35:
			draw_circle(dc + Vector2(r * 0.28, -r * 0.10), maxf(1.6, s * 0.025), Color(0.72, 0.48, 0.24, 0.55))
		if progress > 0.68:
			draw_circle(dc + Vector2(-r * 0.15, r * 0.25), maxf(1.6, s * 0.022), Color(0.72, 0.48, 0.24, 0.5))
		# Proofing progress bar under the tray.
		var bar := Rect2(-s * 0.34, s * 0.38, s * 0.68, 8.0)
		Style.gradient_round_rect(self, bar.grow(2.0), 4.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, bar, 4.0, Color("#3d3a55"), Color("#25233b"), 4)
		var fill := Rect2(bar.position.x + 2.0, bar.position.y + 2.0, (bar.size.x - 4.0) * progress, bar.size.y - 4.0)
		if fill.size.x > 1.0:
			Style.gradient_round_rect(self, fill, 3.0, Color("#ffe27a"), Color("#e8a318"), 4)
		return
	# Proofed: puffed, ready dough ball with a glow and check badge.
	var pr := s * 0.32
	var pc := Vector2(0.0, s * 0.03 - pr * 0.30)
	draw_circle(pc, pr + s * 0.12, Color(1.0, 0.88, 0.45, 0.22))
	draw_circle(pc, pr + line, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, pc, pr, Color("#fff0c9"), Color("#e6b97a"))
	Style.fill_ellipse(self, pc + Vector2(-pr * 0.32, -pr * 0.35), Vector2(pr * 0.34, pr * 0.18), Color(1, 1, 1, 0.55))
	draw_circle(pc + Vector2(pr * 0.35, pr * 0.05), maxf(1.8, s * 0.03), Color(0.72, 0.48, 0.24, 0.45))
	var badge := Vector2(s * 0.34, -s * 0.26)
	draw_circle(badge, s * 0.16, Style.OUTLINE_DEEP)
	draw_circle(badge, s * 0.125, Color("#4fbf68"))
	draw_polyline(PackedVector2Array([
		badge + Vector2(-s * 0.06, 0.0), badge + Vector2(-s * 0.015, s * 0.05), badge + Vector2(s * 0.07, -s * 0.055),
	]), Color("#ffffff"), maxf(2.4, s * 0.035), true)
