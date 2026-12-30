class_name CarpentryCustomerView
extends Node2D
## Little vector-drawn customer for the delivery counter queue: waits with a
## chair demand bubble and leaves carrying the finished furniture.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/carpentry/carpentry_art.gd")

const SHIRTS := ["#ff7a59", "#4aa3ff", "#56c271", "#b07cff", "#ffb02e", "#ff5d8f"]
const HAIRS := ["#3b2a20", "#5c3b1e", "#1f2937", "#7a4a21", "#94a3b8"]
const SKINS := ["#ffe2c4", "#f2c59b", "#d9a273", "#b77a4c"]
const ART_KEYS := ["carpentry_customer_a", "carpentry_customer_b", "carpentry_customer_c"]

var shirt := Color("#ff7a59")
var hair := Color("#3b2a20")
var skin := Color("#ffe2c4")
var art_key := "carpentry_customer_a"
var facing := "front"  # "front" walking down/idle, "back" walking up
var has_furniture := false
var waiting := false


func set_facing(value: String) -> void:
	if facing == value:
		return
	facing = value
	queue_redraw()


func setup(seed_value: int) -> void:
	shirt = Color(SHIRTS[posmod(seed_value * 5 + 1, SHIRTS.size())])
	hair = Color(HAIRS[posmod(seed_value * 3 + 2, HAIRS.size())])
	skin = Color(SKINS[posmod(seed_value * 7 + 3, SKINS.size())])
	art_key = ART_KEYS[posmod(seed_value, ART_KEYS.size())]
	queue_redraw()


func set_waiting(value: bool) -> void:
	if waiting == value:
		return
	waiting = value
	queue_redraw()


func set_has_furniture(value: bool) -> void:
	if has_furniture == value:
		return
	has_furniture = value
	queue_redraw()


func _draw() -> void:
	var line := 3.0
	var outline := Style.OUTLINE_DEEP
	# Shadow under the feet.
	Style.fill_ellipse(self, Vector2(0.0, 38.0), Vector2(23.0, 7.0), Color(0.02, 0.02, 0.10, 0.26))
	var art: Texture2D = null
	if facing == "back":
		art = Art.texture(art_key + "_back")
	if art == null:
		art = Art.texture(art_key)
	if art != null:
		Art.draw_bottom_centered(self, art, Vector2(0.0, 38.0), 102.0)
		if has_furniture:
			_draw_chair(Vector2(0.0, 9.0), 0.85)
		if waiting and not has_furniture:
			_draw_demand_bubble(Vector2(2.0, -80.0))
		return
	# Legs.
	for lx in [-11.0, 3.0]:
		var leg := Rect2(lx, 18.0, 8.0, 20.0)
		Style.gradient_round_rect(self, leg.grow(line), 5.0, outline, outline, 4)
		Style.gradient_round_rect(self, leg, 5.0, Color("#4a3b5e"), Color("#2c2238"), 4)
	# Body (shirt).
	var body := Rect2(-18.0, -14.0, 36.0, 38.0)
	Style.gradient_round_rect(self, body.grow(line), 13.0, outline, outline, 6)
	Style.gradient_round_rect(self, body, 13.0, shirt.lightened(0.18), shirt.darkened(0.16), 6)
	# Arms/hands.
	for side in [-1.0, 1.0]:
		draw_circle(Vector2(22.0 * side, 3.0), 7.5, outline)
		draw_circle(Vector2(22.0 * side, 3.0), 5.5, skin)
	# Head.
	var hc := Vector2(0.0, -34.0)
	draw_circle(hc, 18.0 + line * 1.2, outline)
	Style.gradient_circle(self, hc, 18.0, skin.lightened(0.10), skin.darkened(0.10))
	Style.fill_ellipse(self, hc + Vector2(0.0, -9.0), Vector2(15.5, 9.0), hair)
	# Face.
	draw_circle(hc + Vector2(-6.0, 0.0), 2.6, outline)
	draw_circle(hc + Vector2(6.0, 0.0), 2.6, outline)
	draw_arc(hc + Vector2(0.0, 4.0), 6.0, 0.25, PI - 0.25, 10, outline, 2.6, true)
	draw_circle(hc + Vector2(-11.0, 5.0), 2.6, Color(1.0, 0.45, 0.45, 0.35))
	draw_circle(hc + Vector2(11.0, 5.0), 2.6, Color(1.0, 0.45, 0.45, 0.35))
	# Finished chair in hands once served.
	if has_furniture:
		_draw_chair(Vector2(0.0, 9.0), 0.85)
	# Demand bubble while waiting: white card with a chair icon.
	if waiting and not has_furniture:
		_draw_demand_bubble(Vector2(2.0, -80.0))


## White card with a chair icon above the waiting customer.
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
	var outline := Style.OUTLINE_DEEP
	var w := 36.0 * scale_f
	var h := 34.0 * scale_f
	# Backrest.
	var back := Rect2(center.x - w * 0.42, center.y - h * 0.55, w * 0.24, h * 0.72)
	Style.gradient_round_rect(self, back.grow(2.2), 4.0, outline, outline, 4)
	Style.gradient_round_rect(self, back, 4.0, Color("#e0a468"), Color("#a76d36"), 4)
	# Seat.
	var seat := Rect2(center.x - w * 0.48, center.y + h * 0.04, w * 0.96, h * 0.26)
	Style.gradient_round_rect(self, seat.grow(2.2), 5.0, outline, outline, 4)
	Style.gradient_round_rect(self, seat, 5.0, Color("#eab47c"), Color("#b4763d"), 4)
	# Legs.
	for lx in [-0.36, 0.22]:
		var leg := Rect2(center.x + w * lx, center.y + h * 0.26, w * 0.14, h * 0.34)
		Style.gradient_round_rect(self, leg, 3.0, Color("#c98f59"), Color("#8a562b"), 4)
