class_name FarmWorldView
extends Node2D
## Painted farm world for the movement prototype: 2.5D cartoon pass with
## shaded playfield, dirt path, barn/coop (grows with coop level), wheat field
## with per-plot ripeness, feed bin, market stall, nests, in-world purchase
## pads and HUD stat pills. Pure drawing + layout helpers.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/farm/farm_art.gd")

# Playfield bounds and station positions (root coordinates, 1080x1920).
const PLAY_RECT := Rect2(64.0, 388.0, 952.0, 1180.0)
const MONEY_PILL := Rect2(64.0, 288.0, 320.0, 84.0)
const FEED_PILL := Rect2(380.0, 288.0, 296.0, 84.0)
const COOP_PILL := Rect2(692.0, 288.0, 324.0, 84.0)
const TROUGH_CENTER := Vector2(640.0, 540.0)
const STALL_CENTER := Vector2(840.0, 1395.0)
const FIELD_RECT := Rect2(74.0, 1002.0, 440.0, 520.0)
const PLOT_COUNT := 9
const PLOT_COLS := 3
const PLOT_ORIGIN := Vector2(154.0, 1080.0)
const PLOT_STEP := Vector2(140.0, 134.0)
const PAD_SIZE := Vector2(140.0, 74.0)

var coop_level := 0
var nest_count := 5
var plot_timers: Array = []
var wheat_regrow_ticks := 20
var feed_shown := 0
var seller_hired := false
var pads: Array = []
var _pads_sig := ""


func configure(p_coop_level: int, p_nest_count: int, p_plot_timers: Array, p_feed: int, p_regrow_ticks: int) -> void:
	coop_level = p_coop_level
	nest_count = maxi(1, p_nest_count)
	plot_timers = p_plot_timers.duplicate()
	wheat_regrow_ticks = maxi(1, p_regrow_ticks)
	feed_shown = p_feed
	queue_redraw()


func set_plots(p_plot_timers: Array) -> void:
	plot_timers = p_plot_timers.duplicate()
	queue_redraw()


func set_feed(p_feed: int) -> void:
	if feed_shown == p_feed:
		return
	feed_shown = p_feed
	queue_redraw()


func set_coop(p_coop_level: int, p_nest_count: int, p_regrow_ticks: int) -> void:
	coop_level = p_coop_level
	nest_count = maxi(1, p_nest_count)
	wheat_regrow_ticks = maxi(1, p_regrow_ticks)
	queue_redraw()


func set_seller(value: bool) -> void:
	if seller_hired == value:
		return
	seller_hired = value
	queue_redraw()


## In-world purchase pads: `[{"id": String, "center": Vector2, "affordable": bool}]`.
func set_pads(new_pads: Array) -> void:
	var sig := ""
	for p in new_pads:
		sig += "%s:%.0f:%.0f:%d;" % [str(p["id"]), (p["center"] as Vector2).x, (p["center"] as Vector2).y, 1 if bool(p["affordable"]) else 0]
	if sig == _pads_sig:
		return
	_pads_sig = sig
	pads = new_pads.duplicate(true)
	queue_redraw()


func plot_center(i: int) -> Vector2:
	var col := i % PLOT_COLS
	var row := i / PLOT_COLS
	return PLOT_ORIGIN + Vector2(float(col) * PLOT_STEP.x, float(row) * PLOT_STEP.y)


func nest_center(slot: int) -> Vector2:
	var per_row := 5
	var row := slot / per_row
	var col := slot % per_row
	var in_row := mini(per_row, maxi(1, nest_count - row * per_row))
	var x := 506.0 + (float(col) - float(in_row - 1) * 0.5) * 136.0
	var y := 836.0 + float(row) * 112.0
	return Vector2(x, y)


func chicken_anchor(i: int, total: int) -> Vector2:
	var row0 := mini(7, total)
	var row := 0 if i < row0 else 1
	var cols := row0 if row == 0 else maxi(1, total - row0)
	var col := i if row == 0 else i - row0
	var x := 506.0 + (float(col) - float(cols - 1) * 0.5) * 122.0
	var y := 676.0 if row == 0 else 746.0
	return Vector2(x, y)


func _outlined_ellipse(center: Vector2, radii: Vector2, fill: Color, line: float) -> void:
	Style.fill_ellipse(self, center, radii + Vector2(line, line), Style.OUTLINE_DEEP)
	Style.fill_ellipse(self, center, radii, fill)


func _outlined_circle(center: Vector2, radius: float, fill_top: Color, fill_bottom: Color, line: float) -> void:
	draw_circle(center, radius + line, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, center, radius, fill_top, fill_bottom)


func _draw() -> void:
	_draw_playfield()
	_draw_decor()
	_draw_paths()
	_draw_barn()
	_draw_trough()
	_draw_nests()
	_draw_field()
	_draw_stall()
	_draw_pads()
	_draw_stat_pills()


# --- ground ----------------------------------------------------------------

