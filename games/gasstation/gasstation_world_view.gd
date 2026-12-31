class_name GasstationWorldView
extends Node2D
## Painted gas station world for the movement prototype: 2.5D cartoon lot with
## an incoming queue road, a convenience kiosk, a tanker fuel truck with a tank
## gauge, up to four fuel pump islands (unbuilt slots appear as outlines), the
## per-pump tank-fill progress bars, purchase pads and HUD stat pills. Car and
## worker sprites are separate Node2D views drawn above this world layer.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/gasstation/gasstation_art.gd")

const PLAY_RECT := Rect2(64.0, 388.0, 952.0, 1142.0)
const QUEUE_ROAD_RECT := Rect2(84.0, 482.0, 912.0, 112.0)
const QUEUE_Y := 538.0
const QUEUE_SLOTS := [
	Vector2(240.0, 538.0), Vector2(376.0, 538.0), Vector2(512.0, 538.0),
	Vector2(648.0, 538.0), Vector2(784.0, 538.0), Vector2(920.0, 538.0),
]
const KIOSK_RECT := Rect2(86.0, 628.0, 180.0, 120.0)
const KIOSK_POINT := Vector2(176.0, 724.0)
const TANKER_RECT := Rect2(812.0, 622.0, 172.0, 124.0)
const TANKER_POINT := Vector2(898.0, 722.0)
const APRON_RECT := Rect2(112.0, 786.0, 856.0, 548.0)
const PUMP_POSITIONS := [
	Vector2(280.0, 880.0), Vector2(780.0, 880.0),
	Vector2(280.0, 1150.0), Vector2(780.0, 1150.0),
]
const PUMP_CAR_OFFSET := Vector2(38.0, 36.0)
const PAD_SIZE := Vector2(140.0, 74.0)

var max_pumps := 2
var total_max_pumps := 2
var pumps := 1
var canopy_level := 0
var queue_capacity := 4
var pump_info: Array = []
var pads: Array = []
var fuel_level := 10
var fuel_capacity := 20
var cashier_hired := false
var supplier_hired := false
var _pads_sig := ""
var _pumps_sig := ""
var _fuel_sig := ""


func configure(p_max_pumps: int, p_pumps: int, p_canopy: int, p_queue_capacity: int, p_pump_info: Array, p_total_max_pumps: int = -1) -> void:
	max_pumps = clampi(p_max_pumps, 1, PUMP_POSITIONS.size())
	total_max_pumps = clampi(p_total_max_pumps if p_total_max_pumps > 0 else max_pumps, max_pumps, PUMP_POSITIONS.size())
	pumps = clampi(p_pumps, 1, max_pumps)
	canopy_level = maxi(0, p_canopy)
	queue_capacity = clampi(p_queue_capacity, 1, QUEUE_SLOTS.size())
	pump_info = p_pump_info.duplicate(true)
	_pumps_sig = ""
	queue_redraw()


func set_facility(p_max_pumps: int, p_pumps: int, p_canopy: int, p_queue_capacity: int, p_pump_info: Array, p_total_max_pumps: int = -1) -> void:
	max_pumps = clampi(p_max_pumps, 1, PUMP_POSITIONS.size())
	total_max_pumps = clampi(p_total_max_pumps if p_total_max_pumps > 0 else max_pumps, max_pumps, PUMP_POSITIONS.size())
	pumps = clampi(p_pumps, 1, max_pumps)
	canopy_level = maxi(0, p_canopy)
	queue_capacity = clampi(p_queue_capacity, 1, QUEUE_SLOTS.size())
	pump_info = p_pump_info.duplicate(true)
	_pumps_sig = ""
	queue_redraw()


## Unbuilt pump expansion slots still shown as reserved footprints.
func reserved_pump_count() -> int:
	return maxi(0, total_max_pumps - pumps)


