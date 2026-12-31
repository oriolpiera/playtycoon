class_name LaundryWorldView
extends Node2D
## Painted laundromat world for the movement prototype: 2.5D cartoon pass with
## a blue checker floor, cream-and-teal storefront whose side bays grow with
## the laundry expansion level, renewable drop-off baskets, soap shelf, banks of
## washers and dryers with state/progress readouts, folding table, service
## counter with queue, purchase pads and HUD stat pills.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/laundry/laundry_art.gd")

const PLAY_RECT := Rect2(64.0, 388.0, 952.0, 1180.0)
const FACADE_RECT := Rect2(88.0, 404.0, 252.0, 246.0)
const BASKET_POSITIONS := [
	Vector2(450.0, 475.0), Vector2(590.0, 475.0), Vector2(730.0, 475.0),
]
const SOAP_STOCK_POINT := Vector2(902.0, 500.0)
const WASHER_ORIGIN := Vector2(185.0, 780.0)
const WASHER_STEP := Vector2(125.0, 82.0)
const WASHER_COLS := 2
const WASHER_MAX_SLOTS := 14
const DRYER_ORIGIN := Vector2(720.0, 790.0)
const DRYER_STEP := Vector2(135.0, 105.0)
const DRYER_COLS := 2
const DRYER_MAX_SLOTS := 6
const FOLD_TABLE_CENTER := Vector2(470.0, 1385.0)
const COUNTER_CENTER := Vector2(750.0, 1395.0)
const PAD_SIZE := Vector2(140.0, 74.0)

var laundry_level := 0
var max_laundry_levels := 0
var washers := 1
var dryers := 2
var washer_states: Array = []
var dryer_states: Array = []
var baskets_info: Array = []
var fold_ready := false
var cashier_hired := false
var pads: Array = []
var _pads_sig := ""


func configure(p_laundry_level: int, p_washers: int, p_dryers: int, p_max_laundry_levels: int = 0) -> void:
	laundry_level = maxi(0, p_laundry_level)
	max_laundry_levels = maxi(p_max_laundry_levels, laundry_level)
	washers = maxi(1, p_washers)
	dryers = maxi(1, p_dryers)
	queue_redraw()


func set_laundry(p_laundry_level: int, p_washers: int, p_dryers: int, p_max_laundry_levels: int = 0) -> void:
	laundry_level = maxi(0, p_laundry_level)
	max_laundry_levels = maxi(p_max_laundry_levels, laundry_level)
	washers = maxi(1, p_washers)
	dryers = maxi(1, p_dryers)
	queue_redraw()


## Remaining facade bay footprints that have not been built yet.
func reserved_bay_slots() -> int:
	return maxi(0, max_laundry_levels - laundry_level)


func set_washer_states(states: Array) -> void:
	washer_states = states.duplicate(true)
	queue_redraw()


func set_dryer_states(states: Array) -> void:
	dryer_states = states.duplicate(true)
	queue_redraw()


func set_baskets(info: Array) -> void:
	baskets_info = info.duplicate(true)
	queue_redraw()


func set_fold_ready(value: bool) -> void:
	if fold_ready == value:
		return
	fold_ready = value
	queue_redraw()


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


func washer_center(i: int) -> Vector2:
	var col := posmod(i, WASHER_COLS)
	var row := i / WASHER_COLS
	return WASHER_ORIGIN + Vector2(float(col) * WASHER_STEP.x, float(row) * WASHER_STEP.y)


func dryer_center(i: int) -> Vector2:
	var col := posmod(i, DRYER_COLS)
	var row := i / DRYER_COLS
	return DRYER_ORIGIN + Vector2(float(col) * DRYER_STEP.x, float(row) * DRYER_STEP.y)


func basket_center(i: int) -> Vector2:
	if i >= 0 and i < BASKET_POSITIONS.size():
		return BASKET_POSITIONS[i]
	return BASKET_POSITIONS[BASKET_POSITIONS.size() - 1]


## Slots for folded laundry displayed on the counter glass case (2 rows x 5).
func folded_slot_center(k: int) -> Vector2:
	var row := k / 5
	var col := k % 5
	return Vector2(COUNTER_CENTER.x - 84.0 + float(col) * 42.0, COUNTER_CENTER.y - 162.0 + float(row) * 30.0)


func unlocked_washer_slots() -> int:
	return mini(washers + 2, WASHER_MAX_SLOTS)


func _draw() -> void:
	_draw_playfield()
	_draw_decor()
	_draw_facade()
	_draw_dropoff()
	_draw_soap_stock()
	_draw_washers()
	_draw_dryers()
	_draw_fold_table()
	_draw_counter()
	_draw_pads()


# --- ground ----------------------------------------------------------------

func _draw_playfield() -> void:
	# Overscan the floor past the playfield so the zoomed camera can include the
	# whole worker near the edges without showing empty space.
	var outer := PLAY_RECT.grow(80.0)
	Style.gradient_round_rect(self, outer, 56.0, Color("#eaf4f7"), Color("#b9d5dd"), 8)
	# Fresh aqua checker tiles across the overscanned floor.
	var tile := 78.0
	for row in 17:
		for col in 14:
			if (row + col) % 2 == 0:
				continue
			var tx := outer.position.x + 18.0 + float(col) * tile
			var ty := outer.position.y + 18.0 + float(row) * tile
			if tx + tile > outer.end.x - 18.0 or ty + tile > outer.end.y - 18.0:
				continue
			draw_rect(Rect2(tx, ty, tile, tile), Color(0.16, 0.45, 0.55, 0.10))
	Style.fill_ellipse(self, Vector2(300.0, 730.0), Vector2(250.0, 150.0), Color(1.0, 1.0, 0.94, 0.16), 36)
	Style.fill_ellipse(self, Vector2(800.0, 1050.0), Vector2(240.0, 150.0), Color(0.95, 0.99, 1.0, 0.12), 36)
	Style.fill_ellipse(self, Vector2(520.0, 1410.0), Vector2(260.0, 120.0), Color(0.85, 0.96, 1.0, 0.16), 36)


