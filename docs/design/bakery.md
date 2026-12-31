# Bakery Tycoon

Status: movement prototype (joystick + two-stage proofing/baking + display
baskets, daily + practice, headless smoke tests). Game id `bakery`, title
`BAKERY TYCOON`. Builds on the shared tycoon loop and introduces **two-stage
bread making**: dough is portioned into proofing trays that rise over a proof
timer, proofed trays are moved into ovens that bake on a second timer, and
baked loaves are carried to the display baskets/counter for queued customers.
There are no irreversible burn or over-proof fail states: proofed dough and
baked loaves wait safely until moved.

## 1. Movement loop

- **Dough sacks & prep table**: the run starts with `starting_dough = 10`
  portions. Standing at the prep table (`PREP_CENTER = (210, 770)`) fills
  every free proofing tray with one portion of dough at a time. The flour
  sacks at `DOUGH_STOCK_POINT = (590, 482)` buy one dough bag
  (`dough_bag_size = 10` for `dough_bag_cost = 8`) when stock is at or below
  `dough_restock_at = 2` and coins are available. The player carry bag holds
  `carry_capacity + bakery_level * bakery_upgrade_carry` items (4 base, +2
  per bakery upgrade) shared between proofed dough trays and baked loaves.
- **Proofing trays** (`PROOF_ORIGIN = (398, 770)`, 4-column rack, `3` base
  trays, buy more at the `PROOF` pad up to `max_proof`, +2 cap per bakery
  upgrade):
  - filling a tray starts it at `proof_ticks`; the timer ticks down each world
    tick and the tray becomes **proofed** (puffed, green check badge) at zero;
  - walking up to a proofed tray picks it into the carry bag (`D` carry
    badge); proofed trays never spoil;
  - the rack expands vertically as more trays are bought (`proof_views` /
    `BakeryDoughView` per slot).
- **Ovens** (`OVEN_ORIGIN = (842, 545)`, 2-column grid, 1 base oven, buy more
  at the `OVEN` pad up to `max_ovens`, +2 cap per bakery upgrade):
  - walking to a free oven while carrying proofed dough loads it and starts
    the oven's `bake_ticks` timer (warm progress bar and fire glow);
  - when the timer hits zero the oven is **baked** and shows a golden loaf with
    a steam curl; the loaf waits safely until picked up (`L` carry badge).
- **Display baskets / counter** (`COUNTER_CENTER = (840, 1395)`): dropping
  carried loaves at the counter fills the glass display case up to
  `display_capacity` (base row value 4-6, +2 slots per bakery upgrade) with
  visible `BakeryBreadView` loaves. Customers walk in from the right and queue
  in 4 slots; the player standing at the counter serves one for `bread_value`
  every `PLAYER_SERVE_TICKS = 4` ticks. The cashier serves from the same stock
  every `cashier_ticks` ticks (10 by default). Reaching `goal_coins` wins.
- **In-world purchase pads** (6 pads, edge-triggered through `PadZone`, one
  purchase per entry, hidden at caps / maxed / hired):
  - `OVEN` at `(750, 468)` buys the next oven for `oven_costs[ovens]`;
  - `PROOF` sits directly under the proofing rack (around `(527, 904)` at the
    base size) and follows the rack down as it expands; it buys the next proofing tray for
    `proof_costs[proof_slots]`;
  - `UPGRADE` at `(410 + bakery_level * 84, 628)` buys the next bakery tier
    for `bakery_upgrade_costs[bakery_level]`: +2 oven cap, +2 proofing cap,
    +2 display slots, +2 carry capacity and new storefront side-bay art;
  - `BAKER` at `(150, 930)` (`baker_cost`, beside the prep table) hires the
    baker: it walks between the flour sacks, prep table, proofing rack and ovens,
    visibly carrying a proofing tray (shown in its hands) to a free oven or
    prepping free proofing trays, and restocks dough bags when low and
    affordable;
  - `PACKER` at `(942, 452)` (`round5(baker_cost * 1.4)`, above the ovens) hires
    the packer: it walks from baked ovens to the counter visibly carrying a loaf
    to move into the display baskets, waiting when the display is full;
  - `CASHIER` at `(628, 1345)` (`cashier_cost`, left of the counter) stands behind
    the counter and serves the customer queue from the display stock
    automatically.