func _draw_playfield() -> void:
	var rect := PLAY_RECT
	var radius := 40.0
	Style.gradient_round_rect(self, Rect2(rect.position + Vector2(0.0, 8.0), rect.size), radius, Color(0.02, 0.02, 0.10, 0.35), Color(0.02, 0.02, 0.10, 0.22), 8)
	Style.gradient_round_rect(self, rect, radius, Color("#63b56c"), Color("#357e4d"), 8)
	# Soft light and shade patches for a painted lawn.
	Style.fill_ellipse(self, Vector2(280.0, 640.0), Vector2(240.0, 150.0), Color(1.0, 0.97, 0.72, 0.07), 36)
	Style.fill_ellipse(self, Vector2(800.0, 860.0), Vector2(220.0, 150.0), Color(1.0, 0.97, 0.72, 0.06), 36)
	Style.fill_ellipse(self, Vector2(320.0, 1300.0), Vector2(230.0, 160.0), Color(0.05, 0.25, 0.12, 0.09), 36)
	Style.fill_ellipse(self, Vector2(840.0, 1500.0), Vector2(190.0, 110.0), Color(0.05, 0.25, 0.12, 0.09), 36)
	Style.outline_round_rect(self, rect, radius, Style.OUTLINE_DEEP, 6.0, 8)
	Style.outline_round_rect(self, rect.grow(-8.0), radius - 7.0, Color(1, 1, 1, 0.16), 3.0, 8)
	# Grass tufts (deterministic scatter, avoiding pads/field).
	var tufts := [
		Vector2(120.0, 620.0), Vector2(330.0, 720.0), Vector2(690.0, 640.0), Vector2(760.0, 760.0),
		Vector2(960.0, 820.0), Vector2(120.0, 900.0), Vector2(560.0, 1010.0), Vector2(720.0, 1030.0),
		Vector2(950.0, 1080.0), Vector2(600.0, 1180.0), Vector2(660.0, 1520.0), Vector2(900.0, 1540.0),
		Vector2(540.0, 1530.0), Vector2(590.0, 700.0), Vector2(840.0, 640.0), Vector2(360.0, 990.0),
	]
	for i in tufts.size():
		var p: Vector2 = tufts[i]
		var col := Color(0.12, 0.40, 0.20, 0.52) if i % 2 == 0 else Color(0.70, 0.92, 0.55, 0.35)
		draw_line(p, p + Vector2(-8.0, -13.0), col, 4.0, true)
		draw_line(p, p + Vector2(0.0, -17.0), col, 4.0, true)
		draw_line(p, p + Vector2(8.0, -13.0), col, 4.0, true)
	# Tiny wildflowers along the edges.
	var flowers := [
		Vector2(560.0, 1520.0), Vector2(620.0, 1548.0), Vector2(760.0, 1545.0), Vector2(940.0, 1532.0),
		Vector2(980.0, 1090.0), Vector2(96.0, 560.0), Vector2(430.0, 420.0), Vector2(820.0, 1086.0),
	]
	for i in flowers.size():
		var f: Vector2 = flowers[i]
		var petal := Color("#fff6d8") if i % 3 == 0 else (Color("#ffc0d4") if i % 3 == 1 else Color("#ffe06a"))
		for a in 5:
			var ang := TAU * float(a) / 5.0
			draw_circle(f + Vector2(cos(ang), sin(ang)) * 5.0, 3.2, petal)
		draw_circle(f, 2.8, Color("#f08a2c"))


func _draw_paths() -> void:
	var path_pts := [
		Vector2(294.0, 1010.0), Vector2(262.0, 944.0), Vector2(226.0, 800.0), Vector2(206.0, 676.0),
	]
	var path_pts2 := [
		Vector2(330.0, 676.0), Vector2(470.0, 646.0), Vector2(600.0, 598.0),
	]
	var path_pts3 := [Vector2(842.0, 1010.0), Vector2(842.0, 1126.0)]
	var paths := [path_pts, path_pts2, path_pts3]
	for layer in 3:
		var w: float = [92.0, 74.0, 40.0][layer]
		var col: Color = [Color(0.47, 0.35, 0.18, 0.32), Color("#d3b173"), Color("#e6cb92")][layer]
		for pts in paths:
			for i in pts.size() - 1:
				draw_line(pts[i], pts[i + 1], col, w, true)
	# Path pebbles.
	var pebbles := [Vector2(287.0, 990.0), Vector2(250.0, 906.0), Vector2(214.0, 730.0), Vector2(360.0, 668.0),
		Vector2(540.0, 620.0), Vector2(842.0, 1062.0), Vector2(830.0, 1110.0), Vector2(232.0, 760.0)]
	for pb in pebbles:
		Style.fill_ellipse(self, pb, Vector2(9.0, 5.5), Color(0.45, 0.34, 0.18, 0.45))
		Style.fill_ellipse(self, pb + Vector2(-2.0, -2.0), Vector2(6.0, 3.0), Color(1.0, 0.94, 0.78, 0.35))


func _draw_decor() -> void:
	# White fence along the back edge.
	_draw_fence_run(Vector2(432.0, 404.0), Vector2(1004.0, 404.0))
	# Apple tree on the back-right lawn.
	_draw_tree(Vector2(862.0, 452.0), 1.0)
	# Small hay bale near the barn's right side.
	_draw_hay_bale(Vector2(588.0, 1190.0))
	# Little bushes.
	_draw_bush(Vector2(590.0, 1546.0), 0.9)
	_draw_bush(Vector2(982.0, 1046.0), 0.7)


func _draw_fence_run(from: Vector2, to: Vector2) -> void:
	var fence_art := Art.texture("fence")
	if fence_art != null:
		# Tile the fence segment so each tile keeps the original post spacing.
		var tiles := 6
		var step := (to.x - from.x) / float(tiles)
		var tile_h := step * float(fence_art.get_height()) / float(fence_art.get_width())
		for i in tiles:
			var cx := from.x + (float(i) + 0.5) * step
			Art.draw_bottom_centered(self, fence_art, Vector2(cx, from.y + 24.0), tile_h)
		return
	var outline := Style.OUTLINE_DEEP
	for ry in [-12.0, 10.0]:
		draw_line(from + Vector2(0.0, ry), to + Vector2(0.0, ry), outline, 15.0, true)
		draw_line(from + Vector2(0.0, ry), to + Vector2(0.0, ry), Color("#f6f9ff"), 9.0, true)
		draw_line(from + Vector2(0.0, ry - 2.0), to + Vector2(0.0, ry - 2.0), Color(1, 1, 1, 0.7), 3.0, true)
	var count := int((to.x - from.x) / 46.0)
	for i in count + 1:
		var x := from.x + float(i) * 46.0
		var post := Rect2(x - 8.0, from.y - 34.0, 16.0, 58.0)
		Style.gradient_round_rect(self, post.grow(3.0), 7.0, outline, outline, 4)
		Style.gradient_round_rect(self, post, 7.0, Color("#ffffff"), Color("#c3d2ec"), 4)
		Style.fill_ellipse(self, Vector2(x, from.y - 34.0), Vector2(8.0, 4.5), Color("#ffffff"))


