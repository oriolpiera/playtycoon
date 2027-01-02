class_name LumberWorldView
extends Node2D
## Painted isometric river-furniture-mill world for Lumber Tycoon. The board is
## projected with LumberIso (isometric diamond floor, diagonal river chute and
## waterfall, diagonal pedestrian plaza and truck road), with upright sprites
## placed on logical tiles: sawmill, plank stack, two-bench workshop, people
## shop counter, truck dock, yard bays and in-world purchase pads.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/lumber/lumber_art.gd")
const Iso := preload("res://games/lumber/lumber_iso.gd")

const PLAY_RECT := Rect2(64.0, 388.0, 952.0, 1180.0)
const POND_CENTER := Vector2(252.0, 624.0)
const POND_RADIUS := 112.0
const RIVER_BAND := [
	Vector2(520.8, 456.0), Vector2(588.0, 489.6), Vector2(55.2, 756.0), Vector2(-12.0, 722.4),
]
const RIVER_LOG_START := Vector2(530.4, 484.8)
const RIVER_LOG_END := Vector2(21.6, 739.2)
const RIVER_CENTER := Vector2(276.0, 612.0)
const DAM_WALL_RECT := Rect2(-10.8, -0.75, 1.6, 0.55)
const BOARD_CORNERS := [
	Vector2(540.0, 240.0), Vector2(1980.0, 960.0), Vector2(540.0, 1680.0), Vector2(-900.0, 960.0),
]
const PLAZA_POLYGON := [
	Vector2(223.2, 1233.6), Vector2(482.4, 1363.2), Vector2(367.2, 1420.8), Vector2(108.0, 1291.2),
]
const ROAD_POLYGON := [
	Vector2(1039.2, 1257.6), Vector2(1096.8, 1286.4), Vector2(722.4, 1473.6), Vector2(664.8, 1444.8),
]
const ROAD_CENTER_A := Vector2(1068.0, 1272.0)
const ROAD_CENTER_B := Vector2(693.6, 1459.2)
const SAWMILL_CENTER := Vector2(540.0, 792.0)
const SAWMILL_DROP_POINT := Vector2(444.0, 816.0)
const SAWMILL_WORKER_POS := Vector2(650.0, 872.0)
const SAWMILL_RADIUS := 112.0
const STACK_CENTER := Vector2(828.0, 936.0)
const STACK_RADIUS := 104.0
const CHAIR_BENCH_POS := Vector2(156.0, 1080.0)
const TABLE_BENCH_POS := Vector2(300.0, 1152.0)
const BENCH_RADIUS := 62.0
const WORKSHOP_POLYGON := [
	Vector2(175.2, 1036.8), Vector2(376.8, 1137.6), Vector2(271.2, 1190.4), Vector2(69.6, 1089.6),
]
const SHOP_COUNTER_CENTER := Vector2(252.0, 1296.0)
const SHOP_COUNTER_RADIUS := 110.0
const SHOP_DESK_U0 := 3.0
const SHOP_DESK_V0 := 9.0
const SHOP_DESK_U1 := 5.0
const SHOP_DESK_V1 := 11.0
const SHOP_DESK := Rect2(156.0, 1248.0, 192.0, 96.0)
const SHOP_QUEUE_SLOTS := [
	Vector2(309.6, 1324.8), Vector2(343.2, 1341.6), Vector2(376.8, 1358.4), Vector2(410.4, 1375.2),
]
const DOCK_CENTER := Vector2(756.0, 1312.8)
const DOCK_RADIUS := 112.0
const DOCK_DESK_U0 := 8.5
const DOCK_DESK_V0 := 4.0
const DOCK_DESK_U1 := 10.7
const DOCK_DESK_V1 := 6.2
const DOCK_DESK := Rect2(650.4, 1260.0, 211.2, 105.6)
const DOCK_DROP_POINT := Vector2(756.0, 1288.0)
const DOCK_WORKER_POS := Vector2(885.0, 1235.0)
const TRUCK_QUEUE_SLOTS := [
	Vector2(972.0, 1320.0), Vector2(914.4, 1348.8), Vector2(856.8, 1377.6), Vector2(799.2, 1406.4),
]
const YARD_BAY_POSITIONS := [
	Vector2(684.0, 1128.0), Vector2(780.0, 1128.0),
]
const PAD_SIZE := Vector2(140.0, 74.0)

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
var plank_stack := 0
var plank_capacity := 6
var chairs := 0
var chair_capacity := 4
var tables := 0
var table_capacity := 4
var chair_timer := 0
var table_timer := 0
var chair_ticks := 8
var table_ticks := 16
var dam_bought := false
var pads: Array = []
var _pads_sig := ""


