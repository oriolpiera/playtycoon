extends RefCounted
## Sprite library for Pizza Tycoon. Mirrors games/farm/farm_art.gd: every view
## keeps its vector fallback and only switches to a sprite when `use_art` is on
## and the texture exists. The asset list lives in tools/art/assets.txt and
## games/pizzeria/assets/README.md; missing textures fall back to the vector pass.

const DIR := "res://games/pizzeria/assets/"
# Display heights track docs/design/art-pipeline.md size targets.
const TARGET_HEIGHT := {
	"pizzeria_chef": 130.0,
	"pizzeria_chef_front": 130.0,
	"pizzeria_chef_gardener": 110.0,
	"pizzeria_chef_gardener_front": 110.0,
	"pizzeria_chef_runner": 110.0,
	"pizzeria_chef_runner_front": 110.0,
	"pizzeria_cashier": 110.0,
	"pizzeria_customer_a": 102.0,
	"pizzeria_customer_a_back": 102.0,
	"pizzeria_customer_b": 102.0,
	"pizzeria_customer_b_back": 102.0,
	"pizzeria_customer_c": 102.0,
	"pizzeria_customer_c_back": 102.0,
	"pizzeria_oven": 104.0,
	"pizzeria_pizza": 46.0,
	"pizzeria_prep_table": 160.0,
	"pizzeria_counter": 292.0,
	"pizzeria_tomato_ripe": 78.0,
	"pizzeria_tomato_grow": 78.0,
	"pizzeria_pad": 92.0,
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
