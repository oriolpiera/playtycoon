class_name CarpentryWorldView
extends Node2D
## Painted carpentry workshop world for the movement prototype: 2.5D cartoon
## pass with warm plank floor, timber workshop facade growing a bay per upgrade,
## sawmill with log pile and plank rack, workbench footprints, delivery counter
## with queue lane markers, in-world purchase pads and HUD stat pills.

const Style := preload("res://scripts/ui/arcade_style.gd")

const PLAY_RECT := Rect2(64.0, 388.0, 952.0, 1180.0)
const MONEY_PILL := Rect2(64.0, 288.0, 320.0, 84.0)
const CARRY_PILL := Rect2(380.0, 288.0, 296.0, 84.0)
const WORKSHOP_PILL := Rect2(692.0, 288.0, 324.0, 84.0)
const SAWMILL_CENTER := Vector2(835.0, 550.0)
const SAWMILL_DROP_POINT := Vector2(762.0, 640.0)
const SAWMILL_WORKER_POS := Vector2(848.0, 660.0)
const SAWMILL_RADIUS := 108.0
const PLOT_POSITIONS := [
	Vector2(165.0, 820.0), Vector2(315.0, 820.0),
	Vector2(165.0, 995.0), Vector2(315.0, 995.0),
	Vector2(165.0, 1170.0), Vector2(315.0, 1170.0),
]
const PLOT_RADIUS := 54.0
const WORKBENCH_POSITIONS := [
	Vector2(470.0, 800.0), Vector2(645.0, 800.0), Vector2(820.0, 800.0),
	Vector2(470.0, 910.0), Vector2(645.0, 910.0), Vector2(820.0, 910.0),
	Vector2(470.0, 1020.0), Vector2(645.0, 1020.0), Vector2(820.0, 1020.0),
	Vector2(470.0, 1130.0), Vector2(645.0, 1130.0), Vector2(820.0, 1130.0),
]
const WORKBENCH_RADIUS := 58.0
const COUNTER_CENTER := Vector2(800.0, 1360.0)
const COUNTER_RADIUS := 112.0
const COUNTER_DESK := Rect2(660.0, 1232.0, 280.0, 96.0)
const QUEUE_SLOTS := [
	Vector2(835.0, 1415.0), Vector2(748.0, 1429.0), Vector2(661.0, 1443.0),
	Vector2(574.0, 1457.0), Vector2(487.0, 1471.0), Vector2(400.0, 1485.0),
]
const PAD_SIZE := Vector2(140.0, 74.0)

var workshop_level := 0
var workbench_slots := 1
var unlocked_workbenches := 1
var log_pile := 0
var log_capacity := 10
var plank_rack := 0
var plank_capacity := 6
var counter_stock := 0
var counter_capacity := 4
var cashier_hired := false
var pads: Array = []
var _pads_sig := ""


func configure(
		p_workshop_level: int, p_workbench_slots: int, p_unlocked: int,
		p_log_pile: int, p_log_capacity: int, p_plank_rack: int, p_plank_capacity: int,
		p_counter_stock: int, p_counter_capacity: int) -> void:
	workshop_level = maxi(0, p_workshop_level)
	workbench_slots = maxi(0, p_workbench_slots)
	unlocked_workbenches = maxi(0, p_unlocked)
	log_pile = maxi(0, p_log_pile)
	log_capacity = maxi(1, p_log_capacity)
	plank_rack = maxi(0, p_plank_rack)
	plank_capacity = maxi(1, p_plank_capacity)
	counter_stock = maxi(0, p_counter_stock)
	counter_capacity = maxi(1, p_counter_capacity)
	queue_redraw()


func set_workshop(p_workshop_level: int) -> void:
	var v := maxi(0, p_workshop_level)
	if workshop_level == v:
		return
	workshop_level = v
	queue_redraw()


func set_workbenches(p_slots: int, p_unlocked: int) -> void:
	var s := maxi(0, p_slots)
	var u := maxi(0, p_unlocked)
	if workbench_slots == s and unlocked_workbenches == u:
		return
	workbench_slots = s
	unlocked_workbenches = u
	queue_redraw()


