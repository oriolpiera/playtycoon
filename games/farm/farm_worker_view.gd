class_name FarmWorkerView
extends Node2D
## Vector-drawn helper characters: the farmer (automates collection/feed) and
## the seller (market stall that automates selling).

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/farm/farm_art.gd")

const SKIN_TOP := Color("#ffe2c4")
const SKIN_BOTTOM := Color("#f2bd91")

var kind := "farmer"
var size := 118.0
var variant := 0  # 0 player/classic blue, 1 farmhand green, 2 collector orange
var facing := "front"  # "front" walking down/idle, "back" walking up


func set_facing(value: String) -> void:
	if facing == value:
		return
	facing = value
	queue_redraw()


func setup(p_kind: String, p_size: float, p_variant: int = 0) -> void:
	kind = p_kind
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


func _draw() -> void:
	var s := size
	if kind == "farmer":
		var key := "farmer"
		if facing == "front":
			key = "farmer_front"
			if variant == 1:
				key = "farmer_front_farmhand"
			elif variant == 2:
				key = "farmer_front_collector"
		elif variant == 1:
			key = "farmer_farmhand"
		elif variant == 2:
			key = "farmer_collector"
		var art := Art.texture(key)
		if art != null:
			Style.fill_ellipse(self, Vector2(0.0, s * 0.46), Vector2(s * 0.26, s * 0.07), Color(0.02, 0.02, 0.10, 0.26))
			Art.draw_bottom_centered(self, art, Vector2(0.0, s * 0.46), s * 1.14)
			return
		_draw_farmer()
	else:
		var art := Art.texture("seller")
		if art != null:
			Style.fill_ellipse(self, Vector2(0.0, s * 0.46), Vector2(s * 0.36, s * 0.075), Color(0.02, 0.02, 0.10, 0.26))
			Art.draw_bottom_centered(self, art, Vector2(0.0, s * 0.46), s * 1.10)
			return
		_draw_seller()


func _head(center: Vector2, radius: float) -> void:
	draw_circle(center, radius + radius * 0.26, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, center, radius, SKIN_TOP, SKIN_BOTTOM)
	# Eyes.
	var eye_r := maxf(2.2, radius * 0.15)
	draw_circle(center + Vector2(-radius * 0.36, -radius * 0.08), eye_r, Style.OUTLINE_DEEP)
	draw_circle(center + Vector2(radius * 0.36, -radius * 0.08), eye_r, Style.OUTLINE_DEEP)
	# Smile.
	draw_arc(center + Vector2(0.0, radius * 0.16), radius * 0.42, 0.25, PI - 0.25, 12, Style.OUTLINE_DEEP, maxf(2.4, radius * 0.13), true)
	# Cheeks.
	draw_circle(center + Vector2(-radius * 0.62, radius * 0.22), maxf(2.5, radius * 0.14), Color(1.0, 0.45, 0.45, 0.35))
	draw_circle(center + Vector2(radius * 0.62, radius * 0.22), maxf(2.5, radius * 0.14), Color(1.0, 0.45, 0.45, 0.35))


func _draw_farmer() -> void:
	var s := size
	var line := maxf(4.0, s * 0.045)
	# Shadow.
	Style.fill_ellipse(self, Vector2(0.0, s * 0.46), Vector2(s * 0.26, s * 0.07), Color(0.02, 0.02, 0.10, 0.26))
	# Boots.
	for bx in [-0.13, 0.03]:
		var boot := Rect2(s * bx, s * 0.36, s * 0.11, s * 0.11)
		Style.gradient_round_rect(self, boot.grow(line * 0.5), s * 0.05, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, boot, s * 0.05, Color("#6b4226"), Color("#3f2616"), 4)
	# Arms (skin sleeves + hands).
	for side in [-1.0, 1.0]:
		var arm := Rect2(s * (0.20 * side - 0.055), s * 0.02, s * 0.11, s * 0.24)
		Style.gradient_round_rect(self, arm.grow(line * 0.5), s * 0.06, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, arm, s * 0.06, SKIN_TOP, SKIN_BOTTOM, 4)
	# Overalls (palette depends on worker variant).
	var ov_top := Color("#5c88e8")
	var ov_bottom := Color("#3352b5")
	if variant == 1:
		ov_top = Color("#57a86a")
		ov_bottom = Color("#2f6b3e")
	elif variant == 2:
		ov_top = Color("#e89a45")
		ov_bottom = Color("#ad5f1c")
	var body := Rect2(-s * 0.20, -s * 0.04, s * 0.40, s * 0.42)
	Style.gradient_round_rect(self, body.grow(line * 0.5), s * 0.10, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 6)
	Style.gradient_round_rect(self, body, s * 0.10, ov_top, ov_bottom, 6)
	# Bib highlight and straps.
	Style.gradient_round_rect(self, Rect2(-s * 0.10, s * 0.02, s * 0.20, s * 0.14), s * 0.04, Color(1, 1, 1, 0.22), Color(1, 1, 1, 0.04), 4)
	for side in [-1.0, 1.0]:
		draw_line(Vector2(s * 0.12 * side, -s * 0.04), Vector2(s * 0.16 * side, -s * 0.16), ov_bottom, s * 0.06, true)
		draw_circle(Vector2(s * 0.10 * side, s * 0.06), s * 0.032 + line * 0.5, Style.OUTLINE_DEEP)
		draw_circle(Vector2(s * 0.10 * side, s * 0.06), s * 0.032, Color("#ffd45e"))
	# Head.
	_head(Vector2(0.0, -s * 0.25), s * 0.175)
	# Straw hat: brim, crown, band.
	Style.fill_ellipse(self, Vector2(0.0, -s * 0.39), Vector2(s * 0.34 + line, s * 0.09 + line * 0.6), Style.OUTLINE_DEEP)
	Style.fill_ellipse(self, Vector2(0.0, -s * 0.39), Vector2(s * 0.34, s * 0.09), Color("#e0a63c"))
	var crown := Rect2(-s * 0.17, -s * 0.57, s * 0.34, s * 0.21)
	Style.gradient_round_rect(self, crown.grow(line * 0.5), s * 0.09, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 6)
	Style.gradient_round_rect(self, crown, s * 0.09, Color("#ffe08a"), Color("#e8a437"), 6)
	Style.gradient_round_rect(self, Rect2(-s * 0.17, -s * 0.42, s * 0.34, s * 0.055), s * 0.02, Color("#ff6b6b"), Color("#d9455a"), 4)