func _draw_decor() -> void:
	_draw_plant(Vector2(742.0, 600.0), 0.8)
	_draw_plant(Vector2(115.0, 1515.0), 0.8)
	_draw_mop_bucket(Vector2(965.0, 610.0))
	# Floor flow arrows telegraph the chain: baskets -> washers -> dryers ->
	# folding table -> counter.
	var paths := [
		[Vector2(450.0, 548.0), Vector2(390.0, 640.0), Vector2(250.0, 700.0)],
		[Vector2(380.0, 900.0), Vector2(510.0, 900.0), Vector2(630.0, 900.0)],
		[Vector2(850.0, 1040.0), Vector2(850.0, 1140.0), Vector2(640.0, 1300.0)],
		[Vector2(618.0, 1385.0), Vector2(628.0, 1385.0), Vector2(632.0, 1385.0)],
	]
	for layer in 2:
		var w: float = [26.0, 12.0][layer]
		var col: Color = [Color(0.18, 0.45, 0.55, 0.16), Color(0.90, 1.0, 1.0, 0.50)][layer]
		for pts in paths:
			for i in pts.size() - 1:
				draw_line(pts[i], pts[i + 1], col, w, true)
	for tip in [Vector2(250.0, 700.0), Vector2(630.0, 900.0), Vector2(640.0, 1300.0), Vector2(640.0, 1385.0)]:
		draw_circle(tip, 7.0, Color(0.18, 0.45, 0.55, 0.22))
		draw_circle(tip, 4.0, Color(0.95, 1.0, 1.0, 0.70))


func _draw_plant(center: Vector2, scale_f: float) -> void:
	var s := scale_f
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, center + Vector2(0.0, 24.0 * s), Vector2(26.0 * s, 8.0 * s), Color(0.15, 0.08, 0.04, 0.28))
	var plant_art := Art.texture("laundry_plant")
	if plant_art != null:
		Art.draw_bottom_centered(self, plant_art, center + Vector2(0.0, 26.0 * s), 100.0 * s)
		return
	var pot := Rect2(center.x - 18.0 * s, center.y - 2.0 * s, 36.0 * s, 28.0 * s)
	Style.gradient_round_rect(self, pot, 8.0, Color("#c0714c"), Color("#8e442c"), 4)
	for i in 3:
		var ang := -PI * 0.5 + (float(i) - 1.0) * 0.55
		var tip := center + Vector2(cos(ang), sin(ang) * 0.7 - 0.55) * 38.0 * s
		draw_line(center + Vector2(0.0, -2.0), tip, Color("#3f8f3c"), 7.0 * s, true)
		draw_line(center + Vector2(0.0, -2.0), tip, Color("#7fd064"), 4.5 * s, true)


func _draw_mop_bucket(center: Vector2) -> void:
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, center + Vector2(0.0, 26.0), Vector2(36.0, 9.0), Color(0.15, 0.08, 0.04, 0.24))
	var mop_art := Art.texture("laundry_mop_bucket")
	if mop_art != null:
		Art.draw_bottom_centered(self, mop_art, center + Vector2(0.0, 26.0), 96.0)
		return
	var bucket := Rect2(center.x - 26.0, center.y - 18.0, 52.0, 44.0)
	Style.gradient_round_rect(self, bucket.grow(3.0), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, bucket, 8.0, Color("#6fb8d8"), Color("#3578a8"), 4)
	Style.fill_ellipse(self, Vector2(center.x, center.y - 14.0), Vector2(22.0, 7.0), Color("#9fe0ff"))
	draw_line(Vector2(center.x + 10.0, center.y - 16.0), Vector2(center.x + 30.0, center.y - 52.0), Color("#c9a36a"), 6.0, true)
	draw_line(Vector2(center.x + 10.0, center.y - 16.0), Vector2(center.x + 30.0, center.y - 52.0), outline, 2.0, true)


# --- storefront facade -----------------------------------------------------