func configure(
		p_yard_level: int, p_saw_slots: int, p_unlocked_saws: int,
		p_pond_logs: int, p_pond_capacity: int, p_intake_logs: int, p_intake_capacity: int,
		p_stack: int, p_stack_capacity: int,
		p_chairs: int, p_chair_capacity: int, p_tables: int, p_table_capacity: int,
		p_chair_timer: int, p_table_timer: int,
		p_saw_timers: Array, p_saw_ticks: int, p_chair_ticks: int, p_table_ticks: int,
		p_max_yard_levels: int = 0) -> void:
	yard_level = maxi(0, p_yard_level)
	max_yard_levels = maxi(p_max_yard_levels, yard_level)
	saw_slots = maxi(0, p_saw_slots)
	unlocked_saw_slots = maxi(0, p_unlocked_saws)
	pond_logs = maxi(0, p_pond_logs)
	pond_capacity = maxi(1, p_pond_capacity)
	intake_logs = maxi(0, p_intake_logs)
	intake_capacity = maxi(1, p_intake_capacity)
	plank_stack = maxi(0, p_stack)
	plank_capacity = maxi(1, p_stack_capacity)
	chairs = maxi(0, p_chairs)
	chair_capacity = maxi(1, p_chair_capacity)
	tables = maxi(0, p_tables)
	table_capacity = maxi(1, p_table_capacity)
	chair_timer = p_chair_timer
	table_timer = p_table_timer
	saw_timers = p_saw_timers.duplicate()
	saw_ticks = maxi(1, p_saw_ticks)
	chair_ticks = maxi(1, p_chair_ticks)
	table_ticks = maxi(1, p_table_ticks)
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
	if plank_stack == s and plank_capacity == c:
		return
	plank_stack = s
	plank_capacity = c
	queue_redraw()


func set_shop(p_chairs: int, p_chair_capacity: int, p_chair_timer: int) -> void:
	var s := maxi(0, p_chairs)
	var c := maxi(1, p_chair_capacity)
	if chairs == s and chair_capacity == c and chair_timer == p_chair_timer:
		return
	chairs = s
	chair_capacity = c
	chair_timer = p_chair_timer
	queue_redraw()


func set_dam(value: bool) -> void:
	if dam_bought == value:
		return
	dam_bought = value
	queue_redraw()


func set_dock(p_tables: int, p_table_capacity: int, p_table_timer: int) -> void:
	var s := maxi(0, p_tables)
	var c := maxi(1, p_table_capacity)
	if tables == s and table_capacity == c and table_timer == p_table_timer:
		return
	tables = s
	table_capacity = c
	table_timer = p_table_timer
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


static func river_log_point(progress: float) -> Vector2:
	return RIVER_LOG_START.lerp(RIVER_LOG_END, clampf(progress, 0.0, 1.0))


func overflow_warning() -> bool:
	if plank_stack < plank_capacity:
		return false
	for t in saw_timers:
		if int(t) < 0:
			return true
	return false


func _draw() -> void:
	_draw_playfield()
	_draw_river_backdrop()
	_draw_yard_bays()
	_draw_sawmill()
	_draw_stack_yard()
	_draw_workshop()
	_draw_shop_counter()
	_draw_truck_dock()
	_draw_pads()


# --- terrain ---------------------------------------------------------------

func _draw_playfield() -> void:
	var rect := PLAY_RECT
	var overscan := rect.grow(80.0)
	Style.gradient_round_rect(self, overscan, 56.0, Color("#5e9e4c"), Color("#326230"), 8)
	Style.gradient_round_rect(self, rect, 40.0, Color("#6fb35a"), Color("#3d7a37"), 8)
	var board := PackedVector2Array(BOARD_CORNERS)
	Style.gradient_polygon(self, board, Color("#e2cca5"), Color("#b08b5b"))
	# Visible alternating iso tiles.
	for u in range(-15, 15):
		for v in range(-15, 15):
			var c := Iso.iso(float(u) + 0.5, float(v) + 0.5)
			if not rect.grow(100.0).has_point(c):
				continue
			if (u + v) % 2 == 0:
				var tile := Iso.tile_polygon(float(u) + 0.5, float(v) + 0.5)
				draw_colored_polygon(tile, Color(1.0, 0.94, 0.78, 0.09))
	# Iso grid lines across the board bounds.
	for k in range(-15, 16):
		draw_line(Iso.iso(float(k), -15.0), Iso.iso(float(k), 15.0), Color(0.35, 0.25, 0.12, 0.16), 2.0, true)
		draw_line(Iso.iso(-15.0, float(k)), Iso.iso(15.0, float(k)), Color(0.35, 0.25, 0.12, 0.16), 2.0, true)
	draw_polyline(PackedVector2Array([board[0], board[1], board[2], board[3], board[0]]), Color("#5a4630"), 6.0, true)
	# Isometric pedestrian plaza.
	var plaza := PackedVector2Array(PLAZA_POLYGON)
	Style.gradient_polygon(self, plaza, Color("#d5bb95"), Color("#a5845b"))
	draw_polyline(PackedVector2Array([plaza[0], plaza[1], plaza[2], plaza[3], plaza[0]]), Color("#5a4630"), 4.5, true)
	for k in range(1, 3):
		var t := float(k) / 3.0
		draw_line(plaza[0].lerp(plaza[1], t), plaza[3].lerp(plaza[2], t), Color(0.35, 0.25, 0.12, 0.22), 2.5, true)
		draw_line(plaza[0].lerp(plaza[3], t), plaza[1].lerp(plaza[2], t), Color(0.35, 0.25, 0.12, 0.22), 2.5, true)
	# Isometric truck road.
	var road := PackedVector2Array(ROAD_POLYGON)
	Style.gradient_polygon(self, road, Color("#6f7a90"), Color("#454f63"))
	draw_polyline(PackedVector2Array([road[0], road[1], road[2], road[3], road[0]]), Style.OUTLINE_DEEP, 4.5, true)
	var edge_l_a := road[0].lerp(road[3], 0.04)
	var edge_l_b := road[1].lerp(road[2], 0.04)
	var edge_r_a := road[0].lerp(road[3], 0.96)
	var edge_r_b := road[1].lerp(road[2], 0.96)
	draw_line(edge_l_a, edge_l_b, Color(1, 1, 1, 0.42), 3.0, true)
	draw_line(edge_r_a, edge_r_b, Color(1, 1, 1, 0.42), 3.0, true)
	for k in 8:
		var t0 := 0.04 + float(k) * 0.12
		var t1 := t0 + 0.06
		if t1 > 0.98:
			break
		draw_line(ROAD_CENTER_A.lerp(ROAD_CENTER_B, t0), ROAD_CENTER_A.lerp(ROAD_CENTER_B, t1), Color("#ffd45e"), 5.0, true)
	for p in [Vector2(110.0, 430.0), Vector2(976.0, 430.0), Vector2(92.0, 1430.0), Vector2(990.0, 1500.0), Vector2(94.0, 1020.0), Vector2(996.0, 760.0)]:
		_draw_pine(p, 0.8)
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


