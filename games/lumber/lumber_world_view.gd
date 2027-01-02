class_name LumberWorldView
extends Node2D
## Painted river-sawmill world for Lumber Tycoon: a forest river with a log
## pond, a sawmill shed with circular saw machines, a tall stacked-plank yard,
## a truck loading dock with a forest road, yard expansion bays and in-world
## purchase pads. Vector 2.5D art with an optional texture hook left clean for
## a future sprite kit.

const Style := preload("res://scripts/ui/arcade_style.gd")

const PLAY_RECT := Rect2(64.0, 388.0, 952.0, 1180.0)
const POND_CENTER := Vector2(260.0, 620.0)
const POND_RADIUS := 112.0
const SAWMILL_CENTER := Vector2(565.0, 790.0)
const SAWMILL_DROP_POINT := Vector2(452.0, 892.0)
const SAWMILL_WORKER_POS := Vector2(664.0, 884.0)
const SAWMILL_RADIUS := 112.0
const STACK_CENTER := Vector2(822.0, 955.0)
const STACK_RADIUS := 104.0
const DOCK_CENTER := Vector2(758.0, 1320.0)
const DOCK_RADIUS := 116.0
const DOCK_DESK := Rect2(610.0, 1212.0, 296.0, 96.0)
const DOCK_DROP_POINT := Vector2(700.0, 1262.0)
const DOCK_WORKER_POS := Vector2(864.0, 1288.0)
const TRUCK_ROAD := Rect2(64.0, 1372.0, 952.0, 154.0)
const QUEUE_SLOTS := [
	Vector2(835.0, 1424.0), Vector2(722.0, 1438.0), Vector2(609.0, 1452.0),
	Vector2(496.0, 1466.0), Vector2(383.0, 1480.0), Vector2(270.0, 1494.0),
]
const YARD_BAY_POSITIONS := [
	Vector2(170.0, 896.0), Vector2(262.0, 896.0),
]
const PAD_SIZE := Vector2(140.0, 74.0)
const POND_LOG_OFFSETS := [
	Vector2(-92.0, -20.0), Vector2(-36.0, -46.0), Vector2(28.0, -34.0), Vector2(86.0, -8.0),
	Vector2(-66.0, 28.0), Vector2(-6.0, 24.0), Vector2(58.0, 38.0), Vector2(108.0, 14.0),
	Vector2(-118.0, 14.0), Vector2(16.0, -8.0), Vector2(-30.0, 54.0), Vector2(76.0, -48.0),
]

var yard_level := 0
var max_yard_levels := 0
var saw_slots := 1
var unlocked_saw_slots := 1
var saw_ticks := 30
var saw_timers: Array = []
var pond_logs := 0
var pond_capacity := 10
var intake_logs := 0
var intake_capacity := 10
var stack_planks := 0
var stack_capacity := 6
var dock_stock := 0
var dock_capacity := 4
var dispatcher_hired := false
var pads: Array = []
var _pads_sig := ""


func configure(
		p_yard_level: int, p_saw_slots: int, p_unlocked_saws: int,
		p_pond_logs: int, p_pond_capacity: int, p_intake_logs: int, p_intake_capacity: int,
		p_stack: int, p_stack_capacity: int, p_dock: int, p_dock_capacity: int,
		p_saw_timers: Array, p_saw_ticks: int, p_max_yard_levels: int = 0) -> void:
	yard_level = maxi(0, p_yard_level)
	max_yard_levels = maxi(p_max_yard_levels, yard_level)
	saw_slots = maxi(0, p_saw_slots)
	unlocked_saw_slots = maxi(0, p_unlocked_saws)
	pond_logs = maxi(0, p_pond_logs)
	pond_capacity = maxi(1, p_pond_capacity)
	intake_logs = maxi(0, p_intake_logs)
	intake_capacity = maxi(1, p_intake_capacity)
	stack_planks = maxi(0, p_stack)
	stack_capacity = maxi(1, p_stack_capacity)
	dock_stock = maxi(0, p_dock)
	dock_capacity = maxi(1, p_dock_capacity)
	saw_timers = p_saw_timers.duplicate()
	saw_ticks = maxi(1, p_saw_ticks)
	queue_redraw()


