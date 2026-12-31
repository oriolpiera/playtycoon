class_name PizzeriaCustomerView
extends Node2D
## Little customer for the pizzeria counter queue: AI sprite when available,
## vector fallback otherwise. The waiting demand bubble and the held pizza box
## stay vector so gameplay read stays crisp.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/pizzeria/pizzeria_art.gd")

const SHIRTS := ["#ff7a59", "#4aa3ff", "#56c271", "#b07cff", "#ffb02e", "#ff5d8f"]
const HAIRS := ["#3b2a20", "#5c3b1e", "#1f2937", "#7a4a21", "#94a3b8"]
const SKINS := ["#ffe2c4", "#f2c59b", "#d9a273", "#b77a4c"]
const ART_KEYS := ["pizzeria_customer_a", "pizzeria_customer_b", "pizzeria_customer_c"]

var shirt := Color("#ff7a59")
var hair := Color("#3b2a20")
var skin := Color("#ffe2c4")
var art_key := "pizzeria_customer_a"
var facing := "front"  # "front" walking down/idle, "back" walking up
var has_pizza := false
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


func set_has_pizza(value: bool) -> void:
	if has_pizza == value:
		return
	has_pizza = value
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
		if has_pizza:
			_draw_held_pizza()
		if waiting and not has_pizza:
			# Clear the 102 px sprite head with the same bubble offset as bakery.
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
	Style.gradient_circle(self, hc, 18.0, skin.lightened(0.10), skin.darkened(0.10))
	# Hair cap.
	Style.fill_ellipse(self, hc + Vector2(0.0, -9.0), Vector2(15.5, 9.0), hair)
	# Face.
	draw_circle(hc + Vector2(-6.0, 0.0), 2.6, Style.OUTLINE_DEEP)
	draw_circle(hc + Vector2(6.0, 0.0), 2.6, Style.OUTLINE_DEEP)
	draw_arc(hc + Vector2(0.0, 4.0), 6.0, 0.25, PI - 0.25, 10, Style.OUTLINE_DEEP, 2.6, true)
	draw_circle(hc + Vector2(-11.0, 5.0), 2.6, Color(1.0, 0.45, 0.45, 0.35))
	draw_circle(hc + Vector2(11.0, 5.0), 2.6, Color(1.0, 0.45, 0.45, 0.35))
	# Pizza box in hands once served.
	if has_pizza:
		_draw_held_pizza()
	# Demand bubble while waiting in line: white card with a pizza icon.
	if waiting and not has_pizza:
		_draw_demand_bubble(Vector2(2.0, -80.0))


func _draw_held_pizza() -> void:
	var box := Rect2(-14.0, 2.0, 28.0, 17.0)
	Style.gradient_round_rect(self, box.grow(2.6), 4.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, box, 4.0, Color("#f6e3bc"), Color("#d3b37c"), 4)
	draw_circle(Vector2(0.0, 10.5), 5.5, Color("#d9432e"))
	draw_circle(Vector2(0.0, 10.5), 3.6, Color("#ffe07a"))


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
	# Pizza icon.
	var pc := bc + Vector2(0.0, 1.5)
	draw_circle(pc, 13.0, Color("#22406f"))
	Style.gradient_circle(self, pc, 10.5, Color("#f2c26d"), Color("#c88a3a"))
	draw_circle(pc, 7.6, Color("#d9432e"))
	draw_circle(pc, 6.0, Color("#ffe07a"))
	draw_circle(pc + Vector2(-3.0, -2.0), 1.8, Color("#d2372b"))
	draw_circle(pc + Vector2(2.8, 1.6), 1.8, Color("#d2372b"))
