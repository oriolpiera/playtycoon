# Cafeteria Tycoon

Status: movement prototype (joystick + coffee planters + dine-in tables, daily + practice,
headless smoke tests). Game id `cafeteria`, title `CAFETERIA TYCOON`. Builds on the shared
Farm/Pizzeria loop and introduces **table service and cleaning**: customers can sit at
tables, wait for coffee, leave dirty tables behind, and those tables must be wiped clean
before a new guest can sit.

## 1. Movement loop

- **Coffee planters** (`CafeteriaWorldView`): 3x3 plots, all ripe at start. Walking over
  a ripe plot harvests +1 bean into the carry bag (capacity
  `4 + cafe_level * cafe_upgrade_tray`, shared with cups); the plot regrows in 20 world
  ticks. Beans are the only source of grounds, so the run never deadlocks.
- **Grinder**: walking to the grinder converts all carried beans into grounds
  (`grounds += beans`).
- **Espresso machines & pickup bar**: machines brew using the level's `brew_ticks` timer;
  each brew consumes 1 grounds and places a coffee on a free pickup board
  (`pickup_capacity + cafe_level * cafe_upgrade_slots` slots). Walking over a brewed cup
  picks it into the carry bag.
- **Takeaway counter + customer queue**: walking to the counter drops all carried cups
  into the counter stock. Takeaway customers queue in 4 slots; the player or cashier
  serves 1 cup every `PLAYER_SERVE_TICKS` / `CASHIER_SERVE_TICKS` for `coffee_value`.
- **Dine-in tables** (`TABLES_BASE = 3`, `+1` per cafe level, max 5 at the table
  positions in `CafeteriaWorldView.TABLE_POSITIONS`):
  - every `DINE_INTERVAL_TICKS` (first after `FIRST_DINE_TICKS`) a guest takes the first
    free clean table if one exists and walks from `DINE_DOOR_POINT` to the table;
  - once arrived, the guest shows a coffee demand bubble. A carried cup (`carry_coffees`)
    served within `SERVE_RADIUS` starts the meal (`EAT_TICKS`) and pays
    `coffee_value + TABLE_TIP` (15 by default) immediately;
  - when the meal ends the guest leaves and the table becomes **dirty**;
  - a dirty table cannot seat a new guest. The player cleaned it by staying within
    `CLEAN_RADIUS` for `CLEAN_TICKS` (10 ticks = 1 s); a cleaning progress bar is drawn
    under the table (`world_view.set_tables`). The cleaner worker does the same trip
    automatically.
- **In-world purchase pads** (edge-triggered through `PadZone`; one purchase per entry):
  - `MACHINE` at `(150, 742)` buys the next espresso machine for `machine_costs[machines]`;
  - `UPGRADE` at `(410 + cafe_level * 88, 624)` buys the next cafe tier for
    `cafe_upgrade_costs[cafe_level]`: +2 machines capacity, +2 pickup slots, +2 carry
    capacity, +1 table and the side cafe bay art;
  - `PICKER` at `(600, 1230)` (`picker_cost`) harvests beans into a 4-item carry and
    drops them at the grinder;
  - `BARISTA` at `(930, 860)` (`round5(picker_cost * 1.4)`) picks brewed cups to the
    counter and then serves waiting tables from the counter stock;
  - `CASHIER` at `(628, 1345)` (`cashier_cost`) serves the takeaway queue;
  - `CLEANER` at `(150, 900)` (`round5(picker_cost * 1.2)`) walks to the nearest dirty
    table and cleans it.

Constants: 1080x1920 portrait layout, playfield `(112,440)-(968,1530)`, player speed
430 px/s, game tick 100 ms, queue cap 4, first queue customer after 4 ticks then every 8
ticks, player serve every 4 ticks, first dine-in guest after 18 ticks then every 24 ticks,
`EAT_TICKS = 24`, `CLEAN_TICKS = 10`, `TABLE_TIP = 5`.

### Presentation (ported from Farm Tycoon)

- **Camera reveal**: the playfield renders through a 952x1180 `SubViewport` with a
  smoothed 1.5x `Camera2D` following the barista inside the playfield limits. The frame,
  HUD pills and joystick stay fixed while world labels and float text move with the
  camera; the floor is overscanned past the playfield so the full player sprite stays
  visible at every edge.
- **Reserved expansion slots**: unbuilt cafe tiers are drawn as translucent outlined bay
  footprints on the storefront's right side with a `+` marker and `CAFE n` label; locked
  table positions (`TABLE_POSITIONS` beyond the current `table_count()`) are drawn as
  reserved table footprints with `+` and `TABLE n`. Each slot disappears when its upgrade
  is bought and the real bay/table is built in place.
- **Fixed HUD pills**: money / grounds / cafe pills live in `cafeteria_hud_view.gd` on
  the UI canvas layer, separate from the scrolling world view.
- **AI sprite kit + vector fallback**: `cafeteria_art.gd` is the texture loader/cache
  with a `use_art` flag and centered/bottom-centered draw helpers. All 25 generated
  FLUX.2 + BiRefNet sprites are committed under `games/cafeteria/assets/` with `.import`
  sidecars; world, machine, cup, worker, customer and cashier views try sprites first
  and keep their full vector drawing fallback (`CafeteriaArt.use_art = false` forces it).
  Sprites sit on the existing anchors; ground shadows, demand bubbles, held cups, the
  low-grounds badge, grounds heap, reserved bay/table footprints, purchase pads and
  fixed HUD labels stay vector overlays.
