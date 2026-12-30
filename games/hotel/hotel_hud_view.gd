extends Node2D
## Fixed HUD stat pills for Hotel Tycoon (money / toilet paper / hotel level).
## Drawn on the UI canvas layer so the playfield camera does not move them.

const Style := preload("res://scripts/ui/arcade_style.gd")

const MONEY_PILL := Rect2(64.0, 288.0, 320.0, 84.0)
const TP_PILL := Rect2(380.0, 288.0, 296.0, 84.0)
const HOTEL_PILL := Rect2(692.0, 288.0, 324.0, 84.0)


func _draw() -> void:
	for pill in [MONEY_PILL, TP_PILL, HOTEL_PILL]:
		var rect: Rect2 = pill
		Style.glossy_pill(self, rect, rect.size.y * 0.5, Color("#2d376c"), Color("#1c234e"), Color("#6273b0"), 0.10)

	# Coin icon.
	var cc := Vector2(MONEY_PILL.position.x + 48.0, MONEY_PILL.position.y + 42.0)
	draw_circle(cc, 29.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, cc, 24.0, Color("#ffe27a"), Color("#e8a318"))
	draw_arc(cc, 15.0, 0.0, TAU, 24, Color("#b8780d"), 4.0, true)
	Style.fill_ellipse(self, cc + Vector2(-7.0, -8.0), Vector2(7.0, 5.0), Color(1, 1, 1, 0.6))

	# Toilet paper roll icon.
	var tc := Vector2(TP_PILL.position.x + 46.0, TP_PILL.position.y + 42.0)
	draw_circle(tc, 27.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, tc, 22.0, Color("#ffffff"), Color("#dfe4ee"))
	draw_circle(tc, 8.5, Style.OUTLINE_DEEP)
	draw_circle(tc, 5.0, Color("#b9c1d4"))
	Style.gradient_round_rect(self, Rect2(tc.x + 16.0, tc.y + 6.0, 14.0, 22.0), 4.0, Color("#ffffff"), Color("#d9dee8"), 4)
	draw_line(Vector2(tc.x + 23.0, tc.y + 10.0), Vector2(tc.x + 23.0, tc.y + 24.0), Color(0.55, 0.6, 0.7, 0.5), 2.5, true)

	# Mini bed icon for the hotel level pill.
	var bc := Vector2(HOTEL_PILL.position.x + 48.0, HOTEL_PILL.position.y + 44.0)
	draw_line(bc + Vector2(-24.0, 16.0), bc + Vector2(-24.0, -14.0), Style.OUTLINE_DEEP, 7.0, true)
	draw_line(bc + Vector2(24.0, 16.0), bc + Vector2(24.0, -4.0), Style.OUTLINE_DEEP, 7.0, true)
	var mattress := Rect2(bc.x - 22.0, bc.y - 2.0, 44.0, 18.0)
	Style.gradient_round_rect(self, mattress.grow(3.0), 6.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, mattress, 6.0, Color("#8b5fd1"), Color("#5a3a9a"), 4)
	Style.fill_ellipse(self, bc + Vector2(-12.0, -2.0), Vector2(10.0, 6.0), Color("#fffdf6"))
