# Laundry Tycoon

Status: movement prototype (joystick + multi-stage laundry chain + helper
automations, daily + practice, AI sprite kit with vector fallback, headless
smoke tests). Game id `laundry`, title `LAUNDRY TYCOON`. Builds on the shared
tycoon loop and introduces **two sequential timed machines (washer -> dryer)**
plus **folding** between the renewable dirty drop-off and the customer counter.

## 1. Movement loop

The laundromat chain is always dirty drop-off -> washer -> dryer -> folding
table -> counter:

1. **Drop-off baskets** (3 renewable baskets at the top of the map): walking
   over a ready basket picks one dirty bag into the carry bag. The basket
   empties and refills after `DIRTY_REFILL_TICKS = 12` world ticks, so the loop
   can never deadlock on dirty laundry. If the carry bag is completely full of
   dirty bags while soap is empty (and coins cannot buy a bag), walking onto a
   basket returns one dirty bag there to free a carry slot; the hint explains
   this recovery.
2. **Soap shelf**: when soap stock drops to `soap_restock_at` (2) and the
   player has `soap_bag_cost` coins, standing at the shelf buys a soap bag
   (`soap_bag_size = 10`). The soap pill shows current stock.
3. **Washers** (front-load machines on the left; `starting_washers = 1`,
   capped by `max_washers + laundry_level * upgrade_washers`, up to 13 slots):
   standing at an idle washer with a dirty bag and soap consumes 1 dirty bag +
   1 soap and starts the `wash_ticks` timer. When the wash finishes the washer
   holds **wet clean laundry** (progress bar, then a droplet ready badge) until
   it is picked up. Pick-up supports a swap: taking the wet load while carrying
   a dirty bag and soap immediately loads the next wash.
4. **Dryers** (right-side machine bank; `starting_dryers = 2`, each EXPAND
   adds `laundry_upgrade_dryers = 2`, up to 6 slots): standing at a free dryer
   with wet laundry starts the `dry_ticks` timer. Finished dryers hold **dry
   clean laundry** (check badge) until collected; collecting supports the same
   swap with wet laundry.
5. **Folding table** (bottom center): walking to the table with dry laundry
   folds every carried dry item into the shared carry bag as **folded
   laundry** (`items_folded`). The table glows when dry laundry is waiting.
6. **Service counter** (bottom right) and **customer queue** (4 slots): walking
   to the counter drops folded laundry into the display case up to
   `display_capacity + laundry_level * upgrade_slots`. Customers queue and pay
   `laundry_value` per folded stack served by the player at the counter or the
   hired cashier.

The carry bag is shared across stages (`carry_capacity = 4`,
`+ carry upgrade` per EXPAND) and the HUD badge shows `B` dirty bags, `W` wet,
`D` dry and `F` folded items. Because every stage is reversible by walking and
swapping, and dirty baskets are renewable, the loop cannot deadlock.

- **In-world purchase pads** (edge triggered through `PadZone`; one purchase
  per entry):
  - `MACHINE` at `(150, 690)` buys the next washer for `washer_costs[washers]`
    up to the current cap; hidden at cap.
  - `EXPAND` at `(410 + laundry_level * 84, 632)` buys the next laundry tier
    for `laundry_upgrade_costs[laundry_level]`: +2 washer cap, +2 dryer slots,
    +2 folded-stack capacity, +2 carry capacity and a new facade bay; hidden at
    max level.
  - `PICKER` at `(150, 1420)` (`picker_cost`) collects dirty bags from the
    baskets and loads free washers; also walks to the soap shelf to restock
    soap when stock is low and coins allow.
  - `RUNNER` at `(940, 1130)` (`round5(picker_cost * 1.4)`) moves wet laundry
    from finished washers into free dryers.
  - `FOLDER` at `(520, 1190)` (`round5(picker_cost * 1.2)`) collects dry
    laundry from dryers, folds it at the folding table and stacks it in the
    counter display.
  - `CASHIER` at `(945, 1410)` (`cashier_cost`) stands behind the counter and
    serves the customer queue automatically.

