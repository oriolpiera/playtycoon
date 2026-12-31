class_name SupermarketWorldView
extends Node2D
## Painted supermarket world for the movement prototype: 2.5D cartoon pass
## with tiled shop floor, green storefront wall (grows with market level),
## warehouse pallet, shelving units with visible shelf stock, checkout desk
## with queue lane markers, in-world purchase pads and HUD stat pills.

const Style := preload("res://scripts/ui/arcade_style.gd")
const Art := preload("res://games/supermarket/supermarket_art.gd")

const PLAY_RECT := Rect2(64.0, 388.0, 952.0, 1180.0)
const WAREHOUSE_POINT := Vector2(640.0, 540.0)
const CHECKOUT_CENTER := Vector2(825.0, 1300.0)
const CHECKOUT_DESK := Rect2(690.0, 1178.0, 270.0, 92.0)
const SHELF_HALF := Vector2(75.0, 42.0)
const SHELF_FRONT_OFFSET := 62.0
const SHELF_POSITIONS := [
	Vector2(275.0, 810.0), Vector2(447.0, 810.0), Vector2(619.0, 810.0), Vector2(791.0, 810.0),
	Vector2(190.0, 945.0), Vector2(360.0, 945.0), Vector2(530.0, 945.0), Vector2(700.0, 945.0), Vector2(870.0, 945.0),
	Vector2(275.0, 1080.0), Vector2(447.0, 1080.0), Vector2(619.0, 1080.0), Vector2(791.0, 1080.0),
]
const QUEUE_SLOTS := [
	Vector2(820.0, 1376.0), Vector2(746.0, 1390.0), Vector2(672.0, 1404.0), Vector2(598.0, 1418.0),
	Vector2(524.0, 1432.0), Vector2(450.0, 1446.0), Vector2(376.0, 1460.0), Vector2(302.0, 1474.0),
	Vector2(228.0, 1488.0), Vector2(154.0, 1502.0),
]
const PAD_SIZE := Vector2(140.0, 74.0)
const PRODUCT_COLORS := [
	"#e85d5d", "#4aa3ff", "#f2b136", "#56c271", "#b07cff", "#ff8a4c",
	"#3fb8c4", "#e85d9e", "#7ccf4a", "#f0d24a",
]

var market_level := 0
var max_market_levels := 0
var shelves_info: Array = []
var shelf_slots := 2
var cashier_hired := false
var pads: Array = []
var last_drawn_art: Array[String] = []
var _pads_sig := ""


func configure(p_market_level: int, p_shelves_info: Array, p_shelf_slots: int = 2, p_max_market_levels: int = 0) -> void:
	market_level = maxi(0, p_market_level)
	max_market_levels = maxi(p_max_market_levels, market_level)
	shelves_info = p_shelves_info.duplicate(true)
	shelf_slots = maxi(0, p_shelf_slots)
	queue_redraw()


func set_market(p_market_level: int, p_shelves_info: Array, p_shelf_slots: int = -1, p_max_market_levels: int = -1) -> void:
	market_level = maxi(0, p_market_level)
	if p_max_market_levels >= 0:
		max_market_levels = maxi(p_max_market_levels, market_level)
	else:
		max_market_levels = maxi(max_market_levels, market_level)
	shelves_info = p_shelves_info.duplicate(true)
	if p_shelf_slots >= 0:
		shelf_slots = p_shelf_slots
	queue_redraw()


func set_shelves(p_shelves_info: Array) -> void:
	shelves_info = p_shelves_info.duplicate(true)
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


func shelf_center(i: int) -> Vector2:
	if i >= 0 and i < SHELF_POSITIONS.size():
		return SHELF_POSITIONS[i]
	return SHELF_POSITIONS[SHELF_POSITIONS.size() - 1]


func shelf_front_point(i: int) -> Vector2:
	return shelf_center(i) + Vector2(0.0, SHELF_FRONT_OFFSET)


func unlocked_shelf_slots() -> int:
	return mini(maxi(0, shelf_slots), SHELF_POSITIONS.size())


func _draw() -> void:
	last_drawn_art.clear()
	_draw_playfield()
	_draw_decor()
	_draw_market_wall()
	_draw_warehouse()
	_draw_shelves()
	_draw_checkout()
	_draw_pads()