func _draw_facade() -> void:
	var outline := Style.OUTLINE_DEEP
	var r := FACADE_RECT
	var cx := r.position.x + r.size.x * 0.5
	Style.fill_ellipse(self, Vector2(cx, r.end.y + 8.0), Vector2(r.size.x * 0.5, 16.0), Color(0.05, 0.05, 0.15, 0.26))
	# Reserved footprints for facade bays that have not been built yet.
	for k in range(laundry_level + 1, max_laundry_levels + 1):
		_draw_facade_bay_slot(k)
	var facade_art := Art.texture("laundry_facade")
	if facade_art != null:
		var bay_art := Art.texture("laundry_facade_bay")
		for k in range(1, laundry_level + 1):
			var wx := 360.0 + float(k - 1) * 88.0
			if bay_art != null:
				Art.draw_bottom_centered(self, bay_art, Vector2(wx + 46.0, 650.0), 205.0)
			else:
				_draw_facade_bay(wx, k)
		Art.draw_bottom_centered(self, facade_art, Vector2(214.0, 650.0), 302.0)
		return
	# Side bays added by each laundry expansion level.
	for k in range(1, laundry_level + 1):
		_draw_facade_bay(360.0 + float(k - 1) * 88.0, k)
	# Main facade with extruded side.
	var side := PackedVector2Array([
		Vector2(320.0, 432.0), Vector2(320.0, 650.0), Vector2(358.0, 626.0), Vector2(358.0, 410.0),
	])
	Style.gradient_polygon(self, side, Color("#2f7f94"), Color("#1f5a6e"))
	outline_polyline(side, outline, 5.0)
	var front := PackedVector2Array([
		Vector2(88.0, 650.0), Vector2(88.0, 432.0), Vector2(214.0, 388.0), Vector2(340.0, 432.0), Vector2(340.0, 650.0),
	])
	Style.gradient_polygon(self, front, Color("#fff4e0"), Color("#e3cba4"))
	outline_polyline(front, outline, 5.0)
	for tx in [88.0, 328.0]:
		var trim := Rect2(tx, 432.0, 12.0, 218.0)
		Style.gradient_round_rect(self, trim, 4.0, Color("#fffdf6"), Color("#e0cfae"), 4)
		Style.outline_round_rect(self, trim, 4.0, outline, 3.0, 4)
	# Teal roof slabs.
	var eave_l := Vector2(76.0, 436.0)
	var eave_r := Vector2(352.0, 436.0)
	var apex := Vector2(214.0, 374.0)
	var boom := Vector2(38.0, -24.0)
	var roof_l := PackedVector2Array([eave_l, apex, apex + boom, eave_l + boom])
	var roof_r := PackedVector2Array([apex, eave_r, eave_r + boom, apex + boom])
	Style.gradient_polygon(self, roof_l, Color("#4aa3d8"), Color("#246a9c"))
	outline_polyline(roof_l, outline, 5.0)
	Style.gradient_polygon(self, roof_r, Color("#2f86b8"), Color("#1c517c"))
	outline_polyline(roof_r, outline, 5.0)
	draw_polyline(PackedVector2Array([Vector2(96.0, 434.0), Vector2(214.0, 390.0), Vector2(332.0, 434.0)]), Color("#fffdf6"), 10.0, true)
	draw_polyline(PackedVector2Array([Vector2(96.0, 434.0), Vector2(214.0, 390.0), Vector2(332.0, 434.0)]), outline, 2.5, true)
	# Gable signboard with a washing machine drum icon.
	var sign := Rect2(160.0, 450.0, 108.0, 54.0)
	Style.gradient_round_rect(self, sign.grow(3.5), 10.0, outline, outline, 4)
	Style.gradient_round_rect(self, sign, 10.0, Color("#fffdf6"), Color("#e7d3ae"), 4)
	var sc := Vector2(214.0, 478.0)
	Style.gradient_round_rect(self, Rect2(sc.x - 22.0, sc.y - 20.0, 44.0, 40.0), 7.0, Color("#3b6f9c"), Color("#24506f"), 4)
	draw_circle(sc + Vector2(0.0, 2.0), 13.0, Color("#e8f6ff"))
	draw_circle(sc + Vector2(0.0, 2.0), 9.0, Color("#4aa3d8"))
	draw_circle(sc + Vector2(-3.0, -1.0), 2.5, Color(1, 1, 1, 0.6))
	draw_line(sc + Vector2(-16.0, -13.0), sc + Vector2(16.0, -13.0), Color("#9fe0ff"), 3.0, true)
	# Teal-cream striped awning.
	var awning := Rect2(118.0, 516.0, 192.0, 36.0)
	var stripe := 192.0 / 6.0
	for i in 6:
		var col := Color("#4aa3d8") if i % 2 == 0 else Color("#fffdf6")
		var rect := Rect2(awning.position.x + float(i) * stripe, awning.position.y, stripe + 1.0, awning.size.y)
		Style.gradient_round_rect(self, rect, 6.0, col.lightened(0.10), col.darkened(0.10), 4)
	Style.outline_round_rect(self, awning, 8.0, outline, 4.0, 6)
	# Door and window under the awning.
	var door := Rect2(142.0, 556.0, 76.0, 94.0)
	Style.gradient_round_rect(self, door.grow(6.0), 20.0, Color("#fffdf6"), Color("#e0cfae"), 8)
	Style.outline_round_rect(self, door.grow(6.0), 20.0, outline, 4.0, 8)
	Style.gradient_round_rect(self, door, 16.0, Color("#2f6f8f"), Color("#143a50"), 8)
	# Round portal window on the door.
	draw_circle(Vector2(180.0, 590.0), 22.0, outline)
	draw_circle(Vector2(180.0, 590.0), 17.0, Color("#9fe0ff"))
	draw_circle(Vector2(177.0, 587.0), 5.0, Color(1, 1, 1, 0.55))
	draw_circle(Vector2(251.0, 608.0), 4.0, Color("#ffd45e"))
	var win := Rect2(238.0, 562.0, 64.0, 56.0)
	Style.gradient_round_rect(self, win.grow(5.0), 12.0, Color("#fffdf6"), Color("#e0cfae"), 6)
	Style.outline_round_rect(self, win.grow(5.0), 12.0, outline, 4.0, 6)
	Style.gradient_round_rect(self, win, 10.0, Color("#d8f4ff"), Color("#7cc7e8"), 6)
	draw_line(Vector2(270.0, 566.0), Vector2(270.0, 614.0), outline, 3.0, true)
	draw_line(Vector2(242.0, 590.0), Vector2(298.0, 590.0), outline, 3.0, true)


## Reserved footprint for a facade bay that has not been built yet.
func _draw_facade_bay_slot(k: int) -> void:
	var wx := 360.0 + float(k - 1) * 88.0
	var slot := Rect2(wx + 2.0, 488.0, 96.0, 160.0)
	Style.gradient_round_rect(self, slot, 18.0, Color(0.85, 0.94, 0.98, 0.10), Color(0.62, 0.78, 0.86, 0.07), 6)
	Style.outline_round_rect(self, slot, 18.0, Color(0.85, 0.96, 1.0, 0.46), 3.5, 8)
	var cx := slot.position.x + slot.size.x * 0.5
	var plus_c := Vector2(cx, slot.position.y + 26.0)
	draw_circle(plus_c, 19.0, Color(0.10, 0.18, 0.24, 0.26))
	draw_circle(plus_c, 16.0, Color(0.85, 0.96, 1.0, 0.22))
	draw_line(plus_c + Vector2(-8.0, 0.0), plus_c + Vector2(8.0, 0.0), Color(1, 1, 1, 0.58), 3.5, true)
	draw_line(plus_c + Vector2(0.0, -8.0), plus_c + Vector2(0.0, 8.0), Color(1, 1, 1, 0.58), 3.5, true)
	_text_centered("BAY %d" % k, Vector2(cx, slot.position.y + slot.size.y - 10.0), 18, Color(0.90, 0.97, 1.0, 0.66))