func set_sawmill(p_logs: int, p_log_cap: int, p_planks: int, p_plank_cap: int) -> void:
	var ns := [maxi(0, p_logs), maxi(1, p_log_cap), maxi(0, p_planks), maxi(1, p_plank_cap)]
	if [log_pile, log_capacity, plank_rack, plank_capacity] == ns:
		return
	log_pile = int(ns[0])
	log_capacity = int(ns[1])
	plank_rack = int(ns[2])
	plank_capacity = int(ns[3])
	queue_redraw()


func set_counter(p_stock: int, p_capacity: int) -> void:
	var s := maxi(0, p_stock)
	var c := maxi(1, p_capacity)
	if counter_stock == s and counter_capacity == c:
		return
	counter_stock = s
	counter_capacity = c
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


func plot_center(i: int) -> Vector2:
	if i >= 0 and i < PLOT_POSITIONS.size():
		return PLOT_POSITIONS[i]
	return PLOT_POSITIONS[PLOT_POSITIONS.size() - 1]


func workbench_center(i: int) -> Vector2:
	if i >= 0 and i < WORKBENCH_POSITIONS.size():
		return WORKBENCH_POSITIONS[i]
	return WORKBENCH_POSITIONS[WORKBENCH_POSITIONS.size() - 1]


func unlocked_workbench_slots() -> int:
	return mini(maxi(0, unlocked_workbenches), WORKBENCH_POSITIONS.size())


func _draw() -> void:
	_draw_playfield()
	_draw_decor()
	_draw_workshop_wall()
	_draw_sawmill()
	_draw_workbench_footprints()
	_draw_counter()
	_draw_pads()
	_draw_stat_pills()


# --- ground ----------------------------------------------------------------

func _draw_playfield() -> void:
	var rect := PLAY_RECT
	var radius := 40.0
	Style.gradient_round_rect(self, Rect2(rect.position + Vector2(0.0, 8.0), rect.size), radius, Color(0.02, 0.02, 0.10, 0.35), Color(0.02, 0.02, 0.10, 0.22), 8)
	Style.gradient_round_rect(self, rect, radius, Color("#f3e2c1"), Color("#c9a06a"), 8)
	# Plank boards inset from the rounded border.
	var tile := 76.0
	for row in 16:
		for col in 13:
			if (row + col) % 2 == 0:
				continue
			var tx := rect.position.x + 18.0 + float(col) * tile
			var ty := rect.position.y + 20.0 + float(row) * tile
			if tx + tile > rect.end.x - 18.0 or ty + tile > rect.end.y - 20.0:
				continue
			draw_rect(Rect2(tx, ty, tile, tile), Color(0.52, 0.34, 0.15, 0.08))
	# Subtle board seams.
	for row in 5:
		var sy := rect.position.y + 180.0 + float(row) * 230.0
		draw_line(Vector2(rect.position.x + 22.0, sy), Vector2(rect.end.x - 22.0, sy), Color(0.42, 0.27, 0.12, 0.10), 3.0)
	Style.fill_ellipse(self, Vector2(285.0, 640.0), Vector2(240.0, 140.0), Color(1.0, 0.92, 0.66, 0.12), 36)
	Style.fill_ellipse(self, Vector2(830.0, 930.0), Vector2(220.0, 150.0), Color(1.0, 0.92, 0.66, 0.10), 36)
	Style.fill_ellipse(self, Vector2(590.0, 1280.0), Vector2(260.0, 120.0), Color(0.28, 0.16, 0.06, 0.08), 36)
	Style.outline_round_rect(self, rect, radius, Style.OUTLINE_DEEP, 6.0, 8)
	Style.outline_round_rect(self, rect.grow(-8.0), radius - 7.0, Color(1, 1, 1, 0.20), 3.0, 8)


