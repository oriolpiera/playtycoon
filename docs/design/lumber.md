# Lumber Tycoon

Status: movement prototype (joystick + river log pond + timed circular saws +
yard plank stack + truck dock queue + guided step-by-step objectives, daily +
practice, headless smoke tests). Game id `lumber`, title `LUMBER TYCOON`.
Inspired by mobile lumber-sawmill ads (logs down a river flume, saw blades
cutting planks, a tall plank stack with an overflow warning, buy pads, trucks
and helper workers) and by one-worker carry-stack factory games.

The defining UX is **guided focus**:

- **One objective at a time**: a fixed step card shows the current objective
  with a step number (`STEP 1/7`), live progress text and a progress bar;
  completed steps advance the card with a flash + slide-in animation.
- **Camera frames the next step**: while a guided objective is active the
  camera moves to a weighted midpoint between the player and the current
  target and zooms out slightly when the target is far, so the player and
  the next station fit on screen together. In free play (after step 7) it
  keeps framing the recommended next station from the carry/stock state and
  returns to the close 1.5x follow camera whenever the player is already near
  that target.
- **World target marker**: a pulsing gold ring, bouncing arrow and animated
  dashed route line connect the player to the current target station/pad.

## 1. Movement loop

- **Playfield**: fixed 1080x1920 portrait forest-sawmill floor, playable bounds
  `(112, 440)-(968, 1530)`, player speed 430 px/s, fixed 100 ms tick, start at
  `(540, 1060)` between the sawmill and the truck dock.
- **River pond** (`POND_CENTER = (260, 620)`, radius 112): logs float in the
  river pond. The river current adds one log every `river_ticks = 2` up to
  `pond_capacity = 10` (starting pond stock 6). Standing in the pond picks one
  log into the log carry (base cap `carry_capacity = 4`, `+1` per yard tier)
  with a short 2-tick pickup cooldown.
- **Sawmill** (`SAWMILL_CENTER = (565, 790)`, radius 112): walking to the
  sawmill drops carried logs into the intake up to `log_capacity = 10` and
  starts one free saw per tick while intake logs remain. Each saw runs a
  `saw_ticks` timer; when it finishes, one plank is added to the yard stack
  (up to `plank_capacity = 6`, `+2` per yard tier). If the stack is full a
  finished saw holds at `-1` and the stack shows a red overflow warning until
  room appears.
- **Yard stack** (`STACK_CENTER = (822, 955)`, radius 104): the tall plank
  tower is drawn one bundle per stored plank. Standing at the stack picks one
  plank into the plank carry (base cap `plank_carry = 2`, `+1` per yard tier)
  with the same pickup cooldown.
- **Truck dock** (`DOCK_CENTER = (758, 1320)`, radius 116): walking to the dock
  drops carried planks into `dock_stock` up to `dock_capacity = 4` (`+2` per
  yard tier). Trucks spawn on the bottom road every 8 ticks (first after 4),
  drive into six queue slot markers up to `queue_cap = min(4, slots)`, and are
  served one at a time from dock stock while the player is at the dock
  (`PLAYER_SERVE_TICKS = 4`) or by the dispatcher. Serving a truck pays
  `plank_value = 10` coins and the truck drives away with a plank stack.
- **In-world purchase pads** (edge-triggered through `PadZone`, one purchase
  per entry, hidden pads ignore foot traffic):
  - `SAW` at `(420, 1010)` buys the next circular saw for
    `saw_costs[saws]` while below `max_saws_cap()`; saw machines appear in the
    sawmill with progress bars.
  - `YARD` at `(170 + yard_level * 92, 1080)` buys the next yard expansion for
    `yard_upgrade_costs[yard_level]`: `+1` saw cap, `+2` stack capacity, `+2`
    dock capacity, `+1` log carry, `+1` plank carry, and a built annex bay at
    the reserved slot footprint.
  - `GATHERER` at `(170, 1270)` hires the pond worker: roams the pond, carries
    up to 4 logs and drops them at the sawmill intake.
  - `SAWYER` at `(910, 752)` hires the saw operator: stands at the sawmill and
    starts a free saw from intake every `sawyer_ticks`.
  - `FORKLIFT` at `(520, 1170)` hires the yard worker: carries up to 2 planks
    from the stack to the dock.
  - `DISPATCHER` at `(430, 1380)` hires the dock dispatcher: serves arrived
    trucks every `dispatcher_ticks`.