func set_pumps(p_pump_info: Array) -> void:
	var sig := ""
	for info in p_pump_info:
		sig += "%d:%.2f;" % [int(info.get("state", -1)), float(info.get("progress", 0.0))]
	if sig == _pumps_sig:
		return
	_pumps_sig = sig
	pump_info = p_pump_info.duplicate(true)
	queue_redraw()


func set_fuel(p_level: int, p_capacity: int) -> void:
	var sig := "%d/%d" % [p_level, p_capacity]
	if sig == _fuel_sig:
		return
	_fuel_sig = sig
	fuel_level = p_level
	fuel_capacity = maxi(1, p_capacity)
	queue_redraw()


func set_cashier(value: bool) -> void:
	if cashier_hired == value:
		return
	cashier_hired = value
	queue_redraw()


func set_supplier(value: bool) -> void:
	if supplier_hired == value:
		return
	supplier_hired = value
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


func pump_center(i: int) -> Vector2:
	var idx := clampi(i, 0, PUMP_POSITIONS.size() - 1)
	return PUMP_POSITIONS[idx]


func pump_car_point(i: int) -> Vector2:
	return pump_center(i) + PUMP_CAR_OFFSET


func queue_slot(i: int) -> Vector2:
	return QUEUE_SLOTS[clampi(i, 0, QUEUE_SLOTS.size() - 1)]


func _draw() -> void:
	_draw_playfield()
	_draw_queue_road()
	_draw_decor()
	_draw_kiosk()
	_draw_tanker()
	_draw_pumps()
	_draw_pads()


# --- ground ----------------------------------------------------------------

func _draw_playfield() -> void:
	var rect := PLAY_RECT
	var radius := 40.0
	# Overscan the concrete past the playfield so the camera can include the
	# player's full sprite near the edges without showing empty space.
	var slab := rect.grow(80.0)
	Style.gradient_round_rect(self, Rect2(slab.position + Vector2(0.0, 8.0), slab.size), radius + 16.0, Color(0.02, 0.02, 0.10, 0.35), Color(0.02, 0.02, 0.10, 0.22), 8)
	Style.gradient_round_rect(self, slab, radius + 16.0, Color("#e9edf0"), Color("#adbac7"), 8)
	# Concrete slab seams.
	var tile := 104.0
	for r in 10:
		var y := rect.position.y + 12.0 + float(r) * tile
		if y > rect.end.y - 12.0:
			break
		draw_line(Vector2(rect.position.x + 12.0, y), Vector2(rect.end.x - 12.0, y), Color(0.25, 0.34, 0.46, 0.11), 2.0)
	for c in 9:
		var x := rect.position.x + 12.0 + float(c) * tile
		if x > rect.end.x - 12.0:
			break
		draw_line(Vector2(x, rect.position.y + 12.0), Vector2(x, rect.end.y - 12.0), Color(0.25, 0.34, 0.46, 0.10), 2.0)
	# Oil / fuel sheen spots around the apron.
	for pd in [Vector2(146.0, 1362.0), Vector2(932.0, 1330.0), Vector2(520.0, 1196.0)]:
		Style.fill_ellipse(self, pd, Vector2(30.0, 10.0), Color(0.30, 0.38, 0.50, 0.16))
		Style.fill_ellipse(self, pd + Vector2(-6.0, -3.0), Vector2(12.0, 3.5), Color(1, 1, 1, 0.22))
	# Fueling apron.
	var apron := APRON_RECT
	Style.gradient_round_rect(self, Rect2(apron.position + Vector2(0.0, 7.0), apron.size), 30.0, Color(0.02, 0.02, 0.10, 0.26), Color(0.02, 0.02, 0.10, 0.16), 8)
	Style.gradient_round_rect(self, apron, 30.0, Color("#4c566e"), Color("#2a3247"), 8)
	Style.outline_round_rect(self, apron, 30.0, Style.OUTLINE_DEEP, 4.5, 8)
	Style.outline_round_rect(self, apron.grow(-6.0), 25.0, Color(1, 1, 1, 0.16), 2.5, 8)
	# Yellow pump bay lane lines.
	for i in PUMP_POSITIONS.size():
		var c: Vector2 = PUMP_POSITIONS[i]
		var lane := Rect2(c.x - 124.0, c.y - 108.0, 248.0, 242.0)
		Style.outline_round_rect(self, lane, 26.0, Color(0.98, 0.83, 0.35, 0.28 if i < pumps else 0.10), 4.0, 8)
		for corner in [Vector2(lane.position.x, lane.position.y), Vector2(lane.end.x, lane.position.y), Vector2(lane.position.x, lane.end.y), Vector2(lane.end.x, lane.end.y)]:
			Style.fill_ellipse(self, corner, Vector2(10.0, 6.0), Color(1, 0.86, 0.36, 0.32))
	# Drive-in arrows from the queue road down into the apron.
	for k in 3:
		var ay := 610.0 + float(k) * 28.0
		draw_polyline(PackedVector2Array([
			Vector2(508.0, ay - 8.0), Vector2(540.0, ay + 6.0), Vector2(572.0, ay - 8.0),
		]), Color(0.24, 0.31, 0.43, 0.35), 4.0, true)
	Style.outline_round_rect(self, slab, radius + 16.0, Style.OUTLINE_DEEP, 6.0, 8)
	Style.outline_round_rect(self, slab.grow(-8.0), radius + 9.0, Color(1, 1, 1, 0.22), 3.0, 8)


