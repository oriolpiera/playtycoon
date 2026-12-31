# Supermarket Tycoon

Status: movement prototype (joystick + warehouse boxes + shelf inventory + checkout
queue, daily + practice, headless smoke tests). Game id `supermarket`, title
`SUPERMARKET TYCOON`. Builds on the shared tycoon shell and introduces **shelf
inventory**: boxes carried from a warehouse stock area fill individual shelf units,
shoppers take one item from a stocked shelf and walk to the checkout queue, and
serving the queue pays revenue.

## 1. Movement loop

- **Playfield**: fixed 1080x1920 portrait shop, playable bounds
  `(112, 440)-(968, 1530)`, player speed 430 px/s, fixed 100 ms tick, start at
  `(500, 960)` in the shop aisle between the shelf rows.
- **Camera reveal**: the playfield renders through a 952x1180 `SubViewport` with a
  smoothed 1.5x `Camera2D` following the manager inside the playfield limits; the
  frame, fixed HUD pills and joystick stay put while world labels (station labels,
  purchase pads, carry badge and floating feedback) move with the camera. Camera
  limits include the manager's full sprite bounds at every edge of the shop floor,
  and the floor overscans past the playfield so no empty space shows while panning.
- **Fixed HUD pills**: `supermarket_hud_view.gd` draws the money, carried boxes and
  market level pills on the UI canvas layer, matching the fixed HUD pattern of the
  other movement prototypes.
- **Reserved expansions**: unbuilt market bays (`BAY n`) are drawn as translucent
  outlined footprints with a `+` marker to the right of the storefront and disappear
  when the corresponding `EXPAND` tier is bought and the bay art is built in place.
  Unbuilt shelf slots unlocked by the shelf cap keep their translucent footprint with
  a `+` marker and `SHELF n` label until built.
- **Warehouse boxes**: `WAREHOUSE_POINT = (640, 540)` holds `warehouse_boxes`
  (starts at `starting_boxes = 10`). Standing within `WAREHOUSE_RADIUS = 78` fills
  `carry_boxes` up to `carry_cap() = 4 + market_level * market_upgrade_carry`
  (continuous pickup, so boxes arriving while standing there are taken too). An
  empty warehouse gives nothing.
- **Shelves**: `WorldView.SHELF_POSITIONS` is a 13-slot brick grid (4/5/4 rows;
  `2` starting shelves). The movement cap mirrors the pure economy:
  `max_shelves_cap() = min(level.max_shelves + market_level * market_upgrade_shelves,
  13)`, so the full 6-level shelf ladder is buildable. Each built shelf stores up to
  `shelf_capacity() = level.shelf_capacity + market_level * market_upgrade_capacity`
  items. Walking within `SHELF_RADIUS = 92` of a shelf automatically moves carried
  boxes into its stock up to capacity (overflow stays in hand). Shelf stock is drawn
  on the unit as product packages and reported to the world view via
  `set_shelves([{stock, capacity}, ...])`.
- **Shoppers**: customer arrivals use the shared `QueueFlow` cadence, matching the
  aggregate shelf production: first after `max(4, shop_ticks)` ticks, then every
  `shopper_interval_ticks() = max(1, round(shop_ticks / shelves))` ticks (more
  shelves = proportionally faster shoppers). A shopper only spawns when
  `queue.size() + shoppers.size() < queue_cap() * 2 + 4` and total shelf stock is
  strictly greater than in-flight shoppers, so every spawned shopper can take a real
  item (with one extra pipeline of shoppers in the aisles beyond the queue slots).
  Shoppers enter at `(1030, 1450)`, walk at 380 px/s to the nearest stocked shelf
  front (`shelf_front_point`), take one item (`shelf_stock -= 1`,
  `items_shopped += 1`), show a grocery basket, and walk to the next checkout queue
  slot; if the queue is full they wait at the shelf until a slot clears. If their
  target shelf empties while they walk, they retarget another stocked shelf. Shoppers
  carry their item into the queue (they do not return to shelves).
- **Checkout**: `CHECKOUT_CENTER = (825, 1300)`, radius 116, 10 queue slots along the
  floor (`WorldView.QUEUE_SLOTS`). Standing at checkout (or hiring the cashier)
  batch-serves every arrived shopper in the queue for `item_value = 10` coins each
  (mirroring the pure rules checkout action); player serve cooldown is
  `PLAYER_SERVE_TICKS = 4`, cashier cooldown is `CASHIER_SERVE_TICKS = 10`. Served
  shoppers pay immediately, increment `items_sold`, and walk out on the right with a
  fade. The queue label shows `QUEUE n  SOLD m`; the HUD pills show money, carried
  boxes (`carry/cap`) and market level (`LV x/2`).
