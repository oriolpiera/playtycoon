# Tycoon art pipeline (all tycoon games)

Status: **phase 2 delivered** across the tycoon lineup: Farm, Pizza, Cafeteria,
Hotel, Car Wash, Bakery, Supermarket, Carpentry, Laundry and Gas Station Tycoon
each ship their generated AI sprite kit from local FLUX.2 klein 4B + BiRefNet
(committed under `games/<game>/assets/` with Godot `.import` sidecars) wired
behind that game's `*_art.gd` loader. The 2.5D vector pass is kept as fallback
when a texture is missing or `*_art.gd`'s `use_art` is false. Local FLUX pipeline
runs on this laptop's CPU, see "Local FLUX pipeline" below.

Goal: bring the farm prototype close to the look of casual mobile farm ads
(3/4 isometric, lush, warm light, soft baked shadows, chunky readable characters,
UI embedded in the world) while keeping the deterministic in-world layout and the
existing game logic.

## Route

Hybrid replacement, no layout rewrite:

1. **Style bible**: one generated reference scene fixes palette, lighting,
   camera angle and rendering style. Every asset prompt references it.
2. **Sprite kit** (AI-generated, chroma-keyed to RGBA PNG): one texture per object
   on the existing world coordinates so gameplay alignment and hit zones do not
   change.
3. **In-engine swap, asset by asset** behind `farm_art.gd` (a texture loader with
   `use_art` flag): vector view stays as fallback until the sprite version looks
   better in previews.
4. **Procedural juice stays** (idle bob, lay hop, pad pulse, egg arc, customer
   walk): the sprites are single frames animated with tweens/scales, like the
   current vector nodes.
5. Pads and price labels stay vector at first (they already read well), restyled
   later if needed.

Fallback if AI consistency is not good enough: free/paid isometric 2D farm packs
(CC0 or licensed) using the same `farm_art.gd` swap layer.

## Pipeline for each asset

- Generate at 1024x1024, square, object centered, on a pure solid white
  background, no ground shadow drawn in the sprite (shadows are drawn in-engine
  as soft ellipses so they sit on any ground).
- Cut out with BiRefNet (native ComfyUI node, MIT weights) to a real RGBA PNG;
  chroma key on `#00FF00` with PIL remains the fallback if BiRefNet fails on a
  white subject.
- Auto-crop to the alpha bounding box with a 16 px safety margin, save as RGBA
  PNG into `output_godot/<name>.png`, then copy selected sprites into
  `games/farm/assets/<name>.png`.
- Record the tight content rect and anchor (feet / bottom-center) so layout code
  places sprites by feet.
- Keep a contact sheet of all cutouts (`tools/build_art_contact_sheet.py`) to
  check style consistency at a glance.

## Local FLUX pipeline (CPU, FLOSS weights)

Installed in `~/src/ComfyUI` (outside the repo, GPL-3.0, headless `--cpu`):

- Model: FLUX.2 [klein] 4B distilled, `flux-2-klein-4b-Q4_K_M.gguf` (Apache 2.0)
  via `ComfyUI-GGUF` (Apache 2.0).
- Text encoder: `Qwen3-4B-Q4_K_M.gguf` (Apache 2.0), type `flux2`.
- VAE: `flux2-vae.safetensors` (from the FLUX.2 klein 4B repo, Apache 2.0).
- Background removal: `birefnet.safetensors` (MIT), native `RemoveBackground` +
  `InvertMask` + `JoinImageWithAlpha`.
- Settings: 1024x1024, 4 steps, euler, `Flux2Scheduler`, CFG 1.0 via
  `BasicGuider` (single positive prompt; negative prompt has no effect).
- No CUDA GPU on this laptop: Intel Core Ultra 7 255H + 30 GB RAM, CPU-only.
  Measured: ~7 min per 1024x1024 asset (4 steps ~89 s/step + Qwen encode +
  BiRefNet), ~2.5 min for a 512x512 smoke test.
- Do not download klein 9B / FLUX.2 dev / FLUX.1 dev (non-commercial licenses) or
  RMBG-2.0/3.0 weights (non-commercial); BiRefNet is the licensed choice.

Repo files:

- `tools/art/workflow_tycoon_api.json` — ComfyUI API workflow (prompt template
  with `[ASSET_DESCRIPTION]`, seed, sampling, BiRefNet, RGBA save).
- `tools/art/generate_assets.py` — batch runner: launches/attaches to ComfyUI,
  queues prompts from `--prompt` or `--list assets.txt`, polls `/api/history`,
  then auto-crops with 16 px margin into `output_godot/`.
- `tools/art/assets.txt` — batch list (`name | size | description`, size is the
  generation square resolution).
- `tools/art/workflow_logo_api.json` — opaque square logo workflow (same FLUX.2
  klein backbone, no BiRefNet cutout).
- `tools/art/generate_logo.py` — logo runner: saves the full-bleed 1024×1024
  square to `assets/logo/` (use `--prompt`, `--name`, `--seed`, `--size`,
  `--variations`). The shipped app icon (`assets/logo/icon.png`) came from this
  pipeline; platform assets (`icon_192.png`, adaptive foreground/background
  432×432) are derived from it with PIL.

Usage:

```bash
~/src/ComfyUI/.venv/bin/python tools/art/generate_assets.py \
  --prompt "a small colorful burger stand with a giant burger sign on the roof" \
  --name burger_stand --outdir output_godot --launch
# batch with seed variations
~/src/ComfyUI/.venv/bin/python tools/art/generate_assets.py \
  --list tools/art/assets.txt --launch --seed 42 --variations 2
```

The runner prints per-asset size, transparent/opaque ratio, corner alpha and
near-white opaque ratio (warns if corners are not transparent). Test asset:
`output_godot/burger_stand.png` (659x879, 37.5% transparent, corner alpha 0,
opaque near-white 0.0%).

Farm batch (phase 2, generated with seed 42, all 17 sprites in `output_godot/`,
corners alpha 0; contact sheet at `output_godot/contact_sheet.png`): `chicken`
284x400 (154 s), `farmer` 283x450 (142 s), `barn` 778x867 (369 s, 1024 gen),
`barn_wing` 549x617 (220 s, 768 gen), `stall` 514x629 (222 s, 768 gen), `trough`
345x366, `nest` 411x393, `egg` 304x393, `wheat_ripe` 373x443, `wheat_grow`
381x365, `tree` 368x419, `fence` 448x275, `customer_a` 269x449, `customer_b`
297x452, `customer_c` 293x439, `seller` 323x489, `pad` 493x365 (512 gen,
~140-145 s each). Total batch ~50 min on CPU. Wired into the game in phase 2
(below).

