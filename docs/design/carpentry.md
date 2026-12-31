# Carpentry Tycoon

Status: movement prototype (joystick + regrowing timber plots + sawmill + timed
workbench crafting + delivery counter queue, daily + practice, headless smoke
tests). Game id `carpentry`, title `CARPENTRY TYCOON`. Builds on the shared
tycoon loop and introduces a **three-stage crafting chain**
(`logs -> planks -> furniture`) with **timed workbench crafting** and
**per-stage carry/stock** buffers.

## 1. Movement loop

- **Playfield**: fixed 1080x1920 portrait workshop, playable bounds
  `(112, 440)-(968, 1530)`, player speed 430 px/s, fixed 100 ms tick, start at
  `(420, 930)` between the timber grove and the workbench grid.
- **Timber plots**: `WorldView.PLOT_POSITIONS` has six plots (2x3 on the left
  side), all ripe at start. Walking over a ripe plot harvests `+1` log into the
  player's log carry up to `carry_cap() = level.carry_capacity + workshop_level *
  workshop_upgrade_carry` (base 4) and starts the plot's `regrow_ticks = 10`
  regrow timer; the plot view shows a sprout growing back with a progress bar
  under the stump and glows with a cut log when ripe. Harvesting is the only
  source of logs and plots are renewable, so the run never deadlocks on raw
  material.
- **Sawmill** (`SAWMILL_CENTER = (835, 550)`, radius 108): standing at the
  sawmill unloads carried logs into the log pile up to `log_capacity = 10`,
  picks planks from the plank rack into the planks carry up to `carry_cap()`,
  and saws one pile log into one rack plank per world tick while the player is
  there. The plank rack holds `plank_capacity() = level.plank_capacity +
  workshop_level * workshop_upgrade_planks` (base 6); overflow logs stay in
  hand and overflow planks stay on the rack. The world view draws the sawmill
  shed with a spinning saw blade, the log pile (log ends) and the plank rack
  (stacked planks).
- **Workbenches**: `WorldView.WORKBENCH_POSITIONS` is a 4x3 grid of 12 anchors;
  `max_workbenches_cap() = min(level.max_workbenches + workshop_level *
  workshop_upgrade_workbenches, 12)`, starting at `starting_workbenches = 1`.
  Walking within `WORKBENCH_RADIUS = 58` of a bench:
  - loads one carried plank into an idle bench (consuming one plank from
    `carry_planks`, starting the `craft_ticks` timer and showing a progress bar),
  - or picks finished furniture from a ready bench into the furniture carry up to
    `furniture_carry_cap() = level.furniture_carry + workshop_level *
    workshop_upgrade_carry` (base 2). Picking furniture frees the bench for the
    next plank on the following interaction.
  The workbench view draws the table, a board with sawdust while crafting, or a
  glowing finished chair with a check badge when ready.
- **Delivery counter** (`COUNTER_CENTER = (800, 1360)`, radius 112): walking
  over the counter drops carried furniture into `counter_stock` up to
  `counter_capacity() = level.counter_capacity + workshop_level *
  workshop_upgrade_counter` (base 4). Customers spawn from the right and queue
  in six slots (`QueueFlow`: first after 4 ticks, then every 8 ticks) up to
  `queue_cap() = min(level.queue_capacity, 6)` (base 4). Standing at the counter
  (or hiring the cashier) serves the front arrived customer one at a time,
  consuming one furniture and paying `furniture_value = 10` coins; player serve
  cooldown is `PLAYER_SERVE_TICKS = 4`, cashier cooldown is `cashier_ticks`.
  Served customers carry their chair out to the right.
- **Per-stage carry/stock** (HUD pill shows `L<logs> P<planks> F<furniture>` and
  a floating badge above the player shows the same):
  - `carry_logs` / `carry_planks` (base cap 4 each, `+1` per workshop tier);
  - `carry_furniture` (base cap 2, `+1` per workshop tier);
  - `log_pile` (10), `plank_rack` (6, `+2` per tier), `counter_stock` (4, `+2`
    per tier); workbench states hold one ready furniture each.
- **In-world purchase pads** (edge triggered through `PadZone`, one purchase per
  entry; hidden pads ignore foot traffic):
  - `WORKBENCH` at `(625, 700)` buys the next workbench for
    `workbench_costs[workbenches]` while below `max_workbenches_cap()`; a new
    workbench view pops in at the next grid anchor.
  - `WORKSHOP` at `(410 + workshop_level * 88, 624)` buys the next workshop tier
    for `workshop_upgrade_costs[workshop_level]`: `+1` max workbenches, `+2`
    plank rack, `+2` counter capacity, `+1` log/plank carry, `+1` furniture
    carry, and a new facade bay at the pad footprint (the pad moves to the next
    bay; hidden when fully upgraded).
  - `LOGGER` at `(230, 1380)` (`logger_cost`) hires the logger: roams ripe plots
    carrying up to 4 logs to the sawmill log pile.
  - `SAWYER` at `(942, 748)` (`round5(logger_cost * 1.2)`) hires the sawyer:
    stands at the sawmill and converts one pile log into one rack plank every
    `sawyer_ticks`.
  - `RUNNER` at `(585, 1260)` (`round5(logger_cost * 1.4)`) hires the runner:
    carries up to 2 finished furniture from ready workbenches to the counter,
    waiting with its load if the counter is full.
  - `CASHIER` at `(590, 1390)` (`cashier_cost`) hires the cashier: stands behind
    the delivery counter and serves the queue every `cashier_ticks`.
- **Daily badge stats** saved on daily win: `time_ms`, `goal_coins`,
  `workshop_level`, `workbenches`, `logs_harvested`, `planks_sawn`,
  `furniture_crafted`, `furniture_delivered`, `furniture_sold`,
  `workbenches_bought`.
- **Deadlock handling**: `_is_stuck()` mirrors the pure rules deadlock (no
  workbenches and not enough coins for the first one), the hint explains how to
  restart and the shared `StuckOverlay` offers TRY AGAIN / BACK TO HOME.

### Camera reveal, reserved footprints and art

- **Camera reveal**: the playfield renders through a 952x1180 `SubViewport` with
  a smoothed 1.5x `Camera2D` following the player inside the playfield limits
  `x 64..1016`, `y 358..1592` so the full carpenter sprite stays visible at the
  edges. The backdrop frame, HUD pills, stat labels and joystick stay fixed on
  the screen while world station labels, purchase-pad labels, carry badge and
  floating text live in the viewport and move with the camera.
- **Reserved expansion slots**: unbuilt workshop facade tiers are drawn as
  translucent outlined bay footprints with a `+` marker and `WORKSHOP n` label
  on the right of the facade; they disappear when the tier is bought. Unbuilt
  workbench slots unlocked by the workshop tier are drawn as outlined footprints
  with a `+` marker and `BENCH n` label until built. The world view exposes
  `reserved_workshop_bay_count()` and `reserved_workbench_slot_count()`.
- **Fixed HUD pills**: `carpentry_hud_view.gd` draws the money / carry /
  workshop pills on the UI `CanvasLayer` (same pattern as `farm_hud_view.gd`),
  behind the HUD value labels.
- **Sprite kit with vector fallback**: `carpentry_art.gd` is a static
  texture loader/cache (`use_art` flag, `texture`, `clear_cache`,
  `draw_centered`, `draw_bottom_centered`) reading
  `res://games/carpentry/assets/<name>.png`. Every view keeps its vector
  drawing and only switches to a sprite when the texture exists. The 16 base
  sprites and 6 hue-shifted helper recolours are committed under
  `games/carpentry/assets/` (twin of the `tools/art/assets.txt` Carpentry
  section, documented in `docs/design/art-pipeline.md`); set
  `CarpentryArt.use_art = false` to force the vector pass.
