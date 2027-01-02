# Lumber Tycoon

Status: movement prototype (joystick + flowing river log catching + optional
DAM pond + timed circular saws + yard plank stack + chair/table furniture workshops + people shop counter
+ truck dock queue + machine automations + guided step-by-step objectives,
daily + practice, headless smoke tests). Game id `lumber`, title `LUMBER
TYCOON`. Inspired by mobile lumber-sawmill ads and one-worker carry-stack
factory games.

The defining UX is **guided focus**:

- **One objective at a time**: a fixed step card shows the current objective
  with a step number (`STEP 1/9`), live progress text and a progress bar;
  completed steps advance the card with a flash + slide-in animation.
- **Camera frames the next step**: while a guided objective is active the
  camera moves to a weighted midpoint between the player and the current
  target and zooms out slightly when the target is far, so the player and
  the next station/pad fit on screen together.
- **World target marker**: a pulsing gold ring, bouncing arrow and animated
  dashed route line connect the player to the current target station/pad.
  The dashed route line is hidden whenever the current stage is already
  automated by a bought machine (the card adds `· AUTO` and the camera returns
  to player follow).
- **MAX feedback**: when the player carries a full stack of logs or planks,
  or the conveyor holds its cap of 4 logs, the carried count appends `MAX`
  and switches to orange (`#ff9f43`) in both the floating carry label and HUD.

## 1. Movement loop

- **Isometric board**: `lumber_iso.gd` projects logical `(u, v)` coordinates
  to screen space with 2:1 half-tile `(48, 24)` around center `(540, 960)`:
  moving `+u` goes down-right and `+v` goes down-left. The dirt board, tile
  grid, diagonal upper river chute, waterfall, upper-channel logs, pedestrian
  plaza, truck road, station tiles, pads and both queue lines use the same
  projection. Player movement/collision stays in screen coordinates, so
  gameplay rules are unchanged.
- **Playfield**: fixed 1080x1920 portrait forest mill floor, playable bounds
  `(112, 440)-(968, 1530)`, player speed 430 px/s, fixed 100 ms tick, start at
  `(540, 1110)` between the sawmill, workshop and shops.
- **Flowing river** (`RIVER_LOG_START = (530, 485)` to `RIVER_LOG_END = (22, 739)`,
  `RIVER_CENTER = (276, 612)`): logs float down the diagonal 2:1 isometric
  river every `river_ticks = 2`; each log stays catchable for
  `river_window_ticks = 16` ticks (up to ~8 concurrent logs) and is lost if it
  flows past. Walk near a passing log (within `CATCH_RADIUS = 84 px`) to catch
  it into the log carry (base cap `carry_capacity = 4`, `+1` per yard tier)
  with a 2-tick catch cooldown. `lumber_river_flow.gd` draws the moving
  whitewater streaks and every active catchable log along the current.
- **Dam upgrade (optional pond)** (`DAM` pad at `(396, 600)` on the river
  bank): buying the dam for `dam_cost` blocks the river and creates a pond at
  `POND_CENTER = (252, 624)` (radius 112) that retains incoming logs up to
  `pond_capacity = 10` instead of letting them expire; any logs currently in
  the river are transferred into the pond. Standing in the dam pond picks one
  log with the same carry cap/cooldown and the conveyor scoops from the pond
  as well.
- **Sawmill** (`SAWMILL_CENTER = (540, 792)`, radius 112): walking to the
  sawmill drops carried logs into the intake up to `log_capacity = 10` and
  starts one free saw per tick while intake logs remain. Each saw runs a
  `saw_ticks` timer; when it finishes, one plank is added to the yard stack
  (up to `plank_capacity = 6`, `+2` per yard tier). If the stack is full a
  finished saw holds at `-1` and the stack shows a red overflow warning until
  room appears.
- **Yard stack** (`STACK_CENTER = (828, 936)`, radius 104): the tall plank
  tower is drawn one bundle per stored plank. Standing at the stack picks one
  plank into the plank carry (base cap `plank_carry = 4`, `+1` per yard tier)
  with the same pickup cooldown.
- **Furniture workshop** (`CHAIR_BENCH_POS = (156, 1080)`,
  `TABLE_BENCH_POS = (300, 1152)`, radius 62 each): carrying planks to the
  **CHAIR BENCH** loads 1 plank and starts a `chair_ticks` timer; carrying 2
  planks to the **TABLE BENCH** starts a `table_ticks` timer. Finished chairs
  move into the shop stock (`chair_capacity = 4`, `+1` per yard tier) and
  finished tables into the dock stock (`table_capacity = 4`, `+2` per yard
  tier); a finished piece whose stock is full waits on its bench (`-1`).
