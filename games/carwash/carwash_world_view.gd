class_name CarwashWorldView
extends Node2D
## Painted car wash world for the movement prototype: 2.5D cartoon concrete
## lot, queue road with toll booth, up to three wash bays with four stage
## stations (pre-rinse, soap, rinse, polish), unbuilt bay outlines, purchase
## pads and HUD pills. Vehicle/worker/customer sprites are separate Node2D
## views drawn above this world layer.

const Style := preload("res://scripts/ui/arcade_style.gd")

const PLAY_RECT := Rect2(64.0, 388.0, 952.0, 1142.0)
const MONEY_PILL := Rect2(64.0, 288.0, 320.0, 84.0)
const CARS_PILL := Rect2(380.0, 288.0, 296.0, 84.0)
const FACILITY_PILL := Rect2(692.0, 288.0, 324.0, 84.0)
const QUEUE_ROAD_RECT := Rect2(84.0, 494.0, 912.0, 118.0)
const QUEUE_Y := 555.0
const QUEUE_SLOTS := [
	Vector2(300.0, 555.0), Vector2(425.0, 555.0), Vector2(550.0, 555.0),
	Vector2(675.0, 555.0), Vector2(800.0, 555.0), Vector2(925.0, 555.0),
]
const CASHIER_BOOTH_RECT := Rect2(90.0, 492.0, 112.0, 108.0)
const CASHIER_BOOTH_POS := Vector2(146.0, 548.0)
const BAY_Y := [760.0, 1000.0, 1240.0]
const STAGE_X := [250.0, 450.0, 650.0, 850.0]
const STAGE_NAMES := ["PRE-RINSE", "SOAP", "RINSE", "POLISH"]
const STAGE_COLORS := [
	Color("#2f9bd8"), Color("#a95ad8"), Color("#3b7fe0"), Color("#e8a52e"),
]
const BAY_HALF_H := 86.0
const LANE_RECT_X := 112.0
const LANE_RECT_W := 856.0
const PAD_SIZE := Vector2(140.0, 74.0)

var bays := 1
var max_bays := 3
var equipment_level := 0
var queue_capacity := 4
var cashier_hired := false
var bays_info: Array = []
var pads: Array = []
var _pads_sig := ""
var _bays_sig := ""


func configure(p_max_bays: int, p_bays: int, p_equipment: int, p_queue_capacity: int, p_bays_info: Array) -> void:
	max_bays = clampi(p_max_bays, 1, BAY_Y.size())
	bays = clampi(p_bays, 1, max_bays)
	equipment_level = maxi(0, p_equipment)
	queue_capacity = clampi(p_queue_capacity, 1, QUEUE_SLOTS.size())
	bays_info = p_bays_info.duplicate(true)
	_bays_sig = ""
	queue_redraw()


func set_facility(p_bays: int, p_equipment: int, p_queue_capacity: int, p_bays_info: Array) -> void:
	max_bays = maxi(max_bays, p_bays)
	bays = clampi(p_bays, 1, max_bays)
	equipment_level = maxi(0, p_equipment)
	queue_capacity = clampi(p_queue_capacity, 1, QUEUE_SLOTS.size())
	bays_info = p_bays_info.duplicate(true)
	_bays_sig = ""
	queue_redraw()


func set_bays(p_bays_info: Array) -> void:
	var sig := ""
	for info in p_bays_info:
		sig += "%d:%.2f;" % [int(info.get("stage", -1)), float(info.get("progress", 0.0))]
	if sig == _bays_sig:
		return
	_bays_sig = sig
	bays_info = p_bays_info.duplicate(true)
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


func bay_center(i: int) -> Vector2:
	var idx := clampi(i, 0, BAY_Y.size() - 1)
	return Vector2(LANE_RECT_X + LANE_RECT_W * 0.5, float(BAY_Y[idx]))