func _draw_queue_road() -> void:
	var rc := QUEUE_ROAD_RECT
	Style.gradient_round_rect(self, Rect2(rc.position + Vector2(0.0, 7.0), rc.size), 22.0, Color(0.02, 0.02, 0.10, 0.28), Color(0.02, 0.02, 0.10, 0.16), 8)
	Style.gradient_round_rect(self, rc, 22.0, Color("#485168"), Color("#282e3e"), 8)
	Style.outline_round_rect(self, rc, 22.0, Style.OUTLINE_DEEP, 4.5, 8)
	Style.outline_round_rect(self, rc.grow(-5.0), 18.0, Color(1, 1, 1, 0.14), 2.0, 8)
	# Dashed lane markings.
	var x := 166.0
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
		var box := Rect2(s.x - 60.0, s.y - 42.0, 120.0, 84.0)
		Style.outline_round_rect(self, box, 16.0, Color(1, 1, 1, 0.20), 2.5, 6)
		draw_line(Vector2(box.position.x + 10.0, box.end.y + 4.0), Vector2(box.end.x - 10.0, box.end.y + 4.0), Color("#ffd45e"), 3.0, true)


func _draw_decor() -> void:
	# Price totem at the top-left and a 24/7 sign at the top-right.
	var totem := Rect2(96.0, 400.0, 176.0, 62.0)
	Style.gradient_round_rect(self, Rect2(totem.position + Vector2(0.0, 4.0), totem.size), 12.0, Color(0.02, 0.02, 0.10, 0.24), Color(0.02, 0.02, 0.10, 0.14), 6)
	Style.gradient_round_rect(self, totem, 12.0, Color("#fff4d6"), Color("#e4c07a"), 6)
	Style.outline_round_rect(self, totem, 12.0, Style.OUTLINE_DEEP, 3.5, 6)
	Style.gradient_round_rect(self, Rect2(totem.position.x + 10.0, totem.position.y + 10.0, 56.0, 42.0), 8.0, Color("#e2534b"), Color("#a82f3a"), 4)
	_text_centered("GAS", Vector2(totem.position.x + 38.0, totem.position.y + 39.0), 18, Color("#fff8dd"))
	_text_centered("10", Vector2(totem.position.x + 116.0, totem.position.y + 42.0), 30, Color("#2b3455"))
	var tag := Rect2(806.0, 404.0, 164.0, 54.0)
	Style.gradient_round_rect(self, tag, 12.0, Color("#3d74c7"), Color("#234b8d"), 6)
	Style.outline_round_rect(self, tag, 12.0, Style.OUTLINE_DEEP, 3.5, 6)
	_text_centered("24/7 FUEL", Vector2(tag.position.x + 82.0, tag.position.y + 35.0), 21, Color("#fff8dd"))
	# Traffic cones near the apron corners.
	for cc in [Vector2(126.0, 1344.0), Vector2(954.0, 1344.0)]:
		_draw_cone(cc)
	# Broom / bucket detail by the kiosk.
	var bucket := Rect2(268.0, 704.0, 36.0, 30.0)
	Style.gradient_round_rect(self, bucket.grow(3.0), 8.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, bucket, 8.0, Color("#f0b64a"), Color("#b0741c"), 4)
	Style.fill_ellipse(self, Vector2(286.0, 706.0), Vector2(14.0, 5.0), Color("#ffe9a8"))