- **People shop counter** (`SHOP_COUNTER_CENTER = (252, 1296)`, radius 110):
  customers queue in four diagonal slots on the isometric left plaza (first
  after 3 ticks, then every 6 ticks, cap `min(queue_capacity, 4)`). Serving a
  customer consumes 1 chair and pays `chair_value = 12` coins; the customer
  leaves carrying a chair.
- **Truck dock** (`DOCK_CENTER = (756, 1313)`, radius 112): trucks queue along
  the diagonal bottom-right road (first after 6 ticks, then every 10 ticks,
  cap `min(queue_capacity, 4)`). Serving a truck consumes 1 table and pays
  `table_value = 30` coins; the truck drives off loaded with a table stack.
- **Purchase pads next to the action they upgrade** (edge-triggered through
  `PadZone`, one purchase per entry, hidden pads ignore foot traffic):
  - `CONVEYOR` at `(204, 816)` near the river/sawmill belt: buys the log
    conveyor machine (`conveyor_cost`) that scoops up to 4 logs from the river
    (or dam pond) and carries them along a visible belt to the sawmill intake
    every `conveyor_ticks`.
  - `DAM` at `(396, 600)` on the river bank: buys the wooden dam wall
    (`dam_cost`) that turns the lower river into the retention pond.
  - `SAW` at `(348, 816)` by the sawmill: buys the next circular saw for
    `saw_costs[saws]` while below `max_saws_cap()`.
  - `FEEDER` at `(732, 792)` by the sawmill: buys the saw auto-feeder robot arm
    (`feeder_cost`, 1.2x conveyor rounded to 5) that starts free saws from
    intake every `feeder_ticks`.
  - `YARD` at `(924, 1080)` by the stack yard bays: buys the next yard
    expansion for `yard_upgrade_costs[yard_level]`: `+1` saw cap, `+2` stack,
    `+1` chair capacity, `+2` table capacity, `+1` log carry, `+1` plank carry
    and a built annex bay.
  - `CRAFTBOT` at `(444, 1176)` by the workshop: buys the workshop robot arm
    (`craftbot_cost`, 1.4x conveyor rounded to 5) that loads both benches from
    the stack every `craftbot_ticks`, alternating chair/table so both channels
    are fed.
  - `SERVER` at `(444, 1320)` by the shop counter: buys the shop server robot
    (`server_cost`, 1.2x loader rounded to 5) that serves people every
    `server_ticks`.
  - `LOADER` at `(924, 1296)` by the truck dock: buys the dock loader crane
    (`loader_cost`) that serves trucks every `loader_ticks`.
- **Daily badge stats** saved on daily win: `time_ms`, `goal_coins`,
  `yard_level`, `saws`, `logs_gathered`, `planks_cut`, `chairs_made`,
  `tables_made`, `chairs_sold`, `tables_sold`, `saws_bought`,
  `machines_bought`.
- **Deadlock handling**: `_is_stuck()` mirrors the pure rules deadlock (no
  saws and not enough coins for the first saw with nothing left to craft or
  sell), and the shared `StuckOverlay` offers TRY AGAIN / BACK TO HOME.

### Guided steps (one at a time)

`lumber_game.gd` tracks `guide_index` (0..9) and `_guide_info()`:
1. Catch logs from the flowing RIVER (`logs_gathered >= 1`) — target follows
   the closest passing log (or the dam pond once built)
2. Carry the logs to the SAWMILL (`logs_deposited >= 1`)
3. Cut a PLANK at the SAWMILL (`planks_cut >= 1`, live saw progress)
4. Pick planks from the YARD STACK (`planks_picked >= 1` or craftbot bought)
5. Craft a CHAIR at the CHAIR BENCH (`chairs_made >= 1`; dynamic substep
   points at the stack/sawmill while planks are still needed)
6. Serve a chair at the SHOP COUNTER (`chairs_sold >= 1`)
7. Craft a TABLE at the TABLE BENCH (`tables_made >= 1`; needs 2 planks,
   dynamic substep as above)
8. Serve a table at the TRUCK DOCK (`tables_sold >= 1`)
9. Buy a CONVEYOR at the river bank pad (`conveyor_bought`); while unaffordable the
   card shows coins saved and points the camera/marker at the recommended
   production/sale loop, switching to the pad only once `money >= cost`.
10. Free play: reach `goal_coins` (live earned progress; target follows the
    recommended next station from the current carry/stock state)

