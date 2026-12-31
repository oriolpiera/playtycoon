class_name PizzeriaWorldView
extends Node2D
## Painted pizzeria world for the movement prototype: 2.5D cartoon pass with
## shaded tiled floor, brick oven wall (grows with kitchen level), tomato
## garden with per-plot ripeness, prep table, pass boards, service counter,
## in-world purchase pads and HUD stat pills. Pure drawing + layout helpers.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/pizzeria/pizzeria_art.gd")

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

var kitchen_level := 0
var max_kitchen_levels := 0
var pass_count := 5
var plot_timers: Array = []
var tomato_regrow_ticks := 20
var sauce_shown := 0
var cashier_hired := false
var pads: Array = []
var _pads_sig := ""


func configure(p_kitchen_level: int, p_pass_count: int, p_plot_timers: Array, p_sauce: int, p_regrow_ticks: int, p_max_kitchen_levels: int = 0) -> void:
	kitchen_level = p_kitchen_level
	max_kitchen_levels = maxi(p_max_kitchen_levels, p_kitchen_level)
	pass_count = maxi(1, p_pass_count)
	plot_timers = p_plot_timers.duplicate()
	tomato_regrow_ticks = maxi(1, p_regrow_ticks)
	sauce_shown = p_sauce
	queue_redraw()


func set_plots(p_plot_timers: Array) -> void:
	plot_timers = p_plot_timers.duplicate()
	queue_redraw()


func set_sauce(p_sauce: int) -> void:
	if sauce_shown == p_sauce:
		return
	sauce_shown = p_sauce
	queue_redraw()


func set_kitchen(p_kitchen_level: int, p_pass_count: int, p_regrow_ticks: int, p_max_kitchen_levels: int = 0) -> void:
	kitchen_level = p_kitchen_level
	max_kitchen_levels = maxi(p_max_kitchen_levels, p_kitchen_level)
	pass_count = maxi(1, p_pass_count)
	tomato_regrow_ticks = maxi(1, p_regrow_ticks)
	queue_redraw()


## Number of unbuilt kitchen bays still shown as reserved expansion slots.
func reserved_kitchen_bay_count() -> int:
	return maxi(0, max_kitchen_levels - kitchen_level)


func set_cashier(value: bool) -> void:
	if cashier_hired == value:
		return
	cashier_hired = value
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


func oven_anchor(i: int, total: int) -> Vector2:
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


func _draw() -> void:
	_draw_playfield()
	_draw_decor()
	_draw_paths()
	_draw_oven_wall()
	_draw_prep_table()
	_draw_pass_boards()
	_draw_garden()
	_draw_counter()
	_draw_pads()


# --- ground ----------------------------------------------------------------

