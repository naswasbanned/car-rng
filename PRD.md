# Build a Car — Product Requirements Document (Vertical Slice)

> **Working Title:** Build a Car  
> **Platform:** Roblox (Mobile Touch, PC Mouse/Keyboard, Console Gamepad)  
> **Tech Stack:** Roblox Studio · Rojo · Rokit · Wally · Luau (`--!strict`) · Fusion · ProfileStore  
> **Document Status:** Pre-Implementation Specification (Awaiting Sign-Off on Open Decisions)

---

## 1. Overview & Context

**Build a Car** is a playable vertical slice of a car-building RNG racer designed primarily for kids and teens across **mobile (touch), PC (mouse/keyboard), and console (gamepad)**. Players spin a free, unlimited wheel for normal car parts, stack duplicates to level them up, buy rare special parts off a shared server-wide conveyor belt using coins, assemble a 5-slot vehicle in the Garage, and run either a solo **Distance Test** (for Luck) or a 2–4 player **Versus Race** (for Coins and bonus Luck). Higher Luck permanently shifts the free wheel's odds toward higher rarities.

### Repository & Environment Baseline
- **Current Repo State:** `/home/nasfedora/Documents/Code/projects/buildacar` is empty (`git` is installed; `rokit`, `rojo`, `wally`, `stylua`, `selene`, `luau-lsp`, and `lune` are not yet installed in `$PATH` and must be bootstrapped in M0).
- **Code Standard:** 100% Luau `--!strict`, plain module architecture (no framework such as Knit or Flamework), single-place architecture (Hub + Distance Test Track + Versus Race Track in one place, zero teleportation).
- **Art Strategy:** Procedural primitive parts generated directly from catalog data (`Color` = rarity; no imported meshes).

---

## 2. Core Gameplay Loop

1. **Free Spin:** Spin the unlimited, zero-cost wheel at the Spin Station to win a normal part (`Common` → `Legendary`).
2. **Duplicate Stacking:** Extra copies of an owned part automatically stack and level it up (cap Lv 10, `+8%` stats per level).
3. **Garage Assembly:** Equip 1 part in each of the 5 fixed slots (`Body`, `Engine`, `Wheels`, `Suspension`, `Booster`) to shape the car's 4 live stats (`TopSpeed`, `Acceleration`, `Handling`, `Fuel`).
4. **Drive & Compete:**
   - **Distance Test (Solo):** Auto-run until Fuel hits zero to beat `BestDistance` and earn `LuckPoints`.
   - **Versus Race (2–4 Players):** Race on a shared non-colliding track to earn `Coins` and small `LuckPoints` by placement.
5. **Special Belt:** Spend earned `Coins` on rare `Special`, `Mythic`, and `Divine` parts spawning on the server-wide moving belt.
6. **Luck Progression:** Accumulated `LuckPoints` raise `LuckLevel` (cap 50), permanently improving `Uncommon`–`Legendary` odds on the free spin wheel. Repeat.

```mermaid
flowchart LR
    Spin["1. Free Spin Wheel (Unlimited)"] -->|"New or Duplicate (+Level)"| Garage["2. 5-Slot Garage Loadout"]
    Garage -->|"Solo Auto-Run"| Dist["3A. Distance Test (Earn LuckPoints)"]
    Garage -->|"2-4 Player Match"| Race["3B. Versus Race (Earn Coins + LuckPoints)"]
    Dist -->|"Raises LuckLevel"| Spin
    Race -->|"Raises LuckLevel"| Spin
    Race -->|"Spend Coins"| Belt["4. Shared Special Belt (Atomic Buy)"]
    Belt -->|"Special / Mythic / Divine Parts"| Garage
```

---

## 3. Scope Matrix