func _text_centered(text: String, baseline_center: Vector2, font_size: int, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := Vector2(baseline_center.x - width * 0.5, baseline_center.y)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0.03, 0.05, 0.14, 0.75))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw_facade_bay(wx: float, k: int) -> void:
	var outline := Style.OUTLINE_DEEP
	var side := PackedVector2Array([
		Vector2(wx + 84.0, 508.0), Vector2(wx + 84.0, 650.0), Vector2(wx + 100.0, 640.0), Vector2(wx + 100.0, 498.0),
	])
	Style.gradient_polygon(self, side, Color("#256a7e"), Color("#184a5c"))
	outline_polyline(side, outline, 4.5)
	var front := PackedVector2Array([
		Vector2(wx, 650.0), Vector2(wx, 508.0), Vector2(wx + 42.0, 468.0), Vector2(wx + 84.0, 508.0), Vector2(wx + 84.0, 650.0),
	])
	Style.gradient_polygon(self, front, Color("#fff6df") if k % 2 == 1 else Color("#f1e4ca"), Color("#d6bd94"))
	outline_polyline(front, outline, 4.5)
	draw_polyline(PackedVector2Array([Vector2(wx - 5.0, 510.0), Vector2(wx + 42.0, 467.0), Vector2(wx + 89.0, 510.0)]), outline, 21.0, true)
	draw_polyline(PackedVector2Array([Vector2(wx - 5.0, 510.0), Vector2(wx + 42.0, 467.0), Vector2(wx + 89.0, 510.0)]), Color("#3f97c8"), 14.0, true)
	draw_line(Vector2(wx - 3.0, 503.0), Vector2(wx + 40.0, 463.0), Color(1, 1, 1, 0.28), 4.0, true)
	var win := Rect2(wx + 20.0, 552.0, 44.0, 38.0)
	Style.gradient_round_rect(self, win.grow(4.5), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, win, 8.0, Color("#d8f4ff"), Color("#7cc7e8"), 4)
	draw_line(Vector2(wx + 42.0, 552.0), Vector2(wx + 42.0, 590.0), outline, 3.0, true)
	draw_line(Vector2(wx + 20.0, 571.0), Vector2(wx + 64.0, 571.0), outline, 3.0, true)
	for tx in [wx, wx + 74.0]:
		var trim := Rect2(tx, 508.0, 10.0, 142.0)
		Style.gradient_round_rect(self, trim, 4.0, Color("#fffdf6"), Color("#e0cfae"), 4)
		Style.outline_round_rect(self, trim, 4.0, outline, 3.0, 4)
	draw_polyline(PackedVector2Array([Vector2(wx - 2.0, 516.0), Vector2(wx + 42.0, 474.0), Vector2(wx + 86.0, 516.0)]), Color("#4aa3d8"), 8.0, true)


func outline_polyline(pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2:
		return
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	draw_polyline(closed, color, width, true)


# --- drop-off baskets ------------------------------------------------------

func _draw_dropoff() -> void:
	for i in BASKET_POSITIONS.size():
		var c: Vector2 = BASKET_POSITIONS[i]
		var info: Dictionary = {}
		if i < baskets_info.size():
			info = baskets_info[i]
		var ready := bool(info.get("ready", true))
		var progress := float(info.get("progress", 1.0 if ready else 0.0))
		_draw_basket(c, ready, progress)


func _draw_basket(c: Vector2, ready: bool, progress: float) -> void:
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, c + Vector2(0.0, 30.0), Vector2(44.0, 11.0), Color(0.12, 0.10, 0.05, 0.24))
	var basket_art := Art.texture("laundry_basket")
	if basket_art != null:
		var mod := Color(1, 1, 1, 1) if ready else Color(0.76, 0.80, 0.84, 1.0)
		Art.draw_bottom_centered(self, basket_art, c + Vector2(0.0, 36.0), 96.0, mod)
	else:
		# Wicker basket body.
		var body := Rect2(c.x - 40.0, c.y - 2.0, 80.0, 36.0)
		Style.gradient_round_rect(self, body.grow(3.0), 10.0, outline, outline, 4)
		Style.gradient_round_rect(self, body, 10.0, Color("#e8c58c") if ready else Color("#b9ad98"), Color("#b98a56") if ready else Color("#8d8172"), 4)
		for i in 4:
			var lx := body.position.x + 10.0 + float(i) * 20.0
			draw_line(Vector2(lx, body.position.y + 4.0), Vector2(lx, body.end.y - 4.0), Color(0.35, 0.22, 0.10, 0.30), 2.5, true)
		draw_line(Vector2(body.position.x + 4.0, c.y + 12.0), Vector2(body.end.x - 4.0, c.y + 12.0), Color(0.35, 0.22, 0.10, 0.26), 2.5, true)
		# Rim.
		var rim := Rect2(c.x - 44.0, c.y - 8.0, 88.0, 12.0)
		Style.gradient_round_rect(self, rim.grow(2.5), 6.0, outline, outline, 4)
		Style.gradient_round_rect(self, rim, 6.0, Color("#f2d9a8") if ready else Color("#c9bfae"), Color("#c99a60") if ready else Color("#9d9180"), 4)
	if ready:
		# Dirty laundry pile ready to collect.
		for j in 3:
			var bc := c + Vector2(-20.0 + float(j) * 20.0, -18.0 - float(j % 2) * 5.0)
			draw_circle(bc, 13.5, outline)
			Style.gradient_circle(self, bc, 11.0,
				Color("#8b6a8f") if j == 0 else (Color("#5f8fbf") if j == 1 else Color("#c98a5a")),
				Color("#5b3f64") if j == 0 else (Color("#356a94") if j == 1 else Color("#965d34")))
		var badge := c + Vector2(38.0, -22.0)
		draw_circle(badge, 12.0, outline)
		draw_circle(badge, 9.0, Color("#3fae5a"))
		draw_line(badge + Vector2(-4.0, 0.0), badge + Vector2(-1.0, 4.0), Color("#ffffff"), 3.0, true)
		draw_line(badge + Vector2(-1.0, 4.0), badge + Vector2(5.0, -4.0), Color("#ffffff"), 3.0, true)
	else:
		# Empty basket with refill progress bar.
		var bar := Rect2(c.x - 32.0, c.y + 36.0, 64.0, 7.0)
		Style.gradient_round_rect(self, bar.grow(2.0), 4.5, outline, outline, 4)
		Style.gradient_round_rect(self, bar, 4.0, Color("#3b4468"), Color("#232a4b"), 4)
		var fill := Rect2(bar.position.x + 2.0, bar.position.y + 2.0, (bar.size.x - 4.0) * clampf(progress, 0.0, 1.0), bar.size.y - 4.0)
		if fill.size.x > 1.0:
			Style.gradient_round_rect(self, fill, 2.0, Color("#9fe0ff"), Color("#3f9fd0"), 4)