func _draw_tree(center: Vector2, scale_f: float) -> void:
	var s := scale_f
	var outline := Style.OUTLINE_DEEP
	# Ground shadow.
	Style.fill_ellipse(self, center + Vector2(0.0, 64.0 * s), Vector2(62.0 * s, 16.0 * s), Color(0.05, 0.20, 0.10, 0.35))
	var tree_art := Art.texture("tree")
	if tree_art != null:
		Art.draw_bottom_centered(self, tree_art, center + Vector2(0.0, 64.0 * s), 155.0 * s)
		return
	# Trunk.
	var trunk := Rect2(center.x - 11.0 * s, center.y + 6.0 * s, 22.0 * s, 58.0 * s)
	Style.gradient_round_rect(self, trunk.grow(3.0), 9.0 * s, outline, outline, 4)
	Style.gradient_round_rect(self, trunk, 9.0 * s, Color("#a56a3a"), Color("#6d4120"), 4)
	draw_line(center + Vector2(-5.0 * s, 14.0 * s), center + Vector2(-5.0 * s, 52.0 * s), Color(1, 1, 1, 0.18), 4.0 * s, true)
	# Canopy blobs (dark rim, mid, highlights).
	var blobs := [
		[Vector2(-34.0, -22.0), 34.0], [Vector2(34.0, -20.0), 34.0], [Vector2(0.0, -48.0), 42.0],
		[Vector2(-18.0, 4.0), 30.0], [Vector2(22.0, 2.0), 30.0], [Vector2(0.0, -14.0), 40.0],
	]
	for b in blobs:
		draw_circle(center + (b[0] as Vector2) * s, (float(b[1]) + 5.0) * s, outline)
	for b in blobs:
		var c := center + (b[0] as Vector2) * s
		var r := float(b[1]) * s
		Style.gradient_circle(self, c + Vector2(0.0, 3.0 * s), r, Color("#8fe063"), Color("#3d9c4c"))
	for b in blobs:
		var c := center + (b[0] as Vector2) * s
		var r := float(b[1]) * s
		Style.fill_ellipse(self, c + Vector2(-r * 0.28, -r * 0.34), Vector2(r * 0.42, r * 0.26), Color(1, 1, 1, 0.20))
	# Apples.
	for ap in [Vector2(-30.0, -26.0), Vector2(22.0, -44.0), Vector2(36.0, -6.0), Vector2(-6.0, -8.0), Vector2(-8.0, -56.0)]:
		var ac := center + (ap as Vector2) * s
		draw_circle(ac, 10.5 * s, outline)
		Style.gradient_circle(self, ac, 8.0 * s, Color("#ff6b6b"), Color("#c92f3d"))
		draw_circle(ac + Vector2(-2.5 * s, -2.8 * s), 2.4 * s, Color(1, 1, 1, 0.55))


func _draw_hay_bale(center: Vector2) -> void:
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, center + Vector2(0.0, 22.0), Vector2(38.0, 11.0), Color(0.05, 0.20, 0.10, 0.30))
	var box := Rect2(center.x - 34.0, center.y - 18.0, 68.0, 40.0)
	Style.gradient_round_rect(self, box.grow(3.5), 11.0, outline, outline, 6)
	Style.gradient_round_rect(self, box, 11.0, Color("#ffe27a"), Color("#c99632"), 6)
	for i in 3:
		var ly := center.y - 8.0 + float(i) * 11.0
		draw_line(Vector2(center.x - 26.0, ly), Vector2(center.x + 26.0, ly), Color(0.55, 0.38, 0.10, 0.5), 3.0, true)
	draw_line(Vector2(center.x - 22.0, center.y - 14.0), Vector2(center.x - 10.0, center.y - 16.0), Color(1, 1, 1, 0.35), 3.0, true)


func _draw_bush(center: Vector2, scale_f: float) -> void:
	var s := scale_f
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, center + Vector2(0.0, 20.0 * s), Vector2(34.0 * s, 9.0 * s), Color(0.05, 0.20, 0.10, 0.30))
	for b in [[Vector2(-16.0, 4.0), 20.0], [Vector2(16.0, 4.0), 20.0], [Vector2(0.0, -12.0), 24.0]]:
		draw_circle(center + (b[0] as Vector2) * s, (float(b[1]) + 4.0) * s, outline)
	for b in [[Vector2(-16.0, 4.0), 20.0], [Vector2(16.0, 4.0), 20.0], [Vector2(0.0, -12.0), 24.0]]:
		var c := center + (b[0] as Vector2) * s
		Style.gradient_circle(self, c, float(b[1]) * s, Color("#84da5e"), Color("#3d9548"))
	Style.fill_ellipse(self, center + Vector2(-8.0 * s, -18.0 * s), Vector2(14.0 * s, 7.0 * s), Color(1, 1, 1, 0.20))


# --- barn ------------------------------------------------------------------