# --- river backdrop (logs/foam are animated in LumberRiverFlow) ------------

func _draw_river_backdrop() -> void:
	var river := PackedVector2Array(RIVER_BAND)
	Style.gradient_polygon(self, river, Color("#56c8f7"), Color("#1f78c8"))
	draw_polyline(PackedVector2Array([river[0], river[1], river[2], river[3], river[0]]), Color("#0d3c6e"), 5.0, true)
	for k in range(1, 4):
		var t := float(k) / 4.0
		draw_line(river[0].lerp(river[1], t), river[3].lerp(river[2], t), Color(1, 1, 1, 0.15), 4.0, true)
	# River bank rocks along the diagonal channel.
	for rock in [Vector2(566.0, 492.0), Vector2(430.0, 592.0), Vector2(328.0, 628.0), Vector2(474.0, 474.0)]:
		Style.fill_ellipse(self, rock + Vector2(0.0, 6.0), Vector2(24.0, 8.0), Color(0.1, 0.1, 0.12, 0.22), 16)
		Style.gradient_circle(self, rock, 16.0, Color("#c9c6be"), Color("#8a8882"))
		Style.fill_ellipse(self, rock + Vector2(-4.0, -5.0), Vector2(7.0, 4.0), Color(1, 1, 1, 0.35))
	# The dam upgrade turns the lower river into a pond and blocks the flow.
	var dam_spill := Rect2(POND_CENTER.x - 190.0, POND_CENTER.y - 92.0, 380.0, 184.0)
	if dam_bought:
		Style.fill_ellipse(self, POND_CENTER + Vector2(0.0, 8.0), Vector2(196.0, 98.0), Color(0.05, 0.16, 0.26, 0.24), 32)
		Style.fill_ellipse(self, POND_CENTER, Vector2(190.0, 92.0), Color("#62d3ff"), 36)
		Style.fill_ellipse(self, POND_CENTER + Vector2(0.0, 8.0), Vector2(174.0, 78.0), Color("#2c93dc"), 32)
		Style.outline_round_rect(self, dam_spill, 86.0, Color("#0d3c6e"), 4.5, 12)
		var bank := Rect2(POND_CENTER.x - 26.0, POND_CENTER.y + 84.0, 52.0, 13.0)
		Style.gradient_round_rect(self, bank.grow(3.0), 6.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, bank, 6.0, Color("#d9a468"), Color("#a36b38"), 4)
		# Wooden dam wall across the river channel downstream of the pond.
		var dam_art := Art.texture("lumber_dam")
		if dam_art != null:
			Art.draw_bottom_centered(self, dam_art, Vector2(88.0, 742.0), 96.0)
		else:
			var wall_top := Iso.rect_polygon(DAM_WALL_RECT.position.x, DAM_WALL_RECT.position.y, DAM_WALL_RECT.end.x, DAM_WALL_RECT.end.y)
			_draw_iso_prism(wall_top, 16.0, Color("#c08a52"), Color("#9c6a38"), Color("#7f5329"), Color("#664221"), 4.0)
			for i in 3:
				var post := wall_top[0].lerp(wall_top[1], float(i) / 2.0) + Vector2(0.0, -18.0)
				Style.gradient_round_rect(self, Rect2(post.x - 5.0, post.y, 10.0, 28.0), 4.0, Color("#6f4a24"), Color("#4d3116"), 4)


# --- yard expansion bays ---------------------------------------------------

