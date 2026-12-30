class_name HotelWorkerView
extends Node2D
## Vector-drawn hotel characters: manager (player + helpers). Variant 0 is the
## player (red jacket), 1 the cleaner (green apron), 2 the attendant (orange
## apron), 3 an extra blue variant. AI sprites are used when available behind
## hotel_art.gd; the vector pass stays as fallback. Facing rule: walking up
## shows the back, walking down shows the front, horizontal keeps the facing.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/hotel/hotel_art.gd")

const SKIN_TOP := Color("#ffe2c4")
const SKIN_BOTTOM := Color("#f2bd91")

var size := 118.0
var variant := 0
var facing := "front"  # "front" walking down/idle, "back" walking up


func set_facing(value: String) -> void:
	if facing == value:
		return
	facing = value
	queue_redraw()


func setup(p_size: float, p_variant: int = 0) -> void:
	size = p_size
	variant = p_variant
	queue_redraw()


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


func _art_key() -> String:
	var key := "manager_front" if facing == "front" else "manager"
	if variant == 1:
		key += "_cleaner"
	elif variant == 2:
		key += "_attendant"
	elif variant == 3:
		key += "_blue"
	return key


## Local drawing bounds used for camera edge-visibility checks: actual texture
## dimensions when a sprite exists, otherwise the full vector pass extents
## (hat/toque top, arms and ground shadow).
func visual_bounds() -> Rect2:
	var s := size
	var art := Art.texture(_art_key())
	if art != null:
		var h := s * 1.14
		var w := h * float(art.get_width()) / float(art.get_height())
		return Rect2(-w * 0.5, s * 0.46 - h, w, h)
	var line := maxf(4.0, s * 0.045)
	var top := -s * 0.48 - line * 0.4
	if variant == 0:
		top = -s * 0.64 - (s * 0.10 + line * 0.5)
	var bottom := s * 0.53
	var half_w := s * 0.255 + line * 0.5
	return Rect2(-half_w, top, half_w * 2.0, bottom - top)


