class_name CafeteriaWorldView
extends Node2D
## Painted cafe world for the movement prototype: 2.5D cartoon pass with tiled
## floor, storefront wall (grows with cafe level), coffee planter beds with
## per-plot ripeness, grinder table, pickup boards, service counter, cafe tables
## with clean/dirty states and in-world purchase pads. HUD stat pills live in
## cafeteria_hud_view.gd on the fixed UI layer.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/cafeteria/cafeteria_art.gd")

# Playfield bounds and station positions (root coordinates, 1080x1920).
const PLAY_RECT := Rect2(64.0, 388.0, 952.0, 1180.0)
const PREP_CENTER := Vector2(640.0, 540.0)
const COUNTER_CENTER := Vector2(840.0, 1395.0)
const FIELD_RECT := Rect2(74.0, 1002.0, 440.0, 520.0)
const PLOT_COUNT := 9
const PLOT_COLS := 3
const PLOT_ORIGIN := Vector2(154.0, 1080.0)
const PLOT_STEP := Vector2(140.0, 134.0)
const PAD_SIZE := Vector2(140.0, 74.0)
const TABLE_POSITIONS := [
	Vector2(600.0, 1012.0), Vector2(770.0, 1012.0), Vector2(940.0, 1012.0),
	Vector2(685.0, 1095.0), Vector2(855.0, 1095.0),
]

var cafe_level := 0
var max_cafe_levels := 0
var pass_count := 5
var plot_timers: Array = []
var bean_regrow_ticks := 20
var grounds_shown := 0
var cashier_hired := false
var pads: Array = []
var _pads_sig := ""
var tables: Array = []
var _tables_sig := ""


func configure(p_cafe_level: int, p_pass_count: int, p_plot_timers: Array, p_grounds: int, p_regrow_ticks: int, p_max_cafe_levels: int = 0) -> void:
	cafe_level = p_cafe_level
	max_cafe_levels = maxi(p_max_cafe_levels, p_cafe_level)
	pass_count = maxi(1, p_pass_count)
	plot_timers = p_plot_timers.duplicate()
	bean_regrow_ticks = maxi(1, p_regrow_ticks)
	grounds_shown = p_grounds
	queue_redraw()


func set_plots(p_plot_timers: Array) -> void:
	plot_timers = p_plot_timers.duplicate()
	queue_redraw()


func set_grounds(p_grounds: int) -> void:
	if grounds_shown == p_grounds:
		return
	grounds_shown = p_grounds
	queue_redraw()


func set_cafe(p_cafe_level: int, p_pass_count: int, p_regrow_ticks: int, p_max_cafe_levels: int = 0) -> void:
	cafe_level = p_cafe_level
	max_cafe_levels = maxi(p_max_cafe_levels, p_cafe_level)
	pass_count = maxi(1, p_pass_count)
	bean_regrow_ticks = maxi(1, p_regrow_ticks)
	queue_redraw()


func set_cashier(value: bool) -> void:
	if cashier_hired == value:
		return
	cashier_hired = value
	queue_redraw()


## Table states: `[{"state": "free"|"waiting"|"eating"|"dirty", "progress": 0..1}]`.
func set_tables(info: Array) -> void:
	var sig := ""
	for t in info:
		sig += "%s:%.2f;" % [str(t["state"]), float(t.get("progress", 0.0))]
	if sig == _tables_sig:
		return
	_tables_sig = sig
	tables = info.duplicate(true)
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


func pass_center(slot: int) -> Vector2:
	var per_row := 5
	var row := slot / per_row
	var col := slot % per_row
	var in_row := mini(per_row, maxi(1, pass_count - row * per_row))
	var x := 506.0 + (float(col) - float(in_row - 1) * 0.5) * 136.0
	var y := 836.0 + float(row) * 112.0
	return Vector2(x, y)


func machine_anchor(i: int, total: int) -> Vector2:
	var row0 := mini(7, total)
	var row := 0 if i < row0 else 1
	var cols := row0 if row == 0 else maxi(1, total - row0)
	var col := i if row == 0 else i - row0
	var x := 506.0 + (float(col) - float(cols - 1) * 0.5) * 122.0
	var y := 676.0 if row == 0 else 746.0
	return Vector2(x, y)


func table_center(i: int) -> Vector2:
	if i >= 0 and i < TABLE_POSITIONS.size():
		return TABLE_POSITIONS[i]
	return TABLE_POSITIONS[TABLE_POSITIONS.size() - 1]


## Number of unbuilt cafe side bays still drawn as reserved footprints.
func reserved_bay_count() -> int:
	return maxi(0, max_cafe_levels - cafe_level)


## Number of table positions not yet unlocked by the cafe level.
func reserved_table_count() -> int:
	return maxi(0, TABLE_POSITIONS.size() - tables.size())


func _outlined_ellipse(center: Vector2, radii: Vector2, fill: Color, line: float) -> void:
	Style.fill_ellipse(self, center, radii + Vector2(line, line), Style.OUTLINE_DEEP)
	Style.fill_ellipse(self, center, radii, fill)


func _draw() -> void:
	_draw_playfield()
	_draw_decor()
	_draw_paths()
	_draw_cafe_wall()
	_draw_grinder_table()
	_draw_pass_boards()
	_draw_coffee_garden()
	_draw_counter()
	_draw_tables()
	_draw_pads()


# --- ground ----------------------------------------------------------------