### Included in Vertical Slice
| Area | Vertical Slice Requirement |
| :--- | :--- |
| **Hub Area** | Single plaza with 4 interactive stations: **Spin Station**, **Special Belt**, **Garage**, and **Track Entrances** (Distance Test pad + Versus Race queue pad). |
| **Free Spin Wheel** | Unlimited, zero-cost, server-rolled RNG (`slot` uniform 1/5, then weighted `rarity`), client wheel animation landing accurately on the server's result. |
| **Parts & Leveling** | 5 slots, 4 car stats, 25 normal parts (5×5) + 15 special parts (3×5) = **40 parts** in one shared data-driven catalog; procedural primitive models; duplicate stacking (`N -> N+1` needs `N` copies, cap Lv 10, `+8%`/level). |
| **Shared Special Belt** | One moving belt per server; spawns 1 special part every `6s`, travels `30s`, despawns; `Special 70 / Mythic 25 / Divine 5` weights (unaffected by Luck); prices `500 / 5,000 / 50,000`; server-authoritative atomic first-buyer purchase. |
| **Garage UI** | Fixed-slot loadout picker, live 3D car preview, live 4-stat readout, part levels and copy progress bars. |
| **Driving & Physics** | Auto-run (player steers + triggers Booster); client-owned smooth physics + server anti-exploit validation; non-colliding cars across all runs. |
| **Distance Test** | Solo run until Fuel reaches 0; measures distance along track; awards `floor((newBest - oldBest) / 100)` `LuckPoints` when beating `BestDistance`. |
| **Versus Race** | Queue pad (`2–4` players; `15s` countdown at 2–3, immediate start at 4); shared track; `30s` finish grace timer after 1st place; placement payouts (`300/200/120/80` Coins, `20/14/8/4` LuckPoints). |
| **Persistence** | `ProfileStore` with session locking, autosave, `SchemaVersion`, saving `Coins`, `LuckPoints`, `BestDistance`, `OwnedParts` (`id`, `level`, `copies`), and `Equipped` per slot; safe mid-run disconnect handling. |
| **Cross-Platform UX** | Fusion UI supporting Touch (mobile), Mouse/Keyboard (PC), and Gamepad (console). |
| **Extension Hook** | One clearly named, inactive hook (`LuckHook.GetMultiplier`) for a future Luck multiplier returning `1.0` (zero monetization/purchases implemented). |

### Explicitly Excluded (Do Not Build)
- Robux purchases, Developer Products, Gamepasses, or paid RNG items.
- Player-to-player trading or selling owned parts for coins.
- Global/server leaderboards, chat/voice features, or cosmetic skins/stickers.
- Extra tracks, ranked matchmaking, or multi-place teleportation.
- Custom imported 3D meshes, external textures, or UI libraries other than Fusion.
- Unapproved Wally packages beyond `Fusion`, `ProfileStore` (or vendored), and `Jest` / `JestGlobals`.

---

## 4. System Requirements Summary

