class_name BakeryWorldView
extends Node2D
## Painted bakery world for the movement prototype: 2.5D cartoon pass with a
## warm tiled floor, cream-and-rose storefront that gains side bays with the
## bakery level, flour sacks, prep/mixing table, proofing rack, oven anchors,
## glass display counter with baskets and purchase pads.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/bakery/bakery_art.gd")

const PLAY_RECT := Rect2(64.0, 388.0, 952.0, 1180.0)
const PREP_CENTER := Vector2(210.0, 770.0)
const DOUGH_STOCK_POINT := Vector2(590.0, 482.0)
const COUNTER_CENTER := Vector2(840.0, 1395.0)
const PROOF_ORIGIN := Vector2(398.0, 770.0)
const PROOF_STEP := Vector2(86.0, 90.0)
const PROOF_COLS := 4
const OVEN_ORIGIN := Vector2(842.0, 545.0)
const OVEN_STEP := Vector2(108.0, 80.0)
const OVEN_COLS := 2
const PAD_SIZE := Vector2(140.0, 74.0)

var bakery_level := 0
var max_bakery_levels := 0
var proof_slots := 3
var max_proof_slots := 3
var oven_count := 1
var max_ovens := 1
var cashier_hired := false
var pads: Array = []
var _pads_sig := ""


func configure(p_bakery_level: int, p_proof_slots: int, p_oven_count: int, p_max_bakery_levels: int = 0, p_max_proof_slots: int = 0, p_max_ovens: int = 0) -> void:
	bakery_level = maxi(0, p_bakery_level)
	max_bakery_levels = maxi(p_max_bakery_levels, bakery_level)
	proof_slots = maxi(1, p_proof_slots)
	max_proof_slots = maxi(p_max_proof_slots, proof_slots)
	oven_count = maxi(1, p_oven_count)
	max_ovens = maxi(p_max_ovens, oven_count)
	queue_redraw()


func set_bakery(p_bakery_level: int, p_proof_slots: int, p_oven_count: int, p_max_bakery_levels: int = 0, p_max_proof_slots: int = 0, p_max_ovens: int = 0) -> void:
	var prev_bakery := bakery_level
	var prev_bakery_max := max_bakery_levels
	var prev_proof := proof_slots
	var prev_proof_max := max_proof_slots
	var prev_ovens := oven_count
	var prev_ovens_max := max_ovens
	bakery_level = maxi(0, p_bakery_level)
	max_bakery_levels = maxi(p_max_bakery_levels, bakery_level)
	proof_slots = maxi(1, p_proof_slots)
	max_proof_slots = maxi(p_max_proof_slots, proof_slots)
	oven_count = maxi(1, p_oven_count)
	max_ovens = maxi(p_max_ovens, oven_count)
	if bakery_level != prev_bakery or max_bakery_levels != prev_bakery_max \
			or proof_slots != prev_proof or max_proof_slots != prev_proof_max \
			or oven_count != prev_ovens or max_ovens != prev_ovens_max:
		queue_redraw()


func set_proof_slots(p_proof_slots: int, p_max_proof_slots: int = 0) -> void:
	var v := maxi(1, p_proof_slots)
	var m := maxi(p_max_proof_slots, v)
	if proof_slots == v and max_proof_slots == m:
		return
	proof_slots = v
	max_proof_slots = m
	queue_redraw()


func set_ovens(p_oven_count: int, p_max_ovens: int = 0) -> void:
	var v := maxi(1, p_oven_count)
	var m := maxi(p_max_ovens, v)
	if oven_count == v and max_ovens == m:
		return
	oven_count = v
	max_ovens = m
	queue_redraw()


## Unbuilt expansion footprints still shown until purchased.
func reserved_bay_count() -> int:
	return maxi(0, max_bakery_levels - bakery_level)


func reserved_proof_count() -> int:
	return maxi(0, max_proof_slots - proof_slots)


func reserved_oven_count() -> int:
	return maxi(0, max_ovens - oven_count)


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


func proof_center(i: int) -> Vector2:
	var col := posmod(i, PROOF_COLS)
	var row := i / PROOF_COLS
	return PROOF_ORIGIN + Vector2(float(col) * PROOF_STEP.x, float(row) * PROOF_STEP.y)


func oven_center(i: int) -> Vector2:
	var col := posmod(i, OVEN_COLS)
	var row := i / OVEN_COLS
	return OVEN_ORIGIN + Vector2(float(col) * OVEN_STEP.x, float(row) * OVEN_STEP.y)


## Slots for loaves displayed on the counter glass case (2 rows x 5).
func basket_center(k: int) -> Vector2:
	var row := k / 5
	var col := k % 5
	return Vector2(760.0 + float(col) * 40.0, 1248.0 + float(row) * 30.0)


