class_name FarmWorldView
extends Node2D
## Painted farm world for the movement prototype: barn/coop (grows with coop
## level), wheat field with per-plot ripeness, feed bin, buy/upgrade signposts,
## market stall, nest sockets and HUD stat pills. Pure drawing + layout helpers.

const Style := preload("res://scripts/ui/arcade_style.gd")

# Playfield bounds and station positions (root coordinates, 1080x1920).
const PLAY_RECT := Rect2(64.0, 388.0, 952.0, 1180.0)
const MONEY_PILL := Rect2(64.0, 288.0, 320.0, 84.0)
const FEED_PILL := Rect2(380.0, 288.0, 296.0, 84.0)
const COOP_PILL := Rect2(692.0, 288.0, 324.0, 84.0)
const TROUGH_CENTER := Vector2(640.0, 540.0)
const SIGN_X := 930.0
const CHICKEN_SIGN_CENTER := Vector2(930.0, 470.0)
const COOP_SIGN_CENTER := Vector2(930.0, 600.0)
const FARMHAND_SIGN_CENTER := Vector2(930.0, 726.0)
const COLLECTOR_SIGN_CENTER := Vector2(930.0, 850.0)
const SELLER_SIGN_CENTER := Vector2(930.0, 974.0)
const STALL_CENTER := Vector2(840.0, 1395.0)
const FIELD_RECT := Rect2(74.0, 1002.0, 440.0, 520.0)
const PLOT_COUNT := 9
const PLOT_COLS := 3
const PLOT_ORIGIN := Vector2(154.0, 1080.0)
const PLOT_STEP := Vector2(140.0, 134.0)

var coop_level := 0
var nest_count := 5
var plot_timers: Array = []
var wheat_regrow_ticks := 20
var feed_shown := 0
var seller_hired := false


func configure(p_coop_level: int, p_nest_count: int, p_plot_timers: Array, p_feed: int, p_regrow_ticks: int) -> void:
	coop_level = p_coop_level
	nest_count = maxi(1, p_nest_count)
	plot_timers = p_plot_timers.duplicate()
	wheat_regrow_ticks = maxi(1, p_regrow_ticks)
	feed_shown = p_feed
	queue_redraw()


func set_plots(p_plot_timers: Array) -> void:
	plot_timers = p_plot_timers.duplicate()
	queue_redraw()


func set_feed(p_feed: int) -> void:
	if feed_shown == p_feed:
		return
	feed_shown = p_feed
	queue_redraw()


func set_coop(p_coop_level: int, p_nest_count: int, p_regrow_ticks: int) -> void:
	coop_level = p_coop_level
	nest_count = maxi(1, p_nest_count)
	wheat_regrow_ticks = maxi(1, p_regrow_ticks)
	queue_redraw()


func set_seller(value: bool) -> void:
	if seller_hired == value:
		return
	seller_hired = value
	queue_redraw()


static func sign_label_rect(center: Vector2) -> Rect2:
	return Rect2(center.x - 118.0, center.y - 78.0, 236.0, 36.0)


func plot_center(i: int) -> Vector2:
	var col := i % PLOT_COLS
	var row := i / PLOT_COLS
	return PLOT_ORIGIN + Vector2(float(col) * PLOT_STEP.x, float(row) * PLOT_STEP.y)


func nest_center(slot: int) -> Vector2:
	var per_row := 5
	var row := slot / per_row
	var col := slot % per_row
	var in_row := mini(per_row, maxi(1, nest_count - row * per_row))
	var x := 506.0 + (float(col) - float(in_row - 1) * 0.5) * 136.0
	var y := 836.0 + float(row) * 112.0
	return Vector2(x, y)


func chicken_anchor(i: int, total: int) -> Vector2:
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
	_draw_paths()
	_draw_barn()
	_draw_trough()
	_draw_sign(CHICKEN_SIGN_CENTER, "chicken")
	_draw_sign(COOP_SIGN_CENTER, "coop")
	_draw_sign(FARMHAND_SIGN_CENTER, "farmhand")
	_draw_sign(COLLECTOR_SIGN_CENTER, "collector")
	_draw_sign(SELLER_SIGN_CENTER, "seller")
	_draw_label_pills()
	_draw_nests()
	_draw_field()
	_draw_stall()
	_draw_stat_pills()