- **In-world purchase pads** (edge triggered through `PadZone`, one purchase per entry;
  hidden pads ignore foot traffic):
  - `SHELF` at `(600, 1240)` buys the next shelf for `shelf_costs[shelves]` while
    `shelves < max_shelves_cap()`. It is visible whenever the level's shelf cap has
    room (at the base cap it hides until `EXPAND` raises `max_shelves_cap()`).
  - `EXPAND` at `(410 + market_level * 88, 624)` buys the next market tier for
    `market_upgrade_costs[market_level]`: `+2` max shelves (generated levels),
    `+1` shelf capacity, `+2` queue capacity, `+1` carry capacity, and a new
    storefront bay at the pad footprint (pad moves to the next bay; hidden when fully
    expanded).
  - `BOXES` at `(860, 610)` buys a warehouse box batch (`box_batch_size = 10` for
    `box_batch_cost = 8`) always available while affordable.
  - `STOCKER` at `(150, 1220)` (`stocker_cost`) hires the stocker: walks at 360 px/s
    to the warehouse, carries up to `STOCKER_CARRY_CAP = 3` boxes at a time to the
    nearest shelf with space, and auto-buys a box batch whenever `warehouse_boxes <=
    boxes_restock_at` and coins cover `box_batch_cost`.
  - `CASHIER` at `(420, 1240)` (`cashier_cost`) hires the cashier: drawn behind the
    checkout desk and batch-serves the arrived queue automatically on the cashier
    cooldown.
- **Characters, facing and walk cycle**: the manager uses directional facing
  (moving up shows the back sprite, moving down shows the front, horizontal movement
  keeps the current facing) and procedural walk animation (stride bob, sway, rock
  and squash) shared by the manager, stocker, shoppers, queue and leavers. Shoppers
  turn back toward the shelves when walking up an aisle and face front when walking
  down to the checkout; idle/arrival poses reset rotation and scale.
- **Art loader and fallback**: `supermarket_art.gd` is the sprite loader/cache with a
  `use_art` flag and shared centered / bottom-centered draw helpers. The committed
  isometric sprite kit lives in `games/supermarket/assets/` (14 generated PNGs plus
  2 hue-shifted stocker recolours, with `.import` sidecars and a README). World props
  (storefront, expansion bay, warehouse, checkout, cashier, pads), the manager and
  stocker, and shoppers all try sprites first and fall back to the 2.5D vector pass
  when a texture is missing or `SupermarketArt.use_art = false`; the sprite
  descriptions are in `tools/art/assets.txt` and the asset list is documented in
  `art-pipeline.md`. The cashier sprite is anchored at the desk top so its head and
  shoulders show above the checkout register while overlays stay vector on top.
- **Win confetti**: `Juice.confetti` plays on a fixed screen-space layer above the
  viewport, not inside the scrolling world.
- **Daily badge stats** saved on daily win: `time_ms`, `goal_coins`, `market_level`,
  `shelves`, `items_sold`, `items_shopped`, `items_shelved`, `boxes_bought`.
- **Deadlock handling**: when the shop is out of boxes and coins with empty shelves,
  queue and aisle, `_is_stuck()` matches the pure rules deadlock condition, the hint
  explains how to restart, and the shared `StuckOverlay` offers TRY AGAIN / BACK TO HOME.

## 2. Economy layer (pure, deterministic)

`games/supermarket/supermarket_rules.gd`, `supermarket_policy.gd`,
`supermarket_generator.gd` and `supermarket_validator.gd` mirror the shared economy
contract. Terms: `shelves` with per-shelf `shelf_stock` and `shop_timers[]` (each
shelf offers one shopper item on `shop_ticks` when stocked and a queue slot is free),
`warehouse_boxes`, `queue` (batch-checked-out for `item_value` per item),
`market_level`, plus `buy_boxes`, `build_shelf`, `upgrade_market`, `hire_stocker`
(auto-restock + auto-buy boxes) and `hire_cashier` (auto-checkout). Actions:
`restock` (arg shelf index, moves one warehouse box to that shelf), `checkout`,
`buy_boxes`, `build_shelf`, `upgrade_market`, `hire_stocker`, `hire_cashier`.
Effective capacities: `max_shelves`, `shelf_capacity`, `queue_capacity`;
`shelf_cost(base, n)` uses `TycoonMath.cost_growth` (1.25 growth).
Win on `earned >= goal_coins`; stuck when the queue and every shelf are empty and
either shelves exist with no warehouse boxes and not enough coins for a box batch, or
no shelves exist and the first shelf is unaffordable. The policy runs in fixed
priority order (checkout -> restock shelves -> buy boxes -> stocker -> cashier ->
market upgrade when shelves full -> build shelves) keeping one box batch in reserve.

