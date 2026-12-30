# Play Tycoon — daily Tycoon mini-games (movement prototype)

Godot 4.8 + GDScript platform for ad-style **Tycoon** resource mini-games. The shared
shell (hub, daily schedule + seeds, per-game save/streak, practice, difficulty menu,
overlays, juice, placeholder SFX, Android release tooling) comes from Play Once a Day;
this repo is for real-time resource games with character movement instead of tap-only
puzzles.

## Games

The daily rotation (`data/schedule.json`) includes **Farm Tycoon** (`farm`) and **Pizza
Tycoon** (`pizzeria`), alternating by day. Both have daily + practice modes and reuse the
shared shell.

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
same 6-level ladder and par contract as Farm). See `docs/design/pizzeria.md`.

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
godot --headless --path . -s tests/test_schedule.gd            # registry, rotation, locked seeds

# scene smoke tests (autoloads + real scenes)
godot --headless --path . tests/smoke_farm_game.tscn        # joystick math, wheat->feed->eggs->sell, signposts, win/save, practice, menu
godot --headless --path . tests/smoke_pizzeria_game.tscn    # tomatoes->sauce->pizza->serve, pads, workers, win/save, practice, menu

# visual QA preview
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game farm --date 2026-12-28 --out /tmp/opencode/farm.png
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game pizzeria --date 2026-12-28 --out /tmp/opencode/pizzeria.png
```

## Layout

```
core/                 daily_seed, daily_schedule, game_registry, game_session,
                      save_manager, audio_manager, tycoon_math
games/farm/           farm_*_view.gd (world, chicken, egg, worker, customer), farm_game.gd,
                      level economy: farm_rules / farm_policy / farm_generator / farm_validator
games/pizzeria/       pizzeria_*_view.gd (world, oven, pizza, worker, customer), pizzeria_game.gd,
                      level economy: pizzeria_rules / pizzeria_policy / pizzeria_generator / pizzeria_validator
data/farm/            difficulty.json (6 levels; daily default 4, practice default 3)
data/pizzeria/        difficulty.json (6 levels; daily default 4, practice default 3)
scripts/world/        shared joystick_view, queue_flow, pad_zone
scenes/               home.* (hub)
scripts/ui/           arcade_style, arcade_backdrop, arcade_surface, ui_style,
                      win_overlay, stuck_overlay, hamburger_menu, menu_button
scripts/fx/           juice.gd
tests/                headless + scene smoke suites
tools/                capture_preview, build_android_release.sh, publish_release.sh
docs/                 design/farm.md, design/pizzeria.md, release-android.md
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