- **Game Design & Economy ([01-game-design-and-core-loop.md](docs/01-game-design-and-core-loop.md)):** Defines FTUE, exact Luck formula (`min(50, floor(sqrt(LuckPoints / 10)))`), normalized spin probability shifts (`Lv 0` through `Lv 50`), duplicate rollover math, and coin pacing.
- **Catalog & Config ([02-parts-catalog-and-config.md](docs/02-parts-catalog-and-config.md)):** Defines all 40 parts (25 normal + 15 special) with stat values, Booster parameters, rarity colors/materials, primitive geometry recipes, and every tunable module under `src/shared/Config/`.
- **World & Stations ([03-world-and-stations.md](docs/03-world-and-stations.md)):** Maps the single-place spatial layout (Hub, Distance Track, Race Track), `PhysicsService` collision matrix (`Cars <-> Cars = false`), Special Belt client-interpolated motion, and low-end mobile part/lighting budgets.
- **Vehicle Physics & Driving ([04-vehicle-physics-and-driving.md](docs/04-vehicle-physics-and-driving.md)):** Specifies the **Hybrid Raycast Spring Chassis + LinearVelocity / AlignOrientation Arcade Model**, stat-to-physics formulas, touch/PC/gamepad controls, and state machines for both driving modes.
- **Technical Architecture ([05-technical-architecture.md](docs/05-technical-architecture.md)):** Specifies `--!strict` enforcement, plain module folder structure, Rojo mapping, boot order, custom `Signal<T...>`, and complete Client/Server Remote contracts with validation codes.
- **Data Persistence & Security ([06-data-persistence-and-security.md](docs/06-data-persistence-and-security.md)):** Details `ProfileStore` session lifecycle, schema v1 + migrations, atomic zero-yield Special Belt purchase critical section, per-player rate limiting, and server-side anti-exploit tracking for client-owned physics.
- **UI/UX & Accessibility ([07-ui-ux-and-accessibility.md](docs/07-ui-ux-and-accessibility.md)):** Specifies Fusion reactive state ownership, touch hit-target minimums (`>= 48px`), gamepad focus navigation, colorblind-safe rarity badges, and wireframes for all 6 UI surfaces.
- **Toolchain, Testing & Milestones ([08-toolchain-testing-and-milestones.md](docs/08-toolchain-testing-and-milestones.md)):** Documents Rokit/Wally/Rojo/StyLua/Selene/Luau-LSP/Lune setup, Jest-Lua CLI test specs (including the 100,000-spin distribution test), Studio QA matrix, and milestones **M0–M7**.

---

## 5. Default Assumptions & Open Decisions for Sign-Off

All tuning values below are starting defaults stored in `src/shared/Config/` and can be changed without touching logic. Please confirm these 6 design decisions before M0/M1 implementation begins:

| # | Topic | Proposed Default | Alternative / Notes |
| :-: | :--- | :--- | :--- |
| 1 | **Starter Loadout** | New players start with 1× Lv 1 `Common` part owned & equipped in all 5 slots (`body_common`, `engine_common`, `wheels_common`, `suspension_common`, `booster_common`), plus `0` Coins and `0` LuckPoints. | Without starter parts, a brand-new player could not drive until spinning all 5 distinct slots. |
| 2 | **Distance Unit** | **1 Distance Unit = 1 Stud** (`DistanceConfig.StudsPerUnit = 1`), so `floor((newBest - oldBest) / 100)` gives `+1 LuckPoint` per `100` studs beaten. | Can be set to `4` studs/meter if metric readout (`m`) is preferred; math remains identical via config. |
| 3 | **Garage Access** | Accessible via the **Garage Station** `ProximityPrompt` in the Hub **AND** a persistent HUD "Garage" button while idle in the Hub (locked during active runs/countdowns). | Restricting to Station-only reduces HUD clutter; keeping both improves mobile ergonomics. |
| 4 | **Wheel Animation & Spin Rate Limit** | Wheel spin animation lasts `1.5s` (with optional tap-to-skip after `0.35s`); server enforces a `0.5s` per-player spin cooldown (`SpinConfig.RateLimitSeconds = 0.5`). | Allows rapid spinning without overwhelming RemoteEvent queues or UI animations. |
| 5 | **Fusion Version** | Target latest stable **Fusion (`0.3.0`)** from Wally; fall back to **`0.2.0`** only if a Wally resolution conflict occurs. | All UI state patterns (`Value`, `Computed`, `Observer`, `Scope`) will follow the resolved version. |
| 6 | **ProfileStore Sourcing** | Check Wally registry for `ProfileStore` first; if unavailable on Wally, vendor official `ProfileStore` under `Packages/ProfileStore` with clear attribution in `README.md`. | Matches prompt constraint explicitly. |

---

## 6. Master Acceptance Criteria Checklist