func _draw_cone(c: Vector2) -> void:
	Style.fill_ellipse(self, c + Vector2(0.0, 14.0), Vector2(16.0, 6.0), Color(0.02, 0.02, 0.10, 0.22))
	var cone := PackedVector2Array([
		c + Vector2(0.0, -24.0), c + Vector2(13.0, 14.0), c + Vector2(-13.0, 14.0),
	])
	draw_colored_polygon(cone, Color("#f07a36"))
	draw_polyline(PackedVector2Array([cone[0], cone[1], cone[2], cone[0]]), Style.OUTLINE_DEEP, 3.5, true)
	draw_line(c + Vector2(-7.0, -4.0), c + Vector2(7.0, -4.0), Color("#fff3dd"), 5.0, true)
	draw_line(c + Vector2(-10.0, 5.0), c + Vector2(10.0, 5.0), Color("#fff3dd"), 5.0, true)
	var base := Rect2(c.x - 18.0, c.y + 10.0, 36.0, 10.0)
	Style.gradient_round_rect(self, base, 5.0, Color("#f07a36"), Color("#b34d1a"), 4)
	Style.outline_round_rect(self, base, 5.0, Style.OUTLINE_DEEP, 2.5, 4)


# --- kiosk -----------------------------------------------------------------

func _draw_kiosk() -> void:
	var outline := Style.OUTLINE_DEEP
	var r := KIOSK_RECT
	Style.fill_ellipse(self, Vector2(r.position.x + r.size.x * 0.5, r.end.y + 6.0), Vector2(r.size.x * 0.5, 12.0), Color(0.02, 0.02, 0.10, 0.24))
	var kiosk_art := Art.texture("gas_kiosk")
	if kiosk_art != null:
		Art.draw_bottom_centered(self, kiosk_art, Vector2(r.position.x + r.size.x * 0.5, r.end.y + 4.0), 160.0)
		_draw_kiosk_lamp(Vector2(r.position.x + r.size.x - 50.0, r.position.y + 22.0))
		return
	# Building body.
	Style.gradient_round_rect(self, r.grow(3.5), 14.0, outline, outline, 6)
	Style.gradient_round_rect(self, r, 14.0, Color("#fff4dc"), Color("#e3c89a"), 6)
	# Red awning roof with stripes.
	var roof := Rect2(r.position.x - 8.0, r.position.y - 14.0, r.size.x + 16.0, 30.0)
	Style.gradient_round_rect(self, roof.grow(3.0), 10.0, outline, outline, 6)
	Style.gradient_round_rect(self, roof, 10.0, Color("#ef6a5a"), Color("#b3333d"), 6)
	for i in 5:
		var sx := roof.position.x + 18.0 + float(i) * 34.0
		draw_line(Vector2(sx, roof.position.y + 4.0), Vector2(sx, roof.end.y - 4.0), Color(1, 1, 1, 0.42), 7.0, true)
	Style.outline_round_rect(self, roof, 10.0, outline, 3.2, 6)
	# Sign plate.
	var sign := Rect2(r.position.x + 42.0, r.position.y + 18.0, r.size.x - 84.0, 26.0)
	Style.gradient_round_rect(self, sign, 8.0, Color("#2d376c"), Color("#1c234e"), 4)
	Style.outline_round_rect(self, sign, 8.0, outline, 2.8, 4)
	_text_centered("SHOP", Vector2(sign.position.x + sign.size.x * 0.5, sign.position.y + 19.0), 17, Color("#ffe6a0"))
	# Counter window with snack shelves.
	var win := Rect2(r.position.x + 12.0, r.position.y + 50.0, r.size.x - 24.0, 46.0)
	Style.gradient_round_rect(self, win.grow(3.0), 9.0, outline, outline, 4)
	Style.gradient_round_rect(self, win, 9.0, Color("#c9edf7"), Color("#79b9de"), 4)
	for i in 4:
		var sx2 := win.position.x + 10.0 + float(i) * 24.0
		var col: Color = [Color("#ef6a5a"), Color("#f5b83d"), Color("#5cc98a"), Color("#8b6fd6")][i]
		Style.gradient_round_rect(self, Rect2(sx2, win.position.y + 22.0, 17.0, 20.0), 4.0, col.lightened(0.15), col.darkened(0.2), 4)
		draw_circle(Vector2(sx2 + 8.5, win.position.y + 16.0), 5.0, col.lightened(0.3))
	draw_line(Vector2(win.position.x + 4.0, win.position.y + 18.0), Vector2(win.end.x - 4.0, win.position.y + 18.0), Color(1, 1, 1, 0.5), 3.0, true)
	# Counter ledge.
	var ledge := Rect2(r.position.x - 4.0, r.end.y - 26.0, r.size.x + 8.0, 15.0)
	Style.gradient_round_rect(self, ledge.grow(2.5), 7.0, outline, outline, 4)
	Style.gradient_round_rect(self, ledge, 7.0, Color("#d9a95e"), Color("#9d6a2b"), 4)
	# Register lamp showing whether the cashier is hired.
	_draw_kiosk_lamp(Vector2(r.end.x - 18.0, r.position.y + 8.0))
	_text_centered("PAY", Vector2(r.position.x + 30.0, r.end.y + 2.0), 14, Color("#fff8dd"))


