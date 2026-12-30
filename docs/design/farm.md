# Farm Tycoon

Status: movement prototype (joystick + wheat field, daily + practice, headless smoke
tests). The deterministic rules/policy/generator/validator below still provide the level
economy (goal, prices, coop upgrades) and are pending migration to the movement model.
Game id `farm`.
Inspired by the farm/idle resource mini-game ads: chickens lay eggs, the player taps eggs
into a tray, sells them for coins, buys more chickens, feed, automation and coop upgrades
(bigger coop, extra selling table), and watches the farm run itself. The adaptation to
Play Once a Day is the *ad version* of that loop: a self-contained 30 s – 3 min run with
fresh state every day, no cross-day persistence, no offline earnings, driven by a
deterministic 100 ms tick simulation and verified by replaying a greedy reference policy.

## 1. Rules (exact)

All time is measured in simulation ticks of `tick_ms = 100` ms. A run is a pure function
of the level config (seed + difficulty) and the tick-stamped action list.

1. **State**: `tick`, `money`, `earned` (cumulative gross egg revenue, never decreases),
   `chickens`, `lay_timers[]` (per chicken, ticks until its next lay; `0` = ready and
   waiting), `feed`, `ground[]` (sorted occupied egg slots), `tray`,
   `coop_level` (`0 .. coop_upgrade_costs.size()`), `farmer_hired` + `farmer_timer`,
   `seller_hired` + `seller_timer`, and stats `eggs_laid`, `eggs_collected`,
   `eggs_sold`, `chickens_bought`, `feed_bags_bought`. Initial state:
   `money = starting_money`, `chickens = starting_chickens` each with
   `lay_timer = lay_ticks`, `feed = starting_feed`, empty `ground`, `tray = 0`,
   `coop_level = 0`, nothing hired.
   **Effective capacities** (helpers used everywhere below):
   - `eff_coop_slots = coop_capacity + coop_level * coop_upgrade_slots` (ground slots
     `0 .. eff_coop_slots-1`);
   - `eff_tray_capacity = tray_capacity + coop_level * coop_upgrade_tray`;
   - `eff_max_chickens = max_chickens + coop_level * coop_upgrade_chickens`.
2. **Player actions** (any number per tick, applied in order; invalid actions are
   silent no-ops, rejected in the view with shake + `invalid` SFX):
   - `collect(slot)`: valid if `slot` is in `ground` and
     `tray < eff_tray_capacity` → remove the slot, `tray += 1`, `eggs_collected += 1`.
   - `sell`: valid if `tray > 0` → `money += tray * egg_value`,
     `earned += tray * egg_value`, `eggs_sold += tray`, `tray = 0`.
   - `buy_feed`: valid if `money >= feed_bag_cost` → `money -= feed_bag_cost`,
     `feed += feed_bag_size`, `feed_bags_bought += 1`. No feed cap.
   - `buy_chicken`: valid if `chickens < eff_max_chickens` and
     `money >= chicken_costs[chickens]` → pay `chicken_costs[chickens]`,
     `chickens += 1`, append `lay_ticks` to `lay_timers`, `chickens_bought += 1`.
     `chicken_costs` is indexed by owned count and has one entry per purchasable
     chicken up to the fully upgraded coop.
   - `upgrade_coop`: valid if `coop_level < coop_upgrade_costs.size()` and
     `money >= coop_upgrade_costs[coop_level]` → pay, `coop_level += 1`. The upgrade
     is the "bigger coop + second selling table": it raises all three effective
     capacities at once (more chicken room, more ground slots, more tray sockets);
     existing eggs/timers are untouched.
   - `hire_farmer`: valid if not `farmer_hired` and `money >= farmer_cost` → pay,
     `farmer_hired = true`, `farmer_timer = farmer_ticks`.
   - `hire_seller`: valid if not `seller_hired` and `money >= seller_cost` → pay,
     `seller_hired = true`, `seller_timer = seller_ticks`.
