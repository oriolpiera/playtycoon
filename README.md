# Play Tycoon — daily Tycoon mini-games (movement prototype)

Godot 4.8 + GDScript platform for ad-style **Tycoon** resource mini-games. The shared
shell (hub, daily schedule + seeds, per-game save/streak, practice, difficulty menu,
overlays, juice, placeholder SFX, Android release tooling) comes from Play Once a Day;
this repo is for real-time resource games with character movement instead of tap-only
puzzles.

## Farm Tycoon (first game, prototype)

Drive the farmer with the **virtual joystick** (press and drag anywhere below the HUD):

- Harvest ripe **wheat** from the field plots (they regrow) — the carry bag holds 4 items.
- Drop carried wheat at the **feed bin** to turn it into chicken feed.
- Chickens eat feed and lay **eggs** in the nests; walk over an egg to pick it up.
- Drop carried eggs in the **crate at the market stall**. A **queue of customers** walks
  in from the right and waits in line; serving them pays the egg price (reaching the coin
  goal wins).
- Walk into the **signposts** to buy chickens (`BUY CHICKEN`) and upgrade the coop
  (`UPGRADE COOP`): each coop tier adds nests, chicken room and a barn wing.
- **Hire helpers** at the signposts (one purchase per entry):
  - `HIRE FARMHAND` - automates wheat: harvests ripe plots and fills the feed bin.
  - `HIRE COLLECTOR` - picks eggs from the nests and delivers them to the stall crate.
  - `HIRE SELLER` - stands behind the stall counter and serves the customer queue
    automatically from the crate.

Daily seeds, practice mode, difficulty menu (1–6, daily default 4, practice default 3),
win overlay, streak and saves reuse the shared shell. Level economy (goal, prices, coop
costs) still comes from the validated `FarmGenerator`. See `docs/design/farm.md` §7.

## Run

```bash
godot --path .
```

Requires Godot 4.8 (binary at `~/.local/bin/godot` on this machine).

## Tests

```bash
# pure / headless
godot --headless --path . -s tests/test_farm_generator.gd   # level economy: rules, policy, generator, validator, 360 seeds
godot --headless --path . -s tests/test_schedule.gd         # registry, schedule, locked seed

# scene smoke tests (autoloads + real scenes)
godot --headless --path . tests/smoke_farm_game.tscn        # joystick math, wheat->feed->eggs->sell, signposts, win/save, practice, menu

# visual QA preview
godot --path . --resolution 540x960 tools/capture_preview.tscn -- --game farm --date 2026-12-28 --out /tmp/opencode/farm.png
```

## Layout

```
core/                 daily_seed, daily_schedule, game_registry, game_session,
                      save_manager, audio_manager
games/farm/           farm_*_view.gd (world, joystick, chicken, egg, worker), farm_game.gd,
                      level economy: farm_rules / farm_policy / farm_generator / farm_validator
data/farm/            difficulty.json (6 levels; daily default 4, practice default 3)
scenes/               home.* (hub)
scripts/ui/           arcade_style, arcade_backdrop, arcade_surface, ui_style,
                      win_overlay, stuck_overlay, hamburger_menu, menu_button
scripts/fx/           juice.gd
tests/                headless + scene smoke suites
tools/                capture_preview, build_android_release.sh, publish_release.sh
docs/                 design/farm.md, release-android.md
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