func _draw_yard_bays() -> void:
	for i in unlocked_yard_bays():
		var c := yard_bay_center(i)
		if i < yard_level:
			_draw_yard_bay(c, i + 1)
		else:
			_draw_reserved_bay(c, i + 1)


func _draw_reserved_bay(c: Vector2, k: int) -> void:
	var pts := _diamond_points(c, 54.0, 27.0)
	draw_colored_polygon(pts, Color(1.0, 0.95, 0.78, 0.12))
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(1.0, 0.97, 0.88, 0.60), 3.0, true)
	draw_circle(c + Vector2(0.0, -2.0), 15.0, Color(0.12, 0.07, 0.03, 0.30))
	draw_circle(c + Vector2(0.0, -2.0), 11.5, Color(1.0, 0.96, 0.86, 0.22))
	draw_line(c + Vector2(-6.0, -2.0), c + Vector2(6.0, -2.0), Color(1, 1, 1, 0.75), 3.0, true)
	draw_line(c + Vector2(0.0, -8.0), c + Vector2(0.0, 4.0), Color(1, 1, 1, 0.75), 3.0, true)
	_text_centered("YARD %d" % k, c + Vector2(0.0, 52.0), 15, Color(1.0, 0.97, 0.88, 0.80))


func _draw_yard_bay(c: Vector2, k: int) -> void:
	var outline := Style.OUTLINE_DEEP
	var bay_tex := Art.texture("lumber_yard_bay")
	if bay_tex != null:
		draw_colored_polygon(_diamond_points(c + Vector2(0.0, 18.0), 48.0, 24.0), Color(0.08, 0.06, 0.04, 0.18))
		var art_w := 104.0
		var art_h := art_w * float(bay_tex.get_height()) / float(bay_tex.get_width())
		Art.draw_bottom_centered(self, bay_tex, c + Vector2(0.0, 24.0), art_h)
		return
	_draw_iso_prism(_diamond_points(c + Vector2(0.0, 14.0), 56.0, 28.0), 8.0, Color("#d9b07a"), Color("#b78a55"), Color("#9a6f42"), Color("#7d5630"), 4.0)
	var walls := _diamond_points(c + Vector2(0.0, -18.0), 38.0, 19.0)
	_draw_iso_prism(walls, 32.0, Color("#ecd3a8"), Color("#c9a270"), Color("#b88850"), Color("#8f653b"), 4.0)
	var roof := _diamond_points(c + Vector2(0.0, -40.0), 46.0, 23.0)
	_draw_iso_prism(roof, 8.0, Color("#e09a54"), Color("#c27a35"), Color("#a75f28"), Color("#87491c"), 4.0)
	var win := Rect2(c.x - 8.0, c.y + 0.0, 16.0, 14.0)
	Style.gradient_round_rect(self, win.grow(2.0), 4.0, outline, outline, 3)
	Style.gradient_round_rect(self, win, 4.0, Color("#ffe9b5"), Color("#dca54a"), 3)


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
	# 3x3 tile footprint shadow/grounding diamond.
	draw_colored_polygon(_diamond_points(c + Vector2(0.0, 4.0), 146.0, 73.0), Color(0.08, 0.06, 0.04, 0.22))
	var sawmill_art := Art.texture("lumber_sawmill")
	if sawmill_art != null:
		var art_w := 288.0
		var art_h := art_w * float(sawmill_art.get_height()) / float(sawmill_art.get_width())
		Art.draw_bottom_centered(self, sawmill_art, c + Vector2(0.0, 72.0), art_h)
		_draw_saw_status_pips(c)
	else:
		var body := Rect2(c.x - 150.0, c.y - 112.0, 300.0, 184.0)
		Style.gradient_round_rect(self, body.grow(4.0), 12.0, outline, outline, 6)
		Style.gradient_round_rect(self, body, 12.0, Color("#d8b07c"), Color("#9c6b3c"), 6)
		for i in 7:
			var bx := body.position.x + 22.0 + float(i) * 43.0
			draw_line(Vector2(bx, body.position.y + 8.0), Vector2(bx, body.end.y - 8.0), Color(0.34, 0.2, 0.09, 0.24), 2.5, true)
		var roof := PackedVector2Array([
			Vector2(c.x - 172.0, c.y - 106.0), Vector2(c.x - 96.0, c.y - 168.0),
			Vector2(c.x + 8.0, c.y - 154.0), Vector2(c.x + 88.0, c.y - 168.0),
			Vector2(c.x + 172.0, c.y - 106.0), Vector2(c.x + 148.0, c.y - 92.0),
			Vector2(c.x - 148.0, c.y - 92.0),
		])
		Style.gradient_polygon(self, roof, Color("#7c5a46"), Color("#55392c"))
		draw_polyline(PackedVector2Array([roof[0], roof[1], roof[2], roof[3], roof[4], roof[5], roof[6], roof[0]]), outline, 5.0, true)
		var sign := Rect2(c.x - 78.0, c.y - 88.0, 156.0, 34.0)
		Style.gradient_round_rect(self, sign.grow(3.0), 8.0, outline, outline, 4)
		Style.gradient_round_rect(self, sign, 8.0, Color("#fff7e8"), Color("#ead4ae"), 4)
		_text_centered("SAWMILL", Vector2(c.x, c.y - 63.0), 22, Color("#5d3416"))
		for i in saw_slots:
			var sc := saw_slot_center(i)
			var timer := int(saw_timers[i]) if i < saw_timers.size() else 0
			_draw_saw_machine(sc, timer)
		for i in range(saw_slots, unlocked_saw_slots):
			var sc2 := saw_slot_center(i)
			var rect := Rect2(sc2.x - 30.0, sc2.y - 22.0, 60.0, 44.0)
			_draw_reserved_slot(rect, "", sc2, 10.0, 12.0, 10.0)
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


