extends Node2D
## Fixed HUD stat pills for Lumber Tycoon (money / carried logs + planks /
## yard level). Drawn on the UI canvas layer so the playfield camera does not
## move them.

const Style := preload("res://scripts/ui/arcade_style.gd")

const MONEY_PILL := Rect2(64.0, 288.0, 320.0, 84.0)
const CARRY_PILL := Rect2(380.0, 288.0, 296.0, 84.0)
const YARD_PILL := Rect2(692.0, 288.0, 324.0, 84.0)


func _draw() -> void:
	for pill in [MONEY_PILL, CARRY_PILL, YARD_PILL]:
		var rect: Rect2 = pill
		Style.glossy_pill(self, rect, rect.size.y * 0.5, Color("#2d376c"), Color("#1c234e"), Color("#6273b0"), 0.10)
	# Coin icon.
	var cc := Vector2(MONEY_PILL.position.x + 48.0, MONEY_PILL.position.y + 42.0)
	draw_circle(cc, 29.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, cc, 24.0, Color("#ffe27a"), Color("#e8a318"))
	draw_arc(cc, 15.0, 0.0, TAU, 24, Color("#b8780d"), 4.0, true)
	Style.fill_ellipse(self, cc + Vector2(-7.0, -8.0), Vector2(7.0, 5.0), Color(1, 1, 1, 0.6))
	# Log + plank icon for the carried materials pill.
	var lc := Vector2(CARRY_PILL.position.x + 46.0, CARRY_PILL.position.y + 46.0)
	var log := Rect2(lc.x - 24.0, lc.y - 17.0, 46.0, 20.0)
	Style.gradient_round_rect(self, log.grow(3.5), 10.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 6)
	Style.gradient_round_rect(self, log, 10.0, Color("#e0aa6c"), Color("#a56b34"), 6)
	var end_c := Vector2(log.position.x + 6.0, lc.y - 7.0)
	draw_circle(end_c, 10.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, end_c, 7.5, Color("#f6d39d"), Color("#c48b50"))
	draw_arc(end_c, 3.8, 0.0, TAU, 12, Color(0.52, 0.32, 0.14, 0.65), 2.0, true)
	# Small plank alongside.
	var plank := Rect2(lc.x - 12.0, lc.y + 2.0, 40.0, 9.0)
	Style.gradient_round_rect(self, plank.grow(2.5), 4.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, plank, 4.0, Color("#f6d39d"), Color("#c99255"), 4)
	# Yard level icon: saw blade.
	var wc := Vector2(YARD_PILL.position.x + 48.0, YARD_PILL.position.y + 44.0)
	draw_circle(wc, 24.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, wc, 20.0, Color("#e6edf6"), Color("#95a5b8"))
	for i in 8:
		var ang := TAU * float(i) / 8.0
		var p1 := wc + Vector2(cos(ang), sin(ang)) * 18.0
		var p2 := wc + Vector2(cos(ang), sin(ang)) * 25.0
		draw_line(p1, p2, Style.OUTLINE_DEEP, 4.0, true)
	draw_circle(wc, 8.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, wc, 5.5, Color("#ffd45e"), Color("#d89a1c"))
