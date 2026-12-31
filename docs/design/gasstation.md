# Gas Station Tycoon

Status: movement prototype (joystick + fuel-pump car service + tanker supply,
daily + practice, headless smoke tests). Game id `gasstation`, title
`GAS STATION TYCOON`. Builds on the shared tycoon loop and introduces
**per-car tank filling at pumps**, **pump occupancy and payment collection**
and **tanker fuel storage** as the distinct mechanics.

## 1. Movement loop

- **Queue road**: cars drive in from the right (`CAR_SPAWN_POINT = (1070, 538)`)
  and wait in up to 6 queue slots along the top road (`QUEUE_Y = 538`,
  capacity `4 + canopy_level`). Arrival cadence: first car after
  `first_arrival_ticks` (2), then every `arrival_ticks` from the difficulty row.
  Queue cars auto-arrive at their slot when close; only an arrived front car can
  be loaded.
- **Pumps** (`GasstationWorldView.PUMP_POSITIONS`, 2x2 grid: `(280, 880)`,
  `(780, 880)`, `(280, 1150)`, `(780, 1150)`): 1 pump at start, base cap 2,
  +1 per canopy level (max 4 at canopy level 2). Each pump has a state:
  - `-1` empty (unbuilt slots are drawn as dashed outlines once unlocked);
  - `0` filling: a car drives from its queue slot to the pump (`pump_car_point`)
    and only starts accumulating tank progress once parked, while the player is
    within `PUMP_RADIUS = 118` (or the attendant works the pump). One work tick
    per pump per 100 ms tick; progress reaches `service_ticks` and consumes one
    fuel unit from the tanker storage at load;
  - `1` full / awaiting payment: the car shows a golden PAY bubble and blocks
    the pump until the player collects at the pump, the player collects at the
    kiosk, or the cashier serves it.
- **Player interaction** (`_world_tick`): one pump action per tick, in priority
  order — pay a full pump within `PUMP_RADIUS`, load an arrived queued car into
  an empty pump (consumes 1 fuel), or fill the active car's tank. Standing
  within `KIOSK_RADIUS = 108` of `KIOSK_POINT = (176, 724)` collects payment
  from every full pump. Payment pays `fuel_value` (10) and `cashier_bonus` (5)
  when the cashier is hired, then the car drives off to the right.
- **Tanker storage & fuel**: the tanker truck at
  `TANKER_POINT = (898, 722)` stores fuel up to `tank_capacity` (20, +5 per
  canopy level). Stepping onto the tanker zone (edge triggered through
  `PadZone`) buys a `fuel_batch_size` (10) batch for `fuel_batch_cost` (8)
  clamped to capacity. Without fuel, queued cars cannot be loaded; the tanker
  gauge and HUD fuel pill show the current level. When no fuel remains, no
  active/full car can pay and a batch is unaffordable, the hint tells the
  player to reset the run through the menu instead of sending them to the
  tanker.
- **Convenience kiosk**: the small shop kiosk is the payment counter (cashier
  workstation and player pay point) with snack shelves drawn on the facade.
- **In-world purchase pads** (bottom row, edge triggered through `PadZone`, one
  purchase per entry; labels show name + price and pads hide at cap/hired):
  - `PUMP` at `(150, 1450)` buys the next pump for `pump_costs[pumps]` while
    below the current canopy pump cap;
  - `CANOPY` at `(345, 1450)` buys the next canopy tier for
    `canopy_upgrade_costs[canopy_level]`: +1 pump cap, +1 queue slot, +5 tank
    capacity and reveals the next pump bay outline;
  - `ATTENDANT` at `(540, 1450)` (`attendant_cost`) auto-loads every empty pump
    from the ready queue and works a filling pump every `attendant_ticks` (2)
    ticks without double-working a pump the player just worked;
  - `CASHIER` at `(735, 1450)` (`cashier_cost`) stands at the kiosk and serves a
    full pump every `cashier_ticks` (3) ticks, applying `cashier_bonus` to
    payments;
  - `SUPPLIER` at `(930, 1450)` (`supplier_cost`) keeps the tanker fuelled:
    buys a fuel batch when `fuel <= fuel_restock_at` (2) and coins suffice.