Steps advance monotonically in `_sync_labels()`; each advance plays the unlock
chime, flashes the card and slides it in. Automated stages (`conveyor`,
`feeder`, `craftbot`, `server`, `loader`) hide the dashed route line and show
`· AUTO` on the card until the step completes. The world marker lives in a
separate `lumber_guide_marker.gd` layer so the world view does not redraw
every frame.

### Camera reveal and art

- **Camera reveal**: the playfield renders through a 952x1180 `SubViewport`
  with a smoothed camera at 1.5x following the player inside limits
  `x 64..1016`, `y 358..1592`. The backdrop frame, HUD pills, stat labels,
  guide card and joystick stay fixed on screen while world station labels,
  purchase-pad labels, carry badge, guide marker and floating text live in the
  viewport and move with the camera.
- **Guided camera**: `_update_camera(delta)` frames `player_pos.lerp(target,
  0.36)` when the route is visible and the target is more than 220 px away,
  easing zoom toward `1.5 * 320 / distance` clamped to `1.15..1.5`. When the
  route is hidden by an automation, the camera returns to player follow.
- **Isometric vector 2.5D art + optional sprite kit**: `lumber_iso.gd` provides
  the isometric projection used by `lumber_world_view.gd`, which paints the
  diamond dirt board and iso tile grid, forest grass/pines, diagonal river
  channel (and dam pond when bought), isometric plaza and truck road, sawmill with per-saw blades,
  tall plank stack with overflow triangle, workshop platform with chair and
  table benches (progress bars/ready badges), people shop counter with awning,
  truck dock, yard bays and blue purchase pads.
  `lumber_river_flow.gd` animates rapids, teetering/falling logs, splashes and
  bobbing pond logs; `lumber_machine_view.gd` draws moving belt cleats/riding
  logs, robot arms for feeder/craftbot/loader/server and their status lamps;
  `lumber_customer_view.gd` draws people with chair demand bubbles;
  `lumber_truck_view.gd` draws trucks with table demand bubbles;
  `lumber_worker_view.gd` draws the player/hand with carried stacks.
  `lumber_art.gd` loads ComfyUI sprites from `games/lumber/assets/` (2:1
  grid-aligned sawmill, 2x2-tile workshop and shop buildings, yard bay,
  plank stack, log, chair, table, robot arm, worker front/back, customers,
  truck and optional dam) with the vector pass as automatic fallback when
  `use_art` is false or a texture is missing.

## 2. Economy layer (pure, deterministic)

`games/lumber/lumber_rules.gd`, `lumber_policy.gd`, `lumber_generator.gd` and
`lumber_validator.gd` follow the shared economy contract. State terms: `river_logs`
(active catchable log timers), `river_timer`, `pond`, `dam_bought`, `logs`
(sawmill intake), `planks` (yard stack), `chairs` (shop
stock), `tables` (dock stock), `saws` with `saw_timers[]` (`0` idle, `>0`
cutting, `-1` finished plank held because the stack is full), `chair_timer`
and `table_timer` (`0` idle, `>0` crafting, `-1` finished piece held because
its stock is full), `yard_level`, and machine flags/timers
`conveyor_*`, `feeder_*`, `craftbot_*` (including `craftbot_prefer_table` for
chair/table alternation), `loader_*`, `server_*`. Actions: `gather` (catch the
oldest active river log into intake up to `log_capacity`, or take from the dam
pond when built), `buy_dam`, `cut` (intake log -> free saw timer),
`craft_chair` (1 plank -> chair bench timer), `craft_table` (2 planks -> table
bench timer), `serve_shop` (sell all chairs for `chair_value`), `serve_dock`
(sell all tables for `table_value`), `buy_saw`, `upgrade_yard`,
`buy_conveyor`, `buy_feeder`, `buy_craftbot`, `buy_loader`, `buy_server`.
Effective caps: `max_saws`, `plank_capacity`, `chair_capacity`,
`table_capacity`, `carry_capacity`, `plank_carry_capacity`. `saw_cost(base,
n)` uses `TycoonMath.cost_growth` (1.25 growth); feeder/craftbot derive from
the conveyor cost with `TycoonMath.round5` (1.2x, 1.4x); server derives from
the loader cost with `round5` (1.2x). Win on `earned >= goal_coins`; stuck
only when no saw exists and the first one is unaffordable with nothing left to
craft or sell. Step order: player actions -> river inflow -> saw timers
finish and deposit -> chair/table bench timers finish and deposit -> conveyor
-> feeder -> craftbot -> loader -> server -> tick++. The greedy policy runs in
fixed priority order (serve both shops -> craft table/chair -> cut -> gather
-> upgrade yard when saw cap full -> buy saws -> buy conveyor, feeder,
craftbot, server, loader).