func _draw_playfield() -> void:
	# Overscan the floor past the playfield so the camera can include the
	# barista's full sprite near the edges without showing empty space.
	var lawn := PLAY_RECT.grow(80.0)
	Style.gradient_round_rect(self, lawn, 56.0, Color("#f0ddbc"), Color("#cfa878"), 8)
	# Warm checker tiles across the floor.
	var tile := 76.0
	var cols := int(ceil(lawn.size.x / tile))
	var rows := int(ceil(lawn.size.y / tile))
	for row in rows:
		for col in cols:
			if (row + col) % 2 == 0:
				continue
			var tx := lawn.position.x + float(col) * tile
			var ty := lawn.position.y + float(row) * tile
			draw_rect(Rect2(tx, ty, tile, tile), Color(0.32, 0.42, 0.28, 0.10))
	Style.fill_ellipse(self, Vector2(280.0, 640.0), Vector2(240.0, 150.0), Color(1.0, 0.97, 0.72, 0.08), 36)
	Style.fill_ellipse(self, Vector2(800.0, 860.0), Vector2(220.0, 150.0), Color(1.0, 0.97, 0.72, 0.07), 36)
	Style.fill_ellipse(self, Vector2(320.0, 1300.0), Vector2(230.0, 160.0), Color(0.20, 0.10, 0.04, 0.09), 36)
	Style.fill_ellipse(self, Vector2(840.0, 1500.0), Vector2(190.0, 110.0), Color(0.20, 0.10, 0.04, 0.09), 36)
	# Little plant tufts along the edges.
	var tufts := [
		Vector2(120.0, 620.0), Vector2(330.0, 720.0), Vector2(690.0, 640.0), Vector2(760.0, 760.0),
		Vector2(960.0, 820.0), Vector2(120.0, 900.0), Vector2(560.0, 1010.0), Vector2(520.0, 1530.0),
		Vector2(660.0, 1540.0), Vector2(940.0, 1540.0), Vector2(590.0, 700.0), Vector2(900.0, 640.0),
	]
	for i in tufts.size():
		var p: Vector2 = tufts[i]
		var col := Color(0.16, 0.42, 0.20, 0.50) if i % 2 == 0 else Color(0.62, 0.84, 0.48, 0.45)
		draw_line(p, p + Vector2(-8.0, -13.0), col, 4.0, true)
		draw_line(p, p + Vector2(0.0, -17.0), col, 4.0, true)
		draw_line(p, p + Vector2(8.0, -13.0), col, 4.0, true)


func _draw_paths() -> void:
	var paths := [
		[Vector2(294.0, 1010.0), Vector2(262.0, 944.0), Vector2(226.0, 800.0), Vector2(206.0, 676.0)],
		[Vector2(330.0, 676.0), Vector2(470.0, 646.0), Vector2(600.0, 598.0)],
		[Vector2(842.0, 1010.0), Vector2(842.0, 1126.0)],
	]
	for layer in 3:
		var w: float = [92.0, 74.0, 40.0][layer]
		var col: Color = [Color(0.28, 0.14, 0.06, 0.20), Color("#bd8b5c"), Color("#d8ab7e")][layer]
		for pts in paths:
			for i in pts.size() - 1:
				draw_line(pts[i], pts[i + 1], col, w, true)
	var pebbles := [Vector2(287.0, 990.0), Vector2(250.0, 906.0), Vector2(214.0, 730.0), Vector2(360.0, 668.0),
		Vector2(540.0, 620.0), Vector2(842.0, 1062.0), Vector2(830.0, 1110.0), Vector2(232.0, 760.0)]
	for pb in pebbles:
		Style.fill_ellipse(self, pb, Vector2(9.0, 5.5), Color(0.40, 0.26, 0.12, 0.40))
		Style.fill_ellipse(self, pb + Vector2(-2.0, -2.0), Vector2(6.0, 3.0), Color(1.0, 0.94, 0.78, 0.35))


func _draw_decor() -> void:
	# Chalkboard menu and planters along the back edge.
	_draw_chalkboard(Vector2(690.0, 430.0))
	_draw_planter(Vector2(880.0, 430.0), 0.9)
	# Coffee sacks and crates near the grinder.
	_draw_crate(Vector2(590.0, 1190.0))
	_draw_sack(Vector2(982.0, 1180.0))
	_draw_pot(Vector2(590.0, 1546.0), 0.9)
	_draw_pot(Vector2(982.0, 1046.0), 0.7)


func _draw_chalkboard(center: Vector2) -> void:
	var outline := Style.OUTLINE_DEEP
	var board := Rect2(center.x - 50.0, center.y - 36.0, 100.0, 72.0)
	Style.gradient_round_rect(self, board.grow(4.0), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, board, 8.0, Color("#4c5c50"), Color("#2f3c34"), 4)
	draw_line(Vector2(center.x - 32.0, center.y - 16.0), Vector2(center.x + 30.0, center.y - 16.0), Color("#fff6e0"), 3.5, true)
	draw_line(Vector2(center.x - 32.0, center.y + 2.0), Vector2(center.x + 18.0, center.y + 2.0), Color("#ffe6a8"), 3.0, true)
	draw_line(Vector2(center.x - 32.0, center.y + 20.0), Vector2(center.x + 24.0, center.y + 20.0), Color("#fff6e0"), 3.0, true)


func _draw_planter(center: Vector2, scale_f: float) -> void:
	var s := scale_f
	var planter_art := Art.texture("planter")
	if planter_art != null:
		Art.draw_centered(self, planter_art, center + Vector2(0.0, -14.0 * s), 96.0 * s)
		return
	var outline := Style.OUTLINE_DEEP
	var box := Rect2(center.x - 64.0 * s, center.y - 14.0 * s, 128.0 * s, 40.0 * s)
	Style.gradient_round_rect(self, box.grow(3.5), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, box, 8.0, Color("#a56a3a"), Color("#6d4120"), 4)
	for i in 4:
		var bx := center.x - 42.0 * s + float(i) * 28.0 * s
		draw_circle(Vector2(bx, center.y - 26.0 * s), 14.0 * s, outline)
		Style.gradient_circle(self, Vector2(bx, center.y - 26.0 * s), 11.0 * s, Color("#84da5e"), Color("#3d9548"))
		draw_circle(Vector2(bx + 5.0 * s, center.y - 22.0 * s), 4.0 * s, Color("#ff5d5d"))


func _draw_crate(center: Vector2) -> void:
	var outline := Style.OUTLINE_DEEP
	var box := Rect2(center.x - 40.0, center.y - 18.0, 80.0, 42.0)
	Style.gradient_round_rect(self, box.grow(3.5), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, box, 8.0, Color("#d29a5c"), Color("#96622f"), 4)
	for i in 4:
		draw_line(Vector2(box.position.x + 6.0 + float(i) * 22.0, center.y - 14.0), Vector2(box.position.x + 6.0 + float(i) * 22.0, center.y + 20.0), Color(0.28, 0.16, 0.06, 0.35), 3.0, true)
	for i in 3:
		var tc := Vector2(center.x - 20.0 + float(i) * 20.0, center.y - 22.0)
		draw_circle(tc, 10.0, outline)
		Style.gradient_circle(self, tc, 7.5, Color("#8a4b26"), Color("#5f3016"))
		draw_line(tc + Vector2(-3.0, -1.0), tc + Vector2(3.0, -1.0), Color("#c47a45"), 2.0, true)