# --- soap shelf ------------------------------------------------------------

func _draw_soap_stock() -> void:
	var c := SOAP_STOCK_POINT
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, c + Vector2(0.0, 48.0), Vector2(58.0, 14.0), Color(0.15, 0.08, 0.04, 0.24))
	var shelf_art := Art.texture("laundry_soap_shelf")
	if shelf_art != null:
		Art.draw_bottom_centered(self, shelf_art, c + Vector2(0.0, 48.0), 152.0)
		return
	# Shelf frame.
	for px in [-46.0, 42.0]:
		var leg := Rect2(c.x + px, c.y - 26.0, 8.0, 72.0)
		Style.gradient_round_rect(self, leg.grow(2.0), 4.0, outline, outline, 4)
		Style.gradient_round_rect(self, leg, 4.0, Color("#b9853c"), Color("#7a5227"), 4)
	for sy in [-24.0, 6.0, 36.0]:
		var shelf := Rect2(c.x - 50.0, c.y + sy, 100.0, 10.0)
		Style.gradient_round_rect(self, shelf.grow(2.0), 5.0, outline, outline, 4)
		Style.gradient_round_rect(self, shelf, 5.0, Color("#e6b77e"), Color("#af7a45"), 4)
	# Detergent bottles on the shelves.
	for j in 3:
		var bc := c + Vector2(-30.0 + float(j) * 30.0, -14.0 - float(j % 2) * 4.0)
		var bottle := Rect2(bc.x - 10.0, bc.y - 14.0, 20.0, 28.0)
		Style.gradient_round_rect(self, bottle.grow(2.0), 5.0, outline, outline, 4)
		Style.gradient_round_rect(self, bottle, 5.0, Color("#7fd0ff"), Color("#2f86c0"), 4)
		var cap := Rect2(bc.x - 5.0, bc.y - 21.0, 10.0, 8.0)
		Style.gradient_round_rect(self, cap.grow(1.5), 3.0, outline, outline, 4)
		Style.gradient_round_rect(self, cap, 3.0, Color("#ffd45e"), Color("#d08f1e"), 4)
		draw_line(bc + Vector2(-4.0, -4.0), bc + Vector2(4.0, -4.0), Color(1, 1, 1, 0.5), 3.0, true)
	# Little bubbles as a sparkle cue.
	for b in 3:
		draw_circle(c + Vector2(-22.0 + float(b) * 22.0, -48.0 - float(b % 2) * 8.0), 5.0, Color(0.75, 0.93, 1.0, 0.75))
		draw_circle(c + Vector2(-24.0 + float(b) * 22.0, -50.0 - float(b % 2) * 8.0), 2.0, Color(1, 1, 1, 0.8))


# --- washer bank -----------------------------------------------------------

func _draw_machine_slot(c: Vector2, slot_size: Vector2, color: Color, label: String) -> void:
	var r := Rect2(c.x - slot_size.x * 0.5, c.y - slot_size.y * 0.5, slot_size.x, slot_size.y)
	Style.gradient_round_rect(self, r, 14.0, Color(color.r, color.g, color.b, 0.10), Color(color.r, color.g, color.b, 0.07), 6)
	Style.outline_round_rect(self, r, 14.0, Color(color.r, color.g, color.b, 0.44), 3.0, 6)
	var plus_c := Vector2(c.x, r.position.y + 17.0)
	draw_circle(plus_c, 11.0, Color(color.r, color.g, color.b, 0.18))
	draw_line(plus_c + Vector2(-6.0, 0.0), plus_c + Vector2(6.0, 0.0), Color(color.r, color.g, color.b, 0.78), 2.8, true)
	draw_line(plus_c + Vector2(0.0, -6.0), plus_c + Vector2(0.0, 6.0), Color(color.r, color.g, color.b, 0.78), 2.8, true)
	_text_centered(label, Vector2(c.x, r.end.y - 7.0), 13, Color(color.r, color.g, color.b, 0.80))


func _draw_washers() -> void:
	# Reserved footprints with a + marker and label for unbuilt washer slots.
	for i in range(washers, unlocked_washer_slots()):
		_draw_machine_slot(washer_center(i), Vector2(88.0, 66.0), Color(0.20, 0.42, 0.55), "WASHER %d" % (i + 1))
	for i in washers:
		var c := washer_center(i)
		var info: Dictionary = {}
		if i < washer_states.size():
			info = washer_states[i]
		var state := str(info.get("state", "empty"))
		var progress := float(info.get("progress", 0.0))
		_draw_washer(c, state, progress, i)
	# Draw progress bars and ready badges after every machine sprite so a
	# neighbouring row can never hide another washer's state overlay.
	for i in washers:
		var info2: Dictionary = {}
		if i < washer_states.size():
			info2 = washer_states[i]
		_draw_washer_badges(washer_center(i), str(info2.get("state", "empty")), float(info2.get("progress", 0.0)))


