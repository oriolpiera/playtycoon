class_name CafeteriaCupView
extends Node2D
## Vector-drawn coffee cup on a saucer resting on the pickup bar.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/cafeteria/cafeteria_art.gd")

var cup_size := 44.0


func setup(p_size: float) -> void:
	cup_size = p_size
	queue_redraw()


func _draw() -> void:
	var s := cup_size
	# Ground shadow.
	Style.fill_ellipse(self, Vector2(0.0, s * 0.40), Vector2(s * 0.38, s * 0.09), Color(0.02, 0.02, 0.10, 0.26))
	var art := Art.texture("cup")
	if art != null:
		Art.draw_centered(self, art, Vector2(0.0, 0.0), s * 1.0)
		return
	# Saucer.
	var sc := Vector2(0.0, s * 0.24)
	Style.fill_ellipse(self, sc, Vector2(s * 0.44, s * 0.14), Style.OUTLINE_DEEP)
	Style.fill_ellipse(self, sc, Vector2(s * 0.39, s * 0.10), Color("#fffdf6"))
	Style.fill_ellipse(self, sc + Vector2(0.0, s * 0.01), Vector2(s * 0.28, s * 0.065), Color("#e3d6bd"))
	# Handle.
	draw_arc(Vector2(s * 0.26, s * 0.02), s * 0.15, -PI * 0.5, PI * 0.5, 12, Style.OUTLINE_DEEP, s * 0.11, true)
	draw_arc(Vector2(s * 0.26, s * 0.02), s * 0.15, -PI * 0.5, PI * 0.5, 12, Color("#fffdf6"), s * 0.06, true)
	# Cup body.
	var body := Rect2(-s * 0.26, -s * 0.14, s * 0.52, s * 0.38)
	Style.gradient_round_rect(self, body.grow(2.5), s * 0.12, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 6)
	Style.gradient_round_rect(self, body, s * 0.12, Color("#ffffff"), Color("#e0d5c0"), 6)
	# Coffee surface.
	Style.fill_ellipse(self, Vector2(0.0, -s * 0.10), Vector2(s * 0.22, s * 0.075), Style.OUTLINE_DEEP)
	Style.fill_ellipse(self, Vector2(0.0, -s * 0.10), Vector2(s * 0.18, s * 0.055), Color("#8a4b26"))
	Style.fill_ellipse(self, Vector2(-s * 0.04, -s * 0.11), Vector2(s * 0.08, s * 0.025), Color("#c47a45"))
	# Steam curls.
	for i in 2:
		var sx := -s * 0.08 + float(i) * s * 0.16
		var pts := PackedVector2Array([
			Vector2(sx, -s * 0.22), Vector2(sx - s * 0.06, -s * 0.32),
			Vector2(sx + s * 0.05, -s * 0.41), Vector2(sx - s * 0.02, -s * 0.50),
		])
		draw_polyline(pts, Color(1, 1, 1, 0.55), maxf(2.0, s * 0.035), true)
	# Highlight.
	Style.fill_ellipse(self, Vector2(s * 0.12, s * 0.08), Vector2(s * 0.045, s * 0.09), Color(1, 1, 1, 0.45))
