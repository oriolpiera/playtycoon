class_name ArcadeStyle
extends RefCounted
## Shared glossy visual language for Play Tycoon game screens.
## Vector helpers, HUD label factories and reusable painted widgets.

const BG := Color("#191c46")
const BG_TILE := Color("#1e2252")
const GRID_COLOR := Color(1, 1, 1, 0.028)
const OUTLINE := Color("#12173c")
const OUTLINE_DEEP := Color("#0a0f2c")
const PANEL_TOP := Color("#1d285b")
const PANEL_BOTTOM := Color("#0f1639")
const FRAME_TOP := Color("#f4f8ff")
const FRAME_BOTTOM := Color("#aebfe4")
const BEVEL_TOP := Color("#7e95c8")
const BEVEL_BOTTOM := Color("#495b92")
const TITLE_TOP := Color("#69b8ff")
const TITLE_BOTTOM := Color("#2c7fe9")
const TITLE_RIM := Color("#9fd3ff")
const GLASS_TOP := Color("#303a72")
const GLASS_BOTTOM := Color("#1d2450")
const GLASS_RIM := Color("#6a7bb8")
const HUD_OUTLINE := Color("#11183f")
const TEXT_SOFT := Color("#d7e8ff")
const TEXT_MUTED := Color("#a9b8e2")


# --- drawing primitives -----------------------------------------------------

static func round_rect_points(rect: Rect2, radius: float, segments: int = 6) -> PackedVector2Array:
	var r := minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	var x := rect.position.x
	var y := rect.position.y
	var w := rect.size.x
	var h := rect.size.y
	var pts := PackedVector2Array()
	var corners := [
		[Vector2(x + r, y + r), 180.0],
		[Vector2(x + w - r, y + r), 270.0],
		[Vector2(x + w - r, y + h - r), 0.0],
		[Vector2(x + r, y + h - r), 90.0],
	]
	for corner in corners:
		var center: Vector2 = corner[0]
		var start: float = corner[1]
		for i in segments + 1:
			var ang := deg_to_rad(start + 90.0 * float(i) / float(segments))
			pts.append(center + Vector2(cos(ang), sin(ang)) * r)
	return pts


static func gradient_round_rect(ci: CanvasItem, rect: Rect2, radius: float, top: Color, bottom: Color, segments: int = 6) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var pts := round_rect_points(rect, radius, segments)
	var cols := PackedColorArray()
	var h := maxf(rect.size.y, 1.0)
	for p in pts:
		var t := clampf((p.y - rect.position.y) / h, 0.0, 1.0)
		cols.append(top.lerp(bottom, t))
	ci.draw_polygon(pts, cols)


static func outline_round_rect(ci: CanvasItem, rect: Rect2, radius: float, color: Color, width: float, segments: int = 6) -> void:
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var pts := round_rect_points(rect, radius, segments)
	pts.append(pts[0])
	ci.draw_polyline(pts, color, width, true)


static func circle_points(center: Vector2, radius: float, segments: int = 40) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in segments:
		var ang := TAU * float(i) / float(segments)
		pts.append(center + Vector2(cos(ang), sin(ang)) * radius)
	return pts


static func gradient_circle(ci: CanvasItem, center: Vector2, radius: float, top: Color, bottom: Color, segments: int = 40) -> void:
	if radius <= 0.0:
		return
	var pts := circle_points(center, radius, segments)
	var cols := PackedColorArray()
	var diameter := maxf(radius * 2.0, 1.0)
	for p in pts:
		var t := clampf((p.y - (center.y - radius)) / diameter, 0.0, 1.0)
		cols.append(top.lerp(bottom, t))
	ci.draw_polygon(pts, cols)


static func fill_ellipse(ci: CanvasItem, center: Vector2, radii: Vector2, color: Color, segments: int = 28) -> void:
	var pts := PackedVector2Array()
	for i in segments:
		var ang := TAU * float(i) / float(segments)
		pts.append(center + Vector2(cos(ang) * radii.x, sin(ang) * radii.y))
	ci.draw_colored_polygon(pts, color)