func _draw_washer(c: Vector2, state: String, progress: float, idx: int) -> void:
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, c + Vector2(0.0, 36.0), Vector2(46.0, 9.0), Color(0.05, 0.10, 0.15, 0.26))
	var washer_art := Art.texture("laundry_washer")
	if washer_art != null:
		Art.draw_centered(self, washer_art, c, 104.0, Color(1, 1, 1, 1) if state != "empty" else Color(0.86, 0.90, 0.94, 1.0))
		return
	var body := Rect2(c.x - 44.0, c.y - 32.0, 88.0, 66.0)
	Style.gradient_round_rect(self, body.grow(3.0), 13.0, outline, outline, 6)
	Style.gradient_round_rect(self, body, 12.0, Color("#f4fbff"), Color("#b8d6e8"), 6)
	# Top control panel.
	var panel := Rect2(c.x - 38.0, c.y - 27.0, 76.0, 17.0)
	Style.gradient_round_rect(self, panel, 5.0, Color("#4a7fa8"), Color("#2c5578"), 4)
	draw_circle(Vector2(panel.position.x + 12.0, panel.position.y + 8.5), 5.0, outline)
	draw_circle(Vector2(panel.position.x + 12.0, panel.position.y + 8.5), 3.4, Color("#ffd45e"))
	for b in 2:
		draw_circle(Vector2(panel.end.x - 14.0 - float(b) * 14.0, panel.position.y + 8.5), 3.0, Color("#c4e6ff"))
	# Round glass door.
	var door_c := Vector2(c.x, c.y + 2.0)
	var glass_top := Color("#2f4f6f")
	var glass_bottom := Color("#1b3248")
	if state == "washing":
		glass_top = Color("#6fc7ef")
		glass_bottom = Color("#2f7fb5")
	elif state == "wet":
		glass_top = Color("#bff0ff")
		glass_bottom = Color("#5db8e8")
	draw_circle(door_c, 23.0, outline)
	Style.gradient_circle(self, door_c, 19.5, glass_top, glass_bottom)
	draw_arc(door_c, 19.5, 0.2, PI - 0.2, 16, Color(1, 1, 1, 0.35), 2.5, true)
	if state == "washing":
		# Clothes tumbling in the suds.
		var ang := progress * 6.5 + float(idx) * 1.3
		for b in 3:
			var bp := door_c + Vector2(cos(ang + float(b) * 2.1), sin(ang + float(b) * 2.1)) * 9.0
			draw_circle(bp, 4.5, Color(1, 1, 1, 0.55))
		draw_circle(door_c + Vector2(-6.0, -4.0), 4.0, Color("#ffd45e"))
	elif state == "wet":
		# Ready droplet badge.
		draw_circle(door_c, 8.0, Color("#ffffff"))
		var drop := door_c + Vector2(0.0, 2.0)
		draw_circle(drop, 5.0, Color("#3f9fe0"))
		draw_colored_polygon(PackedVector2Array([drop + Vector2(-4.5, -1.0), drop + Vector2(0.0, -9.0), drop + Vector2(4.5, -1.0)]), Color("#3f9fe0"))
	else:
		draw_circle(door_c + Vector2(-6.0, -6.0), 4.5, Color(1, 1, 1, 0.18))


func _draw_washer_badges(c: Vector2, state: String, progress: float) -> void:
	var outline := Style.OUTLINE_DEEP
	# Progress bar under the machine while washing.
	if state == "washing":
		var bar := Rect2(c.x - 34.0, c.y + 38.0, 68.0, 7.0)
		Style.gradient_round_rect(self, bar.grow(2.0), 4.5, outline, outline, 4)
		Style.gradient_round_rect(self, bar, 4.0, Color("#3b4468"), Color("#232a4b"), 4)
		var fill := Rect2(bar.position.x + 2.0, bar.position.y + 2.0, (bar.size.x - 4.0) * clampf(progress, 0.0, 1.0), bar.size.y - 4.0)
		if fill.size.x > 1.0:
			Style.gradient_round_rect(self, fill, 2.0, Color("#9fe0ff"), Color("#3f9fd0"), 4)
	if state == "wet":
		# Green check badge.
		var badge := c + Vector2(40.0, -28.0)
		draw_circle(badge, 12.0, outline)
		draw_circle(badge, 9.0, Color("#3fae5a"))
		draw_line(badge + Vector2(-4.0, 0.0), badge + Vector2(-1.0, 4.0), Color("#ffffff"), 3.0, true)
		draw_line(badge + Vector2(-1.0, 4.0), badge + Vector2(5.0, -4.0), Color("#ffffff"), 3.0, true)


# --- dryer bank ------------------------------------------------------------

func _draw_dryers() -> void:
	for i in range(dryers, mini(dryers + 2, DRYER_MAX_SLOTS)):
		_draw_machine_slot(dryer_center(i), Vector2(100.0, 78.0), Color(0.48, 0.32, 0.14), "DRYER %d" % (i + 1))
	for i in dryers:
		var c := dryer_center(i)
		var info: Dictionary = {}
		if i < dryer_states.size():
			info = dryer_states[i]
		var state := str(info.get("state", "empty"))
		var progress := float(info.get("progress", 0.0))
		_draw_dryer(c, state, progress, i)
	# Same overlay pass as the washer bank: keep state gauges/badges visible
	# above every overlapping dryer sprite.
	for i in dryers:
		var info2: Dictionary = {}
		if i < dryer_states.size():
			info2 = dryer_states[i]
		_draw_dryer_badges(dryer_center(i), str(info2.get("state", "empty")), float(info2.get("progress", 0.0)))


