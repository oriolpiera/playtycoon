class_name GameJuice
extends RefCounted
## Shared procedural juice helpers: screen shake, dust, confetti.


static func shake(node: Node2D, strength: float, duration: float) -> void:
	if node.has_meta("_shake_tween"):
		var old: Variant = node.get_meta("_shake_tween")
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
	var base := node.position
	if not node.has_meta("_shake_base"):
		node.set_meta("_shake_base", base)
	else:
		base = node.get_meta("_shake_base")
	var tw := node.create_tween()
	node.set_meta("_shake_tween", tw)
	var steps := 4
	for i in steps:
		var amt := strength * (1.0 - float(i) / float(steps))
		var off := Vector2(randf_range(-amt, amt), randf_range(-amt, amt))
		tw.tween_property(node, "position", base + off, duration / float(steps))
	tw.tween_property(node, "position", base, duration / float(steps))


static func dust(parent: Node2D, global_pos: Vector2, color: Color) -> void:
	var p := CPUParticles2D.new()
	p.amount = 14
	p.lifetime = 0.5
	p.one_shot = true
	p.explosiveness = 0.9
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.gravity = Vector2(0, 500)
	p.initial_velocity_min = 80.0
	p.initial_velocity_max = 220.0
	p.scale_amount_min = 6.0
	p.scale_amount_max = 14.0
	p.color = color
	parent.add_child(p)
	p.global_position = global_pos
	p.emitting = true
	var tw := p.create_tween()
	tw.tween_interval(0.7)
	tw.tween_callback(p.queue_free)


static func confetti(parent: Node2D) -> void:
	var colors := [Color("#e74c3c"), Color("#3498db"), Color("#2ecc71"), Color("#f1c40f"), Color("#9b59b6"), Color("#ff5fa2")]
	for i in colors.size():
		var p := CPUParticles2D.new()
		p.amount = 28
		p.lifetime = 2.4
		p.one_shot = true
		p.explosiveness = 0.85
		p.direction = Vector2(0, 1)
		p.spread = 38.0
		p.gravity = Vector2(0, 900)
		p.initial_velocity_min = 220.0
		p.initial_velocity_max = 650.0
		p.angle_min = 0.0
		p.angle_max = 360.0
		p.angular_velocity_min = -360.0
		p.angular_velocity_max = 360.0
		p.scale_amount_min = 8.0
		p.scale_amount_max = 18.0
		p.color = colors[i]
		parent.add_child(p)
		p.position = Vector2(540.0 + randf_range(-360.0, 360.0), -40.0)
		p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		p.emission_rect_extents = Vector2(200, 10)
		p.emitting = true
		var tw := p.create_tween()
		tw.tween_interval(3.0)
		tw.tween_callback(p.queue_free)