| # | Acceptance Criterion | Target Milestone | Verification Method |
| :-: | :--- | :---: | :--- |
| 1 | Free spin is unlimited & free; server decides result; wheel animation lands on exact server result. | M2, M3 | Studio Play Solo + Remote inspection |
| 2 | Over `100,000` seeded server-side spins at `LuckLevel 0`, rarity frequencies match base weights (`60/25/10/4/1`) within tolerance (`±0.6%`). | M1 | Jest-Lua CLI (`lune run tests/run.luau`) |
| 3 | At higher `LuckLevel` (`25`, `50`), Epic/Legendary frequencies measurably increase vs `LuckLevel 0` and match renormalized formulas. | M1 | Jest-Lua CLI (`lune run tests/run.luau`) |
| 4 | Spinning a duplicate adds a copy and levels up per config (`N -> N+1` needs `N` copies, cap `10`); level cap respected. | M1, M2 | Jest-Lua CLI + Studio Play Solo |
| 5 | Final car stats = sum of equipped parts × level multipliers (`+8%`/level); Garage reflects changes live. | M1, M3 | Jest-Lua CLI + Studio Play Solo |
| 6 | Special Belt is identical for all players in server; simultaneous buy by 2 players results in exactly 1 success and 1 coin deduction. | M4 | Studio Local Server (2–4 players) + Unit test |
| 7 | Purchase with insufficient coins fails with clear message (`"INSUFFICIENT_COINS"`) and mutates nothing. | M4 | Studio Play Solo + Unit test |
| 8 | Distance Test auto-runs, steers, boosts, stops when Fuel hits 0, and awards `LuckPoints` only when `BestDistance` is beaten. | M5 | Studio Play Solo |
| 9 | Versus Race supports 2–4 players: queue pad, `15s` countdown (`4` = instant), shared non-colliding track, `30s` grace timer, placement coins + Luck. | M6 | Studio Local Server (2–4 players) |
| 10 | `Coins`, `LuckPoints`, `BestDistance`, `OwnedParts` (id, level, copies), and `Equipped` persist across rejoin. | M2, M7 | Studio Play Solo / Local Server rejoin |
| 11 | Player leaving mid-race or mid-test does not break the race, stall timers, or lose saved data. | M5, M6 | Studio Local Server disconnect test |
| 12 | All Remotes reject invalid input (wrong types, unowned parts, wrong slot, rate-limit spam). | M2–M6 | Automated server validation & Studio test |
| 13 | All UI is fully usable with Touch (mobile), Mouse/Keyboard (PC), and Gamepad (console). | M3, M7 | Studio Device Emulator + Gamepad test |

---

## 7. Documentation Index

| Document | Purpose |
| :--- | :--- |
| [docs/README.md](docs/README.md) | Documentation directory map, reading paths, and conventions |
| [docs/01-game-design-and-core-loop.md](docs/01-game-design-and-core-loop.md) | FTUE, core loop, Luck & spin odds math, leveling curve, economy pacing |
| [docs/02-parts-catalog-and-config.md](docs/02-parts-catalog-and-config.md) | Complete 40-part catalog (25 normal + 15 special), colors, primitives, `Config/` specs |
| [docs/03-world-and-stations.md](docs/03-world-and-stations.md) | Hub stations, Distance & Race tracks, collision groups, mobile performance budget |
| [docs/04-vehicle-physics-and-driving.md](docs/04-vehicle-physics-and-driving.md) | Hybrid Raycast/LinearVelocity physics model, stat formulas, controls, state machines |
| [docs/05-technical-architecture.md](docs/05-technical-architecture.md) | File tree, Rojo mapping, `--!strict` module contracts, Signal, Remotes registry |
| [docs/06-data-persistence-and-security.md](docs/06-data-persistence-and-security.md) | ProfileStore lifecycle, schema v1, atomic belt lock-free guard, anti-exploit validator |
| [docs/07-ui-ux-and-accessibility.md](docs/07-ui-ux-and-accessibility.md) | Fusion UI state architecture, touch/gamepad ergonomics, all 6 UI screen specifications |
| [docs/08-toolchain-testing-and-milestones.md](docs/08-toolchain-testing-and-milestones.md) | Rokit/Wally/Rojo/Lune setup, verification gates, Jest-Lua & Studio QA, M0–M7 roadmap |