func _draw_kiosk_lamp(at: Vector2) -> void:
	draw_circle(at, 6.5, Style.OUTLINE_DEEP)
	draw_circle(at, 4.5, Color("#7dff9e") if cashier_hired else Color("#b9c4d6"))


# --- tanker ----------------------------------------------------------------

func _draw_tanker() -> void:
	var outline := Style.OUTLINE_DEEP
	var r := TANKER_RECT
	var tank := Rect2(r.position.x + 52.0, r.position.y + 14.0, 114.0, 66.0)
	Style.fill_ellipse(self, Vector2(r.position.x + r.size.x * 0.5, r.end.y + 4.0), Vector2(r.size.x * 0.48, 12.0), Color(0.02, 0.02, 0.10, 0.24))
	var tanker_art := Art.texture("gas_tanker")
	if tanker_art != null:
		Art.draw_bottom_centered(self, tanker_art, Vector2(r.position.x + r.size.x * 0.5, r.end.y + 4.0), 150.0)
		# Keep the gauge on the white tank section, clear of the supplier sprite.
		_draw_tanker_gauge(Rect2(tank.position.x - 6.0, tank.position.y - 68.0, tank.size.x, tank.size.y))
		_draw_tanker_lamp(r)
		return
	# Chassis.
	var chassis := Rect2(r.position.x + 4.0, r.position.y + 76.0, r.size.x - 8.0, 18.0)
	Style.gradient_round_rect(self, chassis, 7.0, Color("#3b4560"), Color("#202838"), 4)
	Style.outline_round_rect(self, chassis, 7.0, outline, 3.0, 4)
	# Wheels.
	for wx in [r.position.x + 34.0, r.position.x + 102.0, r.position.x + 148.0]:
		draw_circle(Vector2(wx, r.end.y - 6.0), 15.0, outline)
		draw_circle(Vector2(wx, r.end.y - 6.0), 10.0, Color("#cfd8e6"))
		draw_circle(Vector2(wx, r.end.y - 6.0), 4.5, Color("#8b98ad"))
	# Cab on the left (truck faces left).
	var cab := Rect2(r.position.x + 2.0, r.position.y + 28.0, 56.0, 56.0)
	Style.gradient_round_rect(self, cab.grow(3.0), 10.0, outline, outline, 5)
	Style.gradient_round_rect(self, cab, 10.0, Color("#4a8fd8"), Color("#25589e"), 5)
	var cab_win := Rect2(cab.position.x + 8.0, cab.position.y + 8.0, 38.0, 24.0)
	Style.gradient_round_rect(self, cab_win, 6.0, Color("#c9edf7"), Color("#7ab7e0"), 4)
	draw_circle(Vector2(cab.position.x + 10.0, cab.position.y + 46.0), 5.0, Color("#ffe27a"))
	# Tank cylinder on the right.
	Style.gradient_round_rect(self, tank.grow(3.5), 28.0, outline, outline, 6)
	Style.gradient_round_rect(self, tank, 28.0, Color("#fff8e8"), Color("#d9d2c1"), 6)
	var band := Rect2(tank.position.x + 38.0, tank.position.y + 2.0, 38.0, tank.size.y - 4.0)
	Style.gradient_round_rect(self, band, 4.0, Color("#ef6a5a"), Color("#b3333d"), 4)
	_text_centered("FUEL", Vector2(band.position.x + 19.0, band.position.y + 41.0), 15, Color("#fff8dd"))
	# Tank gauge inside the tanker.
	_draw_tanker_gauge(tank)
	# Hose and nozzle at the back.
	var hose_pts := PackedVector2Array([
		Vector2(tank.end.x - 4.0, tank.position.y + 46.0),
		Vector2(tank.end.x + 10.0, tank.position.y + 62.0),
		Vector2(tank.end.x - 2.0, tank.end.y + 2.0),
	])
	draw_polyline(hose_pts, outline, 7.0, true)
	draw_polyline(hose_pts, Color("#2c3747"), 3.5, true)
	# Supplier lamp.
	_draw_tanker_lamp(r)


