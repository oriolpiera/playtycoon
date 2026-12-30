extends Node2D
## Fixed HUD stat pills for Bakery Tycoon (money / dough / bakery level).
## Drawn on the UI canvas layer so the playfield camera does not move them.

const Style := preload("res://scripts/ui/arcade_style.gd")

const MONEY_PILL := Rect2(64.0, 288.0, 320.0, 84.0)
const DOUGH_PILL := Rect2(380.0, 288.0, 296.0, 84.0)
const BAKERY_PILL := Rect2(692.0, 288.0, 324.0, 84.0)


func _draw() -> void:
	for pill in [MONEY_PILL, DOUGH_PILL, BAKERY_PILL]:
		var rect: Rect2 = pill
		Style.glossy_pill(self, rect, rect.size.y * 0.5, Color("#2d376c"), Color("#1c234e"), Color("#6273b0"), 0.10)

	# Coin icon.
	var cc := Vector2(MONEY_PILL.position.x + 48.0, MONEY_PILL.position.y + 42.0)
	draw_circle(cc, 29.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, cc, 24.0, Color("#ffe27a"), Color("#e8a318"))
	draw_arc(cc, 15.0, 0.0, TAU, 24, Color("#b8780d"), 4.0, true)
	Style.fill_ellipse(self, cc + Vector2(-7.0, -8.0), Vector2(7.0, 5.0), Color(1, 1, 1, 0.6))

	# Dough ball / flour sack icon.
	var dc := Vector2(DOUGH_PILL.position.x + 48.0, DOUGH_PILL.position.y + 44.0)
	var sack := Rect2(dc.x - 19.0, dc.y - 18.0, 38.0, 40.0)
	Style.gradient_round_rect(self, sack.grow(4.0), 10.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, sack, 10.0, Color("#f4ead4"), Color("#c9b18a"), 4)
	Style.fill_ellipse(self, Vector2(dc.x, dc.y - 18.0), Vector2(13.0, 5.0), Color("#fffdf6"))
	draw_line(Vector2(dc.x - 13.0, dc.y + 4.0), Vector2(dc.x + 13.0, dc.y + 4.0), Color("#4a7fc4"), 5.0, true)
	draw_circle(Vector2(dc.x, dc.y - 2.0), 7.0, Color("#e8c48c"))
	draw_circle(Vector2(dc.x - 2.0, dc.y - 4.0), 2.4, Color(1, 1, 1, 0.5))

	# Bread loaf icon for the bakery level pill.
	var bc := Vector2(BAKERY_PILL.position.x + 48.0, BAKERY_PILL.position.y + 44.0)
	var loaf := Rect2(bc.x - 25.0, bc.y - 16.0, 50.0, 31.0)
	Style.gradient_round_rect(self, loaf.grow(3.5), 15.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 6)
	Style.gradient_round_rect(self, loaf, 15.0, Color("#ffd98a"), Color("#d28a36"), 6)
	Style.fill_ellipse(self, bc + Vector2(-8.0, -6.0), Vector2(11.0, 4.0), Color(1, 1, 1, 0.35))
	for sx in [-10.0, 0.0, 10.0]:
		draw_line(Vector2(bc.x + sx - 3.0, bc.y - 6.0), Vector2(bc.x + sx + 3.0, bc.y + 6.0), Color("#a8621f"), 2.6, true)