func set_yard(p_yard_level: int, p_max_yard_levels: int = -1) -> void:
	var v := maxi(0, p_yard_level)
	var changed := yard_level != v
	yard_level = v
	if p_max_yard_levels >= 0:
		var m := maxi(p_max_yard_levels, v)
		if max_yard_levels != m:
			max_yard_levels = m
			changed = true
	if changed:
		queue_redraw()


func set_saws(p_saw_slots: int, p_unlocked_saws: int, p_saw_timers: Array) -> void:
	var s := maxi(0, p_saw_slots)
	var u := maxi(0, p_unlocked_saws)
	if saw_slots == s and unlocked_saw_slots == u and saw_timers == p_saw_timers:
		return
	saw_slots = s
	unlocked_saw_slots = u
	saw_timers = p_saw_timers.duplicate()
	queue_redraw()


func set_pond(p_pond_logs: int, p_pond_capacity: int) -> void:
	var l := maxi(0, p_pond_logs)
	var c := maxi(1, p_pond_capacity)
	if pond_logs == l and pond_capacity == c:
		return
	pond_logs = l
	pond_capacity = c
	queue_redraw()


func set_sawmill(p_intake_logs: int, p_intake_capacity: int) -> void:
	var l := maxi(0, p_intake_logs)
	var c := maxi(1, p_intake_capacity)
	if intake_logs == l and intake_capacity == c:
		return
	intake_logs = l
	intake_capacity = c
	queue_redraw()


func set_stack(p_stack: int, p_stack_capacity: int) -> void:
	var s := maxi(0, p_stack)
	var c := maxi(1, p_stack_capacity)
	if stack_planks == s and stack_capacity == c:
		return
	stack_planks = s
	stack_capacity = c
	queue_redraw()


func set_dock(p_dock: int, p_dock_capacity: int) -> void:
	var s := maxi(0, p_dock)
	var c := maxi(1, p_dock_capacity)
	if dock_stock == s and dock_capacity == c:
		return
	dock_stock = s
	dock_capacity = c
	queue_redraw()


func set_dispatcher(value: bool) -> void:
	if dispatcher_hired == value:
		return
	dispatcher_hired = value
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


func yard_bay_center(i: int) -> Vector2:
	if i >= 0 and i < YARD_BAY_POSITIONS.size():
		return YARD_BAY_POSITIONS[i]
	return YARD_BAY_POSITIONS[YARD_BAY_POSITIONS.size() - 1]


func unlocked_yard_bays() -> int:
	return mini(maxi(0, max_yard_levels), YARD_BAY_POSITIONS.size())


## Number of unbuilt yard expansion bays still shown as reserved outlines.
func reserved_yard_bay_count() -> int:
	return maxi(0, unlocked_yard_bays() - maxi(0, yard_level))


func saw_slot_center(i: int) -> Vector2:
	var col := i % 3
	var row := i / 3
	return SAWMILL_CENTER + Vector2(float(col - 1) * 82.0, -40.0 + float(row) * 50.0)


func overflow_warning() -> bool:
	if stack_planks < stack_capacity:
		return false
	for t in saw_timers:
		if int(t) < 0:
			return true
	return false


func _draw() -> void:
	_draw_playfield()
	_draw_pond()
	_draw_yard_bays()
	_draw_sawmill()
	_draw_stack_yard()
	_draw_dock()
	_draw_pads()


# --- terrain ---------------------------------------------------------------