# --- ground ----------------------------------------------------------------

func _draw_playfield() -> void:
	# Overscan the shop floor past the playfield so the camera can include the
	# manager's full sprite near the edges without showing empty space.
	var rect := PLAY_RECT.grow(80.0)
	var radius := 56.0
	Style.gradient_round_rect(self, rect, radius, Color("#f3ead8"), Color("#cdbb9b"), 8)
	# Fresh supermarket checker tiles across the shop floor.
	var tile := 72.0
	var cols := int(ceil(rect.size.x / tile))
	var rows := int(ceil(rect.size.y / tile))
	for row in rows:
		for col in cols:
			if (row + col) % 2 == 0:
				continue
			var tx := rect.position.x + 10.0 + float(col) * tile
			var ty := rect.position.y + 10.0 + float(row) * tile
			if tx + tile > rect.end.x - 10.0 or ty + tile > rect.end.y - 10.0:
				continue
			draw_rect(Rect2(tx, ty, tile, tile), Color(0.24, 0.45, 0.32, 0.10))
	Style.fill_ellipse(self, Vector2(260.0, 620.0), Vector2(220.0, 140.0), Color(1.0, 0.98, 0.76, 0.10), 36)
	Style.fill_ellipse(self, Vector2(820.0, 980.0), Vector2(210.0, 150.0), Color(1.0, 0.98, 0.76, 0.08), 36)
	Style.fill_ellipse(self, Vector2(540.0, 1280.0), Vector2(260.0, 120.0), Color(0.20, 0.12, 0.04, 0.08), 36)


func _draw_decor() -> void:
	# Fresh produce crates near the storefront.
	_draw_produce_crate(Vector2(100.0, 760.0), Color("#e85d5d"))
	_draw_produce_crate(Vector2(970.0, 720.0), Color("#f2b136"))
	# Potted plants at the shop corners.
	_draw_pot(Vector2(110.0, 1480.0), 0.85)
	_draw_pot(Vector2(970.0, 1040.0), 0.75)
	# Entrance mat on the right edge.
	var mat := Rect2(904.0, 1412.0, 112.0, 66.0)
	Style.gradient_round_rect(self, mat, 14.0, Color("#6f9c72"), Color("#46734f"), 4)
	Style.outline_round_rect(self, mat, 14.0, Style.OUTLINE_DEEP, 3.5, 4)
	# Floor arrows guiding shoppers toward the shelves.
	_draw_floor_arrow(Vector2(520.0, 740.0), Color(1, 1, 1, 0.24))
	_draw_floor_arrow(Vector2(820.0, 1280.0), Color(1, 1, 1, 0.20))


func _draw_produce_crate(center: Vector2, fruit: Color) -> void:
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, center + Vector2(0.0, 20.0), Vector2(44.0, 10.0), Color(0.15, 0.08, 0.04, 0.22))
	var box := Rect2(center.x - 40.0, center.y - 12.0, 80.0, 36.0)
	Style.gradient_round_rect(self, box.grow(3.0), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, box, 8.0, Color("#c99a62"), Color("#8a5a30"), 4)
	for i in 3:
		var fc := center + Vector2(-22.0 + float(i) * 22.0, -16.0)
		draw_circle(fc, 11.0, outline)
		Style.gradient_circle(self, fc, 8.5, fruit.lightened(0.22), fruit.darkened(0.15))
	draw_line(Vector2(center.x - 34.0, center.y + 4.0), Vector2(center.x + 34.0, center.y + 4.0), Color(0.30, 0.16, 0.06, 0.35), 3.5, true)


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


# --- market storefront wall ------------------------------------------------