func _outlined_ellipse(center: Vector2, radii: Vector2, fill: Color, line: float) -> void:
	Style.fill_ellipse(self, center, radii + Vector2(line, line), Style.OUTLINE_DEEP)
	Style.fill_ellipse(self, center, radii, fill)


func _draw() -> void:
	_draw_playfield()
	_draw_decor()
	_draw_paths()
	_draw_bakery_wall()
	_draw_dough_station()
	_draw_prep_table()
	_draw_proof_rack()
	_draw_oven_slots()
	_draw_counter()
	_draw_pads()


# --- ground ----------------------------------------------------------------

func _draw_playfield() -> void:
	# Overscan the floor past the playfield so the camera can include the
	# player's full sprite near the edges without showing empty space.
	var lawn := PLAY_RECT.grow(80.0)
	Style.gradient_round_rect(self, lawn, 56.0, Color("#f4e1c3"), Color("#d3aa79"), 8)
	# Warm checker tiles across the overscanned floor.
	var tile := 78.0
	var cols := int(ceil(lawn.size.x / tile)) + 1
	var rows := int(ceil(lawn.size.y / tile)) + 1
	for row in rows:
		for col in cols:
			if (row + col) % 2 == 0:
				continue
			var tx := lawn.position.x + float(col) * tile
			var ty := lawn.position.y + float(row) * tile
			if tx + tile > lawn.end.x or ty + tile > lawn.end.y:
				continue
			draw_rect(Rect2(tx, ty, tile, tile), Color(0.62, 0.42, 0.24, 0.10))
	Style.fill_ellipse(self, Vector2(300.0, 720.0), Vector2(250.0, 150.0), Color(1.0, 0.95, 0.72, 0.10), 36)
	Style.fill_ellipse(self, Vector2(760.0, 1220.0), Vector2(240.0, 150.0), Color(1.0, 0.95, 0.72, 0.08), 36)
	Style.fill_ellipse(self, Vector2(320.0, 1300.0), Vector2(220.0, 140.0), Color(0.32, 0.18, 0.08, 0.07), 36)


func _draw_decor() -> void:
	_draw_chalkboard(Vector2(255.0, 1450.0))
	_draw_plant(Vector2(740.0, 570.0), 0.8)
	_draw_plant(Vector2(115.0, 1525.0), 0.8)
	_draw_crate(Vector2(955.0, 1040.0))
	_draw_crate(Vector2(110.0, 1365.0))
	_draw_flour_dust(Vector2(540.0, 540.0))


func _draw_paths() -> void:
	var paths := [
		[Vector2(270.0, 800.0), Vector2(390.0, 800.0), Vector2(580.0, 760.0)],
		[Vector2(690.0, 790.0), Vector2(770.0, 820.0), Vector2(850.0, 760.0)],
		[Vector2(760.0, 1030.0), Vector2(820.0, 1140.0), Vector2(840.0, 1240.0)],
	]
	for layer in 2:
		var w: float = [58.0, 34.0][layer]
		var col: Color = [Color(0.38, 0.22, 0.10, 0.14), Color(0.94, 0.84, 0.68, 0.35)][layer]
		for pts in paths:
			for i in pts.size() - 1:
				draw_line(pts[i], pts[i + 1], col, w, true)
	for pb in [Vector2(340.0, 822.0), Vector2(512.0, 778.0), Vector2(754.0, 846.0), Vector2(810.0, 1090.0), Vector2(286.0, 1260.0)]:
		Style.fill_ellipse(self, pb, Vector2(8.0, 4.5), Color(1.0, 0.97, 0.88, 0.45))


func _draw_chalkboard(center: Vector2) -> void:
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, center + Vector2(0.0, 42.0), Vector2(58.0, 10.0), Color(0.15, 0.08, 0.04, 0.24))
	var board := Rect2(center.x - 52.0, center.y - 38.0, 104.0, 76.0)
	Style.gradient_round_rect(self, board.grow(5.0), 9.0, outline, outline, 4)
	Style.gradient_round_rect(self, board, 9.0, Color("#5a4a3e"), Color("#3b2f27"), 4)
	# Little bread and wheat doodles as menu lines.
	Style.fill_ellipse(self, center + Vector2(-22.0, -8.0), Vector2(14.0, 8.0), Color("#ffe6b0"))
	draw_line(center + Vector2(-30.0, -12.0), center + Vector2(-14.0, -4.0), Color("#b9824a"), 2.4, true)
	draw_line(center + Vector2(-28.0, -3.0), center + Vector2(-12.0, -12.0), Color("#b9824a"), 2.4, true)
	for i in 3:
		var y := center.y - 20.0 + float(i) * 18.0
		draw_line(Vector2(center.x + 4.0, y), Vector2(center.x + 38.0, y), Color("#fff6e0") if i != 1 else Color("#ffe6a8"), 3.0, true)


