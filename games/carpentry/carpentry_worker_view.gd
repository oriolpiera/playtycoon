class_name CarpentryWorkerView
extends Node2D
## Vector-drawn workshop characters: variant 0 is the player (orange leather
## apron + green cap), 1 the logger (green apron), 2 the sawyer (blue apron),
## 3 the runner (amber apron). Shows the carried log, plank or furniture.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/carpentry/carpentry_art.gd")

const SKIN_TOP := Color("#ffe2c4")
const SKIN_BOTTOM := Color("#f2bd91")

var size := 118.0
var variant := 0
var carry_kind := ""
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


func set_carry(kind: String) -> void:
	if carry_kind == kind:
		return
	carry_kind = kind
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
	var suffix := ""
	if variant == 1:
		suffix = "_logger"
	elif variant == 2:
		suffix = "_sawyer"
	elif variant == 3:
		suffix = "_runner"
	if facing == "front":
		return "carpentry_carpenter_front" + suffix
	return "carpentry_carpenter" + suffix


func _draw() -> void:
	var s := size
	var line := maxf(4.0, s * 0.045)
	var outline := Style.OUTLINE_DEEP
	# Shadow.
	Style.fill_ellipse(self, Vector2(0.0, s * 0.46), Vector2(s * 0.26, s * 0.07), Color(0.02, 0.02, 0.10, 0.26))
	var art := Art.texture(_art_key())
	if art != null:
		Art.draw_bottom_centered(self, art, Vector2(0.0, s * 0.46), s * 1.14)
		if carry_kind != "":
			_draw_carry(Vector2(0.0, s * 0.15), s)
		return
	# Work boots.
	for bx in [-0.13, 0.03]:
		var boot := Rect2(s * bx, s * 0.36, s * 0.11, s * 0.11)
		Style.gradient_round_rect(self, boot.grow(line * 0.5), s * 0.05, outline, outline, 4)
		Style.gradient_round_rect(self, boot, s * 0.05, Color("#6b4a32"), Color("#3c291b"), 4)
	# Arms and hands.
	for side in [-1.0, 1.0]:
		var arm := Rect2(s * (0.20 * side - 0.055), s * 0.02, s * 0.11, s * 0.22)
		Style.gradient_round_rect(self, arm.grow(line * 0.5), s * 0.06, outline, outline, 4)
		Style.gradient_round_rect(self, arm, s * 0.06, Color("#fff6e6"), Color("#e7d6ba"), 4)
		draw_circle(Vector2(s * 0.20 * side, s * 0.25), s * 0.055 + line * 0.4, outline)
		draw_circle(Vector2(s * 0.20 * side, s * 0.25), s * 0.05, SKIN_BOTTOM)
	# Shirt body.
	var body := Rect2(-s * 0.20, -s * 0.04, s * 0.40, s * 0.42)
	Style.gradient_round_rect(self, body.grow(line * 0.5), s * 0.10, outline, outline, 6)
	Style.gradient_round_rect(self, body, s * 0.10, Color("#fff8ea"), Color("#e6d5b8"), 6)
	# Leather apron by variant.
	var apron_top := Color("#e08a3c")
	var apron_bottom := Color("#a8581e")
	if variant == 1:
		apron_top = Color("#5aa86a")
		apron_bottom = Color("#2f7040")
	elif variant == 2:
		apron_top = Color("#5a9ae0")
		apron_bottom = Color("#2b62a8")
	elif variant == 3:
		apron_top = Color("#e8b145")
		apron_bottom = Color("#b07a1c")
	var apron := Rect2(-s * 0.15, s * 0.03, s * 0.30, s * 0.31)
	Style.gradient_round_rect(self, apron, s * 0.05, apron_top, apron_bottom, 4)
	draw_line(Vector2(-s * 0.10, -s * 0.02), Vector2(-s * 0.10, s * 0.04), apron_bottom, s * 0.03, true)
	draw_line(Vector2(s * 0.10, -s * 0.02), Vector2(s * 0.10, s * 0.04), apron_bottom, s * 0.03, true)
	# Tool belt.
	draw_line(Vector2(-s * 0.18, s * 0.16), Vector2(s * 0.18, s * 0.16), Color("#5b3d22"), s * 0.04, true)
	draw_circle(Vector2(s * 0.12, s * 0.16), s * 0.035, Color("#d9b25f"))
	# Neck and head.
	Style.gradient_round_rect(self, Rect2(-s * 0.06, -s * 0.12, s * 0.12, s * 0.12), s * 0.04, SKIN_TOP, SKIN_BOTTOM, 4)
	_head(Vector2(0.0, -s * 0.25), s * 0.175)
	# Cap by variant.
	var cap_top := Color("#57a86a")
	var cap_bottom := Color("#2f6b3e")
	if variant == 1:
		cap_top = Color("#6fc27e")
		cap_bottom = Color("#3c8b4c")
	elif variant == 2:
		cap_top = Color("#6fb2e8")
		cap_bottom = Color("#3578b5")
	elif variant == 3:
		cap_top = Color("#f0c060")
		cap_bottom = Color("#b98422")
	var cap := Rect2(-s * 0.17, -s * 0.47, s * 0.34, s * 0.11)
	Style.gradient_round_rect(self, cap.grow(line * 0.4), s * 0.05, outline, outline, 4)
	Style.gradient_round_rect(self, cap, s * 0.05, cap_top, cap_bottom, 4)
	var brim := Rect2(s * 0.04, -s * 0.37, s * 0.22, s * 0.05)
	Style.gradient_round_rect(self, brim.grow(line * 0.35), s * 0.03, outline, outline, 4)
	Style.gradient_round_rect(self, brim, s * 0.03, cap_top, cap_bottom, 4)
	draw_circle(Vector2(0.0, -s * 0.42), s * 0.035, Color("#fffdf6"))
	# Carried material held in front of the apron.
	if carry_kind != "":
		_draw_carry(Vector2(0.0, s * 0.15), s)