func _draw_barn() -> void:
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, Vector2(214.0, 678.0), Vector2(186.0, 20.0), Color(0.02, 0.02, 0.10, 0.30))
	var barn_art := Art.texture("barn")
	if barn_art != null:
		var wing_art := Art.texture("barn_wing")
		for k in range(1, coop_level + 1):
			var wx := 368.0 + float(k - 1) * 88.0
			if wing_art != null:
				Art.draw_bottom_centered(self, wing_art, Vector2(wx + 46.0, 677.0), 205.0)
			else:
				_draw_barn_wing(wx, k)
		Art.draw_bottom_centered(self, barn_art, Vector2(224.0, 678.0), 302.0)
		return

	# Coop wings added by each coop level (drawn first, attached to the barn's right).
	for k in range(1, coop_level + 1):
		_draw_barn_wing(368.0 + float(k - 1) * 88.0, k)

	# Main barn: front gable wall with depth extruded to the back-right.
	var boom := Vector2(38.0, -24.0)
	# Side wall.
	var side := PackedVector2Array([
		Vector2(330.0, 456.0), Vector2(330.0, 676.0), Vector2(368.0, 652.0), Vector2(368.0, 432.0),
	])
	Style.gradient_polygon(self, side, Color("#b23a32"), Color("#7f2623"))
	outline_polyline(side, outline, 5.0)
	# Front wall + gable.
	var front := PackedVector2Array([
		Vector2(90.0, 676.0), Vector2(90.0, 456.0), Vector2(210.0, 396.0), Vector2(330.0, 456.0), Vector2(330.0, 676.0),
	])
	Style.gradient_polygon(self, front, Color("#ef6a58"), Color("#bd4136"))
	outline_polyline(front, outline, 5.0)
	# White corner trims.
	for tx in [90.0, 318.0]:
		var trim := Rect2(tx, 456.0, 12.0, 220.0)
		Style.gradient_round_rect(self, trim, 4.0, Color("#f6f9ff"), Color("#cfdcf2"), 4)
		Style.outline_round_rect(self, trim, 4.0, outline, 3.0, 4)
	# Roof slabs (left brighter, right darker) receding to B + depth.
	var eave_l := Vector2(78.0, 460.0)
	var eave_r := Vector2(342.0, 460.0)
	var apex := Vector2(210.0, 388.0)
	var ridge_back := apex + boom
	var roof_r := PackedVector2Array([apex, eave_r, eave_r + boom, ridge_back])
	var roof_l := PackedVector2Array([eave_l, apex, ridge_back, eave_l + boom])
	Style.gradient_polygon(self, roof_l, Color("#e0674f"), Color("#b43a34"))
	outline_polyline(roof_l, outline, 5.0)
	Style.gradient_polygon(self, roof_r, Color("#c44b3c"), Color("#8a2a28"))
	outline_polyline(roof_r, outline, 5.0)
	# Roof ridge highlight.
	draw_line(apex + Vector2(0.0, 6.0), eave_l + Vector2(6.0, 4.0), Color(1, 1, 1, 0.20), 6.0, true)
	draw_line(apex, ridge_back, Color(1, 1, 1, 0.30), 5.0, true)
	# Gable trim board.
	draw_polyline(PackedVector2Array([Vector2(96.0, 458.0), Vector2(210.0, 402.0), Vector2(324.0, 458.0)]), Color("#f6f9ff"), 10.0, true)
	draw_polyline(PackedVector2Array([Vector2(96.0, 458.0), Vector2(210.0, 402.0), Vector2(324.0, 458.0)]), outline, 2.5, true)

	# Open double door with hay and an egg inside.
	var door := Rect2(168.0, 566.0, 84.0, 110.0)
	Style.gradient_round_rect(self, door.grow(7.0), 34.0, Color("#f6f9ff"), Color("#cfdcf2"), 8)
	Style.outline_round_rect(self, door.grow(7.0), 34.0, outline, 4.0, 8)
	var inner := Rect2(175.0, 573.0, 70.0, 103.0)
	Style.gradient_round_rect(self, inner, 28.0, Color("#6b3418"), Color("#2b140a"), 8)
	# Hay pile at the bottom of the doorway.
	Style.fill_ellipse(self, Vector2(210.0, 662.0), Vector2(34.0, 13.0), Color("#c99632"))
	Style.fill_ellipse(self, Vector2(210.0, 658.0), Vector2(28.0, 9.0), Color("#ffe27a"))
	Style.fill_ellipse(self, Vector2(198.0, 650.0), Vector2(7.0, 9.0), Style.OUTLINE_DEEP)
	Style.fill_ellipse(self, Vector2(198.0, 650.0), Vector2(5.0, 7.0), Color("#fffdf4"))
	# Cross braces on the lower door frame.
	for seg in [[Vector2(173.0, 610.0), Vector2(247.0, 668.0)], [Vector2(247.0, 610.0), Vector2(173.0, 668.0)]]:
		draw_line(seg[0], seg[1], outline, 11.0, true)
		draw_line(seg[0], seg[1], Color("#f6f9ff"), 6.0, true)

	# Loft window.
	Style.gradient_circle(self, Vector2(210.0, 502.0), 30.0, Color("#f6f9ff"), Color("#cfdcf2"))
	draw_arc(Vector2(210.0, 502.0), 30.0, 0.0, TAU, 36, outline, 4.0, true)
	Style.gradient_circle(self, Vector2(210.0, 502.0), 21.0, Color("#ffe9a8"), Color("#d89a3c"))
	draw_line(Vector2(190.0, 502.0), Vector2(230.0, 502.0), outline, 4.0, true)
	draw_line(Vector2(210.0, 482.0), Vector2(210.0, 522.0), outline, 4.0, true)


func _draw_barn_wing(wx: float, k: int) -> void:
	var outline := Style.OUTLINE_DEEP
	var depth := Vector2(16.0, -10.0)
	# Side wall.
	var side := PackedVector2Array([
		Vector2(wx + 84.0, 532.0), Vector2(wx + 84.0, 676.0), Vector2(wx + 100.0, 666.0), Vector2(wx + 100.0, 522.0),
	])
	Style.gradient_polygon(self, side, Color("#a8342c"), Color("#7a2522"))
	outline_polyline(side, outline, 4.5)
	# Front gable wall.
	var front := PackedVector2Array([
		Vector2(wx, 676.0), Vector2(wx, 532.0), Vector2(wx + 42.0, 492.0), Vector2(wx + 84.0, 532.0), Vector2(wx + 84.0, 676.0),
	])
	Style.gradient_polygon(self, front, Color("#f17a5f") if k % 2 == 1 else Color("#ec6f57"), Color("#bb4437"))
	outline_polyline(front, outline, 4.5)
	# Roof band (front gable edge + receding ridge).
	draw_polyline(PackedVector2Array([Vector2(wx + 10.0, 526.0), Vector2(wx + 52.0, 486.0), Vector2(wx + 94.0, 526.0)]), outline, 20.0, true)
	draw_polyline(PackedVector2Array([Vector2(wx + 10.0, 526.0), Vector2(wx + 52.0, 486.0), Vector2(wx + 94.0, 526.0)]), Color("#9a3530"), 13.0, true)
	# Draw as thick polyline instead for a clean pitched roof.
	draw_polyline(PackedVector2Array([Vector2(wx - 5.0, 534.0), Vector2(wx + 42.0, 491.0), Vector2(wx + 89.0, 534.0)]), outline, 21.0, true)
	draw_polyline(PackedVector2Array([Vector2(wx - 5.0, 534.0), Vector2(wx + 42.0, 491.0), Vector2(wx + 89.0, 534.0)]), Color("#c44b3c"), 14.0, true)
	# Highlight on the left slope.
	draw_line(Vector2(wx - 3.0, 527.0), Vector2(wx + 40.0, 487.0), Color(1, 1, 1, 0.28), 4.0, true)
	# Lit window.
	var win := Rect2(wx + 26.0, 572.0, 32.0, 32.0)
	Style.gradient_round_rect(self, win.grow(4.5), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, win, 8.0, Color("#fff0bc"), Color("#e0aa4a"), 4)
	draw_line(Vector2(wx + 42.0, 572.0), Vector2(wx + 42.0, 604.0), outline, 3.0, true)
	draw_line(Vector2(wx + 26.0, 588.0), Vector2(wx + 58.0, 588.0), outline, 3.0, true)
	# Little door.
	var d := Rect2(wx + 28.0, 634.0, 28.0, 42.0)
	Style.gradient_round_rect(self, d.grow(3.0), 12.0, outline, outline, 6)
	Style.gradient_round_rect(self, d, 12.0, Color("#6b3418"), Color("#3a1c0d"), 6)