3. **Tick step** (state at tick `t` → tick `t + 1`), in this exact order:
   1. Apply the actions stamped with tick `t` in listed order.
   2. **Chickens** (`i = 0 .. chickens-1` ascending): if `lay_timers[i] > 0`,
      decrement it. If it is now `0` and `feed > 0` and a free ground slot exists
      (`0 .. eff_coop_slots-1`) → `feed -= 1`, add the lowest free slot to `ground`
      (keep sorted), `eggs_laid += 1`, `lay_timers[i] = lay_ticks`. Otherwise the timer
      stays `0` (chicken is ready and will retry next tick). A chicken bought at tick
      `t` first lays during the step that ends at tick `t + lay_ticks`.
   3. **Farmer** (if `farmer_hired`): if `farmer_timer > 0`, decrement it. If it is `0`
      and `ground` is non-empty and `tray < eff_tray_capacity` → move the lowest ground
      slot to the tray (`tray += 1`, `eggs_collected += 1`), reset
      `farmer_timer = farmer_ticks`; if it cannot act it stays `0` and retries next
      tick. Then **restock**: if `feed <= feed_restock_at` and
      `money >= feed_bag_cost` → pay, add `feed_bag_size` to `feed`,
      `feed_bags_bought += 1` (runs every tick, no timer).
   4. **Seller** (if `seller_hired`): if `seller_timer > 0`, decrement it. If it is `0`
      and `tray > 0` → sell the whole tray (`money`/`earned` as in manual `sell`),
      reset `seller_timer = seller_ticks`; otherwise stays `0`.
   5. Increment `tick`. **Win**: `earned >= goal_coins`. **Stuck**: if not won, then
      stuck when `ground` is empty and `tray == 0` and either
      (a) `chickens > 0` and `feed == 0` and `money < feed_bag_cost` (chickens cannot
      lay, no feed can be bought, nothing to sell), or
      (b) `chickens == 0` and `money < chicken_costs[0]` (no producer and no way to buy
      one). In both cases no future money can ever be earned.
4. **Win**: `earned >= goal_coins` (gross revenue counts, spending does not reduce it).
   The run ends on the tick the goal is reached; simulation elapsed time is
   `tick * tick_ms`.
5. **Stuck**: as defined above; the shared `STUCK!` overlay offers `TRY AGAIN` (fresh
   same-seed config) / `BACK TO HOME`.

No time limit and no fail timer: the only failure state is economic deadlock. A prudent
player cannot deadlock by accident while keeping one feed bag in reserve; spending the
last coins on a chicken or a hire with no feed and an empty tray can starve the farm.

## 2. Data model (`LevelData`, JSON)

```json
{
  "version": 1,
  "game": "farm",
  "seed": 593400221,
  "difficulty": 4,
  "tick_ms": 100,
  "starting_money": 30,
  "starting_chickens": 1,
  "starting_feed": 10,
  "egg_value": 10,
  "feed_bag_size": 10,
  "feed_bag_cost": 8,
  "feed_restock_at": 2,
  "tray_capacity": 6,
  "lay_ticks": 35,
  "coop_capacity": 5,
  "chicken_base_cost": 28,
  "chicken_cost_growth": 1.25,
  "max_chickens": 7,
  "chicken_costs": [28, 35, 44, 55, 69, 86, 107, 134, 167, 209, 261],
  "farmer_cost": 65,
  "farmer_ticks": 2,
  "seller_cost": 85,
  "seller_ticks": 10,
  "coop_upgrade_costs": [100, 190],
  "coop_upgrade_chickens": 2,
  "coop_upgrade_slots": 2,
  "coop_upgrade_tray": 2,
  "goal_coins": 1700,
  "par_ticks": 1050,
  "solution": [
    [35, "collect", 0],
    [36, "sell", 0],
    [70, "collect", 0],
    [71, "sell", 0],
    [71, "buy_chicken", 0],
    [284, "hire_farmer", 0],
    [422, "hire_seller", 0],
    [630, "upgrade_coop", 0],
    [844, "upgrade_coop", 0],
    ...
    [1019, "sell", 0]
  ]
}
```

- `max_chickens`: base coop capacity (chickens allowed at `coop_level 0`); each coop
  upgrade adds `coop_upgrade_chickens` more.
- `chicken_costs[n]` is the price of the next chicken when owning `n` chickens; the
  array length covers the fully upgraded coop
  (`max_chickens + coop_upgrade_costs.size() * coop_upgrade_chickens` entries).