func _draw_playfield() -> void:
	# Overscan the tiled floor past the playfield so the camera can include the
	# pizzaiolo's full sprite near the edges without showing empty space.
	var rect := PLAY_RECT.grow(80.0)
	Style.gradient_round_rect(self, rect, 56.0, Color("#e9cda2"), Color("#c4955f"), 8)
	# Warm checker tiles continuing across the overscan.
	var inner := rect.grow(-16.0)
	var tile := 76.0
	var cols := int(ceil(inner.size.x / tile))
	var rows := int(ceil(inner.size.y / tile))
	for row in rows:
		for col in cols:
			if (row + col) % 2 == 0:
				continue
			var tx := inner.position.x + float(col) * tile
			var ty := inner.position.y + float(row) * tile
			var tw := minf(tile, inner.end.x - tx)
			var th := minf(tile, inner.end.y - ty)
			if tw <= 0.0 or th <= 0.0:
				continue
			draw_rect(Rect2(tx, ty, tw, th), Color(0.55, 0.30, 0.12, 0.10))
	# Soft warm light patches.
	Style.fill_ellipse(self, Vector2(280.0, 640.0), Vector2(240.0, 150.0), Color(1.0, 0.97, 0.72, 0.08), 36)
	Style.fill_ellipse(self, Vector2(800.0, 860.0), Vector2(220.0, 150.0), Color(1.0, 0.97, 0.72, 0.07), 36)
	Style.fill_ellipse(self, Vector2(320.0, 1300.0), Vector2(230.0, 160.0), Color(0.20, 0.10, 0.04, 0.09), 36)
	Style.fill_ellipse(self, Vector2(840.0, 1500.0), Vector2(190.0, 110.0), Color(0.20, 0.10, 0.04, 0.09), 36)
	# Subtle inset border framing the nominal playfield.
	Style.outline_round_rect(self, PLAY_RECT, 40.0, Color(0.30, 0.16, 0.06, 0.18), 4.0, 8)
	Style.outline_round_rect(self, PLAY_RECT.grow(-8.0), 33.0, Color(1, 1, 1, 0.14), 3.0, 8)
	# Basil tufts / herb accents (deterministic scatter, avoiding pads/field).
	var tufts := [
		Vector2(120.0, 620.0), Vector2(330.0, 720.0), Vector2(690.0, 640.0), Vector2(760.0, 760.0),
		Vector2(960.0, 820.0), Vector2(120.0, 900.0), Vector2(560.0, 1010.0), Vector2(720.0, 1030.0),
		Vector2(950.0, 1080.0), Vector2(600.0, 1180.0), Vector2(660.0, 1520.0), Vector2(900.0, 1540.0),
		Vector2(540.0, 1530.0), Vector2(590.0, 700.0), Vector2(840.0, 640.0), Vector2(360.0, 990.0),
	]
	for i in tufts.size():
		var p: Vector2 = tufts[i]
		var col := Color(0.16, 0.42, 0.20, 0.55) if i % 2 == 0 else Color(0.62, 0.84, 0.48, 0.45)
		draw_line(p, p + Vector2(-8.0, -13.0), col, 4.0, true)
		draw_line(p, p + Vector2(0.0, -17.0), col, 4.0, true)
		draw_line(p, p + Vector2(8.0, -13.0), col, 4.0, true)


func _draw_paths() -> void:
	# Runner mats connecting the stations: garden -> prep -> oven bay and pass -> counter.
	var paths := [
		[Vector2(294.0, 1010.0), Vector2(262.0, 944.0), Vector2(226.0, 800.0), Vector2(206.0, 676.0)],
		[Vector2(330.0, 676.0), Vector2(470.0, 646.0), Vector2(600.0, 598.0)],
		[Vector2(842.0, 1010.0), Vector2(842.0, 1126.0)],
	]
	for layer in 3:
		var w: float = [92.0, 74.0, 40.0][layer]
		var col: Color = [Color(0.28, 0.14, 0.06, 0.20), Color("#b9824f"), Color("#d5a471")][layer]
		for pts in paths:
			for i in pts.size() - 1:
				draw_line(pts[i], pts[i + 1], col, w, true)
	var pebbles := [Vector2(287.0, 990.0), Vector2(250.0, 906.0), Vector2(214.0, 730.0), Vector2(360.0, 668.0),
		Vector2(540.0, 620.0), Vector2(842.0, 1062.0), Vector2(830.0, 1110.0), Vector2(232.0, 760.0)]
	for pb in pebbles:
		Style.fill_ellipse(self, pb, Vector2(9.0, 5.5), Color(0.40, 0.26, 0.12, 0.40))
		Style.fill_ellipse(self, pb + Vector2(-2.0, -2.0), Vector2(6.0, 3.0), Color(1.0, 0.94, 0.78, 0.35))


func _draw_decor() -> void:
	# Herb planter boxes along the back edge.
	_draw_planter(Vector2(590.0, 430.0), 1.0)
	_draw_planter(Vector2(790.0, 430.0), 0.9)
	# Tomato crates and a stack of pizza boxes near the oven.
	_draw_crate(Vector2(590.0, 1190.0))
	_draw_pizza_boxes(Vector2(982.0, 1180.0))
	# Little basil pots.
	_draw_pot(Vector2(590.0, 1546.0), 0.9)
	_draw_pot(Vector2(982.0, 1046.0), 0.7)