`data/lumber/difficulty.json`: `max_difficulty 6`, `daily_difficulty 4`,
registry `practice_difficulty 3`. Common constants: `starting_money 30`,
`starting_saws 1`, `starting_logs 6`, `chair_value 12`,
`table_value 30`, `pond_capacity 10`, `river_ticks 2`, `river_window_ticks 16`,
`log_capacity 10`,
`plank_capacity 6`, `chair_capacity 4`, `table_capacity 4`, `queue_capacity 4`,
`carry_capacity 4`, `plank_carry 4`, `conveyor_ticks 2`, `feeder_ticks 2`,
`craftbot_ticks 2`, `loader_ticks 10`, `server_ticks 8`, growth 1.25, yard
upgrade bonuses `+1` saw cap / `+2` stack / `+1` chair capacity / `+2` table
capacity / `+1` log carry / `+1` plank carry.

| d | saw_ticks | chair_ticks | table_ticks | max saws (base -> total) | base saw cost | conveyor | loader | dam | yard upgrades | goal coins | par window |
|---:|---:|---:|---:|---|---:|---:|---:|---|---:|---|
| 1 | 45 | 10 | 20 | 3 -> 5 | 25 | 35 | 50 | 90 | 40, 70 | 150 | 15-50 s |
| 2 | 42 | 9 | 18 | 4 -> 6 | 25 | 45 | 60 | 140 | 50, 100 | 600 | 35-80 s |
| 3 | 39 | 8 | 16 | 6 -> 8 | 26 | 55 | 75 | 200 | 80, 150 | 1200 | 50-105 s |
| 4 | 36 | 7 | 14 | 7 -> 9 | 28 | 65 | 85 | 280 | 100, 190 | 2500 | 75-150 s |
| 5 | 32 | 6 | 12 | 8 -> 10 | 30 | 75 | 100 | 380 | 130, 240 | 5000 | 110-210 s |
| 6 | 28 | 5 | 10 | 9 -> 11 | 32 | 85 | 120 | 500 | 160, 300 | 9000 | 150-280 s |

## 3. Files & verification

- `games/lumber/lumber_game.gd/.tscn`: movement controller, virtual joystick,
  `PadZone` purchase pads, `QueueFlow` truck + customer cadences, fixed 100 ms
  tick, river/saw/bench/machine/shop chain, guided objectives + camera
  framing, MAX feedback, win overlay/save/streak/practice/menu.
- `games/lumber/lumber_iso.gd`: isometric projection helper (`iso(u, v)`,
  tile/rect polygons) shared by world, river, machine and game layout.
- `games/lumber/lumber_world_view.gd`: isometric dirt board and tile grid,
  diagonal river/waterfall backdrop, yard bays, sawmill, plank stack, workshop
  with two benches, people shop counter, truck dock and road queue markers,
  purchase pads.
- `games/lumber/lumber_river_flow.gd`: animated whitewater streaks, active
  catchable river logs along the current, and bobbing pond stock logs when the
  dam retains them.
- `games/lumber/lumber_machine_view.gd`: conveyor belt with riding logs, robot
  arms for feeder/craftbot/loader/server and status lamps.
- `games/lumber/lumber_customer_view.gd`, `lumber_truck_view.gd`: people and
  truck queue views with chair/table demand bubbles.
- `games/lumber/lumber_hud_view.gd`, `lumber_guide_view.gd`,
  `lumber_guide_marker.gd`, `lumber_worker_view.gd`, `lumber_art.gd`.
- `data/lumber/difficulty.json`; registry entry `LUMBER TYCOON`; an
  eleven-game rotation segment from 2027-01-14 in `data/schedule.json` adds
  `lumber` to the daily cycle (first lumber daily: 2027-01-15).
- `tests/test_lumber_generator.gd`: rules/policy/generator/validator suite
  (332 checks, 360-seed sweep, 50-date daily sweep). Locked seed: `lumber`
  2026-12-28 -> `1994730455`.
- `tests/smoke_lumber_game.tscn`: daily load + guided card, joystick +
  guided camera framing, full guided chair/table/two-channel chain, conveyor
  affordability guidance, MAX indicators, pads/caps/yard upgrade, machine
  automations + automated route hiding, stuck overlay, win + daily save,
  practice + menu.

## 4. Out of scope (v2)

Additional furniture recipes beyond chairs/tables, per-item prices or order
sizes, burn/fail production states, dynamic map growth, XP/progression, and
new audio infrastructure (placeholder SFX reused). The ComfyUI sprite batch is
optional art layered over the vector 2.5D pass.