- `coop_upgrade_costs[k]` is the price of coop level `k + 1`; the upgrade also adds
  `coop_upgrade_slots` ground slots and `coop_upgrade_tray` tray sockets per level.
- `solution`: every player action of the reference policy as `[tick, action, arg]` in
  non-decreasing tick order (`arg` = egg slot for `collect`, `0` otherwise). Replaying
  it through `FarmRules` wins on tick `par_ticks`, where `par_ticks` is both the tick of
  the win and the reference (par) time.
- Invariants: `tick_ms == 100`; `starting_chickens >= 0` (generator uses `1`);
  `starting_feed >= 0`; `egg_value > 0`; `feed_bag_size > 0`; `feed_bag_cost > 0`;
  `0 <= feed_restock_at < feed_bag_size`; `tray_capacity > 0`; `coop_capacity > 0`;
  `lay_ticks >= 1`; `farmer_ticks >= 1`; `seller_ticks >= 1`;
  `chicken_cost_growth == 1.25`; `max_chickens >= starting_chickens`;
  `coop_upgrade_costs` strictly increasing, all positive (size 0–5);
  `coop_upgrade_chickens`, `coop_upgrade_slots`, `coop_upgrade_tray` >= 0;
  `chicken_costs.size() == max_chickens + coop_upgrade_costs.size() * coop_upgrade_chickens`,
  strictly increasing, all positive, and
  `chicken_costs[n] == ceil(chicken_base_cost * 1.25^n)`;
  `farmer_cost > 0`; `seller_cost > 0`; `goal_coins > 0` and a multiple of 10;
  `solution` ticks strictly below `par_ticks`; every solution action is valid when
  replayed; replay wins exactly at `par_ticks`.

## 3. Generation (seeded, deterministic, policy-verified)

`games/farm/farm_generator.gd`:

1. Read the difficulty row from `data/farm/difficulty.json` (see table below).
2. Seed the RNG (`seed`); on failure deterministically reseed and retry as the other
   generators do. Draw small per-seed jitter around the row's base values:
   - `goal_coins = round10(base_goal * rng.randf_range(0.90, 1.10))` (min 50);
   - `lay_ticks = base_lay + rng.randi_range(-2, 2)`;
   - `chicken_base_cost = base_chicken_cost + rng.randi_range(-2, 2)`;
   - `farmer_cost = round5(base_farmer_cost + rng.randi_range(-5, 5))`;
   - `seller_cost = round5(base_seller_cost + rng.randi_range(-5, 5))`.
   Fixed per difficulty: `starting_money`, `starting_chickens`, `starting_feed`,
   `coop_capacity`, `max_chickens`, `coop_upgrade_costs`, `tray_capacity` and the
   economy constants. Build `chicken_costs` (length `max_chickens +
   coop_upgrade_costs.size() * coop_upgrade_chickens`) from `chicken_base_cost` and the
   growth `1.25` using exact integer arithmetic: `cost(n) = (base * 5^n + 4^n - 1) / 4^n`.
3. Run `FarmPolicy.solve(level)`: simulate the deterministic greedy policy below and
   record its emitted actions as `solution` and the winning tick as `par_ticks`. Reject
   the candidate if the policy does not win or `par_ticks` falls outside the
   difficulty's acceptance window (table below).
4. `FarmValidator` checks schema/invariants and replays `solution` through `FarmRules`
   to a win at `par_ticks`. On failure the RNG is deterministically reseeded and the
   candidate retried.

`games/farm/farm_policy.gd` (reference policy, emits actions at tick `t` in this order):

1. `tray > 0` → `sell`.
2. While `ground` non-empty and `tray < eff_tray_capacity` → `collect(lowest slot)`.
3. Not `farmer_hired`, `feed <= feed_restock_at`, `money >= feed_bag_cost` → `buy_feed`.
4. Not `farmer_hired` and `money - farmer_cost >= feed_bag_cost` → `hire_farmer`.
5. `farmer_hired`, not `seller_hired`, `money - seller_cost >= feed_bag_cost` →
   `hire_seller`.
6. `chickens >= eff_max_chickens`, a coop upgrade remains and
   `money - coop_upgrade_costs[coop_level] >= feed_bag_cost` → `upgrade_coop`.
7. While `chickens < eff_max_chickens` and
   `money - chicken_costs[chickens] >= feed_bag_cost` → `buy_chicken`.