func _draw_playfield() -> void:
	var rect := PLAY_RECT
	var radius := 40.0
	Style.gradient_round_rect(self, Rect2(rect.position + Vector2(0.0, 8.0), rect.size), radius, Color(0.02, 0.02, 0.10, 0.35), Color(0.02, 0.02, 0.10, 0.22), 8)
	Style.gradient_round_rect(self, rect, radius, Color("#57a962"), Color("#2f7547"), 8)
	Style.outline_round_rect(self, rect, radius, Style.OUTLINE_DEEP, 6.0, 8)
	Style.outline_round_rect(self, rect.grow(-8.0), radius - 7.0, Color(1, 1, 1, 0.14), 3.0, 8)
	# Deterministic grass tufts.
	var seeds := [0.06, 0.13, 0.24, 0.33, 0.44, 0.56, 0.64, 0.73, 0.82, 0.9]
	for i in seeds.size():
		var fx: float = rect.position.x + rect.size.x * float(seeds[i])
		var fy: float = rect.position.y + 34.0 + float((i * 37) % 90)
		draw_line(Vector2(fx, fy), Vector2(fx - 7.0, fy - 12.0), Color(0.15, 0.42, 0.22, 0.55), 4.0, true)
		draw_line(Vector2(fx, fy), Vector2(fx, fy - 15.0), Color(0.15, 0.42, 0.22, 0.55), 4.0, true)
		draw_line(Vector2(fx, fy), Vector2(fx + 7.0, fy - 12.0), Color(0.15, 0.42, 0.22, 0.55), 4.0, true)
		var fy2: float = rect.position.y + rect.size.y - 36.0 - float((i * 53) % 70)
		draw_line(Vector2(fx + 30.0, fy2), Vector2(fx + 24.0, fy2 - 11.0), Color(0.15, 0.42, 0.22, 0.45), 4.0, true)
		draw_line(Vector2(fx + 30.0, fy2), Vector2(fx + 36.0, fy2 - 11.0), Color(0.15, 0.42, 0.22, 0.45), 4.0, true)


func _draw_label_pills() -> void:
	# Backing pills behind the signpost labels (keep text readable over posts).
	for center in [CHICKEN_SIGN_CENTER, COOP_SIGN_CENTER, FARMHAND_SIGN_CENTER, COLLECTOR_SIGN_CENTER, SELLER_SIGN_CENTER]:
		var r: Rect2 = sign_label_rect(center)
		Style.glossy_pill(self, r, r.size.y * 0.5, Color("#2d376c"), Color("#1c234e"), Color("#6273b0"), 0.10)


func _draw_paths() -> void:
	var col := Color(0.86, 0.74, 0.48, 0.42)
	var pts := [
		Vector2(294.0, 1002.0), Vector2(250.0, 940.0), Vector2(210.0, 760.0), Vector2(220.0, 690.0),
	]
	for i in pts.size() - 1:
		draw_line(pts[i], pts[i + 1], col, 58.0, true)
	draw_line(Vector2(220.0, 690.0), Vector2(540.0, 650.0), col, 52.0, true)
	draw_line(Vector2(540.0, 650.0), Vector2(640.0, 594.0), col, 52.0, true)
	draw_line(Vector2(840.0, 966.0), Vector2(840.0, 1120.0), col, 58.0, true)


