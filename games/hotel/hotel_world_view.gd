class_name HotelWorldView
extends Node2D
## Painted hotel world for the movement prototype: 2.5D cartoon pass whose map
## grows dynamically with the hotel level (extra corridor rows and room slots),
## with lobby facade, reception desk, toilet-paper cart, cutaway rooms with
## bathroom + TP holder, state overlays (dirty / needs toilet paper) and
## purchase pads.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/hotel/hotel_art.gd")

const MAP_LEFT := 64.0
const MAP_TOP := 388.0
const MAP_WIDTH := 952.0
const MAP_BASE_HEIGHT := 760.0
const MAP_HEIGHT_STEP := 210.0
const PLAY_RECT := Rect2(64.0, 388.0, 952.0, 1180.0)
const RECEPTION_DESK := Rect2(670.0, 500.0, 260.0, 88.0)
const TP_STOCK_POINT := Vector2(470.0, 440.0)
const FACADE_RECT := Rect2(88.0, 404.0, 248.0, 196.0)
const ROOM_HALF := Vector2(180.0, 85.0)
const ROOM_POSITIONS := [
	Vector2(280.0, 930.0), Vector2(760.0, 930.0),
	Vector2(280.0, 1140.0), Vector2(760.0, 1140.0),
	Vector2(280.0, 1350.0), Vector2(760.0, 1350.0),
]
const PAD_SIZE := Vector2(140.0, 74.0)

var hotel_level := 0
var max_hotel_levels := 0
var rooms_info: Array = []
var receptionist_hired := false
var pads: Array = []
var _pads_sig := ""


func configure(p_hotel_level: int, p_rooms_info: Array, p_max_hotel_levels: int = 0) -> void:
	hotel_level = maxi(0, p_hotel_level)
	max_hotel_levels = maxi(p_max_hotel_levels, hotel_level)
	rooms_info = p_rooms_info.duplicate(true)
	queue_redraw()


func set_hotel(p_hotel_level: int, p_rooms_info: Array, p_max_hotel_levels: int = 0) -> void:
	hotel_level = maxi(0, p_hotel_level)
	max_hotel_levels = maxi(p_max_hotel_levels, hotel_level)
	rooms_info = p_rooms_info.duplicate(true)
	queue_redraw()


func set_rooms(p_rooms_info: Array) -> void:
	rooms_info = p_rooms_info.duplicate(true)
	queue_redraw()


func set_receptionist(value: bool) -> void:
	if receptionist_hired == value:
		return
	receptionist_hired = value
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


func map_rect(level: int = -1) -> Rect2:
	var lv := hotel_level if level < 0 else level
	return Rect2(MAP_LEFT, MAP_TOP, MAP_WIDTH, MAP_BASE_HEIGHT + float(lv) * MAP_HEIGHT_STEP)


func room_center(i: int) -> Vector2:
	if i >= 0 and i < ROOM_POSITIONS.size():
		return ROOM_POSITIONS[i]
	return ROOM_POSITIONS[ROOM_POSITIONS.size() - 1]


func bathroom_point(i: int) -> Vector2:
	return room_center(i) + Vector2(118.0, 40.0)


func unlocked_room_slots() -> int:
	return 2 + hotel_level * 2


## Room slots inside the current map that have not been built yet.
func reserved_room_indices() -> Array:
	var out: Array = []
	for i in unlocked_room_slots():
		if i >= rooms_info.size():
			out.append(i)
	return out


## Future facade wings (one per unbuilt hotel expansion tier).
func reserved_wing_levels() -> Array:
	var out: Array = []
	for k in range(hotel_level + 1, max_hotel_levels + 1):
		out.append(k)
	return out


func _outlined_ellipse(center: Vector2, radii: Vector2, fill: Color, line: float) -> void:
	Style.fill_ellipse(self, center, radii + Vector2(line, line), Style.OUTLINE_DEEP)
	Style.fill_ellipse(self, center, radii, fill)


func _draw() -> void:
	_draw_playfield()
	_draw_decor()
	_draw_facade()
	_draw_reception()
	_draw_tp_cart()
	_draw_rooms()
	_draw_pads()


# --- ground ----------------------------------------------------------------