## Asset list (first slice marked *)

| Asset | Size target | Notes |
|---|---:|---|
| `chicken`* | 100 px | white hen, 3/4 front-right, single frame |
| `farmer`* | 130 px | straw hat, overalls, back/3-4 view, for player + worker recolours |
| `barn`* | 360x330 | main barn with open door, no wings |
| `barn_wing`* | 170x230 | annexe for coop level 1/2 (drawn at next wing spot) |
| `stall` | 320x260 | striped awning market stall with counter and crates |
| `trough` | 220x140 | wooden feed bin with grain heap |
| `nest` | 120x74 | straw nest socket |
| `egg` | 48 px | glossy white egg |
| `wheat_ripe` | 120 px | golden wheat cluster |
| `wheat_grow` | 100 px | green sprouts |
| `tree` | 150 px | apple tree decor |
| `fence` | 100 px tile | white fence segment |
| `customer_a/b/c` | 100 px | three villager variants for the queue |
| `seller` | 110 px | vendor bust behind the counter |
| `pad` | 150x90 | blue purchase pad base (arrow/label stay vector) |

## Pizza Tycoon batch (AI sprite kit generated and committed)

The 20-asset Pizza Tycoon sprite kit is generated and committed: RGBA PNGs plus
`.import` sidecars in `games/pizzeria/assets/`, produced with the local FLUX.2
klein 4B + BiRefNet pipeline at seed 42 from the `pizzeria_` prompts in
`tools/art/assets.txt`. Nineteen assets were generated at 512 px and
`pizzeria_counter` at 768 px. All 20 cutouts passed QA: corner alpha 0 on every
sprite, transparent ratio 34.4% (`pizzeria_counter`) to 59.7%
(`pizzeria_tomato_grow`), cutout sizes 243x455 to 505x680. The gardener/runner
helpers were generated directly (front and back prompts), so no derived
recolours were needed.

`games/pizzeria/pizzeria_art.gd` mirrors `farm_art.gd` (the `use_art` flag,
texture cache and `draw_centered` / `draw_bottom_centered` helpers) and its
`TARGET_HEIGHT` table documents all 20 stems. Every pizzeria view checks the
sprite first and keeps its vector pass as fallback; `PizzeriaArt.use_art = false`
forces the vector look.

| Asset | Gen px | Cutout | Display target | Notes |
|---|---:|---|---:|---|
| `pizzeria_chef` / `pizzeria_chef_front` | 512 | 243x455 / 261x456 | 130 px | player pizzaiolo, white toque + white jacket + red apron, back/front |
| `pizzeria_chef_gardener` / `pizzeria_chef_gardener_front` | 512 | 250x439 / 265x451 | 110 px | helper variant, green apron, back/front |
| `pizzeria_chef_runner` / `pizzeria_chef_runner_front` | 512 | 253x449 / 274x455 | 110 px | helper variant, orange apron, back/front |
| `pizzeria_cashier` | 512 | 325x499 | 150 px drawn | vendor bust with small counter, bottom-centered at y=1338 on the counter |
| `pizzeria_customer_a/b/c` (+ `_back`) | 512 | 269x449 / 297x452 / 293x439 (+ 254x435 / 257x443 / 255x416) | 102 px | three queue villager variants, front/back |
| `pizzeria_oven` | 512 | 417x440 | 104 px | rounded brick oven with glowing mouth |
| `pizzeria_pizza` | 512 | 452x366 | 46 px | cooked pizza disc |
| `pizzeria_prep_table` | 512 | 434x441 | 160 px | prep table; its narrower tabletop keeps the vector sauce bowl rescaled/repositioned |
| `pizzeria_counter` | 768 | 505x680 | 292 px | tricolore counter; cashier stays a separate layer |
| `pizzeria_tomato_ripe` / `pizzeria_tomato_grow` | 512 | 344x376 / 408x334 | 78 px | garden plot crops (growing sprite scales with regrow progress) |
| `pizzeria_pad` | 512 | 493x365 | 92 px | blue purchase pad base (arrow/label stay vector) |

Wiring and kept-vector overlays:

- `pizzeria_world_view.gd`: swaps prep table (+ dynamic sauce bowl), counter,
  hired cashier, ripe/growing tomato crops and purchase pads. Floor tiles, brick
  oven wall/kitchen bays, paths, decor, pass boards, plot soil, shadows, pad
  arrows/labels and station labels stay vector; `world_ui` labels draw above all
  sprites.
- `pizzeria_oven_view.gd`: swaps the oven body and keeps the idle/hop tweens and
  low-sauce badge on top.
- `pizzeria_pizza_view.gd`: swaps the pass pizza; `pizzeria_worker_view.gd` swaps
  player/helper front/back sprites; `pizzeria_customer_view.gd` swaps front/back
  customers and keeps the demand bubble (offset clear of the 102 px sprite) and
  held pizza box on top.
- Directional facing and procedural walk cycles are unchanged: moving up shows
  the back sprite, moving down shows the front, horizontal movement keeps facing.

Verified: `tests/test_pizzeria_generator.gd` 729 checks OK,
`tests/smoke_pizzeria_game.tscn` OK (includes all 20 sprite/import/loader
assertions and a `use_art = false` vector-fallback gameplay pass), and visual QA
previews of start, kitchen, garden, counter/queue, prep table and vector fallback.

## Gas Station Tycoon sprite kit (generated and committed)

Status: **sprite kit generated and committed** in `games/gasstation/assets/`
(11 RGBA PNGs + Godot `.import` sidecars), wired through
`games/gasstation/gasstation_art.gd` (texture cache, `use_art` flag,
`draw_centered` / `draw_bottom_centered`). Every view still keeps its vector
drawing as fallback when `use_art = false` or a texture is missing.

Generated with the local CPU FLUX.2 klein 4B + BiRefNet pipeline (seed 42,
same prompts as `tools/art/assets.txt`), auto-cropped to the alpha bbox with a
16 px margin. All 11 cutouts have `corner_alpha = [0, 0, 0, 0]` and 34.9-55.0%
transparent pixels. Batch results (`output_godot/gasstation/`, copied to
`games/gasstation/assets/`):