func _draw_sack(center: Vector2) -> void:
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, center + Vector2(0.0, 22.0), Vector2(36.0, 10.0), Color(0.15, 0.08, 0.04, 0.30))
	var sack := Rect2(center.x - 30.0, center.y - 22.0, 60.0, 50.0)
	Style.gradient_round_rect(self, sack.grow(3.5), 14.0, outline, outline, 6)
	Style.gradient_round_rect(self, sack, 14.0, Color("#d9c19a"), Color("#a98a5f"), 6)
	draw_colored_polygon(PackedVector2Array([
		Vector2(center.x - 18.0, center.y - 18.0), Vector2(center.x - 10.0, center.y - 32.0),
		Vector2(center.x - 2.0, center.y - 18.0),
	]), outline)
	draw_colored_polygon(PackedVector2Array([
		Vector2(center.x + 18.0, center.y - 18.0), Vector2(center.x + 10.0, center.y - 32.0),
		Vector2(center.x + 2.0, center.y - 18.0),
	]), outline)
	draw_line(Vector2(center.x - 18.0, center.y - 16.0), Vector2(center.x + 18.0, center.y - 16.0), Color("#8a5a26"), 5.0, true)
	for gp in [Vector2(-10.0, 6.0), Vector2(0.0, 10.0), Vector2(10.0, 6.0)]:
		draw_circle(center + gp, 4.5, Color("#6b4226"))


func _draw_pot(center: Vector2, scale_f: float) -> void:
	var s := scale_f
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, center + Vector2(0.0, 24.0 * s), Vector2(26.0 * s, 8.0 * s), Color(0.15, 0.08, 0.04, 0.28))
	var pot := Rect2(center.x - 18.0 * s, center.y - 2.0 * s, 36.0 * s, 28.0 * s)
	Style.gradient_round_rect(self, pot, 8.0, Color("#d0714c"), Color("#96452c"), 4)
	for i in 3:
		var ang := -PI * 0.5 + (float(i) - 1.0) * 0.55
		var tip := center + Vector2(cos(ang), sin(ang) * 0.7 - 0.55) * 38.0 * s
		draw_line(center + Vector2(0.0, -2.0), tip, Color("#3f8f3c"), 7.0 * s, true)
		draw_line(center + Vector2(0.0, -2.0), tip, Color("#7fd064"), 4.5 * s, true)


# --- cafe wall -------------------------------------------------------------

