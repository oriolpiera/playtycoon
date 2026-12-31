# Pizza Tycoon

Status: movement prototype (joystick + tomato garden, camera reveal, reserved kitchen
bays, directional characters, generated AI sprite kit with vector fallback, daily +
practice, headless smoke tests). Game id `pizzeria`, title `PIZZA TYCOON`. Shares the
tycoon loop of Farm Tycoon with a pizzeria skin and an explicit oven cooking timer.

## 1. Movement loop

- **Tomato garden** (`PizzeriaWorldView`): 3x3 plots, all ripe at start. Walking over a
  ripe plot harvests +1 tomato into the carry bag (capacity `4 + kitchen_level *
  kitchen_upgrade_tray`, shared with pizzas); the plot regrows in 20 world ticks.
  Tomatoes are the only source of sauce, so the run never deadlocks (it always ends at
  the goal).
- **Prep table**: walking to the table converts all carried tomatoes into sauce
  (`sauce += tomatoes`).
- **Ovens & pass**: ovens bake using the level's `bake_ticks` timer; each bake consumes 1
  sauce and places a cooked pizza on a free pass board (`oven_capacity + kitchen_level *
  kitchen_upgrade_slots` slots). Walking over a ready pizza picks it into the carry bag.
- **Service counter + customer queue**: walking to the counter drops all carried pizzas
  into the counter stock. Customers arrive from the right and line up in 4 queue slots;
  serving takes 1 pizza from the counter and pays `pizza_value` coins. The player serves
  while standing at the counter (every `PLAYER_SERVE_TICKS`); a full queue blocks new
  arrivals until it drains.
- **In-world purchase pads** (edge-triggered through `PadZone`; one purchase per entry):
  - `OVEN` pad at `(150, 742)` by the oven wall buys the next oven for
    `oven_costs[ovens]`, hidden while the kitchen is full;
  - `KITCHEN` pad at `(410 + kitchen_level * 88, 624)` buys the next kitchen tier for
    `kitchen_upgrade_costs[kitchen_level]`: +2 ovens, +2 pass slots, +2 carry capacity
    (and +2 tray capacity in the pure economy layer) plus the kitchen bay art where the
    pad was; hidden when maxed;
  - `GARDENER` pad at `(606, 1090)` (`gardener_cost`) hires the worker that harvests ripe
    tomatoes into a 4-item carry and drops them at the prep table point;
  - `RUNNER` pad at `(900, 960)` (`round5(gardener_cost * 1.4)`) hires the worker that
    picks cooked pizzas into a 3-item carry and delivers them to the counter;
  - `CASHIER` pad at `(628, 1330)` (`cashier_cost`) hires the counter cashier who serves
    the queue from the counter stock every `CASHIER_SERVE_TICKS`.

- **Camera reveal**: the playfield renders through a 952x1180 `SubViewport` with a
  smoothed 1.5x `Camera2D` following the player inside the playfield limits; the frame,
  HUD pills and joystick stay fixed while station/pad/carry labels and float texts live in
  the world layer and move with the camera. The tiled floor overscans past the playfield
  and the camera limits include the pizzaiolo's full sprite at every edge.
- **Reserved kitchen bays**: unbuilt kitchen tiers are drawn as translucent outlined bay
  footprints on the oven wall's right side with a `+` marker and `KITCHEN n` label; each
  slot disappears when that kitchen level is bought and the bay art is built in place.
- **Fixed HUD pills**: money / sauce / kitchen pills are drawn by
  `pizzeria_hud_view.gd` on the UI canvas layer (outside the world viewport), so the
  camera never scrolls or zooms them.
- **Directional people and walk animation**: `pizzeria_worker_view.gd` and
  `pizzeria_customer_view.gd` track `facing` (`front`/`back`) and use directional AI
  sprites when available. Moving up shows the back, moving down shows the front,
  horizontal movement keeps the current facing; walking adds procedural stride
  bob/sway/rock/squash for the player, helpers and queue/leaver customers.