func _draw_dryer(c: Vector2, state: String, progress: float, idx: int) -> void:
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, c + Vector2(0.0, 44.0), Vector2(54.0, 10.0), Color(0.10, 0.06, 0.02, 0.26))
	var dryer_art := Art.texture("laundry_dryer")
	if dryer_art != null:
		Art.draw_centered(self, dryer_art, c, 112.0, Color(1, 1, 1, 1) if state != "empty" else Color(0.86, 0.90, 0.94, 1.0))
		return
	var body := Rect2(c.x - 50.0, c.y - 38.0, 100.0, 78.0)
	Style.gradient_round_rect(self, body.grow(3.0), 15.0, outline, outline, 6)
	Style.gradient_round_rect(self, body, 14.0, Color("#fff3df"), Color("#e8c9a0"), 6)
	# Warm orange control strip.
	var panel := Rect2(c.x - 44.0, c.y - 33.0, 88.0, 18.0)
	Style.gradient_round_rect(self, panel, 5.0, Color("#e89a45"), Color("#b96a22"), 4)
	draw_circle(Vector2(panel.position.x + 13.0, panel.position.y + 9.0), 5.0, outline)
	draw_circle(Vector2(panel.position.x + 13.0, panel.position.y + 9.0), 3.4, Color("#fff0bc"))
	for b in 2:
		draw_circle(Vector2(panel.end.x - 14.0 - float(b) * 14.0, panel.position.y + 9.0), 3.0, Color("#fff0bc"))
	# Round glass door.
	var door_c := Vector2(c.x, c.y + 6.0)
	var glass_top := Color("#6f5a48")
	var glass_bottom := Color("#43352a")
	if state == "drying":
		glass_top = Color("#ffd48a")
		glass_bottom = Color("#d98a2e")
	elif state == "dried":
		glass_top = Color("#fff6d8")
		glass_bottom = Color("#e8bd63")
	draw_circle(door_c, 25.0, outline)
	Style.gradient_circle(self, door_c, 21.5, glass_top, glass_bottom)
	draw_arc(door_c, 21.5, 0.2, PI - 0.2, 16, Color(1, 1, 1, 0.38), 2.5, true)
	if state == "drying":
		var ang := -progress * 6.5 + float(idx) * 1.7
		for b in 3:
			var bp := door_c + Vector2(cos(ang + float(b) * 2.1), sin(ang + float(b) * 2.1)) * 10.0
			draw_circle(bp, 4.5, Color(1, 0.95, 0.8, 0.55))
		draw_circle(door_c + Vector2(5.0, -4.0), 4.0, Color("#b8e8ff"))
	elif state == "dried":
		# Ready fluffy bundle badge.
		draw_circle(door_c, 9.0, Color("#ffffff"))
		for layer in 2:
			var r2 := Rect2(door_c.x - 6.5, door_c.y - 4.0 + float(layer) * 4.5, 13.0, 4.0)
			draw_rect(r2, Color("#3f9fe0") if layer == 0 else Color("#7fb8e0"))
	else:
		draw_circle(door_c + Vector2(-7.0, -7.0), 5.0, Color(1, 1, 1, 0.16))


func _draw_dryer_badges(c: Vector2, state: String, progress: float) -> void:
	var outline := Style.OUTLINE_DEEP
	if state == "drying":
		var bar := Rect2(c.x - 38.0, c.y + 44.0, 76.0, 7.0)
		Style.gradient_round_rect(self, bar.grow(2.0), 4.5, outline, outline, 4)
		Style.gradient_round_rect(self, bar, 4.0, Color("#3b4468"), Color("#232a4b"), 4)
		var fill := Rect2(bar.position.x + 2.0, bar.position.y + 2.0, (bar.size.x - 4.0) * clampf(progress, 0.0, 1.0), bar.size.y - 4.0)
		if fill.size.x > 1.0:
			Style.gradient_round_rect(self, fill, 2.0, Color("#ffe08a"), Color("#e29a1c"), 4)
	if state == "dried":
		var badge := c + Vector2(46.0, -34.0)
		draw_circle(badge, 12.0, outline)
		draw_circle(badge, 9.0, Color("#3fae5a"))
		draw_line(badge + Vector2(-4.0, 0.0), badge + Vector2(-1.0, 4.0), Color("#ffffff"), 3.0, true)
		draw_line(badge + Vector2(-1.0, 4.0), badge + Vector2(5.0, -4.0), Color("#ffffff"), 3.0, true)


# --- folding table ---------------------------------------------------------

func _draw_fold_table() -> void:
	var c := FOLD_TABLE_CENTER
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, Vector2(c.x, c.y + 88.0), Vector2(150.0, 22.0), Color(0.12, 0.08, 0.04, 0.26))
	var table_art := Art.texture("laundry_fold_table")
	if table_art != null:
		if fold_ready:
			Style.gradient_round_rect(self, Rect2(c.x - 151.0, c.y - 57.0, 302.0, 104.0), 24.0, Color(0.55, 0.92, 1.0, 0.28), Color(0.35, 0.75, 1.0, 0.16), 8)
		Art.draw_bottom_centered(self, table_art, Vector2(c.x, c.y + 88.0), 190.0)
		return
	# Legs.
	for lx in [-112.0, 96.0]:
		var leg := Rect2(c.x + lx, c.y + 30.0, 18.0, 56.0)
		Style.gradient_round_rect(self, leg.grow(3.0), 6.0, outline, outline, 4)
		Style.gradient_round_rect(self, leg, 6.0, Color("#a9763f"), Color("#724924"), 4)
	# Table top.
	var top := Rect2(c.x - 140.0, c.y - 46.0, 280.0, 82.0)
	if fold_ready:
		Style.gradient_round_rect(self, top.grow(11.0), 24.0, Color(0.55, 0.92, 1.0, 0.28), Color(0.35, 0.75, 1.0, 0.16), 8)
	Style.gradient_round_rect(self, top.grow(4.5), 18.0, outline, outline, 8)
	Style.gradient_round_rect(self, top, 18.0, Color("#e6b77e"), Color("#af7a45"), 8)
	for px in [-90.0, -50.0, -10.0, 36.0, 76.0]:
		draw_line(Vector2(c.x + px, c.y - 38.0), Vector2(c.x + px, c.y + 26.0), Color(0.35, 0.20, 0.08, 0.20), 3.0, true)
	# Two neat folded stacks on the tabletop.
	_draw_folded_stack(Vector2(c.x - 76.0, c.y - 22.0), 1.0)
	_draw_folded_stack(Vector2(c.x + 18.0, c.y - 18.0), 1.05)
	_draw_folded_stack(Vector2(c.x + 88.0, c.y - 20.0), 0.9)
	# Small table tag with a shirt glyph.
	var tag := Rect2(c.x - 28.0, c.y - 16.0, 56.0, 38.0)
	Style.gradient_round_rect(self, tag.grow(3.0), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, tag, 8.0, Color("#fffdf6"), Color("#e7dfd0"), 4)
	var tc := tag.position + Vector2(28.0, 19.0)
	draw_colored_polygon(PackedVector2Array([
		tc + Vector2(-16.0, -8.0), tc + Vector2(-6.0, -12.0), tc + Vector2(0.0, -7.0),
		tc + Vector2(6.0, -12.0), tc + Vector2(16.0, -8.0), tc + Vector2(12.0, 1.0),
		tc + Vector2(8.0, 0.0), tc + Vector2(8.0, 12.0), tc + Vector2(-8.0, 12.0),
		tc + Vector2(-8.0, 0.0), tc + Vector2(-12.0, 1.0),
	]), Color("#4a8fc0"))
	draw_line(tc + Vector2(-10.0, -4.0), tc + Vector2(10.0, -4.0), Color(1, 1, 1, 0.6), 2.5, true)
	# Highlight.
	draw_line(Vector2(c.x - 130.0, c.y - 42.0), Vector2(c.x + 124.0, c.y - 42.0), Color(1, 1, 1, 0.28), 4.0, true)