func _draw_cafe_wall() -> void:
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, Vector2(214.0, 678.0), Vector2(186.0, 20.0), Color(0.02, 0.02, 0.10, 0.30))
	# Reserved footprints for cafe tiers that have not been built yet.
	for k in range(cafe_level + 1, max_cafe_levels + 1):
		_draw_cafe_bay_slot(k)

	var facade_art := Art.texture("cafe_facade")
	if facade_art != null:
		var bay_art := Art.texture("cafe_bay")
		for k in range(1, cafe_level + 1):
			var wx := 368.0 + float(k - 1) * 88.0
			if bay_art != null:
				# Generated bays are nearly square (gable front), unlike the tall
				# vector annexe, so fit them to the 100 px bay footprint width.
				var bay_h := 100.0 * float(bay_art.get_height()) / float(bay_art.get_width())
				Art.draw_bottom_centered(self, bay_art, Vector2(wx + 24.0, 677.0), bay_h)
			else:
				_draw_cafe_bay(wx, k)
		Art.draw_bottom_centered(self, facade_art, Vector2(224.0, 678.0), 302.0)
		return

	# Side bays added by each cafe level (drawn first, attached to the right).
	for k in range(1, cafe_level + 1):
		_draw_cafe_bay(368.0 + float(k - 1) * 88.0, k)

	# Main cafe facade: front wall with depth extruded to the back-right.
	var boom := Vector2(38.0, -24.0)
	var side := PackedVector2Array([
		Vector2(330.0, 456.0), Vector2(330.0, 676.0), Vector2(368.0, 652.0), Vector2(368.0, 432.0),
	])
	Style.gradient_polygon(self, side, Color("#3f7f72"), Color("#2b5d55"))
	outline_polyline(side, outline, 5.0)
	var front := PackedVector2Array([
		Vector2(90.0, 676.0), Vector2(90.0, 456.0), Vector2(210.0, 396.0), Vector2(330.0, 456.0), Vector2(330.0, 676.0),
	])
	Style.gradient_polygon(self, front, Color("#63b6a6"), Color("#3f8a7d"))
	outline_polyline(front, outline, 5.0)
	# Cream corner trims.
	for tx in [90.0, 318.0]:
		var trim := Rect2(tx, 456.0, 12.0, 220.0)
		Style.gradient_round_rect(self, trim, 4.0, Color("#fbf3e2"), Color("#d9cbb0"), 4)
		Style.outline_round_rect(self, trim, 4.0, outline, 3.0, 4)
	# Roof slabs.
	var eave_l := Vector2(78.0, 460.0)
	var eave_r := Vector2(342.0, 460.0)
	var apex := Vector2(210.0, 388.0)
	var ridge_back := apex + boom
	var roof_r := PackedVector2Array([apex, eave_r, eave_r + boom, ridge_back])
	var roof_l := PackedVector2Array([eave_l, apex, ridge_back, eave_l + boom])
	Style.gradient_polygon(self, roof_l, Color("#d98a4d"), Color("#b1632e"))
	outline_polyline(roof_l, outline, 5.0)
	Style.gradient_polygon(self, roof_r, Color("#bd7138"), Color("#8e4a24"))
	outline_polyline(roof_r, outline, 5.0)
	draw_line(apex + Vector2(0.0, 6.0), eave_l + Vector2(6.0, 4.0), Color(1, 1, 1, 0.20), 6.0, true)
	draw_line(apex, ridge_back, Color(1, 1, 1, 0.30), 5.0, true)
	draw_polyline(PackedVector2Array([Vector2(96.0, 458.0), Vector2(210.0, 402.0), Vector2(324.0, 458.0)]), Color("#fbf3e2"), 10.0, true)
	draw_polyline(PackedVector2Array([Vector2(96.0, 458.0), Vector2(210.0, 402.0), Vector2(324.0, 458.0)]), outline, 2.5, true)

	# Signboard with a coffee cup glyph on the gable.
	var sign := Rect2(172.0, 474.0, 76.0, 46.0)
	Style.gradient_round_rect(self, sign.grow(3.5), 10.0, outline, outline, 4)
	Style.gradient_round_rect(self, sign, 10.0, Color("#fff6e0"), Color("#e7d3ae"), 4)
	var sc := Vector2(210.0, 500.0)
	var cup := Rect2(sc.x - 15.0, sc.y - 8.0, 28.0, 20.0)
	Style.gradient_round_rect(self, cup.grow(2.0), 5.0, Color("#2b5d55"), Color("#2b5d55"), 4)
	Style.gradient_round_rect(self, cup, 5.0, Color("#fffdf6"), Color("#e0d5c0"), 4)
	draw_arc(Vector2(sc.x + 15.0, sc.y + 2.0), 6.0, -PI * 0.5, PI * 0.5, 8, Color("#2b5d55"), 3.4, true)
	Style.fill_ellipse(self, Vector2(sc.x - 1.0, sc.y - 8.0), Vector2(11.0, 4.0), Color("#8a4b26"))
	draw_line(Vector2(sc.x - 4.0, sc.y - 16.0), Vector2(sc.x - 6.0, sc.y - 22.0), Color("#2b5d55"), 2.4, true)
	draw_line(Vector2(sc.x + 4.0, sc.y - 16.0), Vector2(sc.x + 2.0, sc.y - 22.0), Color("#2b5d55"), 2.4, true)

	# Striped awning over the entrance.
	var awning := Rect2(128.0, 536.0, 164.0, 34.0)
	var stripe := 164.0 / 6.0
	for i in 6:
		var col := Color("#f29b52") if i % 2 == 0 else Color("#fff6ea")
		var rect := Rect2(awning.position.x + float(i) * stripe, awning.position.y, stripe + 1.0, awning.size.y)
		Style.gradient_round_rect(self, rect, 6.0, col.lightened(0.10), col.darkened(0.10), 4)
	Style.outline_round_rect(self, awning, 8.0, outline, 4.0, 6)

	# Door and window under the awning.
	var door := Rect2(146.0, 576.0, 78.0, 100.0)
	Style.gradient_round_rect(self, door.grow(6.0), 26.0, Color("#fbf3e2"), Color("#d9cbb0"), 8)
	Style.outline_round_rect(self, door.grow(6.0), 26.0, outline, 4.0, 8)
	Style.gradient_round_rect(self, door, 22.0, Color("#6b3418"), Color("#2b140a"), 8)
	# Warm cafe glow inside the doorway.
	Style.fill_ellipse(self, Vector2(185.0, 650.0), Vector2(28.0, 12.0), Color("#ffd45e"))
	draw_circle(Vector2(212.0, 628.0), 4.0, Color("#ffd45e"))
	var win := Rect2(238.0, 588.0, 62.0, 56.0)
	Style.gradient_round_rect(self, win.grow(5.0), 12.0, Color("#fbf3e2"), Color("#d9cbb0"), 6)
	Style.outline_round_rect(self, win.grow(5.0), 12.0, outline, 4.0, 6)
	Style.gradient_round_rect(self, win, 10.0, Color("#ffe9a8"), Color("#d89a3c"), 6)
	draw_line(Vector2(269.0, 592.0), Vector2(269.0, 640.0), outline, 3.0, true)
	draw_line(Vector2(242.0, 616.0), Vector2(296.0, 616.0), outline, 3.0, true)


## Reserved footprint for a cafe side bay that has not been built yet.
func _draw_cafe_bay_slot(k: int) -> void:
	var wx := 368.0 + float(k - 1) * 88.0
	var slot := Rect2(wx + 2.0, 496.0, 96.0, 180.0)
	Style.gradient_round_rect(self, slot, 18.0, Color(0.85, 0.90, 0.95, 0.08), Color(0.65, 0.72, 0.82, 0.06), 6)
	Style.outline_round_rect(self, slot, 18.0, Color(0.85, 0.92, 1.0, 0.42), 3.5, 8)
	var cx := slot.position.x + slot.size.x * 0.5
	var plus_c := Vector2(cx, slot.position.y + 26.0)
	draw_circle(plus_c, 19.0, Color(0.10, 0.16, 0.22, 0.26))
	draw_circle(plus_c, 16.0, Color(0.85, 0.92, 1.0, 0.20))
	draw_line(plus_c + Vector2(-8.0, 0.0), plus_c + Vector2(8.0, 0.0), Color(1, 1, 1, 0.55), 3.5, true)
	draw_line(plus_c + Vector2(0.0, -8.0), plus_c + Vector2(0.0, 8.0), Color(1, 1, 1, 0.55), 3.5, true)
	_text_centered("CAFE %d" % k, Vector2(cx, slot.position.y + slot.size.y - 10.0), 18, Color(0.90, 0.96, 1.0, 0.62))