func _draw_decor() -> void:
	# Stacked lumber near the left edge.
	_draw_lumber_stack(Vector2(108.0, 690.0))
	# Sawdust piles.
	for p in [Vector2(415.0, 720.0), Vector2(555.0, 720.0), Vector2(695.0, 720.0), Vector2(920.0, 930.0)]:
		Style.fill_ellipse(self, p, Vector2(20.0, 7.0), Color(1.0, 0.94, 0.74, 0.35))
	# Potted plants by the corners.
	_draw_pot(Vector2(930.0, 1480.0), 0.8)
	_draw_pot(Vector2(110.0, 1010.0), 0.8)
	# Floor guide arrows along the chain.
	_draw_floor_arrow(Vector2(390.0, 880.0), Color(1, 1, 1, 0.22))
	_draw_floor_arrow(Vector2(735.0, 700.0), Color(1, 1, 1, 0.20))
	_draw_floor_arrow(Vector2(900.0, 1200.0), Color(1, 1, 1, 0.20))


func _draw_lumber_stack(center: Vector2) -> void:
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, center + Vector2(0.0, 26.0), Vector2(46.0, 12.0), Color(0.20, 0.10, 0.04, 0.22))
	for i in 3:
		for j in 2:
			var plank := Rect2(center.x - 40.0 + float(j) * 3.0, center.y - 18.0 + float(i) * 13.0, 78.0, 11.0)
			Style.gradient_round_rect(self, plank.grow(2.0), 4.0, outline, outline, 4)
			Style.gradient_round_rect(self, plank, 4.0, Color("#e8bd85"), Color("#b9834c"), 4)
			draw_circle(Vector2(plank.position.x + 8.0, plank.position.y + 5.5), 4.0, Color("#f6d8a8"))


func _draw_floor_arrow(center: Vector2, color: Color) -> void:
	var pts := PackedVector2Array([
		center + Vector2(0.0, -18.0), center + Vector2(18.0, 0.0), center + Vector2(7.0, 0.0),
		center + Vector2(7.0, 18.0), center + Vector2(-7.0, 18.0), center + Vector2(-7.0, 0.0),
		center + Vector2(-18.0, 0.0),
	])
	draw_colored_polygon(pts, color)


func _draw_pot(center: Vector2, scale_f: float) -> void:
	var s := scale_f
	Style.fill_ellipse(self, center + Vector2(0.0, 24.0 * s), Vector2(26.0 * s, 8.0 * s), Color(0.15, 0.08, 0.04, 0.28))
	var pot := Rect2(center.x - 18.0 * s, center.y - 2.0 * s, 36.0 * s, 28.0 * s)
	Style.gradient_round_rect(self, pot, 8.0, Color("#c0714c"), Color("#8e442c"), 4)
	for i in 3:
		var ang := -PI * 0.5 + (float(i) - 1.0) * 0.55
		var tip := center + Vector2(cos(ang), sin(ang) * 0.7 - 0.55) * 38.0 * s
		draw_line(center + Vector2(0.0, -2.0), tip, Color("#3f8f3c"), 7.0 * s, true)
		draw_line(center + Vector2(0.0, -2.0), tip, Color("#7fd064"), 4.5 * s, true)


# --- workshop facade -------------------------------------------------------