func _draw_market_wall() -> void:
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, Vector2(214.0, 678.0), Vector2(186.0, 20.0), Color(0.02, 0.02, 0.10, 0.30))

	for k in range(market_level + 1, max_market_levels + 1):
		_draw_market_bay_slot(k)
	var storefront_art := Art.texture("supermarket_storefront")
	if storefront_art != null:
		if not last_drawn_art.has("supermarket_storefront"):
			last_drawn_art.append("supermarket_storefront")
		var bay_art := Art.texture("supermarket_bay")
		for k in range(1, market_level + 1):
			var wx := 368.0 + float(k - 1) * 88.0
			if bay_art != null:
				if not last_drawn_art.has("supermarket_bay"):
					last_drawn_art.append("supermarket_bay")
				Art.draw_bottom_centered(self, bay_art, Vector2(wx + 42.0, 676.0), 205.0)
			else:
				_draw_market_bay(wx, k)
		Art.draw_bottom_centered(self, storefront_art, Vector2(210.0, 676.0), 290.0)
		return

	# Side bays added by each market tier (drawn first, attached to the right).
	for k in range(1, market_level + 1):
		_draw_market_bay(368.0 + float(k - 1) * 88.0, k)

	# Main market facade: front wall with depth extruded to the back-right.
	var boom := Vector2(38.0, -24.0)
	var side := PackedVector2Array([
		Vector2(330.0, 456.0), Vector2(330.0, 676.0), Vector2(368.0, 652.0), Vector2(368.0, 432.0),
	])
	Style.gradient_polygon(self, side, Color("#2f7354"), Color("#1f523c"))
	outline_polyline(side, outline, 5.0)
	var front := PackedVector2Array([
		Vector2(90.0, 676.0), Vector2(90.0, 456.0), Vector2(210.0, 396.0), Vector2(330.0, 456.0), Vector2(330.0, 676.0),
	])
	Style.gradient_polygon(self, front, Color("#63b587"), Color("#3d8662"))
	outline_polyline(front, outline, 5.0)
	# Cream corner trims.
	for tx in [90.0, 318.0]:
		var trim := Rect2(tx, 456.0, 12.0, 220.0)
		Style.gradient_round_rect(self, trim, 4.0, Color("#fbf3e2"), Color("#d9cbb0"), 4)
		Style.outline_round_rect(self, trim, 4.0, outline, 3.0, 4)
	# Roof slabs with green shingles.
	var eave_l := Vector2(78.0, 460.0)
	var eave_r := Vector2(342.0, 460.0)
	var apex := Vector2(210.0, 388.0)
	var ridge_back := apex + boom
	var roof_r := PackedVector2Array([apex, eave_r, eave_r + boom, ridge_back])
	var roof_l := PackedVector2Array([eave_l, apex, ridge_back, eave_l + boom])
	Style.gradient_polygon(self, roof_l, Color("#e0a64a"), Color("#b97a2c"))
	outline_polyline(roof_l, outline, 5.0)
	Style.gradient_polygon(self, roof_r, Color("#c48c36"), Color("#96601f"))
	outline_polyline(roof_r, outline, 5.0)
	draw_line(apex + Vector2(0.0, 6.0), eave_l + Vector2(6.0, 4.0), Color(1, 1, 1, 0.22), 6.0, true)
	draw_line(apex, ridge_back, Color(1, 1, 1, 0.30), 5.0, true)
	draw_polyline(PackedVector2Array([Vector2(96.0, 458.0), Vector2(210.0, 402.0), Vector2(324.0, 458.0)]), Color("#fbf3e2"), 10.0, true)
	draw_polyline(PackedVector2Array([Vector2(96.0, 458.0), Vector2(210.0, 402.0), Vector2(324.0, 458.0)]), outline, 2.5, true)

	# Signboard with a shopping cart glyph on the gable.
	var sign := Rect2(168.0, 470.0, 84.0, 50.0)
	Style.gradient_round_rect(self, sign.grow(3.5), 10.0, outline, outline, 4)
	Style.gradient_round_rect(self, sign, 10.0, Color("#fff6e0"), Color("#e7d3ae"), 4)
	var sc := Vector2(210.0, 496.0)
	# Cart handle, basket and wheels.
	draw_polyline(PackedVector2Array([sc + Vector2(-22.0, -13.0), sc + Vector2(-12.0, -13.0), sc + Vector2(-7.0, 7.0), sc + Vector2(16.0, 7.0), sc + Vector2(20.0, -7.0), sc + Vector2(-10.0, -7.0)]), Color("#2d6b4c"), 3.6, true)
	draw_circle(sc + Vector2(-4.0, 15.0), 3.4, Color("#2d6b4c"))
	draw_circle(sc + Vector2(13.0, 15.0), 3.4, Color("#2d6b4c"))
	# Basket products peeking over the cart rim.
	draw_circle(sc + Vector2(-2.0, -9.0), 4.5, Color("#e85d5d"))
	draw_circle(sc + Vector2(6.0, -10.0), 4.2, Color("#f2b136"))
	draw_circle(sc + Vector2(12.0, -8.0), 3.8, Color("#56c271"))

	# Striped awning over the entrance.
	var awning := Rect2(128.0, 536.0, 164.0, 34.0)
	var stripe := 164.0 / 6.0
	for i in 6:
		var col := Color("#f2b136") if i % 2 == 0 else Color("#fff6ea")
		var rect := Rect2(awning.position.x + float(i) * stripe, awning.position.y, stripe + 1.0, awning.size.y)
		Style.gradient_round_rect(self, rect, 6.0, col.lightened(0.10), col.darkened(0.10), 4)
	Style.outline_round_rect(self, awning, 8.0, outline, 4.0, 6)

	# Door and display window under the awning.
	var door := Rect2(146.0, 576.0, 78.0, 100.0)
	Style.gradient_round_rect(self, door.grow(6.0), 26.0, Color("#fbf3e2"), Color("#d9cbb0"), 8)
	Style.outline_round_rect(self, door.grow(6.0), 26.0, outline, 4.0, 8)
	Style.gradient_round_rect(self, door, 22.0, Color("#356b4c"), Color("#16301f"), 8)
	Style.fill_ellipse(self, Vector2(185.0, 648.0), Vector2(28.0, 14.0), Color("#ffe08a"))
	draw_circle(Vector2(212.0, 626.0), 4.0, Color("#ffe08a"))
	var win := Rect2(238.0, 588.0, 62.0, 56.0)
	Style.gradient_round_rect(self, win.grow(5.0), 12.0, Color("#fbf3e2"), Color("#d9cbb0"), 6)
	Style.outline_round_rect(self, win.grow(5.0), 12.0, outline, 4.0, 6)
	Style.gradient_round_rect(self, win, 10.0, Color("#fff0bc"), Color("#e0aa4a"), 6)
	draw_line(Vector2(269.0, 592.0), Vector2(269.0, 640.0), outline, 3.0, true)
	draw_line(Vector2(242.0, 616.0), Vector2(296.0, 616.0), outline, 3.0, true)
	# Produce boxes in the shop window.
	for i in 3:
		var bx := 250.0 + float(i) * 16.0
		Style.gradient_round_rect(self, Rect2(bx, 620.0, 12.0, 12.0), 3.0, Color("#c99a62"), Color("#8a5a30"), 3)


