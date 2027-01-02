extends Node2D
## Vector-drawn furniture shop customer: waits in line with a chair demand
## bubble and leaves carrying the chair once served.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/lumber/lumber_art.gd")

const SHIRTS := [Color("#ff7a59"), Color("#4aa3ff"), Color("#56c271"), Color("#b07cff"), Color("#ffb02e"), Color("#ff5d8f")]
const HAIRS := [Color("#3b2a20"), Color("#5c3b1e"), Color("#1f2937"), Color("#7a4a21"), Color("#94a3b8")]
const SKINS := [Color("#ffe2c4"), Color("#f2c59b"), Color("#d9a273"), Color("#b77a4c")]

var shirt := Color("#ff7a59")
var hair := Color("#3b2a20")
var skin := Color("#ffe2c4")
var art_key := "lumber_customer_a"
var facing := "front"
var waiting := false
var has_chair := false


func set_facing(value: String) -> void:
	if facing == value:
		return
	facing = value
	queue_redraw()


func setup(seed_value: int) -> void:
	shirt = SHIRTS[posmod(seed_value * 5 + 1, SHIRTS.size())]
	hair = HAIRS[posmod(seed_value * 3 + 2, HAIRS.size())]
	skin = SKINS[posmod(seed_value * 7 + 3, SKINS.size())]
	art_key = "lumber_customer_a" if posmod(seed_value, 2) == 0 else "lumber_customer_b"
	queue_redraw()


func set_waiting(value: bool) -> void:
	if waiting == value:
		return
	waiting = value
	queue_redraw()


func set_has_chair(value: bool) -> void:
	if has_chair == value:
		return
	has_chair = value
	queue_redraw()


func _draw() -> void:
	var line := 3.0
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, Vector2(0.0, 38.0), Vector2(23.0, 7.0), Color(0.02, 0.02, 0.10, 0.26))
	var tex := Art.texture(art_key)
	if tex != null:
		Art.draw_bottom_centered(self, tex, Vector2(0.0, 38.0), 100.0)
		if has_chair:
			_draw_chair(Vector2(0.0, 8.0), 0.86)
		elif waiting:
			_draw_demand_bubble(Vector2(2.0, -80.0))
		return
	for lx in [-11.0, 3.0]:
		var leg := Rect2(lx, 18.0, 8.0, 20.0)
		Style.gradient_round_rect(self, leg.grow(line), 5.0, outline, outline, 4)
		Style.gradient_round_rect(self, leg, 5.0, Color("#4a3b5e"), Color("#2c2238"), 4)
	var body := Rect2(-18.0, -14.0, 36.0, 38.0)
	Style.gradient_round_rect(self, body.grow(line), 13.0, outline, outline, 6)
	Style.gradient_round_rect(self, body, 13.0, shirt.lightened(0.18), shirt.darkened(0.16), 6)
	for side in [-1.0, 1.0]:
		draw_circle(Vector2(22.0 * side, 3.0), 7.5, outline)
		draw_circle(Vector2(22.0 * side, 3.0), 5.5, skin)
	var hc := Vector2(0.0, -34.0)
	draw_circle(hc, 18.0 + line * 1.2, outline)
	Style.gradient_circle(self, hc, 18.0, skin.lightened(0.10), skin.darkened(0.10))
	Style.fill_ellipse(self, hc + Vector2(0.0, -9.0), Vector2(15.5, 9.0), hair)
	draw_circle(hc + Vector2(-6.0, 0.0), 2.6, outline)
	draw_circle(hc + Vector2(6.0, 0.0), 2.6, outline)
	draw_arc(hc + Vector2(0.0, 4.0), 6.0, 0.25, PI - 0.25, 10, outline, 2.6, true)
	draw_circle(hc + Vector2(-11.0, 5.0), 2.6, Color(1.0, 0.45, 0.45, 0.35))
	draw_circle(hc + Vector2(11.0, 5.0), 2.6, Color(1.0, 0.45, 0.45, 0.35))
	if has_chair:
		_draw_chair(Vector2(0.0, 8.0), 0.86)
	if waiting and not has_chair:
		_draw_demand_bubble(Vector2(2.0, -80.0))


func _draw_demand_bubble(bc: Vector2) -> void:
	var bubble := Rect2(bc.x - 24.0, bc.y - 19.0, 48.0, 38.0)
	Style.gradient_round_rect(self, Rect2(bubble.position + Vector2(0.0, 4.0), bubble.size), 14.0, Color(0.02, 0.02, 0.10, 0.30), Color(0.02, 0.02, 0.10, 0.18), 6)
	Style.gradient_round_rect(self, bubble, 14.0, Color("#ffffff"), Color("#f3e3cc"), 6)
	Style.outline_round_rect(self, bubble, 14.0, Color("#6b3d20"), 3.5, 6)
	draw_colored_polygon(PackedVector2Array([
		bc + Vector2(-8.0, 19.0), bc + Vector2(2.0, 31.0), bc + Vector2(10.0, 19.0),
	]), Color("#6b3d20"))
	draw_colored_polygon(PackedVector2Array([
		bc + Vector2(-5.0, 17.0), bc + Vector2(2.0, 26.0), bc + Vector2(7.0, 17.0),
	]), Color("#fff8ef"))
	_draw_chair(bc + Vector2(0.0, 1.0), 0.62)


func _draw_chair(center: Vector2, scale_f: float) -> void:
	var chair_art := Art.texture("lumber_chair")
	if chair_art != null:
		Art.draw_centered(self, chair_art, center, 40.0 * scale_f)
		return
	var outline := Style.OUTLINE_DEEP
	var w := 36.0 * scale_f
	var h := 34.0 * scale_f
	var back := Rect2(center.x - w * 0.42, center.y - h * 0.55, w * 0.24, h * 0.72)
	Style.gradient_round_rect(self, back.grow(2.2), 4.0, outline, outline, 4)
	Style.gradient_round_rect(self, back, 4.0, Color("#e0a468"), Color("#a76d36"), 4)
	var seat := Rect2(center.x - w * 0.48, center.y + h * 0.04, w * 0.96, h * 0.26)
	Style.gradient_round_rect(self, seat.grow(2.2), 5.0, outline, outline, 4)
	Style.gradient_round_rect(self, seat, 5.0, Color("#eab47c"), Color("#b4763d"), 4)
	for lx in [-0.36, 0.22]:
		var leg := Rect2(center.x + w * lx, center.y + h * 0.26, w * 0.14, h * 0.34)
		Style.gradient_round_rect(self, leg, 3.0, Color("#c98f59"), Color("#8a562b"), 4)