func _draw_workshop_wall() -> void:
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, Vector2(214.0, 678.0), Vector2(186.0, 20.0), Color(0.02, 0.02, 0.10, 0.30))
	# Side bays added by each workshop tier.
	for k in range(1, workshop_level + 1):
		_draw_workshop_bay(368.0 + float(k - 1) * 88.0, k)
	# Main facade with extruded side.
	var boom := Vector2(38.0, -24.0)
	var side := PackedVector2Array([
		Vector2(330.0, 456.0), Vector2(330.0, 676.0), Vector2(368.0, 652.0), Vector2(368.0, 432.0),
	])
	Style.gradient_polygon(self, side, Color("#9a5a2d"), Color("#6f3c1b"))
	outline_polyline(side, outline, 5.0)
	var front := PackedVector2Array([
		Vector2(90.0, 676.0), Vector2(90.0, 456.0), Vector2(210.0, 396.0), Vector2(330.0, 456.0), Vector2(330.0, 676.0),
	])
	Style.gradient_polygon(self, front, Color("#f6e8cc"), Color("#d7b887"))
	outline_polyline(front, outline, 5.0)
	# Cream corner trims.
	for tx in [90.0, 318.0]:
		var trim := Rect2(tx, 456.0, 12.0, 220.0)
		Style.gradient_round_rect(self, trim, 4.0, Color("#fff9ec"), Color("#dccbaa"), 4)
		Style.outline_round_rect(self, trim, 4.0, outline, 3.0, 4)
	# Amber shingle roof slabs.
	var eave_l := Vector2(78.0, 460.0)
	var eave_r := Vector2(342.0, 460.0)
	var apex := Vector2(210.0, 388.0)
	var ridge_back := apex + boom
	var roof_l := PackedVector2Array([eave_l, apex, ridge_back, eave_l + boom])
	var roof_r := PackedVector2Array([apex, eave_r, eave_r + boom, ridge_back])
	Style.gradient_polygon(self, roof_l, Color("#d9863d"), Color("#a85820"))
	outline_polyline(roof_l, outline, 5.0)
	Style.gradient_polygon(self, roof_r, Color("#b96d2d"), Color("#8a4618"))
	outline_polyline(roof_r, outline, 5.0)
	draw_line(apex + Vector2(0.0, 6.0), eave_l + Vector2(6.0, 4.0), Color(1, 1, 1, 0.24), 6.0, true)
	draw_line(apex, ridge_back, Color(1, 1, 1, 0.30), 5.0, true)
	draw_polyline(PackedVector2Array([Vector2(96.0, 458.0), Vector2(210.0, 402.0), Vector2(324.0, 458.0)]), Color("#fff1d4"), 10.0, true)
	draw_polyline(PackedVector2Array([Vector2(96.0, 458.0), Vector2(210.0, 402.0), Vector2(324.0, 458.0)]), outline, 2.5, true)
	# Signboard with crossed tools on the gable.
	var sign := Rect2(166.0, 470.0, 88.0, 50.0)
	Style.gradient_round_rect(self, sign.grow(3.5), 10.0, outline, outline, 4)
	Style.gradient_round_rect(self, sign, 10.0, Color("#fff7e8"), Color("#ead4ae"), 4)
	var sc := Vector2(210.0, 495.0)
	# Crossed hammer and saw glyph.
	draw_line(sc + Vector2(-18.0, 14.0), sc + Vector2(16.0, -12.0), Color("#6b3d20"), 5.0, true)
	draw_line(sc + Vector2(-21.0, -9.0), sc + Vector2(6.0, -9.0), Color("#6b3d20"), 8.0, true)
	draw_line(sc + Vector2(15.0, 12.0), sc + Vector2(-12.0, -16.0), Color("#3f6f8f"), 4.5, true)
	draw_arc(sc + Vector2(15.0, 12.0), 8.0, 0.0, TAU, 14, Color("#3f6f8f"), 4.5, true)
	# Striped green awning.
	var awning := Rect2(124.0, 536.0, 172.0, 34.0)
	var stripe := 172.0 / 6.0
	for i in 6:
		var col := Color("#4f9a6b") if i % 2 == 0 else Color("#fff6ea")
		var rect := Rect2(awning.position.x + float(i) * stripe, awning.position.y, stripe + 1.0, awning.size.y)
		Style.gradient_round_rect(self, rect, 6.0, col.lightened(0.12), col.darkened(0.10), 4)
	Style.outline_round_rect(self, awning, 8.0, outline, 4.0, 6)
	# Door and display window.
	var door := Rect2(142.0, 576.0, 82.0, 100.0)
	Style.gradient_round_rect(self, door.grow(6.0), 26.0, Color("#fff9ec"), Color("#dccbaa"), 8)
	Style.outline_round_rect(self, door.grow(6.0), 26.0, outline, 4.0, 8)
	Style.gradient_round_rect(self, door, 22.0, Color("#6a4228"), Color("#2f1a0e"), 8)
	Style.fill_ellipse(self, Vector2(184.0, 648.0), Vector2(28.0, 12.0), Color("#ffd98a"))
	draw_circle(Vector2(208.0, 626.0), 4.0, Color("#ffe08a"))
	var win := Rect2(240.0, 588.0, 58.0, 56.0)
	Style.gradient_round_rect(self, win.grow(5.0), 12.0, Color("#fff9ec"), Color("#dccbaa"), 6)
	Style.outline_round_rect(self, win.grow(5.0), 12.0, outline, 4.0, 6)
	Style.gradient_round_rect(self, win, 10.0, Color("#ffe9b5"), Color("#dca54a"), 6)
	draw_line(Vector2(269.0, 592.0), Vector2(269.0, 640.0), outline, 3.0, true)
	draw_line(Vector2(243.0, 616.0), Vector2(295.0, 616.0), outline, 3.0, true)
	# Tiny chair silhouette in the shop window.
	Style.gradient_round_rect(self, Rect2(256.0, 602.0, 10.0, 16.0), 3.0, Color("#8a5a30"), Color("#5f3a1b"), 3)
	Style.gradient_round_rect(self, Rect2(252.0, 615.0, 18.0, 6.0), 2.0, Color("#8a5a30"), Color("#5f3a1b"), 3)