func _draw_barn() -> void:
	var outline := Style.OUTLINE_DEEP
	Style.fill_ellipse(self, Vector2(240.0, 674.0), Vector2(188.0, 20.0), Color(0.02, 0.02, 0.10, 0.28))

	# Coop wings added by each coop level (behind the main barn).
	for k in range(1, coop_level + 1):
		var wx := 352.0 + float(k - 1) * 98.0
		var wing_body := Rect2(wx, 492.0, 92.0, 178.0)
		var wing_roof := PackedVector2Array([
			Vector2(wx - 10.0, 496.0), Vector2(wx + 46.0, 454.0), Vector2(wx + 102.0, 496.0),
		])
		var roof_out := PackedVector2Array()
		for p in wing_roof:
			roof_out.append(Vector2(wx + 46.0, 496.0) + (p - Vector2(wx + 46.0, 496.0)) * 1.14)
		draw_colored_polygon(roof_out, outline)
		Style.gradient_polygon(self, wing_roof, Color("#b8473c"), Color("#8c2e2a"))
		Style.gradient_round_rect(self, wing_body.grow(4.0), 10.0, outline, outline, 4)
		Style.gradient_round_rect(self, wing_body, 10.0, Color("#e4674f") if k % 2 == 1 else Color("#d95a45"), Color("#b23d33"), 4)
		var win := Rect2(wx + 30.0, 524.0, 32.0, 32.0)
		Style.gradient_round_rect(self, win.grow(4.0), 7.0, outline, outline, 4)
		Style.gradient_round_rect(self, win, 7.0, Color("#ffe9a8"), Color("#e8b64a"), 4)
		draw_line(Vector2(wx + 46.0, 524.0), Vector2(wx + 46.0, 556.0), outline, 3.0, true)
		draw_line(Vector2(wx + 30.0, 540.0), Vector2(wx + 62.0, 540.0), outline, 3.0, true)

	# Main barn roof.
	var roof := PackedVector2Array([Vector2(66.0, 440.0), Vector2(220.0, 392.0), Vector2(374.0, 440.0)])
	var roof_out := PackedVector2Array()
	for p in roof:
		roof_out.append(Vector2(220.0, 440.0) + (p - Vector2(220.0, 440.0)) * 1.13)
	draw_colored_polygon(roof_out, outline)
	Style.gradient_polygon(self, roof, Color("#c2473c"), Color("#8e2b2a"))
	draw_line(Vector2(74.0, 436.0), Vector2(220.0, 404.0), Color(1, 1, 1, 0.18), 6.0, true)

	# Main barn body.
	var body := Rect2(90.0, 436.0, 260.0, 234.0)
	Style.gradient_round_rect(self, body.grow(4.0), 10.0, outline, outline, 4)
	Style.gradient_round_rect(self, body, 10.0, Color("#e2564a"), Color("#b23a32"), 4)
	Style.gradient_round_rect(self, Rect2(90.0, 436.0, 260.0, 16.0), 6.0, Color("#f4f8ff"), Color("#d5e0f5"), 4)
	draw_line(Vector2(94.0, 452.0), Vector2(346.0, 452.0), outline, 3.0, true)
	# Loft window.
	draw_circle(Vector2(220.0, 498.0), 27.0, outline)
	draw_circle(Vector2(220.0, 498.0), 21.0, Color("#ffe9a8"))
	draw_line(Vector2(199.0, 498.0), Vector2(241.0, 498.0), outline, 4.0, true)
	draw_line(Vector2(220.0, 477.0), Vector2(220.0, 519.0), outline, 4.0, true)
	# Double door with white cross.
	var door := Rect2(178.0, 548.0, 84.0, 122.0)
	Style.gradient_round_rect(self, door.grow(4.0), 10.0, outline, outline, 4)
	Style.gradient_round_rect(self, door, 10.0, Color("#6b2c18"), Color("#4a1c0f"), 4)
	draw_line(Vector2(182.0, 552.0), Vector2(258.0, 666.0), Color("#f4f8ff"), 7.0, true)
	draw_line(Vector2(258.0, 552.0), Vector2(182.0, 666.0), Color("#f4f8ff"), 7.0, true)
	draw_line(Vector2(220.0, 552.0), Vector2(220.0, 666.0), outline, 4.0, true)


func _draw_trough() -> void:
	var c := TROUGH_CENTER
	Style.fill_ellipse(self, Vector2(c.x, c.y + 54.0), Vector2(104.0, 18.0), Color(0.02, 0.02, 0.10, 0.28))
	var outer := Rect2(c.x - 92.0, c.y - 42.0, 184.0, 88.0)
	Style.gradient_round_rect(self, outer.grow(4.0), 22.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 8)
	Style.gradient_round_rect(self, outer, 22.0, Color("#c98b4e"), Color("#8d5a2b"), 8)
	var inner := Rect2(c.x - 76.0, c.y - 28.0, 152.0, 58.0)
	Style.gradient_round_rect(self, inner, 16.0, Color("#4d2f16"), Color("#3a2210"), 8)
	Style.outline_round_rect(self, inner, 16.0, Color(0.02, 0.02, 0.08, 0.55), 3.0, 8)
	if feed_shown > 0:
		var frac := clampf(float(feed_shown) / 20.0, 0.0, 1.0)
		var rx := 34.0 + 36.0 * frac
		var ry := 10.0 + 9.0 * frac
		Style.fill_ellipse(self, Vector2(c.x, c.y + 6.0), Vector2(rx + 3.0, ry + 3.0), Style.OUTLINE_DEEP)
		Style.fill_ellipse(self, Vector2(c.x, c.y + 6.0), Vector2(rx, ry), Color("#e8b64a"))
		for g in 5:
			var gx := c.x + (float(g) - 2.0) * rx * 0.28
			draw_circle(Vector2(gx, c.y + 6.0 - ry * 0.35), 4.5, Color("#ffe28a"))