The policy keeps one feed bag's worth of coins in reserve, so it never starves, and it
upgrades the coop as soon as the base coop is full, which unlocks the next chickens.
It is a heuristic reference line, not an optimal solver: `par_ticks` is the reference
time, not a theoretical optimum.

Difficulty table base rows in `data/farm/difficulty.json` (`max_difficulty = 6`,
`daily_difficulty = 4`, `practice_difficulty = 3`). Common constants:
`tick_ms = 100`, `starting_chickens = 1`, `starting_money = 30`, `starting_feed = 10`,
`egg_value = 10`, `feed_bag_size = 10`, `feed_bag_cost = 8`, `feed_restock_at = 2`,
`tray_capacity = 6`, `farmer_ticks = 2`, `seller_ticks = 10`,
`chicken_cost_growth = 1.25`, `coop_upgrade_chickens = 2`, `coop_upgrade_slots = 2`,
`coop_upgrade_tray = 2`.

| d | lay_ticks (s) | coop | max chickens (base → total) | base chicken cost | farmer | seller | coop upgrades | goal coins | ref time | par window |
|---:|---:|---:|---|---:|---:|---:|---|---:|---:|---|
| 1 | 50 (5.0) | 4 | 3 → 7 | 25 | 35 | 50 | 40, 70 | 100 | ~30 s | 20–50 s |
| 2 | 45 (4.5) | 4 | 4 → 8 | 25 | 45 | 60 | 50, 100 | 400 | ~59 s | 45–85 s |
| 3 | 40 (4.0) | 5 | 6 → 10 | 26 | 55 | 75 | 80, 150 | 800 | ~80 s | 60–95 s |
| 4 | 35 (3.5) | 5 | 7 → 11 | 28 | 65 | 85 | 100, 190 | 1700 | ~104 s | 85–125 s |
| 5 | 30 (3.0) | 5 | 8 → 12 | 30 | 75 | 100 | 130, 240 | 3400 | ~135 s | 110–160 s |
| 6 | 25 (2.5) | 6 | 9 → 13 | 32 | 85 | 120 | 160, 300 | 6000 | ~165 s | 135–200 s |

Reference times are the policy's sampling medians; the generator sweep (60 seeds per
difficulty: 0 policy deadlocks, 0 invalid levels) spans d1 24–45 s (median 37 s), d2
56–83 s (63 s), d3 69–88 s (78 s), d4 93–118 s (105 s), d5 115–154 s (135 s), d6
138–192 s (164 s). The acceptance windows are slightly wider than those ranges. d1
never upgrades the coop, d2–d3 buy one tier, d4–d6 buy both. Human runs are slower
than the instant-tap policy: level 4 targets the 2–3 minute daily session, level 1 is
a ~30 s warm-up. `par_ticks` is stored in the level and can be shown on the win
overlay the way Pipe Rotate shows move par; because the policy fills the base coop
and then upgrades, every difficulty ≥ 2 solution exercises `upgrade_coop`.

## 4. Presentation & juice

- `farm_chicken_view.gd`: vector-drawn glossy chicken (body, wing, red comb, orange
  beak, eye) with idle bob/peck `Tween`; hop + squash on lay; hungry state when
  `feed == 0` (desaturated, empty-feed bubble).
- `farm_egg_view.gd`: glossy egg sitting in a coop slot; bounce/dust when laid, glow
  and arc to the tray on collect.
- `farm_worker_view.gd`: vector farmer (straw hat, overalls) beside the tray and seller
  (cap, market stall) near the barn; appear with a sparkle when hired.
- Barn/coop view: the vector barn gains a visible extension/awning per coop level; the
  ground slot sockets (`eff_coop_slots`) and tray sockets (`eff_tray_capacity`) grow in
  place when `upgrade_coop` is bought.
- Buttons (`farm_game.gd` bottom panel, shared `Ui.button` glossy style): `SELL` (tray
  count), `BUY FEED` (`8`), `BUY CHICKEN` (next `chicken_costs[chickens]`),
  `UPGRADE COOP` (`coop_upgrade_costs[coop_level]`, with `LV n` badge), `HIRE FARMER`
  (`65`), `HIRE SELLER` (`85`); unaffordable/owned/maxed states dimmed; `HIRE *` turns
  into a hired checkmark.