## Reserved footprint for a market bay that has not been built yet.
func _draw_market_bay_slot(k: int) -> void:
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
	_text_centered("BAY %d" % k, Vector2(cx, slot.position.y + slot.size.y - 10.0), 18, Color(0.90, 0.96, 1.0, 0.62))


func _text_centered(text: String, baseline_center: Vector2, font_size: int, color: Color) -> void:
	var font: Font = ThemeDB.fallback_font
	if font == null:
		return
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var pos := Vector2(baseline_center.x - width * 0.5, baseline_center.y)
	draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 4, Color(0.03, 0.05, 0.14, 0.75))
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)


func _draw_market_bay(wx: float, k: int) -> void:
	var outline := Style.OUTLINE_DEEP
	var side := PackedVector2Array([
		Vector2(wx + 84.0, 532.0), Vector2(wx + 84.0, 676.0), Vector2(wx + 100.0, 666.0), Vector2(wx + 100.0, 522.0),
	])
	Style.gradient_polygon(self, side, Color("#2a6650"), Color("#1c4838"))
	outline_polyline(side, outline, 4.5)
	var front := PackedVector2Array([
		Vector2(wx, 676.0), Vector2(wx, 532.0), Vector2(wx + 42.0, 492.0), Vector2(wx + 84.0, 532.0), Vector2(wx + 84.0, 676.0),
	])
	Style.gradient_polygon(self, front, Color("#74c495") if k % 2 == 1 else Color("#66b687"), Color("#3d8662"))
	outline_polyline(front, outline, 4.5)
	draw_polyline(PackedVector2Array([Vector2(wx - 5.0, 534.0), Vector2(wx + 42.0, 491.0), Vector2(wx + 89.0, 534.0)]), outline, 21.0, true)
	draw_polyline(PackedVector2Array([Vector2(wx - 5.0, 534.0), Vector2(wx + 42.0, 491.0), Vector2(wx + 89.0, 534.0)]), Color("#e0a64a"), 14.0, true)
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
	draw_polyline(PackedVector2Array([Vector2(wx - 2.0, 540.0), Vector2(wx + 42.0, 498.0), Vector2(wx + 86.0, 540.0)]), Color("#f2b136"), 8.0, true)


