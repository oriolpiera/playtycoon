<p align="center">
  <img src="assets/logo/icon.png" alt="Play Tycoon logo" width="140">
</p>

<h1 align="center">Play Tycoon</h1>

<h3 align="center">Daily tycoon mini-games you move around with a virtual joystick.</h3>

<p align="center">
  <a href="https://github.com/oriolpiera/playtycoon/releases/latest"><img src="https://img.shields.io/badge/Download-Latest_Release-2EA44F?style=for-the-badge&logo=github&logoColor=white" alt="Download the latest release"></a>
  <a href="https://github.com/oriolpiera/playtycoon/actions/workflows/tests.yml"><img src="https://img.shields.io/badge/Tests-GitHub_Actions-2088FF?style=for-the-badge&logo=githubactions&logoColor=white" alt="Tests"></a>
</p>

<p align="center">
  <a href="https://github.com/oriolpiera/playtycoon/actions/workflows/tests.yml"><img src="https://github.com/oriolpiera/playtycoon/actions/workflows/tests.yml/badge.svg?branch=main" alt="CI"></a>
  <img src="https://img.shields.io/badge/Godot-4.8-478CBF?logo=godotengine&logoColor=white" alt="Godot 4.8">
  <img src="https://img.shields.io/badge/GDScript-100%25-478CBF?logo=godotengine&logoColor=white" alt="GDScript">
  <img src="https://img.shields.io/badge/Android-supported-3DDC84?logo=android&logoColor=white" alt="Android: supported">
  <img src="https://img.shields.io/badge/License-AGPL--3.0-blue" alt="License: AGPL-3.0">
</p>

<p align="center">
  <img src="assets/screenshots/home.png" alt="Play Tycoon home screen with the daily game and practice list" width="240">
  <img src="assets/screenshots/farm.png" alt="Farm Tycoon gameplay" width="240">
  <img src="assets/screenshots/pizzeria.png" alt="Pizza Tycoon gameplay" width="240">
</p>

<p align="center">
  <img src="assets/screenshots/cafeteria.png" alt="Cafeteria Tycoon gameplay" width="150">
  <img src="assets/screenshots/hotel.png" alt="Hotel Tycoon gameplay" width="150">
  <img src="assets/screenshots/carwash.png" alt="Car Wash Tycoon gameplay" width="150">
  <img src="assets/screenshots/bakery.png" alt="Bakery Tycoon gameplay" width="150">
</p>

<p align="center">
  <img src="assets/screenshots/supermarket.png" alt="Supermarket Tycoon gameplay" width="150">
  <img src="assets/screenshots/carpentry.png" alt="Carpentry Tycoon gameplay" width="150">
  <img src="assets/screenshots/laundry.png" alt="Laundry Tycoon gameplay" width="150">
  <img src="assets/screenshots/gasstation.png" alt="Gas Station Tycoon gameplay" width="150">
</p>

---

**Play Tycoon** is a tiny daily game built with **Godot 4.8 + GDScript**. Every day a different **Tycoon** resource mini-game takes the spotlight: you drive your character with a **virtual joystick**, harvest or fetch resources, run them through a production chain, and sell them to a queue of customers — an elapsed timer tracks your run, and reaching the coin goal wins.

- **One new daily challenge:** a deterministic seed per date, a daily streak that follows each game's scheduled appearances, and a difficulty ladder of 6 levels (daily default 4, practice default 3).
- **Practice anytime:** all ten games are playable in practice mode, with free seeds, at any difficulty.
- **Real movement gameplay:** in-world purchase pads, workers you can hire, timed production stages, and procedurally generated levels validated across hundreds of seeds.
- **Isometric AI sprite kits:** each game ships its own generated sprite set, with a vector-drawing fallback when a texture is missing.
- **Shared shell:** hub, overlays, juice, placeholder SFX and one-command Android release tooling.

The shared shell (hub, daily schedule + seeds, per-game save/streak, practice, difficulty menu, overlays, juice, placeholder SFX, Android release tooling) comes from **Play Once a Day**; this repo is for real-time resource games with character movement instead of tap-only puzzles.

