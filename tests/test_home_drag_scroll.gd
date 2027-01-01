extends SceneTree
## Headless tests for DragScrollContainer: touch/mouse drag, tap activation and
## overlay blocking.

const DragScroll := preload("res://scripts/ui/drag_scroll_container.gd")
const STEPS := 5

var _failures := 0
var _checks := 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var root := Control.new()
	root.size = Vector2(64, 64)
	get_root().add_child(root)

	var scroll := DragScroll.new()
	scroll.size = Vector2(64, 64)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)

	var content := VBoxContainer.new()
	content.custom_minimum_size = Vector2(60, 4000)
	scroll.add_child(content)

	var presses := [0]
	var tiles: Array[Button] = []
	for i in 8:
		var tile := Button.new()
		tile.custom_minimum_size = Vector2(60, 300)
		tile.pressed.connect(func() -> void: presses[0] += 1)
		content.add_child(tile)
		tiles.append(tile)

	var blocker := Control.new()
	blocker.size = Vector2(64, 64)
	blocker.mouse_filter = Control.MOUSE_FILTER_STOP
	blocker.visible = false
	root.add_child(blocker)
	var blocked := [false]
	scroll.blocked_check = func() -> bool: return blocked[0]

	await process_frame
	await process_frame
	check(scroll.get_v_scroll_bar().max_value > 64.0, "content is scrollable")

	# Touch drag starting on the first tile scrolls and does not activate it.
	var before := scroll.scroll_vertical
	await _touch_drag(Vector2(32, 50), Vector2(32, 20))
	check(scroll.scroll_vertical > before, "touch drag scrolls")
	check(presses[0] == 0, "touch drag does not press the tile")
	check(not tiles[0].is_pressed(), "touch drag clears the pressed tile state")

	# The next touch tap still activates exactly once.
	await _touch_tap(Vector2(32, 50))
	check(presses[0] == 1, "touch tap after drag presses once")
	await _touch_tap(Vector2(32, 50))
	check(presses[0] == 2, "second touch tap presses once more")

	# Mouse drag behaves the same way.
	before = scroll.scroll_vertical
	await _mouse_drag(Vector2(32, 50), Vector2(32, 20))
	check(scroll.scroll_vertical > before, "mouse drag scrolls")
	check(presses[0] == 2, "mouse drag does not press the tile")
	check(not tiles[0].is_pressed(), "mouse drag clears the pressed tile state")
	await _mouse_tap(Vector2(32, 50))
	check(presses[0] == 3, "mouse tap after drag presses once")

	# An open overlay (menu) blocks hub dragging.
	blocked[0] = true
	blocker.visible = true
	before = scroll.scroll_vertical
	await _touch_drag(Vector2(32, 50), Vector2(32, 20))
	check(scroll.scroll_vertical == before, "blocked drag does not scroll")
	check(presses[0] == 3, "blocked drag does not press the tile")

	print("\n%d checks, %d failures" % [_checks, _failures])
	get_root().remove_child(root)
	root.queue_free()
	quit(1 if _failures > 0 else 0)


func _touch_tap(pos: Vector2) -> void:
	await _touch_event(pos, true)
	await _touch_event(pos, false)


func _touch_drag(from: Vector2, to: Vector2) -> void:
	await _touch_event(from, true)
	for i in range(1, STEPS + 1):
		var t := float(i) / float(STEPS)
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = from.lerp(to, t)
		drag.relative = (to - from) / float(STEPS)
		get_root().push_input(drag, true)
		await process_frame
	await _touch_event(to, false)


func _touch_event(pos: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.position = pos
	event.pressed = pressed
	get_root().push_input(event, true)
	await process_frame


func _mouse_tap(pos: Vector2) -> void:
	await _mouse_button(pos, true)
	await _mouse_button(pos, false)


func _mouse_drag(from: Vector2, to: Vector2) -> void:
	await _mouse_button(from, true)
	for i in range(1, STEPS + 1):
		var t := float(i) / float(STEPS)
		var motion := InputEventMouseMotion.new()
		motion.position = from.lerp(to, t)
		motion.relative = (to - from) / float(STEPS)
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		get_root().push_input(motion, true)
		await process_frame
	await _mouse_button(to, false)


func _mouse_button(pos: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = pos
	event.pressed = pressed
	get_root().push_input(event, true)
	await process_frame


func check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		printerr("FAIL: " + msg)
