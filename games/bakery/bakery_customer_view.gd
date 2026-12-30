class_name BakeryCustomerView
extends Node2D
## Little customer for the bakery queue: sprite when available, vector
## fallback otherwise. Waits with a bread demand bubble and leaves holding a
## fresh loaf once served. Supports front/back facing for walk cycles.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/bakery/bakery_art.gd")

const SHIRTS := ["#ff7a59", "#4aa3ff", "#56c271", "#b07cff", "#ffb02e", "#ff5d8f"]
const HAIRS := ["#3b2a20", "#5c3b1e", "#1f2937", "#7a4a21", "#94a3b8"]
const SKINS := ["#ffe2c4", "#f2c59b", "#d9a273", "#b77a4c"]
const ART_KEYS := ["bakery_customer_a", "bakery_customer_b", "bakery_customer_c"]

var shirt := Color("#ff7a59")
var hair := Color("#3b2a20")
var skin := Color("#ffe2c4")
var art_key := "bakery_customer_a"
var facing := "front"  # "front" walking down/idle, "back" walking up
var has_bread := false
var waiting := false


func setup(seed_value: int) -> void:
	shirt = Color(SHIRTS[posmod(seed_value * 5 + 1, SHIRTS.size())])
	hair = Color(HAIRS[posmod(seed_value * 3 + 2, HAIRS.size())])
	skin = Color(SKINS[posmod(seed_value * 7 + 3, SKINS.size())])
	art_key = ART_KEYS[posmod(seed_value, ART_KEYS.size())]
	queue_redraw()


func set_facing(value: String) -> void:
	if facing == value:
		return
	facing = value
	queue_redraw()


func set_waiting(value: bool) -> void:
	if waiting == value:
		return
	waiting = value
	queue_redraw()


func set_has_bread(value: bool) -> void:
	if has_bread == value:
		return
	has_bread = value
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
		if has_bread:
			_draw_held_bread()
		if waiting and not has_bread:
			_draw_demand_bubble(Vector2(2.0, -94.0))
		return
	# Legs.
	for lx in [-11.0, 3.0]:
		var leg := Rect2(lx, 18.0, 8.0, 20.0)
		Style.gradient_round_rect(self, leg.grow(line), 5.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, leg, 5.0, Color("#5b4636"), Color("#35261c"), 4)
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
		# Back view: hair covers the head, no face.
		Style.fill_ellipse(self, hc + Vector2(0.0, -2.0), Vector2(17.0, 16.0), hair)
	else:
		# Hair cap.
		Style.fill_ellipse(self, hc + Vector2(0.0, -9.0), Vector2(15.5, 9.0), hair)
		# Face.
		draw_circle(hc + Vector2(-6.0, 0.0), 2.6, Style.OUTLINE_DEEP)
		draw_circle(hc + Vector2(6.0, 0.0), 2.6, Style.OUTLINE_DEEP)
		draw_arc(hc + Vector2(0.0, 4.0), 6.0, 0.25, PI - 0.25, 10, Style.OUTLINE_DEEP, 2.6, true)
		draw_circle(hc + Vector2(-11.0, 5.0), 2.6, Color(1.0, 0.45, 0.45, 0.35))
		draw_circle(hc + Vector2(11.0, 5.0), 2.6, Color(1.0, 0.45, 0.45, 0.35))
	if has_bread:
		_draw_held_bread()
	if waiting and not has_bread:
		_draw_demand_bubble(Vector2(2.0, -80.0))


func _draw_held_bread() -> void:
	var lc := Vector2(0.0, 8.0)
	var loaf := Rect2(lc.x - 15.0, lc.y - 9.0, 30.0, 20.0)
	Style.gradient_round_rect(self, loaf.grow(2.5), 9.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 6)
	Style.gradient_round_rect(self, loaf, 9.0, Color("#ffd98a"), Color("#d28a36"), 6)
	draw_line(lc + Vector2(-7.0, -2.0), lc + Vector2(-1.0, 4.0), Color("#a8621f"), 2.2, true)
	draw_line(lc + Vector2(1.0, -3.0), lc + Vector2(7.0, 3.0), Color("#a8621f"), 2.2, true)


## Demand bubble while waiting in line: white card with a bread loaf icon.
func _draw_demand_bubble(bc: Vector2) -> void:
	var bubble := Rect2(bc.x - 24.0, bc.y - 19.0, 48.0, 38.0)
	Style.gradient_round_rect(self, Rect2(bubble.position + Vector2(0.0, 4.0), bubble.size), 14.0, Color(0.02, 0.02, 0.10, 0.30), Color(0.02, 0.02, 0.10, 0.18), 6)
	Style.gradient_round_rect(self, bubble, 14.0, Color("#ffffff"), Color("#e3eefc"), 6)
	Style.outline_round_rect(self, bubble, 14.0, Color("#6b3d20"), 3.5, 6)
	draw_colored_polygon(PackedVector2Array([
		bc + Vector2(-8.0, 19.0), bc + Vector2(2.0, 31.0), bc + Vector2(10.0, 19.0),
	]), Color("#6b3d20"))
	draw_colored_polygon(PackedVector2Array([
		bc + Vector2(-5.0, 17.0), bc + Vector2(2.0, 26.0), bc + Vector2(7.0, 17.0),
	]), Color("#eef5ff"))
	# Bread icon.
	var ic := bc + Vector2(0.0, 2.0)
	var icon := Rect2(ic.x - 15.0, ic.y - 10.0, 30.0, 21.0)
	Style.gradient_round_rect(self, icon.grow(2.0), 9.0, Color("#6b3d20"), Color("#6b3d20"), 6)
	Style.gradient_round_rect(self, icon, 9.0, Color("#ffd98a"), Color("#d28a36"), 6)
	draw_line(ic + Vector2(-7.0, -3.0), ic + Vector2(-1.0, 4.0), Color("#6b3d20"), 2.4, true)
	draw_line(ic + Vector2(1.0, -4.0), ic + Vector2(7.0, 3.0), Color("#6b3d20"), 2.4, true)
