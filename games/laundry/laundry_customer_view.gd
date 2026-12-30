class_name LaundryCustomerView
extends Node2D
## Little customer for the laundry counter queue: AI sprite when available,
## vector fallback otherwise. Shows a folded laundry bubble while waiting and
## carries the folded bundle when served. Supports front/back facing.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/laundry/laundry_art.gd")

const SHIRTS := ["#ff7a59", "#4aa3ff", "#56c271", "#b07cff", "#ffb02e", "#ff5d8f"]
const HAIRS := ["#3b2a20", "#5c3b1e", "#1f2937", "#7a4a21", "#94a8b8"]
const SKINS := ["#ffe2c4", "#f2c59b", "#d9a273", "#b77a4c"]
const ART_KEYS := ["laundry_customer_a", "laundry_customer_b", "laundry_customer_c"]

var shirt := Color("#ff7a59")
var hair := Color("#3b2a20")
var skin := Color("#ffe2c4")
var art_key := "laundry_customer_a"
var facing := "front"  # "front" walking down/idle, "back" walking up
var has_laundry := false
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


func set_has_laundry(value: bool) -> void:
	if has_laundry == value:
		return
	has_laundry = value
	queue_redraw()


func _art_texture() -> Texture2D:
	if facing == "back":
		var back := Art.texture(art_key + "_back")
		if back != null:
			return back
	return Art.texture(art_key)


func _draw() -> void:
	# Shadow under the feet.
	Style.fill_ellipse(self, Vector2(0.0, 38.0), Vector2(23.0, 7.0), Color(0.02, 0.02, 0.10, 0.26))
	var art := _art_texture()
	if art != null:
		Art.draw_bottom_centered(self, art, Vector2(0.0, 38.0), 102.0)
	else:
		_draw_vector_body()
	if has_laundry:
		_draw_held_laundry()
	if waiting and not has_laundry:
		_draw_waiting_bubble(Vector2(2.0, -82.0))


func _draw_vector_body() -> void:
	var line := 3.0
	# Legs.
	for lx in [-11.0, 3.0]:
		var leg := Rect2(lx, 18.0, 8.0, 20.0)
		Style.gradient_round_rect(self, leg.grow(line), 5.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, leg, 5.0, Color("#3b4a8f"), Color("#22305f"), 4)
	# Body (shirt).
	var body := Rect2(-18.0, -14.0, 36.0, 38.0)
	Style.gradient_round_rect(self, body.grow(line), 13.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 6)
	Style.gradient_round_rect(self, body, 13.0, shirt.lightened(0.18), shirt.darkened(0.16), 6)
	# Arms/hands.
	for side in [-1.0, 1.0]:
		draw_circle(Vector2(22.0 * side, 3.0), 7.5, Style.OUTLINE_DEEP)
		draw_circle(Vector2(22.0 * side, 3.0), 5.5, skin)
	# Head.
	var hc := Vector2(0.0, -34.0)
	draw_circle(hc, 18.0 + line * 1.2, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, hc, 18.0, skin.lightened(0.10), skin.darkened(0.10))
	if facing == "back":
		# Hair covers the back of the head; ears peek out at the sides.
		Style.fill_ellipse(self, hc + Vector2(0.0, -2.0), Vector2(17.0, 17.5), Style.OUTLINE_DEEP)
		Style.fill_ellipse(self, hc + Vector2(0.0, -2.0), Vector2(15.0, 15.5), hair)
		draw_circle(hc + Vector2(-15.0, 3.0), 3.0, Style.OUTLINE_DEEP)
		draw_circle(hc + Vector2(15.0, 3.0), 3.0, Style.OUTLINE_DEEP)
		draw_circle(hc + Vector2(-15.0, 3.0), 2.0, skin.darkened(0.10))
		draw_circle(hc + Vector2(15.0, 3.0), 2.0, skin.darkened(0.10))
	else:
		# Hair cap.
		Style.fill_ellipse(self, hc + Vector2(0.0, -9.0), Vector2(15.5, 9.0), hair)
		# Face.
		draw_circle(hc + Vector2(-6.0, 0.0), 2.6, Style.OUTLINE_DEEP)
		draw_circle(hc + Vector2(6.0, 0.0), 2.6, Style.OUTLINE_DEEP)
		draw_arc(hc + Vector2(0.0, 4.0), 6.0, 0.25, PI - 0.25, 10, Style.OUTLINE_DEEP, 2.6, true)
		draw_circle(hc + Vector2(-11.0, 5.0), 2.6, Color(1.0, 0.45, 0.45, 0.35))
		draw_circle(hc + Vector2(11.0, 5.0), 2.6, Color(1.0, 0.45, 0.45, 0.35))


func _draw_held_laundry() -> void:
	var bc := Vector2(0.0, 14.0)
	for layer in 2:
		var rect := Rect2(bc.x - 16.0, bc.y - 10.0 + float(layer) * 8.0, 32.0, 8.0)
		Style.gradient_round_rect(self, rect.grow(2.0), 4.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, rect, 3.5, Color("#ffffff"), Color("#b8d6ee"), 4)
	var ribbon := Rect2(bc.x - 4.0, bc.y - 12.0, 8.0, 20.0)
	Style.gradient_round_rect(self, ribbon, 2.5, Color("#ffd45e"), Color("#e29a1c"), 4)


## Waiting bubble: white card with a folded clothes icon.
func _draw_waiting_bubble(wbc: Vector2) -> void:
	var bubble := Rect2(wbc.x - 25.0, wbc.y - 20.0, 50.0, 40.0)
	Style.gradient_round_rect(self, Rect2(bubble.position + Vector2(0.0, 4.0), bubble.size), 14.0, Color(0.02, 0.02, 0.10, 0.30), Color(0.02, 0.02, 0.10, 0.18), 6)
	Style.gradient_round_rect(self, bubble, 14.0, Color("#ffffff"), Color("#e3eefc"), 6)
	Style.outline_round_rect(self, bubble, 14.0, Color("#22406f"), 3.5, 6)
	draw_colored_polygon(PackedVector2Array([
		wbc + Vector2(-9.0, 20.0), wbc + Vector2(2.0, 32.0), wbc + Vector2(11.0, 20.0),
	]), Color("#22406f"))
	draw_colored_polygon(PackedVector2Array([
		wbc + Vector2(-6.0, 18.0), wbc + Vector2(2.0, 27.0), wbc + Vector2(8.0, 18.0),
	]), Color("#eef5ff"))
	# Folded stack icon.
	for layer in 2:
		var r2 := Rect2(wbc.x - 13.0, wbc.y - 9.0 + float(layer) * 8.0, 26.0, 8.5)
		Style.gradient_round_rect(self, r2, 3.5, Color("#4aa3ff"), Color("#246a9c"), 4)
		draw_line(Vector2(r2.position.x + 4.0, r2.position.y + 4.0), Vector2(r2.end.x - 4.0, r2.position.y + 4.0), Color(1, 1, 1, 0.55), 1.8, true)