func _draw_planter(center: Vector2, scale_f: float) -> void:
	var s := scale_f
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
	Style.fill_ellipse(self, center + Vector2(0.0, 26.0), Vector2(44.0, 12.0), Color(0.15, 0.08, 0.04, 0.30))
	var box := Rect2(center.x - 40.0, center.y - 18.0, 80.0, 42.0)
	Style.gradient_round_rect(self, box.grow(3.5), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, box, 8.0, Color("#d29a5c"), Color("#96622f"), 4)
	for i in 4:
		draw_line(Vector2(box.position.x + 6.0 + float(i) * 22.0, center.y - 14.0), Vector2(box.position.x + 6.0 + float(i) * 22.0, center.y + 20.0), Color(0.28, 0.16, 0.06, 0.35), 3.0, true)
	for i in 3:
		var tc := Vector2(center.x - 20.0 + float(i) * 20.0, center.y - 22.0)
		draw_circle(tc, 10.0, outline)
		Style.gradient_circle(self, tc, 7.5, Color("#ff6b6b"), Color("#c92f3d"))
		draw_circle(tc + Vector2(-2.0, -2.5), 2.2, Color(1, 1, 1, 0.55))


func _draw_pizza_boxes(center: Vector2) -> void:
	var outline := Style.OUTLINE_DEEP
	for i in 3:
		var box := Rect2(center.x - 34.0 + float(i) * 3.0, center.y - 10.0 - float(i) * 12.0, 68.0, 16.0)
		Style.gradient_round_rect(self, box.grow(2.8), 4.0, outline, outline, 4)
		Style.gradient_round_rect(self, box, 4.0, Color("#f6e3bc"), Color("#d3b37c"), 4)
		draw_circle(Vector2(center.x, center.y - 2.0 - float(i) * 12.0), 4.0, Color("#d9432e"))


func _draw_pot(center: Vector2, scale_f: float) -> void:
	var s := scale_f
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, center + Vector2(0.0, 24.0 * s), Vector2(26.0 * s, 8.0 * s), Color(0.15, 0.08, 0.04, 0.28))
	var pot := Rect2(center.x - 18.0 * s, center.y - 2.0 * s, 36.0 * s, 28.0 * s)
	Style.gradient_round_rect(self, pot, 8.0, Color("#c86a4a"), Color("#8e3f2a"), 4)
	for i in 3:
		var ang := -PI * 0.5 + (float(i) - 1.0) * 0.55
		var tip := center + Vector2(cos(ang), sin(ang) * 0.7 - 0.55) * 38.0 * s
		draw_line(center + Vector2(0.0, -2.0), tip, Color("#3f8f3c"), 7.0 * s, true)
		draw_line(center + Vector2(0.0, -2.0), tip, Color("#7fd064"), 4.5 * s, true)


# --- oven wall -------------------------------------------------------------

