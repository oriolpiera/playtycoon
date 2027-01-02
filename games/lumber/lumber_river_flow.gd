extends Node2D
## Animated river current for Lumber Tycoon. Logs float down the diagonal
## 2:1 isometric river and are drawn from the game's active catchable logs
## (sorted by progress); the player catches them along the river bank. When
## the DAM upgrade is built, the river turns into a calm pond and retained
## logs bob in the reservoir instead.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/lumber/lumber_art.gd")
const WorldView := preload("res://games/lumber/lumber_world_view.gd")

const POND_LOG_OFFSETS := [
	Vector2(-110.0, -18.0), Vector2(-52.0, -38.0), Vector2(16.0, -30.0), Vector2(82.0, -12.0),
	Vector2(-82.0, 22.0), Vector2(-18.0, 16.0), Vector2(46.0, 28.0), Vector2(112.0, 10.0),
	Vector2(-140.0, 6.0), Vector2(0.0, -2.0),
]

var log_progresses: Array = []
var dam_bought := false
var pond_logs := 0
var pond_capacity := 10
var _time := 0.0


func set_flow(progresses: Array, p_dam: bool, p_pond_logs: int, p_pond_capacity: int) -> void:
	log_progresses = progresses.duplicate()
	dam_bought = p_dam
	pond_logs = maxi(0, p_pond_logs)
	pond_capacity = maxi(1, p_pond_capacity)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var dir := (WorldView.RIVER_LOG_END - WorldView.RIVER_LOG_START).normalized()
	var perp := Vector2(-dir.y, dir.x)
	# Whitewater streaks following the diagonal iso river channel.
	for lane in range(-2, 3):
		for k in 3:
			var t := fmod(_time * 0.32 + float(k) * 0.34 + float(lane) * 0.13, 1.0)
			var base := WorldView.RIVER_LOG_START.lerp(WorldView.RIVER_LOG_END, t) + perp * (float(lane) * 16.0)
			var tail := WorldView.RIVER_LOG_START.lerp(WorldView.RIVER_LOG_END, minf(1.0, t + 0.075)) + perp * (float(lane) * 16.0)
			draw_line(base, tail, Color(1, 1, 1, 0.24), 4.0, true)
	if not dam_bought:
		# Catchable logs sliding down the river with tumbling tension.
		for p in log_progresses:
			var prog := clampf(float(p), 0.0, 1.0)
			var pos := WorldView.river_log_point(prog) + perp * (sin(prog * 17.0 + _time * 2.0) * 12.0 + 6.0)
			pos.y += sin(_time * 5.0 + prog * 20.0) * 3.0
			var tilt := sin(_time * 3.2 + prog * 13.0) * 0.22 + 0.14
			style_wake(pos)
			_draw_log(pos, tilt, 1.0)
	else:
		# Dam reservoir: retained logs bob gently in the pond.
		var shown := mini(mini(pond_logs, pond_capacity), POND_LOG_OFFSETS.size())
		for i in shown:
			var off: Vector2 = POND_LOG_OFFSETS[i]
			var bob := sin(_time * 2.2 + float(i) * 0.9) * 3.0
			var lp := WorldView.POND_CENTER + off + Vector2(cos(_time * 0.8 + float(i)) * 2.5, bob)
			_draw_log(lp, (float(i % 3) - 1.0) * 0.12 + sin(_time * 1.6 + float(i)) * 0.04, 1.0)
		# Spillway foam at the dam wall.
		for i in 3:
			var phase := fmod(_time * 1.4 + float(i) * 0.3, 1.0)
			var fp := WorldView.POND_CENTER + Vector2(-176.0 + float(i) * 16.0, 56.0 + phase * 30.0)
			draw_circle(fp, 4.0 + phase * 3.0, Color(0.9, 0.98, 1.0, 0.50 * (1.0 - phase)))


func style_wake(pos: Vector2) -> void:
	draw_arc(pos + Vector2(16.0, 6.0), 13.0, 0.3, PI - 0.3, 10, Color(1, 1, 1, 0.30), 3.0, true)
	draw_arc(pos + Vector2(-12.0, 8.0), 9.0, PI + 0.2, TAU - 0.2, 10, Color(1, 1, 1, 0.22), 2.5, true)


func _draw_log(c: Vector2, tilt: float, scale_f: float) -> void:
	var log_tex := Art.texture("lumber_log")
	if log_tex != null:
		Style.fill_ellipse(self, c + Vector2(0.0, 12.0 * scale_f), Vector2(22.0 * scale_f, 6.0 * scale_f), Color(0.9, 0.98, 1.0, 0.22), 18)
		Art.draw_rotated(self, log_tex, c, 38.0 * scale_f, tilt)
		return
	var outline := Style.OUTLINE_DEEP
	var w := 52.0 * scale_f
	var h := 16.0 * scale_f
	var pts := PackedVector2Array([
		c + Vector2(-w * 0.5, -h * 0.5).rotated(tilt),
		c + Vector2(w * 0.5, -h * 0.5).rotated(tilt),
		c + Vector2(w * 0.5, h * 0.5).rotated(tilt),
		c + Vector2(-w * 0.5, h * 0.5).rotated(tilt),
	])
	Style.fill_ellipse(self, c + Vector2(0.0, 8.0 * scale_f), Vector2(30.0 * scale_f, 7.0 * scale_f), Color(0.9, 0.98, 1.0, 0.22), 18)
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), outline, 5.0, true)
	Style.gradient_polygon(self, pts, Color("#e2a768"), Color("#a86a34"))
	var end_c := c + Vector2(-w * 0.36, 0.0).rotated(tilt)
	draw_circle(end_c, h * 0.52, outline)
	Style.gradient_circle(self, end_c, h * 0.40, Color("#f5cf99"), Color("#c98e52"))
	draw_arc(end_c, h * 0.18, 0.0, TAU, 10, Color(0.5, 0.3, 0.12, 0.65), 1.6, true)
