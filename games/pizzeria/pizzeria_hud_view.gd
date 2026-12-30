extends Node2D
## Fixed HUD stat pills for Pizza Tycoon (money / sauce / kitchen level).
## Drawn on the UI canvas layer so the playfield camera does not move them.

const Style := preload("res://scripts/ui/arcade_style.gd")

const MONEY_PILL := Rect2(64.0, 288.0, 320.0, 84.0)
const SAUCE_PILL := Rect2(380.0, 288.0, 296.0, 84.0)
const KITCHEN_PILL := Rect2(692.0, 288.0, 324.0, 84.0)


func _draw() -> void:
	for pill in [MONEY_PILL, SAUCE_PILL, KITCHEN_PILL]:
		var rect: Rect2 = pill
		Style.glossy_pill(self, rect, rect.size.y * 0.5, Color("#2d376c"), Color("#1c234e"), Color("#6273b0"), 0.10)

	# Coin icon.
	var cc := Vector2(MONEY_PILL.position.x + 48.0, MONEY_PILL.position.y + 42.0)
	draw_circle(cc, 29.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, cc, 24.0, Color("#ffe27a"), Color("#e8a318"))
	draw_arc(cc, 15.0, 0.0, TAU, 24, Color("#b8780d"), 4.0, true)
	Style.fill_ellipse(self, cc + Vector2(-7.0, -8.0), Vector2(7.0, 5.0), Color(1, 1, 1, 0.6))

	# Sauce jar icon.
	var sc := Vector2(SAUCE_PILL.position.x + 48.0, SAUCE_PILL.position.y + 44.0)
	var jar := Rect2(sc.x - 19.0, sc.y - 12.0, 38.0, 34.0)
	Style.gradient_round_rect(self, jar.grow(4.0), 12.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, jar, 12.0, Color("#ff6b5c"), Color("#b72a25"), 4)
	var lid := Rect2(sc.x - 16.0, sc.y - 24.0, 32.0, 12.0)
	Style.gradient_round_rect(self, lid.grow(3.0), 5.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, lid, 5.0, Color("#ffe6a8"), Color("#d9a14a"), 4)
	Style.gradient_round_rect(self, Rect2(sc.x - 12.0, sc.y - 2.0, 24.0, 14.0), 5.0, Color("#fff4dc"), Color("#e6d0aa"), 4)
	draw_circle(Vector2(sc.x, sc.y + 5.0), 4.5, Color("#d9432e"))
	Style.fill_ellipse(self, Vector2(sc.x - 10.0, sc.y + 2.0), Vector2(3.0, 7.0), Color(1, 1, 1, 0.35))

	# Mini brick oven icon.
	var bc := Vector2(KITCHEN_PILL.position.x + 48.0, KITCHEN_PILL.position.y + 44.0)
	var base := Rect2(bc.x - 23.0, bc.y - 4.0, 46.0, 28.0)
	Style.gradient_round_rect(self, base.grow(3.5), 6.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, base, 6.0, Color("#d9875c"), Color("#a85636"), 4)
	draw_circle(Vector2(bc.x, bc.y - 4.0), 23.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, Vector2(bc.x, bc.y - 4.0), 19.0, Color("#e98a5e"), Color("#b2502f"))
	var mouth := Rect2(bc.x - 9.0, bc.y - 2.0, 18.0, 16.0)
	Style.gradient_round_rect(self, mouth, 8.0, Color("#3a1c12"), Color("#1d0c07"), 4)
	Style.fill_ellipse(self, Vector2(bc.x, bc.y + 9.0), Vector2(5.0, 4.0), Color("#ffb04a"))
