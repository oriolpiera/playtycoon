extends Node2D
## Fixed HUD stat pills for Laundry Tycoon (money / soap / laundry level).
## Drawn on the UI canvas layer so the playfield camera does not move them.

const Style := preload("res://scripts/ui/arcade_style.gd")

const MONEY_PILL := Rect2(64.0, 288.0, 320.0, 84.0)
const SOAP_PILL := Rect2(380.0, 288.0, 296.0, 84.0)
const LEVEL_PILL := Rect2(692.0, 288.0, 324.0, 84.0)


func _draw() -> void:
	for pill in [MONEY_PILL, SOAP_PILL, LEVEL_PILL]:
		var rect: Rect2 = pill
		Style.glossy_pill(self, rect, rect.size.y * 0.5, Color("#2d376c"), Color("#1c234e"), Color("#6273b0"), 0.10)

	# Coin icon.
	var cc := Vector2(MONEY_PILL.position.x + 48.0, MONEY_PILL.position.y + 42.0)
	draw_circle(cc, 29.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, cc, 24.0, Color("#ffe27a"), Color("#e8a318"))
	draw_arc(cc, 15.0, 0.0, TAU, 24, Color("#b8780d"), 4.0, true)
	Style.fill_ellipse(self, cc + Vector2(-7.0, -8.0), Vector2(7.0, 5.0), Color(1, 1, 1, 0.6))

	# Soap bottle icon.
	var sc := Vector2(SOAP_PILL.position.x + 48.0, SOAP_PILL.position.y + 44.0)
	var bottle := Rect2(sc.x - 15.0, sc.y - 20.0, 30.0, 42.0)
	Style.gradient_round_rect(self, bottle.grow(4.0), 9.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, bottle, 8.0, Color("#7fd0ff"), Color("#2f86c0"), 4)
	var cap := Rect2(sc.x - 8.0, sc.y - 28.0, 16.0, 10.0)
	Style.gradient_round_rect(self, cap.grow(2.5), 4.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, cap, 4.0, Color("#ffd45e"), Color("#d08f1e"), 4)
	draw_line(Vector2(sc.x - 7.0, sc.y - 2.0), Vector2(sc.x + 7.0, sc.y - 2.0), Color(1, 1, 1, 0.55), 4.0, true)
	draw_circle(Vector2(sc.x - 8.0, sc.y + 8.0), 3.5, Color(1, 1, 1, 0.45))

	# Washing machine drum icon for the laundry level pill.
	var lc := Vector2(LEVEL_PILL.position.x + 48.0, LEVEL_PILL.position.y + 44.0)
	var drum_body := Rect2(lc.x - 23.0, lc.y - 22.0, 46.0, 44.0)
	Style.gradient_round_rect(self, drum_body.grow(3.5), 9.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, drum_body, 8.0, Color("#f4fbff"), Color("#b8d6e8"), 4)
	draw_circle(Vector2(lc.x, lc.y + 3.0), 13.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, Vector2(lc.x, lc.y + 3.0), 10.0, Color("#7fd0ff"), Color("#2f7fb5"))
	draw_line(Vector2(lc.x - 16.0, lc.y - 15.0), Vector2(lc.x + 16.0, lc.y - 15.0), Color("#4a7fa8"), 4.0, true)
