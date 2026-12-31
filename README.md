# Play Tycoon — daily Tycoon mini-games (movement prototype)

Godot 4.8 + GDScript platform for ad-style **Tycoon** resource mini-games. The shared
shell (hub, daily schedule + seeds, per-game save/streak, practice, difficulty menu,
overlays, juice, placeholder SFX, Android release tooling) comes from Play Once a Day;
this repo is for real-time resource games with character movement instead of tap-only
puzzles.

## Games

The daily rotation (`data/schedule.json`) includes **Farm Tycoon** (`farm`), **Pizza
Tycoon** (`pizzeria`), **Cafeteria Tycoon** (`cafeteria`), **Hotel Tycoon** (`hotel`),
**Car Wash Tycoon** (`carwash`), **Bakery Tycoon** (`bakery`), **Supermarket Tycoon**
(`supermarket`), **Carpentry Tycoon** (`carpentry`), **Laundry Tycoon** (`laundry`) and
**Gas Station Tycoon** (`gasstation`), cycling by day. All have daily + practice modes and
reuse the shared shell. Daily streaks follow each game's scheduled appearances. Rotation
changes are date-stamped in `data/schedule.json` (`rotations` segments), so past daily
assignments and saved streaks stay continuous across the switch (the 3-game cycle starts
on 2026-12-30, the 4-game cycle on 2026-12-31 and the 10-game cycle on 2027-01-01).

## Farm Tycoon (first game, prototype)

Drive the farmer with the **virtual joystick** (press and drag anywhere below the HUD):

- Harvest ripe **wheat** from the field plots (they regrow) — the carry bag holds 4 items.
- Drop carried wheat at the **feed bin** to turn it into chicken feed.
- Chickens eat feed and lay **eggs** in the nests; walk over an egg to pick it up.
- Drop carried eggs in the **crate at the market stall**. A **queue of customers** walks
  in from the right and waits in line; serving them pays the egg price (reaching the coin
  goal wins).
- **In-world purchase pads**: free upgrade spots show a blue pad with a down arrow and
  its name + price right where the upgrade will happen (walk onto it to buy; one
  purchase per entry; the pad disappears once bought):
  - `CHICKEN` pad by the barn buys the next chicken up to the coop cap;
  - `COOP` pad marks the next barn wing spot and buys the next coop tier (nests, chicken
    room and the actual wing art appear where the pad was);
  - `FARMHAND` pad by the wheat field hires the feed worker: automates wheat (harvests
    ripe plots and fills the feed bin);
  - `COLLECTOR` pad by the nests hires the egg worker: picks eggs and delivers them to
    the stall crate;
  - `SELLER` pad by the market stall hires the vendor: stands behind the counter and
    serves the customer queue automatically from the crate.

Daily seeds, practice mode, difficulty menu (1–6, daily default 4, practice default 3),
win overlay, streak and saves reuse the shared shell. Level economy (goal, prices, coop
costs) still comes from the validated `FarmGenerator`. See `docs/design/farm.md` §7.

## Pizza Tycoon (second game, prototype)

Drive the pizzaiolo with the **virtual joystick**:

- Harvest ripe **tomatoes** from the garden plots (they regrow) — the carry bag holds 4
  items shared with pizzas.
- Drop carried tomatoes at the **prep table** to make **sauce**.
- **Ovens** bake pizzas from sauce on a timer (`bake_ticks`); cooked pizzas wait on the
  **pass** boards. Walk over a ready pizza to pick it up.
- Drop carried pizzas at the **service counter**. Customers queue in front; serving pays
  `pizza_value` coins (reaching the coin goal wins).
- **In-world purchase pads**: `OVEN` buys the next oven up to the kitchen cap; `KITCHEN`
  buys the next kitchen expansion (more ovens, pass slots and carry capacity); `GARDENER`
  hires the tomato worker, `RUNNER` the pizza deliverer, `CASHIER` the counter server.

