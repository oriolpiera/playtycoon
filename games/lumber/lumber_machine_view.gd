extends Node2D
## Animated machine layer for Lumber Tycoon automations: a log conveyor from
## the river pond to the sawmill, a saw auto-feeder arm, a workshop craftbot
## arm, a dock loader crane and a shop server robot. Items visibly ride the
## conveyor/arms so automation reads as machinery, not people.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/lumber/lumber_art.gd")
const Iso := preload("res://games/lumber/lumber_iso.gd")
const WorldView := preload("res://games/lumber/lumber_world_view.gd")

const CONVEYOR_PATH := [
	Vector2(132.0, 684.0), Vector2(264.0, 750.0), Vector2(396.0, 816.0),
]
const FEEDER_POS := Vector2(676.0, 858.0)
const CRAFTBOT_POS := Vector2(390.0, 1070.0)
const LOADER_POS := Vector2(885.0, 1240.0)
const SERVER_POS := Vector2(350.0, 1235.0)

var conveyor_bought := false
var conveyor_items: Array = []
var feeder_bought := false
var feeder_timer := 0
var feeder_ticks := 2
var craftbot_bought := false
var craftbot_timer := 0
var craftbot_ticks := 2
var loader_bought := false
var loader_timer := 0
var loader_ticks := 10
var server_bought := false
var server_timer := 0
var server_ticks := 8

var _time := 0.0


func configure(
		p_conveyor: bool, p_conveyor_items: Array,
		p_feeder: bool, p_feeder_timer: int, p_feeder_ticks: int,
		p_craftbot: bool, p_craftbot_timer: int, p_craftbot_ticks: int,
		p_loader: bool, p_loader_timer: int, p_loader_ticks: int,
		p_server: bool, p_server_timer: int, p_server_ticks: int) -> void:
	conveyor_bought = p_conveyor
	conveyor_items = p_conveyor_items.duplicate()
	feeder_bought = p_feeder
	feeder_timer = p_feeder_timer
	feeder_ticks = maxi(1, p_feeder_ticks)
	craftbot_bought = p_craftbot
	craftbot_timer = p_craftbot_timer
	craftbot_ticks = maxi(1, p_craftbot_ticks)
	loader_bought = p_loader
	loader_timer = p_loader_timer
	loader_ticks = maxi(1, p_loader_ticks)
	server_bought = p_server
	server_timer = p_server_timer
	server_ticks = maxi(1, p_server_ticks)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func conveyor_point(progress: float) -> Vector2:
	var t := clampf(progress, 0.0, 1.0) * float(CONVEYOR_PATH.size() - 1)
	var i := mini(int(t), CONVEYOR_PATH.size() - 2)
	var local := t - float(i)
	return (CONVEYOR_PATH[i] as Vector2).lerp(CONVEYOR_PATH[i + 1] as Vector2, local)


func _draw() -> void:
	if conveyor_bought:
		_draw_conveyor()
	if feeder_bought:
		_draw_robot_arm(FEEDER_POS, 0.55, sin(_time * 3.6) * 0.55, Color("#ffd45e"), 1.0, false)
	if craftbot_bought:
		_draw_robot_arm(CRAFTBOT_POS, -0.75, sin(_time * 3.1 + 1.0) * 0.65, Color("#7cd6ff"), 0.94, true)
	if loader_bought:
		_draw_robot_arm(LOADER_POS, -1.55, sin(_time * 2.6 + 2.0) * 0.55, Color("#ff9f43"), 1.05, false)
	if server_bought:
		_draw_robot_arm(SERVER_POS, 1.15, sin(_time * 3.3 + 0.6) * 0.5, Color("#9be29b"), 0.82, false)


func _draw_conveyor() -> void:
	var outline := Style.OUTLINE_DEEP
	# Belt frame.
	for i in range(CONVEYOR_PATH.size() - 1):
		var a: Vector2 = CONVEYOR_PATH[i]
		var b: Vector2 = CONVEYOR_PATH[i + 1]
		draw_line(a, b, outline, 36.0, true)
		draw_line(a, b, Color("#5d6a80"), 28.0, true)
		draw_line(a, b, Color("#374256"), 18.0, true)
	# Moving rollers / cleats along the belt.
	var total_segments := 12
	for k in total_segments:
		var frac := fmod(float(k) / float(total_segments) + _time * 0.24, 1.0)
		var p := conveyor_point(frac)
		var p2 := conveyor_point(minf(1.0, frac + 0.03))
		var dir := (p2 - p).normalized()
		var normal := Vector2(-dir.y, dir.x)
		draw_line(p + normal * 10.0, p - normal * 10.0, Color("#f2c14e"), 4.0, true)
	# Support legs.
	for frac in [0.15, 0.45, 0.75]:
		var p3 := conveyor_point(frac)
		draw_line(p3, p3 + Vector2(0.0, 34.0), outline, 12.0, true)
		draw_line(p3, p3 + Vector2(0.0, 34.0), Color("#7b879b"), 6.0, true)
	# Logs riding the conveyor.
	for progress in conveyor_items:
		var lp := conveyor_point(float(progress))
		var p2 := conveyor_point(minf(1.0, float(progress) + 0.05))
		var dir := (p2 - lp).normalized()
		var ang := dir.angle() + PI * 0.5
		_draw_log(lp.rotated(0.0) + Vector2(0.0, -16.0), ang)