func _draw() -> void:
	var s := size
	var line := maxf(4.0, s * 0.045)
	# Shadow.
	Style.fill_ellipse(self, Vector2(0.0, s * 0.46), Vector2(s * 0.26, s * 0.07), Color(0.02, 0.02, 0.10, 0.26))
	var art := Art.texture(_art_key())
	if art != null:
		Art.draw_bottom_centered(self, art, Vector2(0.0, s * 0.46), s * 1.14)
		return
	# Shoes.
	for bx in [-0.13, 0.03]:
		var boot := Rect2(s * bx, s * 0.36, s * 0.11, s * 0.11)
		Style.gradient_round_rect(self, boot.grow(line * 0.5), s * 0.05, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, boot, s * 0.05, Color("#4a3a33"), Color("#2a211d"), 4)
	# Arms and hands.
	for side in [-1.0, 1.0]:
		var arm := Rect2(s * (0.20 * side - 0.055), s * 0.02, s * 0.11, s * 0.22)
		Style.gradient_round_rect(self, arm.grow(line * 0.5), s * 0.06, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, arm, s * 0.06, Color("#fffaf0"), Color("#e7dcc6"), 4)
		draw_circle(Vector2(s * 0.20 * side, s * 0.25), s * 0.055 + line * 0.4, Style.OUTLINE_DEEP)
		draw_circle(Vector2(s * 0.20 * side, s * 0.25), s * 0.05, SKIN_BOTTOM)
	# Jacket body.
	var body := Rect2(-s * 0.20, -s * 0.04, s * 0.40, s * 0.42)
	Style.gradient_round_rect(self, body.grow(line * 0.5), s * 0.10, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 6)
	Style.gradient_round_rect(self, body, s * 0.10, Color("#fffdf6"), Color("#e3d6bd"), 6)
	# Apron by variant.
	var apron_top := Color("#e85d5d")
	var apron_bottom := Color("#b43a3a")
	if variant == 1:
		apron_top = Color("#57a86a")
		apron_bottom = Color("#2f6b3e")
	elif variant == 2:
		apron_top = Color("#e89a45")
		apron_bottom = Color("#ad5f1c")
	elif variant == 3:
		apron_top = Color("#5aa8e0")
		apron_bottom = Color("#2b6fa8")
	var apron := Rect2(-s * 0.15, s * 0.03, s * 0.30, s * 0.31)
	Style.gradient_round_rect(self, apron, s * 0.05, apron_top, apron_bottom, 4)
	draw_line(Vector2(-s * 0.10, -s * 0.02), Vector2(-s * 0.10, s * 0.04), apron_bottom, s * 0.03, true)
	draw_line(Vector2(s * 0.10, -s * 0.02), Vector2(s * 0.10, s * 0.04), apron_bottom, s * 0.03, true)
	# Neck and head.
	Style.gradient_round_rect(self, Rect2(-s * 0.06, -s * 0.12, s * 0.12, s * 0.12), s * 0.04, SKIN_TOP, SKIN_BOTTOM, 4)
	_head(Vector2(0.0, -s * 0.25), s * 0.175, facing == "back")
	# Chef toque: band + puffy top.
	var band := Rect2(-s * 0.16, -s * 0.52, s * 0.32, s * 0.12)
	Style.gradient_round_rect(self, band.grow(line * 0.5), s * 0.03, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, band, s * 0.03, Color("#ffffff"), Color("#dfe4ee"), 4)
	if variant == 0:
		var puffs := [Vector2(-0.11, -0.60), Vector2(0.0, -0.64), Vector2(0.11, -0.60)]
		for p in puffs:
			draw_circle(Vector2(s * p.x, s * p.y), s * 0.10 + line * 0.5, Style.OUTLINE_DEEP)
		for p in puffs:
			Style.gradient_circle(self, Vector2(s * p.x, s * p.y), s * 0.10, Color("#ffffff"), Color("#e3e8f2"))
	else:
		# Helpers wear a coloured cap band instead of the tall toque.
		var cap_col_top := Color("#6fc27e") if variant == 1 else (Color("#f0a955") if variant == 2 else Color("#6fb2e8"))
		var cap_col_bottom := Color("#3c8b4c") if variant == 1 else (Color("#c2742c") if variant == 2 else Color("#3578b5"))
		var cap := Rect2(-s * 0.16, -s * 0.48, s * 0.32, s * 0.10)
		Style.gradient_round_rect(self, cap.grow(line * 0.4), s * 0.04, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, cap, s * 0.04, cap_col_top, cap_col_bottom, 4)


func _head(center: Vector2, radius: float, back: bool = false) -> void:
	draw_circle(center, radius + radius * 0.26, Style.OUTLINE_DEEP)
	if back:
		Style.gradient_circle(self, center, radius, Color("#5c3b1e"), Color("#3b2a20"))
		Style.fill_ellipse(self, center + Vector2(-radius * 0.22, -radius * 0.30), Vector2(radius * 0.42, radius * 0.24), Color(1, 1, 1, 0.12))
		return
	Style.gradient_circle(self, center, radius, SKIN_TOP, SKIN_BOTTOM)
	var eye_r := maxf(2.2, radius * 0.15)
	draw_circle(center + Vector2(-radius * 0.36, -radius * 0.08), eye_r, Style.OUTLINE_DEEP)
	draw_circle(center + Vector2(radius * 0.36, -radius * 0.08), eye_r, Style.OUTLINE_DEEP)
	draw_arc(center + Vector2(0.0, radius * 0.16), radius * 0.42, 0.25, PI - 0.25, 12, Style.OUTLINE_DEEP, maxf(2.4, radius * 0.13), true)
	draw_circle(center + Vector2(-radius * 0.62, radius * 0.22), maxf(2.5, radius * 0.14), Color(1.0, 0.45, 0.45, 0.35))
	draw_circle(center + Vector2(radius * 0.62, radius * 0.22), maxf(2.5, radius * 0.14), Color(1.0, 0.45, 0.45, 0.35))