func _draw_playfield() -> void:
	var rect := map_rect()
	var radius := 40.0
	# Overscan surround so the zoomed camera never shows empty space at edges.
	var overscan := rect.grow(80.0)
	Style.gradient_round_rect(self, overscan, 56.0, Color("#342a57"), Color("#1b1838"), 8)
	Style.outline_round_rect(self, overscan, 56.0, Style.OUTLINE_DEEP, 4.0, 8)
	Style.gradient_round_rect(self, Rect2(rect.position + Vector2(0.0, 8.0), rect.size), radius, Color(0.02, 0.02, 0.10, 0.35), Color(0.02, 0.02, 0.10, 0.22), 8)
	Style.gradient_round_rect(self, rect, radius, Color("#efdfc9"), Color("#c9a985"), 8)
	# Hotel carpet: soft diamond pattern clipped to the active map height.
	var step := 84.0
	var rows := int(rect.size.y / (step * 0.5)) + 1
	for r in rows:
		var y := rect.position.y + float(r) * step * 0.5
		if y > rect.end.y - 26.0:
			break
		var x0 := rect.position.x + (step * 0.5 if r % 2 == 1 else 0.0) + 26.0
		var c := rect.position.x + x0
		while c < rect.end.x - 26.0:
			var diamond := PackedVector2Array([
				Vector2(c, y - 18.0), Vector2(c + 26.0, y), Vector2(c, y + 18.0), Vector2(c - 26.0, y),
			])
			draw_polyline(diamond, Color(0.42, 0.28, 0.18, 0.10), 2.0, true)
			c += step
	Style.fill_ellipse(self, Vector2(280.0, 640.0), Vector2(240.0, 150.0), Color(1.0, 0.97, 0.72, 0.08), 36)
	Style.fill_ellipse(self, Vector2(800.0, 860.0), Vector2(220.0, 150.0), Color(1.0, 0.97, 0.72, 0.07), 36)
	Style.outline_round_rect(self, rect, radius, Style.OUTLINE_DEEP, 6.0, 8)
	Style.outline_round_rect(self, rect.grow(-8.0), radius - 7.0, Color(1, 1, 1, 0.20), 3.0, 8)


func _draw_decor() -> void:
	# Central corridor carpet running down the room rows.
	var rect := map_rect()
	var corridor_top := 760.0
	var corridor_bottom := rect.end.y - 64.0
	var carpet := Rect2(498.0, corridor_top, 44.0, maxi(40.0, corridor_bottom - corridor_top))
	Style.gradient_round_rect(self, carpet, 14.0, Color("#b5534a"), Color("#8a3936"), 6)
	Style.outline_round_rect(self, carpet, 14.0, Style.OUTLINE_DEEP, 3.0, 6)
	for yy in range(int(corridor_top + 28.0), int(corridor_bottom - 12.0), 58):
		var dc := Vector2(520.0, float(yy))
		draw_colored_polygon(PackedVector2Array([
			dc + Vector2(0.0, -12.0), dc + Vector2(11.0, 0.0), dc + Vector2(0.0, 12.0), dc + Vector2(-11.0, 0.0),
		]), Color("#e7c57a"))
	# Potted plants near the lobby corners and floor ends.
	_draw_pot(Vector2(110.0, 752.0), 0.9)
	_draw_pot(Vector2(970.0, 752.0), 0.9)
	_draw_pot(Vector2(110.0, rect.end.y - 84.0), 0.8)
	_draw_pot(Vector2(970.0, rect.end.y - 84.0), 0.8)
	# Luggage stack by the entrance.
	_draw_luggage(Vector2(600.0, 470.0))


func _draw_pot(center: Vector2, scale_f: float) -> void:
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


func _draw_luggage(center: Vector2) -> void:
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, center + Vector2(0.0, 26.0), Vector2(46.0, 12.0), Color(0.15, 0.08, 0.04, 0.26))
	for i in 2:
		var box := Rect2(center.x - 38.0 + float(i) * 8.0, center.y - 12.0 - float(i) * 18.0, 62.0, 36.0)
		Style.gradient_round_rect(self, box.grow(3.0), 8.0, outline, outline, 4)
		Style.gradient_round_rect(self, box, 8.0, Color("#c88f5a") if i == 0 else Color("#8b6fc2"), Color("#7a5634") if i == 0 else Color("#5d478c"), 4)
		draw_line(Vector2(center.x - 24.0 + float(i) * 8.0, center.y - 12.0 - float(i) * 18.0), Vector2(center.x - 24.0 + float(i) * 8.0, center.y + 24.0 - float(i) * 18.0), Color(1, 1, 1, 0.3), 4.0, true)


# --- hotel facade ----------------------------------------------------------