- `farm_game.gd`: 1080x1920 portrait layout on the shared glossy backdrop. Top HUD:
  title `FARM TYCOON`, mode, timer, goal progress pill `Earned X / goal`, coins and
  feed stock. Middle: barn/fence decoration, chicken yard, coop egg slots.
  Bottom: tray sockets + action buttons. `_process` accumulates real
  delta time and advances one sim tick every `tick_ms`; taps are queued and applied at
  the next tick boundary. Elapsed wall time is tracked for win overlay/streak/practice
  best like the other games.
- Onboarding hint line cycles: `Tap eggs to collect` → `Tap SELL` → `Buy chickens` →
  `Hire the farmer to automate` → `Upgrade the coop for more chickens`.
- Juice: `+10` coin floats and coin counter punch on sell, egg bounce, chicken hop on
  lay, feed bag pop on restock, hire sparkle, coop upgrade build flash + hammer-dust
  puff, goal pill fill, win confetti + fanfare; stuck overlay with hint `Buy feed before
  spending your last coins.` Audio reuses the existing placeholder SFX (`click`, `send`,
  `pop`, `box_full`, `invalid`, `win`); no new audio infrastructure.
- Determinism is presentation-independent: real-time pacing only drives how fast ticks
  advance; logic lives in the pure rules module and is testable headless.

## 5. Files & verification

- `games/farm/farm_rules.gd`: pure rules (`new_state`, `apply_action`, `step`,
  `is_won`, `is_stuck`, `clone_state`, `next_chicken_cost`).
- `games/farm/farm_policy.gd`: pure greedy reference policy (`actions_for_tick`,
  `solve` → `{solution, par_ticks, won}`).
- `games/farm/farm_generator.gd`, `games/farm/farm_validator.gd`: pure, no scene-tree
  access.
- `games/farm/farm_chicken_view.gd`, `farm_egg_view.gd`, `farm_worker_view.gd`,
  `farm_game.gd`, `farm_game.tscn`: views, controller and scene.
- `data/farm/difficulty.json`: table in section 3 (`daily_difficulty: 4`,
  `practice_difficulty: 3`, `max_difficulty: 6`).
- Integration: `farm` entry in `core/game_registry.gd` (title `FARM TYCOON`,
  scene `res://games/farm/farm_game.tscn`, `practice_difficulty: 3`), `farm` appended
  to the `rotation` in `data/schedule.json`, README game table / tests / layout updated.
  The smoke and generator suites are auto-discovered by CI (`tests/test_*.gd`,
  `tests/smoke_*.tscn`).
- `tests/test_farm_generator.gd`: config/registry defaults, rules (tick order, lay
  timing and ready-wait, feed consumption, coop-full stall, tray capacity, automation
  timers, hire restock, costs and purchase rejections, coop upgrade costs/caps/tiers
  and capacity growth, exact `chicken_costs` formula, win on `earned`, both stuck
  branches, invalid action no-ops), determinism per seed, schema and invariant checks,
  validator negatives (tampered solution/config, invalid or starving solution, wrong
  par), policy replay to win, 360-seed sweep (60 per difficulty) with par window and
  no policy deadlocks, 50-date daily sweep.
- `tests/smoke_farm_game.tscn`: daily solution replay to win + save/streak, manual
  collect/sell via taps, buy chicken/feed and hire buttons, coop upgrade button growing
  capacities, farmer auto-collect and restock, seller auto-sell, stuck overlay after
  starving the farm, practice run/best, hamburger difficulty menu restart plumbing.
- Locked seed: `farm` 2026-12-28 -> `1903674646` (checked in
  `tests/test_farm_generator.gd` and `tests/test_schedule.gd`).

## 6. Out of scope

No extra resource chains (wheat, milk, cheese), no upgrades beyond
chicken/feed/farmer/seller/coop (no golden eggs, no more than the two coop tiers per
difficulty), no cross-day persistence or offline progress, no time limits or fail
timers, no boosters/powerups, ads/IAP or analytics, no AI-generated bitmap art
(vector-drawn in `ArcadeStyle` only), and no generic shared simulation framework until
a second resource game (hotel) exists.

## 7. Movement prototype (current controller)