func _draw_oven_wall() -> void:
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, Vector2(214.0, 678.0), Vector2(186.0, 20.0), Color(0.02, 0.02, 0.10, 0.30))

	# Reserved kitchen bay footprints for unbuilt kitchen tiers.
	for k in range(kitchen_level + 1, max_kitchen_levels + 1):
		_draw_kitchen_bay_slot(k)

	# Kitchen bays added by each kitchen level (drawn first, attached to the right).
	for k in range(1, kitchen_level + 1):
		_draw_kitchen_bay(368.0 + float(k - 1) * 88.0, k)

	# Main kitchen block: front wall with depth extruded to the back-right.
	var boom := Vector2(38.0, -24.0)
	var side := PackedVector2Array([
		Vector2(330.0, 456.0), Vector2(330.0, 676.0), Vector2(368.0, 652.0), Vector2(368.0, 432.0),
	])
	Style.gradient_polygon(self, side, Color("#a5553a"), Color("#7a3826"))
	outline_polyline(side, outline, 5.0)
	var front := PackedVector2Array([
		Vector2(90.0, 676.0), Vector2(90.0, 456.0), Vector2(210.0, 396.0), Vector2(330.0, 456.0), Vector2(330.0, 676.0),
	])
	Style.gradient_polygon(self, front, Color("#d9875c"), Color("#a85636"))
	outline_polyline(front, outline, 5.0)
	# Brick courses on the front wall.
	for by in [480.0, 520.0, 560.0, 600.0, 640.0]:
		draw_line(Vector2(96.0, by), Vector2(324.0, by), Color(0.35, 0.14, 0.08, 0.28), 3.0, true)
	# Roof slabs.
	var eave_l := Vector2(78.0, 460.0)
	var eave_r := Vector2(342.0, 460.0)
	var apex := Vector2(210.0, 388.0)
	var ridge_back := apex + boom
	var roof_r := PackedVector2Array([apex, eave_r, eave_r + boom, ridge_back])
	var roof_l := PackedVector2Array([eave_l, apex, ridge_back, eave_l + boom])
	Style.gradient_polygon(self, roof_l, Color("#d17150"), Color("#9c4530"))
	outline_polyline(roof_l, outline, 5.0)
	Style.gradient_polygon(self, roof_r, Color("#b95a3f"), Color("#843524"))
	outline_polyline(roof_r, outline, 5.0)
	draw_line(apex + Vector2(0.0, 6.0), eave_l + Vector2(6.0, 4.0), Color(1, 1, 1, 0.20), 6.0, true)
	draw_line(apex, ridge_back, Color(1, 1, 1, 0.30), 5.0, true)
	# Cream gable trim.
	draw_polyline(PackedVector2Array([Vector2(96.0, 458.0), Vector2(210.0, 402.0), Vector2(324.0, 458.0)]), Color("#f6e3c2"), 10.0, true)
	draw_polyline(PackedVector2Array([Vector2(96.0, 458.0), Vector2(210.0, 402.0), Vector2(324.0, 458.0)]), outline, 2.5, true)

	# Chimney with smoke puffs.
	var chimney := Rect2(238.0, 360.0, 38.0, 66.0)
	Style.gradient_round_rect(self, chimney.grow(3.5), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, chimney, 8.0, Color("#c86a4a"), Color("#8e3f2a"), 4)
	for i in 3:
		var sp := Vector2(258.0 + float(i) * 12.0, 340.0 - float(i) * 20.0)
		Style.fill_ellipse(self, sp, Vector2(14.0 - float(i) * 2.0, 10.0 - float(i) * 1.5), Color(1, 1, 1, 0.30 - float(i) * 0.07))

	# Big arched oven mouth.
	var arch := Rect2(148.0, 548.0, 124.0, 118.0)
	Style.gradient_round_rect(self, arch.grow(8.0), 56.0, Color("#f6e3c2"), Color("#dcc49b"), 8)
	Style.outline_round_rect(self, arch.grow(8.0), 56.0, outline, 4.0, 8)
	Style.gradient_round_rect(self, arch, 52.0, Color("#3a1c12"), Color("#1d0c07"), 8)
	# Fire glow inside.
	Style.fill_ellipse(self, Vector2(210.0, 646.0), Vector2(46.0, 20.0), Color("#ff8a2e"))
	Style.fill_ellipse(self, Vector2(210.0, 648.0), Vector2(30.0, 13.0), Color("#ffd45e"))
	# Small signboard with a pizza slice glyph above the arch.
	var sign := Rect2(180.0, 476.0, 60.0, 40.0)
	Style.gradient_round_rect(self, sign.grow(3.5), 10.0, outline, outline, 4)
	Style.gradient_round_rect(self, sign, 10.0, Color("#fff6e2"), Color("#e7d3ae"), 4)
	draw_circle(Vector2(210.0, 496.0), 13.0, Color("#d9432e"))
	draw_circle(Vector2(210.0, 496.0), 9.5, Color("#ffe07a"))
	draw_circle(Vector2(206.0, 493.0), 2.5, Color("#d2372b"))
	draw_circle(Vector2(214.0, 498.0), 2.5, Color("#d2372b"))


## Reserved footprint for a kitchen bay that has not been built yet.
func _draw_kitchen_bay_slot(k: int) -> void:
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
	_text_centered("KITCHEN %d" % k, Vector2(cx, slot.position.y + slot.size.y - 10.0), 18, Color(0.90, 0.96, 1.0, 0.62))


