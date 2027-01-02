extends Node2D
## Animated isometric river cascade for Lumber Tycoon: logs rush down the
## diagonal upper chute, teeter on the waterfall lip, drop with gravity and
## spin, splash into the pond and drift to a stop while the pond stock bobs.
## The motion, foam lanes and splash rings create the waterfall tension.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/lumber/lumber_art.gd")
const WorldView := preload("res://games/lumber/lumber_world_view.gd")

signal log_splashed(pos: Vector2)

const RIVER_START := Vector2(472.8, 446.4)
const RIVER_LIP := Vector2(256.8, 554.4)
const FALL_LANDING := Vector2(270.0, 618.0)
const CHUTE_TOP_L := Vector2(223.2, 537.6)
const CHUTE_TOP_R := Vector2(290.4, 571.2)
const CHUTE_BOT_L := Vector2(236.0, 608.0)
const CHUTE_BOT_R := Vector2(300.0, 642.0)
const POND_LOG_OFFSETS := [
	Vector2(-110.0, -18.0), Vector2(-52.0, -38.0), Vector2(16.0, -30.0), Vector2(82.0, -12.0),
	Vector2(-82.0, 22.0), Vector2(-18.0, 16.0), Vector2(46.0, 28.0), Vector2(112.0, 10.0),
	Vector2(-140.0, 6.0), Vector2(0.0, -2.0),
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
	var dir := (RIVER_LIP - RIVER_START).normalized()
	var perp := Vector2(-dir.y, dir.x)
	if _spawn_cd <= 0.0:
		_spawn_cd = 1.15 + 0.30 * sin(_time * 0.7)
		if _logs.size() < 4:
			var lateral := randf_range(-14.0, 14.0)
			_logs.append({
				"phase": "slide",
				"pos": RIVER_START + dir * randf_range(0.0, 18.0) + perp * lateral,
				"lateral": lateral,
				"speed": 210.0 + randf() * 45.0,
				"angle": randf_range(-0.10, 0.10),
				"teeter": 0.0,
				"vy": 0.0,
				"vx": 0.0,
				"spin": 0.0,
				"drift_t": 0.0,
				"alpha": 1.0,
			})
	for i in range(_logs.size() - 1, -1, -1):
		var lg: Dictionary = _logs[i]
		var phase := str(lg["phase"])
		if phase == "slide":
			var pos: Vector2 = lg["pos"]
			var step := float(lg["speed"]) * delta
			var to_lip := RIVER_LIP - pos
			if to_lip.length() <= step + 10.0:
				lg["pos"] = RIVER_LIP + dir * 4.0
				lg["phase"] = "teeter"
				lg["teeter"] = 0.0
			else:
				lg["pos"] = pos + dir * step + perp * sin(_time * 5.0 + float(lg["lateral"]) * 0.2) * 10.0 * delta
				lg["angle"] = sin(_time * 4.0 + float(lg["lateral"]) * 0.2) * 0.10
		elif phase == "teeter":
			lg["teeter"] = float(lg["teeter"]) + delta
			lg["angle"] = sin(float(lg["teeter"]) * 26.0) * 0.22
			if float(lg["teeter"]) > 0.44:
				lg["phase"] = "fall"
				lg["pos"] = RIVER_LIP + Vector2(randf_range(-6.0, 12.0), 6.0)
				lg["vy"] = 40.0
				lg["vx"] = randf_range(-26.0, 6.0)
				lg["spin"] = randf_range(-5.2, -2.8) if randf() > 0.3 else randf_range(2.4, 4.4)
		elif phase == "fall":
			var pos2: Vector2 = lg["pos"]
			lg["vy"] = float(lg["vy"]) + 980.0 * delta
			pos2.y += float(lg["vy"]) * delta
			pos2.x += float(lg["vx"]) * delta
			lg["pos"] = pos2
			lg["angle"] = float(lg["angle"]) + float(lg["spin"]) * delta
			if pos2.y >= FALL_LANDING.y:
				lg["phase"] = "drift"
				lg["pos"] = Vector2(FALL_LANDING.x + randf_range(-12.0, 12.0), FALL_LANDING.y + randf_range(-4.0, 6.0))
				lg["angle"] = 0.0
				lg["drift_t"] = 0.0
				_add_splash(Vector2(FALL_LANDING.x, FALL_LANDING.y - 14.0))
		elif phase == "drift":
			lg["drift_t"] = float(lg["drift_t"]) + delta
			var pos3: Vector2 = lg["pos"]
			var target := WorldView.POND_CENTER + Vector2(-20.0, 4.0)
			pos3 = pos3.move_toward(target, 105.0 * delta)
			pos3.y += sin(_time * 3.4 + pos3.x * 0.03) * 6.0 * delta
			lg["pos"] = pos3
			lg["angle"] = sin(_time * 3.0 + pos3.x * 0.024) * 0.12
			if float(lg["drift_t"]) > 0.75:
				lg["alpha"] = clampf(1.0 - (float(lg["drift_t"]) - 0.75) / 0.35, 0.0, 1.0)
			if float(lg["drift_t"]) > 1.1:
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
		var ang := -PI * 0.5 + randf_range(-1.1, 1.1)
		var speed := 70.0 + randf() * 110.0
		droplets.append({"vx": cos(ang) * speed, "vy": sin(ang) * speed, "r": 4.0 + randf() * 4.0})
	_splashes.append({"pos": pos, "t": 0.0, "drops": droplets})
	log_splashed.emit(pos)


func _draw() -> void:
	var dir := (RIVER_LIP - RIVER_START).normalized()
	var perp := Vector2(-dir.y, dir.x)
	# Flowing current streaks along the diagonal upper river chute.
	for lane in range(-1, 2):
		for k in 4:
			var t := fmod(_time * 0.45 + float(k) * 0.25 + float(lane) * 0.31, 1.0)
			var base := RIVER_START.lerp(RIVER_LIP, t) + perp * (float(lane) * 16.0)
			var tail := RIVER_START.lerp(RIVER_LIP, minf(1.0, t + 0.10)) + perp * (float(lane) * 16.0)
			draw_line(base, tail, Color(1, 1, 1, 0.26), 3.0, true)
	# Waterfall foam lanes inside the chute.
	for i in 5:
		var lane_t := (float(i) + 0.5) / 5.0
		var top := CHUTE_TOP_L.lerp(CHUTE_TOP_R, lane_t)
		var bottom := CHUTE_BOT_L.lerp(CHUTE_BOT_R, lane_t)
		var phase := fmod(_time * 1.6 + float(i) * 0.23, 1.0)
		var p := top.lerp(bottom, phase)
		var p2 := top.lerp(bottom, minf(1.0, phase + 0.16))
		draw_line(p, p2, Color(1, 1, 1, 0.55 * (1.0 - phase * 0.5)), 5.0, true)
	# Pond stock logs bobbing around the new pond centre.
	var shown := mini(mini(pond_logs, pond_capacity), POND_LOG_OFFSETS.size())
	for i in shown:
		var off: Vector2 = POND_LOG_OFFSETS[i]
		var bob := sin(_time * 2.2 + float(i) * 0.9) * 3.0
		var lp := WorldView.POND_CENTER + off + Vector2(cos(_time * 0.8 + float(i)) * 2.5, bob)
		_draw_log(lp, (float(i % 3) - 1.0) * 0.12 + sin(_time * 1.6 + float(i)) * 0.04, 1.0, 1.0)
	# Moving falling logs.
	for lg in _logs:
		var pos: Vector2 = lg["pos"]
		if str(lg["phase"]) == "teeter":
			pos.y += sin(float(lg["teeter"]) * 18.0) * 2.0
		_draw_log(pos, float(lg["angle"]), 1.0, float(lg.get("alpha", 1.0)))
	# Splashes.
	for sp in _splashes:
		var t := float(sp["t"])
		var pos2: Vector2 = sp["pos"]
		var ring_r := 14.0 + t * 90.0
		draw_arc(pos2, ring_r, 0.45, PI - 0.45, 14, Color(0.9, 0.98, 1.0, maxf(0.0, 0.65 - t)), 4.0, true)
		for d in sp["drops"]:
			var p3 := pos2 + Vector2(float(d["vx"]) * t, float(d["vy"]) * t + 380.0 * t * t)
			draw_circle(p3, float(d["r"]) * (1.0 - t * 0.7), Color(0.86, 0.96, 1.0, maxf(0.0, 0.85 - t)))


func _draw_log(c: Vector2, tilt: float, scale_f: float, alpha: float) -> void:
	var log_tex := Art.texture("lumber_log")
	if log_tex != null:
		Style.fill_ellipse(self, c + Vector2(0.0, 12.0 * scale_f), Vector2(22.0 * scale_f, 6.0 * scale_f), Color(0.9, 0.98, 1.0, 0.22 * alpha), 18)
		Art.draw_rotated(self, log_tex, c, 38.0 * scale_f, tilt, Color(1, 1, 1, alpha))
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
	Style.fill_ellipse(self, c + Vector2(0.0, 8.0 * scale_f), Vector2(30.0 * scale_f, 7.0 * scale_f), Color(0.9, 0.98, 1.0, 0.22 * alpha), 18)
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(outline, alpha), 5.0, true)
	Style.gradient_polygon(self, pts, Color("#e2a768"), Color("#a86a34"))
	var end_c := c + Vector2(-w * 0.36, 0.0).rotated(tilt)
	draw_circle(end_c, h * 0.52, Color(outline, alpha))
	Style.gradient_circle(self, end_c, h * 0.40, Color("#f5cf99"), Color("#c98e52"))
	draw_arc(end_c, h * 0.18, 0.0, TAU, 10, Color(0.5, 0.3, 0.12, 0.65), 1.6, true)
