<p align="center">
  <img src="assets/logo/icon.png" alt="Play Tycoon logo" width="140">
</p>

<h1 align="center">Play Tycoon</h1>

<h3 align="center">Eleven daily tycoon mini-games: move with a virtual joystick, harvest, craft and sell.</h3>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-AGPL--3.0-blue?style=flat-square" alt="License: AGPL-3.0"></a>
  <img src="https://img.shields.io/badge/Godot-4.8-478CBF?style=flat-square&logo=godotengine&logoColor=white" alt="Godot 4.8">
  <img src="https://img.shields.io/badge/GDScript-100%25-478CBF?style=flat-square&logo=godotengine&logoColor=white" alt="GDScript">
  <a href="https://github.com/oriolpiera/playtycoon/releases/latest"><img src="https://img.shields.io/badge/Download-Latest_Release-2EA44F?style=flat-square&logo=github&logoColor=white" alt="Download latest release"></a>
  <a href="https://github.com/oriolpiera/playtycoon/actions/workflows/tests.yml"><img src="https://github.com/oriolpiera/playtycoon/actions/workflows/tests.yml/badge.svg?branch=main" alt="Tests workflow status"></a>
</p>

<p align="center">
  <img src="assets/screenshots/home.png" alt="Play Tycoon home screen with today's daily game and a two-column practice grid" width="190">
  <img src="assets/screenshots/farm.png" alt="Farm Tycoon gameplay" width="190">
  <img src="assets/screenshots/pizzeria.png" alt="Pizza Tycoon gameplay" width="190">
  <img src="assets/screenshots/cafeteria.png" alt="Cafeteria Tycoon gameplay" width="190">
  <img src="assets/screenshots/hotel.png" alt="Hotel Tycoon gameplay" width="190">
</p>

<details>
<summary><b>More screenshots</b></summary>

<p align="center">
  <img src="assets/screenshots/carwash.png" alt="Car Wash Tycoon gameplay" width="150">
  <img src="assets/screenshots/bakery.png" alt="Bakery Tycoon gameplay" width="150">
  <img src="assets/screenshots/supermarket.png" alt="Supermarket Tycoon gameplay" width="150">
  <img src="assets/screenshots/carpentry.png" alt="Carpentry Tycoon gameplay" width="150">
  <img src="assets/screenshots/laundry.png" alt="Laundry Tycoon gameplay" width="150">
  <img src="assets/screenshots/gasstation.png" alt="Gas Station Tycoon gameplay" width="150">
</p>

</details>

---

**Play Tycoon** is a daily tycoon mini-game built with **Godot 4.8 + GDScript**. Every day a different **Tycoon** game takes the spotlight: drive your character with a **virtual joystick**, harvest or fetch resources, run them through a production chain, and sell them to a queue of customers. Reach the coin goal to win the day and keep your streak alive.

- **Eleven games, one daily rotation:** the schedule in `data/schedule.json` cycles through all eleven games, with date-stamped rotation segments so past assignments and saved streaks stay continuous. **Lumber Tycoon** (added 2027-01-14) is fully guided: one objective at a time appears in a step card and the camera frames the player together with the next target station.
- **Deterministic dailies and streaks:** each date maps to a generated level from a fixed seed at the selected difficulty; winning the daily extends that game's streak, and streaks follow each game's scheduled appearances.
- **Practice any game:** every game has a practice mode with a random seed, saved best time, and its own default difficulty.
- **Movement-first tycoon loops:** joystick walking, carry bags, timed production stages, customer queues, in-world purchase pads and hireable helpers.
- **Isometric sprite kits and 2.5D vector fallback:** every game ships a generated sprite set behind its `*_art.gd` loader with a 2.5D vector fallback (`use_art = false`); Lumber Tycoon ships a ComfyUI kit (grid-aligned sawmill, workshop, shop and yard bay, plank stack, log, chair, table, robot arm, worker front/back, customers and truck, with an optional dam sprite) and keeps the full vector pass as fallback.
- **One-command Android release:** a signed APK is built on GitHub Actions and attached to the GitHub Release.

The shared shell (hub, daily schedule + seeds, per-game save/streak, practice, difficulty menu, overlays, juice, placeholder SFX, Android release tooling) comes from **Play Once a Day**.

## How to Play

### Option 1: Download the Android release

