extends RefCounted
## Sprite library for Laundry Tycoon (AI sprite kit with vector fallback, see
## docs/design/art-pipeline.md). Every view keeps its vector-drawing fallback
## and only switches to a sprite when `use_art` is on and the texture exists.

const DIR := "res://games/laundry/assets/"
# Display heights track docs/design/art-pipeline.md size targets.
const TARGET_HEIGHT := {
	"laundry_worker": 130.0,
	"laundry_worker_front": 130.0,
	"laundry_worker_picker": 130.0,
	"laundry_worker_runner": 130.0,
	"laundry_worker_folder": 130.0,
	"laundry_worker_front_picker": 130.0,
	"laundry_worker_front_runner": 130.0,
	"laundry_worker_front_folder": 130.0,
	"laundry_cashier": 110.0,
	"laundry_customer_a": 100.0,
	"laundry_customer_b": 100.0,
	"laundry_customer_c": 100.0,
	"laundry_customer_a_back": 100.0,
	"laundry_customer_b_back": 100.0,
	"laundry_customer_c_back": 100.0,
	"laundry_facade": 302.0,
	"laundry_facade_bay": 205.0,
	"laundry_basket": 96.0,
	"laundry_soap_shelf": 152.0,
	"laundry_washer": 104.0,
	"laundry_dryer": 112.0,
	"laundry_fold_table": 190.0,
	"laundry_counter": 272.0,
	"laundry_pad": 92.0,
	"laundry_plant": 100.0,
	"laundry_mop_bucket": 96.0,
	"laundry_bundle_dirty": 48.0,
	"laundry_bundle_wet": 48.0,
	"laundry_bundle_dry": 48.0,
	"laundry_bundle_folded": 48.0,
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
