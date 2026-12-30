extends Node2D
## Fixed HUD stat pills for Car Wash Tycoon (money / cars washed / bays + equip).
## Drawn on the UI canvas layer so the playfield camera does not move them.

const Style := preload("res://scripts/ui/arcade_style.gd")

const MONEY_PILL := Rect2(64.0, 288.0, 320.0, 84.0)
const CARS_PILL := Rect2(380.0, 288.0, 296.0, 84.0)
const FACILITY_PILL := Rect2(692.0, 288.0, 324.0, 84.0)


func _draw() -> void:
	for pill in [MONEY_PILL, CARS_PILL, FACILITY_PILL]:
		var rect: Rect2 = pill
		Style.glossy_pill(self, rect, rect.size.y * 0.5, Color("#2d376c"), Color("#1c234e"), Color("#6273b0"), 0.10)

	# Coin icon.
	var cc := Vector2(MONEY_PILL.position.x + 48.0, MONEY_PILL.position.y + 42.0)
	draw_circle(cc, 29.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, cc, 24.0, Color("#ffe27a"), Color("#e8a318"))
	draw_arc(cc, 15.0, 0.0, TAU, 24, Color("#b8780d"), 4.0, true)
	Style.fill_ellipse(self, cc + Vector2(-7.0, -8.0), Vector2(7.0, 5.0), Color(1, 1, 1, 0.6))

	# Mini car icon.
	var car_c := Vector2(CARS_PILL.position.x + 50.0, CARS_PILL.position.y + 44.0)
	var car_body := Rect2(car_c.x - 26.0, car_c.y - 8.0, 52.0, 20.0)
	Style.gradient_round_rect(self, car_body.grow(3.0), 8.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, car_body, 7.0, Color("#58b6ff"), Color("#256fc8"), 4)
	var car_cabin := PackedVector2Array([
		car_c + Vector2(-14.0, -8.0), car_c + Vector2(-8.0, -22.0),
		car_c + Vector2(10.0, -22.0), car_c + Vector2(18.0, -8.0),
	])
	draw_colored_polygon(car_cabin, Color("#9fe2ff"))
	draw_polyline(PackedVector2Array([car_cabin[0], car_cabin[1], car_cabin[2], car_cabin[3], car_cabin[0]]), Style.OUTLINE_DEEP, 2.5, true)
	for wx in [-15.0, 15.0]:
		draw_circle(car_c + Vector2(wx, 12.0), 6.5, Style.OUTLINE_DEEP)
		draw_circle(car_c + Vector2(wx, 12.0), 3.8, Color("#d7e1ef"))

	# Facility icon: droplet + gear-ish bubble.
	var fc := Vector2(FACILITY_PILL.position.x + 48.0, FACILITY_PILL.position.y + 42.0)
	var drop := PackedVector2Array([
		fc + Vector2(0.0, -26.0), fc + Vector2(19.0, 2.0), fc + Vector2(12.0, 21.0),
		fc + Vector2(-12.0, 21.0), fc + Vector2(-19.0, 2.0),
	])
	draw_colored_polygon(drop, Style.OUTLINE_DEEP)
	var drop_in := PackedVector2Array([
		fc + Vector2(0.0, -20.0), fc + Vector2(14.0, 2.0), fc + Vector2(8.0, 15.0),
		fc + Vector2(-8.0, 15.0), fc + Vector2(-14.0, 2.0),
	])
	draw_colored_polygon(drop_in, Color("#5fc7f5"))
	Style.fill_ellipse(self, fc + Vector2(-6.0, 2.0), Vector2(4.0, 8.0), Color(1, 1, 1, 0.42))

	# Sparkle accent.
	var sp := Vector2(FACILITY_PILL.position.x + 34.0, FACILITY_PILL.position.y + 26.0)
	draw_line(sp + Vector2(-7.0, 0.0), sp + Vector2(7.0, 0.0), Color("#fff6b8"), 3.0, true)
	draw_line(sp + Vector2(0.0, -7.0), sp + Vector2(0.0, 7.0), Color("#fff6b8"), 3.0, true)