func _text_centered(text: String, baseline_center: Vector2, font_size: int, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := Vector2(baseline_center.x - width * 0.5, baseline_center.y)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0.03, 0.05, 0.14, 0.75))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw_kitchen_bay(wx: float, k: int) -> void:
	var outline := Style.OUTLINE_DEEP
	var side := PackedVector2Array([
		Vector2(wx + 84.0, 532.0), Vector2(wx + 84.0, 676.0), Vector2(wx + 100.0, 666.0), Vector2(wx + 100.0, 522.0),
	])
	Style.gradient_polygon(self, side, Color("#99503a"), Color("#733523"))
	outline_polyline(side, outline, 4.5)
	var front := PackedVector2Array([
		Vector2(wx, 676.0), Vector2(wx, 532.0), Vector2(wx + 42.0, 492.0), Vector2(wx + 84.0, 532.0), Vector2(wx + 84.0, 676.0),
	])
	Style.gradient_polygon(self, front, Color("#e2936b") if k % 2 == 1 else Color("#d9875f"), Color("#a85636"))
	outline_polyline(front, outline, 4.5)
	draw_polyline(PackedVector2Array([Vector2(wx - 5.0, 534.0), Vector2(wx + 42.0, 491.0), Vector2(wx + 89.0, 534.0)]), outline, 21.0, true)
	draw_polyline(PackedVector2Array([Vector2(wx - 5.0, 534.0), Vector2(wx + 42.0, 491.0), Vector2(wx + 89.0, 534.0)]), Color("#c96a4a"), 14.0, true)
	draw_line(Vector2(wx - 3.0, 527.0), Vector2(wx + 40.0, 487.0), Color(1, 1, 1, 0.28), 4.0, true)
	# Small oven arch with glow.
	var bay_arch := Rect2(wx + 24.0, 584.0, 36.0, 48.0)
	Style.gradient_round_rect(self, bay_arch.grow(3.5), 18.0, outline, outline, 4)
	Style.gradient_round_rect(self, bay_arch, 18.0, Color("#4a2416"), Color("#1d0c07"), 4)
	Style.fill_ellipse(self, Vector2(wx + 42.0, 622.0), Vector2(12.0, 6.0), Color("#ffb04a"))
	# Tomato shelf.
	var shelf := Rect2(wx + 22.0, 550.0, 40.0, 12.0)
	Style.gradient_round_rect(self, shelf.grow(2.5), 4.0, outline, outline, 4)
	Style.gradient_round_rect(self, shelf, 4.0, Color("#d29a5c"), Color("#96622f"), 4)


func outline_polyline(pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2:
		return
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	draw_polyline(closed, color, width, true)


# --- prep table ------------------------------------------------------------

func _draw_prep_table() -> void:
	var c := PREP_CENTER
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, Vector2(c.x, c.y + 58.0), Vector2(112.0, 18.0), Color(0.02, 0.02, 0.10, 0.28))
	var prep_art := Art.texture("pizzeria_prep_table")
	if prep_art != null:
		Art.draw_bottom_centered(self, prep_art, Vector2(c.x, c.y + 58.0), 160.0)
		# The tabletop sprite is narrower than the vector table: keep the dynamic
		# sauce bowl smaller and on the empty right side of the cutting board.
		_draw_sauce_bowl(Vector2(c.x + 44.0, c.y - 30.0), outline, 0.56)
		return
	# Legs.
	for lx in [-76.0, 66.0]:
		var leg := Rect2(c.x + lx, c.y + 28.0, 16.0, 28.0)
		Style.gradient_round_rect(self, leg.grow(3.0), 6.0, outline, outline, 4)
		Style.gradient_round_rect(self, leg, 6.0, Color("#9a6a3a"), Color("#6b4522"), 4)
	# Table top.
	var top := Rect2(c.x - 104.0, c.y - 34.0, 208.0, 74.0)
	Style.gradient_round_rect(self, top.grow(4.5), 18.0, outline, outline, 8)
	Style.gradient_round_rect(self, top, 18.0, Color("#dca86a"), Color("#a06a34"), 8)
	for px in [-58.0, -18.0, 22.0, 62.0]:
		draw_line(Vector2(c.x + px, c.y - 26.0), Vector2(c.x + px, c.y + 32.0), Color(0.28, 0.16, 0.06, 0.24), 3.0, true)
	# Cutting board.
	var board := Rect2(c.x - 88.0, c.y - 28.0, 74.0, 54.0)
	Style.gradient_round_rect(self, board.grow(2.5), 10.0, outline, outline, 4)
	Style.gradient_round_rect(self, board, 10.0, Color("#f0c98a"), Color("#cf9f58"), 4)
	# Sauce bowl (red level grows with stock, visual cap 20).
	_draw_sauce_bowl(Vector2(c.x + 44.0, c.y - 2.0), outline)
	# Rim highlight.
	draw_line(Vector2(c.x - 88.0, c.y - 30.0), Vector2(c.x + 82.0, c.y - 30.0), Color(1, 1, 1, 0.28), 4.0, true)