- **Daily badge stats** saved on daily win: `time_ms`, `goal_coins`,
  `yard_level`, `saws`, `logs_gathered`, `planks_cut`, `planks_hauled`,
  `planks_sold`, `saws_bought`.
- **Deadlock handling**: `_is_stuck()` mirrors the pure rules deadlock (no
  saws and not enough coins for the first saw, with nothing left to haul or
  sell), and the shared `StuckOverlay` offers TRY AGAIN / BACK TO HOME.

### Guided steps (one at a time)

`lumber_game.gd` tracks `guide_index` (0..7) and `_guide_info()`:
1. Gather logs from the river POND (`logs_gathered >= 1`)
2. Carry the logs to the SAWMILL (`logs_deposited >= 1`)
3. Cut a PLANK at the SAWMILL (`planks_cut >= 1`, with live saw progress)
4. Pick planks from the YARD STACK (`planks_picked >= 1`)
5. Load the planks at the TRUCK DOCK (`planks_loaded >= 1`)
6. Serve a waiting truck at the DOCK (`planks_sold >= 1`)
7. Buy a second SAW at the SAW pad (`saws > starting_saws`): if the second
   saw is not affordable yet (for example at high difficulty after one
   sale), the card, camera and marker stay on the production/sale loop and
   show coins saved toward the saw; once affordable the target switches to
   the SAW pad.
8. Free play: reach `goal_coins` (live earned progress; target follows the
   recommended next station from the current carry/stock state)

Steps advance monotonically in `_sync_labels()`; each advance plays the unlock
chime, flashes the card and slides it in. The world marker lives in a separate
`lumber_guide_marker.gd` layer so the world view does not redraw every frame.

### Camera reveal and art

- **Camera reveal**: the playfield renders through a 952x1180 `SubViewport`
  with a smoothed camera at 1.5x following the player inside limits
  `x 64..1016`, `y 358..1592`. The backdrop frame, HUD pills, stat labels,
  guide card and joystick stay fixed on screen while world station labels,
  purchase-pad labels, carry badge, guide marker and floating text live in the
  viewport and move with the camera.
- **Guided camera**: `_update_camera(delta)` frames `player_pos.lerp(target,
  0.36)` when the target is more than 220 px away, and eases zoom down toward
  `1.5 * 320 / distance` clamped to `1.15..1.5`, so the next objective and the
  player are visible together. Near a target (or when the target is close) it
  eases back to the normal 1.5x follow camera.
- **Vector 2.5D art**: `lumber_world_view.gd` paints the forest floor, flume,
  river waves and floating logs, yard bays (reserved outlines and built
  annexes), sawmill shed with per-saw blades and progress bars, tall plank
  stack with overflow triangle, truck dock, road with lane dashes and blue
  purchase pads. `lumber_worker_view.gd` draws the player and helper variants
  with tall carried log/plank stacks above their heads;
  `lumber_truck_view.gd` draws trucks with a plank demand bubble; no bitmap
  sprite kit is required (the vector pass is the shipped art).

## 2. Economy layer (pure, deterministic)

`games/lumber/lumber_rules.gd`, `lumber_policy.gd`, `lumber_generator.gd` and
`lumber_validator.gd` follow the shared economy contract. State terms: `pond`
(river pond logs), `river_timer`, `logs` (sawmill intake), `planks` (yard
stack), `dock` (loaded dock stock), `saws` with `saw_timers[]` (`0` idle, `>0`
cutting, `-1` finished plank held because the stack is full), `yard_level`,
and helpers `gatherer_hired/timer`, `sawyer_hired/timer`,
`forklift_hired/timer`, `dispatcher_hired/timer`. Actions: `gather` (pond ->
intake up to `log_capacity`), `cut` (intake log -> free saw timer), `haul`
(stack -> dock up to `dock_capacity`), `serve` (sell all dock stock for
`plank_value` each), `buy_saw`, `upgrade_yard`, `hire_gatherer`,
`hire_sawyer`, `hire_forklift`, `hire_dispatcher`. Effective caps:
`max_saws`, `plank_capacity`, `dock_capacity`, `carry_capacity`,
`plank_carry_capacity`. `saw_cost(base, n)` uses `TycoonMath.cost_growth`
(1.25 growth); sawyer and forklift prices derive from the gatherer price with
`TycoonMath.round5` (1.2x, 1.4x). Win on `earned >= goal_coins`; stuck only
when no saw exists and the first one is unaffordable with nothing left to
haul/sell. Step order: player actions -> river inflow -> saw timers finish
and deposit -> gatherer -> sawyer -> forklift -> dispatcher -> tick++. The
greedy policy runs in fixed priority order (serve -> haul -> cut -> gather ->
upgrade yard when saw cap full -> buy saws -> hire gatherer, sawyer, forklift,
dispatcher).

