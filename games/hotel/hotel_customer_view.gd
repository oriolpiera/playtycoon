class_name HotelCustomerView
extends Node2D
## Little guest for the hotel reception queue and rooms: AI/mascot sprite when
## available, vector fallback otherwise. The waiting demand bubble and the
## held key stay vector so gameplay read stays crisp. Directional facing rule:
## walking up shows the back sprite/view, walking down shows the front.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/hotel/hotel_art.gd")

const SHIRTS := ["#ff7a59", "#4aa3ff", "#56c271", "#b07cff", "#ffb02e", "#ff5d8f"]
const HAIRS := ["#3b2a20", "#5c3b1e", "#1f2937", "#7a4a21", "#94a3b8"]
const SKINS := ["#ffe2c4", "#f2c59b", "#d9a273", "#b77a4c"]
const ART_KEYS := ["guest_a", "guest_b", "guest_c"]

var shirt := Color("#ff7a59")
var hair := Color("#3b2a20")
var skin := Color("#ffe2c4")
var art_key := "guest_a"
var facing := "front"  # "front" walking down/idle, "back" walking up
var has_key := false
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


func set_has_key(value: bool) -> void:
	if has_key == value:
		return
	has_key = value
	queue_redraw()


func _draw() -> void:
	var line := 3.0
	# Shadow under the feet.
	Style.fill_ellipse(self, Vector2(0.0, 38.0), Vector2(23.0, 7.0), Color(0.02, 0.02, 0.10, 0.26))
	var art: Texture2D = null
	if facing == "back":
		art = Art.texture(art_key + "_back")
	if art == null:
		art = Art.texture(art_key)
	if art != null:
		Art.draw_bottom_centered(self, art, Vector2(0.0, 38.0), 102.0)
		if has_key:
			_draw_held_key()
		if waiting and not has_key:
			_draw_demand_bubble(Vector2(2.0, -94.0))
		return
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
	if facing == "back":
		# Back of the head: full hair cap, no face.
		Style.gradient_circle(self, hc, 18.0, hair.lightened(0.12), hair.darkened(0.22))
		Style.fill_ellipse(self, hc + Vector2(-5.0, -4.0), Vector2(6.0, 4.0), Color(1, 1, 1, 0.12))
	else:
		Style.gradient_circle(self, hc, 18.0, skin.lightened(0.10), skin.darkened(0.10))
		# Hair cap.
		Style.fill_ellipse(self, hc + Vector2(0.0, -9.0), Vector2(15.5, 9.0), hair)
		# Face.
		draw_circle(hc + Vector2(-6.0, 0.0), 2.6, Style.OUTLINE_DEEP)
		draw_circle(hc + Vector2(6.0, 0.0), 2.6, Style.OUTLINE_DEEP)
		draw_arc(hc + Vector2(0.0, 4.0), 6.0, 0.25, PI - 0.25, 10, Style.OUTLINE_DEEP, 2.6, true)
		draw_circle(hc + Vector2(-11.0, 5.0), 2.6, Color(1.0, 0.45, 0.45, 0.35))
		draw_circle(hc + Vector2(11.0, 5.0), 2.6, Color(1.0, 0.45, 0.45, 0.35))
	# Room key in hands once checked in.
	if has_key:
		_draw_held_key()
	# Demand bubble while waiting: white card with a key icon.
	if waiting and not has_key:
		_draw_demand_bubble(Vector2(2.0, -80.0))


func _draw_held_key() -> void:
	var kc := Vector2(0.0, 12.0)
	draw_circle(kc + Vector2(-7.0, 0.0), 6.5, Style.OUTLINE_DEEP)
	draw_circle(kc + Vector2(-7.0, 0.0), 4.0, Color("#ffe08a"))
	draw_line(kc + Vector2(-1.0, 0.0), kc + Vector2(17.0, 0.0), Style.OUTLINE_DEEP, 6.0, true)
	draw_line(kc + Vector2(-1.0, 0.0), kc + Vector2(17.0, 0.0), Color("#ffd45e"), 3.2, true)
	draw_line(kc + Vector2(12.0, 0.0), kc + Vector2(12.0, 6.0), Color("#ffd45e"), 3.2, true)
	draw_line(kc + Vector2(8.0, 0.0), kc + Vector2(8.0, 5.0), Color("#ffd45e"), 3.2, true)


func _draw_demand_bubble(bc: Vector2) -> void:
	var bubble := Rect2(bc.x - 24.0, bc.y - 19.0, 48.0, 38.0)
	Style.gradient_round_rect(self, Rect2(bubble.position + Vector2(0.0, 4.0), bubble.size), 14.0, Color(0.02, 0.02, 0.10, 0.30), Color(0.02, 0.02, 0.10, 0.18), 6)
	Style.gradient_round_rect(self, bubble, 14.0, Color("#ffffff"), Color("#e3eefc"), 6)
	Style.outline_round_rect(self, bubble, 14.0, Color("#22406f"), 3.5, 6)
	draw_colored_polygon(PackedVector2Array([
		bc + Vector2(-8.0, 19.0), bc + Vector2(2.0, 31.0), bc + Vector2(10.0, 19.0),
	]), Color("#22406f"))
	draw_colored_polygon(PackedVector2Array([
		bc + Vector2(-5.0, 17.0), bc + Vector2(2.0, 26.0), bc + Vector2(7.0, 17.0),
	]), Color("#eef5ff"))
	# Key icon.
	var kc2 := bc + Vector2(0.0, 1.0)
	draw_circle(kc2 + Vector2(-10.0, 0.0), 9.0, Color("#22406f"))
	draw_circle(kc2 + Vector2(-10.0, 0.0), 5.6, Color("#eef5ff"))
	draw_line(kc2 + Vector2(-3.0, 0.0), kc2 + Vector2(17.0, 0.0), Color("#22406f"), 6.0, true)
	draw_line(kc2 + Vector2(17.0, 0.0), kc2 + Vector2(17.0, 6.0), Color("#22406f"), 4.0, true)
	draw_line(kc2 + Vector2(11.0, 0.0), kc2 + Vector2(11.0, 5.0), Color("#22406f"), 4.0, true)