func _draw_plant(center: Vector2, scale_f: float) -> void:
	var s := scale_f
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, center + Vector2(0.0, 24.0 * s), Vector2(26.0 * s, 8.0 * s), Color(0.15, 0.08, 0.04, 0.28))
	var pot := Rect2(center.x - 18.0 * s, center.y - 2.0 * s, 36.0 * s, 28.0 * s)
	Style.gradient_round_rect(self, pot, 8.0, Color("#c0714c"), Color("#8e442c"), 4)
	for i in 3:
		var ang := -PI * 0.5 + (float(i) - 1.0) * 0.55
		var tip := center + Vector2(cos(ang), sin(ang) * 0.7 - 0.55) * 38.0 * s
		draw_line(center + Vector2(0.0, -2.0), tip, Color("#3f8f3c"), 7.0 * s, true)
		draw_line(center + Vector2(0.0, -2.0), tip, Color("#7fd064"), 4.5 * s, true)


func _draw_crate(center: Vector2) -> void:
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, center + Vector2(0.0, 24.0), Vector2(46.0, 10.0), Color(0.15, 0.08, 0.04, 0.24))
	var box := Rect2(center.x - 38.0, center.y - 18.0, 76.0, 42.0)
	Style.gradient_round_rect(self, box.grow(3.5), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, box, 8.0, Color("#e0b077"), Color("#a26a36"), 4)
	for i in 3:
		var lx := box.position.x + 12.0 + float(i) * 24.0
		draw_line(Vector2(lx, box.position.y + 4.0), Vector2(lx, box.end.y - 4.0), Color(0.35, 0.20, 0.08, 0.35), 3.0, true)
	for i in 3:
		var bc := Vector2(center.x - 20.0 + float(i) * 20.0, center.y - 22.0)
		draw_circle(bc, 10.0, outline)
		Style.gradient_circle(self, bc, 7.5, Color("#ffd98a"), Color("#d28a36"))
	draw_line(Vector2(box.position.x + 6.0, center.y - 18.0), Vector2(box.end.x - 6.0, center.y - 18.0), Color(1, 1, 1, 0.25), 3.0, true)


func _draw_flour_dust(center: Vector2) -> void:
	for i in 6:
		var ang := float(i) * 1.1
		var p := center + Vector2(cos(ang) * (30.0 + float(i) * 6.0), sin(ang) * 16.0)
		Style.fill_ellipse(self, p, Vector2(8.0, 3.5), Color(1, 1, 1, 0.22))


# --- bakery facade ---------------------------------------------------------

