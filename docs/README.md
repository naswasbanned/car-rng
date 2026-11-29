# Build a Car — Documentation Hub

Welcome to the specification suite for **Build a Car (Vertical Slice)**. Every gameplay rule, math formula, part definition, physics behavior, Remote contract, UI layout, and verification gate is documented here before writing code.

---

## Directory Map

| File | Owner Focus | Summary |
| :--- | :--- | :--- |
| [../PRD.md](../PRD.md) | Product & Scope | Executive overview, core loop, scope exclusions, open decisions, and master acceptance checklist. |
| [01-game-design-and-core-loop.md](01-game-design-and-core-loop.md) | Game Design & Economy | FTUE flow, dual Luck/Coin progression, exact spin odds math, duplicate leveling curve, and reward pacing. |
| [02-parts-catalog-and-config.md](02-parts-catalog-and-config.md) | Data & Tuning | All 40 parts (25 Normal + 15 Special), rarity palette, primitive geometry recipes, and all `Config/` modules. |
| [03-world-and-stations.md](03-world-and-stations.md) | Level Design & World | Hub plaza with 4 stations, Distance Test track, Versus Race track, `PhysicsService` matrix, and mobile budgets. |
| [04-vehicle-physics-and-driving.md](04-vehicle-physics-and-driving.md) | Physics & Gameplay | Chosen Raycast + `LinearVelocity`/`AlignOrientation` physics architecture, stat mappings, controls, and mode FSMs. |
| [05-technical-architecture.md](05-technical-architecture.md) | Engineering & APIs | Repo layout, Rojo tree, `--!strict` policy, boot order, `Signal<T...>`, and full RemoteEvent registry. |
| [06-data-persistence-and-security.md](06-data-persistence-and-security.md) | Data & Anti-Exploit | `ProfileStore` session locking, schema v1 + migrations, atomic Special Belt buys, and physics validation. |
| [07-ui-ux-and-accessibility.md](07-ui-ux-and-accessibility.md) | UI/UX & Accessibility | Fusion reactive state pattern, mobile touch & console gamepad navigation, colorblind badges, and 6 screen specs. |
| [08-toolchain-testing-and-milestones.md](08-toolchain-testing-and-milestones.md) | DevOps & QA | Rokit/Wally/Rojo/Selene/StyLua/Luau-LSP/Lune setup, Jest-Lua CLI tests, Studio QA plan, and M0–M7 roadmap. |

---

## Quick Reading Paths

- **Game Design & Economy Review:**
  1. [PRD.md](../PRD.md)
  2. [01-game-design-and-core-loop.md](01-game-design-and-core-loop.md)
  3. [02-parts-catalog-and-config.md](02-parts-catalog-and-config.md)
- **Gameplay & Systems Engineering:**
  1. [04-vehicle-physics-and-driving.md](04-vehicle-physics-and-driving.md)
  2. [05-technical-architecture.md](05-technical-architecture.md)
  3. [06-data-persistence-and-security.md](06-data-persistence-and-security.md)
- **UI/UX & World Building:**
  1. [03-world-and-stations.md](03-world-and-stations.md)
  2. [07-ui-ux-and-accessibility.md](07-ui-ux-and-accessibility.md)
- **Project Setup & Verification:**
  1. [08-toolchain-testing-and-milestones.md](08-toolchain-testing-and-milestones.md)

---

## Documentation Conventions

1. **All Numbers Are Tunable Config:** Whenever a numeric constant appears in gameplay specs (e.g., spin weights, belt interval `6s`, level cap `10`, race countdown `15s`), it maps directly to a named field in `src/shared/Config/` defined in [02-parts-catalog-and-config.md](02-parts-catalog-and-config.md).
2. **Strict Luau Types:** Every type signature and code pattern documented in this repository assumes `--!strict` Luau without `any`.
3. **Single-Place Constraint:** Hub, Distance Test Track, and Versus Race Track coexist in one Roblox place; no `TeleportService` calls are used anywhere.
4. **Canonical Distance Unit:** Unless overridden in `DistanceConfig.StudsPerUnit`, `1` distance unit equals `1` Roblox stud.