func station_point(bay: int, stage: int) -> Vector2:
	var bi := clampi(bay, 0, BAY_Y.size() - 1)
	var si := clampi(stage, 0, STAGE_X.size() - 1)
	return Vector2(float(STAGE_X[si]), float(BAY_Y[bi]))


func bay_entry_point(bay: int) -> Vector2:
	return station_point(bay, 0)


func bay_wait_point(bay: int) -> Vector2:
	var bi := clampi(bay, 0, BAY_Y.size() - 1)
	return Vector2(956.0, float(BAY_Y[bi]) + 60.0)


func queue_slot(i: int) -> Vector2:
	return QUEUE_SLOTS[clampi(i, 0, QUEUE_SLOTS.size() - 1)]


func lane_rect(bay: int) -> Rect2:
	var bi := clampi(bay, 0, BAY_Y.size() - 1)
	return Rect2(LANE_RECT_X, float(BAY_Y[bi]) - BAY_HALF_H, LANE_RECT_W, BAY_HALF_H * 2.0)


func _draw() -> void:
	_draw_playfield()
	_draw_queue_road()
	_draw_decor()
	_draw_stage_headers()
	_draw_bays()
	_draw_cashier_booth()
	_draw_pads()
	_draw_stat_pills()


# --- ground ----------------------------------------------------------------

func _draw_playfield() -> void:
	var rect := PLAY_RECT
	var radius := 40.0
	Style.gradient_round_rect(self, Rect2(rect.position + Vector2(0.0, 8.0), rect.size), radius, Color(0.02, 0.02, 0.10, 0.35), Color(0.02, 0.02, 0.10, 0.22), 8)
	Style.gradient_round_rect(self, rect, radius, Color("#e9f1f8"), Color("#adbccd"), 8)
	# Concrete slab seams.
	var tile := 104.0
	var rows := 10
	var cols := 9
	for r in rows:
		var y := rect.position.y + 12.0 + float(r) * tile
		if y > rect.end.y - 12.0:
			break
		draw_line(Vector2(rect.position.x + 12.0, y), Vector2(rect.end.x - 12.0, y), Color(0.25, 0.34, 0.46, 0.11), 2.0)
	for c in cols:
		var x := rect.position.x + 12.0 + float(c) * tile
		if x > rect.end.x - 12.0:
			break
		draw_line(Vector2(x, rect.position.y + 12.0), Vector2(x, rect.end.y - 12.0), Color(0.25, 0.34, 0.46, 0.10), 2.0)
	# Wet sheen patches and puddles.
	Style.fill_ellipse(self, Vector2(320.0, 620.0), Vector2(230.0, 80.0), Color(0.55, 0.82, 1.0, 0.10), 32)
	Style.fill_ellipse(self, Vector2(780.0, 1120.0), Vector2(240.0, 90.0), Color(0.55, 0.82, 1.0, 0.09), 32)
	for pd in [Vector2(170.0, 1368.0), Vector2(880.0, 654.0), Vector2(540.0, 1358.0)]:
		Style.fill_ellipse(self, pd, Vector2(34.0, 11.0), Color(0.42, 0.70, 0.95, 0.20))
		Style.fill_ellipse(self, pd + Vector2(-7.0, -3.0), Vector2(14.0, 4.0), Color(1, 1, 1, 0.28))
	Style.outline_round_rect(self, rect, radius, Style.OUTLINE_DEEP, 6.0, 8)
	Style.outline_round_rect(self, rect.grow(-8.0), radius - 7.0, Color(1, 1, 1, 0.22), 3.0, 8)