| Asset | Gen | Cutout | Transparency | Notes |
|---|---:|---|---:|---|
| `gas_kiosk` | 768 | 527x619 | 34.9% | 3/4 kiosk with red awning and snack window |
| `gas_tanker` | 768 | 622x550 | 44.5% | blue/white FUEL tanker (includes a small pump prop in the foreground) |
| `gas_pump` | 512 | 203x368 | 38.9% | retro pump pedestal on pale concrete slab |
| `gas_pad` | 512 | 493x365 | 45.8% | glossy blue purchase pad base |
| `gas_worker_front` | 512 | 256x460 | 45.6% | player: red cap, blue overalls |
| `gas_worker_back` | 512 | 248x456 | 48.6% | player back view |
| `gas_attendant_front` | 512 | 260x449 | 47.2% | attendant: orange cap, red fuel nozzle |
| `gas_attendant_back` | 512 | 279x440 | 55.0% | attendant back view |
| `gas_cashier_front` | 512 | 251x453 | 45.1% | cashier: teal cap, gold coin |
| `gas_supplier_front` | 512 | 288x436 | 47.0% | supplier: yellow cap, red fuel can |
| `gas_car` | 512 | 462x345 | 45.1% | glossy red compact car facing left |

No derived recolours are needed: each role already has its own prompt/sprite.
Asset list in `tools/art/assets.txt` matches the 11 files.

Wiring and anchors:

- `gasstation_world_view.gd`: kiosk bottom-center at `KIOSK_RECT` base (160 px
  tall), tanker bottom-center at `TANKER_RECT` base (150 px tall), pump
  bottom-center at the pump island base (180 px tall), pad centered on the
  pad center at 92 px (dimmed modulate when unaffordable). The kiosk hire lamp
  moves with the sprite roof; the tanker gauge is drawn on the white tank
  section clear of the supplier sprite.
- `gasstation_worker_view.gd`: player `gas_worker_front/back` (1.14x, ~130 px),
  attendant `gas_attendant_front/back` (~110 px), cashier `gas_cashier_front`
  (~88 px), supplier `gas_supplier_front` (~92 px), bottom-center at feet.
  Moving up picks the back sprite, moving down the front, horizontal movement
  keeps the current facing; cashier and supplier stay front.
- `gasstation_car_view.gd`: `gas_car` bottom-center at 110 px, facing left;
  fuel gauge and PAY coin bubble stay vector overlays drawn above the sprite.
- Vector keeps: ground/forecourt/queue road, reserved pump outlines, pump
  number badge, pump fill progress bar, pump ready beacon, pad arrow/glow/
  label, kiosk/tanker/pad world labels, helper hire labels, HUD pills,
  floating feedback text and win confetti.
- `gasstation_art.gd`: `TARGET_HEIGHT` covers all 11 keys; set
  `GasstationArt.use_art = false` to force the vector pass.
- Verified: `tests/smoke_gasstation_game.tscn` OK (includes asset-aware checks
  for all 11 files/keys, worker direction keys and the `use_art` / missing
  asset vector fallbacks), `tests/test_gasstation_generator.gd` 746 checks OK,
  and `tools/capture_preview.tscn` visual QA of the full forecourt with
  sprites and vector fallback.

## Ground and decor

- Grass: generated tileable grass texture (or improved procedural gradient +
  tufts + patches) with soft vignette.
- Dirt path: wider, soft-edged path connecting barn, trough, field, stall.
- Decor sprites (trees, fence, flowers, hay bales, crates) placed behind gameplay
  layers to add density without touching hit zones.

## Phase 2 delivered (AI sprite integration)

- Sprites copied to `games/farm/assets/` (17 PNGs + `.import` files). Derived
  recolours for the helpers: `farmer_farmhand.png` (green overalls) and
  `farmer_collector.png` (orange overalls), hue-shifted from `farmer.png`.
- `games/farm/farm_art.gd`: texture loader/cache with `use_art` flag (set
  `FarmArt.use_art = false` to force the vector pass) plus
  `draw_bottom_centered` / `draw_centered` helpers.
- Anchors: bottom-center at feet/base for characters, barn, barn_wing, stall,
  trough, tree, fence, wheat, customers and seller; centered for egg, nest and
  pad. Display heights follow the target sizes (chicken 100, farmer 130,
  seller 110, customers 100, egg 48, barn 302, barn_wing 205, stall 292,
  trough 165, nest 100, wheat 104 ripe / 92*growth growing, tree 155 tile 6x,
  pad 92, fence tiled across the back edge).
- In-engine vector keeps: ground shadows, hay bale, bushes, dirt path, field
  soil, stall/stall label, purchase-pad arrow/label/glow, customer demand
  bubble and held egg, chicken hungry badge, HUD pills.
- `farm_world_view.gd` swaps barn/barn_wing (per coop level), trough (dimmed
  when empty), nests, wheat plots (ripe/grow sprite), stall + hired seller,
  tree, fence and pad sprites; `farm_chicken_view.gd`, `farm_egg_view.gd`,
  `farm_customer_view.gd` (a/b/c variants) and `farm_worker_view.gd` (farmer
  variants + seller) use sprites when available and fall back to vector.
- Directional people and walk cycle: added `farmer_front.png` (+ hue-shifted
  `farmer_front_farmhand.png` / `farmer_front_collector.png`) and
  `customer_a/b/c_back.png` (21 sprites in `tools/art/assets.txt`). Facing rule:
  moving up shows the back sprite, moving down shows the front sprite,
  horizontal movement keeps the current facing; seller stays front. Walking is
  procedural (stride bob, alternating sway/rock and tiny squash) driven in
  `farm_game.gd` for the player, helpers and queue/leaver customers.
- Verified: `smoke_farm_game.tscn` OK (incl. facing assertions),
  `test_farm_generator.gd` 729 checks OK, `tools/capture_preview.tscn` visual QA
  of default, hired-seller/coop-1 and walking-up states.

## Phase 1 delivered (2.5D vector pass)

All still drawn in-engine (no external assets), gameplay coordinates and tests
unchanged:

- Playfield: layered painted lawn (light/shade patches), 16 grass tufts, wildflowers,
  wide soft dirt path with lighter centre and pebbles, white back fence, apple tree,
  hay bale, bushes.
- Barn: extruded 3/4 volume (front gable wall, shaded side wall, receding roof slabs
  with ridge highlight, white gable trim and corner boards, open door with hay and an
  egg inside); coop wings rebuilt as extruded gables with roof bands and lit window.