Economy/level generation comes from `PizzeriaGenerator` (`data/pizzeria/difficulty.json`,
same 6-level ladder and par contract as Farm). The generated 20-sprite AI kit lives in
`games/pizzeria/assets/` behind `pizzeria_art.gd` (`use_art` flag, vector fallback when
a texture is missing). See `docs/design/pizzeria.md`.

## Cafeteria Tycoon (third game, prototype)

Drive the barista with the **virtual joystick**:

- Harvest ripe **coffee beans** from the planter plots (they regrow) — the carry bag holds
  4 items shared with cups (+2 per cafe upgrade).
- Drop carried beans at the **grinder** to make **grounds**.
- **Espresso machines** brew coffee from grounds on a timer (`brew_ticks`); brewed cups
  wait on the **pickup bar**. Walk over a cup to pick it up.
- Drop carried cups at the **service counter** for **takeaway customers** in the queue.
- **Dine-in tables**: guests walk to free clean tables and show a coffee bubble. Carry a
  cup to a waiting table to serve it (pays `coffee_value + 5` tip). When the guest leaves,
  the table becomes **dirty** — stand near it for a second to wipe it clean, or hire the
  cleaner; dirty tables cannot seat new guests.
- **Purchase pads**: `MACHINE` buys the next espresso machine; `UPGRADE` expands the cafe
  (machines capacity, pickup slots, carry capacity and a new table); `PICKER` harvests
  beans, `BARISTA` moves cups to the counter and serves tables, `CASHIER` serves the
  takeaway queue, `CLEANER` cleans dirty tables.

Economy/level generation comes from `CafeteriaGenerator` (`data/cafeteria/difficulty.json`,
same 6-level ladder and par contract). The cafe also uses the local AI isometric sprite
kit committed under `games/cafeteria/assets/`; set `CafeteriaArt.use_art = false` to force
the vector pass. See `docs/design/cafeteria.md`.

## Hotel Tycoon (fourth game, prototype)

Drive the hotel manager with the **virtual joystick**:

- **Guests** queue at **reception**. Standing at the desk rents the front guest a free
  clean room (`room_rate` coins). After `STAY_TICKS` the guest checks out and leaves the
  room **dirty**.
- **Clean rooms**: stand near a dirty room to wipe it clean (`CLEAN_TICKS`). A cleaned
  room is still `needs_tp` — the **bathroom has no toilet paper** — and cannot be rented.
- **Toilet paper**: pick rolls up at the housekeeping cart (2 carried, +1 per hotel
  expansion) and place one in the room's bathroom point to make it rentable again.
- **Expand**: `EXPAND` grows the hotel (more room slots, bigger carry, new facade wing)
  and **dynamically extends the playable map**; `BUILD` buys the next room up to the cap.
  `CLEANER` cleans dirty rooms, `ATTENDANT` restocks toilet paper, `RECEPTION` rents
  rooms to waiting guests automatically.

Economy/level generation comes from `HotelGenerator` (`data/hotel/difficulty.json`, same
6-level ladder and par contract). The generated 18-sprite isometric kit lives in
`games/hotel/assets/` behind `hotel_art.gd` (set `HotelArt.use_art = false` to compare with
the vector fallback). See `docs/design/hotel.md` and `docs/design/art-pipeline.md`.

## Car Wash Tycoon (fifth game, prototype)

Drive the car wash crew with the **virtual joystick**:

- Cars drive in from the right and wait on the **queue road**. Walk to an empty bay's
  entry station to load the front car (the attendant helper loads automatically).
- Every car is washed through four ordered stages — **PRE-RINSE**, **SOAP**, **RINSE**,
  **POLISH** — by standing at the glowing station matching the car's current stage. Each
  station fills a progress timer; stages cannot be skipped, and progress holds while you
  walk between stations. The car pays `car_value` (plus cashier bonus) when POLISH ends.