static func gradient_polygon(ci: CanvasItem, pts: PackedVector2Array, top: Color, bottom: Color) -> void:
	var min_y := INF
	var max_y := -INF
	for p in pts:
		min_y = minf(min_y, p.y)
		max_y = maxf(max_y, p.y)
	var span := maxf(max_y - min_y, 1.0)
	var cols := PackedColorArray()
	for p in pts:
		cols.append(top.lerp(bottom, clampf((p.y - min_y) / span, 0.0, 1.0)))
	ci.draw_polygon(pts, cols)


# --- reusable painted widgets -----------------------------------------------

static func textured_field(ci: CanvasItem, size: Vector2) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, size), BG)
	var tile := 54.0
	var cols := int(ceil(size.x / tile))
	var rows := int(ceil(size.y / tile))
	for ty in rows:
		for tx in cols:
			if (tx + ty) % 2 == 0:
				ci.draw_rect(Rect2(float(tx) * tile, float(ty) * tile, tile, tile), BG_TILE)
	fill_ellipse(ci, Vector2(size.x * 0.5, size.y * 0.43), Vector2(size.x * 0.52, size.y * 0.34), Color(0.35, 0.42, 0.85, 0.06), 48)


static func glossy_pill(ci: CanvasItem, rect: Rect2, radius: float, top: Color, bottom: Color, rim: Color, gloss_alpha: float) -> void:
	gradient_round_rect(ci, Rect2(rect.position + Vector2(0.0, 7.0), rect.size), radius, Color(0.02, 0.02, 0.10, 0.38), Color(0.02, 0.02, 0.10, 0.26), 8)
	gradient_round_rect(ci, rect, radius, top, bottom, 8)
	outline_round_rect(ci, rect, radius, rim, 3.0, 8)
	var gloss := Rect2(rect.position.x + rect.size.x * 0.08, rect.position.y + rect.size.y * 0.09, rect.size.x * 0.84, rect.size.y * 0.34)
	gradient_round_rect(ci, gloss, gloss.size.y * 0.5, Color(1, 1, 1, gloss_alpha), Color(1, 1, 1, 0.0), 6)


static func recessed_socket(ci: CanvasItem, rect: Rect2, radius: float) -> void:
	gradient_round_rect(ci, Rect2(rect.position + Vector2(0.0, 5.0), rect.size), radius, Color(0.02, 0.02, 0.10, 0.30), Color(0.02, 0.02, 0.10, 0.20), 6)
	gradient_round_rect(ci, rect, radius, Color("#121940"), Color("#1e2756"), 6)
	outline_round_rect(ci, rect, radius, Color("#3b4a86"), 3.0, 6)
	var inner := rect.grow(-5.0)
	outline_round_rect(ci, inner, maxf(radius - 4.0, 4.0), Color(0.04, 0.05, 0.15, 0.35), 2.0, 6)
	gradient_round_rect(ci, Rect2(rect.position.x + 10.0, rect.position.y + 3.0, rect.size.x - 20.0, 7.0), 4.0, Color(0.55, 0.65, 1.0, 0.12), Color(0.55, 0.65, 1.0, 0.0), 4)


static func glossy_tray(ci: CanvasItem, rect: Rect2, radius: float) -> void:
	gradient_round_rect(ci, Rect2(rect.position + Vector2(0.0, 8.0), rect.size), radius, Color(0.02, 0.02, 0.10, 0.32), Color(0.02, 0.02, 0.10, 0.22), 8)
	gradient_round_rect(ci, rect, radius, Color("#20295b"), Color("#161d47"), 8)
	outline_round_rect(ci, rect, radius, Color("#3c4b87"), 3.0, 8)
	var inner := rect.grow(-6.0)
	outline_round_rect(ci, inner, maxf(radius - 6.0, 6.0), Color(0.04, 0.05, 0.16, 0.30), 2.0, 8)
	gradient_round_rect(ci, Rect2(rect.position.x + 26.0, rect.position.y + 6.0, rect.size.x - 52.0, 10.0), 5.0, Color(0.6, 0.7, 1.0, 0.10), Color(0.6, 0.7, 1.0, 0.0), 4)


