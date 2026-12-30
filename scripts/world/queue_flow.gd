class_name QueueFlow
extends RefCounted
## Tick-based cadence for a customer queue: spawn timer and serve cooldown.

var spawn_timer := 0
var serve_cooldown := 0


func reset(first_spawn_ticks: int) -> void:
	spawn_timer = first_spawn_ticks
	serve_cooldown = 0


## Advance the spawn timer one tick. Returns true when a customer is due;
## the timer is reloaded with `interval_ticks`.
func tick_spawn(interval_ticks: int) -> bool:
	spawn_timer -= 1
	if spawn_timer <= 0:
		spawn_timer = interval_ticks
		return true
	return false


func tick_serve() -> void:
	if serve_cooldown > 0:
		serve_cooldown -= 1


func serve_ready() -> bool:
	return serve_cooldown == 0


func start_serve(ticks: int) -> void:
	serve_cooldown = ticks