func _draw_sauce_bowl(bowl_c: Vector2, outline: Color, scale_f: float = 1.0) -> void:
	draw_circle(bowl_c, 40.0 * scale_f, outline)
	Style.gradient_circle(self, bowl_c, 35.0 * scale_f, Color("#fff0d8"), Color("#d9b98a"))
	if sauce_shown > 0:
		var frac := clampf(float(sauce_shown) / 20.0, 0.0, 1.0)
		var rx := (14.0 + 16.0 * frac) * scale_f
		var ry := (8.0 + 9.0 * frac) * scale_f
		Style.fill_ellipse(self, bowl_c + Vector2(0.0, 2.0 * scale_f), Vector2(rx + 3.0 * scale_f, ry + 3.0 * scale_f), outline)
		Style.fill_ellipse(self, bowl_c + Vector2(0.0, 2.0 * scale_f), Vector2(rx, ry), Color("#d9432e"))
		Style.fill_ellipse(self, bowl_c + Vector2(-4.0, 0.0) * scale_f, Vector2(rx * 0.55, ry * 0.45), Color("#ff7a5c"))
		draw_circle(bowl_c + Vector2(4.0, -1.0) * scale_f, 3.5 * scale_f, Color("#4fae4f"))
	else:
		Style.fill_ellipse(self, bowl_c + Vector2(0.0, 2.0 * scale_f), Vector2(16.0, 10.0) * scale_f, Color("#a88660"))


# --- pass boards -----------------------------------------------------------

func _draw_pass_boards() -> void:
	for slot in pass_count:
		var c := pass_center(slot)
		Style.fill_ellipse(self, c + Vector2(0.0, 16.0), Vector2(58.0, 16.0), Color(0.20, 0.10, 0.04, 0.26))
		# Wooden serving board.
		_outlined_ellipse(c, Vector2(52.0, 28.0), Color("#b9853c"), 4.0)
		Style.fill_ellipse(self, c + Vector2(0.0, -2.0), Vector2(47.0, 23.0), Color("#dcae63"))
		# Pale plate inset.
		Style.fill_ellipse(self, c + Vector2(0.0, -3.0), Vector2(38.0, 17.0), Color("#f6ecd6"))
		Style.fill_ellipse(self, c + Vector2(0.0, -2.0), Vector2(33.0, 14.0), Color("#e6d3ad"))
		# Board rim highlight.
		draw_arc(c, 38.0, PI * 1.08, PI * 1.72, 14, Color(1, 1, 1, 0.35), 3.5, true)


# --- tomato garden ---------------------------------------------------------

