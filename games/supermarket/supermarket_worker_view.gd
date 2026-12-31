class_name SupermarketWorkerView
extends Node2D
## Vector-drawn supermarket characters: variant 0 is the player (green apron
## and store cap), variant 1 the stocker (blue apron and cap).

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/supermarket/supermarket_art.gd")

const SKIN_TOP := Color("#ffe2c4")
const SKIN_BOTTOM := Color("#f2bd91")

var size := 118.0
var variant := 0
var facing := "front"  # "front" walking down/idle, "back" walking up
var last_drawn_facing := ""
var last_drawn_sprite := ""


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
	var key := "supermarket_manager"
	if facing == "front":
		key = "supermarket_manager_front"
		if variant == 1:
			key = "supermarket_manager_front_stocker"
	elif variant == 1:
		key = "supermarket_manager_stocker"
	return key


## Local drawing bounds of the active sprite (or vector fallback), including
## the ground shadow, used by camera edge-visibility tests.
func visual_local_rect() -> Rect2:
	var s := size
	var art := Art.texture(_art_key())
	if art != null:
		var h := s * 1.14
		var w := h * float(art.get_width()) / float(art.get_height())
		var top := s * 0.46 - h
		var bottom := s * 0.46 + s * 0.07
		return Rect2(-w * 0.5, top, w, bottom - top)
	var line := maxf(4.0, s * 0.045)
	var half_w := s * 0.2775
	var top := -s * 0.47 - line * 0.4
	var bottom := s * 0.46 + s * 0.07
	return Rect2(-half_w, top, half_w * 2.0, bottom - top)


func _draw() -> void:
	last_drawn_facing = facing
	last_drawn_sprite = ""
	var s := size
	var art_key := _art_key()
	var art := Art.texture(art_key)
	if art != null:
		last_drawn_sprite = art_key
		Style.fill_ellipse(self, Vector2(0.0, s * 0.46), Vector2(s * 0.26, s * 0.07), Color(0.02, 0.02, 0.10, 0.26))
		Art.draw_bottom_centered(self, art, Vector2(0.0, s * 0.46), s * 1.14)
		return
	var line := maxf(4.0, s * 0.045)
	# Shadow.
	Style.fill_ellipse(self, Vector2(0.0, s * 0.46), Vector2(s * 0.26, s * 0.07), Color(0.02, 0.02, 0.10, 0.26))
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
	# Apron by variant: player green, stocker blue.
	var apron_top := Color("#4f9a6b")
	var apron_bottom := Color("#2c6b46")
	if variant == 1:
		apron_top = Color("#5aa8e0")
		apron_bottom = Color("#2b6fa8")
	elif variant == 2:
		apron_top = Color("#e89a45")
		apron_bottom = Color("#ad5f1c")
	if facing == "back":
		# From behind only the apron waist tie and crossed neck straps show.
		draw_line(Vector2(-s * 0.18, s * 0.12), Vector2(s * 0.18, s * 0.12), apron_bottom, s * 0.035, true)
		draw_line(Vector2(-s * 0.11, -s * 0.03), Vector2(s * 0.08, s * 0.13), apron_bottom, s * 0.025, true)
		draw_line(Vector2(s * 0.11, -s * 0.03), Vector2(-s * 0.08, s * 0.13), apron_bottom, s * 0.025, true)
	else:
		var apron := Rect2(-s * 0.15, s * 0.03, s * 0.30, s * 0.31)
		Style.gradient_round_rect(self, apron, s * 0.05, apron_top, apron_bottom, 4)
		draw_line(Vector2(-s * 0.10, -s * 0.02), Vector2(-s * 0.10, s * 0.04), apron_bottom, s * 0.03, true)
		draw_line(Vector2(s * 0.10, -s * 0.02), Vector2(s * 0.10, s * 0.04), apron_bottom, s * 0.03, true)
	# Neck and head.
	Style.gradient_round_rect(self, Rect2(-s * 0.06, -s * 0.12, s * 0.12, s * 0.12), s * 0.04, SKIN_TOP, SKIN_BOTTOM, 4)
	if facing == "back":
		_head_back(Vector2(0.0, -s * 0.25), s * 0.175)
	else:
		_head(Vector2(0.0, -s * 0.25), s * 0.175)
	# Store cap: band plus brim (brim and logo only visible from the front).
	var cap_top := Color("#57a86a") if variant == 0 else Color("#5aa8e0")
	var cap_bottom := Color("#2f6b3e") if variant == 0 else Color("#2b6fa8")
	var cap := Rect2(-s * 0.17, -s * 0.47, s * 0.34, s * 0.11)
	Style.gradient_round_rect(self, cap.grow(line * 0.4), s * 0.05, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, cap, s * 0.05, cap_top, cap_bottom, 4)
	if facing == "back":
		# Adjuster strap across the back opening of the cap.
		draw_line(Vector2(-s * 0.06, -s * 0.41), Vector2(s * 0.06, -s * 0.41), cap_bottom.darkened(0.25), s * 0.025, true)
		draw_circle(Vector2(0.0, -s * 0.42), s * 0.02, cap_bottom.lightened(0.2))
	else:
		var brim := Rect2(s * 0.04, -s * 0.37, s * 0.22, s * 0.05)
		Style.gradient_round_rect(self, brim.grow(line * 0.35), s * 0.03, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, brim, s * 0.03, cap_top, cap_bottom, 4)
		draw_circle(Vector2(0.0, -s * 0.42), s * 0.035, Color("#fffdf6"))


func _head(center: Vector2, radius: float) -> void:
	draw_circle(center, radius + radius * 0.26, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, center, radius, SKIN_TOP, SKIN_BOTTOM)
	var eye_r := maxf(2.2, radius * 0.15)
	draw_circle(center + Vector2(-radius * 0.36, -radius * 0.08), eye_r, Style.OUTLINE_DEEP)
	draw_circle(center + Vector2(radius * 0.36, -radius * 0.08), eye_r, Style.OUTLINE_DEEP)
	draw_arc(center + Vector2(0.0, radius * 0.16), radius * 0.42, 0.25, PI - 0.25, 12, Style.OUTLINE_DEEP, maxf(2.4, radius * 0.13), true)
	draw_circle(center + Vector2(-radius * 0.62, radius * 0.22), maxf(2.5, radius * 0.14), Color(1.0, 0.45, 0.45, 0.35))
	draw_circle(center + Vector2(radius * 0.62, radius * 0.22), maxf(2.5, radius * 0.14), Color(1.0, 0.45, 0.45, 0.35))


func _head_back(center: Vector2, radius: float) -> void:
	# Back of the head: ears at the sides, hair covering the skull, no face.
	for side in [-1.0, 1.0]:
		draw_circle(center + Vector2(radius * 0.98 * side, radius * 0.06), radius * 0.24, Style.OUTLINE_DEEP)
		draw_circle(center + Vector2(radius * 0.98 * side, radius * 0.06), radius * 0.18, SKIN_BOTTOM)
	draw_circle(center, radius + radius * 0.26, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, center, radius, SKIN_TOP, SKIN_BOTTOM)
	# Hair covers the back of the head down to the nape.
	Style.fill_ellipse(self, center + Vector2(0.0, -radius * 0.16), Vector2(radius * 0.94, radius * 0.88), Color("#3b2a20"))
	Style.fill_ellipse(self, center + Vector2(0.0, radius * 0.84), Vector2(radius * 0.46, radius * 0.22), SKIN_BOTTOM)