func _draw_workshop_bay(wx: float, k: int) -> void:
	var outline := Style.OUTLINE_DEEP
	var side := PackedVector2Array([
		Vector2(wx + 84.0, 532.0), Vector2(wx + 84.0, 676.0), Vector2(wx + 100.0, 666.0), Vector2(wx + 100.0, 522.0),
	])
	Style.gradient_polygon(self, side, Color("#8f5227"), Color("#653617"))
	outline_polyline(side, outline, 4.5)
	var front := PackedVector2Array([
		Vector2(wx, 676.0), Vector2(wx, 532.0), Vector2(wx + 42.0, 492.0), Vector2(wx + 84.0, 532.0), Vector2(wx + 84.0, 676.0),
	])
	Style.gradient_polygon(self, front, Color("#fbf0dc") if k % 2 == 1 else Color("#f2e2c6"), Color("#d2b382"))
	outline_polyline(front, outline, 4.5)
	draw_polyline(PackedVector2Array([Vector2(wx - 5.0, 534.0), Vector2(wx + 42.0, 491.0), Vector2(wx + 89.0, 534.0)]), outline, 21.0, true)
	draw_polyline(PackedVector2Array([Vector2(wx - 5.0, 534.0), Vector2(wx + 42.0, 491.0), Vector2(wx + 89.0, 534.0)]), Color("#d9863d"), 14.0, true)
	draw_line(Vector2(wx - 3.0, 527.0), Vector2(wx + 40.0, 487.0), Color(1, 1, 1, 0.28), 4.0, true)
	var win := Rect2(wx + 20.0, 574.0, 44.0, 38.0)
	Style.gradient_round_rect(self, win.grow(4.5), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, win, 8.0, Color("#ffe9b5"), Color("#dca54a"), 4)
	draw_line(Vector2(wx + 42.0, 574.0), Vector2(wx + 42.0, 612.0), outline, 3.0, true)
	draw_line(Vector2(wx + 20.0, 593.0), Vector2(wx + 64.0, 593.0), outline, 3.0, true)
	for tx in [wx, wx + 74.0]:
		var trim := Rect2(tx, 532.0, 10.0, 144.0)
		Style.gradient_round_rect(self, trim, 4.0, Color("#fff9ec"), Color("#dccbaa"), 4)
		Style.outline_round_rect(self, trim, 4.0, outline, 3.0, 4)
	draw_polyline(PackedVector2Array([Vector2(wx - 2.0, 540.0), Vector2(wx + 42.0, 498.0), Vector2(wx + 86.0, 540.0)]), Color("#4f9a6b"), 8.0, true)