Go to the **[Latest Release](https://github.com/oriolpiera/playtycoon/releases/latest)** and install the APK on an Android device.

| Platform | File to download | Requirements & status |
|---|---|---|
| **Android (arm64-v8a)** | `playtycoon-v<version>-b<version_code>-<shortsha>.apk` | Signed release APK built by the `Android Release` workflow; package `com.oriolpiera.playtycoon` |

> [!NOTE]
> Only the Android APK (arm64-v8a, portrait) is published as a prebuilt asset. There are no desktop binaries in the releases; desktop is run from source with Godot.

### Option 2: Install and update with Obtainium

[Obtainium](https://obtainium.imranr.dev/) is an open-source Android app that tracks GitHub Releases and installs updates for you, so you do not have to download every APK by hand.

<p align="center">
  <a href="https://apps.obtainium.imranr.dev/redirect?r=obtainium://app/%7B%22id%22%3A%22com.oriolpiera.playtycoon%22%2C%22url%22%3A%22https%3A%2F%2Fgithub.com%2Foriolpiera%2Fplaytycoon%22%2C%22author%22%3A%22oriolpiera%22%2C%22name%22%3A%22Play%20Tycoon%22%7D"><img src="assets/badges/get-it-on-obtainium.png" alt="Get it on Obtainium" width="161"></a>
</p>

- **One-time setup:** tap the badge above (it opens Obtainium's Add App dialog), or open Obtainium and add the repo URL `https://github.com/oriolpiera/playtycoon` under **Add App**.
- **Automatic updates:** Obtainium checks the GitHub Releases for new tags, notifies you, and installs the new APK over the existing app.
- **Saves stay intact:** every release is signed with the same key and ships a higher `version/code`, just like a store update.
- **Download size:** Obtainium still downloads the full APK asset from each release (it automates the check, download and install; it does not patch parts of the APK).
- If Obtainium is not installed yet, the badge redirect page offers a way to get it.

### Option 3: Run from source

Requires **Godot 4.8** (the project uses the **GL Compatibility** renderer, built and tested on Linux):

```bash
godot --path .
```

The main scene is `scenes/home.tscn` (the hub).

### A daily run

1. Open the app and press **Play Daily** — the hub shows today's game, the active difficulty and your streak.
2. Move with the **virtual joystick** (press and drag anywhere below the HUD).
3. Follow the chain shown in-game: collect resources, process them at the right station, and sell at the counter.
4. Walk onto blue **purchase pads** to buy upgrades and hire helpers (`CHICKEN`, `COOP`, `FARMHAND`, …); one purchase per entry, and the pad disappears once bought.
5. Reach the coin goal to win the day and keep the streak alive. The HUD shows an **elapsed timer** (no countdown or time-based loss); the elapsed time is saved as your result.

### Modes and difficulty

- **Daily:** fixed per-date seed from `DailySeed` and the schedule from `DailySchedule`; default difficulty **4** for every game.
- **Practice:** random seed, saved best time per game; default difficulty **3** for every game.
- **Difficulty menu (hamburger drawer):** override levels 1–6 (each game clamps to its own `max_difficulty`); the override applies to both daily and practice and restarts the current game.

The economy is generated by each game's generator/validator with deterministic seeds. Every game's `difficulty.json` defines the same six-level ladder with `goal_coins` rising **100 → 400 → 800 → 1700 → 3400 → 6000**.

### Daily rotation

The daily game is chosen by `DailySchedule.game_for_date()` from `data/schedule.json` (rotating by day number, with optional per-date `overrides`). The file keeps a date-stamped rotation history so past daily assignments and saved streaks stay continuous:

| From | Games in rotation |
|---|---|
| 1970-01-01 | farm, pizzeria |
| 2026-12-30 | farm, pizzeria, cafeteria |
| 2026-12-31 | farm, pizzeria, cafeteria, hotel |
| 2027-01-01 | farm, pizzeria, cafeteria, hotel, carwash, bakery, supermarket, carpentry, laundry, gasstation |
| 2027-01-14 | all eleven games (final segment in the file, first lumber daily 2027-01-15) |

## Games

Every game has daily + practice modes, its own 6-level `difficulty.json` economy (daily default 4, practice default 3), a pure generator/validator layer, headless generator tests, a scene smoke test, and a design doc.

| Game | Production chain | Key parameters |
|---|---|---|
| [Farm Tycoon](docs/design/farm.md) | wheat → feed bin → chicken eggs → market crate | carry cap 4; facade/coop upgrades; pads `CHICKEN`, `COOP`, `FARMHAND`, `COLLECTOR`, `SELLER` |
| [Pizza Tycoon](docs/design/pizzeria.md) | tomatoes → prep table sauce → ovens → pass → service counter | carry cap 4 shared with pizzas; 20-sprite AI kit; pads `OVEN`, `KITCHEN`, `GARDENER`, `RUNNER`, `CASHIER` |
| [Cafeteria Tycoon](docs/design/cafeteria.md) | coffee beans → grinder → espresso machines → pickup bar → counter + dine-in tables | carry cap 4 (+2 per cafe upgrade); dirty tables need wiping; pads `MACHINE`, `UPGRADE`, `PICKER`, `BARISTA`, `CASHIER`, `CLEANER` |
| [Hotel Tycoon](docs/design/hotel.md) | reception rents clean rooms → checkout → cleaning + toilet paper restock | toilet paper carry 2 (+1 per expansion); dynamic map growth on `EXPAND`; 18-sprite AI kit |
| [Car Wash Tycoon](docs/design/carwash.md) | car queue → load bay → 4 ordered stages (PRE-RINSE, SOAP, RINSE, POLISH) → pay | 4 stages, stage progress holds between stations; `EQUIP` tiers shorten stages; 17-sprite AI kit |
| [Bakery Tycoon](docs/design/bakery.md) | dough → proofing trays → ovens → display counter | two timed stages (proof then bake, no burn state); 23-sprite AI kit; pads `OVEN`, `PROOF`, `UPGRADE`, `BAKER`, `PACKER`, `CASHIER` |
| [Supermarket Tycoon](docs/design/supermarket.md) | warehouse boxes → shelf stock → shoppers → checkout queue | carry cap 4 (+1 per expansion); `EXPAND` adds shelves/queue/carry; `STOCKER`, `CASHIER` |
| [Carpentry Tycoon](docs/design/carpentry.md) | logs → sawmill planks → workbenches → delivery counter | separate log / plank / furniture carry buffers; pads `WORKBENCH`, `WORKSHOP`, `LOGGER`, `SAWYER`, `RUNNER`, `CASHIER` |
| [Laundry Tycoon](docs/design/laundry.md) | dirty bags → washers → dryers → folding table → service counter | washer and dryer are sequential timed stages with swap-on-pickup; 24 base sprites + 6 worker recolours |
| [Gas Station Tycoon](docs/design/gasstation.md) | road queue → fuel pumps ← tanker fuel → payment at pump or kiosk | tanker refills in batches; 11-asset AI sprite kit; pads `PUMP`, `CANOPY`, `ATTENDANT`, `CASHIER`, `SUPPLIER` |
| [Lumber Tycoon](docs/design/lumber.md) | flowing river logs → sawmill circular saws → yard plank stack → chair/table workshops → people shop counter (chairs) + truck dock (tables) | guided one-at-a-time step card + camera framing + hidden route on automated stages; 9 steps; machine pads `CONVEYOR`, `DAM`, `SAW`, `FEEDER`, `YARD`, `CRAFTBOT`, `SERVER`, `LOADER`; catch logs from the river or build the DAM pond; MAX carry indicators |

<details>
<summary><b>Farm Tycoon — full mechanics</b></summary>

Drive the farmer with the **virtual joystick**:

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
<summary><b>Pizza Tycoon — full mechanics</b></summary>

Drive the pizzaiolo with the **virtual joystick**:

- Harvest ripe **tomatoes** from the garden plots (they regrow) — the carry bag holds 4 items shared with pizzas.
- Drop carried tomatoes at the **prep table** to make **sauce**.
- **Ovens** bake pizzas from sauce on a timer (`bake_ticks`); cooked pizzas wait on the **pass** boards. Walk over a ready pizza to pick it up.
- Drop carried pizzas at the **service counter**. Customers queue in front; serving pays `pizza_value` coins (reaching the coin goal wins).
- **In-world purchase pads**: `OVEN` buys the next oven up to the kitchen cap; `KITCHEN` buys the next kitchen expansion (more ovens, pass slots and carry capacity); `GARDENER` hires the tomato worker, `RUNNER` the pizza deliverer, `CASHIER` the counter server.

Economy/level generation comes from `PizzeriaGenerator` (`data/pizzeria/difficulty.json`, same 6-level ladder and par contract as Farm). The generated 20-sprite AI kit lives in `games/pizzeria/assets/` behind `pizzeria_art.gd` (`use_art` flag, vector fallback when a texture is missing). See [`docs/design/pizzeria.md`](docs/design/pizzeria.md).

</details>

<details>
<summary><b>Cafeteria Tycoon — full mechanics</b></summary>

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
<summary><b>Hotel Tycoon — full mechanics</b></summary>

Drive the hotel manager with the **virtual joystick**:

- **Guests** queue at **reception**. Standing at the desk rents the front guest a free clean room (`room_rate` coins). After `STAY_TICKS` the guest checks out and leaves the room **dirty**.
- **Clean rooms**: stand near a dirty room to wipe it clean (`CLEAN_TICKS`). A cleaned room is still `needs_tp` — the **bathroom has no toilet paper** — and cannot be rented.
- **Toilet paper**: pick rolls up at the housekeeping cart (2 carried, +1 per hotel expansion) and place one in the room's bathroom point to make it rentable again.
- **Expand**: `EXPAND` grows the hotel (more room slots, bigger carry, new facade wing) and **dynamically extends the playable map**; `BUILD` buys the next room up to the cap. `CLEANER` cleans dirty rooms, `ATTENDANT` restocks toilet paper, `RECEPTION` rents rooms to waiting guests automatically.

Economy/level generation comes from `HotelGenerator` (`data/hotel/difficulty.json`, same 6-level ladder and par contract). The generated 18-sprite isometric kit lives in `games/hotel/assets/` behind `hotel_art.gd` (set `HotelArt.use_art = false` to compare with the vector fallback). See [`docs/design/hotel.md`](docs/design/hotel.md) and [`docs/design/art-pipeline.md`](docs/design/art-pipeline.md).

</details>

<details>
<summary><b>Car Wash Tycoon — full mechanics</b></summary>

Drive the car wash crew with the **virtual joystick**:

- Cars drive in from the right and wait on the **queue road**. Walk to an empty bay's entry station to load the front car (the attendant helper loads automatically).
- Every car is washed through four ordered stages — **PRE-RINSE**, **SOAP**, **RINSE**, **POLISH** — by standing at the glowing station matching the car's current stage. Each station fills a progress timer; stages cannot be skipped, and progress holds while you walk between stations. The car pays `car_value` (plus cashier bonus) when POLISH ends.
- **Purchase pads** (bottom row): `BAY` buys the next wash bay up to the bay cap; `EQUIP` upgrades the wash equipment (each tier shortens every stage by 1 work tick and adds +1 queue slot); `DETAILER` auto-works an active bay every 2 ticks; `ATTENDANT` auto-loads queued cars into empty bays; `CASHIER` opens the toll booth and adds +5 per car.
- Multiple bays let the player and detailer work two cars in parallel; unbuilt lanes are drawn as outlines and become full wash lanes when bought.

Economy/level generation comes from `CarwashGenerator` (`data/carwash/difficulty.json`, 6-level ladder, daily default 4, practice default 3). The 17-sprite isometric art kit lives in `games/carwash/assets/` and loads behind `CarwashArt`; set `CarwashArt.use_art = false` to force the vector pass. See [`docs/design/carwash.md`](docs/design/carwash.md) and [`docs/design/art-pipeline.md`](docs/design/art-pipeline.md).

</details>

<details>
<summary><b>Bakery Tycoon — full mechanics</b></summary>

Drive the baker with the **virtual joystick** through two-stage bread making:

- **Prep dough** at the prep table: standing there fills free **proofing trays** with dough portions (dough starts at 10; refill bags at the flour sacks when low and you have coins). The carry bag holds 4 items shared between proofed dough and baked loaves (+2 per bakery upgrade).
- **Proofing**: trays rise over `proof_ticks`; a puffed tray with a check badge is **proofed** and waits safely (no burn/over-proof fail states). Walk to a proofed tray to pick it up into the carry bag.
- **Baking**: carry proofed dough to a free **oven** to start the `bake_ticks` timer. When the oven finishes, pick up the golden loaf (it waits safely until collected). Walking up to a finished oven while carrying proofed dough swaps the loaf into your bag and loads the dough into the freed oven.
- **Display baskets & counter**: drop baked loaves at the glass counter up to the display capacity (base 4-6, +2 per upgrade). Customers queue in front; serving at the counter or hiring the cashier pays `bread_value` coins per loaf (reaching the goal wins).
- **Purchase pads**: `OVEN` buys the next oven, `PROOF` the next proofing tray, `UPGRADE` expands the bakery (oven/proof caps, display slots, carry capacity and new facade bay), `BAKER` automates prep + proofed-to-oven moves + dough restocking, `PACKER` moves baked loaves to the display, `CASHIER` serves the queue.

Economy/level generation comes from `BakeryGenerator` (`data/bakery/difficulty.json`, same 6-level ladder and par contract). Uses the committed AI sprite kit in `games/bakery/assets/` through `bakery_art.gd`, with the 2.5D vector drawing as fallback (`BakeryArt.use_art = false` forces vector). See [`docs/design/bakery.md`](docs/design/bakery.md).

</details>

<details>
<summary><b>Supermarket Tycoon — full mechanics</b></summary>

Drive the market manager with the **virtual joystick**:

- Pick up **product boxes** at the **warehouse** (carry capacity 4, +1 per market expansion). Walk next to a **shelf** to drop boxes into its stock up to the shelf capacity; the shelf art fills with visible products as stock rises.
- **Shoppers** walk in (faster with more shelves), take one item from a stocked shelf (decrementing shelf stock) and join the **checkout queue**. Stand at **checkout** to batch-serve the arrived queue for `item_value` coins per shopper, or hire the cashier. The queue is capped and serving has a short cooldown.
- **Purchase pads**: `BOXES` buys a warehouse box batch; `EXPAND` grows the market (+2 max shelves, +1 shelf capacity, +2 queue capacity, +1 carry capacity and a new storefront bay); `SHELF` buys the next shelving unit once expanded; `STOCKER` carries boxes from the warehouse to shelves (and auto-buys batches when low); `CASHIER` serves the checkout queue automatically.

The market uses the committed isometric AI sprite kit in `games/supermarket/assets/` (with the 2.5D vector pass as fallback).

Economy/level generation comes from `SupermarketGenerator` (`data/supermarket/difficulty.json`, same 6-level ladder and par contract). See [`docs/design/supermarket.md`](docs/design/supermarket.md).

</details>

<details>
<summary><b>Carpentry Tycoon — full mechanics</b></summary>

Drive the carpenter with the **virtual joystick**:

- Harvest **logs** from regrowing timber plots, drop them at the **sawmill** to saw **planks** into the rack, and walk the planks to the **workbenches** to craft furniture on a timer. Pick finished furniture and drop it at the **delivery counter**; a customer queue buys it. Log, plank and furniture carries are separate buffers shown in the HUD.
- **Purchase pads**: `WORKBENCH` buys the next bench, `WORKSHOP` expands the workshop (bench cap, plank rack, counter, carries and facade bay), `LOGGER` harvests timber, `SAWYER` saws planks, `RUNNER` delivers furniture and `CASHIER` serves the queue.

Economy/level generation comes from `CarpentryGenerator` (`data/carpentry/difficulty.json`). Isometric AI sprites live in `games/carpentry/assets/` and swap in behind `carpentry_art.gd`; missing textures keep the vector fallback. See [`docs/design/carpentry.md`](docs/design/carpentry.md).

</details>

<details>
<summary><b>Laundry Tycoon — full mechanics</b></summary>

Drive the laundromat attendant with the **virtual joystick**:

- Pick **dirty laundry bags** from the refilling drop-off baskets, load **washers** with soap, move wet laundry into **dryers**, fold dry laundry at the **folding table**, then drop folded stacks at the **service counter** for the customer queue. Washer and dryer are two sequential timed stages with swap-on-pickup.
- **Purchase pads**: `MACHINE` buys the next washer, `EXPAND` adds washers, dryers, display capacity and carry, while `PICKER`, `RUNNER`, `FOLDER` and `CASHIER` automate the four stages.
- **Sprite kit**: AI-generated isometric sprites in `games/laundry/assets/` with the existing 2.5D vector pass as automatic fallback ([`docs/design/art-pipeline.md`](docs/design/art-pipeline.md)).

Economy/level generation comes from `LaundryGenerator` (`data/laundry/difficulty.json`). See [`docs/design/laundry.md`](docs/design/laundry.md).

</details>

<details>
<summary><b>Gas Station Tycoon — full mechanics</b></summary>

Drive the station attendant with the **virtual joystick**:

- Cars queue on the road and are loaded into free **fuel pumps** (consuming **tanker fuel**). Stand at a pump to fill the car's tank (per-car progress bar), then collect payment at the pump or at the **kiosk** to free it. Refill the tanker in batches when it runs low.
- **Purchase pads**: `PUMP` builds the next pump, `CANOPY` adds pump cap, queue slot, tank capacity and a pump bay, `ATTENDANT` works pumps, `CASHIER` collects payment with a bonus and `SUPPLIER` restocks the tanker automatically.

Economy/level generation comes from `GasstationGenerator` (`data/gasstation/difficulty.json`). The 11-asset AI sprite kit (kiosk, tanker, pump, pad, crew front/back, car) lives in `games/gasstation/assets/` and is wired behind `gasstation_art.gd` with the vector pass kept as fallback (`GasstationArt.use_art = false` forces vector). See [`docs/design/gasstation.md`](docs/design/gasstation.md).

</details>

<details>
<summary><b>Lumber Tycoon — full mechanics</b></summary>

Drive the mill hand with the **virtual joystick** while a guided step card and gold target marker teach the chain one objective at a time:

- **Guided focus UX**: the fixed step card shows one objective at a time (`STEP 1/9` … `GOAL`) with live progress text and a progress bar, and advances with a flash + slide animation. The camera frames the player with the current target (zooming out when far); a pulsing gold ring, bouncing arrow and animated dashed route line mark the next station/pad. The dashed route line hides (`· AUTO`) whenever the current stage is already automated by a bought machine. When the player (or conveyor) reaches its carry cap, the count appends `MAX` and turns orange.
- **Isometric board (2:1)**: the whole board is projected with `lumber_iso.gd` (2:1 diamond tile floor matching the ComfyUI sprites, diagonal upper river chute/waterfall, isometric pedestrian plaza and diagonal truck road with both queue lines running along the iso axes); benches, counters, dock, pads and yard bays are drawn as iso prisms aligned to the board, and the sawmill sprite shows compact status pips instead of flat overlays. Gameplay movement stays in screen space.
- **Flowing river & catch**: logs float continuously down the diagonal river; walk near a passing log to catch it before it flows past (base carry cap 4, +1 per yard tier). Building the **DAM** pad on the river bank blocks the current and creates a retention pond that keeps logs up to capacity for easy picking.
- **Sawmill & stack**: drop logs into the intake (capacity 10) and stand at the sawmill to start circular saws. Each saw deposits a plank into the yard stack (base 6, +2 per tier); a full stack makes finished saws hold with a red warning triangle.
- **Chair & table workshops**: pick planks from the stack (base carry 4, +1 per tier), bring **1 plank to the CHAIR BENCH** or **2 planks to the TABLE BENCH** to start timed crafting. Chairs fill the shop stock, tables fill the dock stock.
- **Two distribution channels**: people queue at the **SHOP COUNTER** and buy chairs (12 coins); trucks queue on the road at the **TRUCK DOCK** and buy tables (30 coins).
- **Machine automations (pads next to their action)**: `CONVEYOR` by the river bank (scoops up to 4 logs along a visible belt), `SAW` and `FEEDER` by the sawmill (auto-feeder robot arm), `YARD` by the stack bays (expansion), `CRAFTBOT` by the workshop (robot arm loads both benches), `SERVER` by the shop counter, `LOADER` by the truck dock (robot arms serve each channel) and `DAM` on the river bank (turns the lower river into a retention pond).

Economy/level generation comes from `LumberGenerator` (`data/lumber/difficulty.json`, 6-level ladder, daily default 4, practice default 3). World, river cascade, machines, customers and trucks are drawn in vector 2.5D with an optional ComfyUI sprite kit behind `lumber_art.gd`. See [`docs/design/lumber.md`](docs/design/lumber.md).

</details>

## Development

Requirements:

- **Godot 4.8** (CI installs `4.8-stable`; on the development machine the binary is `~/.local/bin/godot`), with the project imported once (`godot --headless --path . --import`).
- **Android releases only:** Godot 4.8 export templates, JDK 17+, Android SDK (`platform-tools`, `platforms;android-36`, `build-tools;36.1.0`), and a release keystore. See [`docs/release-android.md`](docs/release-android.md).
- **Art pipeline only:** a local ComfyUI install (`~/src/ComfyUI`) with the FLUX.2 klein 4B + BiRefNet models described in [`docs/design/art-pipeline.md`](docs/design/art-pipeline.md), plus `~/src/ComfyUI/.venv/bin/python` (includes Pillow).

### Tests

<details>
<summary><b>Generator tests (headless, pure)</b></summary>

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
godot --headless --path . -s tests/test_lumber_generator.gd    # lumber level economy: rules, policy, generator, validator, 360 seeds
godot --headless --path . -s tests/test_schedule.gd            # registry, rotation history, locked seeds
```

</details>

<details>
<summary><b>Scene smoke tests (autoloads + real scenes)</b></summary>

```bash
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
godot --headless --path . tests/smoke_lumber_game.tscn      # guided card + camera framing, log->plank->chair/table->people/truck chain, MAX indicators, machine automations, win/save, practice, menu
```

</details>

### Developer tools

<details>
<summary><b>Visual QA previews (capture_preview.tscn)</b></summary>

`tools/capture_preview.tscn` renders the hub or one game to a PNG for visual QA. Flags: `--home` (render the hub), `--game <id>` (default `farm`; ids from `GameRegistry`), `--menu` (open the hamburger drawer), `--win` (show the win overlay), `--date YYYY-MM-DD` (daily date, default today), `--seed <int>` (switches to practice mode with that seed), `--difficulty <level>` (practice difficulty, default 3), `--out <path>` (default `/tmp/opencode/bolt_preview.png`). It writes progress to `user://preview_progress.json`, not your regular save.

```bash
# visual QA preview
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game farm --date 2026-12-28 --out /tmp/opencode/farm.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --home --out /tmp/opencode/home.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game pizzeria --date 2026-12-28 --out /tmp/opencode/pizzeria.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game cafeteria --date 2026-12-28 --out /tmp/opencode/cafeteria.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game hotel --date 2026-12-28 --out /tmp/opencode/hotel.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game carwash --date 2026-12-28 --out /tmp/opencode/carwash.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game bakery --date 2026-12-28 --out /tmp/opencode/bakery.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game supermarket --date 2026-12-28 --out /tmp/opencode/supermarket.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game carpentry --date 2026-12-28 --out /tmp/opencode/carpentry.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game laundry --date 2026-12-28 --out /tmp/opencode/laundry.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game gasstation --date 2026-12-28 --out /tmp/opencode/gasstation.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game lumber --date 2027-01-15 --out /tmp/opencode/lumber.png
```

The screenshots in this README were rendered with this tool at 540×960 (the game views above use `--date 2026-12-28`).

</details>

<details>
<summary><b>AI sprite pipeline (tools/art)</b></summary>

`tools/art/generate_assets.py` batch-generates game sprites with the local FLUX.2 klein 4B + BiRefNet pipeline and writes auto-cropped RGBA PNGs (16 px margin) to `output_godot/` by default; copy selected sprites into `games/<game>/assets/`. Prompts live in `tools/art/assets.txt` (`name | size | description`), the workflow in `tools/art/workflow_tycoon_api.json`.

```bash
~/src/ComfyUI/.venv/bin/python tools/art/generate_assets.py \
  --prompt "a small colorful burger stand with a giant burger sign on the roof" \
  --name burger_stand --outdir output_godot --launch
# batch with seed variations
~/src/ComfyUI/.venv/bin/python tools/art/generate_assets.py \
  --list tools/art/assets.txt --launch --seed 42 --variations 2
```

Model weights, settings, timings and per-game asset lists are documented in [`docs/design/art-pipeline.md`](docs/design/art-pipeline.md).

</details>

### Android release

The recommended flow is the one-click **Actions → Release → Run workflow** action (`.github/workflows/release.yml`): enter the `X.Y.Z` version, and it validates it, runs the full test gate, bumps `export_presets.cfg` through a release PR (required by the protected `main` ruleset), merges and tags `vX.Y.Z`, then calls `Android Release` to build the signed APK and publish the GitHub Release. Optional `dry_run` runs only validation and tests.

Local alternative on an unprotected checkout:

```bash
export GODOT_BIN="$HOME/.local/bin/godot"
tools/publish_release.sh -y 0.1.0
```

- `tools/publish_release.sh <version>` runs the local test gate, bumps `version/name`/`version/code` in `export_presets.cfg`, commits, tags `v<version>`, pushes, then watches the `Android Release` workflow and verifies the APK on the GitHub Release. Options: `--dry-run`, `--no-tests`, `-y`/`--yes`. On protected `main` the direct push is rejected; use the **Release** workflow instead.
- `tools/build_android_release.sh [--bump] [--version-name NAME]` builds a signed APK locally for the `Android` export preset; output goes to `build/android/playtycoon-v<version>-b<version_code>-<shortsha>.apk`.
- `.github/workflows/android-release.yml` runs on pushed `v*` tags (or `workflow_dispatch` with an optional `version_name` override), builds the signed APK and attaches it to the GitHub Release. It needs the `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD` and `ANDROID_KEY_ALIAS` repo secrets.
- Releases are Obtainium-compatible automatically: each `v*` tag publishes one APK asset on GitHub Releases with the same package, same signing key and an increasing `version/code`, so Obtainium can offer in-place updates. No extra workflow step is needed.
- The default local keystore settings reuse `~/.android-keys/playonceaday-release.jks` (same developer key, different package `com.oriolpiera.playtycoon`); override the `GODOT_ANDROID_KEYSTORE_RELEASE_*` env vars for a separate key.

Full setup (Godot templates, SDK, keystore, local build and publish checks): [`docs/release-android.md`](docs/release-android.md).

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
| `games/lumber/` | world/worker/truck/guide/HUD views, `lumber_game.gd`, level economy `lumber_*` modules (vector 2.5D art) |
| `data/<game>/` | `difficulty.json` (6 levels; daily default 4, practice default 3) for every game |
| `scripts/world/` | shared `joystick_view`, `queue_flow`, `pad_zone` |
| `scripts/ui/` | `arcade_style`, `arcade_backdrop`, `arcade_surface`, `ui_style`, `drag_scroll_container`, `win_overlay`, `stuck_overlay`, `hamburger_menu`, `menu_button` |
| `scripts/fx/` | `juice.gd` |
| `scenes/` | `home.*` (hub) |
| `tests/` | headless + scene smoke suites |
| `tools/` | `capture_preview`, `generate_game_cards.py`, `build_android_release.sh`, `publish_release.sh`, `art/` (sprite pipeline) |
| `assets/` | README screenshots (`screenshots/`), home card art (`game_cards/`), app logo (`logo/`) and Obtainium badge (`badges/`) |
| `docs/` | design docs for every game (`docs/design/*.md`), `release-android.md`, `art-pipeline.md` |

</details>

## Contributing

- **Bugs & feature requests:** open a [GitHub Issue](https://github.com/oriolpiera/playtycoon/issues).
- **Pull requests:** branch from `main`, keep changes focused, and use conventional commit messages (`feat(...)`, `fix(...)`, `docs(...)`, `chore(...)`, …).
- **Tests:** run the relevant generator test(s) and smoke test(s) locally before pushing. CI (`.github/workflows/tests.yml`) imports the project, runs every `tests/test_*.gd` and `tests/smoke_*.tscn` headless on pushes to `main`, pull requests, and manual dispatches, then posts a test summary table on the PR.
- **Releases:** trigger **Actions → Release → Run workflow** with the new `X.Y.Z` version; it bumps/tests/opens-and-merges the release PR, tags `vX.Y.Z`, and calls `Android Release` to build the signed APK and GitHub Release. `tools/publish_release.sh` works too on unprotected checkouts.
- **Art changes:** keep the `use_art` fallback working and update the relevant design doc and `tools/art/assets.txt` when adding sprites.

## License

**AGPL-3.0** (`agpl-3.0`), the GNU Affero General Public License v3.0; the full text is in [LICENSE](LICENSE). The `LICENSE` file ships the standard GNU AGPL v3 text with the Free Software Foundation's notice; the repository does not declare a separate project copyright line.