func outline_polyline(pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2:
		return
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	draw_polyline(closed, color, width, true)


# --- trough ----------------------------------------------------------------

func _draw_trough() -> void:
	var c := TROUGH_CENTER
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, Vector2(c.x, c.y + 58.0), Vector2(108.0, 18.0), Color(0.02, 0.02, 0.10, 0.28))
	var trough_art := Art.texture("trough")
	if trough_art != null:
		var mod := Color(1, 1, 1, 1) if feed_shown > 0 else Color(0.78, 0.78, 0.80, 1.0)
		Art.draw_bottom_centered(self, trough_art, Vector2(c.x, c.y + 58.0), 165.0, mod)
		return
	# Legs.
	for lx in [-72.0, 62.0]:
		var leg := Rect2(c.x + lx, c.y + 30.0, 16.0, 26.0)
		Style.gradient_round_rect(self, leg.grow(3.0), 6.0, outline, outline, 4)
		Style.gradient_round_rect(self, leg, 6.0, Color("#9a6a3a"), Color("#6b4522"), 4)
	# Body front.
	var outer := Rect2(c.x - 94.0, c.y - 34.0, 188.0, 84.0)
	Style.gradient_round_rect(self, outer.grow(4.0), 22.0, outline, outline, 8)
	Style.gradient_round_rect(self, outer, 22.0, Color("#d29a5c"), Color("#96622f"), 8)
	# Plank lines.
	for px in [-52.0, -14.0, 24.0, 60.0]:
		draw_line(Vector2(c.x + px, c.y - 12.0), Vector2(c.x + px, c.y + 44.0), Color(0.28, 0.16, 0.06, 0.28), 3.0, true)
	# Open top rim.
	var top := Rect2(c.x - 80.0, c.y - 40.0, 160.0, 46.0)
	Style.gradient_round_rect(self, top, 18.0, outline, outline, 8)
	Style.gradient_round_rect(self, Rect2(c.x - 75.0, c.y - 35.0, 150.0, 36.0), 14.0, Color("#5a3719"), Color("#3d2410"), 8)
	# Feed heap (grows with stock, visual cap 20).
	if feed_shown > 0:
		var frac := clampf(float(feed_shown) / 20.0, 0.0, 1.0)
		var rx := 34.0 + 34.0 * frac
		var ry := 9.0 + 8.0 * frac
		var hc := Vector2(c.x, c.y - 14.0)
		Style.fill_ellipse(self, hc, Vector2(rx + 3.0, ry + 3.0), outline)
		Style.fill_ellipse(self, hc, Vector2(rx, ry), Color("#e8b64a"))
		Style.fill_ellipse(self, hc + Vector2(-4.0, -3.0), Vector2(rx * 0.62, ry * 0.5), Color("#ffd97a"))
		for g in 5:
			var gx := c.x + (float(g) - 2.0) * rx * 0.28
			draw_circle(Vector2(gx, c.y - 14.0 - ry * 0.35), 4.5, Color("#ffe9a8"))
	# Rim highlight.
	draw_line(Vector2(c.x - 66.0, c.y - 34.0), Vector2(c.x + 52.0, c.y - 34.0), Color(1, 1, 1, 0.25), 4.0, true)


# --- nests -----------------------------------------------------------------

func _draw_nests() -> void:
	var nest_art := Art.texture("nest")
	for slot in nest_count:
		var c := nest_center(slot)
		# Shadow.
		Style.fill_ellipse(self, c + Vector2(0.0, 7.0), Vector2(58.0, 34.0), Color(0.05, 0.20, 0.10, 0.30))
		if nest_art != null:
			Art.draw_centered(self, nest_art, c, 100.0)
			continue
		# Straw ring.
		_outlined_ellipse(c, Vector2(52.0, 30.0), Color("#b9853c"), 4.0)
		Style.fill_ellipse(self, c + Vector2(0.0, 4.0), Vector2(50.0, 27.0), Color("#d9a452"))
		Style.fill_ellipse(self, c + Vector2(0.0, 1.0), Vector2(46.0, 23.0), Color("#a8712f"))
		# Dark hollow.
		Style.fill_ellipse(self, c + Vector2(0.0, -2.0), Vector2(38.0, 18.0), Color("#4a3116"))
		Style.fill_ellipse(self, c + Vector2(0.0, -4.0), Vector2(35.0, 14.5), Color("#23150a"))
		# Straw strands around the rim.
		for a in [0.25, 0.85, 1.45, 2.05, 2.65, 3.25]:
			var p0 := c + Vector2(cos(a) * 41.0, sin(a) * 22.0)
			var p1 := c + Vector2(cos(a + 0.30) * 56.0, sin(a + 0.30) * 32.0)
			draw_line(p0, p1, Color("#ffd98a"), 4.0, true)
			draw_line(p0 + Vector2(2.0, 3.0), p0 + Vector2(6.0, 5.0), Color(0.22, 0.13, 0.04, 0.5), 2.5, true)


