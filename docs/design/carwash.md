# Car Wash Tycoon

Status: movement prototype (joystick + queue road + multi-stage wash bays +
per-stage helpers, daily + practice, headless smoke tests). Game id `carwash`,
title `CAR WASH TYCOON`. Builds on the shared tycoon loop and introduces
**multi-stage car service**: each car advances through four ordered wash
stations with a per-stage progress timer driven by the player (or a station
helper), and additional bays unlock parallel work.

## 1. Movement loop

- **Queue road & arrivals**: cars drive in from the right edge at
  `CAR_SPAWN_POINT = (1060, 555)` and park in up to `queue_capacity = 4` slots
  on the top road. First car arrives after `first_arrival_ticks = 2`; afterwards
  one car every `arrival_ticks` (8/6/5/4/3/2 by difficulty) while the queue has
  room.
- **Loading a bay**: standing within `LOAD_RADIUS = 118` of an empty bay's
  entry station (stage 0, `station_point(bay, 0)`) pulls the front arrived queue
  car into that bay. Loading takes the tick (the freshly loaded car is not worked
  that same tick by the player). Without the pre-rinse helper, the player must
  walk to each empty bay.
- **Four wash stages**: `PRE-RINSE` (0), `SOAP` (1), `RINSE` (2), `POLISH` (3)
  laid out left-to-right along each lane at x = 250, 450, 650, 850. A loaded car
  starts at stage 0. Standing within `STAGE_RADIUS = 82` of the car's current
  stage station while the 100 ms world tick runs adds 1 progress unit to that
  stage. Each stage needs `stage_ticks` work units (1 work max per bay per tick).
  Leaving the station holds progress; completing a stage moves the car to the
  next station in order. Stages cannot be skipped.
- **Completion & payment**: when POLISH completes, the car is done and pays
  `car_value` (10) immediately, plus `polish_bonus` (5) when the polish helper is
  hired. The customer waiting beside the bay celebrates, the car drives out to
  the right and fades, and the bay becomes empty for the next queued car.
- **Bays**: `starting_bays = 1`; up to `max_bays` (2 on difficulties 1–3, 3 on
  4–6). Unbuilt lanes are drawn as dashed bay outlines.
- **Station helpers**: one hire per wash stage (`helper_costs` array in stage
  order: pre-rinse, soap, rinse, polish). Each hired helper works its own stage
  on one active bay per tick (skipping any bay already worked this tick) and
  walks between the matching stations:
  - `PRE-RINSE` helper also auto-loads arrived queue cars into every empty bay
    at the end of each tick, then works pre-rinse on one eligible bay.
  - `SOAP` and `RINSE` helpers only work their own station stage.
  - `POLISH` helper works polish and also opens the toll booth, adding
    `polish_bonus` to every completed car.
- **In-world purchase pads** (edge-triggered through `PadZone`):
  - `BAY` sits on the next unbuilt lane footprint (`pad_bay_pos()` tracks
    `bay_center(bays)`, moving down a row after each purchase) and buys the next
    bay for `bay_costs[bays]` (1.25x growth via `TycoonMath.cost_growth`); hidden
    at the bay cap.
  - `PRE-RINSE`, `SOAP`, `RINSE` and `POLISH` helpers sit on the bottom row at
    y = 1450 (x = 240, 440, 640, 840) and each hire their matching station
    helper for `helper_costs[h]`; hidden once hired.
  - There are no equipment upgrades or separate attendant/cashier/detailer pads.

Constants: 1080x1920 portrait layout, playfield `(112,440)-(968,1510)`, player
speed 430 px/s, joystick radius 110 / deadzone 0.18, tick 100 ms, `STAGE_COUNT =
4`, `STAGE_RADIUS = 82`, `LOAD_RADIUS = 118`, `PLAYER_SPEED = 430`.

## 1a. Presentation, camera reveal and art hooks

- **Camera reveal**: the lot renders through a 952x1142 `SubViewport` displayed at
  `WorldView.PLAY_RECT` (`(64,388)`), with a smoothed 1.5x `Camera2D` following the
  player inside playfield limits. The frame, HUD pills, labels and joystick stay fixed;
  world labels, floating text and world FX live in `world_ui` / `fx_layer` inside the
  viewport so they move with the camera. The concrete playfield is overscanned past
  the rect and the camera limits include the worker's full drawing bounds at every
  edge, so the whole crew sprite stays visible near the playfield borders.