func _draw_playfield() -> void:
	var rect := PLAY_RECT
	# Overscan forest floor so the camera never shows empty space at the edges.
	var overscan := rect.grow(80.0)
	Style.gradient_round_rect(self, overscan, 56.0, Color("#5e9e4c"), Color("#326230"), 8)
	Style.gradient_round_rect(self, rect, 40.0, Color("#6fb35a"), Color("#3d7a37"), 8)
	# Grass clumps and little pines around the border.
	for p in [Vector2(120.0, 470.0), Vector2(970.0, 470.0), Vector2(96.0, 1480.0), Vector2(984.0, 1180.0), Vector2(98.0, 790.0)]:
		_draw_pine(p, 0.9)
	# Central dirt yard.
	var yard := Rect2(96.0, 700.0, 888.0, 690.0)
	Style.gradient_round_rect(self, Rect2(yard.position + Vector2(0.0, 10.0), yard.size), 44.0, Color(0.05, 0.06, 0.10, 0.25), Color(0.05, 0.06, 0.10, 0.18), 8)
	Style.gradient_round_rect(self, yard, 44.0, Color("#dcc49c"), Color("#b39166"), 8)
	Style.outline_round_rect(self, yard, 44.0, Color("#5a4630"), 5.0, 8)
	Style.outline_round_rect(self, yard.grow(-8.0), 38.0, Color(1, 1, 1, 0.16), 2.5, 8)
	# Dirt patches.
	for patch in [Vector2(360.0, 980.0), Vector2(650.0, 1150.0), Vector2(230.0, 1130.0), Vector2(900.0, 760.0)]:
		Style.fill_ellipse(self, patch, Vector2(120.0, 56.0), Color(0.45, 0.34, 0.2, 0.10), 28)
	# Road along the bottom for the truck queue.
	var road := TRUCK_ROAD
	Style.gradient_round_rect(self, Rect2(road.position + Vector2(0.0, 6.0), road.size), 18.0, Color(0.02, 0.02, 0.10, 0.30), Color(0.02, 0.02, 0.10, 0.18), 6)
	Style.gradient_round_rect(self, road, 18.0, Color("#6f7a90"), Color("#454f63"), 6)
	Style.outline_round_rect(self, road, 18.0, Style.OUTLINE_DEEP, 4.5, 6)
	# Road lane edges and dashed center line.
	var edge_color := Color(1, 1, 1, 0.42)
	draw_line(Vector2(road.position.x + 22.0, road.position.y + 12.0), Vector2(road.end.x - 22.0, road.position.y + 12.0), edge_color, 3.0, true)
	draw_line(Vector2(road.position.x + 22.0, road.end.y - 12.0), Vector2(road.end.x - 22.0, road.end.y - 12.0), edge_color, 3.0, true)
	var dash_x := road.position.x + 26.0
	while dash_x < road.end.x - 40.0:
		draw_line(Vector2(dash_x, road.position.y + road.size.y * 0.5), Vector2(dash_x + 38.0, road.position.y + road.size.y * 0.5), Color("#ffd45e"), 5.0, true)
		dash_x += 74.0
	Style.outline_round_rect(self, rect, 40.0, Style.OUTLINE_DEEP, 6.0, 8)
	Style.outline_round_rect(self, rect.grow(-8.0), 33.0, Color(1, 1, 1, 0.18), 3.0, 8)


func _draw_pine(center: Vector2, scale_f: float) -> void:
	var s := scale_f
	Style.fill_ellipse(self, center + Vector2(0.0, 44.0 * s), Vector2(30.0 * s, 9.0 * s), Color(0.05, 0.12, 0.05, 0.28))
	var trunk := Rect2(center.x - 7.0 * s, center.y + 20.0 * s, 14.0 * s, 24.0 * s)
	Style.gradient_round_rect(self, trunk, 4.0 * s, Color("#7a4c2a"), Color("#52311a"), 4)
	for i in 3:
		var w := (46.0 - float(i) * 10.0) * s
		var y := center.y + (26.0 - float(i) * 26.0) * s
		var tri := PackedVector2Array([
			Vector2(center.x, y - 48.0 * s), Vector2(center.x + w, y), Vector2(center.x - w, y),
		])
		Style.gradient_polygon(self, tri, Color("#63b65c").darkened(float(i) * 0.04), Color("#2f7b3a").darkened(float(i) * 0.04))
		draw_polyline(PackedVector2Array([tri[0], tri[1], tri[2], tri[0]]), Color("#1f4b27"), 3.0 * s, true)


# --- river pond ------------------------------------------------------------