func _draw_tanker_gauge(tank: Rect2) -> void:
	var cap := maxi(1, fuel_capacity)
	var ratio := clampf(float(fuel_level) / float(cap), 0.0, 1.0)
	var gauge := Rect2(tank.position.x + 10.0, tank.position.y + 48.0, 34.0, 10.0)
	Style.gradient_round_rect(self, gauge.grow(2.0), 5.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, gauge, 4.0, Color("#31455f"), Color("#1f2d42"), 4)
	var gw := maxf(0.0, (gauge.size.x - 3.0) * ratio)
	if gw > 1.0:
		Style.gradient_round_rect(self, Rect2(gauge.position.x + 1.5, gauge.position.y + 1.5, gw, gauge.size.y - 3.0), 3.0, Color("#9ff3ff"), Color("#36b3e8"), 4)


func _draw_tanker_lamp(r: Rect2) -> void:
	draw_circle(Vector2(r.position.x + 14.0, r.position.y + 12.0), 6.0, Style.OUTLINE_DEEP)
	draw_circle(Vector2(r.position.x + 14.0, r.position.y + 12.0), 4.0, Color("#7dff9e") if supplier_hired else Color("#b9c4d6"))


# --- pumps -----------------------------------------------------------------

func _draw_pumps() -> void:
	for i in total_max_pumps:
		var c := pump_center(i)
		if i >= pumps:
			_draw_unbuilt_pump(i, c)
			continue
		var info: Dictionary = pump_info[i] if i < pump_info.size() else {"state": -1, "progress": 0.0}
		_draw_pump(i, c, int(info.get("state", -1)), float(info.get("progress", 0.0)))