# --- wheat field -----------------------------------------------------------

func _draw_field() -> void:
	var rect := FIELD_RECT
	var outline := Style.OUTLINE_DEEP
	Style.gradient_round_rect(self, Rect2(rect.position + Vector2(0.0, 6.0), rect.size), 26.0, Color(0.02, 0.02, 0.10, 0.28), Color(0.02, 0.02, 0.10, 0.18), 8)
	Style.gradient_round_rect(self, rect, 26.0, Color("#8a5d35"), Color("#5f3d21"), 8)
	Style.outline_round_rect(self, rect, 26.0, outline, 5.0, 8)
	Style.outline_round_rect(self, rect.grow(-7.0), 20.0, Color(1, 1, 1, 0.10), 3.0, 8)
	for i in PLOT_COUNT:
		var c := plot_center(i)
		var plot := Rect2(c.x - 52.0, c.y - 46.0, 104.0, 92.0)
		Style.gradient_round_rect(self, Rect2(plot.position + Vector2(0.0, 5.0), plot.size), 16.0, Color(0.02, 0.02, 0.10, 0.25), Color(0.02, 0.02, 0.10, 0.18), 6)
		Style.gradient_round_rect(self, plot, 16.0, Color("#9b6c3e"), Color("#6f4a28"), 6)
		Style.outline_round_rect(self, plot, 16.0, outline, 4.0, 6)
		# Soft soil highlight.
		Style.fill_ellipse(self, c + Vector2(-12.0, -22.0), Vector2(34.0, 12.0), Color(1.0, 0.9, 0.7, 0.10))
		for fy in [-26.0, 0.0, 26.0]:
			draw_line(Vector2(c.x - 42.0, c.y + fy), Vector2(c.x + 42.0, c.y + fy), Color(0.22, 0.12, 0.05, 0.35), 4.0, true)
		var timer := int(plot_timers[i]) if i < plot_timers.size() else 0
		var ripe_art := Art.texture("wheat_ripe")
		var grow_art := Art.texture("wheat_grow")
		if ripe_art != null and timer <= 0:
			Art.draw_bottom_centered(self, ripe_art, Vector2(c.x, c.y + 46.0), 104.0)
			continue
		if grow_art != null and timer > 0:
			var grow_f := clampf(1.0 - float(timer) / float(maxi(1, wheat_regrow_ticks)), 0.25, 1.0)
			Art.draw_bottom_centered(self, grow_art, Vector2(c.x, c.y + 46.0), 92.0 * grow_f)
			continue
		if timer <= 0:
			# Ripe golden wheat stalks.
			for sx in [-36.0, -18.0, 0.0, 18.0, 36.0]:
				var base := Vector2(c.x + sx, c.y + 32.0)
				var lean := sin(float(i) * 1.7 + sx) * 5.0
				var top := Vector2(c.x + sx + lean, c.y - 26.0)
				draw_line(base + Vector2(0.0, 2.0), top, Style.OUTLINE_DEEP, 7.0, true)
				draw_line(base + Vector2(0.0, 2.0), top, Color("#c2952e"), 4.5, true)
				# Leaves.
				draw_line(base + Vector2(0.0, -14.0), base + Vector2(-11.0, -28.0), Color("#3f8f3c"), 5.0, true)
				draw_line(base + Vector2(0.0, -14.0), base + Vector2(-11.0, -28.0), Color("#86d160"), 3.0, true)
				# Grain head.
				var head := Rect2(top.x - 8.5, top.y - 18.0, 17.0, 33.0)
				Style.gradient_round_rect(self, head.grow(3.0), 10.0, outline, outline, 6)
				Style.gradient_round_rect(self, head, 10.0, Color("#ffe878"), Color("#e0a52a"), 6)
				draw_line(Vector2(top.x - 4.0, top.y - 12.0), Vector2(top.x - 4.0, top.y + 8.0), Color(1, 1, 1, 0.35), 2.5, true)
		else:
			# Growing green sprouts, scaling with regrow progress.
			var grow := clampf(1.0 - float(timer) / float(maxi(1, wheat_regrow_ticks)), 0.25, 1.0)
			for sx in [-32.0, -8.0, 16.0, 36.0]:
				var base := Vector2(c.x + sx, c.y + 20.0)
				var h := 30.0 * grow
				draw_line(base + Vector2(0.0, 2.0), base + Vector2(-6.0, -h), Style.OUTLINE_DEEP, 5.5, true)
				draw_line(base + Vector2(0.0, 2.0), base + Vector2(-6.0, -h), Color("#64b54d"), 3.5, true)
				draw_line(base + Vector2(0.0, 2.0), base + Vector2(6.0, -h), Color("#7fd064"), 3.5, true)
			for sx in [-20.0, 20.0]:
				draw_circle(Vector2(c.x + sx, c.y + 30.0), 4.5, Color("#c2952e"))


# --- market stall ----------------------------------------------------------