func _draw_saw_status_pips(c: Vector2) -> void:
	var span := 24.0
	var start_x := c.x - float(maxi(1, saw_slots) - 1) * span * 0.5
	for i in saw_slots:
		var p := Vector2(start_x + float(i) * span, c.y + 86.0)
		var timer := int(saw_timers[i]) if i < saw_timers.size() else 0
		var col := Color("#9aa7bd")
		if timer > 0:
			col = Color("#ffd45e")
		elif timer < 0:
			col = Color("#7ce6a4")
		draw_circle(p, 9.0, Style.OUTLINE_DEEP)
		Style.gradient_circle(self, p, 6.5, col.lightened(0.2), col.darkened(0.15))


func _draw_saw_machine(c: Vector2, timer: int) -> void:
	var outline := Style.OUTLINE_DEEP
	var housing := Rect2(c.x - 30.0, c.y - 20.0, 60.0, 40.0)
	Style.gradient_round_rect(self, housing.grow(3.0), 10.0, outline, outline, 4)
	Style.gradient_round_rect(self, housing, 10.0, Color("#8c9ab1"), Color("#566178"), 4)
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
		draw_circle(c + Vector2(24.0, -22.0), 10.0, outline)
		Style.gradient_circle(self, c + Vector2(24.0, -22.0), 7.5, Color("#7ce6a4"), Color("#3fa768"))


# --- plank stack yard ------------------------------------------------------

func _draw_stack_yard() -> void:
	var c := STACK_CENTER
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, c + Vector2(0.0, 56.0), Vector2(92.0, 24.0), Color(0.12, 0.08, 0.04, 0.28))
	var shown := mini(plank_stack, plank_capacity)
	var stack_tex := Art.texture("lumber_plank_stack")
	if shown > 0 and stack_tex != null:
		var base_anchor := c + Vector2(0.0, 76.0)
		var art_height := 44.0 + float(shown) * 24.0
		Art.draw_bottom_centered(self, stack_tex, base_anchor, art_height)
		var full_top_art := base_anchor.y - (44.0 + float(plank_capacity) * 24.0)
		_draw_stack_capacity_and_warning(c, full_top_art)
	else:
		var pallet_top := _diamond_points(c + Vector2(0.0, 52.0), 76.0, 28.0)
		_draw_iso_prism(pallet_top, 10.0, Color("#c99761"), Color("#a87745"), Color("#8a5b30"), Color("#6f4522"), 4.0)
		var layer_h := 16.0
		for i in shown:
			var center := c + Vector2(0.0, 44.0 - float(i) * layer_h)
			_draw_iso_prism(_diamond_points(center, 66.0, 24.0), 9.0, Color("#f8ddab"), Color("#d9ab6d"), Color("#c08a4e"), Color("#9c6c39"), 3.0)
		var full_top := c.y + 44.0 - float(plank_capacity) * layer_h - 24.0
		_draw_stack_capacity_and_warning(c, full_top)


func _draw_stack_capacity_and_warning(c: Vector2, full_top: float) -> void:
	var outline := Style.OUTLINE_DEEP
	var cap_pts := _diamond_points(Vector2(c.x, full_top), 70.0, 26.0)
	draw_polyline(PackedVector2Array([cap_pts[0], cap_pts[1], cap_pts[2], cap_pts[3], cap_pts[0]]), Color(1, 1, 1, 0.20), 2.5, true)
	if overflow_warning():
		var wc := Vector2(c.x, full_top - 42.0)
		var tri := PackedVector2Array([wc + Vector2(0.0, -30.0), wc + Vector2(30.0, 22.0), wc + Vector2(-30.0, 22.0)])
		var tri_out := PackedVector2Array([wc + Vector2(0.0, -39.0), wc + Vector2(37.0, 29.0), wc + Vector2(-37.0, 29.0)])
		draw_colored_polygon(tri_out, outline)
		Style.gradient_polygon(self, tri, Color("#ff7a86"), Color("#d9344a"))
		draw_line(wc + Vector2(0.0, -14.0), wc + Vector2(0.0, 5.0), outline, 5.0, true)
		draw_circle(wc + Vector2(0.0, 13.0), 3.2, outline)


# --- furniture workshop ----------------------------------------------------

