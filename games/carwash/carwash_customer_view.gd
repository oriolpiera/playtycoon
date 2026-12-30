class_name CarwashCustomerView
extends Node2D
## Little vector-drawn customer waiting beside a bay while their car is washed.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/carwash/carwash_art.gd")

const SHIRTS := ["#ff7a59", "#4aa3ff", "#56c271", "#b07cff", "#ffb02e", "#ff5d8f"]
const HAIRS := ["#3b2a20", "#5c3b1e", "#1f2937", "#7a4a21", "#94a3b8"]
const SKINS := ["#ffe2c4", "#f2c59b", "#d9a273", "#b77a4c"]
const ART_KEYS := ["carwash_customer_a", "carwash_customer_b", "carwash_customer_c"]

var shirt := Color("#ff7a59")
var hair := Color("#3b2a20")
var skin := Color("#ffe2c4")
var art_key := "carwash_customer_a"
var facing := "front"  # "front" walking down/idle, "back" walking up
var happy := false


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
	happy = false
	queue_redraw()


func set_happy(value: bool) -> void:
	if happy == value:
		return
	happy = value
	queue_redraw()


func _draw() -> void:
	var line := 3.0
	# Shadow under the feet.
	Style.fill_ellipse(self, Vector2(0.0, 37.0), Vector2(22.0, 7.0), Color(0.02, 0.02, 0.10, 0.24))
	var art: Texture2D = null
	if facing == "back":
		art = Art.texture(art_key + "_back")
	if art == null:
		art = Art.texture(art_key)
	if art != null:
		Art.draw_bottom_centered(self, art, Vector2(0.0, 38.0), 102.0)
		_draw_ticket()
		return
	# Legs.
	for lx in [-10.0, 2.0]:
		var leg := Rect2(lx, 17.0, 8.0, 19.0)
		Style.gradient_round_rect(self, leg.grow(line), 5.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, leg, 5.0, Color("#3b4a8f"), Color("#22305f"), 4)
	# Body.
	var body := Rect2(-17.0, -14.0, 34.0, 36.0)
	Style.gradient_round_rect(self, body.grow(line), 12.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 6)
	Style.gradient_round_rect(self, body, 12.0, shirt.lightened(0.18), shirt.darkened(0.16), 6)
	# Arms and hands; one hand holds a wash ticket.
	for side in [-1.0, 1.0]:
		draw_circle(Vector2(21.0 * side, 2.0), 7.0, Style.OUTLINE_DEEP)
		draw_circle(Vector2(21.0 * side, 2.0), 5.2, skin)
	_draw_ticket()
	# Head.
	var hc := Vector2(0.0, -33.0)
	draw_circle(hc, 17.0 + line * 1.1, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, hc, 17.0, skin.lightened(0.10), skin.darkened(0.10))
	Style.fill_ellipse(self, hc + Vector2(0.0, -8.5), Vector2(14.5, 8.5), hair)
	if facing == "back":
		Style.fill_ellipse(self, hc + Vector2(0.0, -1.0), Vector2(15.0, 15.0), hair)
	else:
		draw_circle(hc + Vector2(-5.5, 0.0), 2.4, Style.OUTLINE_DEEP)
		draw_circle(hc + Vector2(5.5, 0.0), 2.4, Style.OUTLINE_DEEP)
		if happy:
			draw_arc(hc + Vector2(0.0, 3.0), 6.0, 0.15, PI - 0.15, 10, Style.OUTLINE_DEEP, 2.6, true)
		else:
			draw_arc(hc + Vector2(0.0, 4.0), 5.0, 0.25, PI - 0.25, 10, Style.OUTLINE_DEEP, 2.6, true)
		draw_circle(hc + Vector2(-10.5, 4.5), 2.4, Color(1.0, 0.45, 0.45, 0.32))
		draw_circle(hc + Vector2(10.5, 4.5), 2.4, Color(1.0, 0.45, 0.45, 0.32))


func _draw_ticket() -> void:
	# Ticket in the right hand.
	var ticket := Rect2(18.0, 12.0, 18.0, 12.0)
	Style.gradient_round_rect(self, ticket.grow(2.0), 4.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, ticket, 4.0, Color("#fff4a8"), Color("#e7c04f"), 4)
	draw_line(Vector2(23.0, 17.0), Vector2(31.0, 17.0), Color("#9c751c"), 2.0, true)
