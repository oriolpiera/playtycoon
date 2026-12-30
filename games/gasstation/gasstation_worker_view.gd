class_name GasstationWorkerView
extends Node2D
## Vector-drawn gas station crew: variant 0 is the player (red cap + blue
## overalls), 1 the pump attendant (orange cap + fuel nozzle), 2 the kiosk
## cashier (teal cap + coin), 3 the tanker supplier (yellow cap + fuel can).

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/gasstation/gasstation_art.gd")

const SKIN_TOP := Color("#ffe2c4")
const SKIN_BOTTOM := Color("#f2bd91")

var size := 114.0
var variant := 0
var facing := "front"  # "front" walking down/idle, "back" walking up


func setup(p_size: float, p_variant: int = 0) -> void:
	size = p_size
	variant = p_variant
	queue_redraw()


func set_facing(value: String) -> void:
	if facing == value:
		return
	facing = value
	queue_redraw()


func _art_key() -> String:
	match variant:
		1:
			return "gas_attendant_back" if facing == "back" else "gas_attendant_front"
		2:
			return "gas_cashier_front"
		3:
			return "gas_supplier_front"
		_:
			return "gas_worker_back" if facing == "back" else "gas_worker_front"


func appear() -> void:
	modulate.a = 0.0
	scale = Vector2(0.4, 0.4)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", Vector2(1.12, 1.12), 0.16).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_property(self, "modulate:a", 1.0, 0.12)
	var tw2 := create_tween()
	tw2.tween_interval(0.16)
	tw2.tween_property(self, "scale", Vector2.ONE, 0.10)