func _draw_workshop() -> void:
	var top := PackedVector2Array(WORKSHOP_POLYGON)
	_draw_iso_prism(top, 14.0, Color("#ecd3a8"), Color("#d1af7d"), Color("#b88d5a"), Color("#9c7243"), 4.5)
	for k in range(1, 3):
		var t := float(k) / 3.0
		draw_line(top[0].lerp(top[1], t), top[3].lerp(top[2], t), Color(0.35, 0.25, 0.12, 0.20), 2.5, true)
		draw_line(top[0].lerp(top[3], t), top[1].lerp(top[2], t), Color(0.35, 0.25, 0.12, 0.20), 2.5, true)
	var workshop_tex := Art.texture("lumber_workshop")
	if workshop_tex != null:
		# 2x2 tile footprint centred on logical (-2.5, 4.5) -> screen (204, 1008)
		var wc := Vector2(204.0, 1008.0)
		draw_colored_polygon(_diamond_points(wc + Vector2(0.0, 3.0), 98.0, 49.0), Color(0.08, 0.06, 0.04, 0.18))
		var art_w := 197.0
		var art_h := art_w * float(workshop_tex.get_height()) / float(workshop_tex.get_width())
		Art.draw_bottom_centered(self, workshop_tex, wc + Vector2(0.0, 48.0), art_h)
	else:
		var sign := Rect2(top[0].x - 6.0, top[0].y - 30.0, 118.0, 26.0)
		Style.gradient_round_rect(self, sign.grow(3.0), 7.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, sign, 7.0, Color("#fff7e8"), Color("#ead4ae"), 4)
		_text_centered("WORKSHOP", Vector2(sign.position.x + sign.size.x * 0.5, sign.position.y + 18.0), 14, Color("#5d3416"))
	_draw_chair_bench(CHAIR_BENCH_POS, chair_timer, chair_ticks)
	_draw_table_bench(TABLE_BENCH_POS, table_timer, table_ticks)


func _draw_chair_bench(c: Vector2, timer: int, ticks: int) -> void:
	var outline := Style.OUTLINE_DEEP
	_draw_iso_prism(_diamond_points(c + Vector2(0.0, 2.0), 58.0, 26.0), 16.0, Color("#d9a468"), Color("#b07a44"), Color("#9c6a38"), Color("#7c522b"), 4.0)
	_draw_chair_icon(Vector2(c.x, c.y - 18.0), 1.0, false)
	_text_centered("CHAIR", Vector2(c.x, c.y + 52.0), 13, Color("#5d3416"))
	if timer > 0:
		var frac := clampf(1.0 - float(timer) / float(maxi(1, ticks)), 0.0, 1.0)
		Style.gradient_round_rect(self, Rect2(c.x - 32.0, c.y - 58.0, 64.0, 8.0), 4.0, Color("#3c2a12"), Color("#3c2a12"), 3)
		Style.gradient_round_rect(self, Rect2(c.x - 32.0, c.y - 58.0, 64.0 * frac, 8.0), 4.0, Color("#ffd45e"), Color("#e0a224"), 3)
	elif timer < 0:
		draw_circle(Vector2(c.x + 30.0, c.y - 42.0), 10.0, outline)
		Style.gradient_circle(self, Vector2(c.x + 30.0, c.y - 42.0), 7.5, Color("#ffb86a"), Color("#e08b2e"))


func _draw_table_bench(c: Vector2, timer: int, ticks: int) -> void:
	var outline := Style.OUTLINE_DEEP
	_draw_iso_prism(_diamond_points(c + Vector2(0.0, 2.0), 62.0, 28.0), 16.0, Color("#d9a468"), Color("#b07a44"), Color("#9c6a38"), Color("#7c522b"), 4.0)
	_draw_table_icon(Vector2(c.x, c.y - 18.0), 1.0)
	_text_centered("TABLE", Vector2(c.x, c.y + 54.0), 13, Color("#5d3416"))
	if timer > 0:
		var frac := clampf(1.0 - float(timer) / float(maxi(1, ticks)), 0.0, 1.0)
		Style.gradient_round_rect(self, Rect2(c.x - 32.0, c.y - 62.0, 64.0, 8.0), 4.0, Color("#3c2a12"), Color("#3c2a12"), 3)
		Style.gradient_round_rect(self, Rect2(c.x - 32.0, c.y - 62.0, 64.0 * frac, 8.0), 4.0, Color("#ffd45e"), Color("#e0a224"), 3)
	elif timer < 0:
		draw_circle(Vector2(c.x + 30.0, c.y - 46.0), 10.0, outline)
		Style.gradient_circle(self, Vector2(c.x + 30.0, c.y - 46.0), 7.5, Color("#ffb86a"), Color("#e08b2e"))