func _draw_bakery_wall() -> void:
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, Vector2(214.0, 654.0), Vector2(186.0, 20.0), Color(0.02, 0.02, 0.10, 0.30))
	# Reserved footprints for unbuilt side bays.
	for k in range(bakery_level + 1, max_bakery_levels + 1):
		_draw_bakery_bay_slot(k)
	var building_art := Art.texture("bakery_building")
	if building_art != null:
		var bay_art := Art.texture("bakery_bay")
		for k in range(1, bakery_level + 1):
			var wx := 368.0 + float(k - 1) * 88.0
			if bay_art != null:
				Art.draw_bottom_centered(self, bay_art, Vector2(wx + 46.0, 652.0), 190.0)
			else:
				_draw_bakery_bay(wx, k)
		Art.draw_bottom_centered(self, building_art, Vector2(224.0, 656.0), 290.0)
		return
	# Side bays added by each bakery level.
	for k in range(1, bakery_level + 1):
		_draw_bakery_bay(368.0 + float(k - 1) * 88.0, k)
	# Main facade with extruded side.
	var side := PackedVector2Array([
		Vector2(330.0, 432.0), Vector2(330.0, 650.0), Vector2(368.0, 626.0), Vector2(368.0, 410.0),
	])
	Style.gradient_polygon(self, side, Color("#b05845"), Color("#8a3c31"))
	outline_polyline(side, outline, 5.0)
	var front := PackedVector2Array([
		Vector2(90.0, 650.0), Vector2(90.0, 432.0), Vector2(210.0, 388.0), Vector2(330.0, 432.0), Vector2(330.0, 650.0),
	])
	Style.gradient_polygon(self, front, Color("#fff0d2"), Color("#e3c393"))
	outline_polyline(front, outline, 5.0)
	# Cream corner trims.
	for tx in [90.0, 318.0]:
		var trim := Rect2(tx, 432.0, 12.0, 218.0)
		Style.gradient_round_rect(self, trim, 4.0, Color("#fffdf6"), Color("#e0cfae"), 4)
		Style.outline_round_rect(self, trim, 4.0, outline, 3.0, 4)
	# Rose tiled roof slabs.
	var eave_l := Vector2(78.0, 436.0)
	var eave_r := Vector2(342.0, 436.0)
	var apex := Vector2(210.0, 374.0)
	var boom := Vector2(38.0, -24.0)
	var roof_l := PackedVector2Array([eave_l, apex, apex + boom, eave_l + boom])
	var roof_r := PackedVector2Array([apex, eave_r, eave_r + boom, apex + boom])
	Style.gradient_polygon(self, roof_l, Color("#e07a62"), Color("#b84c3c"))
	outline_polyline(roof_l, outline, 5.0)
	Style.gradient_polygon(self, roof_r, Color("#bd5a48"), Color("#8a342c"))
	outline_polyline(roof_r, outline, 5.0)
	draw_polyline(PackedVector2Array([Vector2(96.0, 434.0), Vector2(210.0, 390.0), Vector2(324.0, 434.0)]), Color("#fff6e0"), 10.0, true)
	draw_polyline(PackedVector2Array([Vector2(96.0, 434.0), Vector2(210.0, 390.0), Vector2(324.0, 434.0)]), outline, 2.5, true)
	# Gable signboard with a golden loaf glyph.
	var sign := Rect2(165.0, 454.0, 90.0, 48.0)
	Style.gradient_round_rect(self, sign.grow(3.5), 10.0, outline, outline, 4)
	Style.gradient_round_rect(self, sign, 10.0, Color("#fff6e0"), Color("#e7d3ae"), 4)
	var sc := Vector2(210.0, 480.0)
	Style.fill_ellipse(self, sc, Vector2(24.0, 13.0), Color("#7a3d28"))
	Style.fill_ellipse(self, sc, Vector2(21.0, 10.5), Color("#f2b65c"))
	draw_line(sc + Vector2(-11.0, -3.0), sc + Vector2(-1.0, 4.0), Color("#9c5a22"), 2.4, true)
	draw_line(sc + Vector2(2.0, -4.0), sc + Vector2(12.0, 3.0), Color("#9c5a22"), 2.4, true)
	# Striped rose-cream awning.
	var awning := Rect2(122.0, 518.0, 176.0, 34.0)
	var stripe := 176.0 / 6.0
	for i in 6:
		var col := Color("#e06a78") if i % 2 == 0 else Color("#fff6ea")
		var rect := Rect2(awning.position.x + float(i) * stripe, awning.position.y, stripe + 1.0, awning.size.y)
		Style.gradient_round_rect(self, rect, 6.0, col.lightened(0.10), col.darkened(0.10), 4)
	Style.outline_round_rect(self, awning, 8.0, outline, 4.0, 6)
	# Door and window under the awning.
	var door := Rect2(142.0, 552.0, 78.0, 98.0)
	Style.gradient_round_rect(self, door.grow(6.0), 24.0, Color("#fffdf6"), Color("#e0cfae"), 8)
	Style.outline_round_rect(self, door.grow(6.0), 24.0, outline, 4.0, 8)
	Style.gradient_round_rect(self, door, 20.0, Color("#6b3418"), Color("#2b140a"), 8)
	Style.fill_ellipse(self, Vector2(181.0, 624.0), Vector2(26.0, 11.0), Color("#ffd45e"))
	draw_circle(Vector2(206.0, 602.0), 4.0, Color("#ffd45e"))
	var win := Rect2(236.0, 562.0, 64.0, 58.0)
	Style.gradient_round_rect(self, win.grow(5.0), 12.0, Color("#fffdf6"), Color("#e0cfae"), 6)
	Style.outline_round_rect(self, win.grow(5.0), 12.0, outline, 4.0, 6)
	Style.gradient_round_rect(self, win, 10.0, Color("#ffe9a8"), Color("#d89a3c"), 6)
	draw_line(Vector2(268.0, 566.0), Vector2(268.0, 616.0), outline, 3.0, true)
	draw_line(Vector2(240.0, 591.0), Vector2(296.0, 591.0), outline, 3.0, true)


## Reserved footprint for a bakery side bay that has not been built yet.
func _draw_bakery_bay_slot(k: int) -> void:
	var wx := 368.0 + float(k - 1) * 88.0
	var slot := Rect2(wx + 2.0, 480.0, 96.0, 170.0)
	Style.gradient_round_rect(self, slot, 18.0, Color(0.85, 0.90, 0.95, 0.08), Color(0.65, 0.72, 0.82, 0.06), 6)
	Style.outline_round_rect(self, slot, 18.0, Color(0.85, 0.92, 1.0, 0.42), 3.5, 8)
	var cx := slot.position.x + slot.size.x * 0.5
	var plus_c := Vector2(cx, slot.position.y + 30.0)
	draw_circle(plus_c, 19.0, Color(0.10, 0.16, 0.22, 0.26))
	draw_circle(plus_c, 16.0, Color(0.85, 0.92, 1.0, 0.20))
	draw_line(plus_c + Vector2(-8.0, 0.0), plus_c + Vector2(8.0, 0.0), Color(1, 1, 1, 0.55), 3.5, true)
	draw_line(plus_c + Vector2(0.0, -8.0), plus_c + Vector2(0.0, 8.0), Color(1, 1, 1, 0.55), 3.5, true)
	_text_centered("BAY %d" % k, Vector2(cx, slot.position.y + slot.size.y - 10.0), 18, Color(0.90, 0.96, 1.0, 0.62))


