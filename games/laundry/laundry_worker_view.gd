class_name LaundryWorkerView
extends Node2D
## Vector-drawn laundry crew (with optional AI sprites): player (teal apron,
## cap) plus helpers: 1 picker (green), 2 runner (orange), 3 folder (purple).
## Shows a small carried bundle over the arms when a helper or the player is
## carrying items. Supports front/back facing for walking.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/laundry/laundry_art.gd")

const SKIN_TOP := Color("#ffe2c4")
const SKIN_BOTTOM := Color("#f2bd91")
const BACK_HAIR := Color("#3b2a20")

var size := 118.0
var variant := 0
var carry_kind := ""
var facing := "front"  # "front" walking down/idle, "back" walking up


func setup(p_size: float, p_variant: int = 0) -> void:
	size = p_size
	variant = p_variant
	queue_redraw()


func set_carry(kind: String) -> void:
	if carry_kind == kind:
		return
	carry_kind = kind
	queue_redraw()


func set_facing(value: String) -> void:
	if facing == value:
		return
	facing = value
	queue_redraw()


func _art_texture() -> Texture2D:
	var suffix := ""
	match variant:
		1:
			suffix = "_picker"
		2:
			suffix = "_runner"
		3:
			suffix = "_folder"
	var keys: Array = []
	if facing == "back":
		keys.append("laundry_worker" + suffix)
		keys.append("laundry_worker")
	else:
		keys.append("laundry_worker_front" + suffix)
		keys.append("laundry_worker_front")
	for key in keys:
		var tex := Art.texture(str(key))
		if tex != null:
			return tex
	return null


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


func _apron_colors() -> Array:
	match variant:
		1:
			return [Color("#57a86a"), Color("#2f6b3e"), Color("#6fc27e"), Color("#3c8b4c")]
		2:
			return [Color("#e89a45"), Color("#ad5f1c"), Color("#f0a955"), Color("#c2742c")]
		3:
			return [Color("#9b7dd6"), Color("#5f469c"), Color("#b09ae8"), Color("#7459b5")]
		_:
			return [Color("#4aa3d8"), Color("#246a9c"), Color("#6fb8e8"), Color("#3578b5")]


func _draw() -> void:
	var s := size
	var line := maxf(4.0, s * 0.045)
	var cols := _apron_colors()
	var apron_top: Color = cols[0]
	var apron_bottom: Color = cols[1]
	var cap_top: Color = cols[2]
	var cap_bottom: Color = cols[3]
	# Shadow.
	Style.fill_ellipse(self, Vector2(0.0, s * 0.46), Vector2(s * 0.26, s * 0.07), Color(0.02, 0.02, 0.10, 0.26))
	var art := _art_texture()
	if art != null:
		Art.draw_bottom_centered(self, art, Vector2(0.0, s * 0.46), s * 1.14)
		if carry_kind != "":
			_draw_carry(Vector2(0.0, s * 0.18), s * 0.30, carry_kind, line)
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
	# Shirt / jacket body.
	var body := Rect2(-s * 0.20, -s * 0.04, s * 0.40, s * 0.42)
	Style.gradient_round_rect(self, body.grow(line * 0.5), s * 0.10, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 6)
	Style.gradient_round_rect(self, body, s * 0.10, Color("#fffdf6"), Color("#e3d6bd"), 6)
	# Apron.
	var apron := Rect2(-s * 0.15, s * 0.03, s * 0.30, s * 0.31)
	Style.gradient_round_rect(self, apron, s * 0.05, apron_top, apron_bottom, 4)
	draw_line(Vector2(-s * 0.10, -s * 0.02), Vector2(-s * 0.10, s * 0.04), apron_bottom, s * 0.03, true)
	draw_line(Vector2(s * 0.10, -s * 0.02), Vector2(s * 0.10, s * 0.04), apron_bottom, s * 0.03, true)
	if facing == "back":
		# Crossed apron ties on the back.
		draw_line(Vector2(-s * 0.09, s * 0.04), Vector2(s * 0.08, s * 0.20), apron_bottom.darkened(0.12), s * 0.028, true)
		draw_line(Vector2(s * 0.09, s * 0.04), Vector2(-s * 0.08, s * 0.20), apron_bottom.darkened(0.12), s * 0.028, true)
	else:
		# Pocket with a little folded cloth.
		var pocket := Rect2(-s * 0.09, s * 0.12, s * 0.18, s * 0.12)
		Style.gradient_round_rect(self, pocket, s * 0.03, apron_top.lightened(0.18), apron_top.darkened(0.10), 4)
		Style.gradient_round_rect(self, Rect2(-s * 0.06, s * 0.10, s * 0.12, s * 0.05), s * 0.02, Color("#ffffff"), Color("#d7e8f5"), 4)
	# Neck and head.
	Style.gradient_round_rect(self, Rect2(-s * 0.06, -s * 0.12, s * 0.12, s * 0.12), s * 0.04, SKIN_TOP, SKIN_BOTTOM, 4)
	_head(Vector2(0.0, -s * 0.25), s * 0.175, facing != "back")
	# Cap: player gets a taller folded cap, helpers a colored cap.
	var band := Rect2(-s * 0.16, -s * 0.52, s * 0.32, s * 0.12)
	Style.gradient_round_rect(self, band.grow(line * 0.5), s * 0.03, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, band, s * 0.03, Color("#ffffff"), Color("#dfe4ee"), 4)
	var cap := Rect2(-s * 0.17, -s * 0.49, s * 0.34, s * 0.11)
	Style.gradient_round_rect(self, cap.grow(line * 0.4), s * 0.04, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, cap, s * 0.04, cap_top, cap_bottom, 4)
	if facing == "back":
		# Rear cap closure instead of a front brim.
		Style.gradient_round_rect(self, Rect2(-s * 0.08, -s * 0.43, s * 0.16, s * 0.035), s * 0.015, cap_bottom.darkened(0.12), cap_bottom.darkened(0.25), 4)
	else:
		var brim := Rect2(-s * 0.24, -s * 0.40, s * 0.28, s * 0.055)
		Style.gradient_round_rect(self, brim.grow(line * 0.3), s * 0.03, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, brim, s * 0.03, cap_bottom.lightened(0.16), cap_bottom.darkened(0.08), 4)
	# Carried bundle in front.
	if carry_kind != "":
		_draw_carry(Vector2(0.0, s * 0.18), s * 0.30, carry_kind, line)


