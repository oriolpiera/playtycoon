class_name PizzeriaPizzaView
extends Node2D
## Vector-drawn pizza resting on the pass: crust, sauce, cheese and pepperoni.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/pizzeria/pizzeria_art.gd")

var pizza_size := 46.0


func setup(p_size: float) -> void:
	pizza_size = p_size
	queue_redraw()


func _draw() -> void:
	var s := pizza_size
	# Ground shadow.
	Style.fill_ellipse(self, Vector2(0.0, s * 0.42), Vector2(s * 0.36, s * 0.09), Color(0.02, 0.02, 0.10, 0.26))
	var art := Art.texture("pizzeria_pizza")
	if art != null:
		Art.draw_centered(self, art, Vector2(0.0, 0.0), s * 1.04)
		return
	# Crust.
	var c := Vector2(0.0, 0.0)
	draw_circle(c, s * 0.50, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, c, s * 0.45, Color("#f2c26d"), Color("#c88a3a"))
	# Sauce ring.
	Style.fill_ellipse(self, c, Vector2(s * 0.35, s * 0.33), Color("#d9432e"))
	# Cheese.
	Style.gradient_circle(self, c + Vector2(0.0, -s * 0.01), s * 0.28, Color("#ffe07a"), Color("#f2b63c"))
	# Pepperoni.
	for p in [Vector2(-0.13, -0.08), Vector2(0.12, -0.12), Vector2(0.10, 0.12), Vector2(-0.10, 0.12)]:
		draw_circle(c + Vector2(s * p.x, s * p.y), s * 0.065, Color("#d2372b"))
		draw_circle(c + Vector2(s * p.x, s * p.y) + Vector2(-s * 0.015, -s * 0.015), s * 0.025, Color("#f07a65"))
	# Highlight.
	Style.fill_ellipse(self, c + Vector2(-s * 0.15, -s * 0.20), Vector2(s * 0.12, s * 0.06), Color(1, 1, 1, 0.45))