func _draw_pond() -> void:
	var river := Rect2(88.0, 446.0, 904.0, 238.0)
	Style.gradient_round_rect(self, Rect2(river.position + Vector2(0.0, 8.0), river.size), 48.0, Color(0.04, 0.18, 0.3, 0.28), Color(0.04, 0.18, 0.3, 0.16), 8)
	Style.gradient_round_rect(self, river, 48.0, Color("#54c4f5"), Color("#1d74c4"), 8)
	Style.outline_round_rect(self, river, 48.0, Color("#0d3c6e"), 5.0, 8)
	# Flume chute feeding the river from the top-left.
	var chute := PackedVector2Array([
		Vector2(92.0, 438.0), Vector2(206.0, 438.0), Vector2(236.0, 486.0), Vector2(124.0, 486.0),
	])
	Style.gradient_polygon(self, chute, Color("#a86f3e"), Color("#7c4a22"))
	draw_polyline(PackedVector2Array([chute[0], chute[1], chute[2], chute[3], chute[0]]), Color("#3c2410"), 4.5, true)
	var chute_water := PackedVector2Array([
		Vector2(116.0, 446.0), Vector2(190.0, 446.0), Vector2(212.0, 476.0), Vector2(138.0, 476.0),
	])
	draw_colored_polygon(chute_water, Color("#7bd6fb"))
	# Wave lines on the river.
	for i in 5:
		var wy := 520.0 + float(i) * 34.0
		var wx := 490.0 + float(i % 2) * 44.0
		while wx < 960.0:
			draw_arc(Vector2(wx, wy), 16.0, PI + 0.35, TAU - 0.35, 10, Color(1, 1, 1, 0.22), 3.0, true)
			wx += 74.0
	# Pond basin.
	Style.fill_ellipse(self, POND_CENTER + Vector2(0.0, 8.0), Vector2(196.0, 116.0), Color(0.05, 0.16, 0.26, 0.26), 32)
	Style.fill_ellipse(self, POND_CENTER, Vector2(190.0, 108.0), Color("#62d3ff"), 36)
	Style.fill_ellipse(self, POND_CENTER + Vector2(0.0, 8.0), Vector2(174.0, 92.0), Color("#2c93dd"), 32)
	Style.outline_round_rect(self, Rect2(POND_CENTER.x - 190.0, POND_CENTER.y - 108.0, 380.0, 216.0), 104.0, Color("#0d3c6e"), 4.5, 12)
	# Floating logs.
	var shown := mini(mini(pond_logs, pond_capacity), POND_LOG_OFFSETS.size())
	for i in shown:
		var off: Vector2 = POND_LOG_OFFSETS[i]
		var lp := POND_CENTER + off
		_draw_floating_log(lp, (float(i % 3) - 1.0) * 0.16)
	# Short dock plank by the pond bank.
	var bank := Rect2(POND_CENTER.x - 26.0, POND_CENTER.y + 86.0, 52.0, 14.0)
	Style.gradient_round_rect(self, bank.grow(3.0), 6.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, bank, 6.0, Color("#d9a468"), Color("#a36b38"), 4)


func _draw_floating_log(c: Vector2, tilt: float) -> void:
	var outline := Style.OUTLINE_DEEP
	var w := 52.0
	var h := 16.0
	var pts := PackedVector2Array([
		c + Vector2(-w * 0.5, -h * 0.5).rotated(tilt),
		c + Vector2(w * 0.5, -h * 0.5).rotated(tilt),
		c + Vector2(w * 0.5, h * 0.5).rotated(tilt),
		c + Vector2(-w * 0.5, h * 0.5).rotated(tilt),
	])
	# Soft water ripple.
	Style.fill_ellipse(self, c + Vector2(0.0, 8.0), Vector2(30.0, 7.0), Color(0.9, 0.98, 1.0, 0.25), 18)
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), outline, 5.0, true)
	Style.gradient_polygon(self, pts, Color("#e2a768"), Color("#a86a34"))
	var end_c := c + Vector2(-w * 0.36, 0.0).rotated(tilt)
	draw_circle(end_c, h * 0.52, outline)
	Style.gradient_circle(self, end_c, h * 0.40, Color("#f5cf99"), Color("#c98e52"))
	draw_arc(end_c, h * 0.18, 0.0, TAU, 10, Color(0.5, 0.3, 0.12, 0.65), 1.6, true)