func _text_centered(text: String, baseline_center: Vector2, font_size: int, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := Vector2(baseline_center.x - width * 0.5, baseline_center.y)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0.03, 0.05, 0.14, 0.75))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw_bakery_bay(wx: float, k: int) -> void:
	var outline := Style.OUTLINE_DEEP
	var side := PackedVector2Array([
		Vector2(wx + 84.0, 508.0), Vector2(wx + 84.0, 650.0), Vector2(wx + 100.0, 640.0), Vector2(wx + 100.0, 498.0),
	])
	Style.gradient_polygon(self, side, Color("#a64d3d"), Color("#7f372d"))
	outline_polyline(side, outline, 4.5)
	var front := PackedVector2Array([
		Vector2(wx, 650.0), Vector2(wx, 508.0), Vector2(wx + 42.0, 468.0), Vector2(wx + 84.0, 508.0), Vector2(wx + 84.0, 650.0),
	])
	Style.gradient_polygon(self, front, Color("#fff6df") if k % 2 == 1 else Color("#f5e6c8"), Color("#dbbd90"))
	outline_polyline(front, outline, 4.5)
	draw_polyline(PackedVector2Array([Vector2(wx - 5.0, 510.0), Vector2(wx + 42.0, 467.0), Vector2(wx + 89.0, 510.0)]), outline, 21.0, true)
	draw_polyline(PackedVector2Array([Vector2(wx - 5.0, 510.0), Vector2(wx + 42.0, 467.0), Vector2(wx + 89.0, 510.0)]), Color("#d96c62"), 14.0, true)
	draw_line(Vector2(wx - 3.0, 503.0), Vector2(wx + 40.0, 463.0), Color(1, 1, 1, 0.28), 4.0, true)
	var win := Rect2(wx + 20.0, 552.0, 44.0, 38.0)
	Style.gradient_round_rect(self, win.grow(4.5), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, win, 8.0, Color("#fff0bc"), Color("#e0aa4a"), 4)
	draw_line(Vector2(wx + 42.0, 552.0), Vector2(wx + 42.0, 590.0), outline, 3.0, true)
	draw_line(Vector2(wx + 20.0, 571.0), Vector2(wx + 64.0, 571.0), outline, 3.0, true)
	for tx in [wx, wx + 74.0]:
		var trim := Rect2(tx, 508.0, 10.0, 142.0)
		Style.gradient_round_rect(self, trim, 4.0, Color("#fffdf6"), Color("#e0cfae"), 4)
		Style.outline_round_rect(self, trim, 4.0, outline, 3.0, 4)
	draw_polyline(PackedVector2Array([Vector2(wx - 2.0, 516.0), Vector2(wx + 42.0, 474.0), Vector2(wx + 86.0, 516.0)]), Color("#e06a78"), 8.0, true)


func outline_polyline(pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2:
		return
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	draw_polyline(closed, color, width, true)


# --- dough sacks -----------------------------------------------------------

func _draw_dough_station() -> void:
	var c := DOUGH_STOCK_POINT
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, c + Vector2(0.0, 38.0), Vector2(74.0, 17.0), Color(0.18, 0.10, 0.04, 0.26))
	var sacks_art := Art.texture("bakery_flour_sacks")
	if sacks_art != null:
		Art.draw_bottom_centered(self, sacks_art, c + Vector2(0.0, 38.0), 130.0)
		return
	# Two stacked flour sacks with a little open top.
	for i in 2:
		var off := Vector2(-28.0 + float(i) * 58.0, float(i % 2) * -6.0)
		var sc := c + off
		var sack := Rect2(sc.x - 27.0, sc.y - 24.0, 54.0, 56.0)
		Style.gradient_round_rect(self, sack.grow(3.5), 14.0, outline, outline, 6)
		Style.gradient_round_rect(self, sack, 14.0, Color("#f4ead4"), Color("#c9b18a"), 6)
		# Folded top + flour mound.
		Style.fill_ellipse(self, Vector2(sc.x, sc.y - 22.0), Vector2(21.0, 8.0), outline)
		Style.fill_ellipse(self, Vector2(sc.x, sc.y - 23.0), Vector2(18.0, 6.0), Color("#fffdf6"))
		# Blue stripe label and wheat sprig.
		draw_line(Vector2(sack.position.x + 5.0, sc.y + 2.0), Vector2(sack.end.x - 5.0, sc.y + 2.0), Color("#4a7fc4"), 6.0, true)
		draw_line(Vector2(sc.x, sc.y - 12.0), Vector2(sc.x, sc.y + 20.0), Color("#b98e52"), 3.0, true)
		for k in 3:
			draw_line(Vector2(sc.x, sc.y - 6.0 + float(k) * 8.0), Vector2(sc.x - 8.0, sc.y - 10.0 + float(k) * 8.0), Color("#b98e52"), 2.4, true)
			draw_line(Vector2(sc.x, sc.y - 6.0 + float(k) * 8.0), Vector2(sc.x + 8.0, sc.y - 10.0 + float(k) * 8.0), Color("#b98e52"), 2.4, true)
	# Loose flour dust.
	for i in 4:
		draw_circle(Vector2(c.x - 42.0 + float(i) * 28.0, c.y + 30.0), 3.0, Color(1, 1, 1, 0.65))