`data/supermarket/difficulty.json`: `max_difficulty 6`, `daily_difficulty 4`,
registry `practice_difficulty 3`. Common constants: `starting_money 30`,
`starting_shelves 2`, `starting_boxes 10`, `item_value 10`, `box_batch_size 10`,
`box_batch_cost 8`, `boxes_restock_at 2`, `stocker_ticks 2`, `cashier_ticks 10`,
growth 1.25, market upgrade bonuses +2 max shelves / +1 shelf capacity / +2 queue
capacity / +1 carry.

| d | shop_ticks (s) | shelf cap | queue cap | max shelves (base -> total) | base shelf cost | stocker | cashier | market upgrades | goal coins | par window |
|---:|---:|---:|---:|---|---:|---:|---:|---|---:|---|
| 1 | 50 (5.0) | 4 | 4 | 3 -> 7 | 25 | 35 | 50 | 40, 70 | 100 | 20-50 s |
| 2 | 45 (4.5) | 4 | 4 | 4 -> 8 | 25 | 45 | 60 | 50, 100 | 400 | 45-85 s |
| 3 | 40 (4.0) | 5 | 5 | 6 -> 10 | 26 | 55 | 75 | 80, 150 | 800 | 60-95 s |
| 4 | 35 (3.5) | 5 | 5 | 7 -> 11 | 28 | 65 | 85 | 100, 190 | 1700 | 85-125 s |
| 5 | 30 (3.0) | 5 | 5 | 8 -> 12 | 30 | 75 | 100 | 130, 240 | 3400 | 110-160 s |
| 6 | 25 (2.5) | 6 | 6 | 9 -> 13 | 32 | 85 | 120 | 160, 300 | 6000 | 135-210 s |

## 3. Files & verification

- `games/supermarket/supermarket_game.gd/.tscn`: movement controller, virtual
  joystick, `PadZone` purchase pads, `QueueFlow` shopper cadence, fixed 100 ms tick,
  shelf stock loop, checkout queue, helpers, win overlay/save/streak/practice/menu.
- `games/supermarket/supermarket_world_view.gd`: checker-tiled shop floor, green
  storefront facade with built and reserved expansion bays, warehouse pallet with
  cardboard boxes, thirteen shelf slots with visible product stock, reserved
  footprints and price tags, checkout desk with cashier + conveyor + register, queue
  lane markers and purchase pads; accepts optional sprite swaps via
  `supermarket_art.gd`.
- `games/supermarket/supermarket_hud_view.gd`: fixed money / carried boxes / market
  level HUD pills drawn on the UI canvas layer.
- `games/supermarket/supermarket_art.gd`: sprite loader/cache with `use_art` flag
  and centered / bottom-centered texture draw helpers.
- `games/supermarket/supermarket_worker_view.gd` (player and stocker variants with
  facing and sprite fallback), `supermarket_customer_view.gd` (shopper with facing,
  groceries and waiting bubble).
- `data/supermarket/difficulty.json`; registry entry `SUPERMARKET TYCOON`;
  `data/schedule.json` preserves the earlier two-, three-, four-, five- and
  six-game segments and appends a seven-game rotation segment from 2027-01-01
  (`["farm","pizzeria","cafeteria","hotel","carwash","bakery","supermarket"]`)
  while keeping `rotation` latest for streak continuity.
- `tests/test_supermarket_generator.gd`: rules/policy/generator/validator suite
  (728 checks, 360-seed sweep, 50-date daily sweep). Locked seed: `supermarket`
  2026-12-28 -> `1081763235`.
- `tests/smoke_supermarket_game.tscn`: daily load + joystick, camera reveal follow
  and full manager visibility at shop edges, warehouse boxes -> shelf stock + BOXES
  pad, shoppers taking shelf stock into the checkout queue (facing), customer walk
  pose reset after advancing, batch checkout/queue cap/serve cooldown, SHELF/EXPAND
  pads and capacity bonuses, cashier + stocker helpers (facing/reset, restock and
  auto-buy), normal-speed bot rounds against the par windows (including difficulty
  6), win confetti + daily save, practice + menu.
- `SaveManager` streaks follow `DailySchedule.previous_occurrence`, keeping farm,
  pizzeria, cafeteria, hotel, carwash, bakery and supermarket streaks continuous
  across the 2027-01-01 seven-game rollout.

## 4. Out of scope (v1)

Multiple product categories/prices, shelf restock timers per product, shopping
lists, discount promotions, unclean spills/cleaner, checkout lanes with separate
queues, dynamic map growth (fixed shop floor with storefront bays), new audio
infrastructure (placeholder SFX reused), AI bitmap art (vector 2.5D drawing only).