func outline_polyline(pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2:
		return
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	draw_polyline(closed, color, width, true)


# --- sawmill ---------------------------------------------------------------

func _draw_sawmill() -> void:
	var c := SAWMILL_CENTER
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, c + Vector2(0.0, 96.0), Vector2(142.0, 26.0), Color(0.02, 0.02, 0.10, 0.26))
	# Shed body.
	var shed := Rect2(c.x - 92.0, c.y - 56.0, 184.0, 128.0)
	Style.gradient_round_rect(self, shed.grow(4.0), 10.0, outline, outline, 6)
	Style.gradient_round_rect(self, shed, 10.0, Color("#c68b54"), Color("#8b552d"), 6)
	# Plank seams on the wall.
	for i in 4:
		var py := shed.position.y + 22.0 + float(i) * 28.0
		draw_line(Vector2(shed.position.x + 10.0, py), Vector2(shed.end.x - 10.0, py), Color(0.32, 0.18, 0.08, 0.35), 3.0, true)
	# Slanted roof.
	var roof := PackedVector2Array([
		Vector2(c.x - 108.0, c.y - 54.0), Vector2(c.x - 56.0, c.y - 110.0),
		Vector2(c.x + 82.0, c.y - 110.0), Vector2(c.x + 110.0, c.y - 54.0),
	])
	Style.gradient_polygon(self, roof, Color("#5c8a6b"), Color("#336046"))
	outline_polyline(roof, outline, 5.0)
	draw_line(Vector2(c.x - 88.0, c.y - 66.0), Vector2(c.x - 46.0, c.y - 102.0), Color(1, 1, 1, 0.24), 4.0, true)
	# Saw blade in the open front.
	var bc := c + Vector2(0.0, 4.0)
	draw_circle(bc, 47.0, outline)
	Style.gradient_circle(self, bc, 43.0, Color("#dfe8f2"), Color("#93a4b8"))
	draw_arc(bc, 34.0, 0.0, TAU, 28, Color("#6f8094"), 3.0, true)
	for i in 12:
		var ang := TAU * float(i) / 12.0
		var p1 := bc + Vector2(cos(ang), sin(ang)) * 43.0
		var p2 := bc + Vector2(cos(ang + 0.14), sin(ang + 0.14)) * 52.0
		draw_line(p1, p2, outline, 4.0, true)
		draw_line(p1, p2, Color("#dfe8f2"), 2.2, true)
	draw_circle(bc, 13.0, outline)
	Style.gradient_circle(self, bc, 9.0, Color("#ffd45e"), Color("#d89a1c"))
	# Log pile at the drop point.
	var lp := SAWMILL_DROP_POINT
	Style.fill_ellipse(self, lp + Vector2(0.0, 14.0), Vector2(44.0, 12.0), Color(0.18, 0.10, 0.04, 0.26))
	var shown_logs := mini(log_pile, 8)
	for i in shown_logs:
		var row := i / 4
		var col := i % 4
		var lc := lp + Vector2(-30.0 + float(col) * 20.0, 6.0 - float(row) * 20.0)
		draw_circle(lc, 12.0, outline)
		Style.gradient_circle(self, lc, 9.0, Color("#e7b77f"), Color("#b97a44"))
		draw_arc(lc, 4.5, 0.0, TAU, 12, Color(0.50, 0.30, 0.12, 0.65), 1.8, true)
	if log_pile == 0:
		Style.outline_round_rect(self, Rect2(lp.x - 38.0, lp.y - 10.0, 76.0, 30.0), 12.0, Color(0.25, 0.16, 0.08, 0.28), 3.0, 6)
	# Plank rack at the right of the sawmill.
	var pr := Vector2(908.0, 640.0)
	Style.fill_ellipse(self, pr + Vector2(0.0, 16.0), Vector2(38.0, 10.0), Color(0.18, 0.10, 0.04, 0.22))
	var frame := Rect2(pr.x - 38.0, pr.y - 36.0, 76.0, 50.0)
	Style.gradient_round_rect(self, frame, 8.0, Color(0.75, 0.55, 0.32, 0.35), Color(0.55, 0.38, 0.20, 0.30), 6)
	Style.outline_round_rect(self, frame, 8.0, Color(0.32, 0.20, 0.10, 0.45), 3.0, 6)
	var shown_planks := mini(plank_rack, 10)
	for i in shown_planks:
		var row := i / 2
		var col := i % 2
		var plank := Rect2(pr.x - 30.0 + float(col) * 32.0, pr.y - 28.0 + float(row) * 9.0, 28.0, 6.5)
		Style.gradient_round_rect(self, plank, 3.0, Color("#f6d39d"), Color("#c99255"), 4)


# --- workbench slots -------------------------------------------------------

