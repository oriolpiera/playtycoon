class_name FarmEggView
extends Node2D
## Vector-drawn glossy egg used on the coop ground and in the tray.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/farm/farm_art.gd")

var egg_size := 42.0
var glow := false


func setup(p_size: float) -> void:
	egg_size = p_size
	queue_redraw()


func set_glow(value: bool) -> void:
	if glow == value:
		return
	glow = value
	queue_redraw()


func _draw() -> void:
	var s := egg_size
	# Ground shadow.
	Style.fill_ellipse(self, Vector2(0.0, s * 0.46), Vector2(s * 0.32, s * 0.09), Color(0.02, 0.02, 0.10, 0.26))
	if glow:
		Style.fill_ellipse(self, Vector2(0.0, 0.0), Vector2(s * 0.60, s * 0.72), Color(1.0, 0.88, 0.42, 0.30))
	var art := Art.texture("egg")
	if art != null:
		Art.draw_centered(self, art, Vector2.ZERO, s * 0.96)
		return

	var segs := 28
	var pts := PackedVector2Array()
	var outline_pts := PackedVector2Array()
	for i in segs:
		var ang := TAU * float(i) / float(segs)
		var sx := cos(ang)
		var sy := sin(ang)
		var taper := 1.0 - 0.16 * maxf(0.0, -sy)
		var p := Vector2(sx * s * 0.36 * taper, sy * s * 0.46)
		pts.append(p)
		outline_pts.append(p * 1.13)
	draw_colored_polygon(outline_pts, Style.OUTLINE_DEEP)
	Style.gradient_polygon(self, pts, Color("#fffdf4"), Color("#e2d5ba"))
	Style.fill_ellipse(self, Vector2(-s * 0.11, -s * 0.17), Vector2(s * 0.085, s * 0.14), Color(1, 1, 1, 0.85))
	Style.fill_ellipse(self, Vector2(s * 0.08, s * 0.16), Vector2(s * 0.05, s * 0.09), Color(1, 1, 1, 0.28))