Constants: 1080x1920 portrait layout, playfield `(112,440)-(968,1530)`, tick
100 ms, player speed 430 px/s, carry base 4, queue cap 4, first queue customer
after 4 ticks then every 8 ticks, player serve every 4 ticks, basket refill 12
ticks, helper action intervals 2/2/2 ticks and cashier serve interval from the
level (`cashier_ticks`).

### Playfield presentation (farm parity)

- **Camera reveal**: the playfield renders through a 952x1180 `SubViewport` with a
  smoothed 1.5x `Camera2D` that follows the player inside the playfield limits; the
  backdrop frame, fixed HUD pills and joystick stay on screen while station labels,
  pad labels, carry badge and floating feedback live in `world_ui` and move with the
  camera. The floor is overscanned so the full worker sprite stays visible at every
  playfield edge, and the win confetti plays on a fixed screen-space `screen_fx_layer`.
- **Fixed HUD pills**: money / soap / laundry-level pills are drawn by
  `laundry_hud_view.gd` on the UI `CanvasLayer` (no longer inside the world view).
- **Reserved expansion slots**: unbuilt facade tiers are drawn as translucent outlined
  bay footprints with a `+` marker and `BAY n` label to the right of the storefront,
  disappearing as each EXPAND tier is built; unbuilt washer/dryer anchors show
  translucent outlined footprints with a `+` marker and `WASHER n` / `DRYER n` labels
  until bought.
- **Sprite kit with vector fallback**: `laundry_art.gd` is the texture loader/cache
  (`use_art` flag, `clear_cache`, `draw_centered` / `draw_bottom_centered` helpers)
  reading `games/laundry/assets/<name>.png`. World facade/bays, baskets, soap shelf,
  washers/dryers, folding table, counter/cashier, pads, plants, bundles, worker
  variants and customers all try sprites first and fall back to the existing 2.5D
  vector drawing when the texture is absent. The committed kit has 24 base sprites
  plus 6 hue-shifted worker recolours (picker/runner/folder, back and front);
  carried bundles also use the bundle sprites when present. State gauges, ready
  badges, pads/arrows, labels, demand bubbles and held items are drawn on top of
  the sprites or kept in their existing overlay layers. Sprite descriptions and
  size targets live in `tools/art/assets.txt` and
  `docs/design/art-pipeline.md`; set `LaundryArt.use_art = false` to force the
  vector pass.
- **Directional facing and walk cycle**: moving up shows the back (`facing = "back"`),
  moving down shows the front (`"front"`), horizontal movement keeps the current
  facing (player, picker/runner/folder helpers and queue/leaver customers; the cashier
  stays front). Both vector and sprite paths support front/back, with procedural
  stride bob/sway/rock/squash on the player, helpers and customers and pose resets on
  arrival.

## 2. Economy layer (pure, deterministic)

`games/laundry/laundry_rules.gd`, `laundry_policy.gd`, `laundry_generator.gd`
and `laundry_validator.gd` mirror the shared economy contract. Terms:
`washers` start loads on `wash_ticks` consuming `soap` (dirty drop-off is
renewable/free), completed loads become wet (`washed`) and are moved into
`dryers` on `dry_ticks`, finished dry laundry is folded into the `folded`
stack (capacity `display_capacity + laundry_level * laundry_upgrade_slots`)
and `sell` converts the stack into `laundry_value` coins per item.
`buy_soap`, `buy_washer`, `upgrade_laundry` (adds dryers + caps),
`hire_picker` (loads washers + restocks soap), `hire_runner` (wet -> dryer),
`hire_folder` (dry -> folded stack) and `hire_cashier` (auto-sell) complete
the loop. Win on `earned >= goal_coins`; stuck when washers exist with no
soap, no coin for a bag and an empty pipeline (or no washers and not enough
coins for the first one). `washer_cost(base, n)` uses
`TycoonMath.cost_growth`.

