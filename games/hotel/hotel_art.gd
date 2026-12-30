extends RefCounted
## Sprite library for Hotel Tycoon (AI sprite kit, see
## docs/design/art-pipeline.md). Every view keeps its vector-drawing fallback
## and only switches to a sprite when `use_art` is on and the texture exists.

const DIR := "res://games/hotel/assets/"
# Display heights track docs/design/art-pipeline.md size targets.
const TARGET_HEIGHT := {
	"manager": 130.0,
	"manager_front": 130.0,
	"manager_cleaner": 130.0,
	"manager_front_cleaner": 130.0,
	"manager_attendant": 130.0,
	"manager_front_attendant": 130.0,
	"manager_blue": 130.0,
	"manager_front_blue": 130.0,
	"guest_a": 100.0,
	"guest_a_back": 100.0,
	"guest_b": 100.0,
	"guest_b_back": 100.0,
	"guest_c": 100.0,
	"guest_c_back": 100.0,
	"hotel_facade": 262.0,
	"hotel_wing": 205.0,
	"reception_desk": 120.0,
	"tp_cart": 128.0,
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
	var w := height * float(tex.get_width()) / float(tex.get_height())
	canvas.draw_texture_rect(tex, Rect2(center.x - w * 0.5, center.y - height * 0.5, w, height), false, modulate)


## Draw a sprite scaled to `height`, bottom-center anchored at `anchor` (feet / base).
static func draw_bottom_centered(canvas: CanvasItem, tex: Texture2D, anchor: Vector2, height: float, modulate: Color = Color.WHITE) -> void:
	var w := height * float(tex.get_width()) / float(tex.get_height())
	canvas.draw_texture_rect(tex, Rect2(anchor.x - w * 0.5, anchor.y - height, w, height), false, modulate)