# --- prep table ------------------------------------------------------------

func _draw_prep_table() -> void:
	var c := PREP_CENTER
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, Vector2(c.x, c.y + 74.0), Vector2(104.0, 18.0), Color(0.15, 0.08, 0.04, 0.26))
	var table_art := Art.texture("bakery_prep_table")
	if table_art != null:
		Art.draw_bottom_centered(self, table_art, Vector2(c.x, c.y + 74.0), 170.0)
		return
	# Table legs.
	for lx in [-72.0, 58.0]:
		var leg := Rect2(c.x + lx, c.y + 24.0, 18.0, 44.0)
		Style.gradient_round_rect(self, leg.grow(3.0), 6.0, outline, outline, 4)
		Style.gradient_round_rect(self, leg, 6.0, Color("#a9763f"), Color("#724924"), 4)
	# Table top.
	var top := Rect2(c.x - 104.0, c.y - 46.0, 208.0, 78.0)
	Style.gradient_round_rect(self, top.grow(4.5), 18.0, outline, outline, 8)
	Style.gradient_round_rect(self, top, 18.0, Color("#e6b77e"), Color("#af7a45"), 8)
	for px in [-54.0, -14.0, 26.0, 64.0]:
		draw_line(Vector2(c.x + px, c.y - 38.0), Vector2(c.x + px, c.y + 24.0), Color(0.35, 0.20, 0.08, 0.22), 3.0, true)
	# Mixing bowl.
	var bowl_c := Vector2(c.x - 32.0, c.y - 18.0)
	draw_circle(bowl_c, 38.0, outline)
	Style.gradient_circle(self, bowl_c, 34.0, Color("#eaf1f7"), Color("#9fb0c4"))
	Style.fill_ellipse(self, bowl_c + Vector2(0.0, -4.0), Vector2(27.0, 14.0), outline)
	Style.fill_ellipse(self, bowl_c + Vector2(0.0, -3.0), Vector2(23.0, 11.0), Color("#f7e4bd"))
	Style.fill_ellipse(self, bowl_c + Vector2(0.0, -5.0), Vector2(15.0, 7.0), Color("#e8c48c"))
	# Dough balls on the work surface.
	for i in 3:
		var dc := Vector2(c.x + 28.0 + float(i) * 20.0, c.y - 8.0 + float(i % 2) * 12.0)
		draw_circle(dc, 15.0, outline)
		Style.gradient_circle(self, dc, 12.0, Color("#fff0c9"), Color("#d8a86a"))
	# Rolling pin.
	draw_line(Vector2(c.x + 20.0, c.y - 36.0), Vector2(c.x + 84.0, c.y - 28.0), outline, 12.0, true)
	draw_line(Vector2(c.x + 20.0, c.y - 36.0), Vector2(c.x + 84.0, c.y - 28.0), Color("#d9a86c"), 7.0, true)
	# Highlight.
	draw_line(Vector2(c.x - 94.0, c.y - 42.0), Vector2(c.x + 88.0, c.y - 42.0), Color(1, 1, 1, 0.30), 4.0, true)


# --- proofing rack ---------------------------------------------------------