func _draw_carry(c: Vector2, s: float) -> void:
	var outline := Style.OUTLINE_DEEP
	if carry_kind == "logs":
		var log := Rect2(c.x - s * 0.22, c.y - s * 0.05, s * 0.44, s * 0.13)
		Style.gradient_round_rect(self, log.grow(2.5), s * 0.06, outline, outline, 4)
		Style.gradient_round_rect(self, log, s * 0.06, Color("#d09458"), Color("#965f2d"), 4)
		var end_c := Vector2(log.position.x + s * 0.04, c.y + s * 0.015)
		draw_circle(end_c, s * 0.072, outline)
		Style.gradient_circle(self, end_c, s * 0.058, Color("#f0c88e"), Color("#c98e52"))
	elif carry_kind == "planks":
		for i in 2:
			var plank := Rect2(c.x - s * 0.24, c.y - s * 0.07 + float(i) * s * 0.075, s * 0.48, s * 0.07)
			Style.gradient_round_rect(self, plank.grow(2.0), s * 0.025, outline, outline, 4)
			Style.gradient_round_rect(self, plank, s * 0.025, Color("#f0c88e"), Color("#c48d52"), 4)
	elif carry_kind == "furniture":
		var seat := Rect2(c.x - s * 0.18, c.y - s * 0.02, s * 0.36, s * 0.09)
		var back := Rect2(c.x - s * 0.18, c.y - s * 0.20, s * 0.10, s * 0.22)
		Style.gradient_round_rect(self, seat.grow(2.2), s * 0.03, outline, outline, 4)
		Style.gradient_round_rect(self, seat, s * 0.03, Color("#eab47c"), Color("#b4763d"), 4)
		Style.gradient_round_rect(self, back.grow(2.2), s * 0.03, outline, outline, 4)
		Style.gradient_round_rect(self, back, s * 0.03, Color("#e0a468"), Color("#a76d36"), 4)
		for lx in [-0.14, 0.08]:
			var leg := Rect2(c.x + s * lx, c.y + s * 0.06, s * 0.055, s * 0.11)
			Style.gradient_round_rect(self, leg, s * 0.02, Color("#b9804c"), Color("#84512a"), 4)


func _head(center: Vector2, radius: float) -> void:
	var outline := Style.OUTLINE_DEEP
	draw_circle(center, radius + radius * 0.26, outline)
	Style.gradient_circle(self, center, radius, SKIN_TOP, SKIN_BOTTOM)
	var eye_r := maxf(2.2, radius * 0.15)
	draw_circle(center + Vector2(-radius * 0.36, -radius * 0.08), eye_r, outline)
	draw_circle(center + Vector2(radius * 0.36, -radius * 0.08), eye_r, outline)
	draw_arc(center + Vector2(0.0, radius * 0.16), radius * 0.42, 0.25, PI - 0.25, 12, outline, maxf(2.4, radius * 0.13), true)
	draw_circle(center + Vector2(-radius * 0.62, radius * 0.22), maxf(2.5, radius * 0.14), Color(1.0, 0.45, 0.45, 0.35))
	draw_circle(center + Vector2(radius * 0.62, radius * 0.22), maxf(2.5, radius * 0.14), Color(1.0, 0.45, 0.45, 0.35))