func _draw() -> void:
	var s := size
	var art := Art.texture(_art_key())
	if art != null:
		Style.fill_ellipse(self, Vector2(0.0, s * 0.46), Vector2(s * 0.28, s * 0.07), Color(0.02, 0.02, 0.10, 0.26))
		Art.draw_bottom_centered(self, art, Vector2(0.0, s * 0.46), s * 1.14)
		return
	var line := maxf(4.0, s * 0.045)
	# Shadow.
	Style.fill_ellipse(self, Vector2(0.0, s * 0.46), Vector2(s * 0.26, s * 0.07), Color(0.02, 0.02, 0.10, 0.26))
	# Shoes.
	for bx in [-0.13, 0.03]:
		var boot := Rect2(s * bx, s * 0.36, s * 0.11, s * 0.11)
		Style.gradient_round_rect(self, boot.grow(line * 0.5), s * 0.05, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, boot, s * 0.05, Color("#3c4a66"), Color("#222c42"), 4)
	# Arms and hands.
	for side in [-1.0, 1.0]:
		var arm := Rect2(s * (0.20 * side - 0.055), s * 0.02, s * 0.11, s * 0.22)
		Style.gradient_round_rect(self, arm.grow(line * 0.5), s * 0.06, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, arm, s * 0.06, Color("#d9ecff"), Color("#a9c6e4"), 4)
		draw_circle(Vector2(s * 0.20 * side, s * 0.25), s * 0.055 + line * 0.4, Style.OUTLINE_DEEP)
		draw_circle(Vector2(s * 0.20 * side, s * 0.25), s * 0.05, SKIN_BOTTOM)
	# Shirt body.
	var body := Rect2(-s * 0.20, -s * 0.04, s * 0.40, s * 0.42)
	Style.gradient_round_rect(self, body.grow(line * 0.5), s * 0.10, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 6)
	Style.gradient_round_rect(self, body, s * 0.10, Color("#f7fbff"), Color("#c7d9ec"), 6)
	# Overalls by variant.
	var overall_top := Color("#3f86d8")
	var overall_bottom := Color("#25589e")
	if variant == 1:
		overall_top = Color("#e89a45")
		overall_bottom = Color("#ad5f1c")
	elif variant == 2:
		overall_top = Color("#2fb3b0")
		overall_bottom = Color("#1b767c")
	elif variant == 3:
		overall_top = Color("#d8b23a")
		overall_bottom = Color("#93741a")
	var overalls := Rect2(-s * 0.16, s * 0.02, s * 0.32, s * 0.32)
	Style.gradient_round_rect(self, overalls, s * 0.05, overall_top, overall_bottom, 4)
	draw_line(Vector2(-s * 0.10, -s * 0.02), Vector2(-s * 0.10, s * 0.03), overall_bottom, s * 0.03, true)
	draw_line(Vector2(s * 0.10, -s * 0.02), Vector2(s * 0.10, s * 0.03), overall_bottom, s * 0.03, true)
	draw_circle(Vector2(-s * 0.07, s * 0.10), s * 0.025, Color(1, 1, 1, 0.35))
	draw_circle(Vector2(s * 0.07, s * 0.10), s * 0.025, Color(1, 1, 1, 0.35))
	# Neck and head.
	Style.gradient_round_rect(self, Rect2(-s * 0.06, -s * 0.12, s * 0.12, s * 0.12), s * 0.04, SKIN_TOP, SKIN_BOTTOM, 4)
	_head(Vector2(0.0, -s * 0.25), s * 0.175, facing != "back")
	# Cap by variant.
	var cap_top := Color("#e85d5d")
	var cap_bottom := Color("#b43a3a")
	if variant == 1:
		cap_top = Color("#f0a955")
		cap_bottom = Color("#c2742c")
	elif variant == 2:
		cap_top = Color("#58cbc7")
		cap_bottom = Color("#2b8b90")
	elif variant == 3:
		cap_top = Color("#f2d35e")
		cap_bottom = Color("#b89022")
	var cap := Rect2(-s * 0.17, -s * 0.50, s * 0.34, s * 0.11)
	Style.gradient_round_rect(self, cap.grow(line * 0.45), s * 0.05, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, cap, s * 0.05, cap_top, cap_bottom, 4)
	# Cap brim (hidden from behind; back strap instead).
	if facing == "back":
		Style.gradient_round_rect(self, Rect2(-s * 0.13, -s * 0.445, s * 0.26, s * 0.05), s * 0.02, cap_bottom.lightened(0.05), cap_bottom.darkened(0.22), 4)
	else:
		var brim := PackedVector2Array([
			Vector2(-s * 0.19, -s * 0.40), Vector2(-s * 0.08, -s * 0.39),
			Vector2(-s * 0.14, -s * 0.35),
		])
		draw_colored_polygon(brim, Style.OUTLINE_DEEP)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-s * 0.175, -s * 0.405), Vector2(-s * 0.10, -s * 0.395),
			Vector2(-s * 0.14, -s * 0.37),
		]), cap_bottom)
	# Variant tools.
	if variant == 1:
		# Fuel nozzle.
		var nz := Vector2(s * 0.29, s * 0.10)
		Style.gradient_round_rect(self, Rect2(nz.x - s * 0.06, nz.y - s * 0.10, s * 0.12, s * 0.20), s * 0.04, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, Rect2(nz.x - s * 0.045, nz.y - s * 0.085, s * 0.09, s * 0.15), s * 0.03, Color("#ff7a59"), Color("#c23c22"), 4)
		draw_line(nz + Vector2(s * 0.0, s * 0.10), nz + Vector2(s * 0.08, s * 0.22), Style.OUTLINE_DEEP, s * 0.045, true)
	elif variant == 2:
		# Coin / kiosk token.
		var cc := Vector2(s * 0.29, s * 0.16)
		draw_circle(cc, s * 0.10 + line * 0.5, Style.OUTLINE_DEEP)
		Style.gradient_circle(self, cc, s * 0.09, Color("#ffe27a"), Color("#e8a318"))
		draw_arc(cc, s * 0.055, 0.0, TAU, 18, Color("#b8780d"), maxf(2.0, s * 0.022), true)
	elif variant == 3:
		# Fuel can with drop.
		var fc := Vector2(s * 0.29, s * 0.12)
		Style.gradient_round_rect(self, Rect2(fc.x - s * 0.09, fc.y - s * 0.09, s * 0.18, s * 0.22), s * 0.05, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, Rect2(fc.x - s * 0.075, fc.y - s * 0.075, s * 0.15, s * 0.19), s * 0.04, Color("#e4553f"), Color("#9c2c1d"), 4)
		var drop := PackedVector2Array([
			fc + Vector2(0.0, -s * 0.06), fc + Vector2(s * 0.045, s * 0.02),
			fc + Vector2(0.0, s * 0.07), fc + Vector2(-s * 0.045, s * 0.02),
		])
		draw_colored_polygon(drop, Color("#fff3c4"))


func _head(center: Vector2, radius: float, show_face: bool = true) -> void:
	draw_circle(center, radius + radius * 0.26, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, center, radius, SKIN_TOP, SKIN_BOTTOM)
	if not show_face:
		# Back of the head: hair under the cap, no facial features.
		Style.fill_ellipse(self, center + Vector2(0.0, radius * 0.24), Vector2(radius * 0.74, radius * 0.55), Color("#3b2a20"))
		draw_circle(center + Vector2(-radius * 0.98, radius * 0.12), radius * 0.2, SKIN_TOP)
		draw_circle(center + Vector2(radius * 0.98, radius * 0.12), radius * 0.2, SKIN_TOP)
		return
	var eye_r := maxf(2.2, radius * 0.15)
	draw_circle(center + Vector2(-radius * 0.36, -radius * 0.08), eye_r, Style.OUTLINE_DEEP)
	draw_circle(center + Vector2(radius * 0.36, -radius * 0.08), eye_r, Style.OUTLINE_DEEP)
	draw_arc(center + Vector2(0.0, radius * 0.16), radius * 0.42, 0.25, PI - 0.25, 12, Style.OUTLINE_DEEP, maxf(2.4, radius * 0.13), true)
	draw_circle(center + Vector2(-radius * 0.62, radius * 0.22), maxf(2.5, radius * 0.14), Color(1.0, 0.45, 0.45, 0.35))
	draw_circle(center + Vector2(radius * 0.62, radius * 0.22), maxf(2.5, radius * 0.14), Color(1.0, 0.45, 0.45, 0.35))