`games/farm/farm_game.gd` is a playable prototype of the ad-style tycoon loop: a virtual
joystick walks the farmer around the farm; resources are gathered by moving instead of
pressing action buttons.

- **Joystick**: floating virtual joystick (press anywhere below the HUD, knob clamped to
  110 px, 18% deadzone, `FarmJoystickView`). Walk speed 430 px/s, clamped to the grass
  playfield.
- **Camera reveal**: the playfield renders through a 952x1180 `SubViewport` with a
  smoothed 1.5x `Camera2D` following the player inside the playfield limits; the frame,
  HUD pills and joystick stay fixed while world labels move with the camera, so walking
  reveals the rest of the farm instead of showing it all at once.
- **Reserved coop expansions**: unbuilt coop tiers are drawn as translucent outlined wing
  footprints on the barn's right side with a `+` marker and `COOP n` label (like the
  unbuilt pump/bay slots in Gas Station/Car Wash); each slot disappears when the wing is
  bought and its wing art is built in place.
- **Wheat field** (`FarmWorldView`): 3x3 plots, all ripe at start. Walking over a ripe
  plot harvests +1 wheat into the carry bag (capacity 4 shared with eggs); the plot
  regrows in 20 world ticks. Harvested wheat is the only source of feed.
- **Feed bin**: walking to the trough converts all carried wheat into feed (+1 per wheat).
  Chickens eat 1 feed per egg (same lay timer as the level's `lay_ticks`), so wheat
  gathering sets the pace of the farm.
- **Nests & eggs**: laying uses the coop nest count (`coop_capacity + coop_level *
  coop_upgrade_slots`); walking over a nest with an egg picks it into the carry bag.
- **Market stall + customer queue**: walking to the stall drops all carried eggs into the
  stall crate (`stall_stock`). Customers walk in from the right edge and line up in 4
  queue slots in front of the counter (`CUSTOMER_INTERVAL_TICKS`, capped at `MAX_QUEUE`);
  the front customer can be served once arrived. Serving takes 1 egg from the crate and
  pays `egg_value` coins (gross revenue toward `goal_coins`). The player serves while
  standing at the stall (every `PLAYER_SERVE_TICKS`); unfilled queue slots stop new
  arrivals until the line drains, so a full queue is the visible sign that the stall
  needs a seller.
- **In-world purchase pads** (edge-triggered: one purchase per entry, leave and re-enter
  to repeat; walk within `PAD_RADIUS` of the pad centre). Each pad is drawn on the farm
  right where the upgrade happens, with a down arrow and a name + price label; it is
  bright when affordable, darker when not, and disappears once bought:
  - `CHICKEN` pad at (150, 742) by the barn buys the next chicken for
    `chicken_costs[chickens]`; hidden while the coop is full (reappears after upgrade);
  - `COOP` pad sits on the next barn wing footprint (`(398, 622) + coop_level * 98` in
    x) and buys the next coop upgrade for `coop_upgrade_costs[coop_level]`, adding nests
    (+`coop_upgrade_slots`), chicken cap (+`coop_upgrade_chickens`) and the barn wing
    art where the pad was; hidden when maxed;
  - `FARMHAND` pad at (606, 1090) by the wheat field (`farmer_cost`): autonomous worker
    that harvests ripe wheat plots into a 4-item carry and drops it at the feed bin;
  - `COLLECTOR` pad at (900, 960) by the nests (`round5(farmer_cost * 1.4)`): autonomous
    worker that picks eggs into a 3-item carry and delivers them to the stall crate
    drop point;
  - `SELLER` pad at (628, 1330) by the market stall (`seller_cost`): vendor appears
    behind the stall counter and serves the queue from the crate every
    `SELLER_SERVE_TICKS`, even while the player is away.
- **No deadlock**: wheat always regrows for free, so the run only ends at the goal.
  Daily/practice seeds, streak/save, difficulty menu, win overlay and hub integration
  reuse the shared shell; the level economy (goal, prices, coop upgrades) still comes
  from `FarmGenerator` (`difficulty.json`).

Still to do (full rework): deterministic movement/action replay (`solution`), movement
aware reference policy and par calibration for the new loop, and removing the old
button-era rules or repurposing them as the level/economy generator only.