func _draw_chair_icon(c: Vector2, s: float, small: bool = true) -> void:
	var chair_art := Art.texture("lumber_chair")
	if chair_art != null:
		Art.draw_centered(self, chair_art, c, 48.0 * s)
		return
	var outline := Style.OUTLINE_DEEP
	var w := 30.0 * s
	var h := 30.0 * s
	var back := Rect2(c.x - w * 0.42, c.y - h * 0.55, w * 0.26, h * 0.72)
	Style.gradient_round_rect(self, back.grow(2.2), 4.0, outline, outline, 4)
	Style.gradient_round_rect(self, back, 4.0, Color("#f0c28a"), Color("#b5773f"), 4)
	var seat := Rect2(c.x - w * 0.48, c.y + h * 0.02, w * 0.96, h * 0.26)
	Style.gradient_round_rect(self, seat.grow(2.2), 4.0, outline, outline, 4)
	Style.gradient_round_rect(self, seat, 4.0, Color("#f6cf9a"), Color("#c0854a"), 4)
	for lx in [-0.36, 0.22]:
		var leg := Rect2(c.x + w * lx, c.y + h * 0.26, w * 0.14, h * 0.32)
		Style.gradient_round_rect(self, leg, 3.0, Color("#c98f59"), Color("#8a562b"), 4)


func _draw_table_icon(c: Vector2, s: float) -> void:
	var table_art := Art.texture("lumber_table")
	if table_art != null:
		Art.draw_centered(self, table_art, c, 40.0 * s)
		return
	var outline := Style.OUTLINE_DEEP
	var w := 54.0 * s
	var h := 8.0 * s
	var top := Rect2(c.x - w * 0.5, c.y - h * 0.5, w, h)
	Style.gradient_round_rect(self, top.grow(2.4), 4.0, outline, outline, 4)
	Style.gradient_round_rect(self, top, 4.0, Color("#f6cf9a"), Color("#c0854a"), 4)
	for lx in [-0.42, 0.34]:
		var leg := Rect2(c.x + w * lx, c.y + h * 0.4, w * 0.10, h * 2.2)
		Style.gradient_round_rect(self, leg, 3.0, Color("#c98f59"), Color("#8a562b"), 4)


# --- people shop counter ---------------------------------------------------

func _draw_shop_counter() -> void:
	var outline := Style.OUTLINE_DEEP
	var shop_tex := Art.texture("lumber_shop")
	if shop_tex != null:
		var c := SHOP_COUNTER_CENTER
		draw_colored_polygon(_diamond_points(c + Vector2(0.0, 3.0), 98.0, 49.0), Color(0.08, 0.06, 0.04, 0.18))
		var art_w := 196.0
		var art_h := art_w * float(shop_tex.get_height()) / float(shop_tex.get_width())
		Art.draw_bottom_centered(self, shop_tex, c + Vector2(0.0, 48.0), art_h)
		for i in SHOP_QUEUE_SLOTS.size():
			_draw_ground_marker(SHOP_QUEUE_SLOTS[i], 26.0, 13.0, Color(1, 1, 1, 0.36))
		return
	for i in SHOP_QUEUE_SLOTS.size():
		_draw_ground_marker(SHOP_QUEUE_SLOTS[i], 26.0, 13.0, Color(1, 1, 1, 0.36))
	var top := Iso.rect_polygon(SHOP_DESK_U0, SHOP_DESK_V0, SHOP_DESK_U1, SHOP_DESK_V1)
	_draw_iso_prism(top, 34.0, Color("#e0b779"), Color("#c08b50"), Color("#9a6d3c"), Color("#7c5529"), 4.5)
	draw_line(top[3] + Vector2(0.0, 10.0), top[2] + Vector2(0.0, 10.0), Color("#4f9a6b"), 5.0, true)
	draw_line(top[2] + Vector2(0.0, 10.0), top[1] + Vector2(0.0, 10.0), Color("#3f8258"), 5.0, true)
	var top_center := _quad_center(top)
	var shown := mini(chairs, 8)
	for i in shown:
		var ix := top_center.x + (float(i) - float(maxi(0, shown - 1)) * 0.5) * 26.0
		var iy := top_center.y - 18.0 + (6.0 if i % 2 == 1 else 0.0)
		_draw_chair_icon(Vector2(ix, iy), 0.72, false)
	var sign := Rect2(top[2].x - 48.0, top[2].y + 12.0, 96.0, 24.0)
	Style.gradient_round_rect(self, sign.grow(2.5), 7.0, outline, outline, 4)
	Style.gradient_round_rect(self, sign, 7.0, Color("#fff7e8"), Color("#ead4ae"), 4)
	_text_centered("SHOP", Vector2(sign.position.x + sign.size.x * 0.5, sign.position.y + 17.0), 16, Color("#5d3416"))


# --- truck dock ------------------------------------------------------------

func _draw_truck_dock() -> void:
	var outline := Style.OUTLINE_DEEP
	for i in TRUCK_QUEUE_SLOTS.size():
		_draw_ground_marker(TRUCK_QUEUE_SLOTS[i], 52.0, 26.0, Color(1, 1, 1, 0.28))
	var top := Iso.rect_polygon(DOCK_DESK_U0, DOCK_DESK_V0, DOCK_DESK_U1, DOCK_DESK_V1)
	_draw_iso_prism(top, 34.0, Color("#d8a166"), Color("#b57c46"), Color("#8a5a2f"), Color("#6e4622"), 4.5)
	var top_center := _quad_center(top)
	var shown := mini(tables, 6)
	for i in shown:
		var ix := top_center.x + (float(i) - float(maxi(0, shown - 1)) * 0.5) * 34.0
		var iy := top_center.y - 22.0 + (6.0 if i % 2 == 1 else 0.0)
		_draw_table_icon(Vector2(ix, iy), 0.66)
	var sign := Rect2(top[2].x - 62.0, top[2].y + 12.0, 124.0, 24.0)
	Style.gradient_round_rect(self, sign.grow(2.5), 7.0, outline, outline, 4)
	Style.gradient_round_rect(self, sign, 7.0, Color("#fff7e8"), Color("#ead4ae"), 4)
	_text_centered("TRUCK DOCK", Vector2(sign.position.x + sign.size.x * 0.5, sign.position.y + 17.0), 15, Color("#5d3416"))


