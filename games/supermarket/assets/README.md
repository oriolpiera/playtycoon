# Supermarket Tycoon sprite assets

This folder holds the committed isometric AI sprite kit for Supermarket Tycoon
(`games/supermarket/supermarket_art.gd`). The sprites were generated with the
local ComfyUI FLUX.2 klein 4B + BiRefNet pipeline from the prompts in
`tools/art/assets.txt` (Supermarket Tycoon section) and auto-cropped by
`tools/art/generate_assets.py`. Every view keeps its 2.5D vector pass as
fallback when a texture is missing or `SupermarketArt.use_art` is `false`.

Generated sprites (RGBA PNG, transparent background):

- `supermarket_storefront.png` (1024 px generation) — main market facade
- `supermarket_bay.png` (768 px generation) — expansion bay annexe
- `supermarket_warehouse.png` (768 px generation) — warehouse pallet and boxes
- `supermarket_checkout.png` (768 px generation) — checkout counter
- `supermarket_cashier.png` (512 px generation) — cashier bust behind checkout
- `supermarket_pad.png` (512 px generation) — purchase pad base
- `supermarket_manager.png`, `supermarket_manager_front.png` (512 px generation)
  — manager back/front
- `supermarket_customer_a/b/c.png` and `supermarket_customer_a/b/c_back.png`
  (512 px generation) — shopper variants front/back

Derived recolours (PIL hue-shift of the manager sprites, not generated):

- `supermarket_manager_stocker.png`, `supermarket_manager_front_stocker.png` —
  blue apron/cap for the hired stocker variant

To regenerate, filter the Supermarket Tycoon lines from `tools/art/assets.txt`
into a list file and run `tools/art/generate_assets.py --list <file>
--outdir output_godot/supermarket --server http://127.0.0.1:8188`. Copy the
cropped RGBA PNGs into this folder and run Godot once to create the `.import`
sidecars.