func _draw_facade() -> void:
	var outline := Style.OUTLINE_DEEP
	var r := FACADE_RECT
	Style.fill_ellipse(self, Vector2(r.position.x + r.size.x * 0.5, r.end.y + 8.0), Vector2(r.size.x * 0.5, 16.0), Color(0.05, 0.05, 0.15, 0.26))

	# Side wings added by each hotel level.
	var wing_art := Art.texture("hotel_wing")
	for k in range(1, hotel_level + 1):
		var wx := r.end.x + float(k - 1) * 84.0
		if wing_art != null:
			Art.draw_bottom_centered(self, wing_art, Vector2(wx + 46.0, r.end.y), 205.0)
		else:
			_draw_facade_wing(wx, k)

	var facade_art := Art.texture("hotel_facade")
	if facade_art != null:
		Art.draw_bottom_centered(self, facade_art, Vector2(r.position.x + r.size.x * 0.5, r.end.y), 262.0)
		# Reserved footprints stay on top so wing sprites never hide their labels.
		for k in reserved_wing_levels():
			_draw_facade_wing_slot(k)
		return

	# Main facade wall with gable.
	var side := PackedVector2Array([
		Vector2(r.end.x - 20.0, r.position.y + 44.0), Vector2(r.end.x - 20.0, r.end.y),
		Vector2(r.end.x + 18.0, r.end.y - 20.0), Vector2(r.end.x + 18.0, r.position.y + 22.0),
	])
	Style.gradient_polygon(self, side, Color("#4a5b9e"), Color("#303d74"))
	outline_polyline(side, outline, 5.0)
	var front := PackedVector2Array([
		Vector2(r.position.x, r.end.y), Vector2(r.position.x, r.position.y + 44.0),
		Vector2(r.position.x + r.size.x * 0.5, r.position.y - 18.0),
		Vector2(r.end.x - 20.0, r.position.y + 44.0), Vector2(r.end.x - 20.0, r.end.y),
	])
	Style.gradient_polygon(self, front, Color("#6f83d6"), Color("#42559e"))
	outline_polyline(front, outline, 5.0)
	# Roof.
	var eave_l := Vector2(r.position.x - 10.0, r.position.y + 46.0)
	var eave_r := Vector2(r.end.x - 8.0, r.position.y + 46.0)
	var apex := Vector2(r.position.x + r.size.x * 0.5, r.position.y - 24.0)
	var boom := Vector2(30.0, -18.0)
	Style.gradient_polygon(self, PackedVector2Array([eave_l, apex, apex + boom, eave_l + boom]), Color("#8b5fd1"), Color("#66409f"))
	outline_polyline(PackedVector2Array([eave_l, apex, apex + boom, eave_l + boom]), outline, 5.0)
	Style.gradient_polygon(self, PackedVector2Array([apex, eave_r, eave_r + boom, apex + boom]), Color("#7049b5"), Color("#4e2f86"))
	outline_polyline(PackedVector2Array([apex, eave_r, eave_r + boom, apex + boom]), outline, 5.0)
	draw_line(apex, apex + boom, Color(1, 1, 1, 0.3), 5.0, true)
	draw_polyline(PackedVector2Array([eave_l, apex, eave_r]), Color("#f7ebcf"), 9.0, true)
	draw_polyline(PackedVector2Array([eave_l, apex, eave_r]), outline, 2.5, true)

	# HOTEL sign with a bed glyph.
	var sign := Rect2(r.position.x + 64.0, r.position.y + 62.0, 120.0, 46.0)
	Style.gradient_round_rect(self, sign.grow(3.5), 10.0, outline, outline, 4)
	Style.gradient_round_rect(self, sign, 10.0, Color("#fff6e0"), Color("#e7d3ae"), 4)
	var sc := Vector2(sign.position.x + 30.0, sign.position.y + 25.0)
	# Bed icon.
	draw_line(sc + Vector2(-15.0, 8.0), sc + Vector2(-15.0, -8.0), outline, 5.0, true)
	draw_line(sc + Vector2(15.0, 8.0), sc + Vector2(15.0, 4.0), outline, 5.0, true)
	var mattress := Rect2(sc.x - 13.0, sc.y - 2.0, 28.0, 9.0)
	Style.gradient_round_rect(self, mattress, 3.0, Color("#8b5fd1"), Color("#5a3a9a"), 4)
	Style.fill_ellipse(self, sc + Vector2(-8.0, -4.0), Vector2(7.0, 4.0), Color("#fffdf6"))
	# Simple HOTEL stripes as word bars.
	for i in 4:
		draw_line(Vector2(sign.position.x + 58.0 + float(i) * 12.0, sign.position.y + 18.0), Vector2(sign.position.x + 58.0 + float(i) * 12.0, sign.position.y + 30.0), Color("#42559e"), 5.0, true)

	# Entrance door + lobby windows.
	var door := Rect2(r.position.x + 92.0, r.end.y - 92.0, 64.0, 92.0)
	Style.gradient_round_rect(self, door.grow(6.0), 10.0, Color("#f7ebcf"), Color("#d5c3a0"), 6)
	Style.outline_round_rect(self, door.grow(6.0), 10.0, outline, 4.0, 6)
	Style.gradient_round_rect(self, door, 8.0, Color("#7a4d2e"), Color("#3f2413"), 6)
	Style.fill_ellipse(self, Vector2(door.position.x + 32.0, door.position.y + 28.0), Vector2(18.0, 8.0), Color("#ffd45e"))
	draw_circle(Vector2(door.position.x + 50.0, door.position.y + 52.0), 3.5, Color("#ffd45e"))
	var win := Rect2(r.position.x + 166.0, r.end.y - 84.0, 46.0, 44.0)
	Style.gradient_round_rect(self, win.grow(4.5), 8.0, Color("#f7ebcf"), Color("#d5c3a0"), 4)
	Style.outline_round_rect(self, win.grow(4.5), 8.0, outline, 3.5, 4)
	Style.gradient_round_rect(self, win, 6.0, Color("#ffeaa8"), Color("#d99a3c"), 4)
	draw_line(Vector2(win.position.x + 23.0, win.position.y + 2.0), Vector2(win.position.x + 23.0, win.position.y + 42.0), outline, 3.0, true)
	draw_line(Vector2(win.position.x + 2.0, win.position.y + 22.0), Vector2(win.position.x + 44.0, win.position.y + 22.0), outline, 3.0, true)
	# Reserved footprints stay on top so wing sprites never hide their labels.
	for k in reserved_wing_levels():
		_draw_facade_wing_slot(k)