func _text_centered(text: String, baseline_center: Vector2, font_size: int, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := Vector2(baseline_center.x - width * 0.5, baseline_center.y)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0.03, 0.05, 0.14, 0.75))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw_cafe_bay(wx: float, k: int) -> void:
	var outline := Style.OUTLINE_DEEP
	var side := PackedVector2Array([
		Vector2(wx + 84.0, 532.0), Vector2(wx + 84.0, 676.0), Vector2(wx + 100.0, 666.0), Vector2(wx + 100.0, 522.0),
	])
	Style.gradient_polygon(self, side, Color("#367066"), Color("#28554d"))
	outline_polyline(side, outline, 4.5)
	var front := PackedVector2Array([
		Vector2(wx, 676.0), Vector2(wx, 532.0), Vector2(wx + 42.0, 492.0), Vector2(wx + 84.0, 532.0), Vector2(wx + 84.0, 676.0),
	])
	Style.gradient_polygon(self, front, Color("#74c4b3") if k % 2 == 1 else Color("#67b8a8"), Color("#3f8a7d"))
	outline_polyline(front, outline, 4.5)
	draw_polyline(PackedVector2Array([Vector2(wx - 5.0, 534.0), Vector2(wx + 42.0, 491.0), Vector2(wx + 89.0, 534.0)]), outline, 21.0, true)
	draw_polyline(PackedVector2Array([Vector2(wx - 5.0, 534.0), Vector2(wx + 42.0, 491.0), Vector2(wx + 89.0, 534.0)]), Color("#d98a4d"), 14.0, true)
	draw_line(Vector2(wx - 3.0, 527.0), Vector2(wx + 40.0, 487.0), Color(1, 1, 1, 0.28), 4.0, true)
	# Lit window.
	var win := Rect2(wx + 20.0, 574.0, 44.0, 38.0)
	Style.gradient_round_rect(self, win.grow(4.5), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, win, 8.0, Color("#fff0bc"), Color("#e0aa4a"), 4)
	draw_line(Vector2(wx + 42.0, 574.0), Vector2(wx + 42.0, 612.0), outline, 3.0, true)
	draw_line(Vector2(wx + 20.0, 593.0), Vector2(wx + 64.0, 593.0), outline, 3.0, true)
	# Trims.
	for tx in [wx, wx + 74.0]:
		var trim := Rect2(tx, 532.0, 10.0, 144.0)
		Style.gradient_round_rect(self, trim, 4.0, Color("#fbf3e2"), Color("#d9cbb0"), 4)
		Style.outline_round_rect(self, trim, 4.0, outline, 3.0, 4)
	# Side awning band.
	draw_polyline(PackedVector2Array([Vector2(wx - 2.0, 540.0), Vector2(wx + 42.0, 498.0), Vector2(wx + 86.0, 540.0)]), Color("#f29b52"), 8.0, true)


func outline_polyline(pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2:
		return
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	draw_polyline(closed, color, width, true)


# --- grinder table ---------------------------------------------------------

func _draw_grinder_table() -> void:
	var c := PREP_CENTER
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, Vector2(c.x, c.y + 58.0), Vector2(112.0, 18.0), Color(0.02, 0.02, 0.10, 0.28))
	var grinder_art := Art.texture("grinder_table")
	if grinder_art != null:
		Art.draw_bottom_centered(self, grinder_art, Vector2(c.x, c.y + 58.0), 180.0)
		_draw_grounds_heap(Vector2(c.x + 44.0, c.y - 2.0))
		return
	for lx in [-76.0, 66.0]:
		var leg := Rect2(c.x + lx, c.y + 28.0, 16.0, 28.0)
		Style.gradient_round_rect(self, leg.grow(3.0), 6.0, outline, outline, 4)
		Style.gradient_round_rect(self, leg, 6.0, Color("#9a6a3a"), Color("#6b4522"), 4)
	# Table top.
	var top := Rect2(c.x - 104.0, c.y - 34.0, 208.0, 74.0)
	Style.gradient_round_rect(self, top.grow(4.5), 18.0, outline, outline, 8)
	Style.gradient_round_rect(self, top, 18.0, Color("#d9a86c"), Color("#9d6b38"), 8)
	for px in [-58.0, -18.0, 22.0, 62.0]:
		draw_line(Vector2(c.x + px, c.y - 26.0), Vector2(c.x + px, c.y + 32.0), Color(0.28, 0.16, 0.06, 0.24), 3.0, true)
	# Grinder silhouette on the left.
	var gx := c.x - 52.0
	var base := Rect2(gx - 26.0, c.y - 28.0, 52.0, 44.0)
	Style.gradient_round_rect(self, base.grow(3.0), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, base, 8.0, Color("#d7dfe8"), Color("#8f9cab"), 4)
	var hopper := Rect2(gx - 18.0, c.y - 44.0, 36.0, 20.0)
	Style.gradient_round_rect(self, hopper.grow(2.5), 6.0, outline, outline, 4)
	Style.gradient_round_rect(self, hopper, 6.0, Color("#8a4b26"), Color("#5f3016"), 4)
	draw_circle(Vector2(gx, c.y - 6.0), 9.0, Color("#3f4a5c"))
	draw_line(Vector2(gx, c.y - 6.0), Vector2(gx + 12.0, c.y - 14.0), Color("#f6ecd6"), 3.5, true)
	# Bowl of grounds (brown heap grows with stock, visual cap 20).
	var bowl_c := Vector2(c.x + 44.0, c.y - 2.0)
	draw_circle(bowl_c, 40.0, outline)
	Style.gradient_circle(self, bowl_c, 35.0, Color("#fff0d8"), Color("#d9b98a"))
	_draw_grounds_heap(bowl_c)
	draw_line(Vector2(c.x - 88.0, c.y - 30.0), Vector2(c.x + 82.0, c.y - 30.0), Color(1, 1, 1, 0.28), 4.0, true)


func _draw_grounds_heap(bowl_c: Vector2) -> void:
	if grounds_shown > 0:
		var frac := clampf(float(grounds_shown) / 20.0, 0.0, 1.0)
		var rx := 14.0 + 16.0 * frac
		var ry := 8.0 + 9.0 * frac
		Style.fill_ellipse(self, bowl_c + Vector2(0.0, 2.0), Vector2(rx + 3.0, ry + 3.0), Style.OUTLINE_DEEP)
		Style.fill_ellipse(self, bowl_c + Vector2(0.0, 2.0), Vector2(rx, ry), Color("#8a4b26"))
		Style.fill_ellipse(self, bowl_c + Vector2(-4.0, 0.0), Vector2(rx * 0.55, ry * 0.45), Color("#b97645"))
		for g in 3:
			draw_circle(bowl_c + Vector2(-6.0 + float(g) * 6.0, -1.0), 2.2, Color("#5f3016"))
	elif Art.texture("grinder_table") == null:
		Style.fill_ellipse(self, bowl_c + Vector2(0.0, 2.0), Vector2(16.0, 10.0), Color("#a88660"))


# --- pickup boards ---------------------------------------------------------