# --- yard expansion bays ---------------------------------------------------

func _draw_yard_bays() -> void:
	for i in unlocked_yard_bays():
		var c := yard_bay_center(i)
		if i < yard_level:
			_draw_yard_bay(c, i + 1)
		else:
			var slot := Rect2(c.x - 42.0, c.y - 78.0, 84.0, 156.0)
			_draw_reserved_slot(slot, "YARD %d" % (i + 1), Vector2(c.x, c.y - 30.0), 16.0, 16.0, 16.0)


func _draw_yard_bay(c: Vector2, k: int) -> void:
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, c + Vector2(0.0, 86.0), Vector2(56.0, 14.0), Color(0.02, 0.02, 0.10, 0.24))
	var shed := Rect2(c.x - 40.0, c.y - 58.0, 80.0, 132.0)
	Style.gradient_round_rect(self, shed.grow(4.0), 10.0, outline, outline, 6)
	Style.gradient_round_rect(self, shed, 10.0, Color("#e3c08d"), Color("#b6844e"), 6)
	# Plank wall seams.
	for i in 4:
		var sy := shed.position.y + 22.0 + float(i) * 26.0
		draw_line(Vector2(shed.position.x + 8.0, sy), Vector2(shed.end.x - 8.0, sy), Color(0.34, 0.2, 0.09, 0.34), 2.5, true)
	var roof := PackedVector2Array([
		Vector2(c.x - 54.0, c.y - 54.0), Vector2(c.x - 26.0, c.y - 92.0),
		Vector2(c.x + 30.0, c.y - 92.0), Vector2(c.x + 54.0, c.y - 54.0),
	])
	Style.gradient_polygon(self, roof, Color("#d9863d"), Color("#a85820"))
	draw_polyline(PackedVector2Array([roof[0], roof[1], roof[2], roof[3], roof[0]]), outline, 4.5, true)
	# Little window.
	var win := Rect2(c.x - 16.0, c.y - 32.0, 32.0, 24.0)
	Style.gradient_round_rect(self, win.grow(3.0), 6.0, outline, outline, 4)
	Style.gradient_round_rect(self, win, 6.0, Color("#ffe9b5"), Color("#dca54a"), 4)
	draw_line(Vector2(c.x, win.position.y), Vector2(c.x, win.end.y), outline, 2.5, true)
	draw_line(Vector2(win.position.x, c.y - 20.0), Vector2(win.end.x, c.y - 20.0), outline, 2.5, true)


func _draw_reserved_slot(rect: Rect2, label: String, plus_center: Vector2, plus_radius: float, font_size: float = 16.0, radius: float = 16.0) -> void:
	Style.gradient_round_rect(self, rect, radius, Color(1.0, 0.95, 0.78, 0.10), Color(0.9, 0.76, 0.5, 0.06), 6)
	Style.outline_round_rect(self, rect, radius, Color(1.0, 0.97, 0.88, 0.55), 3.0, 8)
	draw_circle(plus_center, plus_radius + 3.0, Color(0.12, 0.07, 0.03, 0.30))
	draw_circle(plus_center, plus_radius, Color(1.0, 0.96, 0.86, 0.20))
	var arm := plus_radius * 0.48
	draw_line(plus_center + Vector2(-arm, 0.0), plus_center + Vector2(arm, 0.0), Color(1, 1, 1, 0.72), 3.2, true)
	draw_line(plus_center + Vector2(0.0, -arm), plus_center + Vector2(0.0, arm), Color(1, 1, 1, 0.72), 3.2, true)
	_text_centered(label, Vector2(rect.position.x + rect.size.x * 0.5, rect.end.y - 10.0), int(font_size), Color(1.0, 0.97, 0.88, 0.76))


func _text_centered(text: String, baseline_center: Vector2, font_size: int, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := Vector2(baseline_center.x - width * 0.5, baseline_center.y)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0.10, 0.06, 0.03, 0.78))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


# --- sawmill ---------------------------------------------------------------