- Trough: wooden bin with legs, plank shading, open rim and grain heap scaled by feed.
- Nests: layered straw ring, deep hollow, rim strands.
- Field: textured soil plots, outlined two-tone wheat stalks with leaves and grain
  heads (ripe) / outlined sprouts scaled by regrowth (growing).
- Market stall: scalloped striped awning with gloss, eggs visible in counter crates,
  thick counter with top surface, vendor bust (apron, hair, smiling face) behind the
  counter when hired.
- Purchase pads: thicker 3D slab with darker base edge, bright/dim blue states, halo
  and arrow.
- Customers: bigger (0.95 scale) with a white speech-bubble demand card (egg icon)
  above the head while waiting; the egg appears in their hands once served.
- Characters: player 114 px, helpers 96 px (green farmhand, orange collector),
  chickens 90 px.

Next candidates (phase 2): richer characters (shaded hats/clothes, carry props),
pad icons, HUD restyle, then replace vector views with AI sprite kit or an isometric
asset pack if/when available.

## Cafeteria Tycoon sprite kit (generated and committed)

Status: **generated and integrated**. All 25 sprites were generated with the local
FLUX.2 klein 4B + BiRefNet pipeline (seed 42; 22 at 512 px, `counter` and `cafe_bay`
at 768 px, `cafe_facade` at 1024 px), auto-cropped with the 16 px margin and copied
into `games/cafeteria/assets/` with Godot `.import` sidecars. Every cutout is RGBA
with alpha 0 at all four corners, 32.9-59.1% transparent pixels and 0.0-7.5% opaque
near-white residue. No derived recolours are needed: the picker (green), barista
helper (orange) and cleaner (blue) front/back sprites are prompted variants. The
first `pass_board` cutout included a decorative cup on the mat, so the prompt now
asks for an empty tray and the asset was regenerated (452x384).

`games/cafeteria/cafeteria_art.gd` mirrors `farm_art.gd` (texture cache, `use_art`
flag, `draw_centered` / `draw_bottom_centered`) and reads
`res://games/cafeteria/assets/<name>.png`; set `CafeteriaArt.use_art = false` to
force the vector pass. Anchors are bottom-center for characters, buildings, counter,
grinder, pass boards and coffee crops, centered for cup and planter. The generated
`cafe_bay` is nearly square, so the world view fits it to the 100 px bay footprint
width (~124 px tall) and anchors bays against the facade instead of using the tall
vector bay height.

| Asset | Gen | Cropped PNG | Display | Anchor / notes |
|---|---:|---:|---:|---|
| `espresso_machine` | 512 | 339x444 | 91.8 | bottom-center; low-grounds badge stays vector |
| `cup` | 512 | 390x357 | 46 | centered on the pass board |
| `barista_front` / `_back` | 512 | 238x457 / 217x456 | 130 | feet; player, red apron + toque |
| `picker_front` / `_back` | 512 | 291x444 / 251x422 | 110 | feet; green helper |
| `barista_helper_front` / `_back` | 512 | 288x445 / 253x424 | 110 | feet; orange helper |
| `cleaner_front` / `_back` | 512 | 290x453 / 252x440 | 110 | feet; blue helper |
| `customer_a` / `_back` | 512 | 269x449 / 254x435 | 102 | feet; demand bubble + held cup stay vector |
| `customer_b` / `_back` | 512 | 297x452 / 257x443 | 102 | feet; demand bubble + held cup stay vector |
| `customer_c` / `_back` | 512 | 293x439 / 255x416 | 102 | feet; demand bubble + held cup stay vector |
| `cashier` | 512 | 344x479 | 150 | bottom-center behind the counter sprite |
| `counter` | 768 | 518x659 | 292 | bottom-center; cashier layered on top when hired |
| `cafe_facade` | 1024 | 703x911 | 302 | bottom-center |
| `cafe_bay` | 768 | 539x668 | ~124 | width-fitted to 100 px bay footprint |
| `grinder_table` | 512 | 431x472 | 180 | bottom-center; grounds heap drawn on top |
| `pass_board` | 512 | 452x384 | 72 | centered; prompt refined to an empty board |
| `coffee_ripe` | 512 | 436x413 | 104 | bottom-center |
| `coffee_grow` | 512 | 409x372 | 92 * growth | bottom-center |
| `planter` | 512 | 363x409 | 96 * scale | centered/offset decor |

Vector keeps: playfield/checker floor, paths and decor, chalkboard/crate/sack/pots,
reserved bay/table footprints, purchase pads (arrow/label/glow), ground shadows,
grinder grounds heap, customer demand bubble and held cup, machine low-grounds badge,
world labels, floating feedback text and fixed HUD pills. Directional facing and the
procedural walk cycle follow the farm rules (up shows back, down shows front,
horizontal keeps facing).

Verified: `tests/test_cafeteria_generator.gd` 729 checks OK;
`tests/smoke_cafeteria_game.tscn` OK with 25/25 sprites present and with
`Art.use_art = false` forcing the vector fallback; visual previews captured for the
storefront/bays, counter/cashier/queue/helpers, tables and helper variants.

## Hotel Tycoon sprite kit (generated and wired)

Status: **generated and committed** (seed 42, all 18 sprites). The local FLUX.2
klein 4B + BiRefNet pipeline generated the 18 hotel prompts in
`tools/art/assets.txt` at their listed sizes (1x1024, 2x768, 15x512); every
cutout is RGBA with transparent corners, 33-50% transparent pixels and no failed
background removals. The PNGs and Godot `.import` sidecars live in
`games/hotel/assets/`; no derived recolours were needed because the four staff
variants (manager, cleaner, attendant, blue) are prompted individually. Set
`HotelArt.use_art = false` to force the vector pass.

Cutout sizes (`output_godot/hotel/`):

- 1024 generation: `hotel_facade` 727x889.
- 768 generation: `hotel_wing` 490x623, `reception_desk` 518x602.
- 512 generation: `tp_cart` 337x435; managers 240x456..280x451; guests
  253x436..289x452.

- `games/hotel/hotel_art.gd`: texture loader/cache with `use_art` flag (set
  `HotelArt.use_art = false` to force vector) and `draw_bottom_centered` /
  `draw_centered` helpers. It reads `res://games/hotel/assets/<name>.png`.
- `tools/art/assets.txt`: batch descriptions for the 18 hotel assets.
- Anchors / display heights (`TARGET_HEIGHT`): bottom-center at feet/base for
  people, facade, wing, reception desk and TP cart; characters 130 px for
  managers, 100 px for guests, facade 262, wing 205, reception desk 120, TP cart
  128.