func _draw_pass_boards() -> void:
	var pass_art := Art.texture("pass_board")
	for slot in pass_count:
		var c := pass_center(slot)
		Style.fill_ellipse(self, c + Vector2(0.0, 16.0), Vector2(58.0, 16.0), Color(0.20, 0.10, 0.04, 0.26))
		if pass_art != null:
			Art.draw_centered(self, pass_art, c + Vector2(0.0, 4.0), 72.0)
			continue
		_outlined_ellipse(c, Vector2(52.0, 28.0), Color("#b9853c"), 4.0)
		Style.fill_ellipse(self, c + Vector2(0.0, -2.0), Vector2(47.0, 23.0), Color("#dcae63"))
		Style.fill_ellipse(self, c + Vector2(0.0, -3.0), Vector2(38.0, 17.0), Color("#f6ecd6"))
		Style.fill_ellipse(self, c + Vector2(0.0, -2.0), Vector2(33.0, 14.0), Color("#e6d3ad"))
		draw_arc(c, 38.0, PI * 1.08, PI * 1.72, 14, Color(1, 1, 1, 0.35), 3.5, true)


# --- coffee garden ---------------------------------------------------------

func _draw_coffee_garden() -> void:
	var rect := FIELD_RECT
	var outline := Style.OUTLINE_DEEP
	Style.gradient_round_rect(self, Rect2(rect.position + Vector2(0.0, 6.0), rect.size), 26.0, Color(0.02, 0.02, 0.10, 0.28), Color(0.02, 0.02, 0.10, 0.18), 8)
	Style.gradient_round_rect(self, rect, 26.0, Color("#8a5d35"), Color("#5f3d21"), 8)
	Style.outline_round_rect(self, rect, 26.0, outline, 5.0, 8)
	Style.outline_round_rect(self, rect.grow(-7.0), 20.0, Color(1, 1, 1, 0.10), 3.0, 8)
	# Wooden edge planks.
	for ey in [rect.position.y + 12.0, rect.end.y - 12.0]:
		draw_line(Vector2(rect.position.x + 18.0, ey), Vector2(rect.end.x - 18.0, ey), Color(0.25, 0.14, 0.06, 0.28), 4.0, true)
	for i in PLOT_COUNT:
		var c := plot_center(i)
		var plot := Rect2(c.x - 52.0, c.y - 46.0, 104.0, 92.0)
		Style.gradient_round_rect(self, Rect2(plot.position + Vector2(0.0, 5.0), plot.size), 16.0, Color(0.02, 0.02, 0.10, 0.25), Color(0.02, 0.02, 0.10, 0.18), 6)
		Style.gradient_round_rect(self, plot, 16.0, Color("#9b6c3e"), Color("#6f4a28"), 6)
		Style.outline_round_rect(self, plot, 16.0, outline, 4.0, 6)
		Style.fill_ellipse(self, c + Vector2(-12.0, -22.0), Vector2(34.0, 12.0), Color(1.0, 0.9, 0.7, 0.10))
		for fy in [-26.0, 0.0, 26.0]:
			draw_line(Vector2(c.x - 42.0, c.y + fy), Vector2(c.x + 42.0, c.y + fy), Color(0.22, 0.12, 0.05, 0.35), 4.0, true)
		var timer := int(plot_timers[i]) if i < plot_timers.size() else 0
		var ripe_art := Art.texture("coffee_ripe")
		var grow_art := Art.texture("coffee_grow")
		if ripe_art != null and timer <= 0:
			Art.draw_bottom_centered(self, ripe_art, Vector2(c.x, c.y + 46.0), 104.0)
			continue
		if grow_art != null and timer > 0:
			var grow_f := clampf(1.0 - float(timer) / float(maxi(1, bean_regrow_ticks)), 0.25, 1.0)
			Art.draw_bottom_centered(self, grow_art, Vector2(c.x, c.y + 46.0), 92.0 * grow_f)
			continue
		if timer <= 0:
			# Ripe coffee bushes: glossy leaves and red coffee cherries.
			for sx in [-30.0, 0.0, 30.0]:
				var base := Vector2(c.x + sx, c.y + 30.0)
				draw_line(base, base + Vector2(0.0, -38.0), Style.OUTLINE_DEEP, 6.0, true)
				draw_line(base, base + Vector2(0.0, -38.0), Color("#4a5f2f"), 3.5, true)
				var bc := base + Vector2(0.0, -34.0)
				draw_circle(bc, 20.0, outline)
				Style.gradient_circle(self, bc, 17.0, Color("#6fb85a"), Color("#2f7a45"))
				for ch in [Vector2(-9.0, 3.0), Vector2(8.0, -4.0), Vector2(1.0, 9.0), Vector2(-2.0, -8.0)]:
					draw_circle(bc + ch, 5.2, outline)
					Style.gradient_circle(self, bc + ch, 4.0, Color("#ff6b6b"), Color("#c92f3d"))
		else:
			# Growing sprouts, scaling with regrow progress.
			var grow := clampf(1.0 - float(timer) / float(maxi(1, bean_regrow_ticks)), 0.25, 1.0)
			for sx in [-32.0, -8.0, 16.0, 36.0]:
				var base := Vector2(c.x + sx, c.y + 22.0)
				var h := 28.0 * grow
				draw_line(base, base + Vector2(-5.0, -h), Style.OUTLINE_DEEP, 5.0, true)
				draw_line(base, base + Vector2(-5.0, -h), Color("#64b54d"), 3.0, true)
				draw_line(base, base + Vector2(6.0, -h), Color("#7fd064"), 3.0, true)
			for sx in [-20.0, 20.0]:
				draw_circle(Vector2(c.x + sx, c.y + 30.0), 4.5, Color("#c2952e"))


# --- service counter -------------------------------------------------------