- **Camera reveal**: the playfield renders through a 952x1180 `SubViewport`
  with a smoothed 1.5x `Camera2D` following the player inside the playfield
  limits (with extra head/foot room so the player's full drawing stays visible
  at every edge); the frame, HUD pills, hints and joystick stay fixed while the
  in-world station/pad labels, carry badge and floating text move with the
  camera.
- **Reserved expansion slots**: unbuilt bakery side bays, proofing tray slots
  and ovens are drawn as translucent outlined footprints with a `+` marker and
  a label (`BAY n`, `PROOF n`, `OVEN n`); each footprint disappears when the
  corresponding upgrade/oven/tray is bought and the built art takes its place.
  The expanded proof rack covers the full future tray grid.
- **Fixed HUD pills**: money, dough and bakery level pills live in
  `bakery_hud_view.gd` on the UI canvas layer (separate from the scrolling
  world), like Farm Tycoon.
- **Directional people**: player, hired helpers and queue/leaver customers
  update facing from vertical movement (up = back, down = front, horizontal
  keeps the current facing) and get a procedural walk cycle (stride bob, sway,
  slight rock/squash, reset pose on arrival). Vector fallbacks draw a back view
  when facing up; AI sprite keys (`bakery_baker(_front)`, helper/packer
  variants, `bakery_customer_*_back`) are wired through `bakery_art.gd` with
  the vector pass as fallback.
- **Win confetti** renders on a fixed screen-space layer (`screen_fx_layer`)
  outside the world camera, so it covers the viewport rather than scrolling
  with the playfield.
- **Sprite kit**: `games/bakery/bakery_art.gd` is the loader/cache with
  `use_art` and drawing helpers; the 23 generated RGBA sprites and `.import`
  sidecars live in `games/bakery/assets/`, wired into every view with the
  vector pass as fallback. Set `BakeryArt.use_art = false` to force vector.
  Prompt batch and cutout sizes are documented in `tools/art/assets.txt` and
  `docs/design/art-pipeline.md`.
- **Layout constants**: 1080x1920 portrait, playfield `(64, 388)-(1016, 1568)`
  (movement clamp `(112, 440)-(968, 1530)`), start `(300, 940)`, player speed
  430 px/s, fixed 100 ms tick, queue cap 4, first customer after 4 ticks then
  every 8 ticks, player serve every 4 ticks.

## 2. Economy layer (pure, deterministic)

`games/bakery/bakery_rules.gd`, `bakery_policy.gd`, `bakery_generator.gd` and
`bakery_validator.gd` mirror the shared economy contract. Terms: `proof_slots`
with `proof_timers` (countdown) and `proofed` (ready slots), `ovens` with
`oven_timers` (countdown) and `baked` (loaves waiting), `baskets` (display
stock, capped by `display_capacity`), `dough` stock. Actions:
`prep_tray`, `move_to_oven`, `collect_bread`, `sell`, `buy_dough`, `buy_oven`,
`buy_proof`, `upgrade_bakery`, `hire_baker`, `hire_packer`, `hire_cashier`.
Tick order: player actions -> proof timers become proofed -> oven timers become
baked -> baker automation (move proofed / prep / restock) -> packer automation
(baked -> display) -> cashier automation (sell display). Win on
`earned >= goal_coins`; stuck when no loaf/dough timer or ready item remains
and the bakery has no dough, no coins for a dough bag and no sellable stock
(or no ovens and cannot afford the first one). `oven_cost(base, n)` and
`proof_cost(base, n)` both use `TycoonMath.cost_growth` (1.25 growth).

`data/bakery/difficulty.json`: `max_difficulty 6`, `daily_difficulty 4`,
`practice_difficulty 3` in the registry. Common constants: `tick_ms 100`,
`starting_money 30`, `starting_ovens 1`, `starting_proof 3`,
`starting_dough 10`, `bread_value 10`, `dough_bag_size 10`,
`dough_bag_cost 8`, `dough_restock_at 2`, `carry_capacity 4`, `baker_ticks 2`,
`packer_ticks 2`, `cashier_ticks 10`, `cost_growth 1.25`, upgrade bonuses +2
ovens / +2 proof / +2 display / +2 carry.