- **Directional facing + procedural walk**: moving up shows the back sprite, moving down
  shows the front, horizontal movement keeps the current facing. The player, all three
  helpers, eating/queue customers and leavers use a procedural stride bob, sway, rock and
  squash cycle; customer walk poses reset on arrival.
- **Screen-space win confetti**: `Juice.confetti` runs on `screen_fx_layer` on the root
  node so it covers the frame/HUD instead of only the zoomed world viewport.

## 2. Economy layer (pure, deterministic)

`games/cafeteria/cafeteria_rules.gd`, `cafeteria_policy.gd`, `cafeteria_generator.gd` and
`cafeteria_validator.gd` follow the same contract as Farm/Pizzeria and provide the level
economy (goal, prices, cafe upgrades, par). Terms: `machines` (ovens), `brew_ticks`
(bake_ticks), `grounds` (sauce), `coffee_value`, `pickup_capacity`, `picker_cost`,
`cafe_upgrade_*`. Rules state: `tick`, `money`, `earned`, `machines`, `brew_timers[]`,
`grounds`, `pass[]`, `tray`, `cafe_level`, `picker_hired/timer`, `cashier_hired/timer`,
stats `coffees_brewed`, `coffees_collected`, `coffees_sold`, `machines_bought`,
`grounds_batches_bought`. Actions: `collect`, `sell`, `buy_grounds`, `buy_machine`,
`upgrade_cafe`, `hire_picker`, `hire_cashier`. Tick order, win (`earned >= goal_coins`),
stuck branches, cost growth via `TycoonMath.cost_growth` and validator are identical in
shape to Pizzeria. The pure layer models the takeaway stream; the movement game adds
dine-in tables and tips on top.

`data/cafeteria/difficulty.json`: `max_difficulty 6`, `daily_difficulty 4`,
`practice_difficulty 3` in the registry. Common constants: `tick_ms 100`,
`starting_money 30`, `starting_machines 1`, `starting_grounds 10`, `coffee_value 10`,
`grounds_bag_size 10`, `grounds_bag_cost 8`, `grounds_restock_at 2`, `tray_capacity 6`,
`picker_ticks 2`, `cashier_ticks 10`, growth 1.25, cafe upgrade bonuses +2/+2/+2.

| d | brew_ticks (s) | pickup cap | max machines (base -> total) | base machine cost | picker | cashier | cafe upgrades | goal coins | par window |
|---:|---:|---:|---|---:|---:|---:|---|---:|---|
| 1 | 50 (5.0) | 4 | 3 -> 7 | 25 | 35 | 50 | 40, 70 | 100 | 20-50 s |
| 2 | 45 (4.5) | 4 | 4 -> 8 | 25 | 45 | 60 | 50, 100 | 400 | 45-85 s |
| 3 | 40 (4.0) | 5 | 6 -> 10 | 26 | 55 | 75 | 80, 150 | 800 | 60-95 s |
| 4 | 35 (3.5) | 5 | 7 -> 11 | 28 | 65 | 85 | 100, 190 | 1700 | 85-125 s |
| 5 | 30 (3.0) | 5 | 8 -> 12 | 30 | 75 | 100 | 130, 240 | 3400 | 110-160 s |
| 6 | 25 (2.5) | 6 | 9 -> 13 | 32 | 85 | 120 | 160, 300 | 6000 | 135-200 s |

## 3. Files & verification

- `games/cafeteria/cafeteria_game.gd/.tscn`: controller and scene.
- `games/cafeteria/cafeteria_world_view.gd`: tiled cafe floor, teal storefront with bays
  growing by cafe level, reserved bay/table footprints, grinder table, pickup boards,
  coffee planter beds, orange-striped service counter, cafe tables with dirty/cleaning
  overlays and purchase pads.
- `games/cafeteria/cafeteria_hud_view.gd`: fixed screen-space HUD stat pills.
- `games/cafeteria/cafeteria_art.gd`: sprite texture loader/cache with `use_art` flag and
  draw helpers (vector fallback remains when textures are absent).
- `games/cafeteria/cafeteria_machine_view.gd` (espresso machine),
  `cafeteria_cup_view.gd` (cup on saucer), `cafeteria_worker_view.gd` (variants: player,
  picker, barista, cleaner; front/back facing), `cafeteria_customer_view.gd` (coffee
  bubble + takeaway cup; front/back facing).
- `data/cafeteria/difficulty.json`; registry entry in `core/game_registry.gd`; `cafeteria`
  appended to the rotation in `data/schedule.json` (`["farm", "pizzeria", "cafeteria"]`).
  `data/schedule.json` keeps dated `rotations` segments: the two-game rotation stays in
  effect through 2026-12-29 and the three-game cycle starts on 2026-12-30, so old daily
  assignments and saved streaks remain continuous across the rollout.
- `tests/test_cafeteria_generator.gd`: rules/policy/generator/validator suite (729 checks,
  360-seed sweep, 50-date daily sweep). Locked seed: `cafeteria` 2026-12-28 ->
  `2132891572`.
- `tests/smoke_cafeteria_game.tscn`: daily load/joystick, beans -> grounds, brew -> pickup
  -> counter -> queue, dine-in table serve/eat/dirty/clean, MACHINE/UPGRADE pads, carry
  bonus, picker/barista/cleaner/cashier helpers, win + daily save, practice + menu.
- `SaveManager` streaks follow `DailySchedule.previous_occurrence`, so alternating
  rotations (now 3 games) still grow streaks on consecutive scheduled appearances.

## 4. Out of scope (v1)

Multiple drink/food recipes, bought ingredients, order types beyond coffee, burnt coffee,
tips based on speed, takeaway pickup at tables mixing with queue, and new audio
infrastructure (placeholder SFX reused).