func _draw_workbench_footprints() -> void:
	var unlocked := unlocked_workbench_slots()
	for i in range(workbench_slots, unlocked):
		var c := workbench_center(i)
		var r := Rect2(c.x - 40.0, c.y - 30.0, 80.0, 64.0)
		Style.gradient_round_rect(self, r, 14.0, Color(0.35, 0.24, 0.12, 0.10), Color(0.28, 0.18, 0.10, 0.08), 6)
		Style.outline_round_rect(self, r, 14.0, Color(0.36, 0.24, 0.12, 0.30), 3.0, 6)
		draw_line(c + Vector2(-16.0, 2.0), c + Vector2(16.0, 2.0), Color(0.36, 0.24, 0.12, 0.28), 4.0, true)
		draw_line(c + Vector2(0.0, -14.0), c + Vector2(0.0, 18.0), Color(0.36, 0.24, 0.12, 0.28), 4.0, true)


# --- delivery counter ------------------------------------------------------

func _draw_counter() -> void:
	var outline := Style.OUTLINE_DEEP
	var desk := COUNTER_DESK
	var cx := desk.position.x + desk.size.x * 0.5
	# Queue lane markers on the floor.
	for i in QUEUE_SLOTS.size():
		var q: Vector2 = QUEUE_SLOTS[i]
		Style.fill_ellipse(self, q + Vector2(0.0, 26.0), Vector2(30.0, 8.0), Color(0.25, 0.16, 0.06, 0.14))
		Style.outline_round_rect(self, Rect2(q.x - 26.0, q.y + 8.0, 52.0, 22.0), 11.0, Color(1, 1, 1, 0.36), 3.0, 4)
	# Counter shadow.
	Style.fill_ellipse(self, Vector2(cx, desk.end.y + 8.0), Vector2(150.0, 20.0), Color(0.10, 0.06, 0.03, 0.26))
	# Cashier behind the counter once hired.
	if cashier_hired:
		var hc := Vector2(cx, desk.position.y - 34.0)
		var torso := Rect2(hc.x - 26.0, hc.y + 18.0, 52.0, 38.0)
		Style.gradient_round_rect(self, torso.grow(3.0), 12.0, outline, outline, 6)
		Style.gradient_round_rect(self, torso, 12.0, Color("#fff8ea"), Color("#e3d2b5"), 6)
		var vest := Rect2(hc.x - 18.0, hc.y + 22.0, 36.0, 30.0)
		Style.gradient_round_rect(self, vest, 8.0, Color("#4f8f6d"), Color("#2c5f47"), 4)
		draw_circle(hc, 21.0, outline)
		Style.gradient_circle(self, hc, 17.0, Color("#ffe2c4"), Color("#f2bd91"))
		var cap := Rect2(hc.x - 15.0, hc.y - 25.0, 30.0, 11.0)
		Style.gradient_round_rect(self, cap.grow(2.5), 5.0, outline, outline, 4)
		Style.gradient_round_rect(self, cap, 5.0, Color("#4f8f6d"), Color("#2c5f47"), 4)
		draw_circle(hc + Vector2(-6.0, -1.0), 2.5, outline)
		draw_circle(hc + Vector2(6.0, -1.0), 2.5, outline)
		draw_arc(hc + Vector2(0.0, 4.0), 5.5, 0.25, PI - 0.25, 10, outline, 2.4, true)
	# Counter body.
	Style.gradient_round_rect(self, Rect2(desk.position + Vector2(0.0, 8.0), desk.size), 14.0, Color(0.02, 0.02, 0.10, 0.30), Color(0.02, 0.02, 0.10, 0.20), 6)
	Style.gradient_round_rect(self, desk.grow(4.0), 14.0, outline, outline, 6)
	Style.gradient_round_rect(self, desk, 14.0, Color("#b97a45"), Color("#7c4a22"), 6)
	# Counter top slab.
	var top := Rect2(desk.position.x - 6.0, desk.position.y, desk.size.x + 12.0, 22.0)
	Style.gradient_round_rect(self, top.grow(3.0), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, top, 8.0, Color("#e2ae74"), Color("#b57c46"), 4)
	# Front plank panels.
	for i in 5:
		var px := desk.position.x + 22.0 + float(i) * 56.0
		draw_line(Vector2(px, desk.position.y + 26.0), Vector2(px, desk.end.y - 8.0), Color(0.32, 0.18, 0.08, 0.34), 3.0, true)
	# Stock furniture icons on the counter surface.
	var max_icons := mini(counter_capacity, 8)
	for i in max_icons:
		if i >= counter_stock:
			break
		var ix := desk.position.x + 28.0 + float(i) * 32.0
		var iy := desk.position.y - 2.0
		_draw_mini_furniture(Vector2(ix, iy))
	# Teal stripes on the front bar.
	var bar := Rect2(desk.position.x + 14.0, desk.position.y + 28.0, desk.size.x - 28.0, 10.0)
	Style.gradient_round_rect(self, bar, 5.0, Color("#4f9a6b"), Color("#2f6b46"), 4)