| d | proof_ticks (s) | bake_ticks (s) | display cap | max ovens (base -> total) | max proof (base -> total) | oven/proof base cost | baker | cashier | bakery upgrades | goal coins | par window |
|---:|---:|---:|---:|---|---|---|---:|---:|---|---:|---|
| 1 | 45 (4.5) | 30 (3.0) | 4 | 3 -> 7 | 5 -> 9 | 25 / 20 | 35 | 50 | 40, 70 | 100 | 25-65 s |
| 2 | 42 (4.2) | 28 (2.8) | 4 | 4 -> 8 | 6 -> 10 | 25 / 20 | 45 | 60 | 50, 100 | 400 | 45-100 s |
| 3 | 39 (3.9) | 26 (2.6) | 5 | 6 -> 10 | 7 -> 11 | 26 / 22 | 55 | 75 | 80, 150 | 800 | 60-115 s |
| 4 | 36 (3.6) | 24 (2.4) | 5 | 7 -> 11 | 8 -> 12 | 28 / 23 | 65 | 85 | 100, 190 | 1700 | 85-145 s |
| 5 | 33 (3.3) | 22 (2.2) | 5 | 8 -> 12 | 9 -> 13 | 30 / 24 | 75 | 100 | 130, 240 | 3400 | 110-185 s |
| 6 | 30 (3.0) | 20 (2.0) | 6 | 9 -> 13 | 10 -> 14 | 32 / 25 | 85 | 120 | 160, 300 | 6000 | 135-230 s |

## 3. Files & verification

- `games/bakery/bakery_game.gd/.tscn`: controller and scene.
- `games/bakery/bakery_world_view.gd`: warm tiled bakery floor (overscanned
  for camera edges), cream/rose storefront with side bays growing by bakery
  level plus reserved bay/proof/oven footprints, flour sacks, prep table with
  bowl and dough balls, proofing rack frame, oven slots, striped display
  counter with glass case and cashier, purchase pads.
- `games/bakery/bakery_hud_view.gd`: fixed screen-space money/dough/bakery
  stat pills drawn on the UI layer.
- `games/bakery/bakery_art.gd`: sprite loader/cache with `use_art` flag and
  drawing helpers; sprites live in `games/bakery/assets/` (23 PNGs + `.import`)
  with the vector pass kept as fallback.
- `games/bakery/bakery_dough_view.gd` (proofing tray states),
  `bakery_oven_view.gd` (free / baking progress / baked loaf),
  `bakery_bread_view.gd` (counter loaves), `bakery_worker_view.gd` (player and
  helpers), `bakery_customer_view.gd` (bread demand bubble and served loaf).
- `data/bakery/difficulty.json`; registry entry `BAKERY TYCOON` in
  `core/game_registry.gd`; `data/schedule.json` keeps the earlier two-,
  three-, four- and five-game rotation segments and appends a dated six-game
  segment from 2027-01-01
  (`["farm","pizzeria","cafeteria","hotel","carwash","bakery"]`) while keeping
  `rotation` latest.
- `tests/test_bakery_generator.gd`: rules/policy/generator/validator suite
  (930 checks, 360-seed sweep, 50-date daily sweep). Locked seed: `bakery`
  2026-12-28 -> `266878158`.
- `tests/smoke_bakery_game.tscn`: daily load/joystick, camera follow and
  player visibility at playfield edges, facing/walk updates, reserved
  expansion slots, HUD view and art fallback, dough -> proof -> oven
  -> baskets chain, dough sack restock, display capacity and customer queue
  selling, customer advance walk reset, OVEN/PROOF/UPGRADE pads and caps,
  baker/packer/cashier helpers, win + daily save + stats, practice +
  difficulty menu.

## 4. Out of scope (v1)

Burnt loaves or over-proof fail states, multiple bread recipes, bought
ingredients beyond dough bags, special orders, multiple bakery floors, new
audio infrastructure (placeholder SFX reused), additional bitmap art beyond
the 23-sprite Bakery Tycoon kit.
