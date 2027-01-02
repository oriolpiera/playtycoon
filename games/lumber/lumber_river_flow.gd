extends Node2D
## Animated river cascade for Lumber Tycoon: logs rush down the upper rapids,
## teeter on the waterfall lip, drop with gravity and spin, splash into the
## lower river and drift toward the pond. The motion and splashes create the
## tension around the waterfall; pond stock logs bob gently in the pond.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/lumber/lumber_art.gd")
const WorldView := preload("res://games/lumber/lumber_world_view.gd")

signal log_splashed(pos: Vector2)

const UPPER_Y := 492.0
const LIP := Vector2(492.0, 512.0)
const FALL_START = Vector2(494.0, 532.0)
const FALL_LANDING = Vector2(510.0, 688.0)
const LOWER_Y := 612.0
const POND_LOG_OFFSETS := [
	Vector2(-92.0, -18.0), Vector2(-36.0, -42.0), Vector2(28.0, -30.0), Vector2(86.0, -6.0),
	Vector2(-66.0, 24.0), Vector2(-6.0, 20.0), Vector2(58.0, 32.0), Vector2(108.0, 12.0),
	Vector2(-118.0, 10.0), Vector2(16.0, -8.0),
]

var pond_logs := 0
var pond_capacity := 10
var _time := 0.0
var _spawn_cd := 0.6
var _logs: Array = []
var _splashes: Array = []


func set_pond(logs: int, capacity: int) -> void:
	pond_logs = maxi(0, logs)
	pond_capacity = maxi(1, capacity)


func _process(delta: float) -> void:
	_time += delta
	_spawn_cd -= delta
	if _spawn_cd <= 0.0:
		_spawn_cd = 1.25 + 0.35 * sin(_time * 0.7)
		if _logs.size() < 4:
			_logs.append({
				"phase": "slide",
				"x": 1000.0 + randf() * 30.0,
				"y": UPPER_Y + randf_range(-16.0, 18.0),
				"vx": 205.0 + randf() * 55.0,
				"angle": randf_range(-0.08, 0.08),
				"teeter": 0.0,
				"vy": 0.0,
				"spin": 0.0,
				"t": 0.0,
			})
	for i in range(_logs.size() - 1, -1, -1):
		var lg: Dictionary = _logs[i]
		var phase := str(lg["phase"])
		if phase == "slide":
			lg["x"] = float(lg["x"]) - float(lg["vx"]) * delta
			lg["y"] = float(lg["y"]) + sin(_time * 5.0 + float(lg["x"]) * 0.03) * 12.0 * delta
			lg["angle"] = sin(_time * 4.0 + float(lg["x"]) * 0.02) * 0.10
			if float(lg["x"]) <= LIP.x + 26.0:
				lg["phase"] = "teeter"
				lg["x"] = LIP.x + 26.0
				lg["teeter"] = 0.0
		elif phase == "teeter":
			lg["teeter"] = float(lg["teeter"]) + delta
			lg["angle"] = sin(float(lg["teeter"]) * 26.0) * 0.20
			if float(lg["teeter"]) > 0.42:
				lg["phase"] = "fall"
				lg["x"] = FALL_START.x + randf_range(-10.0, 18.0)
				lg["y"] = FALL_START.y - 12.0
				lg["vy"] = 40.0
				lg["spin"] = randf_range(-5.2, -2.8) if randf() > 0.3 else randf_range(2.4, 4.4)
		elif phase == "fall":
			lg["vy"] = float(lg["vy"]) + 980.0 * delta
			lg["y"] = float(lg["y"]) + float(lg["vy"]) * delta
			lg["x"] = float(lg["x"]) + 26.0 * delta
			lg["angle"] = float(lg["angle"]) + float(lg["spin"]) * delta
			if float(lg["y"]) >= FALL_LANDING.y:
				lg["phase"] = "drift"
				lg["y"] = LOWER_Y + randf_range(-10.0, 12.0)
				lg["x"] = FALL_LANDING.x
				lg["vx"] = 150.0 + randf() * 40.0
				lg["angle"] = 0.0
				_add_splash(Vector2(float(lg["x"]), float(lg["y"]) - 12.0))
		elif phase == "drift":
			lg["x"] = float(lg["x"]) - float(lg["vx"]) * delta
			lg["y"] = float(lg["y"]) + sin(_time * 3.4 + float(lg["x"]) * 0.03) * 8.0 * delta
			lg["angle"] = sin(_time * 3.0 + float(lg["x"]) * 0.024) * 0.12
			if float(lg["x"]) < 390.0:
				_logs.remove_at(i)
				continue
	for i in range(_splashes.size() - 1, -1, -1):
		var sp: Dictionary = _splashes[i]
		sp["t"] = float(sp["t"]) + delta
		if float(sp["t"]) >= 0.65:
			_splashes.remove_at(i)
	queue_redraw()


