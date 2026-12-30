extends Node2D
## Fixed HUD stat pills for Cafeteria Tycoon (money / grounds / cafe level).
## Drawn on the UI canvas layer so the playfield camera does not move them.

const Style := preload("res://scripts/ui/arcade_style.gd")

const MONEY_PILL := Rect2(64.0, 288.0, 320.0, 84.0)
const GROUNDS_PILL := Rect2(380.0, 288.0, 296.0, 84.0)
const CAFE_PILL := Rect2(692.0, 288.0, 324.0, 84.0)


func _draw() -> void:
	for pill in [MONEY_PILL, GROUNDS_PILL, CAFE_PILL]:
		var rect: Rect2 = pill
		Style.glossy_pill(self, rect, rect.size.y * 0.5, Color("#2d376c"), Color("#1c234e"), Color("#6273b0"), 0.10)

	# Coin icon.
	var cc := Vector2(MONEY_PILL.position.x + 48.0, MONEY_PILL.position.y + 42.0)
	draw_circle(cc, 29.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, cc, 24.0, Color("#ffe27a"), Color("#e8a318"))
	draw_arc(cc, 15.0, 0.0, TAU, 24, Color("#b8780d"), 4.0, true)
	Style.fill_ellipse(self, cc + Vector2(-7.0, -8.0), Vector2(7.0, 5.0), Color(1, 1, 1, 0.6))

	# Grounds bag icon.
	var gc := Vector2(GROUNDS_PILL.position.x + 48.0, GROUNDS_PILL.position.y + 44.0)
	var sack := Rect2(gc.x - 19.0, gc.y - 16.0, 38.0, 40.0)
	Style.gradient_round_rect(self, sack.grow(4.0), 10.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, sack, 10.0, Color("#c99a68"), Color("#8a5a34"), 4)
	draw_colored_polygon(PackedVector2Array([
		Vector2(gc.x - 13.0, gc.y - 14.0), Vector2(gc.x - 7.0, gc.y - 24.0), Vector2(gc.x - 2.0, gc.y - 14.0),
	]), Style.OUTLINE_DEEP)
	draw_colored_polygon(PackedVector2Array([
		Vector2(gc.x + 13.0, gc.y - 14.0), Vector2(gc.x + 7.0, gc.y - 24.0), Vector2(gc.x + 2.0, gc.y - 14.0),
	]), Style.OUTLINE_DEEP)
	draw_line(Vector2(gc.x - 15.0, gc.y - 12.0), Vector2(gc.x + 15.0, gc.y - 12.0), Color("#5f3016"), 5.0, true)
	for gp in [Vector2(-7.0, 4.0), Vector2(2.0, 8.0), Vector2(8.0, 0.0), Vector2(-1.0, -2.0)]:
		draw_circle(gc + gp, 3.8, Color("#5f3016"))

	# Little coffee cup icon.
	var bc := Vector2(CAFE_PILL.position.x + 48.0, CAFE_PILL.position.y + 44.0)
	var cup := Rect2(bc.x - 18.0, bc.y - 6.0, 34.0, 26.0)
	Style.gradient_round_rect(self, cup.grow(3.5), 7.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, cup, 7.0, Color("#fffdf6"), Color("#e0d5c0"), 4)
	draw_arc(Vector2(bc.x + 17.0, bc.y + 6.0), 8.0, -PI * 0.5, PI * 0.5, 10, Style.OUTLINE_DEEP, 4.0, true)
	draw_arc(Vector2(bc.x + 17.0, bc.y + 6.0), 8.0, -PI * 0.5, PI * 0.5, 10, Color("#fffdf6"), 2.2, true)
	Style.fill_ellipse(self, Vector2(bc.x - 1.0, bc.y - 6.0), Vector2(14.0, 5.0), Color("#8a4b26"))
	draw_line(Vector2(bc.x - 5.0, bc.y - 15.0), Vector2(bc.x - 8.0, bc.y - 24.0), Color(1, 1, 1, 0.75), 3.0, true)
	draw_line(Vector2(bc.x + 5.0, bc.y - 15.0), Vector2(bc.x + 2.0, bc.y - 24.0), Color(1, 1, 1, 0.75), 3.0, true)