func _draw_seller() -> void:
	var s := size
	var line := maxf(3.6, s * 0.04)
	# Shadow.
	Style.fill_ellipse(self, Vector2(0.0, s * 0.46), Vector2(s * 0.36, s * 0.075), Color(0.02, 0.02, 0.10, 0.26))
	# Stall posts.
	for px in [-0.34, 0.28]:
		var post := Rect2(s * px, -s * 0.34, s * 0.06, s * 0.54)
		Style.gradient_round_rect(self, post.grow(line * 0.5), s * 0.03, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, post, s * 0.03, Color("#f1e7d2"), Color("#c6b695"), 4)
	# Vendor: shoulders and head.
	Style.gradient_round_rect(self, Rect2(-s * 0.15, s * 0.03, s * 0.30, s * 0.18).grow(line * 0.5), s * 0.06, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, Rect2(-s * 0.15, s * 0.03, s * 0.30, s * 0.18), s * 0.06, Color("#48b0f0"), Color("#2478c4"), 4)
	_head(Vector2(0.0, -s * 0.06), s * 0.14)
	# Cap.
	var cap := Rect2(-s * 0.15, -s * 0.22, s * 0.30, s * 0.095)
	Style.gradient_round_rect(self, cap.grow(line * 0.5), s * 0.045, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, cap, s * 0.045, Color("#56bdf5"), Color("#2478c4"), 4)
	var brim := Rect2(s * 0.06, -s * 0.155, s * 0.17, s * 0.04)
	Style.gradient_round_rect(self, brim.grow(line * 0.4), s * 0.02, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, brim, s * 0.02, Color("#56bdf5"), Color("#2478c4"), 4)
	# Counter.
	var counter := Rect2(-s * 0.38, s * 0.17, s * 0.76, s * 0.27)
	Style.gradient_round_rect(self, counter.grow(line * 0.5), s * 0.06, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 6)
	Style.gradient_round_rect(self, counter, s * 0.06, Color("#d18a48"), Color("#8f5626"), 6)
	Style.gradient_round_rect(self, Rect2(-s * 0.34, s * 0.20, s * 0.68, s * 0.07), s * 0.03, Color(1, 1, 1, 0.30), Color(1, 1, 1, 0.04), 4)
	for i in 3:
		var plank_x := -s * 0.20 + float(i) * s * 0.20
		draw_line(Vector2(plank_x, s * 0.29), Vector2(plank_x, s * 0.43), Color(0.25, 0.13, 0.05, 0.45), maxf(2.0, s * 0.022), true)
	# Striped awning: alternate red and cream stripes with scalloped hem.
	var stripe_w := s * 0.14
	var x0 := -stripe_w * 3.0
	for i in 6:
		var col := Color("#ff5d6c") if i % 2 == 0 else Color("#fff6ea")
		var rect := Rect2(x0 + float(i) * stripe_w, -s * 0.44, stripe_w, s * 0.27)
		Style.gradient_round_rect(self, rect, s * 0.02, col.lightened(0.10), col.darkened(0.10), 4)
		Style.fill_ellipse(self, Vector2(rect.position.x + stripe_w * 0.5, -s * 0.175), Vector2(stripe_w * 0.5, s * 0.058), col)
	Style.outline_round_rect(self, Rect2(x0, -s * 0.44, stripe_w * 6.0, s * 0.27), s * 0.03, Style.OUTLINE_DEEP, line, 4)
