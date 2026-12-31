class_name SupermarketCustomerView
extends Node2D
## Little vector-drawn shopper for the supermarket aisles and checkout queue.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/supermarket/supermarket_art.gd")

const SHIRTS := ["#ff7a59", "#4aa3ff", "#56c271", "#b07cff", "#ffb02e", "#ff5d8f"]
const HAIRS := ["#3b2a20", "#5c3b1e", "#1f2937", "#7a4a21", "#94a3b8"]
const SKINS := ["#ffe2c4", "#f2c59b", "#d9a273", "#b77a4c"]
const ART_KEYS := ["supermarket_customer_a", "supermarket_customer_b", "supermarket_customer_c"]

var shirt := Color("#ff7a59")
var hair := Color("#3b2a20")
var skin := Color("#ffe2c4")
var art_key := "supermarket_customer_a"
var facing := "front"  # "front" walking down/idle, "back" walking up
var last_drawn_facing := ""
var last_drawn_sprite := ""
var has_item := false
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


func set_has_item(value: bool) -> void:
	if has_item == value:
		return
	has_item = value
	queue_redraw()


func _draw() -> void:
	last_drawn_facing = facing
	last_drawn_sprite = ""
	var line := 3.0
	# Shadow under the feet.
	Style.fill_ellipse(self, Vector2(0.0, 38.0), Vector2(23.0, 7.0), Color(0.02, 0.02, 0.10, 0.26))
	var art: Texture2D = null
	var sprite_key := art_key
	if facing == "back":
		art = Art.texture(art_key + "_back")
		if art != null:
			sprite_key = art_key + "_back"
	if art == null:
		art = Art.texture(art_key)
	if art != null:
		last_drawn_sprite = sprite_key
		Art.draw_bottom_centered(self, art, Vector2(0.0, 38.0), 102.0)
		if has_item:
			_draw_item_basket()
		if waiting and has_item:
			_draw_waiting_bubble()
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
	if facing == "back":
		_draw_head_back(hc, line)
	else:
		_draw_head_front(hc, line)
	# Shopping basket/carton in hands once the shopper picked an item.
	if has_item:
		_draw_item_basket()
	# Waiting bubble at the checkout: white card with a grocery bag icon.
	if waiting and has_item:
		_draw_waiting_bubble()


func _draw_head_front(hc: Vector2, line: float) -> void:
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


func _draw_head_back(hc: Vector2, line: float) -> void:
	# Back of the head: ears at the sides, full hair cap, no face.
	for side in [-1.0, 1.0]:
		draw_circle(hc + Vector2(17.5 * side, 1.0), 5.0, Style.OUTLINE_DEEP)
		draw_circle(hc + Vector2(17.5 * side, 1.0), 3.6, skin.darkened(0.08))
	draw_circle(hc, 18.0 + line * 1.2, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, hc, 18.0, skin.lightened(0.10), skin.darkened(0.10))
	Style.fill_ellipse(self, hc + Vector2(0.0, -2.0), Vector2(16.8, 17.2), hair)
	Style.fill_ellipse(self, hc + Vector2(0.0, 13.0), Vector2(7.0, 4.0), skin.darkened(0.08))


func _draw_item_basket() -> void:
	var basket := Rect2(-15.0, 2.0, 30.0, 20.0)
	Style.gradient_round_rect(self, basket.grow(2.5), 5.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, basket, 5.0, Color("#d9a86c"), Color("#9d6b38"), 4)
	draw_arc(Vector2(0.0, 2.0), 10.0, PI, TAU, 10, Style.OUTLINE_DEEP, 4.0, true)
	# Groceries peeking out: a green apple and red carton.
	draw_circle(Vector2(-7.0, 2.0), 6.5, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, Vector2(-7.0, 2.0), 4.8, Color("#8fe06a"), Color("#3f9a54"))
	var pack := Rect2(4.0, -4.0, 12.0, 12.0)
	Style.gradient_round_rect(self, pack.grow(1.8), 3.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 3)
	Style.gradient_round_rect(self, pack, 3.0, Color("#ff7a59"), Color("#c9462b"), 3)


func _draw_waiting_bubble() -> void:
	var bc := Vector2(2.0, -80.0)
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
	# Grocery bag icon.
	var bag := Rect2(bc.x - 11.0, bc.y - 6.0, 22.0, 18.0)
	Style.gradient_round_rect(self, bag.grow(2.0), 4.0, Color("#22406f"), Color("#22406f"), 4)
	Style.gradient_round_rect(self, bag, 4.0, Color("#fffdf6"), Color("#e0d5c0"), 4)
	draw_arc(Vector2(bc.x, bc.y - 6.0), 7.0, PI, TAU, 8, Color("#22406f"), 3.2, true)
	draw_line(Vector2(bc.x - 5.0, bc.y + 1.0), Vector2(bc.x + 5.0, bc.y + 1.0), Color("#7bd06a"), 3.0, true)