func _draw_garden() -> void:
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
		Style.fill_ellipse(self, c + Vector2(-12.0, -22.0), Vector2(34.0, 12.0), Color(1.0, 0.9, 0.7, 0.10))
		for fy in [-26.0, 0.0, 26.0]:
			draw_line(Vector2(c.x - 42.0, c.y + fy), Vector2(c.x + 42.0, c.y + fy), Color(0.22, 0.12, 0.05, 0.35), 4.0, true)
		var timer := int(plot_timers[i]) if i < plot_timers.size() else 0
		var ripe_art := Art.texture("pizzeria_tomato_ripe")
		var grow_art := Art.texture("pizzeria_tomato_grow")
		if ripe_art != null and timer <= 0:
			Art.draw_centered(self, ripe_art, c, 78.0)
			continue
		if grow_art != null and timer > 0:
			var grow_f := clampf(1.0 - float(timer) / float(maxi(1, tomato_regrow_ticks)), 0.25, 1.0)
			Art.draw_centered(self, grow_art, c, 74.0 * grow_f)
			continue
		if timer <= 0:
			# Ripe tomato plants: leafy bushes with red tomatoes.
			for sx in [-30.0, 0.0, 30.0]:
				var base := Vector2(c.x + sx, c.y + 30.0)
				draw_line(base, base + Vector2(0.0, -44.0), Style.OUTLINE_DEEP, 6.0, true)
				draw_line(base, base + Vector2(0.0, -44.0), Color("#3f8f3c"), 3.5, true)
				for ly in [-14.0, -30.0]:
					draw_line(base + Vector2(0.0, ly), base + Vector2(-12.0, ly - 10.0), Color("#4fae4f"), 5.0, true)
					draw_line(base + Vector2(0.0, ly), base + Vector2(12.0, ly - 10.0), Color("#7fd064"), 5.0, true)
				for t in 2:
					var tc := base + Vector2(-8.0 + float(t) * 16.0, -18.0 - float(t) * 12.0)
					draw_circle(tc, 8.5, outline)
					Style.gradient_circle(self, tc, 6.5, Color("#ff6b6b"), Color("#c92f3d"))
					draw_circle(tc + Vector2(-2.0, -2.0), 2.0, Color(1, 1, 1, 0.55))
		else:
			# Growing sprouts, scaling with regrow progress.
			var grow := clampf(1.0 - float(timer) / float(maxi(1, tomato_regrow_ticks)), 0.25, 1.0)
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
	var counter_art := Art.texture("pizzeria_counter")
	if counter_art != null:
		Art.draw_bottom_centered(self, counter_art, Vector2(cx, 1430.0), 292.0)
		if cashier_hired:
			var cashier_art := Art.texture("pizzeria_cashier")
			if cashier_art != null:
				Art.draw_bottom_centered(self, cashier_art, Vector2(cx, 1338.0), 150.0)
			else:
				_draw_counter_cashier(cx, outline)
		return
	for px in [cx - 120.0, cx + 106.0]:
		var post := Rect2(px, 1206.0, 15.0, 168.0)
		Style.gradient_round_rect(self, post.grow(3.0), 6.0, outline, outline, 4)
		Style.gradient_round_rect(self, post, 6.0, Color("#f7eedb"), Color("#c2af8d"), 4)
	# Back wall shadow behind the cashier.
	Style.gradient_round_rect(self, Rect2(cx - 102.0, 1206.0, 204.0, 64.0), 8.0, Color(0.02, 0.02, 0.10, 0.38), Color(0.02, 0.02, 0.10, 0.22), 4)
	# Tricolore striped awning with scalloped hem.
	var awning := Rect2(cx - 136.0, 1136.0, 272.0, 76.0)
	var stripe := 272.0 / 6.0
	var stripe_cols := [Color("#3f9c56"), Color("#fff6ea"), Color("#ff5d6c"), Color("#fff6ea"), Color("#3f9c56"), Color("#fff6ea")]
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
	# Glass display case with pizzas inside.
	var case_rect := Rect2(cx - 98.0, 1228.0, 196.0, 48.0)
	Style.gradient_round_rect(self, case_rect.grow(3.5), 10.0, outline, outline, 6)
	Style.gradient_round_rect(self, case_rect, 10.0, Color(0.85, 0.94, 1.0, 0.55), Color(0.55, 0.74, 0.88, 0.45), 6)
	for i in 3:
		var pc := Vector2(cx - 58.0 + float(i) * 58.0, 1252.0)
		draw_circle(pc, 17.0, outline)
		Style.gradient_circle(self, pc, 14.0, Color("#f2c26d"), Color("#c88a3a"))
		draw_circle(pc, 10.5, Color("#d9432e"))
		draw_circle(pc, 8.0, Color("#ffe07a"))
		draw_circle(pc + Vector2(-3.5, -3.0), 2.2, Color("#d2372b"))
		draw_circle(pc + Vector2(3.5, 3.0), 2.2, Color("#d2372b"))
	# Cashier behind the counter once hired.
	if cashier_hired:
		_draw_counter_cashier(cx, outline)
	# Counter drawn last so the cashier sits behind it.
	var counter := Rect2(cx - 128.0, 1272.0, 256.0, 86.0)
	Style.gradient_round_rect(self, Rect2(counter.position + Vector2(0.0, 8.0), counter.size), 14.0, Color(0.02, 0.02, 0.10, 0.30), Color(0.02, 0.02, 0.10, 0.2), 6)
	Style.gradient_round_rect(self, counter.grow(4.0), 14.0, outline, outline, 6)
	Style.gradient_round_rect(self, counter, 14.0, Color("#f1e3c8"), Color("#c9955c"), 6)
	Style.gradient_round_rect(self, Rect2(cx - 120.0, 1278.0, 240.0, 20.0), 10.0, Color("#f8ecd2"), Color("#d9b37e"), 4)
	Style.fill_ellipse(self, Vector2(cx - 54.0, 1288.0), Vector2(50.0, 5.0), Color(1, 1, 1, 0.30))
	for i in 4:
		var lx := cx - 84.0 + float(i) * 56.0
		draw_line(Vector2(lx, 1308.0), Vector2(lx, 1352.0), Color(0.40, 0.20, 0.08, 0.45), 4.0, true)


