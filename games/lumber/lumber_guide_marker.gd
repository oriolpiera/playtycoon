extends Node2D
## Floating world-space guide marker for Lumber Tycoon: a flowing dashed line
## from the player to the current objective, a pulsing ground ring and a
## bouncing arrow above the target. Lives above the world view and below the
## world labels so it follows the camera.

const Style := preload("res://scripts/ui/arcade_style.gd")

var active := false
var target := Vector2.ZERO
var player_pos := Vector2.ZERO
var _time := 0.0


func set_guide(p_active: bool, p_target: Vector2, p_player: Vector2) -> void:
	active = p_active
	target = p_target
	player_pos = p_player
	if not active:
		queue_redraw()


func _process(delta: float) -> void:
	if not active:
		return
	_time += delta
	queue_redraw()


func _draw() -> void:
	if not active:
		return
	var pulse := 0.5 + 0.5 * sin(_time * 4.2)
	# Dashed route line from the player to the target.
	var delta := target - player_pos
	var dist := delta.length()
	if dist > 150.0:
		var dir := delta / dist
		var start := player_pos + dir * 74.0
		var end := target - dir * 58.0
		var line_len := start.distance_to(end)
		var dash := 26.0
		var gap := 18.0
		var offset := fmod(_time * 90.0, dash + gap)
		var traveled := -offset
		while traveled < line_len:
			var a := clampf(traveled, 0.0, line_len)
			var b := clampf(traveled + dash, 0.0, line_len)
			if b > a:
				var p1 := start + dir * a
				var p2 := start + dir * b
				draw_line(p1, p2, Color(0.12, 0.07, 0.03, 0.58), 14.0, true)
				draw_line(p1, p2, Color("#ffe27a"), 7.0, true)
			traveled += dash + gap
	# Ground ring.
	for k in 2:
		var r := 56.0 + float(k) * 8.0 + pulse * (14.0 if k == 0 else 9.0)
		draw_arc(target, r, 0.0, TAU, 40, Color(1.0, 0.86, 0.38, 0.78 - float(k) * 0.32), 7.0 - float(k) * 2.5, true)
	draw_arc(target, 40.0, 0.0, TAU, 36, Color(1, 1, 1, 0.55), 3.0, true)
	# Bouncing arrow above the target.
	var ac := target + Vector2(0.0, -104.0 - pulse * 16.0)
	var outline := Style.OUTLINE_DEEP
	var shaft := Rect2(ac.x - 11.0, ac.y - 2.0, 22.0, 44.0)
	Style.gradient_round_rect(self, shaft.grow(4.0), 10.0, outline, outline, 4)
	Style.gradient_round_rect(self, shaft, 10.0, Color("#ffe27a"), Color("#e8a318"), 4)
	var head := PackedVector2Array([
		ac + Vector2(-32.0, -4.0), ac + Vector2(0.0, 38.0), ac + Vector2(32.0, -4.0),
	])
	var head_out := PackedVector2Array([
		ac + Vector2(-39.0, -10.0), ac + Vector2(0.0, 48.0), ac + Vector2(39.0, -10.0),
	])
	draw_colored_polygon(head_out, outline)
	draw_colored_polygon(head, Color("#ffd45e"))
	draw_line(ac + Vector2(-18.0, 2.0), ac + Vector2(0.0, 24.0), Color(1, 1, 1, 0.55), 4.0, true)