func outline_polyline(pts: PackedVector2Array, color: Color, width: float) -> void:
	if pts.size() < 2:
		return
	var closed := PackedVector2Array(pts)
	closed.append(pts[0])
	draw_polyline(closed, color, width, true)


# --- warehouse -------------------------------------------------------------

func _draw_warehouse() -> void:
	var c := WAREHOUSE_POINT
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, c + Vector2(0.0, 44.0), Vector2(118.0, 22.0), Color(0.02, 0.02, 0.10, 0.26))
	var warehouse_art := Art.texture("supermarket_warehouse")
	if warehouse_art != null:
		last_drawn_art.append("supermarket_warehouse")
		Art.draw_bottom_centered(self, warehouse_art, Vector2(c.x, c.y + 48.0), 170.0)
		return
	# Wooden pallet floor.
	var pallet := Rect2(c.x - 110.0, c.y + 18.0, 220.0, 30.0)
	Style.gradient_round_rect(self, pallet.grow(3.0), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, pallet, 8.0, Color("#c99a62"), Color("#8a5a30"), 4)
	for i in 5:
		var px := pallet.position.x + 22.0 + float(i) * 44.0
		draw_line(Vector2(px, pallet.position.y + 3.0), Vector2(px, pallet.end.y - 3.0), Color(0.28, 0.14, 0.05, 0.40), 3.0, true)
	# Back crates / blue tote.
	var tote := Rect2(c.x - 96.0, c.y - 26.0, 64.0, 46.0)
	Style.gradient_round_rect(self, tote.grow(3.5), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, tote, 8.0, Color("#5b8fd8"), Color("#2f5c9c"), 4)
	draw_line(Vector2(tote.position.x + 10.0, tote.position.y + 18.0), Vector2(tote.end.x - 10.0, tote.position.y + 18.0), Color(1, 1, 1, 0.26), 4.0, true)
	# Cardboard box stack.
	_draw_box(Vector2(c.x - 14.0, c.y - 12.0), 86.0, 58.0, Color("#d6a46a"), Color("#a6763e"))
	_draw_box(Vector2(c.x + 64.0, c.y - 4.0), 74.0, 50.0, Color("#c9955c"), Color("#996a36"))
	_draw_box(Vector2(c.x + 20.0, c.y - 46.0), 72.0, 44.0, Color("#e0b27a"), Color("#b2844c"))
	# Tape and produce sticker on the top box.
	var top := Rect2(c.x - 16.0, c.y - 68.0, 72.0, 8.0)
	draw_rect(top, Color("#f6e1b8"))
	draw_circle(Vector2(c.x + 34.0, c.y - 44.0), 9.0, outline)
	Style.gradient_circle(self, Vector2(c.x + 34.0, c.y - 44.0), 6.4, Color("#7bd06a"), Color("#3f9a54"))


func _draw_box(center: Vector2, w: float, h: float, top: Color, bottom: Color) -> void:
	var outline := Style.OUTLINE_DEEP
	var r := Rect2(center.x - w * 0.5, center.y - h * 0.5, w, h)
	Style.gradient_round_rect(self, r.grow(3.0), 7.0, outline, outline, 4)
	Style.gradient_round_rect(self, r, 7.0, top, bottom, 4)
	draw_line(Vector2(center.x, r.position.y + 4.0), Vector2(center.x, r.end.y - 4.0), Color(0.42, 0.25, 0.10, 0.34), 5.0, true)
	draw_line(Vector2(r.position.x + 6.0, r.position.y + 12.0), Vector2(r.end.x - 6.0, r.position.y + 12.0), Color(1, 1, 1, 0.20), 3.0, true)