- **Fixed HUD pills**: `games/carwash/carwash_hud_view.gd` draws the money / cars /
  facility pills on `ui_layer`, above the camera view; labels (`coins_label`,
  `cars_label`, `facility_label`) stay on the UI layer. The facility label shows
  `BAYS n  CREW m`.
- **Reserved bay expansions**: unbuilt bays up to the level's `max_bays` are drawn as
  translucent outlined lane footprints (`CarwashWorldView.reserved_slots()`,
  `unbuilt_slot_count()`); the `BAY` purchase pad sits on the next unbuilt slot,
  and each slot disappears when the bay is bought and the built lane replaces it.
- **AI sprite kit + vector fallback**: `games/carwash/carwash_art.gd` is the texture
  loader/cache (`use_art`, `texture`, `clear_cache`, `draw_centered`,
  `draw_bottom_centered`). `carwash_car_view.gd`, `carwash_worker_view.gd`,
  `carwash_customer_view.gd` and `carwash_world_view.gd` (booth, pads) try sprites
  first and fall back to the existing vector drawing when a texture is missing or
  `use_art` is off. The 17 generated sprites (PNG + `.import`) live in
  `games/carwash/assets/`: `carwash_car`; `carwash_player`, `carwash_detailer`,
  `carwash_attendant`, `carwash_cashier` and `_back` variants;
  `carwash_customer_a/b/c` and `_back` variants; `carwash_booth`; `carwash_pad`.
  Worker variants reuse the crew kit: 0 player, 1 soap (`detailer`), 2 pre-rinse
  (`attendant`), 3 polish (`cashier`), 4 rinse (`detailer` tinted blue; vector
  fallback gets its own blue uniform/cap). Anchors/display heights: car centered
  84 px, crew 130/109/109/87 px bottom-centered at feet, customers 102 px, booth
  132 px at its base and pad 92 px centered. Wash FX, dirt/foam/spray/sparkles,
  shadows, pad halo/arrow/labels, stage headers, progress bars and HUD pills stay
  vector; customer front sprites include the ticket, while the vector ticket is
  fallback-only.
- **Facing + walk cycle**: the player, helpers and customers track `facing`
  (`front`/`back`): moving up shows the back, moving down shows the front, horizontal
  movement keeps the current facing; the vector fallback draws a back-of-head view
  too. Pad, helper, customer and bay bob use procedural bob/sway/rock/squash
  (`walk_phase` in `carwash_game.gd`), resetting on arrival/idle. The booth lamp
  turns on with the polish helper.
- **Win confetti**: `Juice.confetti(screen_fx_layer)` emits on the root-level
  screen-space FX layer, so confetti covers the screen instead of zooming with the
  world camera.


## 2. Economy layer (pure, deterministic)

`games/carwash/carwash_rules.gd`, `carwash_policy.gd`, `carwash_generator.gd`
and `carwash_validator.gd` mirror the shared economy contract. Rules state:
`tick`, `money`, `earned`, `bays`, `bay_stage[]` (stage index or -1 empty),
`bay_progress[]`, `bay_work_tick[]` (one work per bay per tick), `queue`,
`arrival_timer`, `helper_hired[4]` (pre-rinse, soap, rinse, polish) and stats
`cars_spawned`, `cars_loaded`, `cars_washed`, `stage_works`, `bays_bought`,
`helpers_hired`. Actions: `load_bay`, `work`, `buy_bay`, `hire_helper` (arg =
stage index 0–3).

Tick order: (1) player actions in order; (2) queue arrival every
`arrival_ticks` capped by queue capacity; (3) pre-rinse helper auto-loads every
empty bay from the queue; (4) each hired station helper works one active bay at
its own stage not already worked this tick; (5) tick++. Win on
`earned >= goal_coins`; stuck when there are no bays and the first is
unaffordable/unavailable, or zero queue capacity with no waiting/active car.
`CarwashPolicy` is the greedy reference line (move first, then buy bays, hire
pre-rinse, polish, soap, rinse).