func _draw_sawmill() -> void:
	var c := SAWMILL_CENTER
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, c + Vector2(0.0, 122.0), Vector2(166.0, 30.0), Color(0.10, 0.07, 0.03, 0.28))
	# Shed body with a saw-tooth roof.
	var body := Rect2(c.x - 150.0, c.y - 86.0, 300.0, 190.0)
	Style.gradient_round_rect(self, body.grow(4.0), 12.0, outline, outline, 6)
	Style.gradient_round_rect(self, body, 12.0, Color("#d8b07c"), Color("#9c6b3c"), 6)
	# Vertical wall boards.
	for i in 7:
		var bx := body.position.x + 22.0 + float(i) * 43.0
		draw_line(Vector2(bx, body.position.y + 8.0), Vector2(bx, body.end.y - 8.0), Color(0.34, 0.2, 0.09, 0.24), 2.5, true)
	# Saw-tooth roof.
	var roof := PackedVector2Array([
		Vector2(c.x - 172.0, c.y - 80.0), Vector2(c.x - 96.0, c.y - 142.0),
		Vector2(c.x + 8.0, c.y - 128.0), Vector2(c.x + 88.0, c.y - 142.0),
		Vector2(c.x + 172.0, c.y - 80.0), Vector2(c.x + 148.0, c.y - 66.0),
		Vector2(c.x - 148.0, c.y - 66.0),
	])
	Style.gradient_polygon(self, roof, Color("#7c5a46"), Color("#55392c"))
	draw_polyline(PackedVector2Array([roof[0], roof[1], roof[2], roof[3], roof[4], roof[5], roof[6], roof[0]]), outline, 5.0, true)
	# Sign board "SAWMILL".
	var sign := Rect2(c.x - 78.0, c.y - 62.0, 156.0, 34.0)
	Style.gradient_round_rect(self, sign.grow(3.0), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, sign, 8.0, Color("#fff7e8"), Color("#ead4ae"), 4)
	_text_centered("SAWMILL", Vector2(c.x, c.y - 37.0), 22, Color("#5d3416"))
	# Saw machines.
	for i in saw_slots:
		var sc := saw_slot_center(i)
		var timer := int(saw_timers[i]) if i < saw_timers.size() else 0
		_draw_saw_machine(sc, timer)
	# Reserved saw slots unlocked by the yard tier.
	for i in range(saw_slots, unlocked_saw_slots):
		var sc := saw_slot_center(i)
		var rect := Rect2(sc.x - 30.0, sc.y - 22.0, 60.0, 44.0)
		_draw_reserved_slot(rect, "", sc, 10.0, 12.0, 10.0)
	# Intake log pile at the drop point.
	var lp := SAWMILL_DROP_POINT
	Style.fill_ellipse(self, lp + Vector2(0.0, 28.0), Vector2(48.0, 13.0), Color(0.12, 0.08, 0.04, 0.26))
	var shown := mini(intake_logs, 10)
	if shown == 0:
		Style.outline_round_rect(self, Rect2(lp.x - 38.0, lp.y - 6.0, 76.0, 28.0), 12.0, Color(0.25, 0.16, 0.08, 0.28), 3.0, 6)
	for i in shown:
		var row := i / 4
		var col := i % 4
		var lc := lp + Vector2(-30.0 + float(col) * 20.0, 8.0 - float(row) * 19.0)
		draw_circle(lc, 12.0, outline)
		Style.gradient_circle(self, lc, 9.0, Color("#e7b77f"), Color("#b97a44"))
		draw_arc(lc, 4.5, 0.0, TAU, 12, Color(0.50, 0.30, 0.12, 0.65), 1.8, true)