# --- shelves ---------------------------------------------------------------

func _draw_shelves() -> void:
	var built := shelves_info.size()
	var unlocked := unlocked_shelf_slots()
	for i in unlocked:
		var c := shelf_center(i)
		if i >= built:
			_draw_unbuilt_shelf(i, c)
		else:
			var info: Dictionary = shelves_info[i]
			_draw_shelf(c, int(info.get("stock", 0)), int(info.get("capacity", 4)))


func _draw_unbuilt_shelf(index: int, c: Vector2) -> void:
	var r := Rect2(c - SHELF_HALF, SHELF_HALF * 2.0)
	Style.gradient_round_rect(self, r, 12.0, Color(0.18, 0.35, 0.25, 0.10), Color(0.12, 0.28, 0.20, 0.08), 6)
	Style.outline_round_rect(self, r, 12.0, Color(0.20, 0.40, 0.30, 0.30), 3.0, 6)
	var plus_c := Vector2(c.x, c.y - 10.0)
	draw_circle(plus_c, 16.0, Color(0.10, 0.16, 0.22, 0.18))
	draw_circle(plus_c, 13.0, Color(0.85, 0.92, 1.0, 0.14))
	draw_line(plus_c + Vector2(-7.0, 0.0), plus_c + Vector2(7.0, 0.0), Color(1, 1, 1, 0.50), 3.2, true)
	draw_line(plus_c + Vector2(0.0, -7.0), plus_c + Vector2(0.0, 7.0), Color(1, 1, 1, 0.50), 3.2, true)
	_text_centered("SHELF %d" % (index + 1), Vector2(c.x, c.y + SHELF_HALF.y - 8.0), 16, Color(0.85, 0.94, 1.0, 0.62))


func _draw_shelf(c: Vector2, stock: int, capacity: int) -> void:
	var outline := Style.OUTLINE_DEEP
	var cap := maxi(1, capacity)
	Style.fill_ellipse(self, c + Vector2(0.0, SHELF_HALF.y + 8.0), Vector2(SHELF_HALF.x - 4.0, 13.0), Color(0.12, 0.08, 0.04, 0.24))
	# Frame body.
	var body := Rect2(c - SHELF_HALF, SHELF_HALF * 2.0)
	Style.gradient_round_rect(self, body.grow(3.5), 12.0, outline, outline, 6)
	Style.gradient_round_rect(self, body, 12.0, Color("#4b8a68"), Color("#2a5b42"), 6)
	# Inner back panel.
	var inner := body.grow(-6.0)
	Style.gradient_round_rect(self, inner, 7.0, Color("#f8efdc"), Color("#ddcdae"), 4)
	Style.outline_round_rect(self, inner, 7.0, Color(0.15, 0.28, 0.20, 0.55), 2.0, 4)
	# Shelf boards.
	for by in [c.y - 5.0, c.y + 21.0]:
		var board := Rect2(body.position.x + 6.0, by, body.size.x - 12.0, 6.0)
		Style.gradient_round_rect(self, board, 3.0, Color("#d9a86c"), Color("#a8743f"), 4)
	# Product slots in two rows.
	var cols := int(ceil(float(cap) / 2.0))
	cols = clampi(cols, 1, 4)
	var span := inner.size.x - 12.0
	var cell_w := span / float(cols)
	var item_w := minf(24.0, cell_w - 5.0)
	var item_h := 17.0
	for idx in cap:
		var row := idx / cols
		var col := idx % cols
		var cx := inner.position.x + 6.0 + cell_w * (float(col) + 0.5)
		var cy := (c.y - 19.0) if row == 0 else (c.y + 8.0)
		if idx < stock:
			var col_hex: String = PRODUCT_COLORS[posmod(idx, PRODUCT_COLORS.size())]
			var col_c := Color(col_hex)
			var item := Rect2(cx - item_w * 0.5, cy - item_h * 0.5, item_w, item_h)
			Style.gradient_round_rect(self, item.grow(1.5), 3.0, outline, outline, 4)
			Style.gradient_round_rect(self, item, 3.0, col_c.lightened(0.16), col_c.darkened(0.18), 4)
			draw_line(Vector2(item.position.x + 3.0, item.position.y + item.size.y * 0.42), Vector2(item.end.x - 3.0, item.position.y + item.size.y * 0.42), Color(1, 1, 1, 0.58), 2.2, true)
		else:
			var empty := Rect2(cx - item_w * 0.5, cy - item_h * 0.5, item_w, item_h)
			Style.gradient_round_rect(self, empty, 3.0, Color(0.25, 0.22, 0.16, 0.22), Color(0.18, 0.15, 0.10, 0.28), 4)
	# Price tag on the front rail.
	var tag := Rect2(body.end.x - 44.0, body.end.y - 15.0, 34.0, 12.0)
	Style.gradient_round_rect(self, tag.grow(1.5), 4.0, outline, outline, 4)
	Style.gradient_round_rect(self, tag, 4.0, Color("#fffdf6"), Color("#e6dcc6"), 4)
	draw_line(Vector2(tag.position.x + 6.0, tag.position.y + 6.0), Vector2(tag.end.x - 6.0, tag.position.y + 6.0), Color("#d9534f"), 2.2, true)
	# Top highlight.
	draw_line(Vector2(body.position.x + 12.0, body.position.y + 4.0), Vector2(body.end.x - 12.0, body.position.y + 4.0), Color(1, 1, 1, 0.24), 2.5, true)


