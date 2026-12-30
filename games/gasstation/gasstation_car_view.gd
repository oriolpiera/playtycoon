class_name GasstationCarView
extends Node2D
## Vector-drawn side-profile car for the fuel queue and pump bays. Faces left.
## While filling it shows a fuel gauge and pump bubbles; once the tank is full
## it shows a golden PAY coin bubble until the driver pays and leaves.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/gasstation/gasstation_art.gd")

const BODY_TOP := [
	"#ff6b6b", "#4d9bf5", "#5cc98a", "#f5b83d", "#a477f2", "#43c7c7", "#ff9760",
]
const BODY_BOTTOM := [
	"#c83c47", "#2766b8", "#2f9660", "#c28518", "#6f48bd", "#258b92", "#c96531",
]

var body_top := Color("#ff6b6b")
var body_bottom := Color("#c83c47")
var fuel_progress := 0.0
var filling := false
var full := false
var seed_value := 0


func setup(p_seed: int) -> void:
	seed_value = p_seed
	body_top = Color(BODY_TOP[posmod(p_seed * 5 + 2, BODY_TOP.size())])
	body_bottom = Color(BODY_BOTTOM[posmod(p_seed * 5 + 2, BODY_BOTTOM.size())])
	fuel_progress = 0.0
	filling = false
	full = false
	queue_redraw()


func set_fuel(progress: float, is_filling: bool) -> void:
	var p := clampf(progress, 0.0, 1.0)
	if is_equal_approx(fuel_progress, p) and filling == is_filling:
		return
	fuel_progress = p
	filling = is_filling
	queue_redraw()


func set_full(value: bool) -> void:
	if full == value:
		return
	full = value
	if full:
		fuel_progress = 1.0
		filling = false
	queue_redraw()


func _draw() -> void:
	var outline := Style.OUTLINE_DEEP
	# Shadow.
	Style.fill_ellipse(self, Vector2(0.0, 34.0), Vector2(66.0, 12.0), Color(0.02, 0.02, 0.10, 0.24))
	var car_art := Art.texture("gas_car")
	if car_art != null:
		Art.draw_bottom_centered(self, car_art, Vector2(0.0, 39.0), 110.0)
		_draw_fuel_and_pay()
		return
	# Wheels.
	for wx in [-38.0, 38.0]:
		draw_circle(Vector2(wx, 22.0), 17.0, outline)
		draw_circle(Vector2(wx, 22.0), 11.0, Color("#cfd8e6"))
		draw_circle(Vector2(wx, 22.0), 5.0, Color("#8b98ad"))
	# Lower body.
	var body := Rect2(-64.0, -10.0, 128.0, 38.0)
	Style.gradient_round_rect(self, body.grow(3.0), 14.0, outline, outline, 6)
	Style.gradient_round_rect(self, body, 14.0, body_top, body_bottom, 6)
	# Cabin / roof.
	var cabin := PackedVector2Array([
		Vector2(-34.0, -10.0), Vector2(-22.0, -38.0), Vector2(22.0, -38.0),
		Vector2(42.0, -10.0),
	])
	Style.gradient_polygon(self, cabin, body_top.lightened(0.16), body_bottom.darkened(0.10))
	var cabin_closed := PackedVector2Array([
		Vector2(-34.0, -10.0), Vector2(-22.0, -38.0), Vector2(22.0, -38.0),
		Vector2(42.0, -10.0), Vector2(-34.0, -10.0),
	])
	draw_polyline(cabin_closed, outline, 5.0, true)
	# Windows.
	var front_win := PackedVector2Array([
		Vector2(-24.0, -13.0), Vector2(-16.0, -32.0), Vector2(-2.0, -32.0),
		Vector2(-2.0, -13.0),
	])
	var back_win := PackedVector2Array([
		Vector2(4.0, -32.0), Vector2(17.0, -32.0), Vector2(29.0, -13.0),
		Vector2(4.0, -13.0),
	])
	draw_colored_polygon(front_win, Color("#bfe6ff"))
	draw_colored_polygon(back_win, Color("#9fd3f5"))
	draw_polyline(PackedVector2Array([front_win[0], front_win[1], front_win[2], front_win[3], front_win[0]]), Color(0.05, 0.08, 0.20, 0.35), 2.0, true)
	draw_polyline(PackedVector2Array([back_win[0], back_win[1], back_win[2], back_win[3], back_win[0]]), Color(0.05, 0.08, 0.20, 0.35), 2.0, true)
	# Driver silhouette in the front window.
	draw_circle(Vector2(-13.0, -22.0), 5.5, Color(0.13, 0.17, 0.30, 0.55))
	# Side stripe / shine.
	draw_line(Vector2(-56.0, 10.0), Vector2(58.0, 10.0), Color(1, 1, 1, 0.35), 4.0, true)
	draw_line(Vector2(-50.0, -4.0), Vector2(46.0, -4.0), Color(1, 1, 1, 0.20), 3.0, true)
	# Fuel door on the rear quarter.
	var fuel_door := Rect2(44.0, -4.0, 12.0, 12.0)
	Style.gradient_round_rect(self, fuel_door.grow(1.5), 3.0, outline, outline, 4)
	Style.gradient_round_rect(self, fuel_door, 3.0, Color("#d7e2ee"), Color("#9fb2c8"), 4)
	# Headlight and taillight.
	draw_circle(Vector2(-60.0, 5.0), 6.5, outline)
	draw_circle(Vector2(-60.0, 5.0), 4.5, Color("#ffe27a"))
	draw_circle(Vector2(61.0, 5.0), 5.5, outline)
	draw_circle(Vector2(61.0, 5.0), 3.6, Color("#ff5b5b"))
	_draw_fuel_and_pay()


