# Hotel Tycoon

Status: movement prototype (joystick + reception queue + rooms with two-stage
cleaning + dynamic growing map, daily + practice, headless smoke tests). Game id
`hotel`, title `HOTEL TYCOON`. Builds on the shared tycoon loop and introduces
**room rental at reception**, **cleaning with bathroom toilet-paper placement**
and **dynamic map expansion** as the hotel grows.

## 1. Movement loop

- **Reception & guests**: guests walk in from the right and queue in 4 slots in
  front of reception (`RECEPTION_CENTER = (800, 620)`, radius 110). Standing at
  reception (or having the receptionist hired) rents the front arrived guest a
  free clean room, paying `room_rate` coins immediately. If no clean room is
  free the guest keeps waiting. Queue cadence: first guest after 4 ticks then
  every 8 ticks; player serve every 4 ticks, receptionist every 10 ticks.
- **Rooms**: `2` base rooms, `+2` per EXPAND tier (2 tiers, up to 6 room slots
  in `HotelWorldView.ROOM_POSITIONS`). Each built room has a state:
  - `free`: clean and rentable;
  - `occupied`: guest walked to the room (once arrived the `STAY_TICKS = 24`
    countdown starts), check-out leaves the room `dirty`;
  - `dirty`: full-clean needed. Standing within `CLEAN_RADIUS` of the room
    centre accumulates cleaning progress each tick; at `CLEAN_TICKS = 10` the
    room becomes `needs_tp` (a progress bar is drawn under the room);
  - `needs_tp`: room is clean but the **bathroom has no toilet paper**, so it
    cannot be rented yet.
- **Toilet paper**: the housekeeping cart at `TP_STOCK_POINT = (470, 440)`
  fills the player's carry up to `tp_carry_cap() = 2 + hotel_level` (edge
  triggered on entering the cart zone). Walking to a room's bathroom point
  (`room_center + (118, 40)`) within `TP_PLACE_RADIUS` with a roll in hand
  places it, consuming one roll and making the room `free` again. The room
  cutaway shows the toilet paper roll on the bathroom wall, or an empty holder
  with a red `!` badge when missing.
- **In-world purchase pads** (edge triggered through `PadZone`):
  - `BUILD` at `(650, 450)` buys the next room for `room_costs[rooms]` while
    below the current expansion cap; hidden at cap and at base (expand first);
  - `EXPAND` at `(410 + hotel_level * 84, 600)` buys the next hotel tier for
    `hotel_upgrade_costs[hotel_level]`: +2 room slots, +1 TP carry, new facade
    wing and **dynamically extends the playable map** from 760 to 970 to 1180
    height (`map_rect()` / `play_max_y()` grow with the level, revealing the
    next corridor row and room slots);
  - `CLEANER` at `(150, 700)` (`housekeeper_cost`) walks to dirty rooms and
    cleans them to `needs_tp`;
  - `ATTENDANT` at `(300, 700)` (`round5(housekeeper_cost * 1.4)`) fetches up
    to 2 rolls from the cart and places them in `needs_tp` bathrooms;
  - `RECEPTION` at `(940, 700)` (`receptionist_cost`) stands behind the desk
    and rents clean rooms to waiting guests automatically.
- **Dynamic map**: `HotelWorldView.map_rect()` is `Rect2(64, 388, 952, 760 +
  hotel_level * 210)`; the world view draws the playfield, carpet, facade wings,
  rooms and unbuilt room footprints for the current size, and the player movement
  clamp (`play_max_y() = 1110 + hotel_level * 210`) expands with it.
- **Camera reveal**: the playfield renders through a 952x1180 `SubViewport` with
  a smoothed 1.5x `Camera2D` following the player inside the current map limits
  (updated on expansion); the frame, HUD pills and joystick stay fixed while
  world labels, pads and floating text move with the camera. Camera limits
  include the manager's full sprite bounds at every playfield edge.
- **Reserved expansion slots**: future facade wings (one per unbuilt hotel tier)
  and unbuilt room slots inside the unlocked map area are drawn as translucent
  outlined footprints with a `+` marker and a label (`WING n` / `ROOM n`); each
  disappears when that wing or room is built.
- **Fixed HUD**: the money / toilet-paper / hotel-level stat pills are drawn by
  `hotel_hud_view.gd` on the UI `CanvasLayer` (separate from the scrolling world)
  while the numeric labels stay screen-space on the same layer.
- **Facing and walk animation**: the player, cleaner, attendant, queue/room-bound
  guests and check-out leavers follow the rule "walking up shows the back,
  walking down shows the front, horizontal keeps current facing", with
  procedural stride bob, sway/rock and squash. `HotelWorkerView` and
  `HotelCustomerView` also expose a distinct vector back view.