func _draw_queue_road() -> void:
	var rc := QUEUE_ROAD_RECT
	Style.gradient_round_rect(self, Rect2(rc.position + Vector2(0.0, 7.0), rc.size), 22.0, Color(0.02, 0.02, 0.10, 0.28), Color(0.02, 0.02, 0.10, 0.16), 8)
	Style.gradient_round_rect(self, rc, 22.0, Color("#485168"), Color("#282e3e"), 8)
	Style.outline_round_rect(self, rc, 22.0, Style.OUTLINE_DEEP, 4.5, 8)
	Style.outline_round_rect(self, rc.grow(-5.0), 18.0, Color(1, 1, 1, 0.14), 2.0, 8)
	# Dashed lane markings.
	var x := 218.0
	while x < 964.0:
		draw_line(Vector2(x, QUEUE_Y), Vector2(x + 34.0, QUEUE_Y), Color("#f3d76a"), 4.0, true)
		x += 62.0
	# Left-pointing chevrons along the entry lane.
	for k in 3:
		var cx := 908.0 - float(k) * 28.0
		draw_polyline(PackedVector2Array([
			Vector2(cx, QUEUE_Y - 12.0), Vector2(cx - 16.0, QUEUE_Y), Vector2(cx, QUEUE_Y + 12.0),
		]), Color(1, 1, 1, 0.30), 4.0, true)
	# Queue slot curb boxes.
	for i in queue_capacity:
		var s := queue_slot(i)
		var box := Rect2(s.x - 62.0, s.y - 42.0, 124.0, 84.0)
		Style.outline_round_rect(self, box, 16.0, Color(1, 1, 1, 0.20), 2.5, 6)
		draw_line(Vector2(box.position.x + 10.0, box.end.y + 4.0), Vector2(box.end.x - 10.0, box.end.y + 4.0), Color("#7fe0ff"), 3.0, true)


func _draw_decor() -> void:
	# Exit arches with brush rollers at the right side of each built bay.
	for i in bays:
		var y := float(BAY_Y[clampi(i, 0, BAY_Y.size() - 1)])
		var ax := 936.0
		draw_line(Vector2(ax, y - 86.0), Vector2(ax, y + 86.0), Style.OUTLINE_DEEP, 12.0, true)
		draw_line(Vector2(ax, y - 86.0), Vector2(ax, y + 86.0), Color("#54a7e8"), 7.0, true)
		for by in [-54.0, 54.0]:
			var bc := Vector2(ax - 12.0, y + by)
			draw_circle(bc, 20.0, Style.OUTLINE_DEEP)
			Style.gradient_circle(self, bc, 16.0, Color("#63c8ff"), Color("#2477c4"))
			draw_circle(bc + Vector2(-4.0, -4.0), 5.0, Color(1, 1, 1, 0.35))
	# Bubbles drifting near the drain corners.
	for b in [Vector2(128.0, 1350.0), Vector2(150.0, 1376.0), Vector2(930.0, 1360.0), Vector2(956.0, 1336.0)]:
		draw_circle(b, 8.0, Color(1, 1, 1, 0.55))
		draw_arc(b, 8.0, 0.0, TAU, 16, Color(0.4, 0.75, 1.0, 0.55), 2.0, true)
	# Bucket and sponge near the bottom-left curb.
	var bucket := Rect2(108.0, 1380.0, 44.0, 34.0)
	Style.gradient_round_rect(self, bucket.grow(3.0), 8.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, bucket, 8.0, Color("#53b8e8"), Color("#2477b8"), 4)
	Style.fill_ellipse(self, Vector2(130.0, 1384.0), Vector2(18.0, 6.0), Color("#bfeaff"))
	draw_arc(Vector2(130.0, 1376.0), 16.0, PI, TAU, 12, Style.OUTLINE_DEEP, 3.0, true)