func _draw_fuel_and_pay() -> void:
	var outline := Style.OUTLINE_DEEP
	# Fuel drops while filling.
	if filling and fuel_progress > 0.0:
		for i in 3:
			var t := fmod(fuel_progress + float(i) * 0.3, 1.0)
			var drop_c := Vector2(58.0 + float(i) * 6.0, 14.0 - t * 20.0)
			var drop := PackedVector2Array([
				drop_c + Vector2(0.0, -7.0), drop_c + Vector2(4.5, 2.0),
				drop_c + Vector2(0.0, 6.0), drop_c + Vector2(-4.5, 2.0),
			])
			draw_colored_polygon(drop, Color(0.55, 0.88, 1.0, 0.85 - t * 0.4))
	# Gauge bar under the car while filling / full.
	if filling or full:
		var bar := Rect2(-46.0, 38.0, 92.0, 10.0)
		Style.gradient_round_rect(self, bar.grow(2.5), 5.0, outline, outline, 4)
		Style.gradient_round_rect(self, bar, 5.0, Color("#31455f"), Color("#1f2d42"), 4)
		var fill_w := maxf(0.0, (bar.size.x - 4.0) * clampf(fuel_progress, 0.0, 1.0))
		if fill_w > 1.0:
			Style.gradient_round_rect(self, Rect2(bar.position.x + 2.0, bar.position.y + 2.0, fill_w, bar.size.y - 4.0), 3.5, Color("#9ff3ff"), Color("#36b3e8"), 4)
	# PAY coin bubble once the tank is full.
	if full:
		var bc := Vector2(0.0, -70.0)
		draw_circle(bc + Vector2(0.0, 4.0), 17.0, Color(0.02, 0.02, 0.10, 0.28))
		draw_circle(bc, 18.0, outline)
		Style.gradient_circle(self, bc, 14.5, Color("#ffe27a"), Color("#e8a318"))
		draw_arc(bc, 8.5, 0.0, TAU, 18, Color("#b8780d"), 2.8, true)
		# Pointer tail toward the car.
		draw_colored_polygon(PackedVector2Array([
			Vector2(-6.0, -55.0), Vector2(6.0, -55.0), Vector2(0.0, -46.0),
		]), outline)
		Style.fill_ellipse(self, bc + Vector2(-4.0, -5.0), Vector2(4.0, 2.5), Color(1, 1, 1, 0.6))