func _draw_log(c: Vector2, tilt: float) -> void:
	var log_tex := Art.texture("lumber_log")
	if log_tex != null:
		Art.draw_rotated(self, log_tex, c, 34.0, tilt)
		return
	var outline := Style.OUTLINE_DEEP
	var w := 41.0
	var h := 13.0
	var pts := PackedVector2Array([
		c + Vector2(-w * 0.5, -h * 0.5).rotated(tilt),
		c + Vector2(w * 0.5, -h * 0.5).rotated(tilt),
		c + Vector2(w * 0.5, h * 0.5).rotated(tilt),
		c + Vector2(-w * 0.5, h * 0.5).rotated(tilt),
	])
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), outline, 4.0, true)
	Style.gradient_polygon(self, pts, Color("#e2a768"), Color("#a86a34"))
	var end_c := c + Vector2(-w * 0.36, 0.0).rotated(tilt)
	draw_circle(end_c, h * 0.5, outline)
	Style.gradient_circle(self, end_c, h * 0.38, Color("#f5cf99"), Color("#c98e52"))


func _draw_robot_arm(base: Vector2, base_angle: float, swing: float, color: Color, s: float, with_load: bool) -> void:
	var outline := Style.OUTLINE_DEEP
	var arm_tex := Art.texture("lumber_robot_arm")
	if arm_tex != null:
		Style.fill_ellipse(self, base + Vector2(0.0, 18.0 * s), Vector2(30.0 * s, 9.0 * s), Color(0.05, 0.05, 0.1, 0.24))
		draw_set_transform(base + Vector2(0.0, 18.0 * s), swing * 0.35, Vector2.ONE)
		Art.draw_bottom_centered(self, arm_tex, Vector2.ZERO, 118.0 * s)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if with_load:
			Style.gradient_circle(self, base + Vector2(26.0 * s, -22.0 * s), 7.0 * s, Color("#f6cf9a"), Color("#c0854a"))
		draw_circle(base + Vector2(-14.0 * s, 4.0 * s), 4.5 * s, outline)
		Style.gradient_circle(self, base + Vector2(-14.0 * s, 4.0 * s), 3.0 * s, Color("#b9ffca"), Color("#41b86b"))
		return
	# Base pedestal.
	Style.fill_ellipse(self, base + Vector2(0.0, 18.0 * s), Vector2(26.0 * s, 8.0 * s), Color(0.05, 0.05, 0.1, 0.26))
	var pedestal := Rect2(base.x - 18.0 * s, base.y, 36.0 * s, 18.0 * s)
	Style.gradient_round_rect(self, pedestal.grow(3.0), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, pedestal, 8.0, Color("#8d9ab0"), Color("#4f5b70"), 4)
	Style.gradient_circle(self, base, 14.0 * s, Color("#c6d2e4"), Color("#6f7b90"))
	var shoulder := base + Vector2(0.0, -12.0 * s)
	var upper_angle := base_angle + swing
	var elbow := shoulder + Vector2(cos(upper_angle), sin(upper_angle)) * 44.0 * s
	var lower_angle := upper_angle + 0.9 - swing * 0.4
	var tip := elbow + Vector2(cos(lower_angle), sin(lower_angle)) * 36.0 * s
	_draw_arm_beam(shoulder, elbow, 14.0 * s, color)
	_draw_arm_beam(elbow, tip, 10.0 * s, color.lightened(0.12))
	draw_circle(elbow, 9.0 * s, outline)
	Style.gradient_circle(self, elbow, 6.5 * s, Color("#e6edf6"), Color("#7d8aa0"))
	# Gripper.
	var gdir := (tip - elbow).normalized()
	var gn := Vector2(-gdir.y, gdir.x)
	draw_line(tip - gn * 10.0 * s, tip + gdir * 10.0 * s - gn * 10.0 * s, outline, 5.0 * s, true)
	draw_line(tip + gn * 10.0 * s, tip + gdir * 10.0 * s + gn * 10.0 * s, outline, 5.0 * s, true)
	if with_load:
		# A little chair/table icon held by the craftbot.
		draw_circle(tip + gdir * 12.0 * s, 10.0 * s, outline)
		Style.gradient_circle(self, tip + gdir * 12.0 * s, 7.5 * s, Color("#f6cf9a"), Color("#c0854a"))
	# Status lamp.
	var lamp := base + Vector2(0.0, -34.0 * s)
	draw_circle(lamp, 6.0 * s, outline)
	Style.gradient_circle(self, lamp, 4.0 * s, Color("#b9ffca"), Color("#41b86b"))


func _draw_arm_beam(a: Vector2, b: Vector2, width: float, color: Color) -> void:
	var outline := Style.OUTLINE_DEEP
	draw_line(a, b, outline, width + 7.0, true)
	draw_line(a, b, color, width, true)
	var dir := (b - a).normalized()
	var normal := Vector2(-dir.y, dir.x)
	draw_line(a + normal * width * 0.22, b + normal * width * 0.22, Color(1, 1, 1, 0.28), maxf(2.0, width * 0.22), true)