func _draw_stall() -> void:
	var cx := STALL_CENTER.x
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, Vector2(cx, 1380.0), Vector2(158.0, 24.0), Color(0.05, 0.20, 0.10, 0.30))
	var stall_art := Art.texture("stall")
	if stall_art != null:
		Art.draw_bottom_centered(self, stall_art, Vector2(cx, 1430.0), 292.0)
		if seller_hired:
			var seller_art := Art.texture("seller")
			if seller_art != null:
				Art.draw_bottom_centered(self, seller_art, Vector2(cx, 1338.0), 150.0)
			else:
				_draw_stall_vendor(cx)
		return
	for px in [cx - 120.0, cx + 106.0]:
		var post := Rect2(px, 1206.0, 15.0, 168.0)
		Style.gradient_round_rect(self, post.grow(3.0), 6.0, outline, outline, 4)
		Style.gradient_round_rect(self, post, 6.0, Color("#f7eedb"), Color("#c2af8d"), 4)
	# Back wall cloth shadow behind the vendor.
	Style.gradient_round_rect(self, Rect2(cx - 102.0, 1206.0, 204.0, 64.0), 8.0, Color(0.02, 0.02, 0.10, 0.38), Color(0.02, 0.02, 0.10, 0.22), 4)
	# Striped awning with scalloped hem.
	var awning := Rect2(cx - 136.0, 1136.0, 272.0, 76.0)
	var stripe := 272.0 / 6.0
	for i in 6:
		var col := Color("#ff5d6c") if i % 2 == 0 else Color("#fff6ea")
		var rect := Rect2(awning.position.x + float(i) * stripe, awning.position.y, stripe + 1.0, awning.size.y)
		Style.gradient_round_rect(self, rect, 8.0, col.lightened(0.12), col.darkened(0.10), 4)
	for i in 6:
		var col := Color("#ff5d6c") if i % 2 == 0 else Color("#fff6ea")
		var sxc := awning.position.x + float(i) * stripe + stripe * 0.5
		Style.fill_ellipse(self, Vector2(sxc, awning.position.y + awning.size.y), Vector2(stripe * 0.5, 17.0), outline)
		Style.fill_ellipse(self, Vector2(sxc, awning.position.y + awning.size.y - 2.0), Vector2(stripe * 0.44, 13.5), col)
	Style.gradient_round_rect(self, Rect2(awning.position.x + 16.0, awning.position.y + 6.0, awning.size.x - 32.0, 16.0), 8.0, Color(1, 1, 1, 0.30), Color(1, 1, 1, 0.02), 4)
	Style.outline_round_rect(self, awning, 12.0, outline, 5.0, 6)
	# Crates on the counter with eggs peeking out.
	for i in 2:
		var crx := cx - 86.0 + float(i) * 112.0
		var crate := Rect2(crx, 1238.0, 46.0, 36.0)
		# eggs
		for e in 3:
			var ec := Vector2(crx + 11.0 + float(e) * 12.0, 1240.0)
			draw_circle(ec, 8.0, outline)
			Style.gradient_circle(self, ec, 6.0, Color("#fffdf4"), Color("#e2d5ba"))
		Style.gradient_round_rect(self, crate.grow(3.0), 7.0, outline, outline, 4)
		Style.gradient_round_rect(self, crate, 7.0, Color("#e0b070"), Color("#a5713a"), 4)
		draw_line(Vector2(crate.position.x + 6.0, crate.position.y + 13.0), Vector2(crate.position.x + 40.0, crate.position.y + 13.0), Color(0.35, 0.20, 0.08, 0.55), 3.0, true)
	# Vendor behind the counter once the seller is hired.
	if seller_hired:
		_draw_stall_vendor(cx)
	# Counter drawn last so the vendor sits behind it.
	var counter := Rect2(cx - 128.0, 1272.0, 256.0, 86.0)
	Style.gradient_round_rect(self, Rect2(counter.position + Vector2(0.0, 8.0), counter.size), 14.0, Color(0.02, 0.02, 0.10, 0.30), Color(0.02, 0.02, 0.10, 0.2), 6)
	Style.gradient_round_rect(self, counter.grow(4.0), 14.0, outline, outline, 6)
	Style.gradient_round_rect(self, counter, 14.0, Color("#d99552"), Color("#8f5626"), 6)
	Style.gradient_round_rect(self, Rect2(cx - 120.0, 1278.0, 240.0, 20.0), 10.0, Color("#f0b474"), Color("#c9813f"), 4)
	Style.fill_ellipse(self, Vector2(cx - 54.0, 1288.0), Vector2(50.0, 5.0), Color(1, 1, 1, 0.30))
	for i in 4:
		var lx := cx - 84.0 + float(i) * 56.0
		draw_line(Vector2(lx, 1308.0), Vector2(lx, 1352.0), Color(0.25, 0.13, 0.05, 0.45), 4.0, true)


func _draw_stall_vendor(cx: float) -> void:
	var outline := Style.OUTLINE_DEEP
	var hc := Vector2(cx, 1251.0)
	Style.gradient_round_rect(self, Rect2(cx - 27.0, 1263.0, 54.0, 20.0), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, Rect2(cx - 23.0, 1265.0, 46.0, 18.0), 7.0, Color("#fff6ea"), Color("#d8c6a8"), 4)
	draw_circle(hc, 23.0, outline)
	Style.gradient_circle(self, hc, 19.0, Color("#ffe2c4"), Color("#f2bd91"))
	Style.fill_ellipse(self, hc + Vector2(0.0, -12.0), Vector2(19.0, 10.0), Color("#3b2a20"))
	draw_circle(hc + Vector2(-6.0, -1.0), 2.6, outline)
	draw_circle(hc + Vector2(6.0, -1.0), 2.6, outline)
	draw_arc(hc + Vector2(0.0, 4.0), 6.0, 0.25, PI - 0.25, 10, outline, 2.6, true)
	draw_circle(hc + Vector2(-13.0, 6.0), 2.6, Color(1.0, 0.45, 0.45, 0.35))
	draw_circle(hc + Vector2(13.0, 6.0), 2.6, Color(1.0, 0.45, 0.45, 0.35))


# --- purchase pads ---------------------------------------------------------