func _draw_folded_stack(c: Vector2, s: float) -> void:
	var outline := Style.OUTLINE_DEEP
	for layer in 3:
		var w := (62.0 - float(layer) * 4.0) * s
		var rect := Rect2(c.x - w * 0.5, c.y + 16.0 - float(layer) * 13.0 * s, w, 12.0 * s)
		Style.gradient_round_rect(self, rect.grow(2.0), 4.0, outline, outline, 4)
		Style.gradient_round_rect(self, rect, 3.5,
			Color("#ffffff") if layer % 2 == 0 else Color("#d8efff"),
			Color("#a7cbe8") if layer % 2 == 0 else Color("#83b5da"), 4)


# --- service counter -------------------------------------------------------

func _draw_counter() -> void:
	var cx := COUNTER_CENTER.x
	var cy := COUNTER_CENTER.y
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, Vector2(cx, cy - 10.0), Vector2(164.0, 24.0), Color(0.10, 0.08, 0.06, 0.26))
	var counter_art := Art.texture("laundry_counter")
	if counter_art != null:
		Art.draw_bottom_centered(self, counter_art, Vector2(cx, cy - 8.0), 272.0)
		if cashier_hired:
			var cashier_art := Art.texture("laundry_cashier")
			if cashier_art != null:
				Art.draw_bottom_centered(self, cashier_art, Vector2(cx, cy - 92.0), 112.0)
			else:
				_draw_cashier(cx, cy)
		return
	# Back posts.
	for px in [cx - 122.0, cx + 106.0]:
		var post := Rect2(px, cy - 193.0, 16.0, 176.0)
		Style.gradient_round_rect(self, post.grow(3.0), 6.0, outline, outline, 4)
		Style.gradient_round_rect(self, post, 6.0, Color("#fff2dc"), Color("#d3b993"), 4)
	# Teal/cream striped awning with scalloped hem.
	var awning := Rect2(cx - 138.0, cy - 267.0, 276.0, 76.0)
	var stripe := 276.0 / 6.0
	var stripe_cols := [Color("#4aa3d8"), Color("#fffdf6"), Color("#4aa3d8"), Color("#fffdf6"), Color("#4aa3d8"), Color("#fffdf6")]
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
	# Glass display case with folded laundry.
	var case_rect := Rect2(cx - 112.0, cy - 181.0, 224.0, 84.0)
	Style.gradient_round_rect(self, case_rect.grow(3.5), 12.0, outline, outline, 6)
	Style.gradient_round_rect(self, case_rect, 12.0, Color(0.90, 0.97, 1.0, 0.55), Color(0.62, 0.80, 0.90, 0.48), 6)
	Style.outline_round_rect(self, case_rect, 12.0, Color(1, 1, 1, 0.45), 2.5, 6)
	for rx in [cx - 56.0, cx, cx + 56.0]:
		draw_line(Vector2(rx, case_rect.position.y + 5.0), Vector2(rx, case_rect.end.y - 6.0), Color(0.25, 0.35, 0.42, 0.28), 3.0, true)
	# Cashier behind the counter once hired.
	if cashier_hired:
		_draw_cashier(cx, cy)
	# Counter body drawn last so the cashier sits behind it.
	var counter := Rect2(cx - 132.0, cy - 97.0, 264.0, 86.0)
	Style.gradient_round_rect(self, Rect2(counter.position + Vector2(0.0, 8.0), counter.size), 14.0, Color(0.02, 0.02, 0.10, 0.30), Color(0.02, 0.02, 0.10, 0.2), 6)
	Style.gradient_round_rect(self, counter.grow(4.0), 14.0, outline, outline, 6)
	Style.gradient_round_rect(self, counter, 14.0, Color("#d9f0f7"), Color("#8fbdd0"), 6)
	Style.gradient_round_rect(self, Rect2(cx - 124.0, cy - 91.0, 248.0, 20.0), 10.0, Color("#f4fcff"), Color("#b9dce8"), 4)
	Style.fill_ellipse(self, Vector2(cx - 54.0, cy - 81.0), Vector2(50.0, 5.0), Color(1, 1, 1, 0.30))
	for i in 4:
		var lx := cx - 86.0 + float(i) * 58.0
		draw_line(Vector2(lx, cy - 61.0), Vector2(lx, cy - 19.0), Color(0.16, 0.30, 0.38, 0.36), 4.0, true)


func _draw_cashier(cx: float, cy: float) -> void:
	var outline := Style.OUTLINE_DEEP
	var hc := Vector2(cx, cy - 131.0)
	Style.gradient_round_rect(self, Rect2(cx - 27.0, hc.y + 20.0, 54.0, 18.0), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, Rect2(cx - 23.0, hc.y + 22.0, 46.0, 16.0), 7.0, Color("#fffdf6"), Color("#e3d6bd"), 4)
	draw_circle(hc, 22.0, outline)
	Style.gradient_circle(self, hc, 18.0, Color("#ffe2c4"), Color("#f2bd91"))
	var cap := Rect2(hc.x - 17.0, hc.y - 26.0, 34.0, 13.0)
	Style.gradient_round_rect(self, cap.grow(2.5), 5.0, outline, outline, 4)
	Style.gradient_round_rect(self, cap, 5.0, Color("#4aa3d8"), Color("#246a9c"), 4)
	draw_circle(hc + Vector2(-6.0, -1.0), 2.5, outline)
	draw_circle(hc + Vector2(6.0, -1.0), 2.5, outline)
	draw_arc(hc + Vector2(0.0, 4.0), 5.5, 0.25, PI - 0.25, 10, outline, 2.4, true)


# --- purchase pads ---------------------------------------------------------

func _draw_pads() -> void:
	var pad_art := Art.texture("laundry_pad")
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