- **Directional facing + walk cycle**: the player, logger/runner helpers and
  queue/leaving customers track `facing` (`front`/`back`): moving up shows the
  back, moving down shows the front, horizontal movement keeps the current
  facing. Sprites use `_back` / `_front` keys when present; vector fallback
  stays. Walking applies a procedural stride bob, sway, rock and squash,
  resetting cleanly on arrival.
- **Win confetti**: spawns on a fixed screen-space layer outside the playfield
  viewport (`screen_fx_layer`) so it covers the full frame and is not zoomed by
  the world camera.

## 2. Economy layer (pure, deterministic)

`games/carpentry/carpentry_rules.gd`, `carpentry_policy.gd`,
`carpentry_generator.gd` and `carpentry_validator.gd` follow the shared economy
contract. State terms: `plots` with `plot_timers[]` (ripe at 0, regrow timer),
`logs` (log pile) and `planks` (plank rack) with their capacities,
`workbenches` with `craft_timers[]` and `crafted[]` (finished furniture waiting),
`counter` (delivered furniture stock), `workshop_level`, and helper
`logger_hired/timer`, `sawyer_hired/timer`, `runner_hired/timer`,
`cashier_hired/timer`. Actions: `harvest` (first ripe plot, respects log
capacity), `saw` (log -> plank up to plank rack capacity), `craft` (consume one
plank, start the first free workbench timer), `deliver` (crafted -> counter up
to capacity), `serve` (sell all counter stock for `furniture_value` each),
`buy_workbench`, `upgrade_workshop`, `hire_logger`, `hire_sawyer`,
`hire_runner`, `hire_cashier`. Effective caps: `max_workbenches`,
`plank_capacity`, `counter_capacity`, `carry_capacity`;
`workbench_cost(base, n)` uses `TycoonMath.cost_growth` (1.25 growth), sawyer
and runner prices derive from the logger price with `TycoonMath.round5`.
Win on `earned >= goal_coins`; stuck when workbenches exist with no timber plots
and an empty pipeline, or when no workbench exists and the first one is
unaffordable (and nothing is on the counter/crafted). Step order: player
actions -> plots regrow -> workbench timers finish crafting -> logger harvests
-> sawyer saws -> runner delivers -> cashier serves -> tick++. The greedy policy
runs in fixed priority order (serve -> deliver -> craft -> saw -> harvest ->
upgrade workshop when workbench cap full -> buy workbenches -> hire logger,
sawyer, runner, cashier).