func _draw_counter() -> void:
	var cx := COUNTER_CENTER.x
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, Vector2(cx, 1380.0), Vector2(158.0, 24.0), Color(0.05, 0.15, 0.08, 0.30))
	var counter_art := Art.texture("counter")
	if counter_art != null:
		Art.draw_bottom_centered(self, counter_art, Vector2(cx, 1430.0), 292.0)
		if cashier_hired:
			_draw_counter_cashier(cx)
		return
	for px in [cx - 120.0, cx + 106.0]:
		var post := Rect2(px, 1206.0, 15.0, 168.0)
		Style.gradient_round_rect(self, post.grow(3.0), 6.0, outline, outline, 4)
		Style.gradient_round_rect(self, post, 6.0, Color("#f7eedb"), Color("#c2af8d"), 4)
	Style.gradient_round_rect(self, Rect2(cx - 102.0, 1206.0, 204.0, 64.0), 8.0, Color(0.02, 0.02, 0.10, 0.38), Color(0.02, 0.02, 0.10, 0.22), 4)
	# Orange/cream striped awning with scalloped hem.
	var awning := Rect2(cx - 136.0, 1136.0, 272.0, 76.0)
	var stripe := 272.0 / 6.0
	var stripe_cols := [Color("#ef9350"), Color("#fff6ea"), Color("#ef9350"), Color("#fff6ea"), Color("#ef9350"), Color("#fff6ea")]
	for i in 6:
		var col: Color = stripe_cols[i]
		var rect := Rect2(awning.position.x + float(i) * stripe, awning.position.y, stripe + 1.0, awning.size.y)
		Style.gradient_round_rect(self, rect, 8.0, col.lightened(0.12), col.darkened(0.10), 4)
	for i in 6:
		var col: Color = stripe_cols[i]
		var sxc := awning.position.x + float(i) * stripe + stripe * 0.5
		Style.fill_ellipse(self, Vector2(sxc, awning.position.y + awning.size.y), Vector2(stripe * 0.5, 17.0), outline)
		Style.fill_ellipse(self, Vector2(sxc, awning.position.y + awning.size.y - 2.0), Vector2(stripe * 0.44, 13.5), col)
	Style.gradient_round_rect(self, Rect2(awning.position.x + 16.0, awning.position.y + 6.0, awning.size.x - 32.0, 16.0), 8.0, Color(1, 1, 1, 0.30), Color(1, 1, 1, 0.02), 4)
	Style.outline_round_rect(self, awning, 12.0, outline, 5.0, 6)
	# Glass display case with cups and pastries inside.
	var case_rect := Rect2(cx - 98.0, 1228.0, 196.0, 48.0)
	Style.gradient_round_rect(self, case_rect.grow(3.5), 10.0, outline, outline, 6)
	Style.gradient_round_rect(self, case_rect, 10.0, Color(0.85, 0.94, 1.0, 0.55), Color(0.55, 0.74, 0.88, 0.45), 6)
	for i in 3:
		var pc := Vector2(cx - 58.0 + float(i) * 58.0, 1252.0)
		# Cup and croissant pair.
		draw_circle(pc + Vector2(-8.0, 2.0), 11.0, outline)
		Style.gradient_circle(self, pc + Vector2(-8.0, 2.0), 8.5, Color("#fffdf6"), Color("#e0d5c0"))
		Style.fill_ellipse(self, pc + Vector2(-8.0, 0.0), Vector2(6.0, 3.0), Color("#8a4b26"))
		Style.fill_ellipse(self, pc + Vector2(11.0, 6.0), Vector2(14.0, 7.0), outline)
		Style.gradient_circle(self, pc + Vector2(11.0, 6.0), 10.0, Color("#f2c26d"), Color("#c88a3a"))
	# Cashier behind the counter once hired.
	if cashier_hired:
		_draw_counter_cashier(cx)
	# Counter drawn last so the cashier sits behind it.
	var counter := Rect2(cx - 128.0, 1272.0, 256.0, 86.0)
	Style.gradient_round_rect(self, Rect2(counter.position + Vector2(0.0, 8.0), counter.size), 14.0, Color(0.02, 0.02, 0.10, 0.30), Color(0.02, 0.02, 0.10, 0.2), 6)
	Style.gradient_round_rect(self, counter.grow(4.0), 14.0, outline, outline, 6)
	Style.gradient_round_rect(self, counter, 14.0, Color("#e3c9a1"), Color("#a97846"), 6)
	Style.gradient_round_rect(self, Rect2(cx - 120.0, 1278.0, 240.0, 20.0), 10.0, Color("#f5e6cc"), Color("#cc9f6a"), 4)
	Style.fill_ellipse(self, Vector2(cx - 54.0, 1288.0), Vector2(50.0, 5.0), Color(1, 1, 1, 0.30))
	for i in 4:
		var lx := cx - 84.0 + float(i) * 56.0
		draw_line(Vector2(lx, 1308.0), Vector2(lx, 1352.0), Color(0.40, 0.20, 0.08, 0.45), 4.0, true)


func _draw_counter_cashier(cx: float) -> void:
	var cashier_art := Art.texture("cashier")
	if cashier_art != null:
		Art.draw_bottom_centered(self, cashier_art, Vector2(cx, 1372.0), 150.0)
		return
	var outline := Style.OUTLINE_DEEP
	var hc := Vector2(cx, 1266.0)
	Style.gradient_round_rect(self, Rect2(cx - 27.0, 1278.0, 54.0, 18.0), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, Rect2(cx - 23.0, 1280.0, 46.0, 16.0), 7.0, Color("#fffdf6"), Color("#e3d6bd"), 4)
	draw_circle(hc, 22.0, outline)
	Style.gradient_circle(self, hc, 18.0, Color("#ffe2c4"), Color("#f2bd91"))
	# Cafe cap.
	var cap := Rect2(hc.x - 17.0, hc.y - 26.0, 34.0, 13.0)
	Style.gradient_round_rect(self, cap.grow(2.5), 5.0, outline, outline, 4)
	Style.gradient_round_rect(self, cap, 5.0, Color("#f29b52"), Color("#c2672c"), 4)
	draw_circle(hc + Vector2(-6.0, -1.0), 2.5, outline)
	draw_circle(hc + Vector2(6.0, -1.0), 2.5, outline)
	draw_arc(hc + Vector2(0.0, 4.0), 5.5, 0.25, PI - 0.25, 10, outline, 2.4, true)


# --- cafe tables -----------------------------------------------------------