- **Purchase pads** (bottom row): `BAY` buys the next wash bay up to the bay cap; `EQUIP`
  upgrades the wash equipment (each tier shortens every stage by 1 work tick and adds +1
  queue slot); `DETAILER` auto-works an active bay every 2 ticks; `ATTENDANT` auto-loads
  queued cars into empty bays; `CASHIER` opens the toll booth and adds +5 per car.
- Multiple bays let the player and detailer work two cars in parallel; unbuilt lanes are
  drawn as outlines and become full wash lanes when bought.

Economy/level generation comes from `CarwashGenerator` (`data/carwash/difficulty.json`,
6-level ladder, daily default 4, practice default 3). The 17-sprite isometric art
kit lives in `games/carwash/assets/` and loads behind `CarwashArt`;
set `CarwashArt.use_art = false` to force the vector pass. See
`docs/design/carwash.md` and `docs/design/art-pipeline.md`.

## Bakery Tycoon (sixth game, prototype)

Drive the baker with the **virtual joystick** through two-stage bread making:

- **Prep dough** at the prep table: standing there fills free **proofing trays** with
  dough portions (dough starts at 10; refill bags at the flour sacks when low and you
  have coins). The carry bag holds 4 items shared between proofed dough and baked
  loaves (+2 per bakery upgrade).
- **Proofing**: trays rise over `proof_ticks`; a puffed tray with a check badge is
  **proofed** and waits safely (no burn/over-proof fail states). Walk to a proofed tray
  to pick it up into the carry bag.
- **Baking**: carry proofed dough to a free **oven** to start the `bake_ticks` timer.
  When the oven finishes, pick up the golden loaf (it waits safely until collected).
  Walking up to a finished oven while carrying proofed dough swaps the loaf into your bag
  and loads the dough into the freed oven.
- **Display baskets & counter**: drop baked loaves at the glass counter up to the
  display capacity (base 4-6, +2 per upgrade). Customers queue in front; serving at the
  counter or hiring the cashier pays `bread_value` coins per loaf (reaching the goal
  wins).
- **Purchase pads**: `OVEN` buys the next oven, `PROOF` the next proofing tray,
  `UPGRADE` expands the bakery (oven/proof caps, display slots, carry capacity and new
  facade bay), `BAKER` automates prep + proofed-to-oven moves + dough restocking,
  `PACKER` moves baked loaves to the display, `CASHIER` serves the queue.

Economy/level generation comes from `BakeryGenerator` (`data/bakery/difficulty.json`,
same 6-level ladder and par contract). Uses the committed AI sprite kit in
`games/bakery/assets/` through `bakery_art.gd`, with the 2.5D vector drawing as
fallback (`BakeryArt.use_art = false` forces vector). See `docs/design/bakery.md`.

## Supermarket Tycoon (seventh game, prototype)

Drive the market manager with the **virtual joystick**:

- Pick up **product boxes** at the **warehouse** (carry capacity 4, +1 per market
  expansion). Walk next to a **shelf** to drop boxes into its stock up to the shelf
  capacity; the shelf art fills with visible products as stock rises.
- **Shoppers** walk in (faster with more shelves), take one item from a stocked
  shelf (decrementing shelf stock) and join the **checkout queue**. Stand at
  **checkout** to batch-serve the arrived queue for `item_value` coins per shopper,
  or hire the cashier. The queue is capped and serving has a short cooldown.
- **Purchase pads**: `BOXES` buys a warehouse box batch; `EXPAND` grows the market
  (+2 max shelves, +1 shelf capacity, +2 queue capacity, +1 carry capacity and a new
  storefront bay); `SHELF` buys the next shelving unit once expanded; `STOCKER` carries
  boxes from the warehouse to shelves (and auto-buys batches when low); `CASHIER`
  serves the checkout queue automatically.

The market uses the committed isometric AI sprite kit in
`games/supermarket/assets/` (with the 2.5D vector pass as fallback).

Economy/level generation comes from `SupermarketGenerator`
(`data/supermarket/difficulty.json`, same 6-level ladder and par contract). See
`docs/design/supermarket.md`.