func _draw_stage_headers() -> void:
	for s in STAGE_X.size():
		var center := Vector2(float(STAGE_X[s]), 646.0)
		var plate := Rect2(center.x - 78.0, center.y - 17.0, 156.0, 34.0)
		Style.gradient_round_rect(self, Rect2(plate.position + Vector2(0.0, 4.0), plate.size), 10.0, Color(0.02, 0.02, 0.10, 0.28), Color(0.02, 0.02, 0.10, 0.16), 6)
		Style.gradient_round_rect(self, plate, 10.0, STAGE_COLORS[s].lightened(0.12), STAGE_COLORS[s].darkened(0.20), 6)
		Style.outline_round_rect(self, plate, 10.0, Style.OUTLINE_DEEP, 3.5, 6)
		_text_centered(str(STAGE_NAMES[s]), center + Vector2(0.0, 6.0), 17, Color("#ffffff"))


func _draw_bays() -> void:
	for i in max_bays:
		var y := float(BAY_Y[clampi(i, 0, BAY_Y.size() - 1)])
		if i >= bays:
			_draw_unbuilt_bay(i, y)
			continue
		var info: Dictionary = bays_info[i] if i < bays_info.size() else {"stage": -1, "progress": 0.0}
		_draw_bay(i, y, int(info.get("stage", -1)), float(info.get("progress", 0.0)))


func _draw_unbuilt_bay(idx: int, y: float) -> void:
	var rect := Rect2(LANE_RECT_X, y - BAY_HALF_H, LANE_RECT_W, BAY_HALF_H * 2.0)
	Style.gradient_round_rect(self, rect, 24.0, Color(0.28, 0.34, 0.44, 0.08), Color(0.18, 0.24, 0.34, 0.06), 8)
	Style.outline_round_rect(self, rect, 24.0, Color(0.24, 0.31, 0.42, 0.38), 3.5, 8)
	# Dashed center line.
	var x := rect.position.x + 46.0
	while x < rect.end.x - 40.0:
		draw_line(Vector2(x, y), Vector2(x + 28.0, y), Color(0.24, 0.31, 0.42, 0.28), 4.0, true)
		x += 58.0
	var c := Vector2(LANE_RECT_X + LANE_RECT_W * 0.5, y - 4.0)
	draw_circle(c + Vector2(0.0, -18.0), 20.0, Color(0.24, 0.31, 0.42, 0.30))
	draw_line(c + Vector2(-10.0, -18.0), c + Vector2(10.0, -18.0), Color(1, 1, 1, 0.55), 4.0, true)
	draw_line(c + Vector2(0.0, -28.0), c + Vector2(0.0, -8.0), Color(1, 1, 1, 0.55), 4.0, true)
	_text_centered("BAY %d" % (idx + 1), c + Vector2(0.0, 24.0), 22, Color(0.18, 0.24, 0.34, 0.55))


