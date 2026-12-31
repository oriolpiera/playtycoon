# Pizza Tycoon sprite assets

This folder contains the generated Pizza Tycoon AI sprite kit: 20 RGBA PNGs
plus Godot `.import` sidecars, loaded by `games/pizzeria/pizzeria_art.gd` when
`PizzeriaArt.use_art` is `true`. Missing textures and `PizzeriaArt.use_art =
false` fall back to the vector pass.

Generated with the local FLUX.2 klein 4B + BiRefNet pipeline (seed 42) from the
Pizza Tycoon lines in `tools/art/assets.txt`: 19 assets at 512 px and
`pizzeria_counter` at 768 px. All cutouts have transparent corners (alpha 0) and
34%-60% transparent pixels; extra sizes and anchors are in
`docs/design/art-pipeline.md`. The gardener/runner variants were generated
directly, so no derived recolours were needed.

Assets:

- `pizzeria_chef.png`, `pizzeria_chef_front.png` — player pizzaiolo (back/front)
- `pizzeria_chef_gardener.png`, `pizzeria_chef_gardener_front.png` — gardener helper
- `pizzeria_chef_runner.png`, `pizzeria_chef_runner_front.png` — runner helper
- `pizzeria_cashier.png` — counter cashier
- `pizzeria_customer_a.png`, `pizzeria_customer_b.png`, `pizzeria_customer_c.png`
- `pizzeria_customer_a_back.png`, `pizzeria_customer_b_back.png`, `pizzeria_customer_c_back.png`
- `pizzeria_oven.png`, `pizzeria_pizza.png`
- `pizzeria_prep_table.png`, `pizzeria_counter.png`
- `pizzeria_tomato_ripe.png`, `pizzeria_tomato_grow.png`
- `pizzeria_pad.png`

To regenerate, run `tools/art/generate_assets.py` with a list containing only
the `pizzeria_*` lines from `tools/art/assets.txt` (see
`docs/design/art-pipeline.md`):

```bash
~/src/ComfyUI/.venv/bin/python tools/art/generate_assets.py \
  --list <pizzeria-assets.txt> --outdir output_godot/pizzeria \
  --server http://127.0.0.1:8188 --seed 42
```

Copy the generated `pizzeria_*.png` cutouts into this folder and run
`godot --headless --path . --import` so Godot refreshes the `.import` sidecars.
