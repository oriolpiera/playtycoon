class_name BakeryBreadView
extends Node2D
## Vector-drawn golden bread loaf displayed on the bakery counter baskets.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/bakery/bakery_art.gd")

var bread_size := 34.0


func setup(p_size: float) -> void:
	bread_size = p_size
	queue_redraw()


func appear() -> void:
	scale = Vector2(0.2, 0.2)
	var tw := create_tween()
	tw.tween_property(self, "scale", Vector2(1.18, 1.18), 0.10).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(self, "scale", Vector2.ONE, 0.08)


func _draw() -> void:
	var s := bread_size
	var line := maxf(2.4, s * 0.075)
	# Shadow.
	Style.fill_ellipse(self, Vector2(0.0, s * 0.30), Vector2(s * 0.48, s * 0.14), Color(0.14, 0.08, 0.04, 0.28))
	var bread_art := Art.texture("bakery_bread")
	if bread_art != null:
		Art.draw_bottom_centered(self, bread_art, Vector2(0.0, s * 0.30), s * 0.66)
		return
	# Loaf body.
	var loaf := Rect2(-s * 0.46, -s * 0.26, s * 0.92, s * 0.56)
	Style.gradient_round_rect(self, loaf.grow(line * 0.5), s * 0.28, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 8)
	Style.gradient_round_rect(self, loaf, s * 0.28, Color("#ffd98a"), Color("#d28a36"), 8)
	# Top highlight.
	Style.fill_ellipse(self, Vector2(-s * 0.16, -s * 0.16), Vector2(s * 0.22, s * 0.09), Color(1, 1, 1, 0.35))
	# Scoring lines.
	for sx in [-0.20, 0.0, 0.20]:
		draw_line(Vector2(s * sx - s * 0.05, -s * 0.10), Vector2(s * sx + s * 0.05, s * 0.14), Color("#a8621f"), maxf(2.0, s * 0.07), true)