func _add_splash(pos: Vector2) -> void:
	var droplets: Array = []
	for k in 6:
		var ang := -PI * 0.5 + randf_range(-1.0, 1.0)
		var speed := 70.0 + randf() * 110.0
		droplets.append({"vx": cos(ang) * speed, "vy": sin(ang) * speed, "r": 4.0 + randf() * 4.0})
	_splashes.append({"pos": pos, "t": 0.0, "drops": droplets})
	log_splashed.emit(pos)


func _draw() -> void:
	# Flowing current streaks in both river channels.
	for i in 6:
		var sy := 462.0 + float(i) * 14.0
		var shift := fmod(_time * 150.0 + float(i) * 73.0, 170.0)
		var sx := 940.0 - shift
		while sx > 100.0:
			draw_line(Vector2(sx, sy), Vector2(sx + 38.0, sy), Color(1, 1, 1, 0.22), 3.0, true)
			sx -= 170.0
	for i in 4:
		var sy2 := 572.0 + float(i) * 20.0
		var shift2 := fmod(_time * 95.0 + float(i) * 51.0, 150.0)
		var sx2 := 860.0 - shift2
		while sx2 > 330.0:
			draw_line(Vector2(sx2, sy2), Vector2(sx2 + 30.0, sy2), Color(1, 1, 1, 0.18), 2.5, true)
			sx2 -= 150.0
	# Waterfall churning foam streaks.
	for i in 5:
		var fx := WorldView.WATERFALL_RECT.position.x + 20.0 + float(i) * 21.0
		var phase := fmod(_time * 1.7 + float(i) * 0.23, 1.0)
		var fy := WorldView.WATERFALL_RECT.position.y + phase * (WorldView.WATERFALL_RECT.size.y - 16.0)
		var alpha := 0.55 * (1.0 - phase * 0.5)
		draw_line(Vector2(fx, fy), Vector2(fx + 4.0, fy + 20.0), Color(1, 1, 1, alpha), 5.0, true)
	# Pond stock logs bobbing.
	var shown := mini(mini(pond_logs, pond_capacity), POND_LOG_OFFSETS.size())
	for i in shown:
		var off: Vector2 = POND_LOG_OFFSETS[i]
		var bob := sin(_time * 2.2 + float(i) * 0.9) * 3.0
		var lp := WorldView.POND_CENTER + off + Vector2(cos(_time * 0.8 + float(i)) * 2.5, bob)
		_draw_log(lp, (float(i % 3) - 1.0) * 0.12 + sin(_time * 1.6 + float(i)) * 0.04, 1.0)
	# Moving logs: slide, teeter, fall, drift.
	for lg in _logs:
		var pos := Vector2(float(lg["x"]), float(lg["y"]))
		if str(lg["phase"]) == "teeter":
			pos.y += sin(float(lg["teeter"]) * 18.0) * 2.0
		_draw_log(pos, float(lg["angle"]), 1.0)
	# Splashes.
	for sp in _splashes:
		var t := float(sp["t"])
		var pos2: Vector2 = sp["pos"]
		var ring_r := 14.0 + t * 90.0
		draw_arc(pos2, ring_r, 0.45, PI - 0.45, 14, Color(0.9, 0.98, 1.0, maxf(0.0, 0.65 - t)), 4.0, true)
		for d in sp["drops"]:
			var p := pos2 + Vector2(float(d["vx"]) * t, float(d["vy"]) * t + 380.0 * t * t)
			draw_circle(p, float(d["r"]) * (1.0 - t * 0.7), Color(0.86, 0.96, 1.0, maxf(0.0, 0.85 - t)))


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