## Carpentry Tycoon (eighth game, prototype)

Drive the carpenter with the **virtual joystick**:

- Harvest **logs** from regrowing timber plots, drop them at the **sawmill** to saw
  **planks** into the rack, and walk the planks to the **workbenches** to craft furniture
  on a timer. Pick finished furniture and drop it at the **delivery counter**; a customer
  queue buys it. Log, plank and furniture carries are separate buffers shown in the HUD.
- **Purchase pads**: `WORKBENCH` buys the next bench, `WORKSHOP` expands the workshop
  (bench cap, plank rack, counter, carries and facade bay), `LOGGER` harvests timber,
  `SAWYER` saws planks, `RUNNER` delivers furniture and `CASHIER` serves the queue.

Economy/level generation comes from `CarpentryGenerator` (`data/carpentry/difficulty.json`).
Isometric AI sprites live in `games/carpentry/assets/` and swap in behind
`carpentry_art.gd`; missing textures keep the vector fallback. See
`docs/design/carpentry.md`.

## Laundry Tycoon (ninth game, prototype)

Drive the laundromat attendant with the **virtual joystick**:

- Pick **dirty laundry bags** from the refilling drop-off baskets, load **washers** with
  soap, move wet laundry into **dryers**, fold dry laundry at the **folding table**, then
  drop folded stacks at the **service counter** for the customer queue. Washer and dryer
  are two sequential timed stages with swap-on-pickup.
- **Purchase pads**: `MACHINE` buys the next washer, `EXPAND` adds washers, dryers,
  display capacity and carry, while `PICKER`, `RUNNER`, `FOLDER` and `CASHIER` automate
  the four stages.
- **Sprite kit**: AI-generated isometric sprites in `games/laundry/assets/` with the
  existing 2.5D vector pass as automatic fallback (`docs/design/art-pipeline.md`).

Economy/level generation comes from `LaundryGenerator` (`data/laundry/difficulty.json`).
See `docs/design/laundry.md`.

## Gas Station Tycoon (tenth game, prototype)

Drive the station attendant with the **virtual joystick**:

- Cars queue on the road and are loaded into free **fuel pumps** (consuming **tanker
  fuel**). Stand at a pump to fill the car's tank (per-car progress bar), then collect
  payment at the pump or at the **kiosk** to free it. Refill the tanker in batches when it
  runs low.
- **Purchase pads**: `PUMP` builds the next pump, `CANOPY` adds pump cap, queue slot,
  tank capacity and a pump bay, `ATTENDANT` works pumps, `CASHIER` collects payment with
  a bonus and `SUPPLIER` restocks the tanker automatically.

Economy/level generation comes from `GasstationGenerator` (`data/gasstation/difficulty.json`).
The 11-asset AI sprite kit (kiosk, tanker, pump, pad, crew front/back, car) lives in
`games/gasstation/assets/` and is wired behind `gasstation_art.gd` with the vector pass
kept as fallback (`GasstationArt.use_art = false` forces vector).
See `docs/design/gasstation.md`.

## Run

```bash
godot --path .
```

Requires Godot 4.8 (binary at `~/.local/bin/godot` on this machine).

## Tests

