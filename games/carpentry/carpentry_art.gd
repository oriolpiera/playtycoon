extends RefCounted
## Sprite library for Carpentry Tycoon (AI sprite kit planned in
## tools/art/assets.txt, see docs/design/art-pipeline.md). Every view keeps its
## vector-drawing fallback and only switches to a sprite when `use_art` is on
## and the texture exists in res://games/carpentry/assets/.

const DIR := "res://games/carpentry/assets/"
# Display heights track the anchors used by the views and
# docs/design/art-pipeline.md size targets.
const TARGET_HEIGHT := {
	"carpentry_timber_ripe": 88.0,
	"carpentry_timber_grow": 85.0,
	"carpentry_workshop": 302.0,
	"carpentry_workshop_bay": 205.0,
	"carpentry_sawmill": 240.0,
	"carpentry_workbench": 94.0,
	"carpentry_carpenter": 130.0,
	"carpentry_carpenter_front": 130.0,
	"carpentry_carpenter_logger": 105.0,
	"carpentry_carpenter_sawyer": 105.0,
	"carpentry_carpenter_runner": 105.0,
	"carpentry_carpenter_front_logger": 105.0,
	"carpentry_carpenter_front_sawyer": 105.0,
	"carpentry_carpenter_front_runner": 105.0,
	"carpentry_cashier": 140.0,
	"carpentry_customer_a": 102.0,
	"carpentry_customer_b": 102.0,
	"carpentry_customer_c": 102.0,
	"carpentry_customer_a_back": 102.0,
	"carpentry_customer_b_back": 102.0,
	"carpentry_customer_c_back": 102.0,
	"carpentry_pad": 92.0,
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