- **Sprite kit with vector fallback**: `pizzeria_art.gd` mirrors `farm_art.gd`
  (`use_art` flag, texture cache, centered/bottom-centered draw helpers) and loads the
  20 generated RGBA sprites in `games/pizzeria/assets/` (`TARGET_HEIGHT` documents every
  stem; prompts in `tools/art/assets.txt`). Sprites cover the player/helpers/customers
  (front/back), oven, pizza, prep table (+ rescaled vector sauce bowl), counter,
  cashier, ripe/growing tomato crops and purchase pads; every view falls back to its
  vector pass when a texture is missing or `PizzeriaArt.use_art = false`. Badges,
  demand bubbles, held pizza boxes, pad arrows/labels and station labels stay vector
  and draw above the sprites.
- **Win confetti**: plays on a fixed screen-space FX layer outside the world viewport.

Constants: 1080x1920 portrait layout, playfield `(112,440)-(968,1530)`, player speed
430 px/s, game tick 100 ms, queue cap 4, first customer after 4 ticks then every 8 ticks,
player serve every 4 ticks.

## 2. Economy layer (pure, deterministic)

`games/pizzeria/pizzeria_rules.gd`, `pizzeria_policy.gd`, `pizzeria_generator.gd` and
`pizzeria_validator.gd` mirror the Farm economy model with pizzeria terms and provide
the level economy for the movement prototype (goal, prices, kitchen upgrades, par). This
is the same level-generation contract as Farm: rules are a pure 100 ms tick state
machine, the policy is a greedy reference line that keeps one sauce batch in reserve, the
generator jitters the difficulty row per seed and accepts only policy-validated
candidates, and the validator replays `solution` to the winning `par_ticks`.

Rules state: `tick`, `money`, `earned`, `ovens`, `bake_timers[]`, `sauce`, `pass[]`,
`tray`, `kitchen_level`, `gardener_hired/timer`, `cashier_hired/timer` and stats
`pizzas_baked`, `pizzas_collected`, `pizzas_sold`, `ovens_bought`,
`sauce_batches_bought`. Actions: `collect(slot)`, `sell`, `buy_sauce`, `buy_oven`,
`upgrade_kitchen`, `hire_gardener`, `hire_cashier`. Tick order: actions -> ovens bake
(consume sauce, fill lowest free pass slot) -> gardener auto-collect + sauce restock ->
cashier auto-sell square -> tick++. Win on `earned >= goal_coins`; stuck when ovens exist
with no sauce / coins for a batch and nothing on the pass or tray, or no ovens and coins
below the first oven price. `oven_cost(base, n)` uses `TycoonMath.cost_growth` (exact
1.25 growth).

Data comes from `data/pizzeria/difficulty.json` (`max_difficulty: 6`,
`daily_difficulty: 4`, `practice_difficulty: 3` in the registry). Common constants:
`tick_ms 100`, `starting_money 30`, `starting_ovens 1`, `starting_sauce 10`,
`pizza_value 10`, `sauce_bag_size 10`, `sauce_bag_cost 8`, `sauce_restock_at 2`,
`tray_capacity 6`, `gardener_ticks 2`, `cashier_ticks 10`, growth 1.25, kitchen upgrade
bonuses +2/+2/+2.

| d | bake_ticks (s) | oven cap | max ovens (base -> total) | base oven cost | gardener | cashier | kitchen upgrades | goal coins | par window |
|---:|---:|---:|---|---:|---:|---:|---|---:|---|
| 1 | 50 (5.0) | 4 | 3 -> 7 | 25 | 35 | 50 | 40, 70 | 100 | 20-50 s |
| 2 | 45 (4.5) | 4 | 4 -> 8 | 25 | 45 | 60 | 50, 100 | 400 | 45-85 s |
| 3 | 40 (4.0) | 5 | 6 -> 10 | 26 | 55 | 75 | 80, 150 | 800 | 60-95 s |
| 4 | 35 (3.5) | 5 | 7 -> 11 | 28 | 65 | 85 | 100, 190 | 1700 | 85-125 s |
| 5 | 30 (3.0) | 5 | 8 -> 12 | 30 | 75 | 100 | 130, 240 | 3400 | 110-160 s |
| 6 | 25 (2.5) | 6 | 9 -> 13 | 32 | 85 | 120 | 160, 300 | 6000 | 135-200 s |