`data/laundry/difficulty.json`: `max_difficulty 6`, `daily_difficulty 4`,
`practice_difficulty 3` in the registry. Common constants:
`starting_money 30`, `starting_washers 1`, `starting_dryers 2`,
`starting_soap 10`, `laundry_value 10`, `soap_bag_size 10`,
`soap_bag_cost 8`, `soap_restock_at 2`, `carry_capacity 4`,
`picker_ticks 2`, `runner_ticks 2`, `folder_ticks 2`, `cashier_ticks 10`,
growth 1.25, upgrade bonuses +2 washers cap / +2 dryers / +2 folded slots /
+2 carry.

| d | wash/dry ticks (s) | folded cap | max washers (base -> total) | base washer cost | picker | cashier | laundry upgrades | goal coins | par window |
|---:|---|---:|---|---:|---:|---:|---|---:|---|
| 1 | 40/30 (4.0/3.0) | 4 | 3 -> 7 | 25 | 35 | 50 | 40, 70 | 100 | 15-80 s |
| 2 | 36/27 (3.6/2.7) | 4 | 4 -> 8 | 25 | 45 | 60 | 50, 100 | 400 | 35-110 s |
| 3 | 33/25 (3.3/2.5) | 5 | 6 -> 10 | 26 | 55 | 75 | 80, 150 | 800 | 55-140 s |
| 4 | 30/22 (3.0/2.2) | 5 | 7 -> 11 | 28 | 65 | 85 | 100, 190 | 1700 | 75-190 s |
| 5 | 27/20 (2.7/2.0) | 5 | 8 -> 12 | 30 | 75 | 100 | 130, 240 | 3400 | 95-270 s |
| 6 | 24/18 (2.4/1.8) | 6 | 9 -> 13 | 32 | 85 | 120 | 160, 300 | 6000 | 115-370 s |

## 3. Files & verification

- `games/laundry/laundry_game.gd/.tscn`: controller and scene.
- `games/laundry/laundry_world_view.gd`: blue checker floor, cream-and-teal
  laundromat facade with bays growing by expansion level, drop-off baskets with
  refill bars, soap shelf, washer/dryer banks with state + progress readouts,
  glowing folding table, counter with folded display, purchase pads and HUD
  pills.
- `games/laundry/laundry_worker_view.gd` (player + picker/runner/folder
  variants with carried bundle badges, front/back facing, sprite fallback),
  `laundry_customer_view.gd` (folded laundry bubble, front/back facing, sprite
  fallback), `laundry_bundle_view.gd` (dirty/wet/dry/folded items, sprite
  fallback), `laundry_art.gd` (sprite loader/cache with `use_art` flag),
  `laundry_hud_view.gd` (fixed screen-space stat pills),
  `games/laundry/assets/` (24 generated RGBA PNGs + 6 derived recolours and
  their Godot `.import` sidecars).
- `data/laundry/difficulty.json`; registry entry `LAUNDRY TYCOON`; ten-game
  rotation history in `data/schedule.json` from 2027-01-01.
- `tests/test_laundry_generator.gd`: rules/policy/generator/validator suite
  (822 checks, 360-seed sweep, 50-date daily sweep). Locked seed: `laundry`
  2026-12-28 -> `2022554255`.
- `tests/smoke_laundry_game.tscn`: daily load/joystick + fixed HUD / viewport
  assertions + facing, camera follow and full-worker visibility at playfield
  edges, sprite loader vector fallback plus asset-aware checks for every
  committed sprite (load/import/resolution/transparent corners/derived
  recolours), helper/customer facing and walk pose, reserved facade bay slots
  appearing/disappearing, full dirty -> wash -> dry -> fold -> sell chain,
  full-carry basket return recovery and queue arrival gating, MACHINE/EXPAND
  pads and expanded dryers/carry, picker/runner/folder/cashier automation,
  win + screen confetti + daily save, practice + menu.

## 4. Out of scope (v1)

Ironing/pressing, express/dry-clean tiers, detergent brands, garment sorting,
machine breakdowns, new audio infrastructure (placeholder SFX reused),
multi-frame sprite animation (the kit uses single frames with procedural
motion).