func _draw_unbuilt_pump(idx: int, c: Vector2) -> void:
	var isl := Rect2(c.x - 108.0, c.y - 60.0, 216.0, 128.0)
	Style.gradient_round_rect(self, isl, 24.0, Color(0.85, 0.90, 0.95, 0.06), Color(0.65, 0.72, 0.82, 0.05), 6)
	Style.outline_round_rect(self, isl, 24.0, Color(0.78, 0.86, 0.95, 0.34), 3.5, 8)
	var plus_c := Vector2(c.x - 44.0, c.y - 2.0)
	draw_circle(plus_c, 20.0, Color(0.80, 0.88, 0.96, 0.22))
	draw_line(plus_c + Vector2(-10.0, 0.0), plus_c + Vector2(10.0, 0.0), Color(1, 1, 1, 0.5), 4.0, true)
	draw_line(plus_c + Vector2(0.0, -10.0), plus_c + Vector2(0.0, 10.0), Color(1, 1, 1, 0.5), 4.0, true)
	_text_centered("PUMP %d" % (idx + 1), Vector2(c.x + 26.0, c.y + 8.0), 19, Color(0.82, 0.90, 0.98, 0.50))


func _draw_pump(idx: int, c: Vector2, state: int, progress: float) -> void:
	var outline := Style.OUTLINE_DEEP
	var active := state >= 0
	var ready := state == 1
	# Island slab.
	var isl := Rect2(c.x - 108.0, c.y - 60.0, 216.0, 128.0)
	Style.gradient_round_rect(self, Rect2(isl.position + Vector2(0.0, 6.0), isl.size), 24.0, Color(0.02, 0.02, 0.10, 0.28), Color(0.02, 0.02, 0.10, 0.16), 6)
	if active:
		Style.outline_round_rect(self, isl.grow(6.0), 28.0, Color(1.0, 0.84, 0.32, 0.55) if ready else Color(0.45, 0.85, 1.0, 0.50), 6.0, 8)
	var pump_art := Art.texture("gas_pump")
	if pump_art != null:
		Art.draw_bottom_centered(self, pump_art, Vector2(c.x, c.y + 68.0), 180.0)
		_draw_pump_number(idx, c)
		_draw_pump_progress(c, active, ready, progress)
		_draw_pump_beacon(Vector2(c.x - 46.0, c.y - 80.0), ready)
		return
	Style.gradient_round_rect(self, isl, 24.0, Color("#eef3f8"), Color("#aebccd"), 8)
	Style.outline_round_rect(self, isl, 24.0, outline, 4.5, 8)
	# Pump pedestal on the left side of the island.
	var pc := Vector2(c.x - 46.0, c.y - 4.0)
	var pedestal := Rect2(pc.x - 27.0, pc.y - 42.0, 54.0, 88.0)
	Style.gradient_round_rect(self, Rect2(pedestal.position + Vector2(0.0, 4.0), pedestal.size), 10.0, Color(0.02, 0.02, 0.10, 0.22), Color(0.02, 0.02, 0.10, 0.12), 4)
	Style.gradient_round_rect(self, pedestal.grow(3.0), 11.0, outline, outline, 5)
	Style.gradient_round_rect(self, pedestal, 10.0, Color("#fff6e4"), Color("#d9c9a7"), 5)
	# Brand cap on top of the pump.
	var cap := Rect2(pedestal.position.x - 5.0, pedestal.position.y - 13.0, pedestal.size.x + 10.0, 22.0)
	Style.gradient_round_rect(self, cap.grow(3.0), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, cap, 8.0, Color("#ef6a5a"), Color("#b3333d"), 4)
	draw_line(Vector2(cap.position.x + 8.0, cap.position.y + 11.0), Vector2(cap.end.x - 8.0, cap.position.y + 11.0), Color(1, 1, 1, 0.55), 4.0, true)
	# Screen.
	var screen := Rect2(pedestal.position.x + 9.0, pedestal.position.y + 18.0, pedestal.size.x - 18.0, 24.0)
	Style.gradient_round_rect(self, screen, 5.0, outline, outline, 4)
	Style.gradient_round_rect(self, Rect2(screen.position + Vector2(2.0, 2.0), screen.size - Vector2(4.0, 4.0)), 4.0, Color("#8fe3ff"), Color("#2f7fc8"), 4)
	_text_centered("%d" % int(round(progress * 100.0)), Vector2(screen.position.x + screen.size.x * 0.5, screen.position.y + 17.0), 12, Color("#10233f"))
	# Keypad / card slot.
	for ky in 2:
		for kx in 2:
			draw_circle(Vector2(pedestal.position.x + 14.0 + float(kx) * 14.0, pedestal.position.y + 54.0 + float(ky) * 12.0), 3.4, outline)
	# Hose loop and nozzle.
	var hose := PackedVector2Array([
		Vector2(pc.x + 24.0, pc.y - 12.0),
		Vector2(pc.x + 48.0, pc.y + 4.0),
		Vector2(pc.x + 42.0, pc.y + 34.0),
		Vector2(pc.x + 28.0, pc.y + 38.0),
	])
	draw_polyline(hose, outline, 8.0, true)
	draw_polyline(hose, Color("#2c3747"), 4.0, true)
	var nozzle := Rect2(pc.x + 20.0, pc.y + 32.0, 16.0, 20.0)
	Style.gradient_round_rect(self, nozzle.grow(2.0), 5.0, outline, outline, 4)
	Style.gradient_round_rect(self, nozzle, 4.0, Color("#f5b83d"), Color("#c28518"), 4)
	# Pump number plate.
	_draw_pump_number(idx, c)
	# Progress bar under the island.
	_draw_pump_progress(c, active, ready, progress)
	# Ready-to-pay beacon glow above the pump.
	_draw_pump_beacon(Vector2(pc.x, pedestal.position.y - 34.0), ready)


