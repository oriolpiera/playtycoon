class_name LumberIso
extends RefCounted
## Isometric projection helper for Lumber Tycoon's board layout.
## Logical board coordinates (u, v) map to screen-space world coordinates:
## moving +u goes down-right, moving +v goes down-left. The board, river
## channel, plaza, road, station pads and queue lines all use this projection.

const CENTER := Vector2(540.0, 960.0)
const HALF_W := 54.0
const HALF_H := 44.0


static func iso(u: float, v: float) -> Vector2:
	return CENTER + Vector2((u - v) * HALF_W, (u + v) * HALF_H)


## Four screen corners of a logical tile/cell centered at (u, v) with logical
## half extents (hu, hv).
static func tile_polygon(u: float, v: float, hu: float = 0.5, hv: float = 0.5) -> PackedVector2Array:
	return PackedVector2Array([
		iso(u - hu, v - hv),
		iso(u + hu, v - hv),
		iso(u + hu, v + hv),
		iso(u - hu, v + hv),
	])


static func rect_polygon(u0: float, v0: float, u1: float, v1: float) -> PackedVector2Array:
	return PackedVector2Array([
		iso(u0, v0),
		iso(u1, v0),
		iso(u1, v1),
		iso(u0, v1),
	])
