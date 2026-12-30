class_name CarwashCarView
extends Node2D
## Vector-drawn side-profile car for the wash queue and tunnel. Faces left.
## Dirty in the queue; shows foam/spray/sparkles while being washed.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/carwash/carwash_art.gd")

const BODY_TOP := [
	"#ff6b6b", "#4d9bf5", "#5cc98a", "#f5b83d", "#a477f2", "#43c7c7", "#ff9760",
]
const BODY_BOTTOM := [
	"#c83c47", "#2766b8", "#2f9660", "#c28518", "#6f48bd", "#258b92", "#c96531",
]

var body_top := Color("#ff6b6b")
var body_bottom := Color("#c83c47")
var wash_stage := -1
var wash_progress := 0.0
var seed_value := 0


func setup(p_seed: int) -> void:
	seed_value = p_seed
	body_top = Color(BODY_TOP[posmod(p_seed * 5 + 2, BODY_TOP.size())])
	body_bottom = Color(BODY_BOTTOM[posmod(p_seed * 5 + 2, BODY_BOTTOM.size())])
	wash_stage = -1
	wash_progress = 0.0
	queue_redraw()


func set_wash(stage: int, progress: float) -> void:
	if wash_stage == stage and is_equal_approx(wash_progress, progress):
		return
	wash_stage = stage
	wash_progress = clampf(progress, 0.0, 1.0)
	queue_redraw()


func _draw() -> void:
	var outline := Style.OUTLINE_DEEP
	# Shadow.
	Style.fill_ellipse(self, Vector2(0.0, 34.0), Vector2(66.0, 12.0), Color(0.02, 0.02, 0.10, 0.24))
	var art := Art.texture("carwash_car")
	if art != null:
		Art.draw_centered(self, art, Vector2(0.0, -2.0), 84.0)
	else:
		_draw_vehicle(outline)
	_draw_wash_fx(outline)


func _draw_vehicle(outline: Color) -> void:
	# Wheels (slightly behind the body).
	for wx in [-38.0, 38.0]:
		draw_circle(Vector2(wx, 22.0), 17.0, outline)
		draw_circle(Vector2(wx, 22.0), 11.0, Color("#cfd8e6"))
		draw_circle(Vector2(wx, 22.0), 5.0, Color("#8b98ad"))
	# Lower body.
	var body := Rect2(-64.0, -10.0, 128.0, 38.0)
	Style.gradient_round_rect(self, body.grow(3.0), 14.0, outline, outline, 6)
	Style.gradient_round_rect(self, body, 14.0, body_top, body_bottom, 6)
	# Cabin / roof.
	var cabin := PackedVector2Array([
		Vector2(-34.0, -10.0), Vector2(-22.0, -38.0), Vector2(22.0, -38.0),
		Vector2(42.0, -10.0),
	])
	Style.gradient_polygon(self, cabin, body_top.lightened(0.16), body_bottom.darkened(0.10))
	var cabin_closed := PackedVector2Array([
		Vector2(-34.0, -10.0), Vector2(-22.0, -38.0), Vector2(22.0, -38.0),
		Vector2(42.0, -10.0), Vector2(-34.0, -10.0),
	])
	draw_polyline(cabin_closed, outline, 5.0, true)
	# Windows (split by a pillar).
	var front_win := PackedVector2Array([
		Vector2(-24.0, -13.0), Vector2(-16.0, -32.0), Vector2(-2.0, -32.0),
		Vector2(-2.0, -13.0),
	])
	var back_win := PackedVector2Array([
		Vector2(4.0, -32.0), Vector2(17.0, -32.0), Vector2(29.0, -13.0),
		Vector2(4.0, -13.0),
	])
	draw_colored_polygon(front_win, Color("#bfe6ff"))
	draw_colored_polygon(back_win, Color("#9fd3f5"))
	draw_polyline(PackedVector2Array([front_win[0], front_win[1], front_win[2], front_win[3], front_win[0]]), Color(0.05, 0.08, 0.20, 0.35), 2.0, true)
	draw_polyline(PackedVector2Array([back_win[0], back_win[1], back_win[2], back_win[3], back_win[0]]), Color(0.05, 0.08, 0.20, 0.35), 2.0, true)
	# Side stripe / shine.
	draw_line(Vector2(-56.0, 10.0), Vector2(58.0, 10.0), Color(1, 1, 1, 0.35), 4.0, true)
	draw_line(Vector2(-50.0, -4.0), Vector2(46.0, -4.0), Color(1, 1, 1, 0.20), 3.0, true)
	# Headlight (left) and taillight (right).
	draw_circle(Vector2(-60.0, 5.0), 6.5, outline)
	draw_circle(Vector2(-60.0, 5.0), 4.5, Color("#ffe27a"))
	draw_circle(Vector2(61.0, 5.0), 5.5, outline)
	draw_circle(Vector2(61.0, 5.0), 3.6, Color("#ff5b5b"))
	# Door handle line.
	draw_line(Vector2(-10.0, 4.0), Vector2(4.0, 4.0), outline, 2.5, true)