func _draw_saw_machine(c: Vector2, timer: int) -> void:
	var outline := Style.OUTLINE_DEEP
	var housing := Rect2(c.x - 30.0, c.y - 20.0, 60.0, 40.0)
	Style.gradient_round_rect(self, housing.grow(3.0), 10.0, outline, outline, 4)
	Style.gradient_round_rect(self, housing, 10.0, Color("#8c9ab1"), Color("#566178"), 4)
	# Saw blade.
	var bc := c + Vector2(0.0, -2.0)
	var active := timer > 0
	var ready := timer < 0
	var blade_top := Color("#eef4fc")
	var blade_bottom := Color("#9dacbf")
	if active:
		blade_top = Color("#fff2b0")
		blade_bottom = Color("#e0ae36")
	elif ready:
		blade_top = Color("#c8f7d6")
		blade_bottom = Color("#6bbf87")
	draw_circle(bc, 19.0, outline)
	Style.gradient_circle(self, bc, 15.0, blade_top, blade_bottom)
	for i in 10:
		var ang := TAU * float(i) / 10.0
		var p1 := bc + Vector2(cos(ang), sin(ang)) * 15.0
		var p2 := bc + Vector2(cos(ang + 0.12), sin(ang + 0.12)) * 20.0
		draw_line(p1, p2, outline, 3.2, true)
		draw_line(p1 + Vector2(1.5, 1.5) * (p2 - p1) * 0.2, p2, Color("#dfe8f2"), 1.8, true)
	draw_circle(bc, 6.0, outline)
	Style.gradient_circle(self, bc, 4.0, Color("#ffd45e"), Color("#d89a1c"))
	if active:
		var frac := clampf(float(timer) / float(saw_ticks), 0.0, 1.0)
		Style.gradient_round_rect(self, Rect2(c.x - 26.0, c.y + 24.0, 52.0, 7.0), 3.5, Color("#3c2a12"), Color("#3c2a12"), 3)
		Style.gradient_round_rect(self, Rect2(c.x - 26.0, c.y + 24.0, 52.0 * (1.0 - frac), 7.0), 3.5, Color("#ffd45e"), Color("#e0a224"), 3)
	elif ready:
		# Small warning / ready badge above the machine.
		draw_circle(c + Vector2(24.0, -22.0), 10.0, outline)
		Style.gradient_circle(self, c + Vector2(24.0, -22.0), 7.5, Color("#7ce6a4"), Color("#3fa768"))
		if overflow_warning():
			draw_line(c + Vector2(24.0, -26.0), c + Vector2(24.0, -21.0), outline, 2.5, true)
			draw_circle(c + Vector2(24.0, -18.0), 1.6, outline)


# --- plank stack yard ------------------------------------------------------

func _draw_stack_yard() -> void:
	var c := STACK_CENTER
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, c + Vector2(0.0, 56.0), Vector2(92.0, 24.0), Color(0.12, 0.08, 0.04, 0.28))
	# Pallet base.
	var pallet := Rect2(c.x - 74.0, c.y + 34.0, 148.0, 26.0)
	Style.gradient_round_rect(self, pallet.grow(4.0), 8.0, outline, outline, 5)
	Style.gradient_round_rect(self, pallet, 8.0, Color("#b78450"), Color("#7c522b"), 5)
	for i in 5:
		var sx := pallet.position.x + 16.0 + float(i) * 29.0
		draw_line(Vector2(sx, pallet.position.y + 5.0), Vector2(sx, pallet.end.y - 5.0), Color(0.3, 0.18, 0.08, 0.5), 3.0, true)
	# Tall stack of planks, one visible bundle per stored plank.
	var shown := mini(stack_planks, stack_capacity)
	var layer_h := 17.0
	for i in shown:
		var w := 132.0
		var plank_y := c.y + 26.0 - float(i + 1) * layer_h
		var plank := Rect2(c.x - w * 0.5 + (3.0 if i % 2 == 0 else -3.0), plank_y, w, 12.0)
		Style.gradient_round_rect(self, plank.grow(2.6), 4.0, outline, outline, 4)
		Style.gradient_round_rect(self, plank, 4.0, Color("#f8ddab"), Color("#c89155"), 4)
		draw_line(Vector2(plank.position.x + 8.0, plank.position.y + 4.0), Vector2(plank.end.x - 8.0, plank.position.y + 4.0), Color(1, 1, 1, 0.28), 2.0, true)
		# Plank end rings.
		draw_line(Vector2(plank.position.x + 12.0, plank.position.y + 2.0), Vector2(plank.position.x + 12.0, plank.end.y - 2.0), Color(0.45, 0.28, 0.12, 0.5), 2.0, true)
	# Capacity marker outline behind the stack top.
	var full_top := c.y + 26.0 - float(stack_capacity) * layer_h
	Style.outline_round_rect(self, Rect2(c.x - 70.0, full_top, 140.0, float(stack_capacity) * layer_h), 6.0, Color(1, 1, 1, 0.18), 2.5, 4)
	# Overflow warning triangle above the stack.
	if overflow_warning():
		var wc := Vector2(c.x, full_top - 42.0)
		var tri := PackedVector2Array([
			wc + Vector2(0.0, -30.0), wc + Vector2(30.0, 22.0), wc + Vector2(-30.0, 22.0),
		])
		var tri_out := PackedVector2Array([
			wc + Vector2(0.0, -39.0), wc + Vector2(37.0, 29.0), wc + Vector2(-37.0, 29.0),
		])
		draw_colored_polygon(tri_out, outline)
		Style.gradient_polygon(self, tri, Color("#ff7a86"), Color("#d9344a"))
		draw_line(wc + Vector2(0.0, -14.0), wc + Vector2(0.0, 5.0), outline, 5.0, true)
		draw_circle(wc + Vector2(0.0, 13.0), 3.2, outline)


