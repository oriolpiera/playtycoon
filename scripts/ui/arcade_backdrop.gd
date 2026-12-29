class_name ArcadeBackdrop
extends Node2D
## Shared painted backdrop: textured indigo field, glossy frame, optional tray,
## recessed sockets, board rail and HUD pills.

const Style := preload("res://scripts/ui/arcade_style.gd")

var screen_size := Vector2(1080.0, 1920.0)
var draw_frame := true
var frame_rect := Rect2(28.0, 248.0, 1024.0, 1132.0)
var frame_radius := 58.0
var frame_grid := true
var bench_rects: Array[Rect2] = []
var bench_radius := 24.0
var tray_rect := Rect2()
var tray_radius := 46.0
var track_rect := Rect2()
var track_radius := 90.0
var title_pill_rect := Rect2(310.0, 22.0, 460.0, 76.0)
var mode_pill_rect := Rect2(40.0, 40.0, 200.0, 54.0)
var progress_pill_rect := Rect2()


func _draw() -> void:
	Style.textured_field(self, screen_size)
	if draw_frame:
		Style.glossy_frame(self, frame_rect, frame_radius, frame_grid)
	if tray_rect.size.x > 0.0 and tray_rect.size.y > 0.0:
		Style.glossy_tray(self, tray_rect, tray_radius)
	for rect in bench_rects:
		Style.recessed_socket(self, rect, bench_radius)
	if track_rect.size.x > 0.0 and track_rect.size.y > 0.0:
		Style.board_track(self, track_rect, track_radius)
	Style.glossy_pill(self, title_pill_rect, title_pill_rect.size.y * 0.5, Style.TITLE_TOP, Style.TITLE_BOTTOM, Style.TITLE_RIM, 0.24)
	Style.glossy_pill(self, mode_pill_rect, mode_pill_rect.size.y * 0.5, Style.GLASS_TOP, Style.GLASS_BOTTOM, Style.GLASS_RIM, 0.10)
	if progress_pill_rect.size.x > 0.0 and progress_pill_rect.size.y > 0.0:
		Style.glossy_pill(self, progress_pill_rect, progress_pill_rect.size.y * 0.5, Color("#2d376c"), Color("#1c234e"), Color("#6273b0"), 0.10)