func _draw_pads() -> void:
	var pad_art := Art.texture("pad")
	for p in pads:
		var c: Vector2 = p["center"]
		var enabled := bool(p["affordable"])
		var half := PAD_SIZE * 0.5
		# Drop shadow on the ground.
		Style.gradient_round_rect(self, Rect2(c.x - half.x, c.y - half.y + 10.0, PAD_SIZE.x, PAD_SIZE.y), 18.0, Color(0.02, 0.02, 0.10, 0.38), Color(0.02, 0.02, 0.10, 0.24), 8)
		if enabled:
			Style.outline_round_rect(self, Rect2(c.x - half.x - 6.0, c.y - half.y - 6.0, PAD_SIZE.x + 12.0, PAD_SIZE.y + 12.0), 22.0, Color(0.45, 0.75, 1.0, 0.28), 6.0, 8)
		if pad_art != null:
			var mod := Color(1, 1, 1, 1) if enabled else Color(0.72, 0.78, 0.92, 1.0)
			Art.draw_centered(self, pad_art, c + Vector2(0.0, 4.0), 92.0, mod)
		else:
			# Slab thickness.
			Style.gradient_round_rect(self, Rect2(c.x - half.x, c.y - half.y + 9.0, PAD_SIZE.x, PAD_SIZE.y), 18.0, Color("#123f8b") if enabled else Color("#1b2f5c"), Color("#0b2757") if enabled else Color("#142347"), 8)
			var top := Color("#4fb3ff") if enabled else Color("#3a76c9")
			var bottom := Color("#1f74e8") if enabled else Color("#234f96")
			Style.gradient_round_rect(self, Rect2(c.x - half.x, c.y - half.y, PAD_SIZE.x, PAD_SIZE.y), 18.0, top, bottom, 8)
			Style.outline_round_rect(self, Rect2(c.x - half.x, c.y - half.y, PAD_SIZE.x, PAD_SIZE.y), 18.0, Style.OUTLINE_DEEP, 4.5, 8)
			var rim := Color("#c4e6ff") if enabled else Color("#8fb8ea")
			Style.outline_round_rect(self, Rect2(c.x - half.x + 5.0, c.y - half.y + 5.0, PAD_SIZE.x - 10.0, PAD_SIZE.y - 10.0), 14.0, rim, 2.5, 8)
			Style.gradient_round_rect(self, Rect2(c.x - half.x + 14.0, c.y - half.y + 7.0, PAD_SIZE.x - 28.0, 14.0), 7.0, Color(1, 1, 1, 0.30), Color(1, 1, 1, 0.02), 4)
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					var rv := c + Vector2(sx * (half.x - 13.0), sy * (half.y - 13.0))
					draw_circle(rv, 3.4, Style.OUTLINE_DEEP)
					draw_circle(rv, 2.4, Color("#d7ecff") if enabled else Color("#b9d4f2"))
		# Down arrow above the pad.
		var ac := Vector2(c.x, c.y - half.y - 22.0)
		var arrow := PackedVector2Array([
			ac + Vector2(-26.0, -20.0), ac + Vector2(26.0, -20.0), ac + Vector2(0.0, 6.0),
		])
		var arrow_out := PackedVector2Array()
		for pt in arrow:
			arrow_out.append(ac + Vector2(0.0, -9.0) + (pt - ac) * 1.18)
		draw_colored_polygon(arrow_out, Style.OUTLINE_DEEP)
		draw_colored_polygon(arrow, Color("#ffffff") if enabled else Color("#cfe0f7"))
		if enabled:
			Style.fill_ellipse(self, ac + Vector2(-8.0, -16.0), Vector2(8.0, 3.0), Color(1, 1, 1, 0.65))


# --- HUD stat pills --------------------------------------------------------

func _draw_stat_pills() -> void:
	for pill in [MONEY_PILL, FEED_PILL, COOP_PILL]:
		var rect: Rect2 = pill
		Style.glossy_pill(self, rect, rect.size.y * 0.5, Color("#2d376c"), Color("#1c234e"), Color("#6273b0"), 0.10)

	# Coin icon.
	var cc := Vector2(MONEY_PILL.position.x + 48.0, MONEY_PILL.position.y + 42.0)
	draw_circle(cc, 29.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, cc, 24.0, Color("#ffe27a"), Color("#e8a318"))
	draw_arc(cc, 15.0, 0.0, TAU, 24, Color("#b8780d"), 4.0, true)
	Style.fill_ellipse(self, cc + Vector2(-7.0, -8.0), Vector2(7.0, 5.0), Color(1, 1, 1, 0.6))

	# Feed bag icon.
	var fc := Vector2(FEED_PILL.position.x + 48.0, FEED_PILL.position.y + 42.0)
	var bag := Rect2(fc.x - 21.0, fc.y - 17.0, 42.0, 40.0)
	Style.gradient_round_rect(self, bag.grow(4.0), 10.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, bag, 10.0, Color("#e2b06a"), Color("#b47c3c"), 4)
	draw_colored_polygon(PackedVector2Array([
		Vector2(fc.x - 15.0, fc.y - 16.0), Vector2(fc.x - 8.0, fc.y - 27.0), Vector2(fc.x - 3.0, fc.y - 16.0),
	]), Style.OUTLINE_DEEP)
	draw_colored_polygon(PackedVector2Array([
		Vector2(fc.x + 15.0, fc.y - 16.0), Vector2(fc.x + 8.0, fc.y - 27.0), Vector2(fc.x + 3.0, fc.y - 16.0),
	]), Style.OUTLINE_DEEP)
	draw_line(Vector2(fc.x - 17.0, fc.y - 14.0), Vector2(fc.x + 17.0, fc.y - 14.0), Color("#8a5a26"), 5.0, true)
	for gp in [Vector2(-9.0, 2.0), Vector2(0.0, 6.0), Vector2(9.0, 2.0), Vector2(0.0, -4.0)]:
		draw_circle(fc + gp, 4.0, Color("#ffe9a8"))

	# Little coop icon.
	var bc := Vector2(COOP_PILL.position.x + 48.0, COOP_PILL.position.y + 44.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(bc.x - 26.0, bc.y - 4.0), Vector2(bc.x, bc.y - 28.0), Vector2(bc.x + 26.0, bc.y - 4.0),
	]), Style.OUTLINE_DEEP)
	draw_colored_polygon(PackedVector2Array([
		Vector2(bc.x - 20.0, bc.y - 5.0), Vector2(bc.x, bc.y - 22.0), Vector2(bc.x + 20.0, bc.y - 5.0),
	]), Color("#c2473c"))
	var bbody := Rect2(bc.x - 18.0, bc.y - 5.0, 36.0, 24.0)
	Style.gradient_round_rect(self, bbody.grow(3.5), 5.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, bbody, 5.0, Color("#e2564a"), Color("#b23a32"), 4)
	Style.gradient_round_rect(self, Rect2(bc.x - 6.0, bc.y + 3.0, 12.0, 16.0), 3.0, Color("#5c2413"), Color("#3d170b"), 4)