func _draw_wash_fx(outline: Color) -> void:
	# Dirty smudges while waiting in the queue.
	if wash_stage < 0:
		for i in 4:
			var p := _dirt_point(i, seed_value)
			Style.fill_ellipse(self, p, Vector2(9.0, 6.0), Color(0.32, 0.22, 0.12, 0.35))
			Style.fill_ellipse(self, p + Vector2(4.0, -2.0), Vector2(5.0, 3.0), Color(0.55, 0.42, 0.28, 0.30))
	# Foam bubbles during the soap stage.
	if wash_stage == 1:
		for i in 6:
			var ang := float(i) * 1.05 + float(seed_value) * 0.7
			var c := Vector2(cos(ang) * 46.0, -14.0 + sin(ang) * 22.0)
			var r := 8.0 + float((i + seed_value) % 3) * 3.0
			draw_circle(c, r + 2.0, outline)
			draw_circle(c, r, Color("#ffffff"))
			draw_circle(c + Vector2(-r * 0.3, -r * 0.3), r * 0.28, Color(1, 1, 1, 0.85))
	# Water spray arcs during pre-rinse / rinse.
	if wash_stage == 0 or wash_stage == 2:
		for i in 4:
			var x := -42.0 + float(i) * 28.0
			draw_line(Vector2(x, -48.0), Vector2(x + 6.0, -30.0), Color(0.55, 0.85, 1.0, 0.75), 3.5, true)
			draw_circle(Vector2(x - 4.0, -54.0), 3.0, Color(0.75, 0.94, 1.0, 0.85))
	# Sparkles during dry / polish.
	if wash_stage == 3:
		for i in 3:
			var sp := Vector2(-34.0 + float(i) * 36.0, -44.0 - float(i % 2) * 8.0)
			draw_line(sp + Vector2(-8.0, 0.0), sp + Vector2(8.0, 0.0), Color("#fff6b8"), 3.0, true)
			draw_line(sp + Vector2(0.0, -8.0), sp + Vector2(0.0, 8.0), Color("#fff6b8"), 3.0, true)
			draw_circle(sp, 3.2, Color("#ffffff"))
	# Progress dots under the car while active.
	if wash_stage >= 0 and wash_progress > 0.0:
		var bar := Rect2(-42.0, 38.0, 84.0, 8.0)
		Style.gradient_round_rect(self, bar.grow(2.0), 4.0, outline, outline, 4)
		Style.gradient_round_rect(self, bar, 4.0, Color("#314f72"), Color("#20324a"), 4)
		var fill := Rect2(bar.position.x + 1.5, bar.position.y + 1.5, maxf(0.0, (bar.size.x - 3.0) * wash_progress), bar.size.y - 3.0)
		if fill.size.x > 1.0:
			Style.gradient_round_rect(self, fill, 2.5, Color("#8ff0ff"), Color("#35a8e0"), 4)


func _dirt_point(i: int, sd: int) -> Vector2:
	var pts := [
		Vector2(-42.0, 12.0), Vector2(-14.0, 2.0), Vector2(24.0, 16.0),
		Vector2(46.0, 0.0), Vector2(-30.0, -4.0), Vector2(10.0, 18.0),
	]
	return pts[posmod(i * 2 + sd, pts.size())]