func _draw_facade_wing(wx: float, k: int) -> void:
	var outline := Style.OUTLINE_DEEP
	var r := FACADE_RECT
	var top := r.position.y + 44.0
	var side := PackedVector2Array([
		Vector2(wx + 76.0, top), Vector2(wx + 76.0, r.end.y), Vector2(wx + 92.0, r.end.y - 12.0), Vector2(wx + 92.0, top - 12.0),
	])
	Style.gradient_polygon(self, side, Color("#3f4f8f"), Color("#2c376c"))
	outline_polyline(side, outline, 4.5)
	var front := PackedVector2Array([
		Vector2(wx, r.end.y), Vector2(wx, top), Vector2(wx + 38.0, top - 34.0), Vector2(wx + 76.0, top), Vector2(wx + 76.0, r.end.y),
	])
	Style.gradient_polygon(self, front, Color("#7c90e0") if k % 2 == 1 else Color("#6f83d6"), Color("#42559e"))
	outline_polyline(front, outline, 4.5)
	draw_polyline(PackedVector2Array([Vector2(wx - 4.0, top + 2.0), Vector2(wx + 38.0, top - 32.0), Vector2(wx + 80.0, top + 2.0)]), outline, 20.0, true)
	draw_polyline(PackedVector2Array([Vector2(wx - 4.0, top + 2.0), Vector2(wx + 38.0, top - 32.0), Vector2(wx + 80.0, top + 2.0)]), Color("#8b5fd1"), 13.0, true)
	var win := Rect2(wx + 18.0, r.end.y - 72.0, 40.0, 38.0)
	Style.gradient_round_rect(self, win.grow(4.0), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, win, 8.0, Color("#fff0bc"), Color("#e0aa4a"), 4)
	draw_line(Vector2(wx + 38.0, win.position.y), Vector2(wx + 38.0, win.position.y + 38.0), outline, 3.0, true)
	draw_line(Vector2(wx + 18.0, win.position.y + 19.0), Vector2(wx + 58.0, win.position.y + 19.0), outline, 3.0, true)


## Reserved footprint for a facade wing that has not been built yet.
func _draw_facade_wing_slot(k: int) -> void:
	var r := FACADE_RECT
	var top := r.position.y + 44.0
	var wx := r.end.x + float(k - 1) * 84.0
	var slot := Rect2(wx + 2.0, top - 26.0, 90.0, 178.0)
	Style.gradient_round_rect(self, slot, 18.0, Color(0.85, 0.90, 0.95, 0.08), Color(0.65, 0.72, 0.82, 0.06), 6)
	Style.outline_round_rect(self, slot, 18.0, Color(0.85, 0.92, 1.0, 0.42), 3.5, 8)
	var cx := slot.position.x + slot.size.x * 0.5
	var plus_c := Vector2(cx, slot.position.y + 26.0)
	draw_circle(plus_c, 19.0, Color(0.10, 0.16, 0.22, 0.26))
	draw_circle(plus_c, 16.0, Color(0.85, 0.92, 1.0, 0.20))
	draw_line(plus_c + Vector2(-8.0, 0.0), plus_c + Vector2(8.0, 0.0), Color(1, 1, 1, 0.55), 3.5, true)
	draw_line(plus_c + Vector2(0.0, -8.0), plus_c + Vector2(0.0, 8.0), Color(1, 1, 1, 0.55), 3.5, true)
	_text_centered("WING %d" % k, Vector2(cx, slot.end.y - 10.0), 18, Color(0.90, 0.96, 1.0, 0.62))