func _draw_bay(idx: int, y: float, active_stage: int, progress: float) -> void:
	var rect := Rect2(LANE_RECT_X, y - BAY_HALF_H, LANE_RECT_W, BAY_HALF_H * 2.0)
	Style.gradient_round_rect(self, Rect2(rect.position + Vector2(0.0, 7.0), rect.size), 24.0, Color(0.02, 0.02, 0.10, 0.26), Color(0.02, 0.02, 0.10, 0.16), 8)
	Style.gradient_round_rect(self, rect, 24.0, Color("#dff1fb"), Color("#9dbbd1"), 8)
	Style.outline_round_rect(self, rect, 24.0, Style.OUTLINE_DEEP, 4.5, 8)
	Style.outline_round_rect(self, rect.grow(-6.0), 19.0, Color(1, 1, 1, 0.32), 2.0, 8)
	# Wet lane surface stripe.
	Style.gradient_round_rect(self, Rect2(rect.position.x + 12.0, y - 44.0, rect.size.x - 24.0, 88.0), 18.0, Color(0.35, 0.62, 0.82, 0.13), Color(0.20, 0.45, 0.68, 0.16), 8)
	# Drain grates along the bottom edge.
	for gx in range(int(rect.position.x + 60.0), int(rect.end.x - 70.0), 110):
		var grate := Rect2(float(gx), y + 63.0, 52.0, 12.0)
		Style.gradient_round_rect(self, grate.grow(1.5), 4.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, grate, 4.0, Color("#4a5a6e"), Color("#2c3747"), 4)
		for sl in 4:
			var sx := grate.position.x + 7.0 + float(sl) * 10.0
			draw_line(Vector2(sx, grate.position.y + 2.5), Vector2(sx, grate.end.y - 2.5), Color("#a9d8f0"), 2.0, true)
	# Floor direction chevrons between stations (cars travel left to right).
	for k in 3:
		var cx := 350.0 + float(k) * 200.0
		draw_polyline(PackedVector2Array([
			Vector2(cx - 10.0, y - 10.0), Vector2(cx + 4.0, y), Vector2(cx - 10.0, y + 10.0),
		]), Color(1, 1, 1, 0.32), 4.0, true)
	# Bay number plate.
	var plate := Rect2(rect.position.x + 16.0, y - BAY_HALF_H + 12.0, 42.0, 30.0)
	Style.gradient_round_rect(self, plate.grow(2.5), 8.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, plate, 8.0, Color("#3f86d8"), Color("#25589e"), 4)
	_text_centered(str(idx + 1), Vector2(plate.position.x + 21.0, plate.position.y + 21.0), 19, Color("#ffffff"))
	# Stations.
	for s in STAGE_X.size():
		var c := station_point(idx, s)
		var active := s == active_stage
		var box := Rect2(c.x - 56.0, c.y - 42.0, 112.0, 84.0)
		var base: Color = STAGE_COLORS[s]
		if active:
			Style.outline_round_rect(self, box.grow(9.0), 22.0, Color(1.0, 0.95, 0.55, 0.55), 7.0, 8)
		Style.gradient_round_rect(self, box.grow(2.5), 18.0, Color(0.02, 0.02, 0.10, 0.30), Color(0.02, 0.02, 0.10, 0.16), 8)
		Style.gradient_round_rect(self, box, 16.0, base.lightened(0.24) if active else base.lightened(0.08), base.darkened(0.12) if active else base.darkened(0.28), 8)
		Style.outline_round_rect(self, box, 16.0, Style.OUTLINE_DEEP, 3.5, 8)
		if active:
			Style.outline_round_rect(self, box.grow(-5.0), 12.0, Color(1, 1, 1, 0.65), 3.0, 8)
		_draw_stage_icon(s, c + Vector2(0.0, -4.0), Color(1, 1, 1, 0.92))
	# Progress bar under the active car / bay.
	if active_stage >= 0:
		var bar := Rect2(rect.position.x + rect.size.x * 0.5 - 130.0, y + 54.0, 260.0, 14.0)
		Style.gradient_round_rect(self, bar.grow(2.5), 7.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, bar, 7.0, Color("#31455f"), Color("#1f2d42"), 4)
		var fill_w := maxf(0.0, (bar.size.x - 4.0) * clampf(progress, 0.0, 1.0))
		if fill_w > 1.0:
			Style.gradient_round_rect(self, Rect2(bar.position.x + 2.0, bar.position.y + 2.0, fill_w, bar.size.y - 4.0), 5.0, Color("#9ff3ff"), Color("#36b3e8"), 4)


