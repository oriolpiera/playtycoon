class_name ArcadeSurface
extends Control
## Full-screen textured indigo background for Control-based screens (hub, overlays).

const Style := preload("res://scripts/ui/arcade_style.gd")


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


func _draw() -> void:
	Style.textured_field(self, size)