func _draw_carry(center: Vector2, r: float, kind: String, line: float) -> void:
	var carry_art := Art.texture("laundry_bundle_" + kind)
	if carry_art != null:
		Art.draw_bottom_centered(self, carry_art, center + Vector2(0.0, r * 0.62), r * 1.6)
		return
	if kind == "dirty":
		var sack := Rect2(center.x - r * 0.55, center.y - r * 0.35, r * 1.1, r * 0.95)
		Style.gradient_round_rect(self, sack.grow(line * 0.6), r * 0.3, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, sack, r * 0.28, Color("#8b6a8f"), Color("#5b3f64"), 4)
		draw_line(Vector2(center.x - r * 0.2, center.y - r * 0.35), Vector2(center.x - r * 0.4, center.y - r * 0.58), Color("#f2d27a"), line, true)
		draw_line(Vector2(center.x + r * 0.2, center.y - r * 0.35), Vector2(center.x + r * 0.4, center.y - r * 0.58), Color("#f2d27a"), line, true)
	elif kind == "wet":
		var body := Rect2(center.x - r * 0.52, center.y - r * 0.28, r * 1.04, r * 0.86)
		Style.gradient_round_rect(self, body.grow(line * 0.6), r * 0.28, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, body, r * 0.25, Color("#9fe0ff"), Color("#3f9fe0"), 4)
		for dx in [-0.24, 0.0, 0.24]:
			draw_circle(Vector2(center.x + r * dx, center.y + r * 0.64), r * 0.075, Color("#7fd0ff"))
	elif kind == "dry":
		var body2 := Rect2(center.x - r * 0.52, center.y - r * 0.28, r * 1.04, r * 0.86)
		Style.gradient_round_rect(self, body2.grow(line * 0.6), r * 0.28, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, body2, r * 0.25, Color("#fff4d4"), Color("#e2bd7e"), 4)
		draw_line(Vector2(center.x - r * 0.26, center.y + r * 0.06), Vector2(center.x + r * 0.2, center.y + r * 0.06), Color(0.5, 0.36, 0.2, 0.3), line * 0.7, true)
	elif kind == "folded":
		for layer in 2:
			var rect := Rect2(center.x - r * 0.52, center.y - r * 0.24 + float(layer) * r * 0.34, r * 1.04, r * 0.32)
			Style.gradient_round_rect(self, rect.grow(line * 0.5), r * 0.10, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
			Style.gradient_round_rect(self, rect, r * 0.09, Color("#ffffff"), Color("#a7cbe8"), 4)
		var ribbon := Rect2(center.x - r * 0.10, center.y - r * 0.26, r * 0.20, r * 0.68)
		Style.gradient_round_rect(self, ribbon, r * 0.05, Color("#ffd45e"), Color("#e29a1c"), 4)


func _head(center: Vector2, radius: float, show_face: bool = true) -> void:
	draw_circle(center, radius + radius * 0.26, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, center, radius, SKIN_TOP, SKIN_BOTTOM)
	if not show_face:
		# Back of the head: hair/nape instead of a face.
		Style.fill_ellipse(self, center + Vector2(0.0, radius * 0.34), Vector2(radius * 0.82, radius * 0.56), BACK_HAIR)
		draw_circle(center + Vector2(-radius * 0.42, radius * 0.12), maxf(1.8, radius * 0.12), SKIN_BOTTOM.darkened(0.12))
		draw_circle(center + Vector2(radius * 0.42, radius * 0.12), maxf(1.8, radius * 0.12), SKIN_BOTTOM.darkened(0.12))
		return
	var eye_r := maxf(2.2, radius * 0.15)
	draw_circle(center + Vector2(-radius * 0.36, -radius * 0.08), eye_r, Style.OUTLINE_DEEP)
	draw_circle(center + Vector2(radius * 0.36, -radius * 0.08), eye_r, Style.OUTLINE_DEEP)
	draw_arc(center + Vector2(0.0, radius * 0.16), radius * 0.42, 0.25, PI - 0.25, 12, Style.OUTLINE_DEEP, maxf(2.4, radius * 0.13), true)
	draw_circle(center + Vector2(-radius * 0.62, radius * 0.22), maxf(2.5, radius * 0.14), Color(1.0, 0.45, 0.45, 0.35))
	draw_circle(center + Vector2(radius * 0.62, radius * 0.22), maxf(2.5, radius * 0.14), Color(1.0, 0.45, 0.45, 0.35))