# --- checkout --------------------------------------------------------------

func _draw_checkout() -> void:
	var outline := Style.OUTLINE_DEEP
	var desk := CHECKOUT_DESK
	# Queue lane markers on the floor.
	for i in QUEUE_SLOTS.size():
		var q: Vector2 = QUEUE_SLOTS[i]
		Style.fill_ellipse(self, q + Vector2(0.0, 26.0), Vector2(34.0, 8.0), Color(0.25, 0.18, 0.08, 0.16))
		Style.outline_round_rect(self, Rect2(q.x - 30.0, q.y + 10.0, 60.0, 24.0), 12.0, Color(1, 1, 1, 0.38), 3.0, 4)
	Style.fill_ellipse(self, Vector2(desk.position.x + desk.size.x * 0.5, desk.end.y + 10.0), Vector2(148.0, 20.0), Color(0.05, 0.15, 0.08, 0.26))

	# Cashier behind the desk once hired.
	if cashier_hired:
		_draw_cashier(desk)

	var checkout_art := Art.texture("supermarket_checkout")
	if checkout_art != null:
		if not last_drawn_art.has("supermarket_checkout"):
			last_drawn_art.append("supermarket_checkout")
		Art.draw_bottom_centered(self, checkout_art, Vector2(desk.position.x + desk.size.x * 0.5, desk.end.y + 4.0), 210.0)
		return

	# Counter body.
	Style.gradient_round_rect(self, Rect2(desk.position + Vector2(0.0, 8.0), desk.size), 14.0, Color(0.02, 0.02, 0.10, 0.30), Color(0.02, 0.02, 0.10, 0.20), 6)
	Style.gradient_round_rect(self, desk.grow(4.0), 14.0, outline, outline, 6)
	Style.gradient_round_rect(self, desk, 14.0, Color("#4f8f6d"), Color("#2c5f47"), 6)
	# Front panel with cream stripe.
	Style.gradient_round_rect(self, Rect2(desk.position.x + 8.0, desk.position.y + 10.0, desk.size.x - 16.0, 20.0), 8.0, Color("#f6ecd6"), Color("#d9c7a2"), 4)
	# Checkout conveyor belt.
	var belt := Rect2(desk.position.x + 18.0, desk.position.y + 34.0, 126.0, 30.0)
	Style.gradient_round_rect(self, belt.grow(3.0), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, belt, 8.0, Color("#5a667f"), Color("#333b52"), 4)
	for i in 4:
		var sx := belt.position.x + 14.0 + float(i) * 28.0
		draw_line(Vector2(sx, belt.position.y + 4.0), Vector2(sx + 10.0, belt.end.y - 4.0), Color(1, 1, 1, 0.16), 3.0, true)
	# Register monitor on the right.
	var monitor := Rect2(desk.end.x - 92.0, desk.position.y - 16.0, 56.0, 40.0)
	Style.gradient_round_rect(self, monitor.grow(3.0), 8.0, outline, outline, 4)
	Style.gradient_round_rect(self, monitor, 8.0, Color("#6fa8e8"), Color("#2f5fa8"), 4)
	draw_line(Vector2(desk.end.x - 64.0, desk.position.y + 24.0), Vector2(desk.end.x - 64.0, desk.position.y + 34.0), outline, 5.0, true)
	draw_line(Vector2(desk.end.x - 86.0, monitor.position.y + 10.0), Vector2(desk.end.x - 70.0, monitor.position.y + 10.0), Color(1, 1, 1, 0.55), 3.0, true)
	# Card reader and blue light.
	var reader := Rect2(desk.end.x - 40.0, desk.position.y + 38.0, 22.0, 26.0)
	Style.gradient_round_rect(self, reader.grow(2.0), 5.0, outline, outline, 4)
	Style.gradient_round_rect(self, reader, 5.0, Color("#dfe7f2"), Color("#9aa8ba"), 4)
	draw_circle(Vector2(reader.position.x + 11.0, reader.position.y + 8.0), 3.0, Color("#56d06a"))
	# Shopping bag on the belt.
	var bag := Rect2(belt.position.x + 14.0, belt.position.y - 12.0, 26.0, 28.0)
	Style.gradient_round_rect(self, bag.grow(2.0), 4.0, outline, outline, 4)
	Style.gradient_round_rect(self, bag, 4.0, Color("#f6ecd6"), Color("#cdb78f"), 4)
	draw_arc(Vector2(bag.position.x + 13.0, bag.position.y), 8.0, PI, TAU, 8, outline, 3.0, true)