func _draw_stage_icon(stage: int, c: Vector2, col: Color) -> void:
	match stage:
		0, 2:
			# Water drop.
			var drop := PackedVector2Array([
				c + Vector2(0.0, -18.0), c + Vector2(13.0, 2.0), c + Vector2(8.0, 14.0),
				c + Vector2(-8.0, 14.0), c + Vector2(-13.0, 2.0),
			])
			draw_colored_polygon(drop, col)
			Style.fill_ellipse(self, c + Vector2(-4.0, 4.0), Vector2(3.0, 5.0), Color(1, 1, 1, 0.45))
		1:
			# Soap bubbles.
			draw_circle(c + Vector2(-8.0, 2.0), 11.0, Color(1, 1, 1, 0.85))
			draw_arc(c + Vector2(-8.0, 2.0), 11.0, 0.0, TAU, 20, col, 2.4, true)
			draw_circle(c + Vector2(11.0, -7.0), 7.0, Color(1, 1, 1, 0.78))
			draw_circle(c + Vector2(10.0, 12.0), 5.0, Color(1, 1, 1, 0.70))
		3:
			# Sparkle star.
			var star := PackedVector2Array([
				c + Vector2(0.0, -18.0), c + Vector2(4.5, -4.5), c + Vector2(18.0, 0.0),
				c + Vector2(4.5, 4.5), c + Vector2(0.0, 18.0), c + Vector2(-4.5, 4.5),
				c + Vector2(-18.0, 0.0), c + Vector2(-4.5, -4.5),
			])
			draw_colored_polygon(star, col)
			draw_circle(c, 4.0, Color(1, 1, 1, 0.85))


func _draw_cashier_booth() -> void:
	var outline := Style.OUTLINE_DEEP
	var r := CASHIER_BOOTH_RECT
	Style.fill_ellipse(self, Vector2(r.position.x + r.size.x * 0.5, r.end.y + 6.0), Vector2(r.size.x * 0.5, 12.0), Color(0.02, 0.02, 0.10, 0.24))
	# Booth body.
	Style.gradient_round_rect(self, r.grow(3.5), 14.0, outline, outline, 6)
	Style.gradient_round_rect(self, r, 14.0, Color("#3a8fd6"), Color("#1f5a96"), 6)
	# Roof canopy stripe.
	var roof := Rect2(r.position.x - 8.0, r.position.y - 10.0, r.size.x + 16.0, 26.0)
	Style.gradient_round_rect(self, roof.grow(3.0), 10.0, outline, outline, 6)
	Style.gradient_round_rect(self, roof, 10.0, Color("#fff4d6"), Color("#e4b84a"), 6)
	Style.outline_round_rect(self, roof, 10.0, outline, 3.5, 6)
	# Counter window.
	var win := Rect2(r.position.x + 12.0, r.position.y + 26.0, r.size.x - 24.0, 46.0)
	Style.gradient_round_rect(self, win.grow(3.0), 10.0, outline, outline, 4)
	Style.gradient_round_rect(self, win, 8.0, Color("#bfeaff"), Color("#78bfe8"), 4)
	draw_line(Vector2(win.position.x + 4.0, win.position.y + 22.0), Vector2(win.end.x - 4.0, win.position.y + 22.0), Color(1, 1, 1, 0.55), 3.0, true)
	# Counter ledge.
	var ledge := Rect2(r.position.x - 4.0, r.end.y - 30.0, r.size.x + 8.0, 16.0)
	Style.gradient_round_rect(self, ledge.grow(2.5), 7.0, outline, outline, 4)
	Style.gradient_round_rect(self, ledge, 7.0, Color("#d9a95e"), Color("#9d6a2b"), 4)
	# Coin sign plate.
	var sign := Rect2(r.end.x - 42.0, r.position.y + 2.0, 34.0, 24.0)
	Style.gradient_round_rect(self, sign.grow(2.0), 6.0, outline, outline, 4)
	Style.gradient_round_rect(self, sign, 6.0, Color("#ffe27a"), Color("#e8a318"), 4)
	draw_circle(Vector2(sign.position.x + 17.0, sign.position.y + 12.0), 7.0, Color("#b8780d"))
	if cashier_hired:
		# Little register lamp when the cashier is on duty.
		draw_circle(Vector2(r.position.x + 16.0, r.position.y + 10.0), 5.0, Color("#7dff9e"))
	else:
		draw_circle(Vector2(r.position.x + 16.0, r.position.y + 10.0), 5.0, Color(1, 1, 1, 0.25))
	_text_centered("PAY", Vector2(r.position.x + 12.0, r.end.y - 6.0), 13, Color("#fff8dd"))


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