# --- purchase pads ---------------------------------------------------------

func _draw_pads() -> void:
	for p in pads:
		var c: Vector2 = p["center"]
		var enabled := bool(p["affordable"])
		draw_colored_polygon(_diamond_points(c + Vector2(0.0, 10.0), 68.0, 34.0), Color(0.02, 0.02, 0.10, 0.32))
		var top := _diamond_points(c, 66.0, 33.0)
		var top_col := Color("#5cc4ff") if enabled else Color("#3a76c9")
		var bottom_col := Color("#1f74e8") if enabled else Color("#234f96")
		var side_l := Color("#1558bb") if enabled else Color("#1b3f7e")
		var side_r := Color("#0f4494") if enabled else Color("#142f61")
		_draw_iso_prism(top, 8.0, top_col, bottom_col, side_l, side_r, 4.0)
		var inner := _diamond_points(c + Vector2(0.0, -1.0), 54.0, 26.5)
		draw_polyline(PackedVector2Array([inner[0], inner[1], inner[2], inner[3], inner[0]]), Color("#c4e6ff") if enabled else Color("#8fb8ea"), 2.5, true)
		for pt in inner:
			draw_circle(pt, 3.2, Style.OUTLINE_DEEP)
			draw_circle(pt, 2.2, Color("#d7ecff") if enabled else Color("#b9d4f2"))
		var ac := Vector2(c.x, c.y - 56.0)
		if enabled:
			Style.fill_ellipse(self, ac + Vector2(0.0, 2.0), Vector2(28.0, 10.0), Color(0.45, 0.75, 1.0, 0.20), 18)
		var arrow := PackedVector2Array([
			ac + Vector2(-24.0, -20.0), ac + Vector2(24.0, -20.0), ac + Vector2(0.0, 4.0),
		])
		var arrow_out := PackedVector2Array([
			ac + Vector2(-29.0, -27.0), ac + Vector2(29.0, -27.0), ac + Vector2(0.0, 11.0),
		])
		draw_colored_polygon(arrow_out, Style.OUTLINE_DEEP)
		draw_colored_polygon(arrow, Color("#ffffff") if enabled else Color("#cfe0f7"))
		if enabled:
			Style.fill_ellipse(self, ac + Vector2(-8.0, -16.0), Vector2(8.0, 3.0), Color(1, 1, 1, 0.65))


func _diamond_points(c: Vector2, hw: float, hh: float) -> PackedVector2Array:
	return PackedVector2Array([
		c + Vector2(0.0, -hh), c + Vector2(hw, 0.0), c + Vector2(0.0, hh), c + Vector2(-hw, 0.0),
	])


func _quad_center(pts: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	for p in pts:
		sum += p
	return sum / float(maxi(1, pts.size()))


func _draw_iso_prism(top: PackedVector2Array, depth: float, top_a: Color, top_b: Color, side_l: Color, side_r: Color, outline_w: float = 4.0) -> void:
	var outline := Style.OUTLINE_DEEP
	var shift := Vector2(0.0, depth)
	var left_face := PackedVector2Array([top[3], top[2], top[2] + shift, top[3] + shift])
	var right_face := PackedVector2Array([top[2], top[1], top[1] + shift, top[2] + shift])
	Style.gradient_polygon(self, left_face, side_l.lightened(0.08), side_l.darkened(0.12))
	draw_polyline(PackedVector2Array([left_face[0], left_face[1], left_face[2], left_face[3], left_face[0]]), outline, outline_w, true)
	Style.gradient_polygon(self, right_face, side_r.lightened(0.08), side_r.darkened(0.12))
	draw_polyline(PackedVector2Array([right_face[0], right_face[1], right_face[2], right_face[3], right_face[0]]), outline, outline_w, true)
	Style.gradient_polygon(self, top, top_a, top_b)
	draw_polyline(PackedVector2Array([top[0], top[1], top[2], top[3], top[0]]), outline, outline_w, true)
	draw_line(top[3].lerp(top[0], 0.15), top[2].lerp(top[1], 0.15), Color(1, 1, 1, 0.16), 2.0, true)


func _draw_ground_marker(c: Vector2, hw: float, hh: float, color: Color) -> void:
	Style.fill_ellipse(self, c + Vector2(0.0, hh * 0.4), Vector2(hw * 0.8, hh * 0.34), Color(0.25, 0.16, 0.06, 0.12), 18)
	var pts := _diamond_points(c, hw, hh)
	draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), color, 3.0, true)