func _draw_sign(center: Vector2, kind: String) -> void:
	var post := Rect2(center.x - 9.0, center.y - 4.0, 18.0, 90.0)
	Style.gradient_round_rect(self, post.grow(3.0), 6.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, post, 6.0, Color("#d39a5a"), Color("#9a6633"), 4)
	var board := Rect2(center.x - 70.0, center.y - 38.0, 140.0, 76.0)
	Style.gradient_round_rect(self, Rect2(board.position + Vector2(0.0, 6.0), board.size), 16.0, Color(0.02, 0.02, 0.10, 0.30), Color(0.02, 0.02, 0.10, 0.20), 6)
	Style.gradient_round_rect(self, board, 16.0, Color("#fff3d9"), Color("#e6cfa2"), 6)
	Style.outline_round_rect(self, board, 16.0, Style.OUTLINE_DEEP, 5.0, 6)
	var c := center + Vector2(0.0, 4.0)
	match kind:
		"chicken":
			# Little chicken head: white circle, red comb, orange beak.
			draw_circle(c + Vector2(0.0, 0.0), 23.0, Style.OUTLINE_DEEP)
			Style.gradient_circle(self, c, 19.0, Color("#fffdf5"), Color("#efe5cf"))
			for cc in [Vector2(-10.0, -20.0), Vector2(0.0, -24.0), Vector2(10.0, -20.0)]:
				draw_circle(c + cc, 7.0, Style.OUTLINE_DEEP)
				draw_circle(c + cc, 5.0, Color("#ff4d5e"))
			draw_colored_polygon(PackedVector2Array([c + Vector2(16.0, -2.0), c + Vector2(34.0, 4.0), c + Vector2(16.0, 10.0)]), Color("#ffb02e"))
			draw_circle(c + Vector2(4.0, -3.0), 3.5, Style.OUTLINE_DEEP)
			draw_circle(c + Vector2(7.0, 12.0), 5.0, Color("#ff4d5e"))
		"coop":
			draw_colored_polygon(PackedVector2Array([Vector2(c.x - 30.0, c.y - 2.0), Vector2(c.x, c.y - 28.0), Vector2(c.x + 30.0, c.y - 2.0)]), Style.OUTLINE_DEEP)
			draw_colored_polygon(PackedVector2Array([Vector2(c.x - 24.0, c.y - 3.0), Vector2(c.x, c.y - 22.0), Vector2(c.x + 24.0, c.y - 3.0)]), Color("#c2473c"))
			var body := Rect2(c.x - 21.0, c.y - 3.0, 42.0, 26.0)
			Style.gradient_round_rect(self, body.grow(3.5), 6.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
			Style.gradient_round_rect(self, body, 6.0, Color("#e2564a"), Color("#b23a32"), 4)
			Style.gradient_round_rect(self, Rect2(c.x - 7.0, c.y + 5.0, 14.0, 18.0), 4.0, Color("#5c2413"), Color("#3d170b"), 4)
		"farmhand":
			# Golden wheat sheaf.
			for sx in [-14.0, 0.0, 14.0]:
				draw_line(c + Vector2(sx * 0.4, 26.0), c + Vector2(sx, -22.0), Color("#b98a2c"), 5.0, true)
				var head := Rect2(c.x + sx - 7.0, c.y - 32.0, 14.0, 24.0)
				Style.gradient_round_rect(self, head.grow(3.0), 8.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 6)
				Style.gradient_round_rect(self, head, 8.0, Color("#ffe06a"), Color("#e0a52a"), 6)
		"collector":
			# Egg resting in a small straw nest.
			_outlined_ellipse(c + Vector2(0.0, 18.0), Vector2(30.0, 9.0), Color("#b9853c"), 3.0)
			_outlined_ellipse(c + Vector2(0.0, -4.0), Vector2(15.0, 20.0), Color("#fffdf4"), 3.5)
			Style.fill_ellipse(self, c + Vector2(-5.0, -10.0), Vector2(4.0, 6.0), Color(1, 1, 1, 0.85))
		_:
			# Seller: gold coin.
			draw_circle(c, 26.0, Style.OUTLINE_DEEP)
			Style.gradient_circle(self, c, 22.0, Color("#ffe27a"), Color("#e8a318"))
			draw_arc(c, 13.0, 0.0, TAU, 20, Color("#b8780d"), 4.0, true)
			Style.fill_ellipse(self, c + Vector2(-6.0, -7.0), Vector2(6.0, 4.0), Color(1, 1, 1, 0.6))


func _draw_nests() -> void:
	for slot in nest_count:
		var c := nest_center(slot)
		_outlined_ellipse(c + Vector2(0.0, 4.0), Vector2(50.0, 28.0), Color("#b9853c"), 4.0)
		Style.fill_ellipse(self, c, Vector2(38.0, 19.0), Color("#6d4a1f"))
		Style.fill_ellipse(self, c + Vector2(0.0, -3.0), Vector2(35.0, 15.0), Color("#2a1c0c"))
		for a in [0.35, 1.15, 2.0, 2.8]:
			var p0 := c + Vector2(cos(a) * 40.0, sin(a) * 22.0)
			var p1 := c + Vector2(cos(a + 0.35) * 52.0, sin(a + 0.35) * 29.0)
			draw_line(p0, p1, Color("#ffd98a"), 4.0, true)


func _draw_field() -> void:
	var rect := FIELD_RECT
	Style.gradient_round_rect(self, Rect2(rect.position + Vector2(0.0, 6.0), rect.size), 26.0, Color(0.02, 0.02, 0.10, 0.28), Color(0.02, 0.02, 0.10, 0.18), 8)
	Style.gradient_round_rect(self, rect, 26.0, Color("#7a5230"), Color("#5d3c22"), 8)
	Style.outline_round_rect(self, rect, 26.0, Style.OUTLINE_DEEP, 5.0, 8)
	Style.outline_round_rect(self, rect.grow(-7.0), 20.0, Color(1, 1, 1, 0.10), 3.0, 8)
	for i in PLOT_COUNT:
		var c := plot_center(i)
		var plot := Rect2(c.x - 52.0, c.y - 46.0, 104.0, 92.0)
		Style.gradient_round_rect(self, Rect2(plot.position + Vector2(0.0, 5.0), plot.size), 16.0, Color(0.02, 0.02, 0.10, 0.25), Color(0.02, 0.02, 0.10, 0.18), 6)
		Style.gradient_round_rect(self, plot, 16.0, Color("#8f6238"), Color("#6f4a28"), 6)
		Style.outline_round_rect(self, plot, 16.0, Style.OUTLINE_DEEP, 4.0, 6)
		for fy in [-26.0, 0.0, 26.0]:
			draw_line(Vector2(c.x - 42.0, c.y + fy), Vector2(c.x + 42.0, c.y + fy), Color(0.22, 0.12, 0.05, 0.35), 4.0, true)
		var timer := int(plot_timers[i]) if i < plot_timers.size() else 0
		if timer <= 0:
			# Ripe golden wheat stalks.
			for sx in [-34.0, -17.0, 0.0, 17.0, 34.0]:
				var base := Vector2(c.x + sx, c.y + 30.0)
				var top := Vector2(c.x + sx + sin(float(i) + sx) * 4.0, c.y - 24.0)
				draw_line(base, top, Color("#c2952e"), 5.0, true)
				draw_line(base, Vector2(c.x + sx - 8.0, c.y - 2.0), Color("#7bbd4f"), 4.0, true)
				var head := Rect2(top.x - 8.0, top.y - 16.0, 16.0, 30.0)
				Style.gradient_round_rect(self, head.grow(3.0), 9.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 6)
				Style.gradient_round_rect(self, head, 9.0, Color("#ffe06a"), Color("#e0a52a"), 6)
		else:
			# Growing green sprouts, scaling with regrow progress.
			var grow := clampf(1.0 - float(timer) / float(maxi(1, wheat_regrow_ticks)), 0.25, 1.0)
			for sx in [-30.0, 0.0, 30.0]:
				var base := Vector2(c.x + sx, c.y + 18.0)
				var h := 26.0 * grow
				draw_line(base, base + Vector2(-6.0, -h), Color("#6fbf58"), 5.0, true)
				draw_line(base, base + Vector2(6.0, -h), Color("#89d66c"), 5.0, true)
			# Small stubble dots.
			for sx in [-20.0, 20.0]:
				draw_circle(Vector2(c.x + sx, c.y + 28.0), 4.0, Color("#c2952e"))


func _draw_stall() -> void:
	var cx := STALL_CENTER.x
	Style.fill_ellipse(self, Vector2(cx, 1378.0), Vector2(150.0, 22.0), Color(0.02, 0.02, 0.10, 0.28))
	for px in [cx - 118.0, cx + 106.0]:
		var post := Rect2(px, 1212.0, 14.0, 158.0)
		Style.gradient_round_rect(self, post.grow(3.0), 5.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, post, 5.0, Color("#f1e7d2"), Color("#c6b695"), 4)
	# Striped awning with scalloped hem.
	var awning := Rect2(cx - 132.0, 1150.0, 264.0, 76.0)
	var stripe := 44.0
	for i in 6:
		var col := Color("#ff5d6c") if i % 2 == 0 else Color("#fff6ea")
		var rect := Rect2(awning.position.x + float(i) * stripe, awning.position.y, stripe, awning.size.y)
		Style.gradient_round_rect(self, rect, 10.0, col.lightened(0.10), col.darkened(0.10), 4)
		Style.fill_ellipse(self, Vector2(rect.position.x + stripe * 0.5, awning.position.y + awning.size.y), Vector2(stripe * 0.5, 16.0), col)
	Style.outline_round_rect(self, awning, 12.0, Style.OUTLINE_DEEP, 5.0, 6)
	# Crates on the counter.
	for i in 2:
		var crate := Rect2(cx - 86.0 + float(i) * 112.0, 1240.0, 44.0, 34.0)
		Style.gradient_round_rect(self, crate.grow(3.0), 7.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, crate, 7.0, Color("#e0b070"), Color("#b47c3c"), 4)
		draw_line(Vector2(crate.position.x + 8.0, crate.position.y + 12.0), Vector2(crate.position.x + 36.0, crate.position.y + 12.0), Color("#8a5a26"), 4.0, true)
	# Vendor behind the counter once the seller is hired.
	if seller_hired:
		var hc := Vector2(cx, 1246.0)
		Style.gradient_round_rect(self, Rect2(cx - 27.0, 1258.0, 54.0, 20.0), 8.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
		Style.gradient_round_rect(self, Rect2(cx - 23.0, 1260.0, 46.0, 18.0), 7.0, Color("#fff6ea"), Color("#d8c6a8"), 4)
		draw_circle(hc, 23.0, Style.OUTLINE_DEEP)
		Style.gradient_circle(self, hc, 19.0, Color("#ffe2c4"), Color("#f2bd91"))
		Style.fill_ellipse(self, hc + Vector2(0.0, -12.0), Vector2(19.0, 10.0), Color("#3b2a20"))
		draw_circle(hc + Vector2(-6.0, -1.0), 2.6, Style.OUTLINE_DEEP)
		draw_circle(hc + Vector2(6.0, -1.0), 2.6, Style.OUTLINE_DEEP)
		draw_arc(hc + Vector2(0.0, 4.0), 6.0, 0.25, PI - 0.25, 10, Style.OUTLINE_DEEP, 2.6, true)
		draw_circle(hc + Vector2(-13.0, 6.0), 2.6, Color(1.0, 0.45, 0.45, 0.35))
		draw_circle(hc + Vector2(13.0, 6.0), 2.6, Color(1.0, 0.45, 0.45, 0.35))
	# Counter drawn last so the vendor sits behind it.
	var counter := Rect2(cx - 128.0, 1272.0, 256.0, 84.0)
	Style.gradient_round_rect(self, counter.grow(4.0), 14.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 6)
	Style.gradient_round_rect(self, counter, 14.0, Color("#d18a48"), Color("#8f5626"), 6)
	Style.gradient_round_rect(self, Rect2(cx - 116.0, 1280.0, 232.0, 18.0), 8.0, Color(1, 1, 1, 0.30), Color(1, 1, 1, 0.04), 4)
	for i in 3:
		var lx := cx - 64.0 + float(i) * 64.0
		draw_line(Vector2(lx, 1308.0), Vector2(lx, 1352.0), Color(0.25, 0.13, 0.05, 0.45), 4.0, true)


func _draw_stat_pills() -> void:
	for pill in [MONEY_PILL, FEED_PILL, COOP_PILL]:
		var rect: Rect2 = pill
		Style.glossy_pill(self, rect, rect.size.y * 0.5, Color("#2d376c"), Color("#1c234e"), Color("#6273b0"), 0.10)

	# Coin icon.
	var cc := Vector2(MONEY_PILL.position.x + 48.0, MONEY_PILL.position.y + 42.0)
	draw_circle(cc, 29.0, Style.OUTLINE_DEEP)
	Style.gradient_circle(self, cc, 24.0, Color("#ffe27a"), Color("#e8a318"))
	draw_arc(cc, 15.0, 0.0, TAU, 24, Color("#b8780d"), 4.0, true)
	Style.fill_ellipse(self, cc + Vector2(-7.0, -8.0), Vector2(7.0, 5.0), Color(1, 1, 1, 0.6))

	# Feed bag icon.
	var fc := Vector2(FEED_PILL.position.x + 48.0, FEED_PILL.position.y + 42.0)
	var bag := Rect2(fc.x - 21.0, fc.y - 17.0, 42.0, 40.0)
	Style.gradient_round_rect(self, bag.grow(4.0), 10.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, bag, 10.0, Color("#e2b06a"), Color("#b47c3c"), 4)
	draw_colored_polygon(PackedVector2Array([
		Vector2(fc.x - 15.0, fc.y - 16.0), Vector2(fc.x - 8.0, fc.y - 27.0), Vector2(fc.x - 3.0, fc.y - 16.0),
	]), Style.OUTLINE_DEEP)
	draw_colored_polygon(PackedVector2Array([
		Vector2(fc.x + 15.0, fc.y - 16.0), Vector2(fc.x + 8.0, fc.y - 27.0), Vector2(fc.x + 3.0, fc.y - 16.0),
	]), Style.OUTLINE_DEEP)
	draw_line(Vector2(fc.x - 17.0, fc.y - 14.0), Vector2(fc.x + 17.0, fc.y - 14.0), Color("#8a5a26"), 5.0, true)
	for gp in [Vector2(-9.0, 2.0), Vector2(0.0, 6.0), Vector2(9.0, 2.0), Vector2(0.0, -4.0)]:
		draw_circle(fc + gp, 4.0, Color("#ffe9a8"))

	# Little coop icon.
	var bc := Vector2(COOP_PILL.position.x + 48.0, COOP_PILL.position.y + 44.0)
	draw_colored_polygon(PackedVector2Array([
		Vector2(bc.x - 26.0, bc.y - 4.0), Vector2(bc.x, bc.y - 28.0), Vector2(bc.x + 26.0, bc.y - 4.0),
	]), Style.OUTLINE_DEEP)
	draw_colored_polygon(PackedVector2Array([
		Vector2(bc.x - 20.0, bc.y - 5.0), Vector2(bc.x, bc.y - 22.0), Vector2(bc.x + 20.0, bc.y - 5.0),
	]), Color("#c2473c"))
	var bbody := Rect2(bc.x - 18.0, bc.y - 5.0, 36.0, 24.0)
	Style.gradient_round_rect(self, bbody.grow(3.5), 5.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 4)
	Style.gradient_round_rect(self, bbody, 5.0, Color("#e2564a"), Color("#b23a32"), 4)
	Style.gradient_round_rect(self, Rect2(bc.x - 6.0, bc.y + 3.0, 12.0, 16.0), 3.0, Color("#5c2413"), Color("#3d170b"), 4)