func _text_centered(text: String, baseline_center: Vector2, font_size: int, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := Vector2(baseline_center.x - width * 0.5, baseline_center.y)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0.03, 0.05, 0.14, 0.75))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func outline_polyline(pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2:
		return
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	draw_polyline(closed, color, width, true)


# --- reception -------------------------------------------------------------

func _draw_reception() -> void:
	var outline := Style.OUTLINE_DEEP
	var r := RECEPTION_DESK
	var cx := r.position.x + r.size.x * 0.5
	var desk_art := Art.texture("reception_desk")
	# Back wall board with key hooks.
	var board := Rect2(cx - 92.0, r.position.y - 46.0, 184.0, 52.0)
	Style.gradient_round_rect(self, board.grow(3.5), 10.0, outline, outline, 4)
	Style.gradient_round_rect(self, board, 10.0, Color("#4d3a6e"), Color("#33264d"), 4)
	for i in 6:
		var kx := board.position.x + 20.0 + float(i) * 28.0
		draw_circle(Vector2(kx, board.position.y + 24.0), 5.0, Color("#ffd45e"))
		draw_line(Vector2(kx, board.position.y + 28.0), Vector2(kx, board.position.y + 38.0), Color("#ffd45e"), 3.5, true)
	# Receptionist behind the desk once hired. With the desk sprite the vector
	# bust shifts left so the monitor does not hide it.
	if receptionist_hired:
		var rc_x := cx - (44.0 if desk_art != null else 0.0)
		var hc := Vector2(rc_x, r.position.y - 8.0)
		Style.gradient_round_rect(self, Rect2(rc_x - 27.0, hc.y + 20.0, 54.0, 28.0), 8.0, outline, outline, 4)
		Style.gradient_round_rect(self, Rect2(rc_x - 23.0, hc.y + 22.0, 46.0, 24.0), 7.0, Color("#fffdf6"), Color("#e3d6bd"), 4)
		draw_circle(hc, 21.0, outline)
		Style.gradient_circle(self, hc, 17.0, Color("#ffe2c4"), Color("#f2bd91"))
		var cap := Rect2(hc.x - 16.0, hc.y - 24.0, 32.0, 12.0)
		Style.gradient_round_rect(self, cap.grow(2.5), 5.0, outline, outline, 4)
		Style.gradient_round_rect(self, cap, 5.0, Color("#8b5fd1"), Color("#5a3a9a"), 4)
		draw_circle(hc + Vector2(-6.0, -1.0), 2.4, outline)
		draw_circle(hc + Vector2(6.0, -1.0), 2.4, outline)
		draw_arc(hc + Vector2(0.0, 4.0), 5.2, 0.25, PI - 0.25, 10, outline, 2.4, true)
	# Desk body with top and front panel (AI sprite when available).
	if desk_art != null:
		Art.draw_bottom_centered(self, desk_art, Vector2(cx, r.end.y + 8.0), 120.0)
	else:
		Style.gradient_round_rect(self, Rect2(r.position + Vector2(0.0, 8.0), r.size), 14.0, Color(0.02, 0.02, 0.10, 0.30), Color(0.02, 0.02, 0.10, 0.2), 6)
		Style.gradient_round_rect(self, r.grow(4.0), 14.0, outline, outline, 6)
		Style.gradient_round_rect(self, r, 14.0, Color("#8b6a4a"), Color("#5a3f28"), 6)
		Style.gradient_round_rect(self, Rect2(r.position.x + 6.0, r.position.y + 6.0, r.size.x - 12.0, 20.0), 9.0, Color("#d9b88c"), Color("#a57d52"), 4)
		for i in 4:
			var lx := r.position.x + 36.0 + float(i) * 62.0
			draw_line(Vector2(lx, r.position.y + 36.0), Vector2(lx, r.end.y - 12.0), Color(0.15, 0.08, 0.04, 0.4), 4.0, true)
		# Bell and computer monitor on the desk top.
		var bell := Vector2(r.position.x + 50.0, r.position.y + 12.0)
		draw_circle(bell, 12.0, outline)
		Style.gradient_circle(self, bell, 9.0, Color("#ffe27a"), Color("#e8a318"))
		draw_circle(bell + Vector2(0.0, -11.0), 4.5, outline)
		draw_circle(bell + Vector2(0.0, -11.0), 3.0, Color("#ffe27a"))
		var monitor := Rect2(r.end.x - 92.0, r.position.y - 4.0, 44.0, 30.0)
		Style.gradient_round_rect(self, monitor.grow(3.0), 6.0, outline, outline, 4)
		Style.gradient_round_rect(self, monitor, 6.0, Color("#6fa8e8"), Color("#2f5fa8"), 4)
		draw_line(Vector2(r.end.x - 70.0, r.position.y + 26.0), Vector2(r.end.x - 70.0, r.position.y + 36.0), outline, 4.0, true)
	# Welcome mat in front of the desk.
	var mat := Rect2(cx - 62.0, r.end.y + 8.0, 124.0, 24.0)
	Style.gradient_round_rect(self, mat, 10.0, Color("#a55a5a"), Color("#7d3d45"), 4)
	Style.outline_round_rect(self, mat, 10.0, outline, 3.0, 4)


# --- toilet paper cart -----------------------------------------------------

func _draw_tp_cart() -> void:
	var c := TP_STOCK_POINT
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, c + Vector2(0.0, 44.0), Vector2(54.0, 14.0), Color(0.15, 0.08, 0.04, 0.26))
	var cart_art := Art.texture("tp_cart")
	if cart_art != null:
		Art.draw_bottom_centered(self, cart_art, c + Vector2(0.0, 54.0), 128.0)
		return
	# Cart frame.
	var handle_l := PackedVector2Array([c + Vector2(-36.0, -26.0), c + Vector2(-36.0, 30.0)])
	var handle_r := PackedVector2Array([c + Vector2(34.0, -26.0), c + Vector2(34.0, 30.0)])
	draw_polyline(handle_l, outline, 8.0, true)
	draw_polyline(handle_r, outline, 8.0, true)
	draw_polyline(handle_l, Color("#cfd8e6"), 4.0, true)
	draw_polyline(handle_r, Color("#cfd8e6"), 4.0, true)
	draw_line(c + Vector2(-42.0, -30.0), c + Vector2(40.0, -30.0), outline, 8.0, true)
	draw_line(c + Vector2(-42.0, -30.0), c + Vector2(40.0, -30.0), Color("#cfd8e6"), 4.0, true)
	# Cart bag.
	var bag := Rect2(c.x - 42.0, c.y - 18.0, 76.0, 60.0)
	Style.gradient_round_rect(self, bag.grow(4.0), 12.0, outline, outline, 6)
	Style.gradient_round_rect(self, bag, 12.0, Color("#f6ecd6"), Color("#cdb78f"), 6)
	draw_line(Vector2(bag.position.x + 6.0, bag.position.y + 22.0), Vector2(bag.end.x - 6.0, bag.position.y + 22.0), Color(0.4, 0.3, 0.2, 0.35), 4.0, true)
	# Wheels.
	for wx in [-30.0, 24.0]:
		draw_circle(c + Vector2(wx, 44.0), 9.0, outline)
		draw_circle(c + Vector2(wx, 44.0), 5.5, Color("#cfd8e6"))
	# Toilet paper rolls on top.
	for i in 3:
		var rc := c + Vector2(-26.0 + float(i) * 26.0, -26.0 - float(i % 2) * 8.0)
		draw_circle(rc, 15.0, outline)
		Style.gradient_circle(self, rc, 12.0, Color("#ffffff"), Color("#e3e6ee"))
		draw_circle(rc, 4.5, outline)
		draw_circle(rc, 2.8, Color("#b9c1d4"))
		draw_line(rc + Vector2(8.0, 8.0), rc + Vector2(18.0, 18.0), Color("#ffffff"), 5.0, true)
	# Sign hanging on the side.
	var tag := Rect2(c.x + 26.0, c.y - 4.0, 38.0, 24.0)
	Style.gradient_round_rect(self, tag.grow(2.5), 6.0, outline, outline, 4)
	Style.gradient_round_rect(self, tag, 6.0, Color("#fffdf6"), Color("#e0d5c0"), 4)
	draw_circle(tag.position + Vector2(19.0, 12.0), 6.0, Color("#d9432e"))
	draw_line(tag.position + Vector2(15.0, 12.0), tag.position + Vector2(23.0, 12.0), Color("#fffdf6"), 2.4, true)
	draw_line(tag.position + Vector2(19.0, 8.0), tag.position + Vector2(19.0, 16.0), Color("#fffdf6"), 2.4, true)


