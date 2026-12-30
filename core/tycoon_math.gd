class_name TycoonMath
extends RefCounted
## Shared deterministic math helpers for tycoon level economies.


## Exact price of item number `n` (0-based) for `base_cost` with the 1.25 growth:
## ceil(base * 1.25^n) computed in integers as (base*5^n + 4^n - 1)/4^n.
@warning_ignore("integer_division")
static func cost_growth(base_cost: int, n: int) -> int:
	var num := base_cost * _ipow(5, n)
	var den := _ipow(4, n)
	return int((num + den - 1) / den)


static func round5(value: float) -> int:
	return int(round(value / 5.0)) * 5


static func round10(value: float) -> int:
	return int(round(value / 10.0)) * 10


static func _ipow(base: int, exp: int) -> int:
	var out := 1
	for _i in exp:
		out *= base
	return out