func _draw_proof_rack() -> void:
	var total_slots := maxi(proof_slots, max_proof_slots)
	var rows := int(ceil(float(total_slots) / float(PROOF_COLS)))
	rows = maxi(1, rows)
	var outline := Style.OUTLINE_DEEP
	var left := PROOF_ORIGIN.x - 56.0
	var top := PROOF_ORIGIN.y - 48.0
	var width := PROOF_STEP.x * float(PROOF_COLS - 1) + 112.0
	var height := float(rows) * PROOF_STEP.y + 22.0
	var rack := Rect2(left, top, width, height)
	Style.gradient_round_rect(self, Rect2(rack.position + Vector2(0.0, 8.0), rack.size), 22.0, Color(0.18, 0.10, 0.04, 0.22), Color(0.18, 0.10, 0.04, 0.12), 8)
	var rack_art := Art.texture("bakery_proof_rack")
	if rack_art != null:
		# The generated rack art is a tall single shelf; place one undistorted
		# shelf behind each tray slot instead of stretching it over the grid.
		var aspect := float(rack_art.get_width()) / float(rack_art.get_height())
		var tile_h := PROOF_STEP.y + 12.0
		var tile_w := tile_h * aspect
		for r in rows:
			var row_bottom := top + float(r + 1) * PROOF_STEP.y + 10.0
			for c in PROOF_COLS:
				var tile_cx := left + 56.0 + float(c) * PROOF_STEP.x
				Art.draw_bottom_centered(self, rack_art, Vector2(tile_cx, row_bottom), tile_h)
		Style.outline_round_rect(self, rack, 22.0, outline, 5.0, 8)
	else:
		Style.gradient_round_rect(self, rack, 22.0, Color("#b9804c"), Color("#8a5a30"), 8)
		Style.outline_round_rect(self, rack, 22.0, outline, 5.0, 8)
		# Warm wood slats.
		for i in rows + 1:
			var ly := top + 14.0 + float(i) * (height - 28.0) / float(maxi(1, rows))
			draw_line(Vector2(left + 16.0, ly), Vector2(left + width - 16.0, ly), Color(0.35, 0.20, 0.08, 0.30), 3.0, true)
	# Reserved footprints for proofing trays that have not been bought yet.
	for i in range(proof_slots, max_proof_slots):
		_draw_proof_slot(i)


## Reserved footprint for an unbuilt proofing tray slot.
func _draw_proof_slot(i: int) -> void:
	var c := proof_center(i)
	var r := Rect2(c.x - 34.0, c.y - 36.0, 68.0, 62.0)
	Style.gradient_round_rect(self, r, 14.0, Color(0.85, 0.90, 0.95, 0.08), Color(0.65, 0.72, 0.82, 0.06), 6)
	Style.outline_round_rect(self, r, 14.0, Color(0.85, 0.92, 1.0, 0.42), 3.0, 8)
	var plus_c := Vector2(c.x, c.y - 9.0)
	draw_circle(plus_c, 13.0, Color(0.10, 0.16, 0.22, 0.24))
	draw_circle(plus_c, 11.0, Color(0.85, 0.92, 1.0, 0.20))
	draw_line(plus_c + Vector2(-6.0, 0.0), plus_c + Vector2(6.0, 0.0), Color(1, 1, 1, 0.55), 3.0, true)
	draw_line(plus_c + Vector2(0.0, -6.0), plus_c + Vector2(0.0, 6.0), Color(1, 1, 1, 0.55), 3.0, true)
	_text_centered("PROOF %d" % (i + 1), Vector2(c.x, c.y + 17.0), 13, Color(0.90, 0.96, 1.0, 0.62))


# --- ovens -----------------------------------------------------------------

func _draw_oven_slots() -> void:
	# Reserved footprints for unbuilt ovens up to the bakery's max capacity.
	for i in range(oven_count, max_ovens):
		_draw_oven_slot(i)


## Reserved footprint for an unbuilt oven machine.
func _draw_oven_slot(i: int) -> void:
	var c := oven_center(i)
	var r := Rect2(c.x - 38.0, c.y - 36.0, 76.0, 76.0)
	Style.gradient_round_rect(self, r, 18.0, Color(0.85, 0.90, 0.95, 0.08), Color(0.65, 0.72, 0.82, 0.06), 6)
	Style.outline_round_rect(self, r, 18.0, Color(0.85, 0.92, 1.0, 0.42), 3.0, 8)
	var plus_c := Vector2(c.x, c.y - 12.0)
	draw_circle(plus_c, 13.0, Color(0.10, 0.16, 0.22, 0.24))
	draw_circle(plus_c, 11.0, Color(0.85, 0.92, 1.0, 0.20))
	draw_line(plus_c + Vector2(-6.0, 0.0), plus_c + Vector2(6.0, 0.0), Color(1, 1, 1, 0.55), 3.0, true)
	draw_line(plus_c + Vector2(0.0, -6.0), plus_c + Vector2(0.0, 6.0), Color(1, 1, 1, 0.55), 3.0, true)
	_text_centered("OVEN %d" % (i + 1), Vector2(c.x, c.y + 25.0), 13, Color(0.90, 0.96, 1.0, 0.62))


# --- counter ---------------------------------------------------------------