# --- rooms -----------------------------------------------------------------

func _draw_rooms() -> void:
	var slots := unlocked_room_slots()
	for i in slots:
		var c := room_center(i)
		if i >= rooms_info.size():
			_draw_unbuilt_room(c, i)
			continue
		var info: Dictionary = rooms_info[i]
		var state := str(info.get("state", "free"))
		var progress := float(info.get("progress", 0.0))
		_draw_room(i, c, state, progress)


## Reserved footprint for a room that has not been built yet.
func _draw_unbuilt_room(c: Vector2, idx: int = 0) -> void:
	var r := Rect2(c - ROOM_HALF, ROOM_HALF * 2.0)
	Style.gradient_round_rect(self, r, 18.0, Color(0.85, 0.90, 0.95, 0.08), Color(0.65, 0.72, 0.82, 0.06), 6)
	Style.outline_round_rect(self, r, 18.0, Color(0.85, 0.92, 1.0, 0.42), 3.5, 8)
	var plus_c := Vector2(c.x, c.y - 10.0)
	draw_circle(plus_c, 19.0, Color(0.10, 0.16, 0.22, 0.26))
	draw_circle(plus_c, 16.0, Color(0.85, 0.92, 1.0, 0.20))
	draw_line(plus_c + Vector2(-8.0, 0.0), plus_c + Vector2(8.0, 0.0), Color(1, 1, 1, 0.55), 3.5, true)
	draw_line(plus_c + Vector2(0.0, -8.0), plus_c + Vector2(0.0, 8.0), Color(1, 1, 1, 0.55), 3.5, true)
	_text_centered("ROOM %d" % (idx + 1), Vector2(c.x, r.end.y - 12.0), 18, Color(0.90, 0.96, 1.0, 0.62))