`data/carwash/difficulty.json`: `max_difficulty 6`, `daily_difficulty 4`,
`practice_difficulty 3` in the registry. Common constants: `tick_ms 100`,
`starting_money 30`, `starting_bays 1`, `queue_capacity 4`, `car_value 10`,
`polish_bonus 5`, `first_arrival_ticks 2`, `bay_cost_growth 1.25`.

| d | stage_ticks | arrival ticks | bays base -> max | bay base cost | helper costs (pre/soap/rinse/polish) | goal coins | par window |
|---:|---:|---:|---|---:|---|---:|---|
| 1 | 10 | 8 | 1 -> 2 | 25 | 25, 30, 35, 45 | 100 | 20-50 s (200-500) |
| 2 | 7 | 6 | 1 -> 2 | 25 | 35, 40, 45, 55 | 400 | 40-80 s (400-800) |
| 3 | 5 | 5 | 1 -> 2 | 26 | 45, 50, 60, 70 | 800 | 50-100 s (500-1000) |
| 4 | 4 | 4 | 1 -> 3 | 28 | 55, 60, 70, 80 | 1700 | 55-125 s (550-1250) |
| 5 | 3 | 3 | 1 -> 3 | 30 | 65, 70, 80, 90 | 3400 | 70-170 s (700-1700) |
| 6 | 3 | 2 | 1 -> 3 | 32 | 75, 85, 95, 110 | 6000 | 105-280 s (1050-2800) |

Generator jitter: goal ±10% rounded to 10, `stage_ticks` ±1, bay base cost ±2,
each helper cost ±5 (rounded to 5). `carwash_validator.gd` checks schema, cost
formulas, helper cost ordering, and replays the solution through the rules to a
win at `par_ticks`.

## 3. Files & verification

- `games/carwash/carwash_game.gd/.tscn`: movement controller, 100 ms tick,
  joystick, PadZone, QueueFlow, loading/working/stage helpers/pads, win overlay,
  daily save stats and practice/menu integration.
- `games/carwash/carwash_world_view.gd`: concrete lot, queue road with toll
  booth, stage header signs, built bays, reserved unbuilt bay footprints, stage
  pads/icons, progress bars and purchase pads (HUD pills moved to `carwash_hud_view.gd`).
- `games/carwash/carwash_hud_view.gd`: fixed screen-space money / cars / facility
  pills on `ui_layer`.
- `games/carwash/carwash_art.gd`: texture loader/cache with `use_art` flag and
  draw helpers; the 17-sprite kit is committed under `games/carwash/assets/` with
  `.import` sidecars, and the vector pass remains the fallback when `use_art` is
  off or a sprite is missing.
- `games/carwash/carwash_car_view.gd` (dirty queue car, foam drops/spray/sparkles
  per stage), `carwash_customer_view.gd` (waiting customer with ticket and facing),
  `carwash_worker_view.gd` (player plus four station-helper variants, facing).
- `data/carwash/difficulty.json`; registry entry `CAR WASH TYCOON`; schedule
  five-game rotation segment from 2027-01-01
  (`["farm","pizzeria","cafeteria","hotel","carwash"]`) while preserving the
  earlier dated segments for streak continuity.
- `tests/test_carwash_generator.gd`: rules/actions/tick/automations/stuck/win,
  policy, generator determinism/invariants/validator negatives, 360-seed sweep
  and 50-date daily sweep (752 checks). Locked seed: `carwash` 2026-12-28 ->
  `270473913`.
- `tests/smoke_carwash_game.tscn`: sprite asset existence/load checks and missing
  asset / `use_art=false` vector fallback, daily load + joystick, camera follow +
  worker visibility at playfield edges, reserved bay slots, facing/walk animation,
  car arrival and queue, multi-stage wash workflow and payment, bays + helper
  pads, pre-rinse/soap/rinse/polish stage helpers, win + screen-space confetti +
  daily save, practice + menu.

## 4. Out of scope (v1)

Car customization, wash packages/tips per car, interior cleaning stages, soap or
water consumables, multiple washes per bay queue line, dynamic map expansion,
equipment upgrades, separate attendant/cashier/detailer roles, new audio
infrastructure (placeholder SFX reused); the AI bitmap sprite kit is generated
and wired behind `carwash_art.gd` (set `CarwashArt.use_art = false` to force the
vector 2.5D drawing fallback).