- Hooks: `hotel_world_view.gd` swaps `hotel_facade` and `hotel_wing` (per hotel
  level), `reception_desk` and `tp_cart`; `hotel_worker_view.gd` swaps the
  manager variants (`manager` back / `manager_front` front, plus
  `_cleaner`/`_attendant`/`_blue`); `hotel_customer_view.gd` swaps
  `guest_a/b/c` front and `guest_a/b/c_back` back sprites. Reserved wing
  footprints are drawn after the built wing/facade sprites so their labels stay
  legible, and the vector receptionist bust shifts 44 px left when the desk
  sprite is active so the monitor does not hide her. Rooms, pads, state overlays,
  labels, world shadows and the HUD pills stay vector.
- Directional facing and walk cycle work with or without sprites: moving up
  shows the back view, moving down shows the front view, horizontal movement
  keeps the current facing. The vector fallback has distinct back views (hair
  back-of-head, no face); walking uses procedural stride bob, sway/rock and
  squash in `hotel_game.gd` for the player, helpers, queue/leaver guests and
  room-bound guests.
- Sprite kit: `hotel_facade`, `hotel_wing`, `reception_desk`, `tp_cart`,
  `manager_front`, `manager`, `manager_front_cleaner`, `manager_cleaner`,
  `manager_front_attendant`, `manager_attendant`, `manager_front_blue`,
  `manager_blue`, `guest_a`, `guest_a_back`, `guest_b`, `guest_b_back`,
  `guest_c`, `guest_c_back`.
- Verified: `smoke_hotel_game.tscn` OK (sprite asset/view-key checks, camera
  reveal with texture bounds, reserved expansion slots, fixed HUD view, art
  fallback flag, facing/walk assertions, screen-space win confetti);
  `test_hotel_generator.gd` 729 checks OK; visual QA via `capture_preview.tscn`
  and expanded/reception states.

## Car Wash Tycoon sprite kit (generated and committed)

Status: **17/17 sprites generated and committed** in `games/carwash/assets/`
(RGBA PNGs plus Godot `.import` sidecars), wired behind `carwash_art.gd` with
the vector pass retained as fallback. Generated with the local FLUX.2 klein 4B
+ BiRefNet pipeline (seed 42) at the sizes listed in `tools/art/assets.txt`
(16 sprites at 512 px, `carwash_booth` at 768 px), auto-cropped with a 16 px
margin. All cutouts are RGBA with transparent corners (alpha 0), 38.6-51.5%
transparent area and 0.0-6.1% opaque near-white residue (towel/uniform whites):

| Sprite | Cutout | Display / anchor |
|---|---:|---|
| `carwash_car` | 460x354 | centered, 84 px tall at `(0, -2)`; faces left in queue, x-flipped to face right inside bays |
| `carwash_player` / `_back` | 259x454 / 252x432 | bottom-center at feet, 130 px (view setup 114 * 1.14) |
| `carwash_detailer` / `_back` | 257x449 / 297x416 | bottom-center at feet, 109 px (setup 96 * 1.14) |
| `carwash_attendant` / `_back` | 254x453 / 260x411 | bottom-center at feet, 109 px (setup 96 * 1.14) |
| `carwash_cashier` / `_back` | 252x450 / 265x458 | bottom-center at feet, 87 px (setup 76 * 1.14); front at booth |
| `carwash_customer_a` / `_back` | 293x440 / 254x435 | bottom-center at feet, 102 px |
| `carwash_customer_b` / `_back` | 297x449 / 257x443 | bottom-center at feet, 102 px |
| `carwash_customer_c` / `_back` | 290x439 / 255x416 | bottom-center at feet, 102 px |
| `carwash_booth` | 478x660 | bottom-center at booth base, 132 px tall (state lamp and booth semantics stay vector) |
| `carwash_pad` | 493x365 | centered on pad, 92 px tall (arrow, halo and labels stay vector) |

- `games/carwash/carwash_art.gd` mirrors `farm_art.gd`: `use_art` flag, texture
  cache, `draw_centered` / `draw_bottom_centered`. Missing textures return null so
  every view keeps its vector-drawn fallback; set `CarwashArt.use_art = false` to
  force the vector pass.
- Wiring: `carwash_car_view.gd` uses `carwash_car`; `carwash_worker_view.gd`
  selects `carwash_<crew>` / `_back`; `carwash_customer_view.gd` selects
  `carwash_customer_a/b/c` / `_back`; `carwash_world_view.gd` uses
  `carwash_booth` and `carwash_pad`. Wash FX, dirt/foam/spray/sparkles, shadows,
  pad halo/arrow/labels, stage headers, progress bars and HUD pills stay vector.
  The front customer sprites paint the wash ticket into the art; the vector
  ticket is drawn only in the fallback path. The `_back` sprites are selected when
  walking up (player, detailer, attendant, customers) and the cashier stays
  front-facing.
- No derived recolours were requested for Car Wash Tycoon in `tools/art/assets.txt`
  (`_back` variants are separately generated, not hue-shifted); nothing failed or
  was skipped.
- Verified: `smoke_carwash_game.tscn` OK (17 asset existence/load checks, missing
  asset + `use_art=false` fallback, facing/walk, camera edge visibility), and
  `test_carwash_generator.gd` 699 checks OK. Preview QA checked the sprites in
  the lot, booth/cashier, customers and purchase pads with overlays preserved.

## Carpentry Tycoon sprite kit (generated and committed, vector fallback live)

Status: **generated and wired**. All 16 base sprites were generated with the
local FLUX.2 klein 4B + BiRefNet pipeline (seed 42, listed sizes) and committed
into `games/carpentry/assets/` with Godot `.import` sidecars, plus 6
hue-shifted helper recolours (22 PNGs total). Every cutout has transparent
corners (alpha 0), 36-50% transparent pixels and 49-63% opaque pixels. The
vector 2.5D pass remains as the fallback when a texture is missing and can be
forced with `CarpentryArt.use_art = false`.

- `games/carpentry/carpentry_art.gd`: texture loader/cache with `use_art` flag,
  `texture`, `clear_cache`, `draw_centered`, `draw_bottom_centered`, and a
  `TARGET_HEIGHT` table covering every base and derived sprite; reads
  `res://games/carpentry/assets/<name>.png`.