func _draw_room(idx: int, c: Vector2, state: String, progress: float) -> void:
	var outline := Style.OUTLINE_DEEP
	var r := Rect2(c - ROOM_HALF, ROOM_HALF * 2.0)
	# Floor.
	Style.gradient_round_rect(self, Rect2(r.position + Vector2(0.0, 6.0), r.size), 18.0, Color(0.02, 0.02, 0.10, 0.22), Color(0.02, 0.02, 0.10, 0.14), 8)
	var floor_top := Color("#fff0d8") if state != "dirty" else Color("#d9c6aa")
	var floor_bottom := Color("#d9b98e") if state != "dirty" else Color("#b79a78")
	Style.gradient_round_rect(self, r, 18.0, floor_top, floor_bottom, 8)
	Style.outline_round_rect(self, r, 18.0, outline, 5.0, 8)
	Style.outline_round_rect(self, r.grow(-7.0), 12.0, Color(1, 1, 1, 0.35), 2.5, 8)
	# Door gap at the top.
	var door := Rect2(c.x - 26.0, r.position.y - 6.0, 52.0, 16.0)
	draw_rect(door, Color("#3f7f72"))
	Style.outline_round_rect(self, door, 4.0, outline, 3.0, 4)
	# Room number plaque.
	var plaque := Rect2(r.position.x + 14.0, r.position.y + 12.0, 38.0, 24.0)
	Style.gradient_round_rect(self, plaque, 6.0, outline, outline, 4)
	Style.gradient_round_rect(self, Rect2(plaque.position + Vector2(2.5, 2.5), plaque.size - Vector2(5.0, 5.0)), 4.0, Color("#fff6e0"), Color("#e7d3ae"), 4)
	var bars := [2, 1]
	for b in 2:
		for k in bars[b]:
			var bx := plaque.position.x + 8.0 + float(b) * 13.0 + float(k) * 6.0
			draw_line(Vector2(bx, plaque.position.y + 8.0), Vector2(bx, plaque.position.y + 17.0), Color("#42559e"), 3.0, true)
	# Bed on the left side of the room.
	var bed := Rect2(r.position.x + 22.0, c.y - 44.0, 170.0, 82.0)
	Style.gradient_round_rect(self, bed.grow(3.5), 10.0, outline, outline, 6)
	Style.gradient_round_rect(self, bed, 10.0, Color("#8b6a4a"), Color("#5a3f28"), 6)
	Style.gradient_round_rect(self, Rect2(bed.position.x + 6.0, bed.position.y + 6.0, bed.size.x - 12.0, bed.size.y - 12.0), 8.0, Color("#f6f0e6") if state != "dirty" else Color("#d6cbbd"), Color("#d9cdbc") if state != "dirty" else Color("#b3a493"), 6)
	Style.gradient_round_rect(self, Rect2(bed.position.x + 12.0, bed.position.y + 12.0, 42.0, 28.0), 8.0, Color("#ffffff"), Color("#e6e2dc"), 4)
	var blanket_col_top := Color("#8b6fd6") if state != "dirty" else Color("#85748f")
	var blanket_col_bottom := Color("#5d478c") if state != "dirty" else Color("#5f5268")
	Style.gradient_round_rect(self, Rect2(bed.position.x + 70.0, bed.position.y + 8.0, bed.size.x - 78.0, bed.size.y - 16.0), 8.0, blanket_col_top, blanket_col_bottom, 6)
	if state == "dirty":
		# Rumpled blanket fold + stains.
		draw_line(Vector2(bed.position.x + 88.0, bed.position.y + 14.0), Vector2(bed.position.x + 132.0, bed.position.y + 62.0), Color(0.15, 0.1, 0.2, 0.35), 4.0, true)
		draw_line(Vector2(bed.position.x + 132.0, bed.position.y + 18.0), Vector2(bed.position.x + 96.0, bed.position.y + 58.0), Color(0.15, 0.1, 0.2, 0.35), 4.0, true)
		for st in [Vector2(bed.position.x + 46.0, bed.position.y + 40.0), Vector2(bed.position.x + 150.0, bed.position.y + 48.0)]:
			Style.fill_ellipse(self, st, Vector2(12.0, 7.0), Color(0.55, 0.35, 0.2, 0.35))
	# Bedside table and lamp.
	var night := Rect2(r.position.x + 204.0, c.y - 42.0, 44.0, 40.0)
	Style.gradient_round_rect(self, night.grow(3.0), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, night, 8.0, Color("#b9853c"), Color("#7a5227"), 4)
	draw_circle(Vector2(night.position.x + 22.0, night.position.y - 2.0), 10.0, outline)
	Style.gradient_circle(self, Vector2(night.position.x + 22.0, night.position.y - 2.0), 7.0, Color("#fff0bc"), Color("#e0aa4a"))
	# Bathroom at bottom-right of the room.
	var bath := Rect2(r.end.x - 108.0, r.end.y - 84.0, 96.0, 74.0)
	Style.gradient_round_rect(self, bath.grow(3.0), 12.0, outline, outline, 4)
	Style.gradient_round_rect(self, bath, 12.0, Color("#cfe8ef") if state != "dirty" else Color("#b9c6c4"), Color("#9dc6d4") if state != "dirty" else Color("#8f9fa1"), 6)
	# Bathroom tile grid.
	for tx in 2:
		var gx := bath.position.x + float(tx + 1) * bath.size.x / 3.0
		draw_line(Vector2(gx, bath.position.y + 4.0), Vector2(gx, bath.end.y - 4.0), Color(0.25, 0.45, 0.55, 0.25), 2.0, true)
	for ty in 2:
		var gy := bath.position.y + float(ty + 1) * bath.size.y / 3.0
		draw_line(Vector2(bath.position.x + 4.0, gy), Vector2(bath.end.x - 4.0, gy), Color(0.25, 0.45, 0.55, 0.25), 2.0, true)
	# Toilet (tank + bowl).
	var toilet := Vector2(bath.position.x + 24.0, bath.position.y + 44.0)
	var tank := Rect2(toilet.x - 13.0, toilet.y - 20.0, 26.0, 14.0)
	Style.gradient_round_rect(self, tank.grow(2.5), 4.0, outline, outline, 4)
	Style.gradient_round_rect(self, tank, 4.0, Color("#ffffff"), Color("#dfe4ee"), 4)
	Style.fill_ellipse(self, toilet + Vector2(0.0, 6.0), Vector2(16.0, 13.0), outline)
	Style.fill_ellipse(self, toilet + Vector2(0.0, 6.0), Vector2(12.5, 9.5), Color("#ffffff"))
	Style.fill_ellipse(self, toilet + Vector2(0.0, 6.0), Vector2(7.5, 5.5), Color("#c9d8e6"))
	# Sink.
	var sink := Vector2(bath.end.x - 26.0, bath.position.y + 24.0)
	Style.fill_ellipse(self, sink, Vector2(16.0, 10.0), outline)
	Style.fill_ellipse(self, sink, Vector2(12.5, 7.5), Color("#ffffff"))
	draw_line(sink + Vector2(0.0, -10.0), sink + Vector2(0.0, -18.0), outline, 4.0, true)
	# Toilet paper holder on the bathroom wall (with roll or empty).
	var holder := bathroom_point(idx) + Vector2(4.0, -20.0)
	var has_tp := state != "needs_tp"
	if has_tp:
		Style.fill_ellipse(self, holder, Vector2(13.0, 15.0), outline)
		Style.gradient_circle(self, holder, 10.0, Color("#ffffff"), Color("#e3e6ee"))
		draw_circle(holder, 3.6, Color("#b9c1d4"))
		Style.fill_ellipse(self, holder + Vector2(8.0, 8.0), Vector2(7.0, 9.0), Color("#fffdf6"))
	else:
		# Empty holder + red warning badge.
		draw_line(holder + Vector2(-16.0, 0.0), holder + Vector2(14.0, 0.0), outline, 5.0, true)
		draw_line(holder + Vector2(-16.0, 0.0), holder + Vector2(14.0, 0.0), Color("#cfd8e6"), 2.5, true)
		draw_circle(holder + Vector2(0.0, 0.0), 5.0, Color("#7a6a58"))
		var badge := holder + Vector2(16.0, -16.0)
		draw_circle(badge, 14.0, outline)
		draw_circle(badge, 11.0, Color("#ff4d5e"))
		draw_line(badge + Vector2(0.0, -6.0), badge + Vector2(0.0, 2.0), Color("#ffffff"), 4.0, true)
		draw_circle(badge + Vector2(0.0, 6.0), 2.2, Color("#ffffff"))
	# Dirty state overlay on the floor + cleaning progress bar.
	if state == "dirty":
		for cr in [c + Vector2(-64.0, -58.0), c + Vector2(-20.0, 60.0), c + Vector2(60.0, -60.0), c + Vector2(90.0, 20.0)]:
			draw_circle(cr, 4.0, Color(0.35, 0.22, 0.10, 0.45))
		var bar := Rect2(c.x - 64.0, c.y + ROOM_HALF.y + 10.0, 128.0, 10.0)
		Style.gradient_round_rect(self, bar.grow(2.5), 5.0, outline, outline, 4)
		Style.gradient_round_rect(self, bar, 5.0, Color("#3b4468"), Color("#232a4b"), 4)
		var fill := Rect2(bar.position.x + 2.0, bar.position.y + 2.0, (bar.size.x - 4.0) * clampf(progress, 0.0, 1.0), bar.size.y - 4.0)
		if fill.size.x > 1.0:
			Style.gradient_round_rect(self, fill, 3.0, Color("#8fe08f"), Color("#3fae5a"), 4)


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