`data/carpentry/difficulty.json`: `max_difficulty 6`, `daily_difficulty 4`,
registry `practice_difficulty 3`. Common constants: `starting_money 30`,
`starting_workbenches 1`, `starting_logs 6`, `furniture_value 10`,
`timber_plots 6`, `regrow_ticks 10`, `log_capacity 10`, `plank_capacity 6`,
`counter_capacity 4`, `queue_capacity 4`, `carry_capacity 4`,
`furniture_carry 2`, `logger_ticks 2`, `sawyer_ticks 2`, `runner_ticks 2`,
`cashier_ticks 10`, growth 1.25, workshop upgrade bonuses `+1` workbench cap /
`+2` plank rack / `+2` counter / `+1` carry.

| d | craft_ticks (s) | max workbenches (base -> total) | base workbench cost | logger | cashier | workshop upgrades | goal coins | par window |
|---:|---:|---|---:|---:|---:|---|---:|---|
| 1 | 45 (4.5) | 3 -> 5 | 25 | 35 | 50 | 40, 70 | 100 | 20-65 s |
| 2 | 42 (4.2) | 4 -> 6 | 25 | 45 | 60 | 50, 100 | 400 | 40-105 s |
| 3 | 39 (3.9) | 6 -> 8 | 26 | 55 | 75 | 80, 150 | 800 | 55-125 s |
| 4 | 36 (3.6) | 7 -> 9 | 28 | 65 | 85 | 100, 190 | 1700 | 80-155 s |
| 5 | 32 (3.2) | 8 -> 10 | 30 | 75 | 100 | 130, 240 | 3400 | 105-190 s |
| 6 | 28 (2.8) | 9 -> 11 | 32 | 85 | 120 | 160, 300 | 6000 | 140-240 s |

## 3. Files & verification

- `games/carpentry/carpentry_game.gd/.tscn`: movement controller, virtual
  joystick, `PadZone` purchase pads, `QueueFlow` customer cadence, fixed 100 ms
  tick, three-stage interactions, helpers, win overlay/save/streak/practice/menu.
- `games/carpentry/carpentry_world_view.gd`: warm plank floor with overscan,
  timber workshop facade with built and reserved upgrade bays, sawmill with log
  pile and plank rack, reserved workbench footprints, delivery counter with
  furniture stock and queue lane markers, and purchase pads.
- `games/carpentry/carpentry_hud_view.gd`: fixed screen-space HUD stat pills;
  `carpentry_art.gd`: sprite loader/cache with `use_art` and vector fallback.
- `games/carpentry/carpentry_plot_view.gd` (stump, sapling regrow progress and
  ready log), `carpentry_workbench_view.gd` (idle/crafting progress/ready chair),
  `carpentry_worker_view.gd` (player, logger, sawyer, runner variants + carried
  logs/planks/furniture + front/back facing) and `carpentry_customer_view.gd`
  (chair demand bubble + front/back facing).
- `games/carpentry/assets/`: generated RGBA sprites (PNG + Godot `.import`
  sidecars), including the derived logger/sawyer/runner recolours;
  `tools/art/assets.txt` holds their prompts and `docs/design/art-pipeline.md`
  records generation sizes and pipeline notes.
- `data/carpentry/difficulty.json`; registry entry `CARPENTRY TYCOON`; the
  10-game rotation segment from 2027-01-01 already includes `carpentry` in
  `data/schedule.json` (slot 8, `carpentry` day 2027-01-09).
- `tests/test_carpentry_generator.gd`: rules/policy/generator/validator suite
  (859 checks, 360-seed sweep, 50-date daily sweep). Locked seed: `carpentry`
  2026-12-28 -> `1435882696`.
- `tests/smoke_carpentry_game.tscn`: daily load + joystick, logs -> planks ->
  timed workbench crafting -> counter queue, per-stage carry/stock limits and
  regrow, WORKBENCH/WORKSHOP pads and bonuses, logger/sawyer/runner/cashier
  helpers, stuck overlay, win + daily save, practice + menu.

## 4. Out of scope (v1)

Multiple furniture recipes/prices, order types beyond chairs, furniture quality
or fail/burn states, dynamic map growth (fixed workshop floor with facade bays),
XP/progression, new audio infrastructure (placeholder SFX reused). AI bitmap art
is generated and wired behind `carpentry_art.gd`; missing textures keep the
vector 2.5D fallback.