- `tools/art/assets.txt`: carpentry section lists the 16 base prompts with the
  `name | size | description` format (`carpentry_` prefix to avoid clobbering
  farm outputs in `output_godot/`). Generated assets: `carpentry_timber_ripe`
  437x358 (512 gen), `carpentry_timber_grow` 323x392 (512), `carpentry_workshop`
  755x920 (1024), `carpentry_workshop_bay` 582x643 (768), `carpentry_sawmill`
  613x658 (768), `carpentry_workbench` 418x432 (512), `carpentry_carpenter`
  251x452 (512), `carpentry_carpenter_front` 265x459 (512), `carpentry_cashier`
  345x493 (512), `carpentry_customer_a/b/c` 269x449 / 297x452 / 293x439 (512),
  `carpentry_customer_a/b/c_back` 254x435 / 257x443 / 255x416 (512) and
  `carpentry_pad` 493x365 (512).
- Derived recolours (same dimensions as their source; hue-shifted orange apron
  and green cap only, keeping skin/shirt/belt/boots/trousers): logger green
  apron, sawyer blue apron+cap, runner amber apron+cap as
  `carpentry_carpenter_logger/sawyer/runner` and
  `carpentry_carpenter_front_logger/sawyer/runner`.
- Wiring: workshop facade/bays (reserved footprints and labels stay vector),
  sawmill shed (dynamic log pile/plank rack stay vector), workbench sprite
  (crafting progress bar, ready glow/chair/check badge stay vector), timber plot
  sprites (regrow progress bar stays vector), cashier behind vector counter,
  purchase pad sprite (arrow/glow/label stay vector), worker view (front/back
  recolours + carried logs/planks/furniture stay vector) and customer view
  (front/back sprites + demand bubble, held chair and queue markers stay
  vector).
- Display sizes / anchors: workshop 302 px and bay 205 px bottom-centered at
  the facade base, sawmill 240 px bottom-centered at the shed base, workbench
  94 px (84 * 1.12), timber plot 88 px ripe / up to 85 px growing (92 * 0.96 /
  92 * 0.92), carpenter 130 px player / 105 px helpers (114 * 1.14 / 92 * 1.14),
  cashier 140 px behind the counter, customers 102 px, pad 92 px centered.
- Verified: `tests/smoke_carpentry_game.tscn` now asserts all 22 expected
  sprite files exist/load and variant art keys match, while keeping the
  `use_art = false` and missing-asset vector fallback checks;
  `tests/test_carpentry_generator.gd` still 859 checks OK; preview captured via
  `tools/capture_preview.tscn`.

## Laundry Tycoon sprite kit (generated and committed, vector fallback kept)

Status: **generated and committed**. `games/laundry/laundry_art.gd` is the
texture loader/cache (`use_art` flag, `clear_cache`, `draw_centered` /
`draw_bottom_centered`) and reads `res://games/laundry/assets/<name>.png`. The
world view (facade/bays, baskets, soap shelf, washers/dryers, folding table,
counter/cashier, pads, plant, mop bucket), worker view (player + helper
variants, front/back), customer view (a/b/c + back variants) and bundle view
(dirty/wet/dry/folded) all try their sprite first and fall back to the existing
2.5D vector drawing when a texture is absent. Carried bundles also use the
bundle sprites when present. Setting `LaundryArt.use_art = false` forces the
vector pass.

The 24 Laundry prompts in `tools/art/assets.txt` were generated at seed 42
with local FLUX.2 klein 4B + BiRefNet on the shared CPU ComfyUI server:
512 px for characters/props/bundles, 768 px for `laundry_facade_bay`,
`laundry_fold_table` and `laundry_counter`, and 1024 px for `laundry_facade`.
All 24 base cutouts are committed in `games/laundry/assets/` with Godot
`.import` sidecars, plus 6 derived helper recolours (30 PNGs total). Every
cutout is RGBA with alpha-0 corners, a 16 px safety margin and 32.7-65.9%
transparent pixels.

Batch results (generation size -> cutout pixels, display target):

| Asset | Gen | Cutout | Display target | Notes |
|---|---:|---|---:|---|
| `laundry_worker` / `laundry_worker_front` | 512 | 231x451 / 255x454 | 130 px | back/front player, teal apron and cap |
| `laundry_worker_{picker,runner,folder}` + `laundry_worker_front_{picker,runner,folder}` | derived | same as source | 130 px | hue-shifted apron/cap recolours (not generated) |
| `laundry_customer_a/b/c` | 512 | 262x450 / 292x452 / 277x439 | 100 px | queue variants, front |
| `laundry_customer_a/b/c_back` | 512 | 251x435 / 256x445 / 253x421 | 100 px | queue variants, rear |
| `laundry_cashier` | 512 | 356x495 | 110 px | cashier bust behind counter |
| `laundry_facade` | 1024 | 721x907 | 302 px | main storefront, no side bays |
| `laundry_facade_bay` | 768 | 540x623 | 205 px | expansion bay annexe |
| `laundry_basket` | 512 | 381x394 | 96 px | empty wicker drop-off basket |
| `laundry_soap_shelf` | 512 | 365x435 | 152 px | detergent shelf |
| `laundry_washer` / `laundry_dryer` | 512 | 311x438 / 325x452 | 104 / 112 px | front-load machines |
| `laundry_fold_table` | 768 | 575x604 | 190 px | folding table with towels |
| `laundry_counter` | 768 | 467x627 | 272 px | awning counter + glass case |
| `laundry_pad` | 512 | 493x365 | 92 px | blue purchase pad base |
| `laundry_plant` / `laundry_mop_bucket` | 512 | 308x426 / 364x429 | 100 / 96 px | decor props |
| `laundry_bundle_dirty/wet/dry/folded` | 512 | 308x406 / 372x370 / 417x401 / 442x391 | 48 px | carried/display bundles |

Wiring and anchors:

- Facade bottom-center at `(214, 650)` 302 px; each bay bottom-center at
  `(wx + 46, 650)` 205 px behind the main facade. Reserved bay footprints stay
  vector and purchase pads/arrows remain overlaid above facade/bay sprites.
- Basket 96 px anchored bottom-center at `c + (0, 36)` with the dirty-laundry
  pile, ready check and refill bar drawn vector on top; soap shelf 152 px
  bottom-center; fold table 190 px anchored base `c + (0, 88)` with ready glow
  behind; plant 100 px and mop bucket 96 px bottom-center.
- Washers 104 px and dryers 112 px centered on their slots. Progress bars and
  ready badges are drawn in a **second pass after all machines** so a
  neighbouring row sprite can never cover another machine's gauge or badge.
