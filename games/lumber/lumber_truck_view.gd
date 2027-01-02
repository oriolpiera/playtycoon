class_name LumberTruckView
extends Node2D
## Vector-drawn timber truck for the loading dock queue: flatbed with a cab,
## wheels, a plank-demand bubble while waiting, and a plank stack once loaded.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/lumber/lumber_art.gd")

const CAB_COLORS := [Color("#ff7a59"), Color("#4aa3ff"), Color("#56c271"), Color("#ffb02e"), Color("#b07cff"), Color("#ff5d8f")]

var cab_color := Color("#ff7a59")
var waiting := false
var has_planks := false


func setup(seed_value: int) -> void:
	cab_color = CAB_COLORS[posmod(seed_value * 5 + 1, CAB_COLORS.size())]
	queue_redraw()


func set_waiting(value: bool) -> void:
	if waiting == value:
		return
	waiting = value
	queue_redraw()


func set_has_planks(value: bool) -> void:
	if has_planks == value:
		return
	has_planks = value
	queue_redraw()


func _draw() -> void:
	var outline := Style.OUTLINE_DEEP
	# Shadow.
	Style.fill_ellipse(self, Vector2(0.0, 24.0), Vector2(62.0, 12.0), Color(0.02, 0.02, 0.10, 0.28))
	var truck_tex := Art.texture("lumber_truck")
	if truck_tex != null:
		Art.draw_bottom_centered(self, truck_tex, Vector2(0.0, 28.0), 98.0)
		if waiting and not has_planks:
			_draw_demand_bubble(Vector2(-8.0, -72.0))
		return
	# Flatbed frame.
	var bed := Rect2(-58.0, -12.0, 92.0, 22.0)
	Style.gradient_round_rect(self, bed.grow(3.0), 7.0, outline, outline, 4)
	Style.gradient_round_rect(self, bed, 7.0, Color("#7d8ca8"), Color("#4a5670"), 4)
	# Planks on the bed.
	if has_planks:
		for i in 4:
			var py := -18.0 - float(i) * 6.0
			var plank := Rect2(-54.0, py, 84.0, 5.0)
			Style.gradient_round_rect(self, plank.grow(1.6), 2.0, outline, outline, 3)
			Style.gradient_round_rect(self, plank, 2.0, Color("#f6d39d"), Color("#c99255"), 3)
	# Cab.
	var cab := Rect2(34.0, -28.0, 34.0, 38.0)
	Style.gradient_round_rect(self, cab.grow(3.0), 9.0, outline, outline, 5)
	Style.gradient_round_rect(self, cab, 9.0, cab_color.lightened(0.16), cab_color.darkened(0.16), 5)
	var window := Rect2(41.0, -23.0, 18.0, 13.0)
	Style.gradient_round_rect(self, window.grow(2.0), 4.0, outline, outline, 3)
	Style.gradient_round_rect(self, window, 4.0, Color("#d8f2ff"), Color("#79b6e0"), 3)
	# Wheels.
	for wx in [-40.0, 26.0]:
		draw_circle(Vector2(wx, 14.0), 13.0, outline)
		Style.gradient_circle(self, Vector2(wx, 14.0), 9.0, Color("#9aa7bd"), Color("#586377"))
		draw_circle(Vector2(wx, 14.0), 3.6, Color("#e6edf6"))
	# Demand bubble while waiting.
	if waiting and not has_planks:
		_draw_demand_bubble(Vector2(-8.0, -72.0))


func _draw_demand_bubble(bc: Vector2) -> void:
	var bubble := Rect2(bc.x - 26.0, bc.y - 22.0, 52.0, 44.0)
	Style.gradient_round_rect(self, Rect2(bubble.position + Vector2(0.0, 4.0), bubble.size), 15.0, Color(0.02, 0.02, 0.10, 0.30), Color(0.02, 0.02, 0.10, 0.18), 6)
	Style.gradient_round_rect(self, bubble, 15.0, Color("#ffffff"), Color("#f3e3cc"), 6)
	Style.outline_round_rect(self, bubble, 15.0, Color("#6b3d20"), 3.5, 6)
	draw_colored_polygon(PackedVector2Array([
		bc + Vector2(-8.0, 22.0), bc + Vector2(2.0, 34.0), bc + Vector2(10.0, 22.0),
	]), Color("#6b3d20"))
	draw_colored_polygon(PackedVector2Array([
		bc + Vector2(-5.0, 20.0), bc + Vector2(2.0, 29.0), bc + Vector2(7.0, 20.0),
	]), Color("#fff8ef"))
	# Table icon (trucks now buy tables from the dock).
	var tabletop := Rect2(bc.x - 16.0, bc.y - 8.0, 32.0, 6.0)
	Style.gradient_round_rect(self, tabletop.grow(2.0), 2.5, Color("#6b3d20"), Color("#6b3d20"), 3)
	Style.gradient_round_rect(self, tabletop, 2.5, Color("#f6d39d"), Color("#c99255"), 3)
	for lx in [-12.0, 7.0]:
		var leg := Rect2(bc.x + lx, bc.y - 2.0, 5.0, 10.0)
		Style.gradient_round_rect(self, leg.grow(1.8), 2.0, Color("#6b3d20"), Color("#6b3d20"), 3)
		Style.gradient_round_rect(self, leg, 2.0, Color("#d9a15f"), Color("#a56e36"), 3)