# --- truck loading dock ----------------------------------------------------

func _draw_dock() -> void:
	var outline := Style.OUTLINE_DEEP
	var desk := DOCK_DESK
	var cx := desk.position.x + desk.size.x * 0.5
	# Truck queue bay markers on the road.
	for i in QUEUE_SLOTS.size():
		var q: Vector2 = QUEUE_SLOTS[i]
		Style.outline_round_rect(self, Rect2(q.x - 70.0, q.y - 30.0, 140.0, 60.0), 12.0, Color(1, 1, 1, 0.28), 3.0, 4)
	# Shadow and body of the loading dock.
	Style.fill_ellipse(self, Vector2(cx, desk.end.y + 10.0), Vector2(166.0, 22.0), Color(0.08, 0.06, 0.04, 0.28))
	Style.gradient_round_rect(self, Rect2(desk.position + Vector2(0.0, 8.0), desk.size), 14.0, Color(0.02, 0.02, 0.10, 0.30), Color(0.02, 0.02, 0.10, 0.20), 6)
	Style.gradient_round_rect(self, desk.grow(4.0), 14.0, outline, outline, 6)
	Style.gradient_round_rect(self, desk, 14.0, Color("#b97a45"), Color("#7c4a22"), 6)
	# Dock top slab.
	var top := Rect2(desk.position.x - 6.0, desk.position.y, desk.size.x + 12.0, 22.0)
	Style.gradient_round_rect(self, top.grow(3.0), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, top, 8.0, Color("#e2ae74"), Color("#b57c46"), 4)
	# Front panels.
	for i in 5:
		var px := desk.position.x + 24.0 + float(i) * 56.0
		draw_line(Vector2(px, desk.position.y + 26.0), Vector2(px, desk.end.y - 8.0), Color(0.32, 0.18, 0.08, 0.34), 3.0, true)
	# Stored planks on top of the dock.
	var shown := mini(dock_stock, 10)
	for i in shown:
		var ix := desk.position.x + 28.0 + float(i % 5) * 42.0
		var iy := desk.position.y - 4.0 - float(i / 5) * 12.0
		var plank := Rect2(ix, iy - 8.0, 34.0, 7.0)
		Style.gradient_round_rect(self, plank.grow(1.8), 3.0, outline, outline, 3)
		Style.gradient_round_rect(self, plank, 3.0, Color("#f8ddab"), Color("#c89155"), 3)
	# Sign "TRUCK DOCK".
	var sign := Rect2(cx - 74.0, desk.end.y - 30.0, 148.0, 28.0)
	Style.gradient_round_rect(self, sign.grow(2.5), 7.0, outline, outline, 4)
	Style.gradient_round_rect(self, sign, 7.0, Color("#fff7e8"), Color("#ead4ae"), 4)
	_text_centered("TRUCK DOCK", Vector2(cx, desk.end.y - 10.0), 18, Color("#5d3416"))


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