- **HUD**: money pill, fuel storage pill (`fuel/capacity`), station pill
  (`P pumps/cap  LV canopy/max`), earned/goal progress, queue label, kiosk and
  refuel labels. `GasstationHudView` draws the three stat pills on the fixed UI
  `CanvasLayer`; the labels stay fixed with it. World view draws the 2.5D lot,
  road, kiosk, tanker with tank gauge, pump islands with per-pump tank progress
  bars and pads; `GasstationCarView` draws the side-profile car with fuel gauge /
  PAY bubble; `GasstationWorkerView` draws player, attendant, cashier and
  supplier variants.
- **Camera reveal**: the playfield renders inside a 952x1142 `SubViewport`
  through a smoothed 1.5x `Camera2D` following the player inside the playfield
  limits. The frame, fixed HUD pills, joystick and win overlay stay fixed;
  station labels, pad labels and floating world text live in `world_ui` inside
  the viewport so they move with the camera. The concrete slab overscans past
  the playfield and the camera top/bottom limits include the player's full
  sprite at every edge.
- **Reserved pump expansion slots**: every future pump bay up to
  `total_pumps_cap()` (base `max_pumps` + all canopy tiers ×
  `canopy_upgrade_pumps`, clamped to the four pump positions) is drawn as a
  translucent outlined footprint with a `+` marker and `PUMP n` label when
  unbuilt; a bought pump builds its island in place and removes the outline.
  `GasstationWorldView` tracks the current canopy cap (`max_pumps`, passed to
  `configure`/`set_facility` as before) separately from `total_max_pumps` and
  exposes `reserved_pump_count()`.
- **Sprites + vector fallback**: `GasstationArt` is a texture loader/cache with
  a `use_art` flag and `draw_centered` / `draw_bottom_centered` helpers.
  `GasstationWorldView` (kiosk, tanker, pump, pad), `GasstationWorkerView`
  (front/back per variant) and `GasstationCarView` try `GasstationArt.texture()`
  first and keep the vector pass as fallback. All 11 generated RGBA sprites
  (seed 42, local FLUX.2 klein + BiRefNet) are committed in
  `games/gasstation/assets/` with `.import` sidecars: kiosk 160 px, tanker
  150 px, pump 180 px, pad 92 px centered, player 130 px, attendant 110 px,
  cashier 88 px, supplier 92 px, car 110 px. `GasstationArt.TARGET_HEIGHT`
  covers every key; set `GasstationArt.use_art = false` to force the vector
  pass. Overlays stay vector above the sprites (pump number/progress/beacon,
  pad arrow/glow/label, kiosk hire lamp, tanker gauge/lamp, car gauge and PAY
  bubble, world labels, HUD pills). No derived recolours are needed.
  Sizes and notes are listed in `docs/design/art-pipeline.md`.
- **Facing + walk animation**: people carry a `facing` state (`"front"` /
  `"back"`): moving up shows the back, moving down shows the front, and
  horizontal movement keeps the current facing. The player and walking helpers
  update facing and use the same procedural walk cycle (stride bob, sway, rock
  and slight squash/scale); idle returns to the rest pose. Cashier and supplier
  stay front-facing; cars keep their side profile.
- **Win feedback**: confetti plays on `screen_fx_layer`, a fixed root-level
  layer outside the world camera, so it is unaffected by camera position.

## 2. Economy layer (pure, deterministic)

`games/gasstation/gasstation_rules.gd`, `gasstation_policy.gd`,
`gasstation_generator.gd` and `gasstation_validator.gd` follow the shared
economy contract. State terms: `pumps`, `pump_state[]` (-1/0/1),
`pump_progress[]`, `pump_work_tick[]`, `queue` (abstract count), `arrival_timer`,
`fuel`, `canopy_level`, and `attendant_hired`/`attendant_timer`,
`cashier_hired`/`cashier_timer`, `supplier_hired`. Actions:
`load_pump`, `fill`, `serve`, `buy_fuel`, `buy_pump`, `upgrade_canopy`,
`hire_attendant`, `hire_cashier`, `hire_supplier`.

Tick order: player actions → supplier restock → car arrivals → attendant
auto-load + interval work → cashier interval serve → tick++. A pump cannot be
filled twice in one tick (`pump_work_tick` guards player + attendant). Win on
`earned >= goal_coins`; stuck when no pump holds an active/full car and no fuel
can be obtained (no fuel and not enough coins for a batch, or zero pumps and
the next pump is unavailable/unaffordable). `pump_cost(base, n)` uses
`TycoonMath.cost_growth` (1.25x).