func _draw_cashier(desk: Rect2) -> void:
	var cashier_art := Art.texture("supermarket_cashier")
	var cx := desk.position.x + desk.size.x * 0.5
	if cashier_art != null:
		if not last_drawn_art.has("supermarket_cashier"):
			last_drawn_art.append("supermarket_cashier")
		# The generated cashier bust carries a small counter block and the
		# checkout sprite includes the register/counter, so anchor the bust at
		# the desk top: the lower block stays hidden behind checkout while the
		# head and shoulders read above the register.
		Art.draw_bottom_centered(self, cashier_art, Vector2(cx, desk.position.y + 1.0), 150.0)
		return
	var outline := Style.OUTLINE_DEEP
	var hc := Vector2(cx, desk.position.y - 26.0)
	# Torso.
	var torso := Rect2(hc.x - 28.0, hc.y + 18.0, 56.0, 42.0)
	Style.gradient_round_rect(self, torso.grow(3.0), 12.0, outline, outline, 6)
	Style.gradient_round_rect(self, torso, 12.0, Color("#fffdf6"), Color("#e3d6bd"), 6)
	var vest := Rect2(hc.x - 20.0, hc.y + 22.0, 40.0, 34.0)
	Style.gradient_round_rect(self, vest, 8.0, Color("#e89a45"), Color("#ad5f1c"), 4)
	# Head and cap.
	draw_circle(hc, 22.0, outline)
	Style.gradient_circle(self, hc, 18.0, Color("#ffe2c4"), Color("#f2bd91"))
	var cap := Rect2(hc.x - 16.0, hc.y - 26.0, 32.0, 12.0)
	Style.gradient_round_rect(self, cap.grow(2.5), 5.0, outline, outline, 4)
	Style.gradient_round_rect(self, cap, 5.0, Color("#e89a45"), Color("#bd6b24"), 4)
	draw_circle(hc + Vector2(-6.0, -1.0), 2.5, outline)
	draw_circle(hc + Vector2(6.0, -1.0), 2.5, outline)
	draw_arc(hc + Vector2(0.0, 4.0), 5.5, 0.25, PI - 0.25, 10, outline, 2.4, true)


# --- purchase pads ---------------------------------------------------------

func _draw_pads() -> void:
	var pad_art := Art.texture("supermarket_pad")
	if pad_art != null and not pads.is_empty() and not last_drawn_art.has("supermarket_pad"):
		last_drawn_art.append("supermarket_pad")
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