---

## How to Play

> [!NOTE]
> Play Tycoon is still a prototype. The daily rotation and all ten games are playable, and the economy/level generation is already deterministic and tested.

### Option 1: Download the Android release

Go to the **[Latest Release](https://github.com/oriolpiera/playtycoon/releases/latest)** and install the APK on your Android device (package `com.oriolpiera.playtycoon`).

### Option 2: Run from source with Godot

Requires **Godot 4.8** (the project uses `GL Compatibility`):

```bash
godot --path .
```

### How a daily works

1. Open the app and press **Play Daily** — the hub shows today's game and your streak.
2. Move with the **virtual joystick** (press and drag anywhere below the HUD).
3. Follow the chain shown in-game: collect resources, process them at the right station, and sell at the counter.
4. Walk onto blue **purchase pads** to buy upgrades and hire helpers (`CHICKEN`, `COOP`, `FARMHAND`, …).
5. Reach the coin goal to win the day and keep the streak alive; the elapsed time is saved as your result.

The daily rotation lives in `data/schedule.json` as date-stamped `rotations` segments, so past daily assignments and saved streaks stay continuous across rotation changes (the 3-game cycle starts on 2026-12-30, the 4-game cycle on 2026-12-31 and the 10-game cycle on 2027-01-01).

---

## The Games

Every game has daily + practice modes, its own 6-level `difficulty.json` economy, its own level generator/validator, headless tests, a scene smoke test, and a design doc under `docs/design/`.

<details>
<summary><b>Farm Tycoon (first game, prototype)</b></summary>

Drive the farmer with the **virtual joystick** (press and drag anywhere below the HUD):

- Harvest ripe **wheat** from the field plots (they regrow) — the carry bag holds 4 items.
- Drop carried wheat at the **feed bin** to turn it into chicken feed.
- Chickens eat feed and lay **eggs** in the nests; walk over an egg to pick it up.
- Drop carried eggs in the **crate at the market stall**. A **queue of customers** walks in from the right and waits in line; serving them pays the egg price (reaching the coin goal wins).
- **In-world purchase pads**: free upgrade spots show a blue pad with a down arrow and its name + price right where the upgrade will happen (walk onto it to buy; one purchase per entry; the pad disappears once bought):
  - `CHICKEN` pad by the barn buys the next chicken up to the coop cap;
  - `COOP` pad marks the next barn wing spot and buys the next coop tier (nests, chicken room and the actual wing art appear where the pad was);
  - `FARMHAND` pad by the wheat field hires the feed worker: automates wheat (harvests ripe plots and fills the feed bin);
  - `COLLECTOR` pad by the nests hires the egg worker: picks eggs and delivers them to the stall crate;
  - `SELLER` pad by the market stall hires the vendor: stands behind the counter and serves the customer queue automatically from the crate.

Economy/level generation comes from `FarmGenerator`. See [`docs/design/farm.md`](docs/design/farm.md) §7.

</details>

<details>
<summary><b>Pizza Tycoon (second game, prototype)</b></summary>

Drive the pizzaiolo with the **virtual joystick**:

- Harvest ripe **tomatoes** from the garden plots (they regrow) — the carry bag holds 4 items shared with pizzas.
- Drop carried tomatoes at the **prep table** to make **sauce**.
- **Ovens** bake pizzas from sauce on a timer (`bake_ticks`); cooked pizzas wait on the **pass** boards. Walk over a ready pizza to pick it up.
- Drop carried pizzas at the **service counter**. Customers queue in front; serving pays `pizza_value` coins (reaching the coin goal wins).
- **In-world purchase pads**: `OVEN` buys the next oven up to the kitchen cap; `KITCHEN` buys the next kitchen expansion (more ovens, pass slots and carry capacity); `GARDENER` hires the tomato worker, `RUNNER` the pizza deliverer, `CASHIER` the counter server.

Economy/level generation comes from `PizzeriaGenerator` (`data/pizzeria/difficulty.json`, same 6-level ladder and par contract as Farm). The generated 20-sprite AI kit lives in `games/pizzeria/assets/` behind `pizzeria_art.gd` (`use_art` flag, vector fallback when a texture is missing). See [`docs/design/pizzeria.md`](docs/design/pizzeria.md).

</details>

<details>
<summary><b>Cafeteria Tycoon (third game, prototype)</b></summary>

Drive the barista with the **virtual joystick**:

- Harvest ripe **coffee beans** from the planter plots (they regrow) — the carry bag holds 4 items shared with cups (+2 per cafe upgrade).
- Drop carried beans at the **grinder** to make **grounds**.
- **Espresso machines** brew coffee from grounds on a timer (`brew_ticks`); brewed cups wait on the **pickup bar**. Walk over a cup to pick it up.
- Drop carried cups at the **service counter** for **takeaway customers** in the queue.
- **Dine-in tables**: guests walk to free clean tables and show a coffee bubble. Carry a cup to a waiting table to serve it (pays `coffee_value + 5` tip). When the guest leaves, the table becomes **dirty** — stand near it for a second to wipe it clean, or hire the cleaner; dirty tables cannot seat new guests.
- **Purchase pads**: `MACHINE` buys the next espresso machine; `UPGRADE` expands the cafe (machines capacity, pickup slots, carry capacity and a new table); `PICKER` harvests beans, `BARISTA` moves cups to the counter and serves tables, `CASHIER` serves the takeaway queue, `CLEANER` cleans dirty tables.

Economy/level generation comes from `CafeteriaGenerator` (`data/cafeteria/difficulty.json`, same 6-level ladder and par contract). The cafe also uses the local AI isometric sprite kit committed under `games/cafeteria/assets/`; set `CafeteriaArt.use_art = false` to force the vector pass. See [`docs/design/cafeteria.md`](docs/design/cafeteria.md).

</details>

<details>
<summary><b>Hotel Tycoon (fourth game, prototype)</b></summary>

Drive the hotel manager with the **virtual joystick**:

- **Guests** queue at **reception**. Standing at the desk rents the front guest a free clean room (`room_rate` coins). After `STAY_TICKS` the guest checks out and leaves the room **dirty**.
- **Clean rooms**: stand near a dirty room to wipe it clean (`CLEAN_TICKS`). A cleaned room is still `needs_tp` — the **bathroom has no toilet paper** — and cannot be rented.
- **Toilet paper**: pick rolls up at the housekeeping cart (2 carried, +1 per hotel expansion) and place one in the room's bathroom point to make it rentable again.
- **Expand**: `EXPAND` grows the hotel (more room slots, bigger carry, new facade wing) and **dynamically extends the playable map**; `BUILD` buys the next room up to the cap. `CLEANER` cleans dirty rooms, `ATTENDANT` restocks toilet paper, `RECEPTION` rents rooms to waiting guests automatically.

Economy/level generation comes from `HotelGenerator` (`data/hotel/difficulty.json`, same 6-level ladder and par contract). The generated 18-sprite isometric kit lives in `games/hotel/assets/` behind `hotel_art.gd` (set `HotelArt.use_art = false` to compare with the vector fallback). See [`docs/design/hotel.md`](docs/design/hotel.md) and [`docs/design/art-pipeline.md`](docs/design/art-pipeline.md).

</details>

<details>
<summary><b>Car Wash Tycoon (fifth game, prototype)</b></summary>

Drive the car wash crew with the **virtual joystick**:

- Cars drive in from the right and wait on the **queue road**. Walk to an empty bay's entry station to load the front car (the attendant helper loads automatically).
- Every car is washed through four ordered stages — **PRE-RINSE**, **SOAP**, **RINSE**, **POLISH** — by standing at the glowing station matching the car's current stage. Each station fills a progress timer; stages cannot be skipped, and progress holds while you walk between stations. The car pays `car_value` (plus cashier bonus) when POLISH ends.
- **Purchase pads** (bottom row): `BAY` buys the next wash bay up to the bay cap; `EQUIP` upgrades the wash equipment (each tier shortens every stage by 1 work tick and adds +1 queue slot); `DETAILER` auto-works an active bay every 2 ticks; `ATTENDANT` auto-loads queued cars into empty bays; `CASHIER` opens the toll booth and adds +5 per car.
- Multiple bays let the player and detailer work two cars in parallel; unbuilt lanes are drawn as outlines and become full wash lanes when bought.

Economy/level generation comes from `CarwashGenerator` (`data/carwash/difficulty.json`, 6-level ladder, daily default 4, practice default 3). The 17-sprite isometric art kit lives in `games/carwash/assets/` and loads behind `CarwashArt`; set `CarwashArt.use_art = false` to force the vector pass. See [`docs/design/carwash.md`](docs/design/carwash.md) and [`docs/design/art-pipeline.md`](docs/design/art-pipeline.md).

</details>

<details>
<summary><b>Bakery Tycoon (sixth game, prototype)</b></summary>

Drive the baker with the **virtual joystick** through two-stage bread making:

- **Prep dough** at the prep table: standing there fills free **proofing trays** with dough portions (dough starts at 10; refill bags at the flour sacks when low and you have coins). The carry bag holds 4 items shared between proofed dough and baked loaves (+2 per bakery upgrade).
- **Proofing**: trays rise over `proof_ticks`; a puffed tray with a check badge is **proofed** and waits safely (no burn/over-proof fail states). Walk to a proofed tray to pick it up into the carry bag.
- **Baking**: carry proofed dough to a free **oven** to start the `bake_ticks` timer. When the oven finishes, pick up the golden loaf (it waits safely until collected). Walking up to a finished oven while carrying proofed dough swaps the loaf into your bag and loads the dough into the freed oven.
- **Display baskets & counter**: drop baked loaves at the glass counter up to the display capacity (base 4-6, +2 per upgrade). Customers queue in front; serving at the counter or hiring the cashier pays `bread_value` coins per loaf (reaching the goal wins).
- **Purchase pads**: `OVEN` buys the next oven, `PROOF` the next proofing tray, `UPGRADE` expands the bakery (oven/proof caps, display slots, carry capacity and new facade bay), `BAKER` automates prep + proofed-to-oven moves + dough restocking, `PACKER` moves baked loaves to the display, `CASHIER` serves the queue.

Economy/level generation comes from `BakeryGenerator` (`data/bakery/difficulty.json`, same 6-level ladder and par contract). Uses the committed AI sprite kit in `games/bakery/assets/` through `bakery_art.gd`, with the 2.5D vector drawing as fallback (`BakeryArt.use_art = false` forces vector). See [`docs/design/bakery.md`](docs/design/bakery.md).

</details>

<details>
<summary><b>Supermarket Tycoon (seventh game, prototype)</b></summary>

Drive the market manager with the **virtual joystick**:

- Pick up **product boxes** at the **warehouse** (carry capacity 4, +1 per market expansion). Walk next to a **shelf** to drop boxes into its stock up to the shelf capacity; the shelf art fills with visible products as stock rises.
- **Shoppers** walk in (faster with more shelves), take one item from a stocked shelf (decrementing shelf stock) and join the **checkout queue**. Stand at **checkout** to batch-serve the arrived queue for `item_value` coins per shopper, or hire the cashier. The queue is capped and serving has a short cooldown.
- **Purchase pads**: `BOXES` buys a warehouse box batch; `EXPAND` grows the market (+2 max shelves, +1 shelf capacity, +2 queue capacity, +1 carry capacity and a new storefront bay); `SHELF` buys the next shelving unit once expanded; `STOCKER` carries boxes from the warehouse to shelves (and auto-buys batches when low); `CASHIER` serves the checkout queue automatically.

The market uses the committed isometric AI sprite kit in `games/supermarket/assets/` (with the 2.5D vector pass as fallback).

Economy/level generation comes from `SupermarketGenerator` (`data/supermarket/difficulty.json`, same 6-level ladder and par contract). See [`docs/design/supermarket.md`](docs/design/supermarket.md).

</details>

<details>
<summary><b>Carpentry Tycoon (eighth game, prototype)</b></summary>

Drive the carpenter with the **virtual joystick**:

- Harvest **logs** from regrowing timber plots, drop them at the **sawmill** to saw **planks** into the rack, and walk the planks to the **workbenches** to craft furniture on a timer. Pick finished furniture and drop it at the **delivery counter**; a customer queue buys it. Log, plank and furniture carries are separate buffers shown in the HUD.
- **Purchase pads**: `WORKBENCH` buys the next bench, `WORKSHOP` expands the workshop (bench cap, plank rack, counter, carries and facade bay), `LOGGER` harvests timber, `SAWYER` saws planks, `RUNNER` delivers furniture and `CASHIER` serves the queue.

Economy/level generation comes from `CarpentryGenerator` (`data/carpentry/difficulty.json`). Isometric AI sprites live in `games/carpentry/assets/` and swap in behind `carpentry_art.gd`; missing textures keep the vector fallback. See [`docs/design/carpentry.md`](docs/design/carpentry.md).

</details>

<details>
<summary><b>Laundry Tycoon (ninth game, prototype)</b></summary>

Drive the laundromat attendant with the **virtual joystick**:

- Pick **dirty laundry bags** from the refilling drop-off baskets, load **washers** with soap, move wet laundry into **dryers**, fold dry laundry at the **folding table**, then drop folded stacks at the **service counter** for the customer queue. Washer and dryer are two sequential timed stages with swap-on-pickup.
- **Purchase pads**: `MACHINE` buys the next washer, `EXPAND` adds washers, dryers, display capacity and carry, while `PICKER`, `RUNNER`, `FOLDER` and `CASHIER` automate the four stages.
- **Sprite kit**: AI-generated isometric sprites in `games/laundry/assets/` with the existing 2.5D vector pass as automatic fallback ([`docs/design/art-pipeline.md`](docs/design/art-pipeline.md)).

Economy/level generation comes from `LaundryGenerator` (`data/laundry/difficulty.json`). See [`docs/design/laundry.md`](docs/design/laundry.md).

</details>

<details>
<summary><b>Gas Station Tycoon (tenth game, prototype)</b></summary>

Drive the station attendant with the **virtual joystick**:

- Cars queue on the road and are loaded into free **fuel pumps** (consuming **tanker fuel**). Stand at a pump to fill the car's tank (per-car progress bar), then collect payment at the pump or at the **kiosk** to free it. Refill the tanker in batches when it runs low.
- **Purchase pads**: `PUMP` builds the next pump, `CANOPY` adds pump cap, queue slot, tank capacity and a pump bay, `ATTENDANT` works pumps, `CASHIER` collects payment with a bonus and `SUPPLIER` restocks the tanker automatically.

Economy/level generation comes from `GasstationGenerator` (`data/gasstation/difficulty.json`). The 11-asset AI sprite kit (kiosk, tanker, pump, pad, crew front/back, car) lives in `games/gasstation/assets/` and is wired behind `gasstation_art.gd` with the vector pass kept as fallback (`GasstationArt.use_art = false` forces vector). See [`docs/design/gasstation.md`](docs/design/gasstation.md).

</details>

---

## Community

Found a bug, want to suggest a game variant, or share a high score?

- **Bug reports & feature requests:** open a [GitHub Issue](https://github.com/oriolpiera/playtycoon/issues).
- **Code & design docs:** browse [`docs/design/`](docs/design/).

---

## For Developers

Play Tycoon is written in **GDScript** for **Godot 4.8** and uses the GL Compatibility renderer. The economy/generator layer of every game is pure, deterministic and testable headless; rendering, views and the shared shell sit on top.

<p>
  <img src="https://img.shields.io/badge/Godot-4.8-478CBF?logo=godotengine&logoColor=white" alt="Godot 4.8">
  <img src="https://img.shields.io/badge/GDScript-100%25-478CBF?logo=godotengine&logoColor=white" alt="GDScript">
  <img src="https://img.shields.io/badge/Android-supported-3DDC84?logo=android&logoColor=white" alt="Android">
  <img src="https://img.shields.io/badge/License-AGPL--3.0-blue" alt="AGPL-3.0">
</p>

### Running tests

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
```

### Visual QA previews

`tools/capture_preview.tscn` renders any screen or game to a PNG. The screenshots in this README can be regenerated with:

```bash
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

### Android release

Same one-command flow as Play Once a Day on `main`:

```bash
export GODOT_BIN="$HOME/.local/bin/godot"
tools/publish_release.sh -y 0.1.0
```

The default keystore settings reuse `~/.android-keys/playonceaday-release.jks` (same developer key, different package `com.oriolpiera.playtycoon`); override the `GODOT_ANDROID_KEYSTORE_RELEASE_*` env vars if you want a separate key. GitHub Actions needs the `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD` and `ANDROID_KEY_ALIAS` repo secrets before the release workflow can build. See [`docs/release-android.md`](docs/release-android.md).

<details>
<summary><b>Repository layout</b></summary>

| Directory | Content |
|---|---|
| `core/` | `daily_seed`, `daily_schedule`, `game_registry`, `game_session`, `save_manager`, `audio_manager`, `tycoon_math` |
| `games/farm/` | world/chicken/egg/worker/customer views, `farm_game.gd`, level economy `farm_rules` / `farm_policy` / `farm_generator` / `farm_validator` |
| `games/pizzeria/` | world/oven/pizza/worker/customer views, `pizzeria_game.gd`, level economy `pizzeria_*` modules |
| `games/cafeteria/` | world/machine/cup/worker/customer views, `cafeteria_game.gd`, level economy `cafeteria_*` modules, `assets/` generated isometric sprite PNGs + `.import` sidecars |
| `games/hotel/` | `hotel_world_view.gd`, `hotel_game.gd`, `hotel_worker_view.gd`, `hotel_customer_view.gd`, level economy `hotel_*` modules |
| `games/carwash/` | `carwash_world_view.gd`, `carwash_game.gd`, `carwash_car_view.gd`, `carwash_customer_view.gd`, `carwash_worker_view.gd`, level economy `carwash_*` modules |
| `games/bakery/` | `assets/` (23 AI sprite PNGs + `.import`), world/dough/oven/bread/worker/customer views, `bakery_game.gd`, level economy `bakery_*` modules |
| `games/supermarket/` | world/worker/customer views, `supermarket_game.gd`, level economy `supermarket_*` modules |
| `games/carpentry/` | world/plot/workbench/worker/customer views, `carpentry_game.gd`, level economy `carpentry_*` modules |
| `games/laundry/` | world/bundle/worker/customer views, `laundry_game.gd`, `assets/` (AI sprite kit), level economy `laundry_*` modules |
| `games/gasstation/` | world/car/worker views, `gasstation_game.gd`, `gasstation_art.gd`, `assets/` (11 sprite PNGs + `.import`), level economy `gasstation_*` modules |
| `data/<game>/` | `difficulty.json` (6 levels; daily default 4, practice default 3) for every game |
| `scripts/world/` | shared `joystick_view`, `queue_flow`, `pad_zone` |
| `scripts/ui/` | `arcade_style`, `arcade_backdrop`, `arcade_surface`, `ui_style`, `win_overlay`, `stuck_overlay`, `hamburger_menu`, `menu_button` |
| `scripts/fx/` | `juice.gd` |
| `scenes/` | `home.*` (hub) |
| `tests/` | headless + scene smoke suites |
| `tools/` | `capture_preview`, `build_android_release.sh`, `publish_release.sh` |
| `assets/screenshots/` | README screenshots rendered with `tools/capture_preview.tscn` |
| `docs/` | design docs for every game (`docs/design/*.md`), `release-android.md`, `art-pipeline.md` |

</details>

---

## License

AGPL-3.0; the text is in [LICENSE](LICENSE).
