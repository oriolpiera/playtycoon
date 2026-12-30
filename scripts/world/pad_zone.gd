class_name PadZone
extends RefCounted
## Edge-triggered purchase pad zone: `entered` is true only on the frame the
## player steps inside the pad radius.

var inside := false


func entered(pos: Vector2, center: Vector2, radius: float) -> bool:
	var now := pos.distance_to(center) <= radius
	var edge := now and not inside
	inside = now
	return edge


func reset() -> void:
	inside = false