- **Art kit with vector fallback**: `hotel_art.gd` is the texture loader/cache
  (`use_art` flag, `draw_bottom_centered` / `draw_centered` helpers) wired into
  the world and character views. The 18 sprite prompts live in
  `tools/art/assets.txt` and the generated RGBA PNGs (plus Godot `.import`
  sidecars) are committed in `games/hotel/assets/`; every view still keeps its
  vector fallback, and `HotelArt.use_art = false` forces the vector pass.
- **Win presentation**: win confetti plays on a root-level screen-space
  `screen_fx_layer` instead of the scrolled playfield layer.

## 2. Economy layer (pure, deterministic)

`games/hotel/hotel_rules.gd`, `hotel_policy.gd`, `hotel_generator.gd` and
`hotel_validator.gd` mirror the shared economy contract. Terms: rooms prepare
rentable keys on `clean_ticks` consuming `supplies`, player collects keys into
the key rack (`keys`, `key_capacity`) and `rent_room` converts the rack into
`room_rate` coins; `buy_supplies`, `build_room`, `upgrade_hotel`,
`hire_housekeeper` (auto-collect + restock) and `hire_receptionist` (auto-rent).
Win on `earned >= goal_coins`; stuck when rooms exist with no supplies / coins
for a batch and nothing ready or on the rack, or no rooms and not enough coins
for the first room. `room_cost(base, n)` uses `TycoonMath.cost_growth`.

`data/hotel/difficulty.json`: `max_difficulty 6`, `daily_difficulty 4`,
`practice_difficulty 3`. Common constants: `starting_money 30`,
`starting_rooms 2`, `starting_supplies 10`, `room_rate 10`,
`supplies_bag_size 10`, `supplies_bag_cost 8`, `supplies_restock_at 2`,
`key_capacity 6`, `housekeeper_ticks 2`, `receptionist_ticks 10`, growth 1.25,
upgrade bonuses +2 rooms cap / +2 ready slots / +2 key rack.

| d | clean_ticks (s) | ready cap | max rooms (base -> total) | base room cost | housekeeper | receptionist | hotel upgrades | goal coins | par window |
|---:|---:|---:|---|---:|---:|---:|---|---:|---|
| 1 | 50 (5.0) | 4 | 3 -> 7 | 25 | 35 | 50 | 40, 70 | 100 | 20-50 s |
| 2 | 45 (4.5) | 4 | 4 -> 8 | 25 | 45 | 60 | 50, 100 | 400 | 45-85 s |
| 3 | 40 (4.0) | 5 | 6 -> 10 | 26 | 55 | 75 | 80, 150 | 800 | 60-95 s |
| 4 | 35 (3.5) | 5 | 7 -> 11 | 28 | 65 | 85 | 100, 190 | 1700 | 85-125 s |
| 5 | 30 (3.0) | 5 | 8 -> 12 | 30 | 75 | 100 | 130, 240 | 3400 | 110-160 s |
| 6 | 25 (2.5) | 6 | 9 -> 13 | 32 | 85 | 120 | 160, 300 | 6000 | 135-200 s |

## 3. Files & verification

- `games/hotel/hotel_game.gd/.tscn`: controller and scene.
- `games/hotel/hotel_world_view.gd`: dynamic map floor with camera overscan,
  facade with built/reserved wings, reception desk, toilet-paper cart, cutaway
  rooms with bed/bathroom/TP holder, dirty and needs-TP overlays, reserved room
  footprints and pads.
- `games/hotel/hotel_hud_view.gd`: fixed screen-space HUD stat pills (money,
  toilet paper, hotel level).
- `games/hotel/hotel_art.gd`: sprite loader/cache with `use_art` flag and vector
  fallback helpers; hotel asset descriptions live in `tools/art/assets.txt` and
  the generated sprites in `games/hotel/assets/`.
- `games/hotel/hotel_customer_view.gd` (guests, key bubble, demand card, facing),
  `hotel_worker_view.gd` (manager, cleaner, attendant variants, facing).
- `data/hotel/difficulty.json`; registry entry `HOTEL TYCOON`; rotation history in
  `data/schedule.json` adds a four-game segment from 2026-12-31
  (`["farm","pizzeria","cafeteria","hotel"]`) while keeping the earlier two- and
  three-game segments intact for streak continuity.
- `tests/test_hotel_generator.gd`: rules/policy/generator/validator suite (729
  checks, 360-seed sweep, 50-date daily sweep). Locked seed: `hotel` 2026-12-28
  -> `1983233772`.
- `tests/smoke_hotel_game.tscn`: daily load/joystick, camera reveal and edge
  visibility, reception rental, dirty room blocking, cleaning progress, toilet
  paper pickup/placement, EXPAND/BUILD pads and dynamic map growth with reserved
  expansion slots, cleaner/attendant/receptionist helpers, facing/walk
  assertions, screen-space win confetti, win + daily save, practice + menu.

## 4. Out of scope (v1)

Room types/suites, pricing tiers, food service, multiple floors with elevators,
guest reviews, new audio infrastructure (placeholder SFX reused), additional
animation frames for the bitmap sprites (the single-frame sprites are animated
procedurally like the vector views).
