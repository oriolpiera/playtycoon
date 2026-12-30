extends Node2D
## Fixed HUD stat pills for Farm Tycoon (money / feed / coop level).
## Drawn on the UI canvas layer so the playfield camera does not move them.

const Style := preload("res://scripts/ui/arcade_style.gd")

const MONEY_PILL := Rect2(64.0, 288.0, 320.0, 84.0)
const FEED_PILL := Rect2(380.0, 288.0, 296.0, 84.0)
const COOP_PILL := Rect2(692.0, 288.0, 324.0, 84.0)


func _draw() -> void:
	for pill in [MONEY_PILL, FEED_PILL, COOP_PILL]:
		var rect: Rect2 = pill
		Style.glossy_pill(self, rect, rect.size.y * 0.5, Color("#2d376c"), Color("#1c234e"), Color("#6273b0"), 0.10)

	# Coin icon.
	var cc := Vector2(MONEY_PILL.position.x + 48.0, MONEY_PILL.position.y + 42.0)
	draw_circle(cc, 29.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, cc, 24.0, Color("#ffe27a"), Color("#e8a318"))
	draw_arc(cc, 15.0, 0.0, TAU, 24, Color("#b8780d"), 4.0, true)
	Style.fill_ellipse(self, cc + Vector2(-7.0, -8.0), Vector2(7.0, 5.0), Color(1, 1, 1, 0.6))

	# Feed bag icon.
	var fc := Vector2(FEED_PILL.position.x + 48.0, FEED_PILL.position.y + 42.0)
	var bag := Rect2(fc.x - 21.0, fc.y - 17.0, 42.0, 40.0)
	Style.gradient_round_rect(self, bag.grow(4.0), 10.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, bag, 10.0, Color("#e2b06a"), Color("#b47c3c"), 4)
	draw_colored_polygon(PackedVector2Array([
		Vector2(fc.x - 15.0, fc.y - 16.0), Vector2(fc.x - 8.0, fc.y - 27.0), Vector2(fc.x - 3.0, fc.y - 16.0),
	]), Style.OUTLINE_DEEP)
	draw_colored_polygon(PackedVector2Array([
		Vector2(fc.x + 15.0, fc.y - 16.0), Vector2(fc.x + 8.0, fc.y - 27.0), Vector2(fc.x + 3.0, fc.y - 16.0),
	]), Style.OUTLINE_DEEP)
	draw_line(Vector2(fc.x - 17.0, fc.y - 14.0), Vector2(fc.x + 17.0, fc.y - 14.0), Color("#8a5a26"), 5.0, true)
	for gp in [Vector2(-9.0, 2.0), Vector2(0.0, 6.0), Vector2(9.0, 2.0), Vector2(0.0, -4.0)]:
		draw_circle(fc + gp, 4.0, Color("#ffe9a8"))

	# Little coop icon.
	var bc := Vector2(COOP_PILL.position.x + 48.0, COOP_PILL.position.y + 44.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(bc.x - 26.0, bc.y - 4.0), Vector2(bc.x, bc.y - 28.0), Vector2(bc.x + 26.0, bc.y - 4.0),
	]), Style.OUTLINE_DEEP)
	draw_colored_polygon(PackedVector2Array([
		Vector2(bc.x - 20.0, bc.y - 5.0), Vector2(bc.x, bc.y - 22.0), Vector2(bc.x + 20.0, bc.y - 5.0),
	]), Color("#c2473c"))
	var bbody := Rect2(bc.x - 18.0, bc.y - 5.0, 36.0, 24.0)
	Style.gradient_round_rect(self, bbody.grow(3.5), 5.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, bbody, 5.0, Color("#e2564a"), Color("#b23a32"), 4)
	Style.gradient_round_rect(self, Rect2(bc.x - 6.0, bc.y + 3.0, 12.0, 16.0), 3.0, Color("#5c2413"), Color("#3d170b"), 4)