static func glossy_frame(ci: CanvasItem, rect: Rect2, radius: float = 58.0, draw_grid: bool = true, grid_step: float = 54.0) -> void:
	gradient_round_rect(ci, Rect2(rect.position + Vector2(0.0, 14.0), rect.size), radius + 2.0, Color(0.02, 0.02, 0.10, 0.42), Color(0.02, 0.02, 0.10, 0.30), 8)
	gradient_round_rect(ci, rect, radius, FRAME_TOP, FRAME_BOTTOM, 8)
	outline_round_rect(ci, rect, radius, Color("#141a45"), 5.0, 8)
	var r2 := rect.grow(-12.0)
	gradient_round_rect(ci, r2, maxf(radius - 11.0, 6.0), BEVEL_TOP, BEVEL_BOTTOM, 8)
	outline_round_rect(ci, r2, maxf(radius - 11.0, 6.0), Color(0.07, 0.09, 0.26, 0.65), 3.0, 8)
	var r3 := rect.grow(-22.0)
	gradient_round_rect(ci, r3, maxf(radius - 19.0, 6.0), PANEL_TOP, PANEL_BOTTOM, 8)
	outline_round_rect(ci, r3, maxf(radius - 19.0, 6.0), OUTLINE_DEEP, 4.0, 8)
	if draw_grid:
		var inner := r3.grow(-20.0)
		if inner.size.x > 20.0 and inner.size.y > 20.0:
			ci.draw_rect(inner, Color(1, 1, 1, 0.015))
			var x := inner.position.x
			while x <= inner.end.x + 0.5:
				ci.draw_line(Vector2(x, inner.position.y), Vector2(x, inner.end.y), GRID_COLOR, 2.0)
				x += grid_step
			var y := inner.position.y
			while y <= inner.end.y + 0.5:
				ci.draw_line(Vector2(inner.position.x, y), Vector2(inner.end.x, y), GRID_COLOR, 2.0)
				y += grid_step


static func board_track(ci: CanvasItem, rect: Rect2, radius: float) -> void:
	outline_round_rect(ci, rect, radius, Color(0.04, 0.05, 0.16, 0.85), 24.0, 12)
	outline_round_rect(ci, rect, radius, Color("#3d4f8c"), 16.0, 12)
	outline_round_rect(ci, rect, radius, Color("#90a8df"), 6.0, 12)
	outline_round_rect(ci, rect, radius, Color("#1a2454"), 2.5, 12)


# --- HUD label factories ----------------------------------------------------

static func _base_label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l


static func make_title(text: String) -> Label:
	var l := _base_label(text, 40, Color("#ffffff"))
	l.position = Vector2(0, 22)
	l.size = Vector2(1080.0, 76.0)
	l.add_theme_constant_override("outline_size", 10)
	l.add_theme_color_override("font_outline_color", Color("#16408c"))
	return l


static func make_mode(text: String) -> Label:
	var l := _base_label(text, 26, TEXT_SOFT)
	l.position = Vector2(40, 40)
	l.size = Vector2(200.0, 54.0)
	return l


static func make_time(text: String = "00:00") -> Label:
	var l := _base_label(text, 68, Color("#ffffff"))
	l.position = Vector2(0, 104)
	l.size = Vector2(1080.0, 78.0)
	l.add_theme_constant_override("outline_size", 10)
	l.add_theme_color_override("font_outline_color", HUD_OUTLINE)
	l.add_theme_color_override("font_shadow_color", Color(0.02, 0.02, 0.12, 0.55))
	l.add_theme_constant_override("shadow_offset_y", 5)
	l.add_theme_constant_override("shadow_offset_x", 0)
	return l


static func make_progress(text: String = "") -> Label:
	var l := _base_label(text, 26, Color("#e8f1ff"))
	l.position = Vector2(0, 190)
	l.size = Vector2(1080.0, 46.0)
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", HUD_OUTLINE)
	return l


static func make_toast(text: String = "") -> Label:
	var l := _base_label(text, 30, Color("#ffe15a"))
	l.position = Vector2(0, 1392)
	l.size = Vector2(1080.0, 36.0)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", HUD_OUTLINE)
	l.modulate.a = 0.0
	return l


static func make_hint(text: String) -> Label:
	var l := _base_label(text, 26, TEXT_MUTED)
	l.position = Vector2(0, 1874)
	l.size = Vector2(1080.0, 34.0)
	return l