func _draw_counter() -> void:
	var cx := COUNTER_CENTER.x
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, Vector2(cx, 1380.0), Vector2(164.0, 24.0), Color(0.20, 0.10, 0.05, 0.28))
	var counter_art := Art.texture("bakery_counter")
	if counter_art != null:
		Art.draw_bottom_centered(self, counter_art, Vector2(cx, 1384.0), 260.0)
		if cashier_hired:
			_draw_cashier(cx, 1338.0)
			# Redraw the lower counter front over the cashier so the sprite
			# reads as standing behind the display case, not floating on top.
			var cut := int(counter_art.get_height() * 0.66)
			var dest_w := 260.0 * float(counter_art.get_width()) / float(counter_art.get_height())
			var cut_h := 260.0 * float(counter_art.get_height() - cut) / float(counter_art.get_height())
			draw_texture_rect_region(
				counter_art,
				Rect2(cx - dest_w * 0.5, 1384.0 - cut_h, dest_w, cut_h),
				Rect2(0.0, float(cut), float(counter_art.get_width()), float(counter_art.get_height() - cut)))
		return
	# Back posts.
	for px in [cx - 122.0, cx + 106.0]:
		var post := Rect2(px, 1202.0, 16.0, 176.0)
		Style.gradient_round_rect(self, post.grow(3.0), 6.0, outline, outline, 4)
		Style.gradient_round_rect(self, post, 6.0, Color("#fff2dc"), Color("#d3b993"), 4)
	# Rose/cream striped awning with scalloped hem.
	var awning := Rect2(cx - 138.0, 1128.0, 276.0, 76.0)
	var stripe := 276.0 / 6.0
	var stripe_cols := [Color("#e06a78"), Color("#fff6ea"), Color("#e06a78"), Color("#fff6ea"), Color("#e06a78"), Color("#fff6ea")]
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
	# Glass display case with warm glow.
	var case_rect := Rect2(cx - 112.0, 1214.0, 224.0, 84.0)
	Style.gradient_round_rect(self, case_rect.grow(3.5), 12.0, outline, outline, 6)
	Style.gradient_round_rect(self, case_rect, 12.0, Color(0.90, 0.95, 0.98, 0.55), Color(0.62, 0.76, 0.86, 0.45), 6)
	Style.outline_round_rect(self, case_rect, 12.0, Color(1, 1, 1, 0.45), 2.5, 6)
	for rx in [cx - 56.0, cx, cx + 56.0]:
		draw_line(Vector2(rx, case_rect.position.y + 5.0), Vector2(rx, case_rect.end.y - 6.0), Color(0.35, 0.25, 0.15, 0.30), 3.0, true)
	# Cashier behind the counter once hired.
	if cashier_hired:
		_draw_cashier(cx)
	# Counter body drawn last so the cashier sits behind it.
	var counter := Rect2(cx - 132.0, 1298.0, 264.0, 86.0)
	Style.gradient_round_rect(self, Rect2(counter.position + Vector2(0.0, 8.0), counter.size), 14.0, Color(0.02, 0.02, 0.10, 0.30), Color(0.02, 0.02, 0.10, 0.2), 6)
	Style.gradient_round_rect(self, counter.grow(4.0), 14.0, outline, outline, 6)
	Style.gradient_round_rect(self, counter, 14.0, Color("#f7e3c1"), Color("#c9965d"), 6)
	Style.gradient_round_rect(self, Rect2(cx - 124.0, 1304.0, 248.0, 20.0), 10.0, Color("#fff3de"), Color("#d9b080"), 4)
	Style.fill_ellipse(self, Vector2(cx - 54.0, 1314.0), Vector2(50.0, 5.0), Color(1, 1, 1, 0.30))
	for i in 4:
		var lx := cx - 86.0 + float(i) * 58.0
		draw_line(Vector2(lx, 1334.0), Vector2(lx, 1376.0), Color(0.42, 0.24, 0.10, 0.42), 4.0, true)


func _draw_cashier(cx: float, art_anchor_y: float = 1312.0) -> void:
	var cashier_art := Art.texture("bakery_cashier")
	if cashier_art != null:
		Art.draw_bottom_centered(self, cashier_art, Vector2(cx, art_anchor_y), 130.0)
		return
	var outline := Style.OUTLINE_DEEP
	var hc := Vector2(cx, 1264.0)
	Style.gradient_round_rect(self, Rect2(cx - 27.0, 1276.0, 54.0, 18.0), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, Rect2(cx - 23.0, 1278.0, 46.0, 16.0), 7.0, Color("#fffdf6"), Color("#e3d6bd"), 4)
	draw_circle(hc, 22.0, outline)
	Style.gradient_circle(self, hc, 18.0, Color("#ffe2c4"), Color("#f2bd91"))
	var cap := Rect2(hc.x - 17.0, hc.y - 26.0, 34.0, 13.0)
	Style.gradient_round_rect(self, cap.grow(2.5), 5.0, outline, outline, 4)
	Style.gradient_round_rect(self, cap, 5.0, Color("#e06a78"), Color("#b34256"), 4)
	draw_circle(hc + Vector2(-6.0, -1.0), 2.5, outline)
	draw_circle(hc + Vector2(6.0, -1.0), 2.5, outline)
	draw_arc(hc + Vector2(0.0, 4.0), 5.5, 0.25, PI - 0.25, 10, outline, 2.4, true)


# --- purchase pads ---------------------------------------------------------

func _draw_pads() -> void:
	var pad_art := Art.texture("bakery_pad")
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
