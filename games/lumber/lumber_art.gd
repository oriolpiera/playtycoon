extends RefCounted
## Optional ComfyUI sprite library for Lumber Tycoon. Every view keeps its
## vector-drawing fallback and only switches to a sprite when `use_art` is on
## and the texture exists in res://games/lumber/assets/.

const DIR := "res://games/lumber/assets/"
const TARGET_HEIGHT := {
	"lumber_sawmill": 292.0,
	"lumber_plank_stack": 196.0,
	"lumber_log": 34.0,
	"lumber_chair": 46.0,
	"lumber_table": 38.0,
	"lumber_robot_arm": 118.0,
	"lumber_worker_front": 118.0,
	"lumber_worker_back": 118.0,
	"lumber_customer_a": 100.0,
	"lumber_customer_b": 100.0,
	"lumber_truck": 96.0,
	"lumber_dam": 90.0,
	"lumber_workshop": 148.0,
	"lumber_shop": 168.0,
	"lumber_yard_bay": 88.0,
}

static var use_art := true
static var _cache: Dictionary = {}


static func texture(asset_name: String) -> Texture2D:
	if not use_art:
		return null
	if _cache.has(asset_name):
		return _cache[asset_name]
	var tex: Texture2D = null
	var path := DIR + asset_name + ".png"
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	_cache[asset_name] = tex
	return tex


static func clear_cache() -> void:
	_cache.clear()


## Draw a sprite scaled to `height`, centered on `center`.
static func draw_centered(canvas: CanvasItem, tex: Texture2D, center: Vector2, height: float, modulate: Color = Color.WHITE) -> void:
	if tex == null:
		return
	var w := height * float(tex.get_width()) / float(tex.get_height())
	canvas.draw_texture_rect(tex, Rect2(center.x - w * 0.5, center.y - height * 0.5, w, height), false, modulate)


## Draw a sprite scaled to `height`, bottom-center anchored at `anchor` (feet / base).
static func draw_bottom_centered(canvas: CanvasItem, tex: Texture2D, anchor: Vector2, height: float, modulate: Color = Color.WHITE) -> void:
	if tex == null:
		return
	var w := height * float(tex.get_width()) / float(tex.get_height())
	canvas.draw_texture_rect(tex, Rect2(anchor.x - w * 0.5, anchor.y - height, w, height), false, modulate)


## Draw a sprite scaled to `height`, rotated around its center.
static func draw_rotated(canvas: CanvasItem, tex: Texture2D, center: Vector2, height: float, rotation: float, modulate: Color = Color.WHITE) -> void:
	if tex == null:
		return
	canvas.draw_set_transform(center, rotation, Vector2.ONE)
	draw_centered(canvas, tex, Vector2.ZERO, height, modulate)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
