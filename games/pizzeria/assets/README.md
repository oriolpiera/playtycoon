# Pizza Tycoon sprite assets

This folder is the drop-in target for the Pizza Tycoon AI sprite kit
(`games/pizzeria/pizzeria_art.gd`). No PNGs are checked in yet: the game renders
its vector pass until a texture with the matching `<name>.png` filename exists
and `PizzeriaArt.use_art` is `true`.

Asset prompts live in `tools/art/assets.txt` (Pizza Tycoon batch, prefixed
`pizzeria_` so generated files do not collide with Farm Tycoon sprites). Generate
with the local ComfyUI pipeline (see `docs/design/art-pipeline.md`):

```bash
~/src/ComfyUI/.venv/bin/python tools/art/generate_assets.py \
  --list tools/art/assets.txt --launch --seed 42
```

Expected filenames (RGBA PNG, transparent background, 512 px generation):

- `pizzeria_chef.png`, `pizzeria_chef_front.png` — player pizzaiolo
- `pizzeria_chef_gardener.png`, `pizzeria_chef_gardener_front.png` — gardener
- `pizzeria_chef_runner.png`, `pizzeria_chef_runner_front.png` — runner
- `pizzeria_cashier.png` — counter vendor
- `pizzeria_customer_a.png`, `pizzeria_customer_b.png`, `pizzeria_customer_c.png`
- `pizzeria_customer_a_back.png`, `pizzeria_customer_b_back.png`, `pizzeria_customer_c_back.png`
- `pizzeria_oven.png`, `pizzeria_pizza.png`
- `pizzeria_prep_table.png`, `pizzeria_counter.png`
- `pizzeria_tomato_ripe.png`, `pizzeria_tomato_grow.png`
- `pizzeria_pad.png`

Copy generated PNGs from `output_godot/` into this folder, then run Godot once
so it writes the `.import` sidecars.