```bash
# pure / headless
godot --headless --path . -s tests/test_farm_generator.gd      # farm level economy: rules, policy, generator, validator, 360 seeds
godot --headless --path . -s tests/test_pizzeria_generator.gd  # pizzeria level economy: rules, policy, generator, validator, 360 seeds
godot --headless --path . -s tests/test_cafeteria_generator.gd # cafeteria level economy: rules, policy, generator, validator, 360 seeds
godot --headless --path . -s tests/test_hotel_generator.gd     # hotel level economy: rules, policy, generator, validator, 360 seeds
godot --headless --path . -s tests/test_carwash_generator.gd   # carwash level economy: rules, policy, generator, validator, 360 seeds
godot --headless --path . -s tests/test_bakery_generator.gd    # bakery level economy: rules, policy, generator, validator, 360 seeds
godot --headless --path . -s tests/test_supermarket_generator.gd # supermarket level economy: rules, policy, generator, validator, 360 seeds
godot --headless --path . -s tests/test_carpentry_generator.gd # carpentry level economy: rules, policy, generator, validator, 360 seeds
godot --headless --path . -s tests/test_laundry_generator.gd   # laundry level economy: rules, policy, generator, validator, 360 seeds
godot --headless --path . -s tests/test_gasstation_generator.gd # gasstation level economy: rules, policy, generator, validator, 360 seeds
godot --headless --path . -s tests/test_schedule.gd            # registry, rotation history, locked seeds

# scene smoke tests (autoloads + real scenes)
godot --headless --path . tests/smoke_farm_game.tscn        # joystick math, wheat->feed->eggs->sell, signposts, win/save, practice, menu
godot --headless --path . tests/smoke_pizzeria_game.tscn    # tomatoes->sauce->pizza->serve, pads, workers, win/save, practice, menu
godot --headless --path . tests/smoke_cafeteria_game.tscn   # beans->grounds->coffee, tables & cleaning, pads, helpers, win/save, practice, menu
godot --headless --path . tests/smoke_hotel_game.tscn       # reception rental, room cleaning + toilet paper, dynamic map, pads, helpers, win/save, practice, menu
godot --headless --path . tests/smoke_carwash_game.tscn     # sprite kit/fallback, car queue, 4-stage wash workflow, bays/equipment pads, helpers, win/save, practice, menu
godot --headless --path . tests/smoke_bakery_game.tscn      # dough->proof->oven->baskets, display/queue selling, pads, helpers, win/save, practice, menu
godot --headless --path . tests/smoke_supermarket_game.tscn # warehouse boxes -> shelf stock, shoppers -> checkout queue, pads, helpers, win/save, practice, menu
godot --headless --path . tests/smoke_carpentry_game.tscn   # logs->planks->furniture crafting chain, pads, helpers, win/save, practice, menu
godot --headless --path . tests/smoke_laundry_game.tscn     # dirty->wash->dry->fold->counter chain, pads, helpers, win/save, practice, menu
godot --headless --path . tests/smoke_gasstation_game.tscn  # car queue, pump fill/pay, tanker fuel, pads, helpers, win/save, practice, menu

# visual QA preview
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game farm --date 2026-12-28 --out /tmp/opencode/farm.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game pizzeria --date 2026-12-28 --out /tmp/opencode/pizzeria.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game cafeteria --date 2026-12-28 --out /tmp/opencode/cafeteria.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game hotel --date 2026-12-28 --out /tmp/opencode/hotel.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game carwash --date 2026-12-28 --out /tmp/opencode/carwash.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game bakery --date 2026-12-28 --out /tmp/opencode/bakery.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game supermarket --date 2026-12-28 --out /tmp/opencode/supermarket.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game carpentry --date 2026-12-28 --out /tmp/opencode/carpentry.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game laundry --date 2026-12-28 --out /tmp/opencode/laundry.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game gasstation --date 2026-12-28 --out /tmp/opencode/gasstation.png
```

## Layout