- Counter 272 px bottom-center at `(cx, cy - 8)`; cashier 112 px at
  `(cx, cy - 92)`; the folded display bundles stay dynamic on the layer above.
  Purchase pad sprite 92 px centered at `c + (0, 4)` with shadow/glow/arrow
  vectors and HUD labels on top; machine empty states dim the sprite.
- Workers 130 px bottom-center at feet anchor `s * 0.46` (`s=114` player,
  `s=92` helpers) with front/back keys. Derived helper recolours remap the
  teal/blue band (hue 155-205 deg, saturation >= 0.25) of the back/front worker
  to picker green (133 deg), runner orange (31 deg) and folder purple (257 deg),
  preserving saturation/value/alpha like the farm helper recolours.
- Customers bottom-center at `y=38`, 102 px drawn (100 px target), front/back
  keys with `_back` falling back to front. Waiting bubbles and held laundry stay
  vector overlays above the sprite.
- Bundles 48 px in the bundle view (dirty/wet/dry/folded sprites with vector
  fallback); carried bundles in the worker view use the same `laundry_bundle_*`
  textures anchored to the hands, with vector carry drawing as fallback.

Verified: `tests/smoke_laundry_game.tscn` OK (asset-aware checks for all 30
stems: texture load, PNG resolution, transparent corners and derived/back view
selection, while still testing the missing-texture and `use_art = false` vector
fallback); `tests/test_laundry_generator.gd` 822 checks, 0 failures; visual QA
preview verified sprites do not hide labels, badges, gauges or purchase pads
(`tools/capture_preview.tscn -- --game laundry`).

To regenerate, filter the Laundry Tycoon section from `tools/art/assets.txt`
into a list file and run `tools/art/generate_assets.py --list <list> --outdir
output_godot/laundry --server http://127.0.0.1:8188 --seed 42`; copy the
cropped PNGs into `games/laundry/assets/`, regenerate `.import` sidecars with
Godot import, and apply the helper hue-shift for the 6 derived recolours.

## Bakery Tycoon sprite kit (generated, committed)

Status: **sprite kit generated and committed**. All 23 prompts from
`tools/art/assets.txt` were generated with seed 42 through the local FLUX.2
klein 4B + BiRefNet pipeline at their listed sizes (1024 for `bakery_building`
and `bakery_counter`, 768 for `bakery_bay` and `bakery_proof_rack`, 512 for the
rest). Every cutout is an RGBA PNG with transparent corners (alpha 0), 33-53%
transparent pixels and 16 px alpha margin, copied into `games/bakery/assets/`
with Godot `.import` sidecars. No derived recolours were needed: helper (green
apron) and packer (orange apron) are separately generated prompts. Contact
sheet: `output_godot/bakery_contact_sheet.png` (local, gitignored).

Cutout sizes (generated square size in parentheses):

- Buildings: `bakery_building` 754x922 (1024), `bakery_bay` 524x664 (768),
  `bakery_counter` 685x876 (1024).
- Props: `bakery_flour_sacks` 356x426, `bakery_prep_table` 443x392,
  `bakery_proof_rack` 463x683 (768), `bakery_oven` 404x439,
  `bakery_dough_tray` 485x410, `bakery_bread` 403x345, `bakery_pad` 493x365.
- People: `bakery_cashier` 336x475, `bakery_baker` 213x456,
  `bakery_baker_front` 238x456, `bakery_helper` 227x436,
  `bakery_helper_front` 248x448, `bakery_packer` 232x447,
  `bakery_packer_front` 258x453, `bakery_customer_a/b/c` 269x449 / 297x452 /
  293x439 and `bakery_customer_a/b/c_back` 254x435 / 257x443 / 255x416.

Wiring anchors (all sprites keep their vector fallback when missing or when
`BakeryArt.use_art = false`):

- `bakery_world_view.gd`: building/bay bottom-center at the storefront base
  (290/190 px heights), flour sacks 130 px, prep table 170 px, proof rack art
  tiled per tray slot behind the expanded rack grid (the generated rack is a
  tall shelf, so it is drawn undistorted rather than stretched into the wide
  rack rect), counter 260 px, cashier 130 px anchored at y=1338 with the lower
  counter front redrawn over it so the cashier sits behind the display case,
  pad 92 px centered with the vector arrow/label on top.
- `bakery_worker_view.gd`: player `bakery_baker(_front)` 1.14x size, helper
  `bakery_helper(_front)`, packer `bakery_packer(_front)`, cashier
  `bakery_cashier`; procedural carry items stay vector.
- `bakery_customer_view.gd`: `bakery_customer_a/b/c(_back)` 102 px, with the
  vector demand bubble and held bread kept on top.
- `bakery_dough_view.gd`: tray board sprite with vector dough/progress/badge
  overlays; `bakery_oven_view.gd`: oven base sprite with vector fire/loaf/bar
  overlays; `bakery_bread_view.gd`: counter loaf sprite.

Verified: `smoke_bakery_game.tscn` OK (including asset existence/texture-load
assertions and vector fallback), `test_bakery_generator.gd` 930 checks OK, and
`tools/capture_preview.tscn` visual QA of the default, hired-helper/cashier and
max-upgrade states. Set `BakeryArt.use_art = false` to force the vector pass.

## Supermarket Tycoon sprite kit (generated and committed)

Status: **sprite kit generated and integrated** with the local FLUX.2 klein 4B
+ BiRefNet pipeline (seed 42, shared ComfyUI server), committed under
`games/supermarket/assets/` with Godot `.import` sidecars. The 14 prompts in
`tools/art/assets.txt` (Supermarket section) produced 14 generated sprites plus
2 PIL hue-shifted stocker recolours (`supermarket_manager_stocker` /
`supermarket_manager_front_stocker`, blue apron/cap from the manager sprites):
16 RGBA PNGs total. All cutouts are auto-cropped with the standard 16 px margin,
have corner alpha 0 and 33.5-50.4% transparent pixels; no generation failed.

Generated sprites (generation size in parentheses; final cropped size):