`data/lumber/difficulty.json`: `max_difficulty 6`, `daily_difficulty 4`,
registry `practice_difficulty 3`. Common constants: `starting_money 30`,
`starting_saws 1`, `starting_logs 6`, `starting_pond_logs 6`, `plank_value 10`,
`pond_capacity 10`, `river_ticks 2`, `log_capacity 10`, `plank_capacity 6`,
`dock_capacity 4`, `queue_capacity 4`, `carry_capacity 4`, `plank_carry 2`,
`gatherer_ticks 2`, `sawyer_ticks 2`, `forklift_ticks 2`, `dispatcher_ticks 10`,
growth 1.25, yard upgrade bonuses `+1` saw cap / `+2` stack / `+2` dock / `+1`
carry.

| d | saw_ticks (s) | max saws (base -> total) | base saw cost | gatherer | dispatcher | yard upgrades | goal coins | par window |
|---:|---:|---|---:|---:|---:|---|---:|---|
| 1 | 45 (4.5) | 3 -> 5 | 25 | 35 | 50 | 40, 70 | 100 | 20-65 s |
| 2 | 42 (4.2) | 4 -> 6 | 25 | 45 | 60 | 50, 100 | 400 | 40-105 s |
| 3 | 39 (3.9) | 6 -> 8 | 26 | 55 | 75 | 80, 150 | 800 | 55-125 s |
| 4 | 36 (3.6) | 7 -> 9 | 28 | 65 | 85 | 100, 190 | 1700 | 80-155 s |
| 5 | 32 (3.2) | 8 -> 10 | 30 | 75 | 100 | 130, 240 | 3400 | 105-190 s |
| 6 | 28 (2.8) | 9 -> 11 | 32 | 85 | 120 | 160, 300 | 6000 | 140-240 s |

## 3. Files & verification

- `games/lumber/lumber_game.gd/.tscn`: movement controller, virtual joystick,
  `PadZone` purchase pads, `QueueFlow` truck cadence, fixed 100 ms tick,
  river/saw/stack/dock chain, helpers, guided objectives + camera framing,
  win overlay/save/streak/practice/menu.
- `games/lumber/lumber_world_view.gd`: forest river/flume/pond, yard bays,
  sawmill with saw blades, tall stack with overflow warning, truck dock and
  road queue markers, purchase pads.
- `games/lumber/lumber_hud_view.gd`: fixed HUD pills;
  `lumber_guide_view.gd`: fixed guided-objective card with step pips and
  progress bar; `lumber_guide_marker.gd`: world-space route line, target ring
  and bouncing arrow; `lumber_worker_view.gd`: player/helper variants with
  carried log/plank stacks; `lumber_truck_view.gd`: queued trucks.
- `data/lumber/difficulty.json`; registry entry `LUMBER TYCOON`; an
  eleven-game rotation segment from 2027-01-14 in `data/schedule.json` adds
  `lumber` to the daily cycle (first lumber daily: 2027-01-15).
- `tests/test_lumber_generator.gd`: rules/policy/generator/validator suite
  (287 checks, 360-seed sweep, 50-date daily sweep). Locked seed: `lumber`
  2026-12-28 -> `1994730455`.
- `tests/smoke_lumber_game.tscn`: daily load + guided card, joystick +
  guided camera framing, full guided chain (pond -> sawmill -> saw -> stack ->
  dock -> truck -> saw purchase), pads/caps/yard upgrade, helpers, stuck
  overlay, win + daily save, practice + menu.

## 4. Out of scope (v1)

Multiple plank grades/recipes, truck order sizes beyond one plank per serve,
overload failure states beyond the visual stack overflow warning, dynamic map
growth, AI bitmap sprite kit (vector 2.5D art ships as the visual pass),
XP/progression, and new audio infrastructure (placeholder SFX reused).
