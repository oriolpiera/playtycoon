class_name LumberWorkerView
extends Node2D
## Vector-drawn mill hand for the player (variant 0, orange high-visibility
## vest + yellow hard hat). Other machine automations are drawn by
## lumber_machine_view.gd; carried logs or planks are drawn as a tall stack
## above the head (inspired by one-worker carry-stack factory games).

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/lumber/lumber_art.gd")

const SKIN_TOP := Color("#ffe2c4")
const SKIN_BOTTOM := Color("#f2bd91")

var size := 118.0
var variant := 0
var carry_kind := ""
var carry_count := 0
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


func set_carry(kind: String, count: int = 1) -> void:
	if carry_kind == kind and carry_count == count:
		return
	carry_kind = kind
	carry_count = maxi(0, count) if kind != "" else 0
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
	return "lumber_worker_back" if facing == "back" else "lumber_worker_front"


func _draw() -> void:
	var s := size
	var line := maxf(4.0, s * 0.045)
	var outline := Style.OUTLINE_DEEP
	# Shadow.
	Style.fill_ellipse(self, Vector2(0.0, s * 0.46), Vector2(s * 0.26, s * 0.07), Color(0.02, 0.02, 0.10, 0.26))
	var worker_tex := Art.texture(_art_key())
	if worker_tex == null and facing == "back":
		worker_tex = Art.texture("lumber_worker_front")
	if worker_tex != null:
		Art.draw_bottom_centered(self, worker_tex, Vector2(0.0, s * 0.46), s * 1.14)
		if carry_kind != "" and carry_count > 0:
			_draw_carry_stack(Vector2(0.0, -s * 0.52), s)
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
	# High-visibility vest by variant.
	var vest_top := Color("#f08a3c")
	var vest_bottom := Color("#b8581e")
	if variant == 1:
		vest_top = Color("#5aa86a")
		vest_bottom = Color("#2f7040")
	elif variant == 2:
		vest_top = Color("#5a9ae0")
		vest_bottom = Color("#2b62a8")
	elif variant == 3:
		vest_top = Color("#e8b145")
		vest_bottom = Color("#b07a1c")
	elif variant == 4:
		vest_top = Color("#3fb6b0")
		vest_bottom = Color("#20706d")
	var vest := Rect2(-s * 0.15, s * 0.03, s * 0.30, s * 0.31)
	Style.gradient_round_rect(self, vest, s * 0.05, vest_top, vest_bottom, 4)
	# Reflective stripes.
	draw_line(Vector2(-s * 0.13, s * 0.14), Vector2(s * 0.13, s * 0.14), Color(1, 1, 0.86, 0.82), s * 0.032, true)
	draw_line(Vector2(-s * 0.13, s * 0.24), Vector2(s * 0.13, s * 0.24), Color(1, 1, 0.86, 0.82), s * 0.032, true)
	# Neck and head.
	Style.gradient_round_rect(self, Rect2(-s * 0.06, -s * 0.12, s * 0.12, s * 0.12), s * 0.04, SKIN_TOP, SKIN_BOTTOM, 4)
	_head(Vector2(0.0, -s * 0.25), s * 0.175)
	# Hard hat by variant.
	var hat_top := Color("#ffd45e")
	var hat_bottom := Color("#d89a1c")
	if variant == 1:
		hat_top = Color("#6fc27e")
		hat_bottom = Color("#3c8b4c")
	elif variant == 2:
		hat_top = Color("#6fb2e8")
		hat_bottom = Color("#3578b5")
	elif variant == 3:
		hat_top = Color("#f0c060")
		hat_bottom = Color("#b98422")
	elif variant == 4:
		hat_top = Color("#58c7c1")
		hat_bottom = Color("#2b8682")
	var dome := Style.circle_points(Vector2(0.0, -s * 0.37), s * 0.17)
	draw_colored_polygon(dome, outline)
	var dome_in := PackedVector2Array()
	for p in Style.circle_points(Vector2(0.0, -s * 0.37), s * 0.14):
		dome_in.append(p)
	Style.gradient_polygon(self, dome_in, hat_top, hat_bottom)
	var brim := Rect2(-s * 0.22, -s * 0.34, s * 0.44, s * 0.06)
	Style.gradient_round_rect(self, brim.grow(line * 0.4), s * 0.03, outline, outline, 4)
	Style.gradient_round_rect(self, brim, s * 0.03, hat_top, hat_bottom, 4)
	# Carried stack towering above the head.
	if carry_kind != "" and carry_count > 0:
		_draw_carry_stack(Vector2(0.0, -s * 0.52), s)


func _draw_carry_stack(base: Vector2, s: float) -> void:
	var outline := Style.OUTLINE_DEEP
	var shown := mini(carry_count, 6)
	if carry_kind == "logs":
		var w := s * 0.44
		var h := s * 0.13
		for i in shown:
			var y := base.y - float(i) * h * 0.86
			var log := Rect2(base.x - w * 0.5, y - h, w, h)
			Style.gradient_round_rect(self, log.grow(2.5), h * 0.5, outline, outline, 4)
			Style.gradient_round_rect(self, log, h * 0.5, Color("#dc9d5e"), Color("#995f2c"), 4)
			var end_c := Vector2(log.position.x + h * 0.45, log.position.y + h * 0.5)
			draw_circle(end_c, h * 0.56, outline)
			Style.gradient_circle(self, end_c, h * 0.42, Color("#f3cb92"), Color("#c68c50"))
			draw_arc(end_c, h * 0.2, 0.0, TAU, 12, Color(0.52, 0.32, 0.14, 0.65), 1.6, true)
	elif carry_kind == "planks":
		var w := s * 0.58
		var h := s * 0.085
		for i in shown:
			var y := base.y - float(i) * h * 1.15
			var plank := Rect2(base.x - w * 0.5, y - h, w, h)
			Style.gradient_round_rect(self, plank.grow(2.2), h * 0.4, outline, outline, 4)
			Style.gradient_round_rect(self, plank, h * 0.4, Color("#f6d39d"), Color("#c99255"), 4)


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