func _draw_mini_furniture(c: Vector2) -> void:
	var outline := Style.OUTLINE_DEEP
	var back := Rect2(c.x - 9.0, c.y - 14.0, 5.0, 15.0)
	Style.gradient_round_rect(self, back.grow(1.5), 2.0, outline, outline, 3)
	Style.gradient_round_rect(self, back, 2.0, Color("#f0c28a"), Color("#b5773f"), 3)
	var seat := Rect2(c.x - 10.0, c.y - 2.0, 20.0, 6.0)
	Style.gradient_round_rect(self, seat.grow(1.5), 2.5, outline, outline, 3)
	Style.gradient_round_rect(self, seat, 2.5, Color("#f6cf9a"), Color("#c0854a"), 3)
	for lx in [-7.0, 4.0]:
		draw_line(Vector2(c.x + lx, c.y + 4.0), Vector2(c.x + lx, c.y + 11.0), outline, 3.2, true)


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
	for pill in [MONEY_PILL, CARRY_PILL, WORKSHOP_PILL]:
		var rect: Rect2 = pill
		Style.glossy_pill(self, rect, rect.size.y * 0.5, Color("#2d376c"), Color("#1c234e"), Color("#6273b0"), 0.10)
	# Coin icon.
	var cc := Vector2(MONEY_PILL.position.x + 48.0, MONEY_PILL.position.y + 42.0)
	draw_circle(cc, 29.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, cc, 24.0, Color("#ffe27a"), Color("#e8a318"))
	draw_arc(cc, 15.0, 0.0, TAU, 24, Color("#b8780d"), 4.0, true)
	Style.fill_ellipse(self, cc + Vector2(-7.0, -8.0), Vector2(7.0, 5.0), Color(1, 1, 1, 0.6))
	# Log + plank icon for the carried materials pill.
	var lc := Vector2(CARRY_PILL.position.x + 46.0, CARRY_PILL.position.y + 46.0)
	var log := Rect2(lc.x - 24.0, lc.y - 15.0, 46.0, 22.0)
	Style.gradient_round_rect(self, log.grow(3.5), 11.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 6)
	Style.gradient_round_rect(self, log, 11.0, Color("#e0aa6c"), Color("#a56b34"), 6)
	var end_c := Vector2(log.position.x + 6.0, lc.y - 4.0)
	draw_circle(end_c, 11.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, end_c, 8.0, Color("#f6d39d"), Color("#c48b50"))
	draw_arc(end_c, 4.0, 0.0, TAU, 12, Color(0.52, 0.32, 0.14, 0.65), 2.0, true)
	# Workshop level icon: gear/saw blade.
	var wc := Vector2(WORKSHOP_PILL.position.x + 48.0, WORKSHOP_PILL.position.y + 44.0)
	draw_circle(wc, 24.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, wc, 20.0, Color("#e6edf6"), Color("#95a5b8"))
	for i in 8:
		var ang := TAU * float(i) / 8.0
		var p1 := wc + Vector2(cos(ang), sin(ang)) * 18.0
		var p2 := wc + Vector2(cos(ang), sin(ang)) * 25.0
		draw_line(p1, p2, Style.OUTLINE_DEEP, 4.0, true)
	draw_circle(wc, 8.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, wc, 5.5, Color("#ffd45e"), Color("#d89a1c"))
