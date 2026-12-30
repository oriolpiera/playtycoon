extends Node2D
## Fixed HUD stat pills for Supermarket Tycoon (money / carried boxes / market
## level). Drawn on the UI canvas layer so the playfield camera does not move
## them.

const Style := preload("res://scripts/ui/arcade_style.gd")

const MONEY_PILL := Rect2(64.0, 288.0, 320.0, 84.0)
const BOXES_PILL := Rect2(380.0, 288.0, 296.0, 84.0)
const MARKET_PILL := Rect2(692.0, 288.0, 324.0, 84.0)


func _draw() -> void:
	for pill in [MONEY_PILL, BOXES_PILL, MARKET_PILL]:
		var rect: Rect2 = pill
		Style.glossy_pill(self, rect, rect.size.y * 0.5, Color("#2d376c"), Color("#1c234e"), Color("#6273b0"), 0.10)

	# Coin icon.
	var cc := Vector2(MONEY_PILL.position.x + 48.0, MONEY_PILL.position.y + 42.0)
	draw_circle(cc, 29.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, cc, 24.0, Color("#ffe27a"), Color("#e8a318"))
	draw_arc(cc, 15.0, 0.0, TAU, 24, Color("#b8780d"), 4.0, true)
	Style.fill_ellipse(self, cc + Vector2(-7.0, -8.0), Vector2(7.0, 5.0), Color(1, 1, 1, 0.6))

	# Cardboard box icon.
	var bc := Vector2(BOXES_PILL.position.x + 48.0, BOXES_PILL.position.y + 44.0)
	var box := Rect2(bc.x - 21.0, bc.y - 16.0, 42.0, 36.0)
	Style.gradient_round_rect(self, box.grow(4.0), 8.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, box, 8.0, Color("#d9a86c"), Color("#9d6b38"), 4)
	draw_line(Vector2(bc.x, bc.y - 14.0), Vector2(bc.x, bc.y + 16.0), Color("#f6e1b8"), 6.0, true)
	draw_line(Vector2(box.position.x + 6.0, bc.y - 4.0), Vector2(box.end.x - 6.0, bc.y - 4.0), Color(1, 1, 1, 0.26), 3.0, true)
	Style.fill_ellipse(self, Vector2(box.position.x + 8.0, box.position.y + 18.0), Vector2(7.0, 4.0), Color("#56c271"))

	# Shopping basket icon for the market level pill.
	var mc := Vector2(MARKET_PILL.position.x + 50.0, MARKET_PILL.position.y + 44.0)
	draw_polyline(PackedVector2Array([mc + Vector2(-24.0, -10.0), mc + Vector2(-14.0, -10.0), mc + Vector2(-9.0, 12.0), mc + Vector2(19.0, 12.0), mc + Vector2(24.0, -6.0), mc + Vector2(-12.0, -6.0)]), Style.OUTLINE_DEEP, 8.0, true)
	draw_polyline(PackedVector2Array([mc + Vector2(-24.0, -10.0), mc + Vector2(-14.0, -10.0), mc + Vector2(-9.0, 12.0), mc + Vector2(19.0, 12.0), mc + Vector2(24.0, -6.0), mc + Vector2(-12.0, -6.0)]), Color("#7fd3ff"), 4.0, true)
	draw_circle(mc + Vector2(-3.0, 20.0), 5.0, Style.OUTLINE_DEEP)
	draw_circle(mc + Vector2(-3.0, 20.0), 3.0, Color("#d7ecff"))
	draw_circle(mc + Vector2(15.0, 20.0), 5.0, Style.OUTLINE_DEEP)
	draw_circle(mc + Vector2(15.0, 20.0), 3.0, Color("#d7ecff"))
	draw_circle(mc + Vector2(-2.0, -10.0), 5.0, Color("#ff6b6b"))
	draw_circle(mc + Vector2(7.0, -11.0), 4.6, Color("#ffd45e"))
	draw_circle(mc + Vector2(13.0, -9.0), 4.2, Color("#7bd06a"))