# --- HUD stat pills --------------------------------------------------------

func _draw_stat_pills() -> void:
	for pill in [MONEY_PILL, CARS_PILL, FACILITY_PILL]:
		var rect: Rect2 = pill
		Style.glossy_pill(self, rect, rect.size.y * 0.5, Color("#2d376c"), Color("#1c234e"), Color("#6273b0"), 0.10)

	# Coin icon.
	var cc := Vector2(MONEY_PILL.position.x + 48.0, MONEY_PILL.position.y + 42.0)
	draw_circle(cc, 29.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, cc, 24.0, Color("#ffe27a"), Color("#e8a318"))
	draw_arc(cc, 15.0, 0.0, TAU, 24, Color("#b8780d"), 4.0, true)
	Style.fill_ellipse(self, cc + Vector2(-7.0, -8.0), Vector2(7.0, 5.0), Color(1, 1, 1, 0.6))

	# Mini car icon.
	var car_c := Vector2(CARS_PILL.position.x + 50.0, CARS_PILL.position.y + 44.0)
	var car_body := Rect2(car_c.x - 26.0, car_c.y - 8.0, 52.0, 20.0)
	Style.gradient_round_rect(self, car_body.grow(3.0), 8.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, car_body, 7.0, Color("#58b6ff"), Color("#256fc8"), 4)
	var car_cabin := PackedVector2Array([
		car_c + Vector2(-14.0, -8.0), car_c + Vector2(-8.0, -22.0),
		car_c + Vector2(10.0, -22.0), car_c + Vector2(18.0, -8.0),
	])
	draw_colored_polygon(car_cabin, Color("#9fe2ff"))
	draw_polyline(PackedVector2Array([car_cabin[0], car_cabin[1], car_cabin[2], car_cabin[3], car_cabin[0]]), Style.OUTLINE_DEEP, 2.5, true)
	for wx in [-15.0, 15.0]:
		draw_circle(car_c + Vector2(wx, 12.0), 6.5, Style.OUTLINE_DEEP)
		draw_circle(car_c + Vector2(wx, 12.0), 3.8, Color("#d7e1ef"))

	# Facility icon: droplet + gear-ish bubble.
	var fc := Vector2(FACILITY_PILL.position.x + 48.0, FACILITY_PILL.position.y + 42.0)
	var drop := PackedVector2Array([
		fc + Vector2(0.0, -26.0), fc + Vector2(19.0, 2.0), fc + Vector2(12.0, 21.0),
		fc + Vector2(-12.0, 21.0), fc + Vector2(-19.0, 2.0),
	])
	draw_colored_polygon(drop, Style.OUTLINE_DEEP)
	var drop_in := PackedVector2Array([
		fc + Vector2(0.0, -20.0), fc + Vector2(14.0, 2.0), fc + Vector2(8.0, 15.0),
		fc + Vector2(-8.0, 15.0), fc + Vector2(-14.0, 2.0),
	])
	draw_colored_polygon(drop_in, Color("#5fc7f5"))
	Style.fill_ellipse(self, fc + Vector2(-6.0, 2.0), Vector2(4.0, 8.0), Color(1, 1, 1, 0.42))

	# Sparkle accent.
	var sp := Vector2(FACILITY_PILL.position.x + 34.0, FACILITY_PILL.position.y + 26.0)
	draw_line(sp + Vector2(-7.0, 0.0), sp + Vector2(7.0, 0.0), Color("#fff6b8"), 3.0, true)
	draw_line(sp + Vector2(0.0, -7.0), sp + Vector2(0.0, 7.0), Color("#fff6b8"), 3.0, true)


func _text_centered(text: String, baseline_center: Vector2, font_size: int, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := Vector2(baseline_center.x - width * 0.5, baseline_center.y)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0.03, 0.05, 0.14, 0.75))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