func _draw_counter_cashier(cx: float, outline: Color) -> void:
	var hc := Vector2(cx, 1266.0)
	Style.gradient_round_rect(self, Rect2(cx - 27.0, 1278.0, 54.0, 18.0), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, Rect2(cx - 23.0, 1280.0, 46.0, 16.0), 7.0, Color("#fffdf6"), Color("#e3d6bd"), 4)
	draw_circle(hc, 22.0, outline)
	Style.gradient_circle(self, hc, 18.0, Color("#ffe2c4"), Color("#f2bd91"))
	# Chef toque.
	var band := Rect2(hc.x - 15.0, hc.y - 30.0, 30.0, 10.0)
	Style.gradient_round_rect(self, band.grow(2.5), 4.0, outline, outline, 4)
	Style.gradient_round_rect(self, band, 4.0, Color("#ffffff"), Color("#dfe4ee"), 4)
	for p in [Vector2(-10.0, -36.0), Vector2(0.0, -39.0), Vector2(10.0, -36.0)]:
		draw_circle(hc + p, 11.0, outline)
	for p in [Vector2(-10.0, -36.0), Vector2(0.0, -39.0), Vector2(10.0, -36.0)]:
		Style.gradient_circle(self, hc + p, 8.0, Color("#ffffff"), Color("#e3e8f2"))
	draw_circle(hc + Vector2(-6.0, -1.0), 2.5, outline)
	draw_circle(hc + Vector2(6.0, -1.0), 2.5, outline)
	draw_arc(hc + Vector2(0.0, 4.0), 5.5, 0.25, PI - 0.25, 10, outline, 2.4, true)


# --- purchase pads ---------------------------------------------------------

func _draw_pads() -> void:
	var pad_art := Art.texture("pizzeria_pad")
	for p in pads:
		var c: Vector2 = p["center"]
		var enabled := bool(p["affordable"])
		var half := PAD_SIZE * 0.5
		Style.gradient_round_rect(self, Rect2(c.x - half.x, c.y - half.y + 10.0, PAD_SIZE.x, PAD_SIZE.y), 18.0, Color(0.02, 0.02, 0.10, 0.38), Color(0.02, 0.02, 0.10, 0.24), 8)
		if enabled:
			Style.outline_round_rect(self, Rect2(c.x - half.x - 6.0, c.y - half.y - 6.0, PAD_SIZE.x + 12.0, PAD_SIZE.y + 12.0), 22.0, Color(0.45, 0.75, 1.0, 0.28), 6.0, 8)
		if pad_art != null:
			var mod := Color(1, 1, 1, 1) if enabled else Color(0.72, 0.78, 0.92, 1.0)
			Art.draw_centered(self, pad_art, c + Vector2(0.0, 4.0), 92.0, mod)
		else:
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