func _draw_tables() -> void:
	for i in tables.size():
		var info: Dictionary = tables[i]
		var c := table_center(i)
		var state := str(info.get("state", "free"))
		var progress := float(info.get("progress", 0.0))
		var outline := Style.OUTLINE_DEEP
		# Shadow.
		Style.fill_ellipse(self, c + Vector2(0.0, 24.0), Vector2(52.0, 14.0), Color(0.15, 0.08, 0.04, 0.26))
		# Chairs peeking on both sides.
		for side in [-1.0, 1.0]:
			var chair := Rect2(c.x + side * 52.0 - 10.0, c.y - 14.0, 20.0, 34.0)
			Style.gradient_round_rect(self, chair.grow(3.0), 7.0, outline, outline, 4)
			Style.gradient_round_rect(self, chair, 7.0, Color("#b9853c"), Color("#7a5227"), 4)
		# Table leg.
		var leg := Rect2(c.x - 8.0, c.y + 2.0, 16.0, 26.0)
		Style.gradient_round_rect(self, leg.grow(2.5), 5.0, outline, outline, 4)
		Style.gradient_round_rect(self, leg, 5.0, Color("#8f6740"), Color("#5f4326"), 4)
		# Table top.
		_outlined_ellipse(c, Vector2(46.0, 24.0), Color("#d9a86c") if state != "dirty" else Color("#b2855c"), 4.0)
		Style.fill_ellipse(self, c + Vector2(0.0, -2.0), Vector2(41.0, 19.0), Color("#f1cd95") if state != "dirty" else Color("#c9a67c"))
		Style.fill_ellipse(self, c + Vector2(-10.0, -8.0), Vector2(18.0, 6.0), Color(1, 1, 1, 0.28))
		if state == "eating":
			# Coffee cup on the table.
			var cp := c + Vector2(0.0, -8.0)
			draw_circle(cp, 11.0, outline)
			Style.gradient_circle(self, cp, 8.5, Color("#fffdf6"), Color("#e0d5c0"))
			Style.fill_ellipse(self, cp + Vector2(0.0, -2.0), Vector2(6.0, 3.0), Color("#8a4b26"))
			draw_line(cp + Vector2(-3.0, -11.0), cp + Vector2(-4.0, -16.0), Color(1, 1, 1, 0.55), 2.2, true)
		elif state == "dirty":
			# Crumbs, a dirty cup and napkin on the table.
			for cr in [Vector2(-22.0, -4.0), Vector2(14.0, 2.0), Vector2(24.0, -8.0), Vector2(-8.0, 4.0)]:
				draw_circle(c + cr, 3.2, Color("#6b4a2a"))
			var dc := c + Vector2(6.0, -8.0)
			draw_circle(dc, 11.0, outline)
			Style.gradient_circle(self, dc, 8.5, Color("#b7a98f"), Color("#8b7d66"))
			Style.fill_ellipse(self, dc + Vector2(0.0, -2.0), Vector2(6.0, 3.0), Color("#4a2a14"))
			var napkin := PackedVector2Array([
				c + Vector2(-28.0, 6.0), c + Vector2(-14.0, 2.0), c + Vector2(-12.0, 10.0), c + Vector2(-26.0, 13.0),
			])
			draw_colored_polygon(napkin, Color("#f4eee0"))
		if progress > 0.0 and state == "dirty":
			# Cleaning progress bar under the table.
			var bar := Rect2(c.x - 38.0, c.y + 34.0, 76.0, 10.0)
			Style.gradient_round_rect(self, bar.grow(2.5), 5.0, outline, outline, 4)
			Style.gradient_round_rect(self, bar, 5.0, Color("#3b4468"), Color("#232a4b"), 4)
			var fill := Rect2(bar.position.x + 2.0, bar.position.y + 2.0, (bar.size.x - 4.0) * clampf(progress, 0.0, 1.0), bar.size.y - 4.0)
			if fill.size.x > 1.0:
				Style.gradient_round_rect(self, fill, 3.0, Color("#8fe08f"), Color("#3fae5a"), 4)
	# Reserved footprints for table positions unlocked by later cafe upgrades.
	for i in range(tables.size(), TABLE_POSITIONS.size()):
		_draw_table_slot(i)


## Reserved footprint for a dining table that has not been unlocked yet.
func _draw_table_slot(i: int) -> void:
	var c := table_center(i)
	var slot := Rect2(c.x - 58.0, c.y - 46.0, 116.0, 82.0)
	Style.gradient_round_rect(self, slot, 18.0, Color(0.85, 0.90, 0.95, 0.08), Color(0.65, 0.72, 0.82, 0.06), 6)
	Style.outline_round_rect(self, slot, 18.0, Color(0.85, 0.92, 1.0, 0.42), 3.5, 8)
	var plus_c := Vector2(c.x, slot.position.y + 26.0)
	draw_circle(plus_c, 17.0, Color(0.10, 0.16, 0.22, 0.26))
	draw_circle(plus_c, 14.0, Color(0.85, 0.92, 1.0, 0.20))
	draw_line(plus_c + Vector2(-7.0, 0.0), plus_c + Vector2(7.0, 0.0), Color(1, 1, 1, 0.55), 3.0, true)
	draw_line(plus_c + Vector2(0.0, -7.0), plus_c + Vector2(0.0, 7.0), Color(1, 1, 1, 0.55), 3.0, true)
	_text_centered("TABLE %d" % (i + 1), Vector2(c.x, slot.position.y + slot.size.y - 8.0), 15, Color(0.90, 0.96, 1.0, 0.62))


# --- purchase pads ---------------------------------------------------------

func _draw_pads() -> void:
	for p in pads:
		var c: Vector2 = p["center"]
		var enabled := bool(p["affordable"])
		var half := PAD_SIZE * 0.5
		Style.gradient_round_rect(self, Rect2(c.x - half.x, c.y - half.y + 10.0, PAD_SIZE.x, PAD_SIZE.y), 18.0, Color(0.02, 0.02, 0.10, 0.38), Color(0.02, 0.02, 0.10, 0.24), 8)
		if enabled:
			Style.outline_round_rect(self, Rect2(c.x - half.x - 6.0, c.y - half.y - 6.0, PAD_SIZE.x + 12.0, PAD_SIZE.y + 12.0), 22.0, Color(0.45, 0.75, 1.0, 0.28), 6.0, 8)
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
