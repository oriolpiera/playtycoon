class_name DragScrollContainer
extends ScrollContainer
## ScrollContainer with press-and-drag scrolling for touch and mouse.
## A short tap still activates buttons underneath; only a drag scrolls and
## cancels the pressed button visual state.

const DRAG_THRESHOLD := 12.0

## Optional Callable returning true when another overlay owns input.
var blocked_check: Callable = Callable()

var _candidate := false
var _dragging := false
var _touch_pointer := -1
var _start_pos := Vector2.ZERO
var _start_scroll := 0


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if blocked_check.is_valid() and bool(blocked_check.call()):
		_cancel_tracking()
		return
	if event is InputEventScreenTouch:
		_handle_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_handle_drag(event as InputEventScreenDrag)
	elif event is InputEventMouseButton:
		_handle_mouse_button(event as InputEventMouseButton)
	elif event is InputEventMouseMotion:
		_handle_mouse_motion(event as InputEventMouseMotion)


func _handle_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		if not _candidate and _accepts_pointer(event.position):
			_start_tracking(event.position, event.index)
	elif _candidate and event.index == _touch_pointer:
		var was_dragging := _dragging
		_cancel_tracking()
		if was_dragging:
			get_viewport().set_input_as_handled()


func _handle_drag(event: InputEventScreenDrag) -> void:
	if not _candidate or event.index != _touch_pointer:
		return
	if _update_drag(event.position) and _dragging:
		get_viewport().set_input_as_handled()


func _handle_mouse_button(event: InputEventMouseButton) -> void:
	if event.button_index != MOUSE_BUTTON_LEFT or _touch_pointer >= 0:
		return
	if event.pressed:
		if not _candidate and _accepts_pointer(event.position):
			_start_tracking(event.position, -1)
	elif _candidate:
		var was_dragging := _dragging
		_cancel_tracking()
		if was_dragging:
			get_viewport().set_input_as_handled()


func _handle_mouse_motion(event: InputEventMouseMotion) -> void:
	if not _candidate or _touch_pointer >= 0:
		return
	if (event.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
		_cancel_tracking()
		return
	if _update_drag(event.position) and _dragging:
		get_viewport().set_input_as_handled()
	elif _dragging:
		get_viewport().set_input_as_handled()


func _accepts_pointer(pos: Vector2) -> bool:
	if not get_global_rect().has_point(pos):
		return false
	var scrollbar := get_v_scroll_bar()
	if scrollbar.visible and scrollbar.get_global_rect().has_point(pos):
		return false
	return true


func _start_tracking(pos: Vector2, pointer: int) -> void:
	_candidate = true
	_dragging = false
	_touch_pointer = pointer
	_start_pos = pos
	_start_scroll = scroll_vertical


func _cancel_tracking() -> void:
	_candidate = false
	_dragging = false
	_touch_pointer = -1


func _update_drag(pos: Vector2) -> bool:
	var delta := pos - _start_pos
	if not _dragging:
		if absf(delta.y) < DRAG_THRESHOLD or absf(delta.y) < absf(delta.x):
			return false
		_dragging = true
		_cancel_pressed_buttons()
	if _dragging:
		var scrollbar := get_v_scroll_bar()
		var max_scroll := maxf(0.0, scrollbar.max_value - scrollbar.page)
		var target := _start_scroll - roundi(delta.y)
		scroll_vertical = clampi(target, 0, int(ceil(max_scroll)))
	return true


func _cancel_pressed_buttons() -> void:
	_cancel_pressed_in(self)


func _cancel_pressed_in(node: Node) -> void:
	if node != self and node is BaseButton:
		var button := node as BaseButton
		if button.is_pressed() or button.get_draw_mode() == BaseButton.DRAW_PRESSED:
			button.notification(Control.NOTIFICATION_MOUSE_EXIT)
	for child in node.get_children():
		_cancel_pressed_in(child)
