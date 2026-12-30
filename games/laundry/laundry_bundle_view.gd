class_name LaundryBundleView
extends Node2D
## Vector-drawn laundry item used on the counter display: dirty bag, wet
## bundle, dry bundle or neatly folded stack.

const Style := preload("res://scripts/ui/arcade_style.gd")

var kind := "folded"
var size_f := 34.0


func setup(p_kind: String, p_size: float = 34.0) -> void:
	kind = p_kind
	size_f = p_size
	queue_redraw()


func appear() -> void:
	modulate.a = 0.0
	scale = Vector2(0.4, 0.4)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", Vector2(1.10, 1.10), 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(self, "modulate:a", 1.0, 0.12)
	var tw2 := create_tween()
	tw2.tween_interval(0.14)
	tw2.tween_property(self, "scale", Vector2.ONE, 0.10)


func _draw() -> void:
	var s := size_f
	var line := maxf(2.4, s * 0.09)
	var outline := Style.OUTLINE_DEEP
	match kind:
		"dirty":
			# Tied dark laundry sack.
			Style.fill_ellipse(self, Vector2(0.0, s * 0.52), Vector2(s * 0.52, s * 0.14), Color(0.02, 0.02, 0.10, 0.25))
			var sack := Rect2(-s * 0.46, -s * 0.30, s * 0.92, s * 0.88)
			Style.gradient_round_rect(self, sack.grow(line), s * 0.26, outline, outline, 6)
			Style.gradient_round_rect(self, sack, s * 0.24, Color("#8b6a8f"), Color("#5b3f64"), 6)
			# Neck tie.
			var knot := Rect2(-s * 0.22, -s * 0.52, s * 0.44, s * 0.24)
			Style.gradient_round_rect(self, knot.grow(line * 0.8), s * 0.10, outline, outline, 4)
			Style.gradient_round_rect(self, knot, s * 0.10, Color("#b48ac0"), Color("#7a5587"), 4)
			draw_line(Vector2(-s * 0.2, -s * 0.34), Vector2(-s * 0.38, -s * 0.5), Color("#f2d27a"), line, true)
			draw_line(Vector2(s * 0.2, -s * 0.34), Vector2(s * 0.38, -s * 0.5), Color("#f2d27a"), line, true)
		"wet":
			# Dripping blue clean bundle.
			Style.fill_ellipse(self, Vector2(0.0, s * 0.52), Vector2(s * 0.5, s * 0.13), Color(0.02, 0.02, 0.10, 0.22))
			var body := Rect2(-s * 0.44, -s * 0.28, s * 0.88, s * 0.76)
			Style.gradient_round_rect(self, body.grow(line), s * 0.26, outline, outline, 6)
			Style.gradient_round_rect(self, body, s * 0.24, Color("#9fe0ff"), Color("#3f9fe0"), 6)
			Style.fill_ellipse(self, Vector2(-s * 0.12, -s * 0.02), Vector2(s * 0.2, s * 0.12), Color(1, 1, 1, 0.35))
			for dx in [-0.22, 0.06, 0.3]:
				var drop := Vector2(s * dx, s * 0.54)
				draw_circle(drop, s * 0.08 + line * 0.5, outline)
				draw_circle(drop, s * 0.08, Color("#7fd0ff"))
		"dry":
			# Fluffy dry cream bundle.
			Style.fill_ellipse(self, Vector2(0.0, s * 0.52), Vector2(s * 0.5, s * 0.13), Color(0.02, 0.02, 0.10, 0.22))
			var body2 := Rect2(-s * 0.44, -s * 0.3, s * 0.88, s * 0.78)
			Style.gradient_round_rect(self, body2.grow(line), s * 0.28, outline, outline, 6)
			Style.gradient_round_rect(self, body2, s * 0.26, Color("#fff4d4"), Color("#e2bd7e"), 6)
			draw_line(Vector2(-s * 0.26, s * 0.04), Vector2(s * 0.18, s * 0.04), Color(0.5, 0.36, 0.2, 0.3), line * 0.7, true)
			draw_line(Vector2(-s * 0.18, s * 0.22), Vector2(s * 0.28, s * 0.22), Color(0.5, 0.36, 0.2, 0.3), line * 0.7, true)
		_:
			# Folded stack with ribbon.
			Style.fill_ellipse(self, Vector2(0.0, s * 0.52), Vector2(s * 0.52, s * 0.14), Color(0.02, 0.02, 0.10, 0.25))
			for layer in 3:
				var w := s * (0.88 - float(layer) * 0.06)
				var rect := Rect2(-w * 0.5, s * (0.22 - float(layer) * 0.24), w, s * 0.22)
				Style.gradient_round_rect(self, rect.grow(line * 0.7), s * 0.08, outline, outline, 4)
				Style.gradient_round_rect(self, rect, s * 0.07,
					Color("#ffffff") if layer % 2 == 0 else Color("#dff3ff"),
					Color("#a7cbe8") if layer % 2 == 0 else Color("#8fb8dc"), 4)
			# Ribbon across the middle.
			var ribbon := Rect2(-s * 0.12, -s * 0.36, s * 0.24, s * 0.74)
			Style.gradient_round_rect(self, ribbon, s * 0.05, Color("#ffd45e"), Color("#e29a1c"), 4)
			Style.outline_round_rect(self, ribbon, s * 0.05, outline, line * 0.6, 4)
