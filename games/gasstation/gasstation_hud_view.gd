extends Node2D
## Fixed HUD stat pills for Gas Station Tycoon (money / fuel / site level).
## Drawn on the UI canvas layer so the playfield camera does not move them.

const Style := preload("res://scripts/ui/arcade_style.gd")

const MONEY_PILL := Rect2(64.0, 288.0, 320.0, 84.0)
const FUEL_PILL := Rect2(380.0, 288.0, 296.0, 84.0)
const SITE_PILL := Rect2(692.0, 288.0, 324.0, 84.0)


func _draw() -> void:
	for pill in [MONEY_PILL, FUEL_PILL, SITE_PILL]:
		var rect: Rect2 = pill
		Style.glossy_pill(self, rect, rect.size.y * 0.5, Color("#2d376c"), Color("#1c234e"), Color("#6273b0"), 0.10)

	# Coin icon.
	var cc := Vector2(MONEY_PILL.position.x + 48.0, MONEY_PILL.position.y + 42.0)
	draw_circle(cc, 29.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, cc, 24.0, Color("#ffe27a"), Color("#e8a318"))
	draw_arc(cc, 15.0, 0.0, TAU, 24, Color("#b8780d"), 4.0, true)
	Style.fill_ellipse(self, cc + Vector2(-7.0, -8.0), Vector2(7.0, 5.0), Color(1, 1, 1, 0.6))

	# Fuel drop icon.
	var fc := Vector2(FUEL_PILL.position.x + 48.0, FUEL_PILL.position.y + 42.0)
	var drop := PackedVector2Array([
		fc + Vector2(0.0, -27.0), fc + Vector2(19.0, 2.0), fc + Vector2(12.0, 21.0),
		fc + Vector2(-12.0, 21.0), fc + Vector2(-19.0, 2.0),
	])
	draw_colored_polygon(drop, Style.OUTLINE_DEEP)
	var drop_in := PackedVector2Array([
		fc + Vector2(0.0, -20.0), fc + Vector2(14.0, 2.0), fc + Vector2(8.0, 15.0),
		fc + Vector2(-8.0, 15.0), fc + Vector2(-14.0, 2.0),
	])
	draw_colored_polygon(drop_in, Color("#5fc7f5"))
	Style.fill_ellipse(self, fc + Vector2(-6.0, 2.0), Vector2(4.0, 8.0), Color(1, 1, 1, 0.42))

	# Mini gas pump icon for the site pill.
	var pc := Vector2(SITE_PILL.position.x + 48.0, SITE_PILL.position.y + 44.0)
	var pump := Rect2(pc.x - 16.0, pc.y - 20.0, 28.0, 36.0)
	Style.gradient_round_rect(self, pump.grow(3.0), 6.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, pump, 6.0, Color("#fff4dc"), Color("#d9c9a7"), 4)
	Style.gradient_round_rect(self, Rect2(pc.x - 11.0, pc.y - 14.0, 18.0, 11.0), 3.0, Color("#8fe3ff"), Color("#2f7fc8"), 4)
	var hosep := PackedVector2Array([
		pc + Vector2(12.0, -12.0), pc + Vector2(26.0, -2.0), pc + Vector2(22.0, 18.0),
	])
	draw_polyline(hosep, Style.OUTLINE_DEEP, 6.0, true)
	draw_polyline(hosep, Color("#2c3747"), 3.0, true)
	var cap := Rect2(pc.x - 20.0, pc.y - 28.0, 36.0, 11.0)
	Style.gradient_round_rect(self, cap, 5.0, Color("#ef6a5a"), Color("#b3333d"), 4)
	Style.outline_round_rect(self, cap, 5.0, Style.OUTLINE_DEEP, 2.5, 4)