`data/gasstation/difficulty.json`: `max_difficulty 6`, `daily_difficulty 4`,
`practice_difficulty 3`. Common constants: `tick_ms 100`, `starting_money 30`,
`starting_pumps 1`, `starting_fuel 10`, `fuel_value 10`, `cashier_bonus 5`,
`fuel_batch_size 10`, `fuel_batch_cost 8`, `fuel_restock_at 2`,
`queue_capacity 4`, `first_arrival_ticks 2`, `attendant_ticks 2`,
`cashier_ticks 3`, `tank_capacity 20`, growth 1.25, canopy bonuses +1 pump cap /
+1 queue / +5 tank.

| d | service_ticks (s) | arrival_ticks (s) | max pumps (base -> total) | base pump cost | attendant | supplier | cashier | canopy upgrades | goal coins | par window |
|---:|---:|---:|---|---:|---:|---:|---:|---|---:|---|
| 1 | 10 (1.0) | 8 (0.8) | 2 -> 4 | 25 | 35 | 30 | 50 | 40, 70 | 100 | 8-26 s |
| 2 | 7 (0.7) | 6 (0.6) | 2 -> 4 | 25 | 45 | 35 | 60 | 50, 100 | 400 | 14-40 s |
| 3 | 5 (0.5) | 5 (0.5) | 2 -> 4 | 26 | 55 | 40 | 75 | 80, 150 | 800 | 22-52 s |
| 4 | 4 (0.4) | 4 (0.4) | 2 -> 4 | 28 | 65 | 45 | 85 | 100, 190 | 1700 | 34-76 s |
| 5 | 3 (0.3) | 3 (0.3) | 2 -> 4 | 30 | 75 | 50 | 100 | 130, 240 | 3400 | 48-110 s |
| 6 | 3 (0.3) | 2 (0.2) | 2 -> 4 | 32 | 85 | 55 | 120 | 160, 300 | 6000 | 65-175 s |

## 3. Files & verification

- `games/gasstation/gasstation_game.gd/.tscn`: controller and scene (SubViewport
  camera, world-space labels, fixed HUD, facing/walk, screen-space confetti).
- `games/gasstation/gasstation_world_view.gd`: painted forecourt, queue road,
  kiosk, tanker with fuel gauge, pump islands + progress bars, reserved pump
  outlines, pads and vector fallbacks for sprite slots.
- `games/gasstation/gasstation_hud_view.gd`: fixed screen-space stat pills on
  the UI layer.
- `games/gasstation/gasstation_art.gd`: sprite loader/cache with `use_art` flag
  and draw helpers; `games/gasstation/assets/` holds the 11 committed sprite
  PNGs + `.import` files.
- `games/gasstation/gasstation_car_view.gd`: side-profile car with fuel gauge
  and PAY bubble; `gasstation_worker_view.gd`: player/attendant/cashier/supplier
  variants with front/back facing and vector fallback.
- `games/gasstation/` level economy: `gasstation_rules.gd`,
  `gasstation_policy.gd`, `gasstation_generator.gd`, `gasstation_validator.gd`.
- `data/gasstation/difficulty.json`: 6-level table (daily default 4, practice 3).
- `tests/test_gasstation_generator.gd`: rules/policy/generator/validator suite
  (746 checks, 360-seed sweep, 50-date daily sweep). Locked seed: `gasstation`
  2026-12-28 -> `1250668205`.
- `tests/smoke_gasstation_game.tscn`: daily load/joystick, camera follow and
  edge visibility, facing/walk animation, asset-aware sprite kit checks and
  vector fallback, car arrival, queue, pump loading/filling progress, PAY and
  pump/kiosk payment, tanker refuel, PUMP/CANOPY pads and expansion (incl.
  reserved pump slots), attendant/cashier/supplier helpers, win + screen-space
  confetti + daily save, practice + menu.

## 4. Out of scope (v1)

Shop inventory/checkout serving with separate coffee/snack stock, multiple fuel
grades or prices, driving tankers, car collisions/road pathfinding, new audio
infrastructure (placeholder SFX reused), AI bitmap art (vector 2.5D drawing
only).