The 60-seed sweep produces valid levels on every difficulty (d1 par 24-45 s, d6 par
138-192 s), matching Farm's calibration.

## 3. Shared pieces extracted from Farm

- `scripts/world/joystick_view.gd` (`JoystickView`): floating virtual joystick, used by
  both games.
- `scripts/world/queue_flow.gd` (`QueueFlow`): tick-based customer spawn timer and serve
  cooldown, used by both controllers.
- `scripts/world/pad_zone.gd` (`PadZone`): edge-triggered pad entry tracking, used for
  all purchase pads in both games.
- `core/tycoon_math.gd` (`TycoonMath`): `cost_growth` 1.25 cost table math (Farm
  `chicken_cost` and Pizzeria `oven_cost` both delegate), plus `round5`/`round10`.

Rules/policy/generator/validator stay per game so each economy can diverge without
touching the other.

## 4. Files & verification

- `games/pizzeria/pizzeria_game.gd/.tscn`: controller and scene.
- `games/pizzeria/pizzeria_world_view.gd`: overscanned tiled kitchen floor, brick oven
  wall growing with kitchen level and reserved future bays, prep table with sauce bowl,
  pass boards, tomato garden, tricolore counter, pads and sprite swaps with vector
  fallback.
- `games/pizzeria/pizzeria_hud_view.gd`: fixed screen-space money / sauce / kitchen
  pills.
- `games/pizzeria/pizzeria_art.gd`: sprite loader/cache with `use_art` flag and draw
  helpers; `games/pizzeria/assets/` holds the 20 generated RGBA sprites and `.import`
  sidecars (names listed in `games/pizzeria/assets/README.md`).
- `games/pizzeria/pizzeria_oven_view.gd`, `pizzeria_pizza_view.gd`,
  `pizzeria_worker_view.gd` (chef/player + gardener/runner variants, directional
  facing), `pizzeria_customer_view.gd` (directional facing, pizza demand bubble + pizza
  box).
- `data/pizzeria/difficulty.json`; registry entry in `core/game_registry.gd`; `pizzeria`
  added to the rotation in `data/schedule.json`.
- `tests/test_pizzeria_generator.gd`: rules (bake timing, pass-full stall, sauce
  consumption, tray/kitchen caps, automation timers, costs, both stuck branches,
  invalid no-ops), determinism, invariants, validator negatives, 360-seed sweep,
  50-date daily sweep, locked seed. Locked seed: `pizzeria` 2026-12-28 ->
  `367762718`.
- `tests/smoke_pizzeria_game.tscn`: daily load/joystick + facing, camera follow and
  full-sprite visibility at playfield edges, tomatoes -> sauce, oven bake + pass +
  counter + queue, customer walk-pose reset on queue advance, OVEN/KITCHEN pads and
  reserved kitchen bay slots, all 20 sprite/import/loader assertions + `use_art = false`
  vector-fallback gameplay pass, gardener/runner/cashier automation, win + screen-space
  confetti + daily save, practice + difficulty menu.
- `tests/test_schedule.gd`: both games registered, daily rotation alternates, both
  locked seeds stable.

## 5. Out of scope (v1)

Multiple pizza types/recipes, bought ingredients (flour/cheese), burnt pizzas, table
service with tips, delivery riders, new audio infrastructure (placeholder SFX reused),
movement-level deterministic replay (the pure
economy layer generates par/solution exactly as in Farm).