func _draw_pump_number(idx: int, c: Vector2) -> void:
	var num_c := Vector2(c.x + 68.0, c.y + 4.0)
	draw_circle(num_c, 21.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, num_c, 17.0, Color("#4a90d9"), Color("#25589e"))
	_text_centered(str(idx + 1), Vector2(num_c.x, num_c.y + 7.0), 20, Color("#ffffff"))


func _draw_pump_progress(c: Vector2, active: bool, ready: bool, progress: float) -> void:
	if not active:
		return
	var bar := Rect2(c.x - 84.0, c.y + 82.0, 168.0, 14.0)
	Style.gradient_round_rect(self, bar.grow(2.5), 7.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, bar, 7.0, Color("#31455f"), Color("#1f2d42"), 4)
	var frac := 1.0 if ready else clampf(progress, 0.0, 1.0)
	var fill_w := maxf(0.0, (bar.size.x - 4.0) * frac)
	if fill_w > 1.0:
		if ready:
			Style.gradient_round_rect(self, Rect2(bar.position.x + 2.0, bar.position.y + 2.0, fill_w, bar.size.y - 4.0), 5.0, Color("#ffe98a"), Color("#e8a318"), 4)
		else:
			Style.gradient_round_rect(self, Rect2(bar.position.x + 2.0, bar.position.y + 2.0, fill_w, bar.size.y - 4.0), 5.0, Color("#9ff3ff"), Color("#36b3e8"), 4)


func _draw_pump_beacon(beacon: Vector2, ready: bool) -> void:
	if not ready:
		return
	Style.fill_ellipse(self, beacon, Vector2(22.0, 9.0), Color(1.0, 0.85, 0.35, 0.22))
	draw_circle(beacon, 13.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, beacon, 10.0, Color("#ffe27a"), Color("#e8a318"))
	draw_arc(beacon, 5.5, 0.0, TAU, 16, Color("#b8780d"), 2.4, true)


# --- purchase pads ---------------------------------------------------------

func _draw_pads() -> void:
	var pad_art := Art.texture("gas_pad")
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


func _text_centered(text: String, baseline_center: Vector2, font_size: int, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := Vector2(baseline_center.x - width * 0.5, baseline_center.y)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0.03, 0.05, 0.14, 0.75))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