```
core/                 daily_seed, daily_schedule, game_registry, game_session,
                      save_manager, audio_manager, tycoon_math
games/farm/           farm_*_view.gd (world, chicken, egg, worker, customer), farm_game.gd,
                      level economy: farm_rules / farm_policy / farm_generator / farm_validator
games/pizzeria/       pizzeria_*_view.gd (world, oven, pizza, worker, customer), pizzeria_game.gd,
                      level economy: pizzeria_rules / pizzeria_policy / pizzeria_generator / pizzeria_validator
games/cafeteria/      cafeteria_*_view.gd (world, machine, cup, worker, customer), cafeteria_game.gd,
                      level economy: cafeteria_rules / cafeteria_policy / cafeteria_generator / cafeteria_validator
games/cafeteria/assets/ generated isometric sprite PNGs + .import sidecars
games/hotel/          hotel_world_view.gd, hotel_game.gd, hotel_worker_view.gd, hotel_customer_view.gd,
                      level economy: hotel_rules / hotel_policy / hotel_generator / hotel_validator
games/carwash/        carwash_world_view.gd, carwash_game.gd, carwash_car_view.gd,
                      carwash_customer_view.gd, carwash_worker_view.gd,
                      level economy: carwash_rules / carwash_policy / carwash_generator / carwash_validator
games/bakery/         assets/ (23 AI sprite PNGs + .import), bakery_world_view.gd,
                      bakery_game.gd, bakery_dough_view.gd, bakery_oven_view.gd,
                      bakery_bread_view.gd, bakery_worker_view.gd, bakery_customer_view.gd,
                      level economy: bakery_rules / bakery_policy / bakery_generator / bakery_validator
games/supermarket/    supermarket_world_view.gd, supermarket_game.gd, supermarket_worker_view.gd,
                      supermarket_customer_view.gd,
                      level economy: supermarket_rules / supermarket_policy /
                      supermarket_generator / supermarket_validator
games/carpentry/      carpentry_world_view.gd, carpentry_game.gd, carpentry_plot_view.gd,
                      carpentry_workbench_view.gd, carpentry_worker_view.gd,
                      carpentry_customer_view.gd, level economy: carpentry_* modules
games/laundry/        laundry_world_view.gd, laundry_game.gd, laundry_bundle_view.gd,
                      laundry_worker_view.gd, laundry_customer_view.gd, assets/ (AI sprite kit),
                      level economy: laundry_* modules
games/gasstation/     gasstation_world_view.gd, gasstation_game.gd, gasstation_car_view.gd,
                      gasstation_worker_view.gd, gasstation_art.gd,
                      assets/ (11 sprite PNGs + .import), level economy: gasstation_* modules
data/farm/            difficulty.json (6 levels; daily default 4, practice default 3)
data/pizzeria/        difficulty.json (6 levels; daily default 4, practice default 3)
data/cafeteria/       difficulty.json (6 levels; daily default 4, practice default 3)
data/hotel/           difficulty.json (6 levels; daily default 4, practice default 3)
data/carwash/         difficulty.json (6 levels; daily default 4, practice default 3)
data/bakery/          difficulty.json (6 levels; daily default 4, practice default 3)
data/supermarket/     difficulty.json (6 levels; daily default 4, practice default 3)
data/carpentry/       difficulty.json (6 levels; daily default 4, practice default 3)
data/laundry/         difficulty.json (6 levels; daily default 4, practice default 3)
data/gasstation/      difficulty.json (6 levels; daily default 4, practice default 3)
scripts/world/        shared joystick_view, queue_flow, pad_zone
scenes/               home.* (hub)
scripts/ui/           arcade_style, arcade_backdrop, arcade_surface, ui_style,
                      win_overlay, stuck_overlay, hamburger_menu, menu_button
scripts/fx/           juice.gd
tests/                headless + scene smoke suites
tools/                capture_preview, build_android_release.sh, publish_release.sh
docs/                 design/farm.md, design/pizzeria.md, design/cafeteria.md, design/hotel.md,
                      design/carwash.md, design/bakery.md, design/supermarket.md,
                      design/carpentry.md, design/laundry.md, design/gasstation.md,
                      release-android.md
```

## Android release

Same one-command flow as Play Once a Day on `main`:

```bash
export GODOT_BIN="$HOME/.local/bin/godot"
tools/publish_release.sh -y 0.1.0
```

The default keystore settings reuse `~/.android-keys/playonceaday-release.jks` (same
developer key, different package `com.oriolpiera.playtycoon`); override the
`GODOT_ANDROID_KEYSTORE_RELEASE_*` env vars if you want a separate key. GitHub Actions
needs the `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD` and `ANDROID_KEY_ALIAS`
repo secrets before the release workflow can build. See `docs/release-android.md`.