| Asset | Cropped size | Transparent | Notes |
|---|---:|---:|---|
| `supermarket_storefront` (1024) | 725x927 | 33.8% | main market facade, display height 290 |
| `supermarket_bay` (768) | 561x640 | 33.5% | expansion bay, display height 205 |
| `supermarket_warehouse` (768) | 630x598 | 46.4% | pallet + boxes, display height 170 |
| `supermarket_checkout` (768) | 555x629 | 41.1% | checkout counter, display height 210 |
| `supermarket_cashier` (512) | 366x493 | 50.4% | cashier bust, display height 150 |
| `supermarket_pad` (512) | 493x365 | 45.8% | purchase pad base, display height 92 |
| `supermarket_manager` (512) | 234x454 | 47.8% | player back view |
| `supermarket_manager_front` (512) | 256x459 | 46.5% | player front view |
| `supermarket_customer_a` (512) | 273x448 | 49.1% | shopper variant A front |
| `supermarket_customer_b` (512) | 294x451 | 47.2% | shopper variant B front |
| `supermarket_customer_c` (512) | 294x439 | 49.3% | shopper variant C front |
| `supermarket_customer_a_back` (512) | 256x434 | 48.4% | shopper variant A back |
| `supermarket_customer_b_back` (512) | 257x443 | 44.9% | shopper variant B back |
| `supermarket_customer_c_back` (512) | 255x426 | 47.1% | shopper variant C back |

Derived recolours (not generated; PIL hue-shift of the manager sprites keeping
skin, hair, shirt and alpha untouched): `supermarket_manager_stocker` (234x454)
and `supermarket_manager_front_stocker` (256x459).

Display anchors and wiring (`supermarket_art.gd` `TARGET_HEIGHT`, every view
falls back to vector when `use_art` is off or a texture is missing):

| Asset | Display height | Anchor | Wired into |
|---|---:|---|---|
| `supermarket_storefront` | 290 | bottom-center `(210, 676)` | main market facade |
| `supermarket_bay` | 205 | bottom-center at bay footprint | each built expansion bay |
| `supermarket_warehouse` | 170 | bottom-center at pallet | warehouse boxes |
| `supermarket_checkout` | 210 | bottom-center under desk | checkout counter |
| `supermarket_cashier` | 150 | bottom-center at desk top (`desk.position.y + 1`) | hired cashier peeking above the register (generated bust includes a small counter block, so the old `desk.position.y + 46` anchor was fully hidden behind the checkout sprite) |
| `supermarket_pad` | 92 | centered at pad center + 4 px | purchase pads (vector arrow/label/glow stay on top) |
| `supermarket_manager` / `_front` | 130 | bottom-center at feet (`s * 0.46`) | player back/front |
| `supermarket_manager_stocker` / `_front_stocker` | 130 | bottom-center at feet | hue-shifted derived recolours for the stocker |
| `supermarket_customer_a/b/c` / `_back` | 100 | bottom-center at feet | shoppers, queue and leavers |

Directional facing and walk cycle still follow the farm rules (up shows back,
down shows front, horizontal keeps facing, rotation/squash reset on arrival);
the customer view falls back to the front sprite if a `_back` texture is
missing. Vector keeps remain: shop floor checker tiles and decor, shelf frames
with visible product stock, queue lane markers, pad arrows/labels/glow, customer
basket and waiting bubble, HUD pills, floating feedback text and the world
labels (all drawn on higher layers than the sprites).

Verified: `tests/smoke_supermarket_game.tscn` OK including asset-presence and
vector-fallback assertions (all 16 sprites load, `use_art = false` renders the
vector pass and keeps facing), `tests/test_supermarket_generator.gd` 728 checks
OK, and staged visual previews of initial, expanded (market level 2), checkout
with hired cashier and NPC/bubble states. `SupermarketArt.use_art = false`
forces the vector pass.

## Lumber Tycoon sprite kit

`games/lumber/lumber_art.gd` is the texture loader/cache (`use_art` flag,
`texture`, `clear_cache`, `draw_centered`, `draw_bottom_centered`,
`draw_rotated`) reading `res://games/lumber/assets/<name>.png`. ComfyUI-generated
sprites (seed 42, 512 px, FLUX.2 klein 4B + BiRefNet; prompts in
`tools/art/assets.txt` Lumber sections, output in `output_godot/lumber*`):

| Asset | Image size | Target | Used by |
|---|---:|---:|---|
| `lumber_sawmill` | 403x324 (processed from 433x453) | 288 px base footprint centred at `SAWMILL_CENTER`, bottom at +72 | 3x3-tile 2:1 grid-aligned sawmill building (saw status pips stay vector) |
| `lumber_plank_stack` | 334x472 | dynamic 44 + 24/plank, bottom-center at `STACK_CENTER + (0, 76)` | grown stack tower; vector pallet fallback when empty |
| `lumber_log` | 358x321 | 38 px floating / 34 px on belt, rotated | flowing river logs and conveyor logs |
| `lumber_chair` | 334x435 | 46-48 px | chair bench, shop stock, customer demand bubble / carried chair |
| `lumber_table` | 425x363 | 38-40 px | table bench and dock table stock |
| `lumber_robot_arm` | 292x432 | 118 px, rotated by swing | feeder/craftbot/loader/server machines |
| `lumber_worker_front` | 258x463 | 118 px bottom-center at feet (`s * 0.46`) | player front view |
| `lumber_worker_back` | 244x455 | 118 px bottom-center at feet | player rear view (falls back to front if missing) |
| `lumber_customer_a` | 269x449 | 100 px bottom-center at feet | shop customer variant A |
| `lumber_customer_b` | 297x452 | 100 px bottom-center at feet | shop customer variant B |
| `lumber_truck` | 462x345 | 98 px bottom-center at feet | dock truck queue (plank demand bubble stays vector) |
| `lumber_workshop` | 412x307 (processed) | 197 px wide, bottom-centre at `(204, 1056)` | 2x2-tile workshop building behind the chair/table benches |
| `lumber_shop` | 398x330 (processed) | 196 px wide, bottom-centre at `(252, 1344)` | 2x2-tile furniture shop with awning and display chairs |
| `lumber_yard_bay` | 552x474 (processed) | 104 px wide, bottom-centre at bay `c + (0, 24)` | built YARD expansion bay annex |
| `lumber_dam` (optional) | when present | 96 px bottom-center at dam wall | DAM pond barrier; the iso prism vector dam is the shipped fallback |

Every view keeps its vector fallback when `LumberArt.use_art = false` or a
texture is missing. Verified by `tests/smoke_lumber_game.tscn` (all kit sprites
load, player front/back art key, `use_art` disables lookup, missing sprite
returns null) and visual QA previews `tools/capture_preview.tscn -- --game
lumber --date 2027-01-15` plus a mid-run automation/dam capture.
