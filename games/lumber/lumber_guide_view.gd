extends Node2D
## Fixed guided-objective banner for Lumber Tycoon. Draws the glossy card,
## step pips and progress bar behind the HUD labels that live on the same
## canvas layer.

const Style := preload("res://scripts/ui/arcade_style.gd")

const GUIDE_RECT := Rect2(320.0, 1588.0, 720.0, 130.0)
const TOTAL_PIPS := 7

var step_index := 0
var total_steps := 7
var progress_fraction := 0.0
var completed := false
var _flash := 0.0


func set_step(p_step: int, p_total: int, p_fraction: float) -> void:
	step_index = maxi(0, p_step)
	total_steps = maxi(1, p_total)
	progress_fraction = clampf(p_fraction, 0.0, 1.0)
	queue_redraw()


func flash() -> void:
	_flash = 1.0
	var tw := create_tween()
	tw.tween_method(_set_flash, 1.0, 0.0, 0.55).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func _set_flash(v: float) -> void:
	_flash = v
	queue_redraw()


func _draw() -> void:
	var r := GUIDE_RECT
	# Drop shadow.
	Style.gradient_round_rect(self, Rect2(r.position + Vector2(0.0, 8.0), r.size), 28.0, Color(0.02, 0.02, 0.10, 0.40), Color(0.02, 0.02, 0.10, 0.26), 8)
	# Main card.
	Style.gradient_round_rect(self, r, 28.0, Color("#26316e"), Color("#151c48"), 8)
	Style.outline_round_rect(self, r, 28.0, Color("#6f86c8"), 3.5, 8)
	# Gold highlight when a step just completed.
	if _flash > 0.001:
		Style.outline_round_rect(self, r.grow(3.0), 31.0, Color(1.0, 0.86, 0.35, 0.85 * _flash), 5.0, 8)
	# Left accent tab with a target glyph.
	var tab := Rect2(r.position.x + 18.0, r.position.y + 22.0, 86.0, 86.0)
	Style.gradient_round_rect(self, tab.grow(3.5), 24.0, Style.OUTLINE_DEEP, Style.OUTLINE_DEEP, 6)
	Style.gradient_round_rect(self, tab, 24.0, Color("#ffd45e"), Color("#e29a1c"), 6)
	var tc := tab.get_center()
	draw_arc(tc, 24.0, 0.0, TAU, 28, Color("#7a4a10"), 5.0, true)
	draw_arc(tc, 12.0, 0.0, TAU, 20, Color("#7a4a10"), 5.0, true)
	draw_circle(tc, 5.0, Color("#7a4a10"))
	# Step pips along the top-right.
	var pip_x := r.end.x - 30.0 - float(total_steps - 1) * 22.0
	var pip_y := r.position.y + 24.0
	for i in total_steps:
		var pc := Vector2(pip_x + float(i) * 22.0, pip_y)
		var col := Color(1, 1, 1, 0.22)
		if i < step_index:
			col = Color("#7ce6a4")
		elif i == step_index:
			col = Color("#ffd45e")
		draw_circle(pc, 7.0, Style.OUTLINE_DEEP)
		draw_circle(pc, 5.0, col)
	# Progress bar along the bottom of the card.
	var bar := Rect2(r.position.x + 122.0, r.end.y - 28.0, r.size.x - 154.0, 12.0)
	Style.gradient_round_rect(self, bar, 6.0, Color("#0f153a"), Color("#192152"), 4)
	var fill := Rect2(bar.position, Vector2(maxf(0.0, bar.size.x * progress_fraction), bar.size.y))
	if fill.size.x > 1.0:
		Style.gradient_round_rect(self, fill, 6.0, Color("#ffe27a"), Color("#e8a318"), 4)
	Style.outline_round_rect(self, bar, 6.0, Color(0.55, 0.65, 1.0, 0.25), 2.0, 4)
